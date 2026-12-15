extends GutTest
## Review fixes (screens): merit-only highlights on the results table, the
## handicap column fits its labels, one set of animation-speed labels, and
## mock matches never touch the player's save.

const StatsTable := preload("res://ui/screens/common/stats_table.gd")
const Cells := preload("res://ui/screens/common/driver_cells.gd")
const MockMatch := preload("res://ui/screens/common/mock_match.gd")
const F := preload("res://tests/unit/session/session_fixture.gd")

var _store: RefCounted


func before_each() -> void:
	_store = Session.save_store
	Session.save_store = F.SaveStore.new("user://test_saves/screens_review.json")
	Session.save_store.delete()


func after_each() -> void:
	Session.end_match()
	Session.save_store.delete()
	Session.save_store = _store


func _ints(a: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(a)
	return out


func test_adrenaline_and_cooldowns_are_never_highlighted() -> void:
	for key in ["adrenaline", "cooldowns", "boosts", "slipstreams"]:
		assert_eq(StatsTable.highlights(key, _ints([5, 1, 0, 2])), [false, false, false, false] as Array[bool], key)


func test_merit_rows_highlight_the_best() -> void:
	assert_eq(StatsTable.highlights("max_speed", _ints([9, 14, 14, 3])), [false, true, true, false] as Array[bool])
	assert_eq(StatsTable.highlights("heat_paid", _ints([4, 1, 6])), [false, true, false] as Array[bool])
	assert_eq(StatsTable.highlights("corners_clean", _ints([2, 2, 2])), [false, false, false] as Array[bool], "all equal")


func test_handicap_column_fits_its_longest_label() -> void:
	var o := OptionButton.new()
	add_child_autofree(o)
	var font := o.get_theme_font(&"font")
	var size := o.get_theme_font_size(&"font_size")
	var arrow := o.get_theme_icon(&"arrow")
	var pad := float(Cells.PAD_OPTION[0]) + float(Cells.PAD_OPTION[1]) + arrow.get_width() + o.get_theme_constant(&"arrow_margin")
	for n in 3:
		var w := font.get_string_size(Txt.UI.handicap_label(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		assert_lt(w + pad, Cells.COL_HANDICAP, Txt.UI.handicap_label(n))
		w = font.get_string_size(Txt.UI.bot_level_name(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		assert_lt(w + pad, Cells.COL_LEVEL, Txt.UI.bot_level_name(n))


func test_anim_speed_labels_are_feminine_and_shared() -> void:
	assert_eq(Txt.UI.anim_speed_label(1.0), Txt.UI.ANIM_NORMAL)
	assert_eq(Txt.UI.anim_speed_label(1.6), Txt.UI.ANIM_FAST)
	assert_eq(Txt.UI.anim_speed_label(0.0), Txt.UI.ANIM_INSTANT)
	assert_eq(Txt.UI.ANIM_NORMAL, "Normale")
	assert_eq(Txt.UI.ANIM_INSTANT, "Instantanée")


func test_mock_draft_and_results_leave_the_players_save() -> void:
	assert_true(Session.start_local(F.config(1, 9), "orsainville", F.hotseat()))
	Session.end_match()
	var before: Dictionary = Session.save_summary()
	assert_true(MockMatch.ensure_draft())
	Session.end_match()
	assert_true(MockMatch.ensure_finished(3, 21))
	Session.end_match()
	assert_eq(Session.save_summary(), before, "player's save untouched")
