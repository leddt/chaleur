class_name MusicDeck
extends AudioStreamPlayer
## One playing song: all stems in an AudioStreamSynchronized, with per-stem
## levels faded in linear amplitude. Owned by the `Music` autoload.

const SILENCE_DB := -80.0

var song: DynamicMusicSong
## Crossfade gain (Music's song changes), dB. volume_db = fade_db + duck_db.
var fade_db := 0.0:
	set(value):
		fade_db = value
		volume_db = maxf(SILENCE_DB, fade_db + duck_db)
## Stinger ducking (Music), dB.
var duck_db := 0.0:
	set(value):
		duck_db = value
		volume_db = maxf(SILENCE_DB, fade_db + duck_db)

var _sync: AudioStreamSynchronized
var _gains := PackedFloat32Array()
var _tween: Tween


## Prepares `p_song` (looping stems) with `mix` applied instantly. Call play() after.
func load_song(p_song: DynamicMusicSong, mix: DynamicMusicMix) -> void:
	stop()
	song = p_song
	_sync = AudioStreamSynchronized.new()
	_sync.stream_count = song.stems.size()
	for index in song.stems.size():
		_sync.set_sync_stream(index, _looping_copy(song.stems[index].stream))
	stream = _sync
	_gains.resize(song.stems.size())
	apply_mix(mix, 0.0)


## Stops and forgets the song (streams released).
func release() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	stop()
	stream = null
	_sync = null
	song = null
	_gains = PackedFloat32Array()


## Fades every stem to its level in `mix` over `duration` seconds (linear amplitude).
func apply_mix(mix: DynamicMusicMix, duration: float) -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	var targets := target_gains(mix)
	if duration <= 0.0:
		_set_gains(targets)
		return
	_tween = create_tween()
	_tween.tween_method(_interpolate.bind(_gains.duplicate(), targets), 0.0, 1.0, duration)


## Linear stem gains for `mix`: level × stem trim.
func target_gains(mix: DynamicMusicMix) -> PackedFloat32Array:
	var gains := PackedFloat32Array()
	for stem in song.stems:
		gains.append(mix.level_for(stem.id) * db_to_linear(stem.trim_db))
	return gains


## Current linear gain of each stem (same order as the song's stems).
func current_gains() -> PackedFloat32Array:
	return _gains.duplicate()


func _interpolate(weight: float, starts: PackedFloat32Array, targets: PackedFloat32Array) -> void:
	var gains := PackedFloat32Array()
	for index in targets.size():
		gains.append(lerpf(starts[index], targets[index], weight))
	_set_gains(gains)


func _set_gains(gains: PackedFloat32Array) -> void:
	_gains = gains
	for index in gains.size():
		var gain := gains[index]
		_sync.set_sync_stream_volume(index, SILENCE_DB if gain <= 0.0001 else linear_to_db(gain))


static func _looping_copy(source: AudioStream) -> AudioStream:
	var copy := source.duplicate() as AudioStream
	if copy is AudioStreamOggVorbis:
		(copy as AudioStreamOggVorbis).loop = true
	elif copy is AudioStreamWAV:
		(copy as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	return copy
