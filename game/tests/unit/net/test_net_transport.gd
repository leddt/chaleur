extends GutTest
## Two NetTransports over ENet on 127.0.0.1 in one process (manual polling).

const NetTransport := preload("res://net/net_transport.gd")
const NetProtocol := preload("res://net/net_protocol.gd")
const PORT := 47311

var host: NetTransport
var client: NetTransport
var got_host: Array = []
var got_client: Array = []


func before_each() -> void:
	host = NetTransport.new()
	client = NetTransport.new()
	got_host = []
	got_client = []
	host.message_received.connect(func(p: int, m: Dictionary) -> void: got_host.append([p, m]))
	client.message_received.connect(func(p: int, m: Dictionary) -> void: got_client.append([p, m]))


func after_each() -> void:
	client.close()
	host.close()


func _pump(frames: int, until: Callable) -> bool:
	for i in frames:
		host.poll()
		client.poll()
		if until.call():
			return true
		OS.delay_msec(5)
	return false


func test_round_trip_messages() -> void:
	assert_eq(host.host(PORT, 4), OK)
	assert_eq(client.join("127.0.0.1", PORT), OK)
	assert_true(_pump(400, func() -> bool: return client.is_connected_to_host()), "client connects")
	client.send(NetTransport.HOST_PEER, {"t": "ready", "on": true})
	assert_true(_pump(400, func() -> bool: return not got_host.is_empty()), "host receives")
	var from: int = got_host[0][0]
	assert_gt(from, 1)
	assert_eq(got_host[0][1], {"t": "ready", "on": true})
	host.send(from, {"t": "to_lobby"})
	assert_true(_pump(400, func() -> bool: return not got_client.is_empty()), "client receives")
	assert_eq(got_client[0][0], NetTransport.HOST_PEER)


func test_oversized_client_packet_dropped() -> void:
	assert_eq(host.host(PORT + 1, 4), OK)
	assert_eq(client.join("127.0.0.1", PORT + 1), OK)
	assert_true(_pump(400, func() -> bool: return client.is_connected_to_host()))
	var big := "x".repeat(NetProtocol.MAX_CLIENT_PACKET + 10)
	client.send(NetTransport.HOST_PEER, {"t": "ready", "blob": big})
	client.send(NetTransport.HOST_PEER, {"t": "ready", "on": false})
	assert_true(_pump(400, func() -> bool: return not got_host.is_empty()))
	assert_eq(got_host.size(), 1)
	assert_eq(got_host[0][1], {"t": "ready", "on": false})
	assert_eq(host.dropped, 1)


func test_host_drop_seen_by_client() -> void:
	assert_eq(host.host(PORT + 2, 4), OK)
	assert_eq(client.join("127.0.0.1", PORT + 2), OK)
	assert_true(_pump(400, func() -> bool: return client.is_connected_to_host()))
	_pump(20, func() -> bool: return false)  # let the host see the connection
	var lost := [false]
	client.peer_disconnected.connect(func(id: int) -> void: lost[0] = id == NetTransport.HOST_PEER)
	host.close()
	assert_true(_pump(600, func() -> bool: return lost[0]), "client sees the host leave")
	assert_false(client.is_open())


func test_decode_rejects_garbage() -> void:
	assert_eq(NetProtocol.decode(PackedByteArray([1, 2, 3]), 100), {})
	assert_eq(NetProtocol.decode(PackedByteArray([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]), 100), {})
	assert_eq(NetProtocol.decode(PackedByteArray([7, 1, 2, 3, 4, 5, 6, 7, 8, 9]), 100), {})
	assert_eq(NetProtocol.decode(NetProtocol.encode({"t": 3}), 100), {})
	assert_eq(NetProtocol.decode(NetProtocol.encode({"t": "x"}), 4), {})
	assert_eq(NetProtocol.decode(NetProtocol.encode({"t": "x"}), 100), {"t": "x"})


func test_big_messages_are_compressed_and_bounded() -> void:
	var msg := {"t": "batch", "blob": "abc".repeat(8000)}
	var bytes := NetProtocol.encode(msg)
	assert_eq(bytes[0], 1, "compressed")
	assert_lt(bytes.size(), 2000)
	assert_eq(NetProtocol.decode(bytes, NetProtocol.MAX_HOST_PACKET), msg)
	assert_eq(NetProtocol.decode(bytes, NetProtocol.MAX_CLIENT_PACKET), {}, "declared size over the limit")
	var bomb := bytes.duplicate()
	bomb.encode_u32(1, 100)
	assert_eq(NetProtocol.decode(bomb, NetProtocol.MAX_HOST_PACKET), {}, "size mismatch")
