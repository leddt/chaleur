extends RefCounted
## Which song a screen plays (audio/README.md "Songs"): menus, setup, lobby
## and « Circuits » the main theme; race-side screens (race, Garage, results)
## the song of the match's track, so online clients hear the host's choice.


## The match's song (its track's "music" or the track id's default); the main
## theme without a match.
static func race_song() -> StringName:
	if Session.has_match() and Session.track_model() != null:
		return MusicCatalog.for_track(Session.track_id, Session.track_model().document)
	return MusicCatalog.MAIN_THEME


## Plays [param song] in [param ctx] (same song: only the mix changes, on the
## next bar). An empty [param song] keeps whatever plays (Options, Comment jouer).
static func play(song: StringName, ctx: StringName) -> void:
	var music := _music()
	if music == null or not music.has_method(&"request"):
		return
	if song == &"":
		music.call(&"set_context", ctx)
	else:
		music.call(&"request", song, ctx)


## Starts loading [param song] in the background (the next screen plays it).
static func prefetch(song: StringName) -> void:
	var music := _music()
	if music != null and music.has_method(&"prefetch"):
		music.call(&"prefetch", song)


## Quits through Music.quit_game: the music stops and the audio thread drops its
## playbacks before the tree quits (no streams leaked at exit).
static func quit_game(exit_code: int = 0) -> void:
	var music := _music()
	if music != null and music.has_method(&"quit_game"):
		music.call(&"quit_game", exit_code)
	else:
		(Engine.get_main_loop() as SceneTree).quit(exit_code)


static func _music() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"Music") if tree != null else null
