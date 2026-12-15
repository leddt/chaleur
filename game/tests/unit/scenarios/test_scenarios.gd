extends GutTest
## QA scenarios (session/scenarios/): every scenario reaches its condition
## headless, quickly and deterministically, opens through the resume path,
## and an impossible target fails cleanly.

const Catalog := preload("res://session/scenarios/scenario_catalog.gd")
const Runner := preload("res://session/scenarios/scenario_runner.gd")
const Scenario := preload("res://session/scenarios/scenario.gd")
const C := preload("res://session/scenarios/scenario_conditions.gd")
const LaunchArgs := preload("res://session/launch_args.gd")
const F := preload("res://tests/unit/session/session_fixture.gd")

const REQUIRED: Array[String] = [
	"plan_2p", "reveal_2p", "react_slipstream", "discard_step", "corner_penalty", "spin_out",
	"garage_draft", "hotseat_handoff", "six_cars_midrace", "final_lap", "podium", "user_track",
]
## Fast-forward budget per scenario (the whole launch must stay ~2 s).
const MAX_MSEC := 1500


func test_catalog_has_the_required_scenarios() -> void:
	var names := Catalog.names()
	for n in REQUIRED:
		assert_has(names, n)
	for s in Catalog.all():
		assert_ne(s.doc, "", s.name)
		assert_true(s.until.is_valid(), s.name)


func test_every_scenario_reaches_its_condition_deterministically() -> void:
	for s in Catalog.all():
		var a := Runner.run(s)
		assert_true(bool(a["ok"]), "%s: %s" % [s.name, a["error"]])
		if not bool(a["ok"]):
			continue
		assert_lt(int(a["msec"]), MAX_MSEC, "%s fast-forward took %d ms" % [s.name, a["msec"]])
		var b := Runner.run(Catalog.find(s.name))
		assert_eq(Runner.fingerprint(a["save"]), Runner.fingerprint(b["save"]), s.name + " is not deterministic")
		assert_eq(a["live"], b["live"], s.name + " live command differs")
		assert_eq(not (a["live"] as Dictionary).is_empty(), s.live, s.name + " live")
		gut.p("%s: %d commands, %d ms" % [s.name, a["commands"], a["msec"]])


func test_every_scenario_opens_through_the_resume_path() -> void:
	for s in Catalog.all():
		var r := Runner.run(s)
		if not bool(r["ok"]):
			continue
		var session := F.make_session(self)
		assert_true(session.open_save_data(r["save"], false), "%s: %s" % [s.name, session.last_error])
		assert_false(session.save_store.exists(), s.name + " must not write a save")
		var route := session.entry_route()
		if s.name == "podium":
			assert_eq(route, &"results")
			assert_eq(session.ranking().size(), s.seats.size())
		elif s.name == "garage_draft":
			assert_eq(route, &"garage")
		else:
			assert_eq(route, &"race", s.name)
		if s.live:
			var live: Dictionary = r["live"]
			assert_true(session.check(int(live["p"]), live["cmd"]).ok, s.name + ": live command must be legal")
		elif route == &"race":
			assert_false(session.waiting_for_local_humans().is_empty(), s.name + " should wait on a human")
		session.end_match()


func test_user_track_scenario_uses_the_embedded_document() -> void:
	var r := Runner.run(Catalog.find("user_track"))
	assert_true(bool(r["ok"]), str(r["error"]))
	assert_eq(r["save"]["track_id"], Catalog.USER_TRACK_ID)
	assert_eq(r["save"]["track_doc"]["name"], Catalog.USER_TRACK_NAME)
	var session := F.make_session(self)
	assert_true(session.open_save_data(r["save"]))
	assert_eq(session.track_name(), Catalog.USER_TRACK_NAME)
	session.end_match()


func test_impossible_target_fails_cleanly() -> void:
	var s := Scenario.new()
	s.setup("impossible", "never holds", "limoilou", 1)
	s.with_seats(1, 2)
	s.until = C.never()
	var r := Runner.run(s)
	assert_false(bool(r["ok"]))
	assert_true((r["save"] as Dictionary).is_empty())
	assert_string_contains(str(r["error"]), "scenario 'impossible'")
	assert_string_contains(str(r["error"]), "race finished before the condition held")


func test_command_cap_fails_cleanly() -> void:
	var s := Scenario.new()
	s.setup("capped", "never holds", "limoilou", 1)
	s.with_seats(0, 2)
	s.until = C.never()
	s.max_commands = 10
	var r := Runner.run(s)
	assert_false(bool(r["ok"]))
	assert_string_contains(str(r["error"]), "condition not reached after 10 commands")


func test_unknown_track_fails_cleanly() -> void:
	var s := Scenario.new()
	s.setup("nowhere", "bad track", "no_such_track", 1)
	s.with_seats(1, 2)
	s.until = C.finished()
	var r := Runner.run(s)
	assert_false(bool(r["ok"]))
	assert_string_contains(str(r["error"]), "cannot be loaded")


func test_launch_args_scenario_flags() -> void:
	var o := LaunchArgs.parse(PackedStringArray(["--scenario=plan_2p", "--shots=/tmp/x", "--hold"]))
	assert_eq(o["mode"], "scenario")
	assert_eq(o["scenarios"], ["plan_2p"])
	assert_eq(o["shots_dir"], "/tmp/x")
	assert_true(o["hold"])
	assert_eq((o["errors"] as Array).size(), 0)
	var several := LaunchArgs.parse(PackedStringArray(["--scenario=plan_2p,podium"]))
	assert_eq(several["scenarios"], ["plan_2p", "podium"])
	assert_eq(LaunchArgs.parse(PackedStringArray(["--scenario-list"]))["mode"], "scenario_list")
	assert_false((LaunchArgs.parse(PackedStringArray(["--scenario="]))["errors"] as Array).is_empty())
