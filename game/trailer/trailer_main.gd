extends Control
## Trailer capture entry scene (debug only: never the main scene, never
## reachable from the game's UI, excluded from exports). Run by
## tools/trailer/capture.sh as `res://trailer/trailer_main.tscn -- <args>`:
##   --trailer-shot=<id>        game/trailer/shots/<id>.gd (extends TrailerShot)
##   --trailer-card=<id|json>   game/trailer/cards/<id>.json, or an inline JSON spec
##   --trailer-out=<abs dir>    where marks.json goes (footage start + length)
##   --trailer-seconds=<s>      overrides the shot's duration
## The shot node lives under /root (survives scene changes) and quits when done.

const TrailerShot := preload("res://trailer/trailer_shot.gd")
const CardShot := preload("res://trailer/card_shot.gd")
const SHOTS_DIR := "res://trailer/shots"
const CARDS_DIR := "res://trailer/cards"


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var opts := {"shot": "", "card": "", "out": "", "seconds": 0.0}
	for arg in OS.get_cmdline_user_args():
		var key := arg.get_slice("=", 0).trim_prefix("--trailer-")
		if opts.has(key):
			opts[key] = arg.substr(arg.find("=") + 1) if arg.contains("=") else ""
	var shot := _make(str(opts["shot"]), str(opts["card"]))
	if shot == null:
		get_tree().quit(1)
		return
	shot.out_dir = str(opts["out"])
	if str(opts["seconds"]).is_valid_float() and float(opts["seconds"]) > 0.0:
		shot.duration = float(opts["seconds"])
	shot.name = "TrailerShot"
	shot.ready.connect(shot.run, CONNECT_ONE_SHOT)
	get_tree().root.add_child.call_deferred(shot)


func _make(shot_id: String, card: String) -> TrailerShot:
	if shot_id != "":
		var path := "%s/%s.gd" % [SHOTS_DIR, shot_id]
		var script := load(path) as GDScript if ResourceLoader.exists(path) else null
		if script == null:
			printerr("Trailer: no shot script %s" % path)
			return null
		var shot := script.new() as TrailerShot
		if shot == null:
			printerr("Trailer: %s does not extend TrailerShot" % path)
			return null
		shot.id = shot_id
		return shot
	var spec: Variant = null
	var card_id := card
	if card.begins_with("{"):
		spec = JSON.parse_string(card)
		card_id = "card"
	else:
		var path := "%s/%s.json" % [CARDS_DIR, card]
		if FileAccess.file_exists(path):
			spec = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not spec is Dictionary:
		printerr("Trailer: no card '%s' (give --trailer-shot=<id> or --trailer-card=<id|json>)" % card)
		return null
	var c := CardShot.new()
	c.id = card_id
	c.card_spec = spec
	c.duration = float((spec as Dictionary).get("duration", 3.0))
	return c
