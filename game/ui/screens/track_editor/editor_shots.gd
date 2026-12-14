extends Node
## Screenshot driver of the track editor (debug tool, not player-facing):
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/godot.sh --rendering-driver opengl3 \
##       res://ui/screens/track_editor/editor_shots.tscn -- --shots=/abs/dir
## Uses a scratch player-track folder (the real user://tracks is untouched).

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const SCRATCH := "user://shots_editor_tracks"
const TrackIndex := preload("res://track/track_index.gd")
const LeaveModal := preload("res://ui/screens/track_editor/leave_modal.gd")
const Mode := TrackEditorState.Mode

var dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			dir = arg.trim_prefix("--shots=")
	if dir == "":
		push_error("editor_shots: pass -- --shots=DIR")
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	get_window().size = Vector2i(1280, 720)
	Router.register_route(&"track_editor", "res://ui/screens/track_editor.tscn")
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackIndex.path = SCRATCH + "_index.cfg"
	TrackLibrary.clear_cache()
	TrackLibrary.builtin_writable_override = false
	var copy := TrackLibrary.duplicate_track("limoilou", "Limoilou d'automne")
	var e := await _open({"track_id": "limoilou"})
	await _shot("01_limoilou_read_only")
	e.set_mode(Mode.SPACES)
	e.st.select_space(_corner_space(e, 1))
	await _shot("02_read_only_spaces")
	e = await _open({"new": true})
	await _shot("03_new_track")
	e = await _open({"track_id": copy})
	e.st.select_point(5)
	e.tools.trace.set_type(TrackSpline.PointType.FREE)
	e.ed.doc.spline.get_point(5).out_handle *= 1.6
	e.ed.notify(TrackEditorDoc.GEOMETRY)
	await _shot("04_trace_free_point")
	e.set_mode(Mode.SPACES)
	e.st.select_space(_corner_space(e, 2))
	await _shot("05_spaces_corner")
	e.set_mode(Mode.SECTORS)
	e.st.space = _corner_space(e, 2) + 2
	e.st.select_sector(2)
	e.tools.spaces.toggle_sector_flip()
	await _shot("06_sectors_flipped")
	e.set_mode(Mode.DECOR)
	e.st.set_decor_selection([3, 4, 5])
	await _shot("07_decor_group_selection")
	e.st.set_decor_selection([_first_bleacher(e)])
	await _shot("08_decor_bleacher_handles")
	e.st.set_brush(TrackDecor.TREE)
	e.st.ghost_pos = e.st.model.space_center(8) + Vector2(60, 40)
	e.st.ghost_on = true
	e.st.selection_changed.emit()
	await _shot("09_decor_place_tree")
	e.set_mode(Mode.COLORS)
	e.ed.checkpoint()
	e.ed.doc.style.asphalt = Color(0.36, 0.3, 0.27)
	e.ed.doc.style.grain_dark = TrackStyle.derive_dark(e.ed.doc.style.asphalt)
	e.ed.doc.style.grain_light = TrackStyle.derive_light(e.ed.doc.style.asphalt)
	e.ed.doc.ground_theme = TrackGround.SAND
	e.ed.notify(TrackEditorDoc.STYLE)
	await _shot("10_colors")
	var swatch: ColorPickerButton = e.inspector.current().get(&"asphalt")
	var pop := swatch.get_popup()
	pop.popup(Rect2i(Vector2i(swatch.get_screen_position()) + Vector2i(-330, 36), Vector2i.ZERO))
	await _shot("10b_colors_popup")
	pop.hide()
	e.set_mode(Mode.SETTINGS)
	await _shot("11_settings")
	var music: OptionButton = e.inspector.current().get(&"music")
	music.show_popup()
	await _shot("11b_settings_music_list")
	music.get_popup().hide()
	e.back_button.pressed.emit()
	await _wait(0.6)
	await _shot("12_leave_confirm")
	for m in get_tree().root.get_children():
		if m is LeaveModal:
			m.call(&"close")
	e = await _open({"copy_of": "limoilou", "name": "Limoilou (copie)"})
	await _shot("12b_builtin_unsaved_copy")
	TrackLibrary.builtin_writable_override = true
	e = await _open({"track_id": "orsainville"})
	await _shot("13_builtin_developer_mode")
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	_wipe()
	DirAccess.remove_absolute(TrackIndex.path)
	TrackIndex.path = "user://track_index.cfg"
	print("editor_shots: done → ", dir)
	tree.quit()


func _open(params: Dictionary) -> Node:
	if not await Router.go(&"track_editor", params):
		push_error("editor_shots: cannot open the editor")
	await _wait(0.9)
	return get_tree().current_scene


## Geometric space of the [param number]-th corner.
func _corner_space(e: Node, number: int) -> int:
	var corners: Array[TrackCorner] = e.st.model.corners()
	return corners[clampi(number - 1, 0, corners.size() - 1)].geom_space


func _first_bleacher(e: Node) -> int:
	var items: Array[TrackDecor.Item] = e.ed.doc.decorations
	for i in items.size():
		if items[i].type == TrackDecor.BLEACHERS:
			return i
	return 0


func _shot(file_name: String) -> void:
	await _wait(0.5)
	var path := dir.path_join(file_name + ".png")
	await Ui.screenshot(self, path)
	print("shot ", path)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(SCRATCH):
		return
	for f in DirAccess.get_files_at(SCRATCH):
		DirAccess.remove_absolute(SCRATCH.path_join(f))
	DirAccess.remove_absolute(SCRATCH)
