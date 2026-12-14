class_name TrackInfo
extends RefCounted

## Summary of a track for pickers (TrackLibrary.list()).

var id: String
## Display name (the document's `name`, else the id).
var name: String
## Shipped track (res://assets/tracks, read-only for players); false = player track.
var is_builtin: bool
## File path (res:// or user://).
var path: String
## File modification time (unix seconds; 0 if unknown, e.g. inside an export pack).
var modified: int
## Changes each time this summary is rebuilt (a save, another file version):
## caches keyed on it (thumbnails) never show an old version.
var revision: int
var default_laps: int
var space_count: int
var corner_count: int
## Song its races play (MusicCatalog.for_track: the "music" key, else the id's default).
var music: StringName
## No TrackValidator error: can be raced (race pickers list only these).
var playable: bool
## TrackValidator.check_model issues ({key, severity, detail}).
var issues: Array[Dictionary] = []
