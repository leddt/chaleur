extends RefCounted
## GPU cost of the burning title: v2 shader vs the v1 ray-march (bench copy in
## flame_text_v1.gdshader) vs a plain textured quad, same glyph texture, same
## pixel area. Prints the mean GPU time of the root viewport per frame.

const V1: Shader = preload("res://ui/kit/demo/flame_text_v1.gdshader")
const LAYERS := 12  # override with FLAME_LAYERS=N
const FRAMES := 240


static func run(host: Node, mode: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var tree := host.get_tree()
	var layers := int(OS.get_environment("FLAME_LAYERS")) if OS.get_environment("FLAME_LAYERS") != "" else LAYERS
	var canvas := Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(canvas)
	var bg := ColorRect.new()
	bg.color = Look.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(bg)
	var src := KitFlameText.make(Txt.UI.APP_TITLE, 76, KitFlameText.Style.TITLE)
	src.position = Vector2(-4000, 0)
	canvas.add_child(src)
	await src.baked
	var glyph := (src.get_child(1) as TextureRect).texture
	var mask := glyph.get_image()
	mask.resize(mask.get_width() / 2, mask.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	var b0 := Time.get_ticks_usec()
	src.FlameBake.plume(mask, src.flame_height / 2.0, src.lean)
	print("flame_bench plume bake %dx%d: %.1f ms" % [mask.get_width(), mask.get_height(), (Time.get_ticks_usec() - b0) / 1000.0])
	var vp_size := Vector2(host.get_viewport().get_visible_rect().size)
	for i in layers:
		var r := TextureRect.new()
		r.texture = glyph
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.size = vp_size  # every layer covers the whole screen
		match mode:
			"v1":
				var m := ShaderMaterial.new()
				m.shader = V1
				r.material = m
			"v2":
				r.material = src.material_flame
		canvas.add_child(r)
	var rid := host.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in 30:
		await tree.process_frame
	var gpu := 0.0
	var cpu := 0.0
	var t0 := Time.get_ticks_usec()
	for i in FRAMES:
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var wall := float(Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
	var px := vp_size.x * vp_size.y * layers
	print("flame_bench mode=%s layers=%d px/frame=%.0f gpu_ms=%.3f cpu_ms=%.3f wall_ms=%.3f" % [
		mode, layers, px, gpu / FRAMES, cpu / FRAMES, wall])
	canvas.queue_free()
