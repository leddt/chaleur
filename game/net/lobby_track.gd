extends RefCounted
## The lobby's track on the host (net_host.gd): only a playable track can be
## chosen (MatchTrack rules, same as Session.start_host), and the lobby view
## carries its name and, for a player track, its document so clients preview
## it without the file.

const MatchTrack := preload("res://session/match_track.gd")


## Sets the lobby's track to [param track_id]. "" or "track" (missing /
## invalid) / "track_unplayable" (validator errors); the lobby then keeps its track.
static func choose(lobby: RefCounted, track_id: String) -> String:
	var picked := MatchTrack.for_start(track_id)
	var err := str(picked["error"])
	if err == "":
		apply(lobby, track_id, picked["model"])
	return err


## Shows [param model] as the lobby's track.
static func apply(lobby: RefCounted, track_id: String, model: TrackModel) -> void:
	lobby.track_id = track_id
	lobby.track_name = model.name
	lobby.track_doc = MatchTrack.document_of(track_id, model)
