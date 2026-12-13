extends RefCounted
## State of a TrackPicker without widgets: the two groups (built-in, then
## player tracks), the search filter, the selection and keyboard moves.
## Works on any number of tracks.
##
## [codeblock]
## var m := TrackPickerModel.new()      # const TrackPickerModel := preload(...)
## m.set_tracks(TrackLibrary.list(true))
## m.set_filter("lim")
## m.move(1)                             # next visible track
## [/codeblock]

## The search field appears from this many tracks.
const SEARCH_THRESHOLD := 7
const _ACCENTS := preload("res://track/track_store.gd")._ACCENTS

var tracks: Array[TrackInfo] = []
var filter_text := ""
var selected_id := ""


func set_tracks(infos: Array[TrackInfo]) -> void:
	tracks = infos.duplicate()
	if find(selected_id) == null:
		selected_id = ""


func set_filter(text: String) -> void:
	filter_text = text


## Visible tracks of one group, in library order (built-ins, then player tracks).
func group(is_builtin: bool) -> Array[TrackInfo]:
	var out: Array[TrackInfo] = []
	for t in tracks:
		if t.is_builtin == is_builtin and matches(t):
			out.append(t)
	return out


## Every visible track in display order (built-in group first).
func visible() -> Array[TrackInfo]:
	var out := group(true)
	out.append_array(group(false))
	return out


func visible_ids() -> Array[String]:
	var out: Array[String] = []
	for t in visible():
		out.append(t.id)
	return out


## Player tracks in the whole list (the filter aside): false = empty state.
func has_user_tracks() -> bool:
	for t in tracks:
		if not t.is_builtin:
			return true
	return false


func needs_search() -> bool:
	return tracks.size() >= SEARCH_THRESHOLD


func is_filtered() -> bool:
	return filter_text.strip_edges() != ""


## Name search, case and accent insensitive ("cote" finds "Côte-Nord").
func matches(info: TrackInfo) -> bool:
	var q := fold(filter_text)
	return q == "" or fold(info.name).contains(q)


func find(track_id: String) -> TrackInfo:
	for t in tracks:
		if t.id == track_id:
			return t
	return null


func selected() -> TrackInfo:
	return find(selected_id)


## Selects a known track (false and unchanged otherwise).
func select(track_id: String) -> bool:
	if find(track_id) == null:
		return false
	selected_id = track_id
	return true


## Moves the selection [param delta] steps among the visible tracks
## (clamped, no wrap); from nothing, goes to the first. Returns the new id.
func move(delta: int) -> String:
	var ids := visible_ids()
	if ids.is_empty():
		return selected_id
	var i := ids.find(selected_id)
	if i < 0:
		selected_id = ids[0] if delta >= 0 else ids[-1]
	else:
		selected_id = ids[clampi(i + delta, 0, ids.size() - 1)]
	return selected_id


## Keeps a visible selection after a filter change (first match otherwise).
func ensure_visible_selection() -> String:
	var ids := visible_ids()
	if not ids.is_empty() and not selected_id in ids:
		selected_id = ids[0]
	return selected_id


## Lower case, accents folded, letters and digits only ("Côte-Nord" -> "cotenord").
static func fold(text: String) -> String:
	var out := ""
	for ch in text.to_lower():
		var c: String = _ACCENTS.get(ch, ch)
		if c.length() > 1 or (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out
