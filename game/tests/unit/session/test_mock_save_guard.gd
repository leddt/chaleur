extends GutTest
## Review (wave 2): `--scene=garage` (boot "scene" mode) builds a mock draft
## with MockMatch.ensure_draft(), whose seat 0 is a local human, so Session
## autosaves it over the player's real `user://saves/current.json`.

const F := preload("res://tests/unit/session/session_fixture.gd")
const MockMatch := preload("res://ui/screens/common/mock_match.gd")

var _store: RefCounted


func before_each() -> void:
	_store = Session.save_store
	Session.save_store = F.SaveStore.new("user://test_saves/review_mock.json")
	Session.save_store.delete()


func after_each() -> void:
	Session.end_match()
	Session.save_store.delete()
	Session.save_store = _store


func test_mock_draft_does_not_overwrite_the_players_save() -> void:
	assert_true(Session.start_local(F.config(1, 9), "orsainville", F.hotseat()))
	Session.end_match()
	var before: Dictionary = Session.save_summary()
	assert_eq(before.get("track_id"), "orsainville", "player's save on disk")
	assert_true(MockMatch.ensure_draft())
	var after: Dictionary = Session.save_summary()
	assert_eq(after.get("track_id"), "orsainville", "mock garage must not replace the player's save")
	assert_eq(after.get("names"), before.get("names"))
