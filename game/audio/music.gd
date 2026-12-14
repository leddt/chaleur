extends Node
## Persistent dynamic music (autoload `Music`).
##
## Screens request a semantic context with [method set_context]; all stems of
## the song keep looping in lock-step and only their levels change. Level
## changes start on the next bar line and fade in linear amplitude. Song
## changes crossfade two decks with an equal-power curve. Volume and mute come
## from the `Music` bus (driven by Settings; a -1 dB hard limiter guards it).
## Stingers duck the music by STINGER_DUCK_DB while they play. Songs load on
## demand from the library (see DynamicMusicLibrary).

## Contexts every song must provide (validated by tests).
const CONTEXTS: Array[StringName] = [
	&"menu", &"lobby", &"garage", &"race_calm", &"race_tense", &"final_lap", &"final_lap_calm", &"podium",
]
## Started by [method set_context] when nothing plays yet.
const DEFAULT_SONG := MusicCatalog.MAIN_THEME
const LIBRARY: DynamicMusicLibrary = preload("res://audio/music/library.tres")
const BUS := &"Music"
const SILENCE_DB := -80.0
## A bar line closer than this is treated as "now" instead of waiting a full bar.
const BAR_SNAP_SECONDS := 0.03
## The music dips under a stinger: fast attack, held while it plays, released over a bar.
const STINGER_DUCK_DB := -6.0
const STINGER_DUCK_ATTACK := 0.05
## Quitting waits this long after shutdown() so the audio thread drops the playbacks.
const QUIT_DRAIN_SECONDS := 0.1

## Song and context currently requested (empty until the first request). The
## song may still be pending: it starts on the next bar line of the one heard.
var current_song_id: StringName
var current_context: StringName

var _decks: Array[MusicDeck] = []
var _active := -1
var _stinger_player: AudioStreamPlayer
var _deck_tween: Tween
var _duck_tween: Tween
var _duck_db := 0.0
## Stinger waiting for its bar line (only the generation is bound in the timer,
## so a stinger pending at quit does not keep its stream alive).
var _scheduled_stinger: AudioStream
## Bumped by every change; a stale bar-scheduled callback then does nothing.
var _mix_generation := 0
var _stinger_generation := 0
var _song_generation := 0
## Song requested to start on the next bar line of the one playing (and its context).
var _pending: DynamicMusicSong
var _pending_context: StringName


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for index in 2:
		var deck := MusicDeck.new()
		deck.name = "Deck%d" % index
		deck.bus = BUS
		add_child(deck)
		_decks.append(deck)
	_stinger_player = AudioStreamPlayer.new()
	_stinger_player.name = "Stinger"
	_stinger_player.bus = BUS
	add_child(_stinger_player)


## Stops everything and drops the streams (quit, tests): playbacks still in
## the audio server would otherwise keep the stem copies alive at exit.
func shutdown() -> void:
	_cancel_pending()
	_mix_generation += 1
	_stinger_generation += 1
	if _deck_tween != null:
		_deck_tween.kill()
		_deck_tween = null
	_set_duck(0.0)
	_scheduled_stinger = null
	for deck in _decks:
		deck.release()
	if _stinger_player != null:
		_stinger_player.stop()
		_stinger_player.stream = null
	_active = -1
	if _duck_tween != null:
		_duck_tween.kill()
		_duck_tween = null
	current_song_id = &""
	current_context = &""


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		shutdown()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and _quit_accepted():
		shutdown()


## Quits the game cleanly: stops the music, lets the audio thread drop the
## playbacks (else they leak at exit), then quits with [param exit_code].
func quit_game(exit_code: int = 0) -> void:
	shutdown()
	await get_tree().create_timer(QUIT_DRAIN_SECONDS, true, false, true).timeout
	get_tree().quit(exit_code)


## Starts loading [param song_id] in the background (the next screen will play it).
func prefetch(song_id: StringName) -> void:
	if song_id != current_song_id:
		LIBRARY.prefetch(song_id)


## The track editor may veto the window close: keep playing if the player stays.
func _quit_accepted() -> bool:
	return not is_inside_tree() or get_tree().is_auto_accept_quit()


## Switches the current song to `context` (one of [constant CONTEXTS]); starts the
## default song if nothing plays yet. The fade starts on the next bar line
## unless `immediate`.
func set_context(context: StringName, immediate: bool = false) -> void:
	if _active < 0:
		request(DEFAULT_SONG, context, immediate)
		return
	if _pending != null:
		_pending_context = context
		current_context = context
		return
	if context == current_context:
		return
	var deck := _decks[_active]
	var song := deck.song
	var mix := song.find_mix(context)
	if mix == null:
		push_warning("Music: song %s has no %s mix; using %s" % [song.id, context, song.default_context])
		context = song.default_context
		mix = song.find_mix(context)
	current_context = context
	var duration := mix.transition_seconds if mix.transition_seconds >= 0.0 else song.default_transition_seconds
	_mix_generation += 1
	if immediate:
		deck.apply_mix(mix, 0.0)
	else:
		_on_next_bar(_apply_scheduled_mix.bind(_mix_generation, deck, mix, duration))


