extends Node
## Screenshot / perf driver for the burning text (debug tool, excluded from export).
##   tools/shot.sh res://ui/kit/demo/flame_shots.tscn -- --out=/abs/dir [--only=styles,title,podium,header] [--native]
## (--native keeps the CHALEUR_SHOT_SIZE window instead of forcing 1280x720)
##   tools/shot.sh res://ui/kit/demo/flame_shots.tscn -- --bench[=v1|v2|none]
## Frames are rendered as still frames at t = 0, 0.4, 0.8 s (deterministic).

const Ui := preload("res://ui/screens/common/ui_bits.gd")
const SaveStore := preload("res://session/save_store.gd")
const Bench := preload("res://ui/kit/demo/flame_bench.gd")
const FRAMES: Array[float] = [0.0, 0.4, 0.8]

var dir := ""
var only: PackedStringArray = []
var bench := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			dir = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg.begins_with("--bench"):
			bench = arg.trim_prefix("--bench=") if arg.contains("=") else "v2"
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	if bench != "":
		await Bench.run(self, bench)
		tree.quit()
		return
	if dir == "":
		push_error("flame_shots: pass -- --out=DIR")
		tree.quit(1)
		return
	Session.save_store = SaveStore.new("user://shots/current.json")
	Session.save_store.delete()
	Session.launch_options = {}
	if not OS.get_cmdline_user_args().has("--native"):
		get_window().size = Vector2i(1280, 720)
	if _want("styles"):
		await _styles()
	if _want("title"):
		await _open(&"main_menu", 2.5)
		await _frames("title", Rect2(0, 20, 640, 330))
	if _want("podium"):
		Session.end_match()
		await _open(&"results", 4.5, {"mock": true})
		await _frames("podium", Rect2(0, 60, 680, 420))
	if _want("header"):
		await _open(&"settings", 1.0)
		var flame := _wordmark_prototype()
		await _wait(0.4)
		for t in FRAMES:
			_still(flame, t)
			await _wait(0.1)
			await _shot("optional_header_rest_%02d" % roundi(t * 10), Rect2(880, 0, 400, 90))
		flame.set_amount(1.0)
		_still(flame, 0.4)
		await _wait(0.1)
		await _shot("optional_header_hover", Rect2(880, 0, 400, 90))
		await _shot("optional_header_full", Rect2())
	Session.abandon()
	print("flame_shots: done → ", dir)
	tree.quit()


## The three presets side by side on the menu background.
func _styles() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := KitBackdrop.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var specs: Array[Array] = [[Txt.UI.APP_TITLE, 76, KitFlameText.Style.TITLE, Vector2(120, 110)],
		["Maximilien", Look.FS_XL, KitFlameText.Style.WINNER, Vector2(120, 330)],
		["Max", Look.FS_XL, KitFlameText.Style.WINNER, Vector2(480, 330)],
		[Txt.UI.APP_TITLE, Look.FS_M, KitFlameText.Style.SUBTLE, Vector2(120, 500)]]
	for spec in specs:
		var f := KitFlameText.make(spec[0], spec[1], spec[2])
		f.position = spec[3]
		root.add_child(f)
	await _wait(0.5)
	await _frames_in(root, "styles", Rect2(80, 40, 560, 500))
	root.queue_free()


## Swaps the header's plain "CHALEUR" wordmark for KitFlameText.wordmark(true)
## (what screen_base gets with KitFlameText.HEADER_FLAMES on).
func _wordmark_prototype() -> KitFlameText:
	var screen := get_tree().current_scene
	for l: Node in screen.find_children("*", "Label", true, false):
		var label := l as Label
		if label.text != Txt.UI.APP_TITLE:
			continue
		var flame := KitFlameText.wordmark(true) as KitFlameText
		var parent := label.get_parent()
		parent.add_child(flame)
		parent.move_child(flame, label.get_index())
		label.queue_free()
		return flame
	push_error("flame_shots: no header wordmark")
	return KitFlameText.new()


func _frames(key: String, crop: Rect2) -> void:
	await _frames_in(get_tree().current_scene, key, crop)


func _frames_in(root: Node, key: String, crop: Rect2) -> void:
	var flames: Array[KitFlameText] = []
	for n: Node in root.find_children("*", "KitFlameText", true, false):
		flames.append(n as KitFlameText)
	if flames.is_empty():
		push_error("flame_shots: no KitFlameText on " + key)
	for t in FRAMES:
		for f in flames:
			_still(f, t)
		await _wait(0.1)
		await _shot("%s_%02d" % [key, roundi(t * 10)], Rect2())
		await _shot("%s_%02d_zoom" % [key, roundi(t * 10)], crop)
	if OS.get_environment("FLAME_DEBUG") == "1":
		for i in flames.size():
			var f := flames[i]
			(f.material_flame.get_shader_parameter(&"plume_tex") as Texture2D).get_image().save_png(dir.path_join("debug_%s_plume_%d.png" % [key, i]))
			(f.get_child(1) as TextureRect).texture.get_image().save_png(dir.path_join("debug_%s_glyph_%d.png" % [key, i]))
			print("debug ", key, " os=", f.material_flame.get_shader_parameter(&"oversample"))


func _still(f: KitFlameText, t: float) -> void:
	f.still = true
	f.still_phase = t
	f.material_flame.set_shader_parameter(&"motion", 0.0)
	f.material_flame.set_shader_parameter(&"phase", t)


func _want(key: String) -> bool:
	return only.is_empty() or key in only


func _open(route: StringName, settle: float, params: Dictionary = {}) -> void:
	if not await Router.go(route, params):
		push_error("flame_shots: cannot open " + route)
	await _wait(settle)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Saves the viewport (or a crop of it, upscaled 2x for detail).
func _shot(file_name: String, crop: Rect2) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if crop.size != Vector2.ZERO:
		img = img.get_region(Rect2i(crop))
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var path := dir.path_join(file_name + ".png")
	img.save_png(path)
	print("shot ", path)
