extends Node
## Persistent dynamic music (autoload `Music`).
##
## Screens request a semantic context with [method set_context]; all stems of
## the song keep looping in lock-step and only their levels change. Level
## changes start on the next bar line and fade in linear amplitude. Song
## changes crossfade two decks with an equal-power curve. Volume and mute come
## from the `Music` bus (driven by Settings).

## Contexts every song must provide (validated by tests).
const CONTEXTS: Array[StringName] = [
	&"menu", &"lobby", &"garage", &"race_calm", &"race_tense", &"final_lap", &"podium",
]
const DEFAULT_SONG := &"coop"
const LIBRARY: DynamicMusicLibrary = preload("res://audio/music/library.tres")
const BUS := &"Music"
const SILENCE_DB := -80.0
## A bar line closer than this is treated as "now" instead of waiting a full bar.
const BAR_SNAP_SECONDS := 0.03

## Song and context currently requested (empty until the first request).
var current_song_id: StringName
var current_context: StringName

var _decks: Array[MusicDeck] = []
var _active := -1
var _stinger_player: AudioStreamPlayer
var _deck_tween: Tween
## Bumped by every change; a stale bar-scheduled callback then does nothing.
var _mix_generation := 0
var _stinger_generation := 0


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
	_mix_generation += 1
	_stinger_generation += 1
	if _deck_tween != null:
		_deck_tween.kill()
		_deck_tween = null
	for deck in _decks:
		deck.release()
	if _stinger_player != null:
		_stinger_player.stop()
		_stinger_player.stream = null
	_active = -1
	current_song_id = &""
	current_context = &""


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		shutdown()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and _quit_accepted():
		shutdown()


## A screen (the track editor) may veto the window close to ask first; the
## sound must keep playing when the player chooses to stay.
func _quit_accepted() -> bool:
	return not is_inside_tree() or get_tree().is_auto_accept_quit()


## Switches the current song to `context` (one of [constant CONTEXTS]); starts the
## default song if nothing plays yet. The fade starts on the next bar line
## unless `immediate`.
func set_context(context: StringName, immediate: bool = false) -> void:
	if _active < 0:
		request(DEFAULT_SONG, context, immediate)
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
## mix and keeps the playback position (music persists across screens).
func request(song_id: StringName, context: StringName, immediate: bool = false) -> void:
	if song_id == current_song_id and _active >= 0:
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
	_start_song(song, context, immediate)


## Plays the current song's stinger `id` (e.g. &"final_lap", &"victory") from the
## next bar line. Returns false if no song plays or the stinger is unknown.
func play_stinger(id: StringName) -> bool:
	if _active < 0:
		return false
	var stream: AudioStream = _decks[_active].song.stingers.get(id)
	if stream == null:
		push_warning("Music: unknown stinger %s" % id)
		return false
	_stinger_generation += 1
	_on_next_bar(_start_stinger.bind(_stinger_generation, stream))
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
	current_song_id = song.id
	current_context = context
	var fade := 0.0 if immediate else song.default_transition_seconds
	deck.volume_db = 0.0 if is_zero_approx(fade) else SILENCE_DB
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


func _crossfade(weight: float, incoming: MusicDeck, outgoing: MusicDeck) -> void:
	incoming.volume_db = _gain_to_db(sin(weight * PI * 0.5))
	if outgoing != null:
		outgoing.volume_db = _gain_to_db(cos(weight * PI * 0.5))


func _on_next_bar(callback: Callable) -> void:
	var wait := seconds_to_next_bar()
	if wait <= BAR_SNAP_SECONDS:
		callback.call()
	else:
		get_tree().create_timer(wait, true, false, true).timeout.connect(callback)


func _apply_scheduled_mix(generation: int, deck: MusicDeck, mix: DynamicMusicMix, duration: float) -> void:
	if generation == _mix_generation:
		deck.apply_mix(mix, duration)


func _start_stinger(generation: int, stream: AudioStream) -> void:
	if generation != _stinger_generation:
		return
	_stinger_player.stream = stream
	_stinger_player.play()


static func _gain_to_db(gain: float) -> float:
	return SILENCE_DB if gain <= 0.0001 else linear_to_db(gain)
