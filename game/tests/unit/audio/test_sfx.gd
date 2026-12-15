extends GutTest
## Sfx cue registry: every binding cue exists, loads, and plays.

const SfxScript := preload("res://audio/sfx.gd")
## Binding cue names (docs/DESIGN.md §5.6, tools/sfx/README.md).
const REQUIRED: Array[StringName] = [
	&"ui_click", &"ui_hover", &"ui_confirm", &"ui_back", &"ui_error",
	&"card_select", &"card_deselect", &"card_play", &"card_flip", &"card_draw", &"card_shuffle",
	&"card_discard", &"gear_shift", &"gear_double", &"heat_pay", &"cooldown", &"stress", &"boost",
	&"adrenaline", &"car_move", &"slipstream", &"corner_ok", &"corner_over", &"spin_out", &"blocked",
	&"lap", &"finish", &"podium", &"turn_start", &"handoff", &"plan_locked", &"round_start",
	&"crowd_loop",
]


func _sfx() -> Node:
	return add_child_autofree(SfxScript.new())


func test_catalog_matches_binding_names() -> void:
	var ids: Array[StringName] = []
	ids.assign(SfxCatalog.all().keys())
	ids.sort()
	var expected := REQUIRED.duplicate()
	expected.sort()
	assert_eq(ids, expected)


func test_every_cue_file_exists_and_loads() -> void:
	for cue: SfxCue in SfxCatalog.all().values():
		assert_true(ResourceLoader.exists(cue.stream_path), "missing %s" % cue.stream_path)
		var stream := load(cue.stream_path) as AudioStreamWAV
		assert_not_null(stream, "%s loads as WAV" % cue.id)
		if stream == null:
			continue
		assert_gt(stream.get_length(), 0.03, "%s has content" % cue.id)
		assert_eq(stream.loop_mode != AudioStreamWAV.LOOP_DISABLED, cue.loop, "%s loop flag" % cue.id)


func test_every_cue_targets_an_existing_bus() -> void:
	for cue: SfxCue in SfxCatalog.all().values():
		assert_gt(AudioServer.get_bus_index(cue.bus), 0, "%s bus %s" % [cue.id, cue.bus])
		assert_gt(cue.max_voices, 0)


func test_every_one_shot_plays() -> void:
	var sfx := _sfx()
	for cue: SfxCue in SfxCatalog.all().values():
		if not cue.loop:
			assert_true(sfx.play(cue.id), "plays %s" % cue.id)


func test_unknown_and_loop_cues_are_refused() -> void:
	var sfx := _sfx()
	assert_false(sfx.play(&"nope"))
	assert_false(sfx.play(&"crowd_loop"))
	assert_push_warning_count(2)


func test_spammy_cue_is_rate_limited() -> void:
	var sfx := _sfx()
	assert_true(sfx.play_ui(&"ui_hover"))
	assert_false(sfx.play_ui(&"ui_hover"), "second hover in the same instant is dropped")


func test_engine_rev_and_stop() -> void:
	var sfx := _sfx()
	assert_true(sfx.engine_rev(12))
	sfx.stop(&"car_move")
	for child in sfx.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).bus != SfxCatalog.AMBIENCE:
			assert_false((child as AudioStreamPlayer).playing)


func test_bind_button_is_idempotent() -> void:
	var sfx := _sfx()
	var button: Button = add_child_autofree(Button.new())
	sfx.bind_button(button)
	sfx.bind_button(button)
	assert_eq(button.pressed.get_connections().size(), 1)
	assert_eq(button.mouse_entered.get_connections().size(), 1)


func test_ambience_starts_and_stops() -> void:
	var sfx := _sfx()
	sfx.start_ambience(0.0)
	assert_true(sfx.is_ambience_playing())
	sfx.stop_ambience(0.0)
	await wait_process_frames(3)
	assert_false(sfx.is_ambience_playing())