## Plays `song_id` in `context`. Re-requesting the active song only changes its
## mix and keeps the playback position (music persists across screens). A new
## song starts on the next bar line of the current one (equal-power crossfade),
## at once when nothing plays or `immediate`.
func request(song_id: StringName, context: StringName, immediate: bool = false) -> void:
	if song_id == current_song_id and (_active >= 0 or _pending != null):
		set_context(context, immediate)
		return
	var song := LIBRARY.find_song(song_id)
	if song == null:
		push_error("Music: unknown song %s" % song_id)
		return
	var errors := song.validation_errors()
	if not errors.is_empty():
		push_error("Music: invalid song %s: %s" % [song_id, "; ".join(errors)])
		return
	_cancel_pending()
	if _active >= 0 and _decks[_active].song == song:
		# Back to the song still heard before a pending switch happened.
		current_song_id = song.id
		current_context = &""
		set_context(context, immediate)
		return
	if _active < 0 or immediate:
		_start_song(song, context, immediate)
		return
	_pending = song
	_pending_context = context
	current_song_id = song.id
	current_context = context
	_song_generation += 1
	_on_next_bar(_start_pending.bind(_song_generation))


## Plays the current song's stinger `id` (e.g. &"final_lap", &"victory") from the
## next bar line, ducking the music under it. A song waiting for that bar line
## (pending switch) plays its own stinger, in its key and tempo. Returns false if
## no song plays or the stinger is unknown.
func play_stinger(id: StringName) -> bool:
	if _active < 0:
		return false
	var song := _pending if _pending != null else _decks[_active].song
	var stream: AudioStream = song.stingers.get(id)
	if stream == null:
		push_warning("Music: unknown stinger %s" % id)
		return false
	_stinger_generation += 1
	_scheduled_stinger = stream
	_on_next_bar(_start_stinger.bind(_stinger_generation))
	return true


## Seconds until the next bar line of what is being heard (0 when silent).
func seconds_to_next_bar() -> float:
	if _active < 0 or not _decks[_active].playing:
		return 0.0
	var deck := _decks[_active]
	var heard := deck.get_playback_position() + AudioServer.get_time_since_last_mix() \
		- AudioServer.get_output_latency()
	var bar := deck.song.bar_seconds()
	return bar - fposmod(heard, bar)


## Bar length of the song being heard (2 s when silent).
func bar_seconds() -> float:
	return _decks[_active].song.bar_seconds() if _active >= 0 else 2.0


## Linear gain of each stem of the active song (for debugging/tests).
func stem_gains() -> PackedFloat32Array:
	return _decks[_active].current_gains() if _active >= 0 else PackedFloat32Array()


func _start_song(song: DynamicMusicSong, context: StringName, immediate: bool) -> void:
	if _deck_tween != null:
		_deck_tween.kill()
	_mix_generation += 1
	var previous := _active
	_active = 0 if previous < 0 else 1 - previous
	var deck := _decks[_active]
	var mix := song.find_mix(context)
	if mix == null:
		context = song.default_context
		mix = song.find_mix(context)
	deck.load_song(song, mix)
	deck.duck_db = _duck_db
	current_song_id = song.id
	current_context = context
	var fade := 0.0 if immediate else song.default_transition_seconds
	deck.fade_db = 0.0 if is_zero_approx(fade) else SILENCE_DB
	deck.play()
	var outgoing: MusicDeck = _decks[previous] if previous >= 0 else null
	if is_zero_approx(fade):
		if outgoing != null:
			outgoing.stop()
		return
	_deck_tween = create_tween()
	_deck_tween.tween_method(_crossfade.bind(deck, outgoing), 0.0, 1.0, fade)
	if outgoing != null:
		_deck_tween.tween_callback(outgoing.stop)


func _start_pending(generation: int) -> void:
	if generation != _song_generation or _pending == null:
		return
	var song := _pending
	_pending = null
	_start_song(song, _pending_context, false)


func _cancel_pending() -> void:
	_pending = null
	_song_generation += 1


func _crossfade(weight: float, incoming: MusicDeck, outgoing: MusicDeck) -> void:
	incoming.fade_db = _gain_to_db(sin(weight * PI * 0.5))
	if outgoing != null:
		outgoing.fade_db = _gain_to_db(cos(weight * PI * 0.5))


func _on_next_bar(callback: Callable) -> void:
	var wait := seconds_to_next_bar()
	if wait <= BAR_SNAP_SECONDS:
		callback.call()
	else:
		get_tree().create_timer(wait, true, false, true).timeout.connect(callback)


func _apply_scheduled_mix(generation: int, deck: MusicDeck, mix: DynamicMusicMix, duration: float) -> void:
	if generation == _mix_generation:
		deck.apply_mix(mix, duration)


func _start_stinger(generation: int) -> void:
	if generation != _stinger_generation or _scheduled_stinger == null:
		return
	var stream := _scheduled_stinger
	_scheduled_stinger = null
	_stinger_player.stream = stream
	_stinger_player.play()
	_duck_under(stream.get_length())


## Dips both decks by STINGER_DUCK_DB for [param seconds], then releases over a bar.
func _duck_under(seconds: float) -> void:
	if _duck_tween != null:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_duck, _duck_db, STINGER_DUCK_DB, STINGER_DUCK_ATTACK)
	_duck_tween.tween_interval(maxf(0.0, seconds - STINGER_DUCK_ATTACK - bar_seconds()))
	_duck_tween.tween_method(_set_duck, STINGER_DUCK_DB, 0.0, bar_seconds())


func _set_duck(db: float) -> void:
	_duck_db = db
	for deck in _decks:
		deck.duck_db = db


static func _gain_to_db(gain: float) -> float:
	return SILENCE_DB if gain <= 0.0001 else linear_to_db(gain)
