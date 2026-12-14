extends "res://ui/screens/track_editor/inspector_base.gd"
## Réglages inspector: name, start Heat / Stress cards, default laps, the
## track's song (« Musique », every MusicCatalog song by title, its theme
## below; the editor screen plays the selected one), and which library the
## track belongs to (Officiel / Perso).

var name_edit: LineEdit
var heat: SpinBox
var stress: SpinBox
var laps: SpinBox
var music: OptionButton
var music_theme: Label
var kind: Label


func _build() -> void:
	var col := W.section(self, Txt.Editor.SETTINGS_TITLE, &"settings")
	col.add_child(Ui.label(Txt.Editor.NAME, &"", Look.FS_M))
	name_edit = LineEdit.new()
	name_edit.placeholder_text = Txt.Editor.NAME_PLACEHOLDER
	name_edit.max_length = TrackLibrary.MAX_NAME_LENGTH + 10
	name_edit.text_changed.connect(_on_name)
	W.release_on_submit(name_edit)
	col.add_child(name_edit)
	heat = W.spin(0, TrackDocument.MAX_START_HEAT, 1.0, _on_int.bind("start_heat"))
	col.add_child(W.row(Txt.Editor.START_HEAT, heat))
	stress = W.spin(0, TrackDocument.MAX_START_STRESS, 1.0, _on_int.bind("start_stress"))
	col.add_child(W.row(Txt.Editor.START_STRESS, stress))
	laps = W.spin(TrackDocument.MIN_LAPS, TrackDocument.MAX_LAPS, 1.0, _on_int.bind("default_laps"))
	col.add_child(W.row(Txt.Editor.DEFAULT_LAPS, laps))
	col.add_child(HSeparator.new())
	col.add_child(Ui.label(Txt.Music.LABEL, &"", Look.FS_M))
	music = OptionButton.new()
	music.tooltip_text = Txt.Music.EDITOR_HINT
	for id in MusicCatalog.SONGS:
		music.add_item(Txt.Music.title(id))
	music.item_selected.connect(_on_music)
	col.add_child(music)
	music_theme = Ui.label("", &"Caption")
	music_theme.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(music_theme)
	col.add_child(HSeparator.new())
	kind = Ui.label("", &"Muted")
	kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(kind)


func _sync() -> void:
	if name_edit.text != ed.doc.name and not name_edit.has_focus():
		name_edit.text = ed.doc.name
	heat.set_value_no_signal(ed.doc.start_heat)
	stress.set_value_no_signal(ed.doc.start_stress)
	laps.set_value_no_signal(ed.doc.default_laps)
	var song := ed.song()
	music.select(MusicCatalog.SONGS.find(song))
	music.disabled = ed.read_only
	music_theme.text = Txt.Music.theme(song)
	var builtin := ed.is_builtin()
	kind.text = "%s : %s\n%s" % [Txt.Editor.KIND, Txt.Tracks.kind_badge(builtin), Txt.Tracks.kind_tooltip(builtin)]


func _on_name(text: String) -> void:
	if edit(&"name"):
		ed.doc.name = text.strip_edges()
		ed.notify(TrackEditorDoc.META)


func _on_int(value: float, field: String) -> void:
	if edit(StringName(field)):
		ed.doc.set(field, int(value))
		ed.notify(TrackEditorDoc.META)


func _on_music(index: int) -> void:
	if index >= 0 and index < MusicCatalog.SONGS.size() and edit(&"music"):
		ed.doc.music = String(MusicCatalog.SONGS[index])
		ed.notify(TrackEditorDoc.META)
