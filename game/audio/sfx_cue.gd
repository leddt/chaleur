class_name SfxCue
extends RefCounted
## Playback defaults for one named sound effect (see [SfxCatalog]).

var id: StringName
var stream_path: String
## Target bus: &"Sfx", &"Ui" or &"Ambience".
var bus: StringName
## Gain offset applied on top of the mastered file (dB).
var volume_db: float
## Random pitch deviation, e.g. 0.05 = ±5 %.
var pitch_var: float
## Plays closer together than this are dropped (anti-spam).
var min_interval_ms: int
## Simultaneous voices of this cue; the oldest one is cut beyond that.
var max_voices: int
## Looping (ambience) cues are played by [method Sfx.start_ambience] only.
var loop: bool


func _init(
	p_id: StringName,
	p_bus: StringName,
	p_volume_db: float = 0.0,
	p_pitch_var: float = 0.0,
	p_min_interval_ms: int = 0,
	p_max_voices: int = 4,
	p_loop: bool = false,
) -> void:
	id = p_id
	stream_path = "res://assets/sfx/%s.wav" % p_id
	bus = p_bus
	volume_db = p_volume_db
	pitch_var = p_pitch_var
	min_interval_ms = p_min_interval_ms
	max_voices = p_max_voices
	loop = p_loop
