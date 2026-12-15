extends RefCounted
## Which TrackModel a match runs on, and which track document travels with it.
## Built-in tracks are referenced by id (every install ships them). A player
## track ("user:…") travels as its document: in the save (resume works even
## if the file was edited or deleted since) and to online clients (they never
## need the file). A built-in track also travels as its document when this
## build may edit built-ins (developer mode: the file may differ from the one
## other installs ship). Stateless helpers for Session.


## {"model": TrackModel, "error": ""} for a new local / hosted race; errors
## "track" (missing / invalid) and "track_unplayable" (TrackValidator errors).
static func for_start(track_id: String) -> Dictionary:
	var model := TrackLibrary.load(track_id)
	if model == null:
		return {"model": null, "error": "track"}
	if TrackValidator.has_errors(TrackValidator.check_model(model)):
		return {"model": null, "error": "track_unplayable"}
	return {"model": model, "error": ""}


## The document to embed / send for [param model]: {} for a built-in track
## (every install has it), unless built-ins are editable here.
static func document_of(track_id: String, model: TrackModel) -> Dictionary:
	if model == null:
		return {}
	if TrackLibrary.is_user_id(track_id) or TrackLibrary.can_write_builtin():
		return model.document
	return {}


## Track of a decoded save ([param track_doc]: the embedded document, {} if
## none). The embedded document first (the race was played on that geometry;
## a local save is trusted, so no network guard), else the file only when
## nothing is embedded; neither → "track_missing". Built-in: by id.
static func for_resume(track_id: String, track_doc: Dictionary) -> Dictionary:
	if not track_doc.is_empty():
		var embedded := TrackLibrary.from_document(track_doc, track_id) if TrackDocument.is_valid(track_doc) else null
		if embedded != null:
			return {"model": embedded, "error": ""}
		# Never fall back to a file that may hold another geometry.
		return {"model": null, "error": "track"}
	var model := TrackLibrary.load(track_id)
	if model != null:
		return {"model": model, "error": ""}
	if TrackLibrary.is_user_id(track_id) and not FileAccess.file_exists(TrackLibrary.path_for(track_id)):
		return {"model": null, "error": "track_missing"}
	return {"model": null, "error": "track"}


## Client side of START / SYNC: a player track must come with its document
## (untrusted: TrackDocGuard); a built-in one uses the host's document when
## sent (developer host), else is loaded locally. Null if refused.
static func for_client(track_id: String, track_doc: Variant) -> TrackModel:
	if not TrackLibrary.is_valid_id(track_id):
		return null
	if TrackLibrary.is_user_id(track_id):
		return TrackLibrary.from_remote(track_doc, track_id)
	if track_doc is Dictionary and not (track_doc as Dictionary).is_empty():
		return TrackLibrary.from_remote(track_doc, track_id)
	return TrackLibrary.load(track_id)
