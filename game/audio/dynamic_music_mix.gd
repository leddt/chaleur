class_name DynamicMusicMix
extends Resource
## Per-stem linear levels (0..1) for one semantic context (e.g. &"race_tense").

@export var context: StringName
## Stem id (StringName) -> linear level 0..1. Every stem of the song must appear.
@export var levels: Dictionary = {}
## Fade duration once the next bar starts; negative = the song's default.
@export_range(-1.0, 10.0, 0.05, "suffix:s") var transition_seconds: float = -1.0


## Linear level for `stem_id`, clamped to 0..1 (0 when missing).
func level_for(stem_id: StringName) -> float:
	return clampf(float(levels.get(stem_id, 0.0)), 0.0, 1.0)
