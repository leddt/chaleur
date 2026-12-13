extends GutTest
## Autosave / resume: JSON round trip mid-race, identical continuation,
## deletion on finish and abandon.

const F := preload("res://tests/unit/session/session_fixture.gd")


func after_each() -> void:
	F.SaveStore.new(F.SAVE_PATH).delete()


func _mid_race(s: Node, seed_value: int, steps: int, garage: String = "off") -> void:
	assert_true(s.start_local(F.config(2, seed_value, garage), F.TRACK, F.hotseat()))
	F.drive(s, steps)
	assert_true(s.is_active(), "still racing")


func test_autosave_written_after_commands_with_local_humans() -> void:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 40), F.TRACK, F.hotseat()))
	assert_true(s.save_store.exists(), "saved at start")
	assert_true(s.has_save())
	var summary: Dictionary = s.save_summary()
	assert_eq(summary["track_id"], F.TRACK)
	assert_eq(summary["names"], ["Léa", "Bot1", "Max", "Bot3"] as Array[String])
	assert_eq(int(summary["round"]), 1)
	var raw := JSON.parse_string(FileAccess.get_file_as_string(F.SAVE_PATH)) as Dictionary
	assert_eq(raw["format"], "chaleur-save")
	assert_true(bool(raw["snapshot"]["omniscient"]))


func test_resume_continues_identically() -> void:
	var a := F.make_session(self)
	_mid_race(a, 41, 60)
	var round_at_save := int(a.public_snapshot()["round"])
	var stats_at_save: Array[Dictionary] = a.stats()
	var journal_at_save: int = a.journal().size()
	a.end_match()  # keeps the save (unfinished)
	assert_true(a.has_save())

	var b := F.make_session(self, false)
	assert_true(b.resume(), b.last_error)
	assert_eq(b.entry_route(), &"race")
	assert_eq(int(b.public_snapshot()["round"]), round_at_save)
	assert_eq(b.stats(), stats_at_save, "stats restored")
	assert_eq(b.names(), ["Léa", "Bot1", "Max", "Bot3"] as Array[String])
	assert_eq(b.local_humans(), [0, 2] as Array[int])
	assert_eq(b.journal().size(), mini(journal_at_save, F.SessionScript.SaveCodec.JOURNAL_TAIL))
	F.drive(b)
	assert_true(b.is_finished())
	assert_false(b.has_save(), "save deleted on finish")

	var c := F.make_session(self)
	c.autosave = false
	_mid_race(c, 41, 60)
	F.drive(c)
	assert_eq(b.ranking(), c.ranking(), "a resumed race replays identically")
	assert_eq(b.stats(), c.stats())


func test_resume_garage_review_mid_draft() -> void:
	var a := F.make_session(self)
	assert_true(a.start_local(F.config(1, 43, "draft"), F.TRACK, F.hotseat()))
	F.drive(a, 3)
	assert_eq(a.phase(), RacePhase.DRAFT)
	a.end_match()
	var b := F.make_session(self, false)
	assert_true(b.resume())
	assert_eq(b.entry_route(), &"garage")
	F.drive(b)
	assert_true(b.is_finished())


func test_abandon_deletes_the_save() -> void:
	var s := F.make_session(self)
	_mid_race(s, 44, 10)
	assert_true(s.has_save())
	s.abandon()
	assert_false(s.has_save())
	assert_false(s.resume())
	assert_eq(s.last_error, "no_save")


func test_corrupt_save_is_rejected_and_deleted() -> void:
	var s := F.make_session(self)
	DirAccess.make_dir_recursive_absolute(F.SAVE_PATH.get_base_dir())
	var f := FileAccess.open(F.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{\"format\": \"chaleur-save\", \"version\": 1, \"snapshot\": {\"omniscient\": false}}")
	f.close()
	assert_false(s.resume())
	assert_eq(s.last_error, "save_invalid")
	assert_false(s.save_store.exists())
	assert_false(s.has_match())


func test_demo_without_humans_never_touches_the_save() -> void:
	var s := F.make_session(self)
	assert_true(s.start_local(F.config(1, 45), F.TRACK, F.bots(2)))
	s.run_bots(10)
	assert_false(s.save_store.exists())
