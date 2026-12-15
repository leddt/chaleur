class_name KitChromeText
extends Control
## Display text in embossed chrome with a slow light sweep (the main-menu
## tagline, as in v1). The font size is chosen so the text spans exactly
## [member fit_width]; the glyphs are rasterized once at screen resolution and
## shaded by ui/shaders/chrome_text.gdshader. A plain Label shows until then
## (and always in headless runs). Reduced motion (OS) stops the sweep.

const FlameBake := preload("res://ui/kit/flame_bake.gd")
const SHADER: Shader = preload("res://ui/shaders/chrome_text.gdshader")
const MIN_SIZE := 10
const MAX_SIZE := 120

var text := ""
var font: Font = Look.FONT_DISPLAY
## Width the text must span (logical px); <= 0 keeps [member base_size].
var fit_width := 0.0
## Span the parent container's width instead (follows its resizes).
var fit_parent := false
var base_size := Look.FS_L
var still := KitFlameText.reduce_motion()
var material_chrome: ShaderMaterial
var _label: Label
var _display: TextureRect
var _gen := 0
var _queued := false


static func make(p_text: String, p_fit_width: float) -> KitChromeText:
	var c := KitChromeText.new()
	c.text = p_text
	c.fit_width = p_fit_width
	return c


## Chrome text spanning its parent's width ([param fallback] until laid out).
static func spanning(p_text: String, fallback: float) -> KitChromeText:
	var c := make(p_text, fallback)
	c.fit_parent = true
	return c


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material_chrome = ShaderMaterial.new()
	material_chrome.shader = SHADER


func _ready() -> void:
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_display = TextureRect.new()
	_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_display.stretch_mode = TextureRect.STRETCH_SCALE
	_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.material = material_chrome
	_display.visible = false
	add_child(_display)
	get_viewport().size_changed.connect(refresh)
	var parent := get_parent() as Control
	if fit_parent and parent != null:
		parent.resized.connect(_fit_parent)
	refresh()


func _fit_parent() -> void:
	var w := (get_parent() as Control).size.x
	if w > 0.0 and absf(w - fit_width) > 0.5:
		fit_width = w
		refresh()


## Font size that makes [member text] span [member fit_width].
func font_size() -> int:
	if fit_width <= 0.0 or text == "":
		return base_size
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
	if w <= 0.0:
		return base_size
	return clampi(floori(100.0 * fit_width / w), MIN_SIZE, MAX_SIZE)


func text_size() -> Vector2:
	var fs := font_size()
	return Vector2(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x),
		ceilf(font.get_height(fs)))


func is_baked() -> bool:
	return _display != null and _display.visible


func refresh() -> void:
	material_chrome.set_shader_parameter(&"motion", 0.0 if still else 1.0)
	if _label != null:
		_label.text = text
		_label.add_theme_font_override(&"font", font)
		_label.add_theme_font_size_override(&"font_size", font_size())
		_label.add_theme_color_override(&"font_color", Look.TEXT_MUTED)
		_label.position = Vector2.ZERO
		_label.size = text_size()
	custom_minimum_size = text_size()
	if is_inside_tree() and not _queued and DisplayServer.get_name() != "headless":
		_queued = true
		_bake.call_deferred()


func _bake() -> void:
	_queued = false
	_gen += 1
	var gen := _gen
	var size_px := text_size()
	var scale := get_global_transform_with_canvas().get_scale().x * get_viewport().get_final_transform().get_scale().x
	var os := clampf(scale, 1.0, 3.0)
	var img := await FlameBake.rasterize(self, _label, Vector2.ZERO, size_px, 0, os)
	if gen != _gen or img == null or img.is_empty():
		return
	material_chrome.set_shader_parameter(&"emboss_px", 2.0 * os)
	_display.texture = ImageTexture.create_from_image(img)
	_display.position = Vector2.ZERO
	_display.size = size_px
	_display.visible = true
	_label.visible = false
