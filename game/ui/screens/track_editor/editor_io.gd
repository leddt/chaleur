extends RefCounted
## Saving and racing from the editor: Enregistrer (player file, or the
## built-in file in developer mode), Copie (new player track), Essayer
## (save, then a quick throwaway local race on this track).

const ValidationPanel := preload("res://ui/screens/track_editor/validation_panel.gd")
const NAME_KEYS: Array[String] = ["name_empty", "name_too_long", "name_taken"]


## Why the track cannot be saved now ("" = it can). [param issues]: fresh validation.
static func save_block(ed: TrackEditorDoc, issues: Array[Dictionary]) -> String:
	if ed.read_only:
		return Txt.Editor.READ_ONLY_REASON
	var err := ValidationPanel.first_error(issues)
	return Txt.Editor.FIX_FIRST % err if err != "" else ""


## Why a copy cannot be made (name problems do not matter: the copy gets its own name).
static func copy_block(issues: Array[Dictionary]) -> String:
	var rules: Array[Dictionary] = []
	for issue in issues:
		if not str(issue.get("key", "")) in NAME_KEYS:
			rules.append(issue)
	var err := ValidationPanel.first_error(rules)
	return Txt.Editor.FIX_FIRST % err if err != "" else ""


## Saves in place; toasts the outcome on [param host]. True on success.
static func save(host: Node, ed: TrackEditorDoc, issues: Array[Dictionary]) -> bool:
	var block := save_block(ed, issues)
	if block != "":
		KitToast.show_on(host, block, &"warning")
		return false
	var id := ""
	if ed.is_builtin():
		id = TrackLibrary.save_builtin(ed.to_dict(), ed.track_id)
	else:
		id = TrackLibrary.save_user(ed.to_dict(), ed.doc.name, ed.track_id)
	if id == "":
		KitToast.show_on(host, Txt.Tracks.error(TrackLibrary.last_error), &"danger")
		return false
	var was_builtin := ed.is_builtin()
	ed.track_id = id
	ed.mark_saved()
	ed.notify(TrackEditorDoc.META)
	KitToast.show_on(host, Txt.Editor.SAVED_BUILTIN if was_builtin else Txt.Editor.SAVED, &"success")
	return true


## Saves a copy as a new player track and keeps editing the copy. On a
## read-only built-in (« Dupliquer pour modifier »): an unsaved copy, nothing
## written until Enregistrer.
static func save_copy(host: Node, ed: TrackEditorDoc, issues: Array[Dictionary]) -> bool:
	var base := ed.doc.name if ed.doc.name != "" else Txt.Tracks.NEW_TRACK_NAME
	var copy_name := TrackLibrary.unique_name(base, Txt.Tracks.COPY_SUFFIX)
	if ed.read_only:
		ed.detach_as_copy(copy_name)
		KitToast.show_on(host, Txt.Editor.COPY_READY % copy_name, &"info")
		return true
	var block := copy_block(issues)
	if block != "":
		KitToast.show_on(host, block, &"warning")
		return false
	var data := ed.to_dict()
	data["name"] = copy_name
	var id := TrackLibrary.save_user(data, copy_name, "")
	if id == "":
		KitToast.show_on(host, Txt.Tracks.error(TrackLibrary.last_error), &"danger")
		return false
	ed.doc.name = copy_name
	ed.rebind(id)
	KitToast.show_on(host, Txt.Editor.SAVED_COPY % copy_name, &"success")
	return true


## Saves if needed, then starts a quick local race (not saved, garage off).
static func try_race(host: Node, ed: TrackEditorDoc, issues: Array[Dictionary]) -> bool:
	if ed.is_new() or (ed.is_dirty() and not ed.read_only):
		if not save(host, ed, issues):
			return false
	elif TrackValidator.has_errors(issues):
		KitToast.show_on(host, save_block(ed, issues), &"warning")
		return false
	var config := RaceConfig.make([], 0, randi_range(1, 0x7fffffff))
	if not Session.start_local(config, ed.track_id, try_seats(), false):
		KitToast.show_on(host, Txt.Editor.TRY_FAILED % Txt.reason(Session.last_error), &"danger")
		return false
	Router.go(Session.entry_route())
	return true


## The player's last seats (setup screen), else one driver and two bots.
static func try_seats() -> Array[SeatInfo]:
	var seats := SeatInfo.list_from_dicts(Settings.last_seats)
	if not seats.is_empty():
		return seats
	var out: Array[SeatInfo] = [SeatInfo.human(Txt.Editor.TRY_DRIVER, 0)]
	for i in Txt.Editor.TRY_BOTS.size():
		out.append(SeatInfo.bot(Txt.Editor.TRY_BOTS[i], i + 1))
	return out


## A free name for a new track ("Nouveau circuit", "Nouveau circuit 2"…).
static func new_track_name() -> String:
	var base := Txt.Tracks.NEW_TRACK_NAME
	var n := 1
	var candidate := base
	while TrackLibrary.name_error(candidate) != "" and n < 999:
		n += 1
		candidate = "%s %d" % [base, n]
	return candidate
