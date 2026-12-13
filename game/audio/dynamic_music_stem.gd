class_name DynamicMusicStem
extends Resource
## One continuously playing layer of a [DynamicMusicSong].

@export var id: StringName
@export var stream: AudioStream
## Loudness calibration (measured with `tools/sfx/measure_stems.py`), so that a
## mix level of 1.0 means the same loudness for every stem.
@export_range(-24.0, 24.0, 0.1, "suffix:dB") var trim_db: float = 0.0
