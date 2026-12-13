extends RefCounted
## Lets a player whose game crashed or was killed mid-race get their seat
## back after restarting: the reconnect token of the last join is kept in
## user:// with the join target, refreshed every few seconds while that
## game is online (heartbeat) and forgotten on a clean leave. A new run
## joining the same target reuses it only once the heartbeat is stale, so
## two games open on one computer never share a token.

const PATH := "user://net_rejoin.json"
## Net refreshes the record this often while connected.
const HEARTBEAT_S := 3.0
## A record older than this belongs to a game that is gone.
const STALE_S := 10.0


## The token to send when joining [param target] ("ip:port" or share code):
## the remembered one if its game is gone, else [param fallback].
static func token_for(target: String, fallback: String, path: String = PATH, now: float = -1.0) -> String:
	var d := _read(path)
	if str(d.get("target", "")) != target or str(d.get("token", "")) == "":
		return fallback
	if int(d.get("pid", 0)) == OS.get_process_id():
		return fallback
	var t := now if now >= 0.0 else Time.get_unix_time_from_system()
	if t - float(d.get("at", 0.0)) < STALE_S:
		return fallback  # another game on this computer is still connected
	return str(d["token"])


## Connected to [param target] with [param token] (also the heartbeat).
static func remember(target: String, token: String, path: String = PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"target": target, "token": token, "pid": OS.get_process_id(),
				"at": Time.get_unix_time_from_system()}))


## Clean leave: nothing to come back to (another run's record is kept).
static func forget(path: String = PATH) -> void:
	var d := _read(path)
	if not d.is_empty() and int(d.get("pid", 0)) == OS.get_process_id():
		DirAccess.remove_absolute(path)


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}
