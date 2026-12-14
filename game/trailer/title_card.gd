extends Control
## Trailer title card (debug only; tools/trailer/README.md): a burning
## (KitFlameText) or chrome (KitChromeText) line, an optional sub-line and a
## kerb, on the game's dark backdrop (or transparent over footage).
## configure(spec) before adding it, play_in() / play_out() to animate.
## Spec keys (all optional but text):
##   text: String          main line (French marketing copy, from the storyboard)
##   style: "flame" | "chrome" | "plain"          (flame)
##   size: int             main font size, logical px at 1280×720 (110)
##   flames: float         flame height factor (1.0)
##   sub: String           sub-line ("")
##   sub_style: "chrome" | "plain"                (chrome)
##   sub_size: int         (40)
##   kerb: bool            red/white kerb between the lines (true)
##   y: float              vertical centre, 0..1 of the screen (0.5)
##   bg: "dark" | "black" | "none"                (dark; none = over footage)
##   intro: "punch" | "slam" | "fade" | "none"    (punch)
##   intro_seconds: float  (0.5)
##   ignite: float         seconds for the flames to grow after the intro (0.9)
##   outro: "fade" | "cut" (fade)
##   outro_seconds: float  (0.35)

var spec: Dictionary = {}
var title: Control
var sub: Control
var kerb: KitKerb
var _box: VBoxContainer
var _flash: ColorRect


func configure(p_spec: Dictionary) -> void:
	spec = p_spec


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	match str(spec.get("bg", "dark")):
		"dark":
			add_child(KitBackdrop.new())
		"black":
			var black := ColorRect.new()
			black.color = Color.BLACK
			black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			add_child(black)
	_box = VBoxContainer.new()
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override(&"separation", 14)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	title = _make_title()
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(title)
	if bool(spec.get("kerb", true)):
		kerb = KitKerb.new()
		kerb.scroll_speed = 60.0
		kerb.custom_minimum_size = Vector2(title.get_combined_minimum_size().x, 12)
		kerb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_box.add_child(kerb)
	if str(spec.get("sub", "")) != "":
		sub = _make_sub()
		sub.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_box.add_child(sub)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.92, 0.75, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_box.resized.connect(_layout)
	resized.connect(_layout)
	_layout()
	_box.modulate.a = 0.0 if str(spec.get("intro", "punch")) != "none" else 1.0
	if title is KitFlameText and str(spec.get("intro", "punch")) != "none":
		(title as KitFlameText).set_amount(1.0)
		(title as KitFlameText).douse()


## Animates the card in; returns when the intro is over (flames keep growing).
func play_in() -> void:
	var intro := str(spec.get("intro", "punch"))
	var secs := float(spec.get("intro_seconds", 0.5))
	var tw := create_tween().set_parallel(true)
	match intro:
		"punch":
			_box.scale = Vector2.ONE * 1.35
			tw.tween_property(_box, ^"modulate:a", 1.0, secs * 0.3)
			tw.tween_property(_box, ^"scale", Vector2.ONE, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"slam":
			_box.scale = Vector2.ONE * 2.4
			tw.tween_property(_box, ^"modulate:a", 1.0, secs * 0.4)
			tw.tween_property(_box, ^"scale", Vector2.ONE, secs).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			tw.chain().tween_callback(_impact)
		"fade":
			tw.tween_property(_box, ^"modulate:a", 1.0, secs)
		_:
			_box.modulate.a = 1.0
			tw.kill()
			_ignite()
			return
	if sub != null:
		sub.modulate.a = 0.0
		var st := create_tween()
		st.tween_interval(secs * 0.6)
		st.tween_property(sub, ^"modulate:a", 1.0, 0.3)
	if kerb != null:
		kerb.scale.x = 0.0
		var kt := create_tween()
		kt.tween_interval(secs * 0.4)
		kt.tween_property(kerb, ^"scale:x", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	_ignite()


## Animates the card out (fade, or cut) and frees it.
func play_out() -> void:
	if str(spec.get("outro", "fade")) == "fade":
		await create_tween().tween_property(self, ^"modulate:a", 0.0, float(spec.get("outro_seconds", 0.35))).finished
	queue_free()


func _ignite() -> void:
	if title is KitFlameText:
		(title as KitFlameText).ignite(float(spec.get("ignite", 0.9)))


func _impact() -> void:
	_flash.color.a = 0.55
	create_tween().tween_property(_flash, ^"color:a", 0.0, 0.35)
	var base := _box.position
	var tw := create_tween()
	for k in [10.0, -8.0, 6.0, -3.0, 0.0]:
		tw.tween_property(_box, ^"position", base + Vector2(k, -k * 0.5), 0.035)


func _layout() -> void:
	var s := _box.get_combined_minimum_size()
	_box.size = s
	_box.position = Vector2((size.x - s.x) * 0.5, size.y * float(spec.get("y", 0.5)) - s.y * 0.5)
	_box.pivot_offset = s * 0.5
	if kerb != null:
		kerb.pivot_offset = Vector2(kerb.size.x * 0.5, 0.0)


func _make_title() -> Control:
	var text := str(spec.get("text", ""))
	var fs := int(spec.get("size", 110))
	match str(spec.get("style", "flame")):
		"chrome":
			var c := KitChromeText.new()
			c.text = text
			c.base_size = fs
			return c
		"plain":
			return _plain(text, fs, Look.TEXT)
	var f := KitFlameText.make(text, fs, KitFlameText.Style.TITLE)
	f.flame_height = roundf(fs * 0.85 * float(spec.get("flames", 1.0)))
	return f


func _make_sub() -> Control:
	var text := str(spec.get("sub", ""))
	var fs := int(spec.get("sub_size", 40))
	if str(spec.get("sub_style", "chrome")) == "chrome":
		var c := KitChromeText.new()
		c.text = text
		c.base_size = fs
		return c
	return _plain(text, fs, Look.TEXT)


func _plain(text: String, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"Title"
	l.add_theme_font_size_override(&"font_size", fs)
	l.add_theme_color_override(&"font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
