extends GutTest
## The track's song in the editor: « Musique » lists every song, the choice is
## an undoable edit saved in the document, the editor plays the selected song
## at once (soft mix) and menus bring the main theme back.

const Scene := preload("res://ui/screens/track_editor.tscn")
const TracksScene := preload("res://ui/screens/tracks.tscn")
const Mode := TrackEditorState.Mode
const SCRATCH := "user://test_editor_music"

var _screen: Node
var _changer: Callable
var _fade := 0.0


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false
	TrackLibrary.clear_cache()
	_changer = Router.scene_changer
	_fade = Router.transition_seconds
	Router.transition_seconds = 0.0
	Router.scene_changer = func(_s: PackedScene) -> Error: return OK
	Music.shutdown()


func after_each() -> void:
	if is_instance_valid(_screen):
		_screen.queue_free()
	await wait_physics_frames(2)
	Router._history.clear()
	Router.current_route = &""
	Router._params = {}
	Router.scene_changer = _changer
	Router.transition_seconds = _fade
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()
	Music.shutdown()
	_wipe()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute(SCRATCH.path_join(f))
		DirAccess.remove_absolute(SCRATCH)


func _open(params: Dictionary) -> Node:
	Router.current_route = &"tracks"
	Router._params = {}
	await Router.go(&"track_editor", params)
	_screen = Scene.instantiate()
	add_child(_screen)
	await wait_physics_frames(3)
	return _screen


func _pick(e: Node, song: StringName) -> void:
	e.set_mode(Mode.SETTINGS)
	await wait_physics_frames(1)
	var option: OptionButton = e.inspector.current().get(&"music")
	var index := MusicCatalog.SONGS.find(song)
	option.select(index)
	option.item_selected.emit(index)
	await wait_physics_frames(2)


func test_new_track_defaults_to_paddock_and_plays_it_softly() -> void:
	var e := await _open({"new": true})
	assert_eq(e.ed.doc.music, String(MusicCatalog.NEW_TRACK_SONG))
	assert_eq(Music.current_song_id, MusicCatalog.NEW_TRACK_SONG)
	assert_eq(Music.current_context, e.EDIT_MUSIC_CONTEXT)


func test_music_choice_lists_every_song_and_selects_the_current_one() -> void:
	var e := await _open({"copy_of": "orsainville", "name": "Orsainville (copie)"})
	e.set_mode(Mode.SETTINGS)
	await wait_physics_frames(1)
	var option: OptionButton = e.inspector.current().get(&"music")
	assert_eq(option.item_count, MusicCatalog.SONGS.size())
	for i in MusicCatalog.SONGS.size():
		assert_eq(option.get_item_text(i), Txt.Music.title(MusicCatalog.SONGS[i]))
	assert_eq(option.selected, MusicCatalog.SONGS.find(&"grille_de_depart"), "the copy keeps its source's song")
	assert_eq(e.inspector.current().get(&"music_theme").text, Txt.Music.theme(&"grille_de_depart"))
	assert_eq(Music.current_song_id, &"grille_de_depart")


func test_choice_is_undoable_saved_and_played_live() -> void:
	var e := await _open({"copy_of": "limoilou", "name": "Limoilou (copie)"})
	assert_eq(Music.current_song_id, &"reel_du_pilote")
	await _pick(e, &"ligne_droite")
	assert_eq(e.ed.doc.music, "ligne_droite")
	assert_eq(Music.current_song_id, &"ligne_droite", "switches at once (next bar)")
	assert_true(e.ed.can_undo())
	e.undo()
	await wait_physics_frames(2)
	assert_eq(e.ed.doc.music, "reel_du_pilote")
	assert_eq(Music.current_song_id, &"reel_du_pilote")
	e.redo()
	await wait_physics_frames(2)
	assert_eq(Music.current_song_id, &"ligne_droite")
	assert_true(e.save())
	var saved := TrackLibrary.read_document(e.ed.track_id)
	assert_eq(saved.get("music"), "ligne_droite")
	assert_eq(TrackLibrary.info(e.ed.track_id).music, &"ligne_droite")
	assert_false(e.ed.is_dirty())


func test_read_only_builtin_cannot_change_its_song() -> void:
	var e := await _open({"track_id": "limoilou"})
	e.set_mode(Mode.SETTINGS)
	await wait_physics_frames(1)
	assert_true((e.inspector.current().get(&"music") as OptionButton).disabled)
	assert_eq(Music.current_song_id, &"reel_du_pilote")


func test_circuits_manager_plays_the_main_theme_and_shows_the_song() -> void:
	Music.request(&"paddock_74", &"lobby", true)
	Router.current_route = &"tracks"
	Router._params = {"track_id": "orsainville"}
	_screen = TracksScene.instantiate()
	add_child(_screen)
	await wait_physics_frames(3)
	assert_eq(Music.current_song_id, MusicCatalog.MAIN_THEME)
	assert_eq(Music.current_context, &"menu")
	var found := false
	for l in _screen.find_children("*", "Label", true, false):
		if (l as Label).text == Txt.Music.detail_line(&"grille_de_depart"):
			found = true
	assert_true(found, "« Musique : Grille de départ » in the detail panel")
