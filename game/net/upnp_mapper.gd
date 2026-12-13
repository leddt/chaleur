extends RefCounted
## UPnP port mapping for a direct (non-noray) host, off the main thread
## (discovery blocks ~2 s). Status keys: Txt.Net.upnp(key, {port, address}).

## Emitted on the main thread when the attempt ends.
signal finished(status_key: String, external_ip: String)

const DESCRIPTION := "Chaleur"

var port := 0
var status_key := ""
var external_ip := ""
var _upnp: UPNP
## Bumped by release(): a late worker result is ignored.
var _gen := 0
## Worker task ids not waited for yet (every task must be waited, see reap()).
var _tasks: Array[int] = []
## [upnp, port] mapped by a worker whose _done has not run yet (guarded by
## _mutex): shutdown() removes them, as _done never runs after exit.
var _unclaimed: Array = []
var _mutex := Mutex.new()


## Starts discovery + mapping in a worker thread.
func start(p_port: int) -> void:
	release()
	port = p_port
	status_key = "upnp_searching"
	var gen := _gen
	_tasks.append(WorkerThreadPool.add_task(_work.bind(p_port, gen)))


## Removes the mapping (in a worker: the router call may block).
func release() -> void:
	_gen += 1
	if _upnp != null:
		var upnp := _upnp
		var p := port
		_tasks.append(WorkerThreadPool.add_task(func() -> void:
			var gateway := upnp.get_gateway()
			if gateway != null and gateway.is_valid_gateway():
				gateway.delete_port_mapping(p, "UDP")))
	_upnp = null
	status_key = ""
	external_ip = ""


## Waits finished worker tasks (call every frame); [param all] blocks on
## every pending task (exit).
func reap(all: bool = false) -> void:
	for id in _tasks.duplicate():
		if all or WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_tasks.erase(id)


## App exit: waits for every worker, then removes every mapping made,
## including one a worker finished after release() (blocks on the router).
func shutdown() -> void:
	reap(true)
	release()
	reap(true)
	_mutex.lock()
	var late := _unclaimed.duplicate()
	_unclaimed.clear()
	_mutex.unlock()
	for entry: Array in late:
		var gateway: UPNPDevice = (entry[0] as UPNP).get_gateway()
		if gateway != null and gateway.is_valid_gateway():
			gateway.delete_port_mapping(int(entry[1]), "UDP")


func _work(p_port: int, gen: int) -> void:
	var upnp := UPNP.new()
	var err := upnp.discover(2000, 2, "InternetGatewayDevice")
	if err != UPNP.UPNP_RESULT_SUCCESS:
		err = upnp.discover(2000, 2)
	if err != UPNP.UPNP_RESULT_SUCCESS:
		_done.call_deferred(gen, p_port, null, "upnp_unavailable", "")
		return
	var gateway := upnp.get_gateway()
	if gateway == null or not gateway.is_valid_gateway():
		_done.call_deferred(gen, p_port, null, "upnp_no_gateway", "")
		return
	if gateway.add_port_mapping(p_port, p_port, DESCRIPTION, "UDP") != UPNP.UPNP_RESULT_SUCCESS:
		_done.call_deferred(gen, p_port, null, "upnp_map_failed", "")
		return
	var external := upnp.query_external_address()
	_mutex.lock()
	_unclaimed.append([upnp, p_port])
	_mutex.unlock()
	_done.call_deferred(gen, p_port, upnp, "upnp_ok" if external != "" else "upnp_ok_no_ip", external)


func _done(gen: int, p_port: int, upnp: UPNP, key: String, external: String) -> void:
	_mutex.lock()
	for i in range(_unclaimed.size() - 1, -1, -1):
		if (_unclaimed[i] as Array)[0] == upnp:
			_unclaimed.remove_at(i)
	_mutex.unlock()
	if gen != _gen:
		if upnp != null:
			var gateway := upnp.get_gateway()
			if gateway != null and gateway.is_valid_gateway():
				_tasks.append(WorkerThreadPool.add_task(gateway.delete_port_mapping.bind(p_port, "UDP")))
		return
	_upnp = upnp
	status_key = key
	external_ip = external
	finished.emit(key, external)
