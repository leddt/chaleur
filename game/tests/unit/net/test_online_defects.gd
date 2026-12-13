extends GutTest
## Adversarial review of online play (wave 3). Each test proves a defect;
## they are expected to FAIL until the defect is fixed.

const NetLoop := preload("res://tests/unit/net/net_loop.gd")

var loop: NetLoop


func before_each() -> void:
	loop = NetLoop.new(self, 49200 + randi() % 600)


func after_each() -> void:
	loop.close()


## Bot + 1 remote seat, race started and played to the finish.
func _finish_a_race() -> void:
	var remote := SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)
	assert_eq(loop.host.set_seats([SeatInfo.bot("Max", 0), remote] as Array[SeatInfo]), "")
	loop.host.set_race("limoilou", 1, {"enabled": false})
	var c: NetLoop.NetClient = loop.add_client(self, "Léa", 1)
	assert_true(loop.pump_until(func() -> bool: return c.seat >= 0))
	c.set_ready(true)
	assert_true(loop.pump_until(func() -> bool: return loop.host.lobby.can_start() == ""))
	assert_eq(loop.host.start_match(3), "")
	var cs: Node = loop.client_sessions[0]
	assert_true(loop.pump_until(func() -> bool: return cs.has_match()))
	loop.drive(null)
	assert_true(loop.host_session.is_finished())
	assert_true(loop.pump_until(func() -> bool: return cs.is_finished()))


## Results screen "Rejouer" (online_results.gd -> Net.rematch) right after a
## race: _close_match -> LobbyModel.end_race() clears every remote "ready"
## flag, then start_match() refuses with "not_ready". The host's match is
## already closed, but clients were never sent TO_LOBBY: they stay on a
## finished match while the host has none.
func test_rematch_from_results_starts_a_new_race() -> void:
	_finish_a_race()
	var cs: Node = loop.client_sessions[0]
	var old_backend: Object = cs.match_backend()
	assert_eq(loop.host.rematch(), "", "Rejouer works right after a race")
	assert_true(loop.pump_until(func() -> bool: return cs.match_backend() != old_backend and cs.is_active()),
			"client follows into the new race")


## Even when the rematch is refused, host and clients must agree on whether
## a match exists (no client stranded on a match the host already closed).
func test_failed_rematch_does_not_strand_clients() -> void:
	_finish_a_race()
	var cs: Node = loop.client_sessions[0]
	var why: String = loop.host.rematch()
	if why == "":
		pass_test("rematch succeeded")
		return
	loop.pump_until(func() -> bool: return not cs.has_match(), 200)
	assert_eq(cs.has_match(), loop.host_session.has_match(),
			"host has_match=%s after refused rematch (%s) but client has_match=%s"
			% [loop.host_session.has_match(), why, cs.has_match()])
