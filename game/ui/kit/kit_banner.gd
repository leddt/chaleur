class_name KitBanner
extends Control
## Full-width caption banner ("Tour de Léa — 1er à jouer", "Tête-à-queue !"):
## slides in with a colour bar and kerb accent, holds, slides out.
##
## [codeblock]
## await KitBanner.play(self, "Tour de Léa", "1er à jouer", Palette.player_color(0))
## KitBanner.play(self, "Tête-à-queue !", "Virage 2", Look.DANGER, 1.4)  # fire & forget
## [/codeblock]
## Hold time is scaled by the animation-speed setting.

signal finished

var _band: PanelContainer
var _title: Label
var _subtitle: Label
var _bar: ColorRect


## Plays a banner over [param host]'s window and resolves when it is gone.
static func play(host: Node, title: String, subtitle: String = "", color: Color = Look.MUSTARD,
		hold: float = 1.1) -> void:
	var banner := KitBanner.new()
	banner._build(title, subtitle, color)
	var layer := CanvasLayer.new()
	layer.layer = 80
	host.get_tree().root.add_child(layer)
	layer.add_child(banner)
	banner.finished.connect(layer.queue_free)
	banner._animate(hold)
	await banner.finished


## Builds the banner without animating (for static previews / screenshots).
static func preview(title: String, subtitle: String, color: Color) -> KitBanner:
	var banner := KitBanner.new()
	banner._build(title, subtitle, color)
	return banner


func _build(title: String, subtitle: String, color: Color) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Look.INK, 0.94)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 12
	sb.content_margin_bottom = 0
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 24
	_band.add_theme_stylebox_override(&"panel", sb)
	_band.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 10)
	_band.add_child(stack)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 18)
	stack.add_child(row)
	_bar = ColorRect.new()
	_bar.color = color
	_bar.custom_minimum_size = Vector2(8, 54)
	row.add_child(_bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", -2)
	row.add_child(col)
	_title = Label.new()
	_title.theme_type_variation = &"Title"
	_title.add_theme_font_size_override(&"font_size", Look.FS_XXL)
	_title.text = title
	col.add_child(_title)
	_subtitle = Label.new()
	_subtitle.theme_type_variation = &"Subheading"
	_subtitle.add_theme_color_override(&"font_color", color.lightened(0.2))
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	col.add_child(_subtitle)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(0, 5)
	kerb.color_a = color
	kerb.stripe_width = 12.0
	stack.add_child(kerb)


func _animate(hold: float) -> void:
	var look := get_node_or_null(^"/root/Look")
	var held := float(look.call(&"motion", hold)) if look != null else hold
	var width := get_viewport_rect().size.x
	_band.position.x = -width
	modulate.a = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.set_parallel()
	tw.tween_property(_band, ^"position:x", 0.0, 0.32)
	tw.tween_property(self, ^"modulate:a", 1.0, 0.2)
	tw.chain().tween_interval(held)
	tw.chain().tween_property(_band, ^"position:x", width, 0.28).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, ^"modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(finished.emit)
