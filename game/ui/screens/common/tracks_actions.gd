extends RefCounted
## What the track manager (« Circuits ») can do with a track, without
## widgets: which actions are allowed (French reason when not), duplicate,
## rename, delete, the editor route, and the quick « Essayer » race.
## Built-in tracks are never renamed nor deleted; they are edited in place
## only when TrackLibrary.can_write_builtin() (sources), otherwise an
## unsaved player copy opens instead.

const SetupModel := preload("res://ui/screens/common/setup_model.gd")
const EDITOR_ROUTE := &"track_editor"
const TRY_BOTS := 3

## Test hook: replaces Router.can_go(EDITOR_ROUTE) when not null.
static var editor_available_override: Variant = null


static func editor_available() -> bool:
	if editor_available_override != null:
		return bool(editor_available_override)
	return Router.can_go(EDITOR_ROUTE)


## "edit" (open this file) or "copy" (duplicate first: read-only built-in).
static func edit_mode(info: TrackInfo) -> String:
	return "edit" if not info.is_builtin or TrackLibrary.can_write_builtin() else "copy"


## "" when « Modifier » is allowed, else the French reason.
static func edit_blocker(info: TrackInfo) -> String:
	if info == null:
		return Txt.Tracks.MANAGER_NONE_SELECTED
	return "" if editor_available() else Txt.Tracks.MANAGER_NO_EDITOR


static func rename_blocker(info: TrackInfo) -> String:
	if info == null:
		return Txt.Tracks.MANAGER_NONE_SELECTED
	return Txt.Tracks.error("builtin_readonly") if info.is_builtin else ""


static func delete_blocker(info: TrackInfo) -> String:
	if info == null:
		return Txt.Tracks.MANAGER_NONE_SELECTED
	return Txt.Tracks.MANAGER_BUILTIN_DELETE if info.is_builtin else ""


static func try_blocker(info: TrackInfo) -> String:
	if info == null:
		return Txt.Tracks.MANAGER_NONE_SELECTED
	return "" if info.playable else Txt.Tracks.UNPLAYABLE_TOOLTIP


## Copies a track as a player track named "<name> (copie)" (then "(copie 2)"…).
## Returns the new id ("" + TrackLibrary.last_error).
static func duplicate_track(info: TrackInfo) -> String:
	return TrackLibrary.duplicate_track(info.id, TrackLibrary.unique_name(info.name, Txt.Tracks.COPY_SUFFIX))


## "" when renamed, else the French error.
static func rename(info: TrackInfo, new_name: String) -> String:
	if info.is_builtin:
		return Txt.Tracks.error("builtin_readonly")
	if new_name.strip_edges() == info.name:
		return ""
	return "" if TrackLibrary.rename(info.id, new_name) else Txt.Tracks.error(TrackLibrary.last_error)


## "" when deleted, else the French error.
static func delete(info: TrackInfo) -> String:
	if info.is_builtin:
		return Txt.Tracks.MANAGER_BUILTIN_DELETE
	return "" if TrackLibrary.delete_user(info.id) else Txt.Tracks.error(TrackLibrary.last_error)


## Route params of the editor for a new track.
static func new_params() -> Dictionary:
	return {"new": true}


## {"params": editor route params} or {"error": French text}. A read-only
## built-in opens as an unsaved copy ("<name> (copie)"): nothing is written
## until the player saves it, so leaving at once leaves no file behind.
static func edit_target(info: TrackInfo) -> Dictionary:
	var why := edit_blocker(info)
	if why != "":
		return {"error": why}
	if edit_mode(info) == "edit":
		return {"params": {"track_id": info.id}}
	return {"params": {"copy_of": info.id, "name": TrackLibrary.unique_name(info.name, Txt.Tracks.COPY_SUFFIX)}}


## The « Essayer » seats: the player's last local identity (first human of
## Settings.last_seats, else the default name) and three computers.
static func try_model(info: TrackInfo, last_seats: Array) -> SetupModel:
	var m := SetupModel.new()
	m.load_seats(last_seats)
	var me: Dictionary = {}
	for s in m.seats:
		if s["kind"] == "human":
			me = s
			break
	if me.is_empty():
		me = m.seats[0]
	m.seats = [SetupModel._seat(str(me["name"]), int(me["color_index"]), "human", SeatInfo.BALANCED)]
	for i in TRY_BOTS:
		m.add_seat()
	m.set_track(info.id, info.default_laps)
	m.garage_mode = "off"
	return m


## Starts the throwaway quick race (never touches the save). "" or a
## Session error key (Txt.reason / Txt.Tracks.error).
static func start_try(info: TrackInfo, last_seats: Array) -> String:
	var why := try_blocker(info)
	if why != "":
		return "track_unplayable"
	var m := try_model(info, last_seats)
	if Session.has_match():
		Session.end_match()
	if not Session.start_local(m.build_config(), info.id, m.build_seats(), false):
		return Session.last_error
	return ""
