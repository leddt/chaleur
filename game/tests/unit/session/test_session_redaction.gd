extends GutTest
## Device redaction: a hot-seat device sees its humans' private draws, never
## the bots'. An all-bot (spectator) device sees everything.

const F := preload("res://tests/unit/session/session_fixture.gd")

var _events: Array[Dictionary] = []


func before_each() -> void:
	_events.clear()


func _collect(evs: Array[Dictionary]) -> void:
	_events.append_array(evs)


func test_hotseat_device_sees_only_local_humans_private_cards() -> void:
	var s := F.make_session(self)
	s.autosave = false
	s.events_published.connect(_collect)
	assert_true(s.start_local(F.config(1, 14), F.TRACK, F.hotseat()))
	assert_eq(s.local_humans(), [0, 2] as Array[int])
	F.drive(s, 400)
	var private_seen := {0: 0, 1: 0, 2: 0, 3: 0}
	var private_hidden := {0: 0, 1: 0, 2: 0, 3: 0}
	for ev in _events:
		if not ev.has("private_to"):
			continue
		var to := int(ev["private_to"])
		if ev.has("cards"):
			private_seen[to] += 1
		else:
			private_hidden[to] += 1
			assert_true(ev.has("count"), "count kept")
	assert_gt(private_seen[0], 0)
	assert_gt(private_seen[2], 0)
	assert_eq(private_seen[1], 0, "bot 1 draws hidden")
	assert_eq(private_seen[3], 0, "bot 3 draws hidden")
	assert_gt(private_hidden[1], 0)
	assert_eq(private_hidden[0], 0)


func test_submit_returns_the_device_copy() -> void:
	var s := F.make_session(self)
	s.autosave = false
	assert_true(s.start_local(F.config(1, 15), F.TRACK, F.hotseat()))
	s.pump()  # bots plan
	var last: CmdResult = null
	for p in s.waiting_for_local_humans():
		last = s.submit(p, BotDriver.decide(s._backend.engine, p))
	assert_true(last.ok)
	for ev in last.events:
		if ev.has("private_to") and int(ev["private_to"]) in [1, 3]:
			assert_false(ev.has("cards"))


func test_view_snapshot_per_local_human() -> void:
	var s := F.make_session(self)
	s.autosave = false
	assert_true(s.start_local(F.config(1, 16), F.TRACK, F.hotseat()))
	var snap0 := s.view_snapshot(0)
	assert_eq(int(snap0["me"]["id"]), 0)
	assert_eq((snap0["me"]["hand"] as Array).size(), 7)
	assert_false(snap0["players"][2].has("secret"))
	assert_false(s.public_snapshot().has("me"))


func test_spectator_device_sees_all_draws() -> void:
	var s := F.make_session(self)
	s.events_published.connect(_collect)
	assert_true(s.start_local(F.config(1, 17), F.TRACK, F.bots(3)))
	for ev in _events:
		if str(ev["type"]) == "draw":
			assert_true(ev.has("cards"), "spectator sees bot draws")


func test_card_registry_names_cards_referenced_by_id() -> void:
	var s := F.make_session(self)
	s.auto_pump = true
	assert_true(s.start_local(F.config(1, 3, "advanced"), F.TRACK, F.bots(4)))
	var named := 0
	for ev in s.journal():
		if str(ev["type"]) in ["symbol_used", "cost_paid", "speed_chosen"] and ev.get("card") is String:
			var face := s.card_face(str(ev["card"]))
			assert_false(face.is_empty(), "card %s known" % ev["card"])
			assert_eq(str(face.get("id", "")), str(ev["card"]))
			named += 1
	assert_gt(named, 0, "the race used upgrade symbols")
