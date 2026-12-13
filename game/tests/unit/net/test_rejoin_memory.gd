extends GutTest
## Rejoin after a crash: the token of the last join is reused by the next
## run only when the run that wrote it stopped its heartbeat, and only for
## the same target.

const RejoinMemory := preload("res://net/rejoin_memory.gd")
const PATH := "user://test_net_rejoin.json"
const OTHER_PID := 1


func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func _write(target: String, token: String, pid: int, age_s: float) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"target": target, "token": token, "pid": pid,
			"at": Time.get_unix_time_from_system() - age_s}))
	f.close()


func test_crashed_run_token_is_reused_for_the_same_target() -> void:
	_write("1.2.3.4:7777", "abc123abc123abc123", OTHER_PID, RejoinMemory.STALE_S + 5.0)
	assert_eq(RejoinMemory.token_for("1.2.3.4:7777", "fresh", PATH), "abc123abc123abc123")
	assert_eq(RejoinMemory.token_for("1.2.3.4:7778", "fresh", PATH), "fresh", "another host")


func test_a_game_still_connected_keeps_its_token() -> void:
	_write("1.2.3.4:7777", "abc123abc123abc123", OTHER_PID, 1.0)
	assert_eq(RejoinMemory.token_for("1.2.3.4:7777", "fresh", PATH), "fresh", "heartbeat fresh: second game")
	_write("1.2.3.4:7777", "abc123abc123abc123", OS.get_process_id(), 100.0)
	assert_eq(RejoinMemory.token_for("1.2.3.4:7777", "fresh", PATH), "fresh", "this very run")


func test_remember_then_forget_on_clean_leave() -> void:
	RejoinMemory.remember("host:Ab3", "feedfeedfeedfeed", PATH)
	assert_true(FileAccess.file_exists(PATH))
	RejoinMemory.forget(PATH)
	assert_false(FileAccess.file_exists(PATH))


func test_forget_keeps_another_runs_record() -> void:
	_write("1.2.3.4:7777", "abc123abc123abc123", OTHER_PID, 100.0)
	RejoinMemory.forget(PATH)
	assert_true(FileAccess.file_exists(PATH), "a crashed run's record survives this run's leave()")
