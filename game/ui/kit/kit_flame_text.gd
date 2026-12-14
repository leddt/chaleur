class_name KitFlameText
extends Control
## Burning text: the glyphs either burn (title) or keep a tint with flames
## licking up around them (winner, header). Lays out like a Label of the same
## text (its minimum size is the text box); the flames overdraw outside the
## rect by [method overdraw], so no parent may clip them.
## The text is rasterized once at screen resolution, the plume baked once
## (FlameBake), then `ui/shaders/flame_text.gdshader` animates it (6 samples/px).
## Under reduced motion (OS setting) the flames are a still frame.
## Until the bake is done (and always in headless runs) a plain Label shows.

signal baked

enum Style { TITLE, WINNER, SUBTLE }

const FlameBake := preload("res://ui/kit/flame_bake.gd")
const SHADER: Shader = preload("res://ui/shaders/flame_text.gdshader")
## Prototype: subtle flames on the small "CHALEUR" wordmark of screen headers.
## Off until the lead approves (see docs/shots/flames/optional_header_*.png).
const HEADER_FLAMES := false

var text := ""
var font: Font = Look.FONT_DISPLAY
var font_size := Look.FS_XL
## Flame height above the glyph tops, in logical pixels (baked).
var flame_height := 40.0
## Leftward drift of the flames per pixel of height (baked).
var lean := 0.35
var burn_glyph := true
var glyph_color: Color = Look.TEXT
## Dark outline around the glyph (logical px), keeps it legible over the fire.
var outline := 3
## Size of the tongues relative to the flame height (1 = default look).
var flame_scale := 1.0
## Flames grow to full height while hovered (SUBTLE header prototype).
var hover_boost := false
## Still frame instead of animation (defaults to the OS reduced-motion flag).
var still := reduce_motion()
## Time of the still frame, in seconds.
var still_phase := 0.4

var material_flame: ShaderMaterial
var _amount := 1.0
var _rest_amount := 1.0
var _label: Label
var _display: TextureRect
var _gen := 0
var _queued := false
var _tween: Tween


## A burning label in one of the preset styles.
static func make(p_text: String, p_font_size: int, style: Style = Style.TITLE) -> KitFlameText:
	var f := KitFlameText.new()
	f.text = p_text
	f.font_size = p_font_size
	match style:
		Style.TITLE:
			f.flame_height = roundf(p_font_size * 0.85)
			f.outline = 4
		Style.WINNER:
			f.flame_height = roundf(p_font_size * 1.9)
			f.flame_scale = 0.7
			f.burn_glyph = false
			f.glyph_color = Look.KERB_WHITE
		Style.SUBTLE:
			f.flame_height = roundf(p_font_size * 0.9)
			f.burn_glyph = false
			f.glyph_color = Look.TEXT_MUTED
			f.hover_boost = true
			f.outline = 2
			f.set_amount(0.45)
	return f


## The small "CHALEUR" wordmark of screen headers: today's plain muted Label,
## or the SUBTLE burning prototype when [param flames] (HEADER_FLAMES) is on.
static func wordmark(flames: bool = HEADER_FLAMES) -> Control:
	if flames:
		var f := make(Txt.UI.APP_TITLE, Look.FS_M, Style.SUBTLE)
		f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return f
	var l := Label.new()
	l.text = Txt.UI.APP_TITLE
	l.theme_type_variation = &"Heading"
	l.add_theme_font_size_override(&"font_size", Look.FS_M)
	l.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
	return l


## True when the OS asks apps to reduce animation.
static func reduce_motion() -> bool:
	return reduce_from_os(DisplayServer.accessibility_should_reduce_animation())


## The OS answer is an int: -1 = unknown (common on Linux), 0 = no, 1 = yes.
## Only an explicit yes counts; treating it as a bool froze the flames.
static func reduce_from_os(answer: int) -> bool:
	return answer == 1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material_flame = ShaderMaterial.new()
	material_flame.shader = SHADER
	material_flame.set_shader_parameter(&"noise_tex", FlameBake.noise_texture())


func _ready() -> void:
	if hover_boost:
		mouse_filter = Control.MOUSE_FILTER_PASS
		mouse_entered.connect(_hover.bind(true))
		mouse_exited.connect(_hover.bind(false))
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_display = TextureRect.new()
	_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_display.stretch_mode = TextureRect.STRETCH_SCALE
	_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.material = material_flame
	_display.visible = false
	add_child(_display)
	get_viewport().size_changed.connect(refresh)
	refresh()


