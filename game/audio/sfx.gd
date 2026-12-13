extends Node
## Named sound effects (autoload `Sfx`). Cues and their defaults live in
## [SfxCatalog]; files in `res://assets/sfx/<cue>.wav` (see tools/sfx/README.md).
##
## Sounds are fired by the presentation (director beats, UI kit), never by
## parsing logs. No global button hooking: KitButton plays its own cues
## (ui/kit/kit_fx.gd); plain Buttons can opt in with [method bind_button].

## Size of the shared voice pool (one-shots).
const VOICES := 16
## Fade target for stopping voices and the ambience bed.
const SILENCE_DB := -60.0

## One pooled player and what it is playing.
class Voice:
	var player: AudioStreamPlayer
	var cue: StringName
	var started_ms: int
	var tween: Tween

var _voices: Array[Voice] = []
var _streams: Dictionary[StringName, AudioStream] = {}
var _last_played_ms: Dictionary[StringName, int] = {}
var _ambience: AudioStreamPlayer
var _ambience_tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for index in VOICES:
		var voice := Voice.new()
		voice.player = AudioStreamPlayer.new()
		voice.player.name = "Voice%d" % index
		add_child(voice.player)
		_voices.append(voice)
	_ambience = AudioStreamPlayer.new()
	_ambience.name = "Ambience"
	_ambience.bus = SfxCatalog.AMBIENCE
	add_child(_ambience)


## Plays cue `cue_id`. Options (all optional):
## `pitch` (float, base pitch scale, default 1.0), `pitch_var` (float, overrides
## the cue's random ± deviation), `volume_db` (float, added to the cue's),
## `bus` (StringName, overrides the cue's bus).
## Returns false when the cue is unknown, looping, or rate-limited.
func play(cue_id: StringName, opts: Dictionary = {}) -> bool:
	var cue := SfxCatalog.find(cue_id)
	if cue == null or cue.loop:
		push_warning("Sfx: unknown or looping cue %s" % cue_id)
		return false
	var now := Time.get_ticks_msec()
	if _last_played_ms.has(cue_id) and now - _last_played_ms[cue_id] < cue.min_interval_ms:
		return false
	_last_played_ms[cue_id] = now
	var voice := _pick_voice(cue)
	if voice.tween != null:
		voice.tween.kill()
		voice.tween = null
	var pitch_var := float(opts.get("pitch_var", cue.pitch_var))
	var player := voice.player
	player.stream = _stream(cue)
	player.bus = opts.get("bus", cue.bus)
	player.volume_db = cue.volume_db + float(opts.get("volume_db", 0.0))
	player.pitch_scale = maxf(0.05, float(opts.get("pitch", 1.0)) * (1.0 + _rng.randf_range(-pitch_var, pitch_var)))
	player.play()
	voice.cue = cue_id
	voice.started_ms = now
	return true


## Plays a cue on the Ui bus (defaults to the button click).
func play_ui(cue_id: StringName = &"ui_click") -> bool:
	return play(cue_id, {"bus": SfxCatalog.UI})


## Engine pass for a car moving `speed` spaces: faster = higher revs, louder.
func engine_rev(speed: int) -> bool:
	var t := clampf(speed / 16.0, 0.0, 1.0)
	return play(&"car_move", {"pitch": lerpf(0.82, 1.35, t), "volume_db": lerpf(-3.0, 1.0, t)})


## Stops every voice playing `cue_id`, optionally fading out over `fade` seconds.
func stop(cue_id: StringName, fade: float = 0.0) -> void:
	for voice in _voices:
		if voice.cue != cue_id or not voice.player.playing:
			continue
		if voice.tween != null:
			voice.tween.kill()
		if fade <= 0.0:
			voice.player.stop()
			voice.tween = null
			continue
		voice.tween = create_tween()
		voice.tween.tween_property(voice.player, "volume_db", SILENCE_DB, fade)
		voice.tween.tween_callback(voice.player.stop)


## Stops every voice and the ambience and drops their streams (quit, tests).
func shutdown() -> void:
	for voice in _voices:
		if voice.tween != null:
			voice.tween.kill()
			voice.tween = null
		voice.player.stop()
		voice.player.stream = null
		voice.cue = &""
	if _ambience_tween != null:
		_ambience_tween.kill()
		_ambience_tween = null
	if _ambience != null:
		_ambience.stop()
		_ambience.stream = null
	_streams.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		shutdown()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and _quit_accepted():
		shutdown()


## A screen (the track editor) may veto the window close to ask first; the
## sound must keep playing when the player chooses to stay.
func _quit_accepted() -> bool:
	return not is_inside_tree() or get_tree().is_auto_accept_quit()


## Starts (or keeps) the looping crowd bed on the Ambience bus.
func start_ambience(fade: float = 2.0) -> void:
	var cue := SfxCatalog.find(&"crowd_loop")
	if _ambience_tween != null:
		_ambience_tween.kill()
	if not _ambience.playing:
		_ambience.stream = _stream(cue)
		_ambience.volume_db = SILENCE_DB if fade > 0.0 else cue.volume_db
		_ambience.play()
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience, "volume_db", cue.volume_db, maxf(fade, 0.0))


## Fades the ambience bed out and stops it.
func stop_ambience(fade: float = 2.0) -> void:
	if _ambience_tween != null:
		_ambience_tween.kill()
	if not _ambience.playing:
		return
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience, "volume_db", SILENCE_DB, maxf(fade, 0.0))
	_ambience_tween.tween_callback(_ambience.stop)


## True while the ambience bed plays.
func is_ambience_playing() -> bool:
	return _ambience.playing


## Wires UI sounds on a button: `press_cue` on press, ui_hover on mouse-over
## (enabled buttons only, when `hover`). Safe to call twice on the same button.
func bind_button(button: BaseButton, press_cue: StringName = &"ui_click", hover: bool = true) -> void:
	if button.has_meta(&"sfx_bound"):
		return
	button.set_meta(&"sfx_bound", true)
	button.pressed.connect(play_ui.bind(press_cue))
	if hover:
		button.mouse_entered.connect(_on_bound_button_hovered.bind(button))


func _on_bound_button_hovered(button: BaseButton) -> void:
	if not button.disabled:
		play_ui(&"ui_hover")


func _pick_voice(cue: SfxCue) -> Voice:
	var oldest_same: Voice = null
	var same_count := 0
	var idle: Voice = null
	var oldest: Voice = _voices[0]
	for voice in _voices:
		if not voice.player.playing:
			if idle == null:
				idle = voice
			continue
		if voice.started_ms < oldest.started_ms or not oldest.player.playing:
			oldest = voice
		if voice.cue == cue.id:
			same_count += 1
			if oldest_same == null or voice.started_ms < oldest_same.started_ms:
				oldest_same = voice
	if same_count >= cue.max_voices:
		return oldest_same
	return idle if idle != null else oldest


func _stream(cue: SfxCue) -> AudioStream:
	if not _streams.has(cue.id):
		_streams[cue.id] = load(cue.stream_path) as AudioStream
	return _streams[cue.id]
