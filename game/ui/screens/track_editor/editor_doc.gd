class_name TrackEditorDoc
extends RefCounted
## The track being edited: a TrackDocument plus where it is saved, whether it
## may be edited, snapshot undo / redo and the "unsaved changes" state.
##
## Every edit: [method checkpoint] (once per gesture), mutate [member doc],
## then [method notify] with what changed. Drags call [method begin_gesture]
## on press, [method notify] on motion and [method end_gesture] on release:
## the undo step is recorded only if the gesture changed something (a plain
## selection click keeps the redo history).
##
## [codeblock]
## var ed := TrackEditorDoc.open("user:ma_piste")      # or TrackEditorDoc.create_new(name)
## if ed.checkpoint():
##     ed.doc.start_heat = 4
##     ed.notify(TrackEditorDoc.META)
## ed.undo()
## [/codeblock]

## What an edit touched (the screen refreshes only what is needed).
signal changed(kind: StringName)

## Spline, segmentation, start line, corners, flips: rebuild the model.
const GEOMETRY := &"geometry"
## Kerbs: repaint the road markings (the model is rebuilt too, it owns them).
const KERBS := &"kerbs"
const DECOR := &"decor"
## Colours and ground theme: repaint the layers.
const STYLE := &"style"
## Name, start cards, laps: no repaint.
const META := &"meta"
## The whole document was replaced (undo / redo / save as copy).
const ALL := &"all"
const MAX_HISTORY := 120
## Consecutive edits with the same tag within this delay share one undo step.
const COALESCE_MS := 1200

var doc: TrackDocument
## "" for a track never saved; "user:x" or a built-in id.
var track_id := ""
## Built-in track opened by a player: look, do not touch.
var read_only := false
## Unsaved copy (open_copy): the id it was copied from.
var copy_of := ""

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _saved := ""
var _last_tag := &""
var _last_tag_ms := 0
var _gesture_start := ""
var _gesture_snapshot: Dictionary = {}
## Bumped by every edit / undo / redo / save: is_dirty() serializes once per revision.
var _revision := 0
var _dirty_revision := -1
var _dirty := false


## Opens a track file; null if it is missing or invalid.
static func open(id: String) -> TrackEditorDoc:
	var parsed := TrackDocument.parse(TrackLibrary.read_document(id))
	if parsed == null:
		return null
	var ed := TrackEditorDoc.new()
	ed.doc = parsed
	ed.track_id = id
	ed.read_only = TrackLibrary.is_builtin_id(id) and not TrackLibrary.can_write_builtin()
	ed.mark_saved()
	return ed


## A new unsaved track (v1 default oval, MusicCatalog.NEW_TRACK_SONG).
static func create_new(track_name: String) -> TrackEditorDoc:
	var fresh := TrackDocument.create_default(track_name)
	fresh.music = String(MusicCatalog.NEW_TRACK_SONG)
	return _unsaved(fresh)


## An unsaved player copy of [param id] named [param copy_name] (« Dupliquer
## pour modifier »): nothing is written until Enregistrer / Essayer. Null if
## the source is missing or invalid.
static func open_copy(id: String, copy_name: String) -> TrackEditorDoc:
	var parsed := TrackDocument.parse(TrackLibrary.read_document(id))
	if parsed == null:
		return null
	parsed.name = copy_name
	_keep_song(parsed, id)
	var ed := _unsaved(parsed)
	ed.copy_of = id
	return ed


static func _unsaved(parsed: TrackDocument) -> TrackEditorDoc:
	var ed := TrackEditorDoc.new()
	ed.doc = parsed
	ed._saved = ""  # never saved: always "dirty"
	return ed


## A copy gets a new id: pin its source's song (the id's default would differ).
static func _keep_song(parsed: TrackDocument, source_id: String) -> void:
	parsed.music = String(MusicCatalog.for_track(source_id, parsed.to_dict()))


## The song this track plays (its "music", else the id's stable default).
func song() -> StringName:
	return MusicCatalog.for_track(track_id, {"music": doc.music})


func is_builtin() -> bool:
	return track_id != "" and not TrackLibrary.is_user_id(track_id)


func is_new() -> bool:
	return track_id == ""


## The JSON document (what is saved).
func to_dict() -> Dictionary:
	return doc.to_dict()


func is_dirty() -> bool:
	if _dirty_revision != _revision:
		_dirty_revision = _revision
		_dirty = _saved != _json()
	return _dirty


func mark_saved() -> void:
	_saved = _json()
	_revision += 1


## Records an undo step before an edit; false (nothing may change) when read-only.
## A non-empty [param tag] merges quick repeats (typing, colour drags).
## Inside a gesture the gesture's own step covers the edit.
func checkpoint(tag: StringName = &"") -> bool:
	if read_only:
		return false
	_revision += 1
	if in_gesture():
		return true
	var now := Time.get_ticks_msec()
	if tag != &"" and tag == _last_tag and now - _last_tag_ms < COALESCE_MS and not _undo.is_empty():
		_last_tag_ms = now
		return true
	_last_tag = tag
	_last_tag_ms = now
	_push(_undo, to_dict())
	_redo.clear()
	return true


## Starts a drag: one undo step for the whole gesture, recorded at the end
## only if something changed. False when read-only.
func begin_gesture() -> bool:
	if read_only:
		return false
	_gesture_snapshot = to_dict()
	_gesture_start = JSON.stringify(_gesture_snapshot)
	return true


## Ends a drag: records its undo step (and clears redo) only if it changed the document.
func end_gesture(kind: StringName) -> void:
	if _gesture_start == "":
		return
	if _gesture_start != _json():
		_push(_undo, _gesture_snapshot)
		_redo.clear()
		_last_tag = &""
	_gesture_start = ""
	_gesture_snapshot = {}
	_revision += 1
	changed.emit(kind)


func in_gesture() -> bool:
	return _gesture_start != ""


## Tells listeners what an edit changed.
func notify(kind: StringName) -> void:
	_revision += 1
	changed.emit(kind)


func can_undo() -> bool:
	return not read_only and not in_gesture() and not _undo.is_empty()


func can_redo() -> bool:
	return not read_only and not in_gesture() and not _redo.is_empty()


func undo() -> bool:
	return _step(_undo, _redo)


func redo() -> bool:
	return _step(_redo, _undo)


## Same document under a new identity (after "save as copy").
func rebind(id: String) -> void:
	track_id = id
	read_only = false
	mark_saved()
	changed.emit(ALL)


## Turns a read-only built-in into an unsaved player copy named
## [param copy_name] (« Dupliquer pour modifier »): written on Enregistrer.
func detach_as_copy(copy_name: String) -> void:
	copy_of = track_id
	_keep_song(doc, track_id)
	track_id = ""
	read_only = false
	doc.name = copy_name
	_saved = ""
	_undo.clear()
	_redo.clear()
	_revision += 1
	changed.emit(ALL)


## Undo / redo are refused during a drag (the tool still holds the old document).
func _step(from: Array[Dictionary], to: Array[Dictionary]) -> bool:
	if read_only or in_gesture() or from.is_empty():
		return false
	var restored := TrackDocument.parse(from.pop_back())
	if restored == null:
		return false
	_push(to, to_dict())
	doc = restored
	_last_tag = &""
	_revision += 1
	changed.emit(ALL)
	return true


func _push(stack: Array[Dictionary], snapshot: Dictionary) -> void:
	stack.append(snapshot)
	if stack.size() > MAX_HISTORY:
		stack.pop_front()


func _json() -> String:
	return JSON.stringify(to_dict())