## Text box size (the control's minimum size, flames excluded).
func text_size() -> Vector2:
	return Vector2(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x),
		ceilf(font.get_height(font_size)))


## Space the flames draw outside the rect: Vector4(left, top, right, bottom).
func overdraw() -> Vector4:
	return FlameBake.margins(flame_height, lean)


## Rect the flames cover, in local coordinates.
func flame_rect() -> Rect2:
	var m := overdraw()
	return Rect2(-m.x, -m.y, size.x + m.x + m.z, size.y + m.y + m.w)


## Flame size 0..1 (0 = none; shorter flames, not just fainter).
func set_amount(value: float) -> void:
	_amount = clampf(value, 0.0, 1.0)
	_rest_amount = _amount
	material_flame.set_shader_parameter(&"amount", _amount)


func amount() -> float:
	return _amount


## Grows the flames from nothing (the podium's reward moment).
func ignite(seconds: float) -> void:
	_tween_amount(0.0, _rest_amount, seconds)


## Puts the flames out for now (they come back with [method ignite]).
func douse() -> void:
	_set_live_amount(0.0)


func is_baked() -> bool:
	return _display != null and _display.visible


## Re-applies the properties and re-bakes (call after changing them).
func refresh() -> void:
	_apply_params()
	if _label != null:
		_label.text = text
		_label.add_theme_font_override(&"font", font)
		_label.add_theme_font_size_override(&"font_size", font_size)
		_label.add_theme_color_override(&"font_color", Look.MUSTARD if burn_glyph else glyph_color)
		_label.position = Vector2.ZERO
		_label.size = text_size()
	custom_minimum_size = text_size()
	if is_inside_tree() and not _queued and DisplayServer.get_name() != "headless":
		_queued = true
		_bake.call_deferred()


func _apply_params() -> void:
	var c := FlameBake.colors()
	material_flame.set_shader_parameter(&"color_core", c[&"core"])
	material_flame.set_shader_parameter(&"color_mid", c[&"mid"])
	material_flame.set_shader_parameter(&"color_edge", c[&"edge"])
	material_flame.set_shader_parameter(&"color_tip", c[&"tip"])
	material_flame.set_shader_parameter(&"burn_glyph", 1.0 if burn_glyph else 0.0)
	material_flame.set_shader_parameter(&"glyph_color", glyph_color)
	material_flame.set_shader_parameter(&"motion", 0.0 if still else 1.0)
	material_flame.set_shader_parameter(&"phase", still_phase)
	material_flame.set_shader_parameter(&"flame_scale", flame_scale)
	material_flame.set_shader_parameter(&"flame_len", flame_height)
	material_flame.set_shader_parameter(&"lean", lean)
	material_flame.set_shader_parameter(&"amount", _amount)
	material_flame.set_shader_parameter(&"rim_color", FlameBake.colors()[&"rim"])
	material_flame.set_shader_parameter(&"text_top", overdraw().y)
	material_flame.set_shader_parameter(&"text_height", text_size().y)


func _bake() -> void:
	_queued = false
	_gen += 1
	var gen := _gen
	var m := overdraw()
	var full := text_size() + Vector2(m.x + m.z, m.y + m.w)
	# Screen pixels per logical pixel (canvas scale x window stretch).
	var scale := get_global_transform_with_canvas().get_scale().x * get_viewport().get_final_transform().get_scale().x
	var os := clampf(scale, 1.0, 3.0)
	var img := await FlameBake.rasterize(self, _label, Vector2(m.x, m.y), full, outline, os)
	if gen != _gen or img == null or img.is_empty():
		return
	material_flame.set_shader_parameter(&"plume_tex", FlameBake.plume_texture(img, os, flame_height, lean))
	material_flame.set_shader_parameter(&"oversample", os)
	_display.texture = ImageTexture.create_from_image(img)
	_display.position = Vector2(-m.x, -m.y)
	_display.size = full
	_display.visible = true
	_label.visible = false
	baked.emit()


func _hover(on: bool) -> void:
	_tween_amount(_amount, 1.0 if on else _rest_amount, 0.35 if on else 0.6)


func _tween_amount(from: float, to: float, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	_amount = from
	material_flame.set_shader_parameter(&"amount", from)
	if seconds <= 0.0 or not is_inside_tree():
		_amount = to
		material_flame.set_shader_parameter(&"amount", to)
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_live_amount, from, to, seconds)


func _set_live_amount(v: float) -> void:
	_amount = v
	material_flame.set_shader_parameter(&"amount", v)
