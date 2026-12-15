extends RefCounted
## Addresses a host can share: LAN IPv4 list and the public IP (looked up on
## api.ipify.org through an HTTPRequest the Net node owns).

const PUBLIC_IP_URL := "https://api.ipify.org"
const PUBLIC_IP_URL_FALLBACK := "http://api.ipify.org"


## Usable local IPv4 addresses, private ranges first (192.168, 10, 172.16-31).
static func lan_ips() -> PackedStringArray:
	var found: Array[String] = []
	for addr in IP.get_local_addresses():
		if is_usable_ipv4(addr):
			found.append(addr)
	found.sort_custom(func(a: String, b: String) -> bool: return _priority(a) < _priority(b))
	return PackedStringArray(found)


static func is_usable_ipv4(addr: String) -> bool:
	if addr.is_empty() or addr.contains(":") or addr.begins_with("127."):
		return false
	var parts := addr.split(".")
	if parts.size() != 4:
		return false
	for part in parts:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return false
	return true


## Address + port acceptable for a direct join (IP or plain host name).
static func address_ok(address: String, port: int) -> bool:
	var a := address.strip_edges()
	if a.is_empty() or port <= 0 or port > 65535:
		return false
	return a.is_valid_ip_address() or (a.find(" ") < 0 and a.find("/") < 0 and a.find(":") < 0)


## The public IP from an ipify response, "" if unusable.
static func parse_public_ip(result: int, code: int, body: PackedByteArray) -> String:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return ""
	var ip := body.get_string_from_utf8().strip_edges()
	return ip if is_usable_ipv4(ip) else ""


static func _priority(ip: String) -> int:
	if ip.begins_with("192.168."):
		return 0
	if ip.begins_with("10."):
		return 1
	if ip.begins_with("172."):
		var second := int(ip.get_slice(".", 1))
		if second >= 16 and second <= 31:
			return 2
	return 3


## `server:oid` → {host, oid} (oid = after the last ":"), {} if invalid
## (an all-digit oid is a port: use join() for "ip:port").
static func parse_share_code(code: String) -> Dictionary:
	var text := code.strip_edges()
	var idx := text.rfind(":")
	if idx <= 0 or idx >= text.length() - 1:
		return {}
	var server := text.substr(0, idx).strip_edges()
	var oid := text.substr(idx + 1).strip_edges()
	if server == "" or oid == "" or oid.is_valid_int():
		return {}
	return {"host": server, "oid": oid}
