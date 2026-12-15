class_name DynamicMusicSong
extends Resource
## Synchronized looping stems, one mix per context, and bar-synced stingers.

@export var id: StringName
@export var default_context: StringName = &"menu"
@export_range(0.0, 10.0, 0.05, "suffix:s") var default_transition_seconds: float = 1.0
@export_range(30.0, 240.0, 0.1) var bpm: float = 120.0
@export_range(1, 16) var beats_per_bar: int = 4
@export var stems: Array[DynamicMusicStem] = []
@export var mixes: Array[DynamicMusicMix] = []
## One-shots played on the next bar line ([code]Music.play_stinger(id)[/code]).
@export var stingers: Dictionary[StringName, AudioStream] = {}


## Duration of one bar in seconds.
func bar_seconds() -> float:
	return 60.0 / bpm * beats_per_bar


## The mix for `context`, or null.
func find_mix(context: StringName) -> DynamicMusicMix:
	for mix in mixes:
		if mix != null and mix.context == context:
			return mix
	return null


## Human-readable problems (empty when the song is playable).
func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if id.is_empty():
		errors.append("song id is empty")
	if bpm <= 0.0 or beats_per_bar <= 0:
		errors.append("invalid tempo")
	if stems.is_empty():
		errors.append("song has no stems")
	if stems.size() > AudioStreamSynchronized.MAX_STREAMS:
		errors.append("song has more than %d stems" % AudioStreamSynchronized.MAX_STREAMS)
	var stem_ids := _validate_stems(errors)
	_validate_mixes(stem_ids, errors)
	if find_mix(default_context) == null:
		errors.append("default context %s does not exist" % default_context)
	for stinger_id: StringName in stingers:
		if stingers[stinger_id] == null:
			errors.append("stinger %s has no stream" % stinger_id)
	return errors


func _validate_stems(errors: PackedStringArray) -> Dictionary[StringName, bool]:
	var stem_ids: Dictionary[StringName, bool] = {}
	for stem in stems:
		if stem == null:
			errors.append("song contains a null stem")
			continue
		if stem.id.is_empty():
			errors.append("song contains a stem with an empty id")
		elif stem_ids.has(stem.id):
			errors.append("duplicate stem id: %s" % stem.id)
		else:
			stem_ids[stem.id] = true
		if stem.stream == null:
			errors.append("stem %s has no stream" % stem.id)
		elif bpm > 0.0 and beats_per_bar > 0:
			# Loops must span whole bars or they drift against each other and
			# against the bar clock used for quantized transitions.
			var bars := stem.stream.get_length() / bar_seconds()
			if bars < 0.5 or absf(bars - roundf(bars)) > 0.002:
				errors.append("stem %s is not a whole number of bars (%.3f)" % [stem.id, bars])
	return stem_ids


func _validate_mixes(stem_ids: Dictionary[StringName, bool], errors: PackedStringArray) -> void:
	var contexts: Dictionary[StringName, bool] = {}
	for mix in mixes:
		if mix == null:
			errors.append("song contains a null mix")
			continue
		if mix.context.is_empty():
			errors.append("song contains a mix with an empty context")
		elif contexts.has(mix.context):
			errors.append("duplicate mix context: %s" % mix.context)
		else:
			contexts[mix.context] = true
		for stem_id: Variant in mix.levels:
			if not stem_ids.has(StringName(str(stem_id))):
				errors.append("mix %s references unknown stem %s" % [mix.context, stem_id])
		for stem_id in stem_ids:
			if not mix.levels.has(stem_id):
				errors.append("mix %s has no level for stem %s" % [mix.context, stem_id])
