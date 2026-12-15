extends Control
## Draws one card (face or back) from the card wire dictionary (DESIGN §3.1).
## Owned and positioned by [CardView]; all geometry scales with the card height.

const BASE_HEIGHT := 148.0
const MIN_SQUEEZE := 0.72 ## Narrowest horizontal squeeze of a long title.
const _KIND_STYLE := {
	"speed": {"face": Look.CARDBOARD, "band": Look.INK, "band_text": Look.CARDBOARD, "ink": Look.TEXT_ON_LIGHT},
	"starter": {"face": Look.CARDBOARD, "band": Look.MUSTARD, "band_text": Look.TEXT_ON_LIGHT, "ink": Look.TEXT_ON_LIGHT},
	"upgrade": {"face": Look.CARDBOARD, "band": Look.FUEL_BLUE, "band_text": Look.TEXT, "ink": Look.TEXT_ON_LIGHT},
	"heat": {"face": Color("3a1a13"), "band": Color("561f12"), "band_text": Color("ffb08a"), "ink": Look.HEAT},
	"stress": {"face": Color("2a2042"), "band": Color("3c2c66"), "band_text": Color("d6c4ff"), "ink": Look.STRESS},
}

var card: Dictionary = {}
var face_up: bool = true
var title_text: String = ""
var rules_text: String = ""
var resolved_speed: int = -1
var chosen_speed: int = -1
var outline_color: Color = Color.TRANSPARENT
var glow_color: Color = Color.TRANSPARENT
var glow_strength: float = 0.0
var raised: bool = false


func _draw() -> void:
	var s := size.y / BASE_HEIGHT
	var rect := Rect2(Vector2.ZERO, size)
	var radius := int(round(8.0 * s))
	_draw_shadow_and_glow(rect, radius, s)
	if face_up:
		_draw_face(rect, radius, s)
	else:
		_draw_back(rect, radius, s)
	if outline_color.a > 0.0:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_corner_radius_all(radius + 2)
		ring.set_border_width_all(maxi(2, int(round(3.0 * s))))
		ring.border_color = outline_color
		ring.set_expand_margin_all(2.0 * s)
		ring.anti_aliasing = true
		draw_style_box(ring, rect)


func _draw_shadow_and_glow(rect: Rect2, radius: int, s: float) -> void:
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0, 0, 0, 0)
	shadow.set_corner_radius_all(radius)
	shadow.shadow_color = Color(0, 0, 0, 0.55 if raised else 0.38)
	shadow.shadow_size = int(round((16.0 if raised else 6.0) * s))
	shadow.shadow_offset = Vector2(0, (10.0 if raised else 3.0) * s)
	draw_style_box(shadow, rect)
	if glow_strength > 0.0 and glow_color.a > 0.0:
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(0, 0, 0, 0)
		glow.set_corner_radius_all(radius)
		glow.shadow_color = Color(glow_color, glow_color.a * glow_strength)
		glow.shadow_size = int(round(18.0 * s))
		draw_style_box(glow, rect)


func _style() -> Dictionary:
	return _KIND_STYLE.get(str(card.get("kind", "speed")), _KIND_STYLE["speed"])


func _draw_face(rect: Rect2, radius: int, s: float) -> void:
	var style := _style()
	var kind := str(card.get("kind", "speed"))
	var body := StyleBoxFlat.new()
	body.bg_color = style["face"]
	body.set_corner_radius_all(radius)
	body.set_border_width_all(maxi(1, int(round(1.0 * s))))
	body.border_color = (style["face"] as Color).darkened(0.25)
	body.anti_aliasing = true
	draw_style_box(body, rect)
	# Printed inner frame.
	var inner := rect.grow(-4.0 * s)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.set_corner_radius_all(maxi(2, radius - 3))
	frame.set_border_width_all(1)
	frame.border_color = Color((style["ink"] as Color), 0.16)
	draw_style_box(frame, inner)
	var band_h := 21.0 * s
	_draw_band(inner, band_h, s, style)
	var bottom_h := _draw_footer(inner, s, kind)
	var content := Rect2(inner.position.x, inner.position.y + band_h,
		inner.size.x, inner.size.y - band_h - bottom_h)
	var symbols: Array = card.get("symbols", [])
	var chips_h := 0.0
	if not symbols.is_empty():
		chips_h = _draw_symbols(content, symbols, s)
	var rules_h := 0.0
	if rules_text != "" and s >= 1.3:
		var room := content.size.y - chips_h - content.size.y * 0.42
		rules_h = _draw_rules(Rect2(content.position, Vector2(content.size.x, content.size.y - chips_h)), s, style, room)
	var center := Rect2(content.position, Vector2(content.size.x, content.size.y - chips_h - rules_h))
	_draw_center(center, s, style, kind)
	if resolved_speed >= 0:
		_draw_resolved_badge(rect, s)


func _draw_band(inner: Rect2, band_h: float, s: float, style: Dictionary) -> void:
	var band := StyleBoxFlat.new()
	band.bg_color = style["band"]
	band.corner_radius_top_left = maxi(2, int(round(5.0 * s)))
	band.corner_radius_top_right = band.corner_radius_top_left
	band.anti_aliasing = true
	draw_style_box(band, Rect2(inner.position, Vector2(inner.size.x, band_h)))
	var font := Look.FONT_BODY
	var fs := maxi(10, int(round(13.0 * s)))
	var pad := 6.0 * s
	var label := title_text.to_upper()
	var speed_tag := _corner_value()
	var tag_w := 0.0
	if speed_tag != "":
		tag_w = Look.FONT_DISPLAY.get_string_size(speed_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + pad
		draw_string(Look.FONT_DISPLAY, Vector2(inner.end.x - tag_w, inner.position.y + band_h * 0.5 + fs * 0.36),
			speed_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, style["band_text"])
	var max_w := inner.size.x - pad * 2.0 - tag_w
	fs = _fit(font, label, max_w, fs, maxi(9, int(round(10.0 * s))))
	# Long titles ("4 ROUES MOTRICES") are squeezed horizontally rather than cut.
	var squeeze := clampf(max_w / maxf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, 1.0), MIN_SQUEEZE, 1.0)
	var at := Vector2(inner.position.x + pad, inner.position.y + band_h * 0.5 + fs * 0.36)
	draw_set_transform(at, 0.0, Vector2(squeeze, 1.0))
	draw_string(font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, max_w / squeeze, fs, style["band_text"],
		TextServer.JUSTIFICATION_NONE)
	draw_set_transform(Vector2.ZERO)


func _corner_value() -> String:
	var speeds: Array = card.get("speeds", [])
	if speeds.size() == 1:
		return str(speeds[0])
	return ""


func _draw_footer(inner: Rect2, s: float, kind: String) -> float:
	var h := 9.0 * s
	var strip := Rect2(inner.position.x + 3.0 * s, inner.end.y - h - 2.0 * s, inner.size.x - 6.0 * s, h)
	if kind == "heat" or kind == "stress":
		draw_rect(strip, Color((_style()["ink"] as Color), 0.22))
		return h + 4.0 * s
	var stripe := 7.0 * s
	var x := strip.position.x - stripe
	draw_rect(strip, Look.KERB_WHITE)
	var flip := false
	while x < strip.end.x:
		var a := maxf(x, strip.position.x)
		var b := minf(x + stripe, strip.end.x)
		if flip and b > a:
			draw_rect(Rect2(a, strip.position.y, b - a, h), Look.RACE_RED)
		flip = not flip
		x += stripe
	draw_rect(strip, Color(0, 0, 0, 0.25), false, 1.0)
	return h + 4.0 * s


func _draw_center(area: Rect2, s: float, style: Dictionary, kind: String) -> void:
	var ink: Color = style["ink"]
	var speeds: Array = card.get("speeds", [])
	if kind == "heat" or kind == "stress":
		var icon_px := int(minf(area.size.x, area.size.y) * 0.72)
		var tex := Icons.tex(&"heat" if kind == "heat" else &"stress", icon_px, ink)
		draw_texture(tex, area.get_center() - Vector2(icon_px, icon_px) * 0.5)
		return
	if speeds.is_empty():
		var px := int(minf(area.size.x, area.size.y) * 0.6)
		draw_texture(Icons.tex(&"plus", px, Look.TEXT_ON_LIGHT_MUTED), area.get_center() - Vector2(px, px) * 0.5)
		return
	var parts: PackedStringArray = []
	for v: Variant in speeds:
		parts.append(str(v))
	if parts.size() == 1:
		_draw_big_number(area, parts[0], s, ink, 66.0)
	else:
		_draw_multi_speed(area, parts, s, ink)


func _draw_big_number(area: Rect2, text: String, s: float, ink: Color, base: float) -> void:
	var font := Look.FONT_DISPLAY
	var fs := _fit(font, text, area.size.x * 0.86, int(round(base * s)), 12)
	fs = mini(fs, int(area.size.y * 0.95))
	var ascent := font.get_ascent(fs) * 0.72
	var pos := Vector2(area.position.x, area.get_center().y + ascent * 0.5)
	draw_string(font, pos + Vector2(0, 2.0 * s), text, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, fs, Color(0, 0, 0, 0.12))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, fs, ink)


func _draw_multi_speed(area: Rect2, parts: PackedStringArray, s: float, ink: Color) -> void:
	var font := Look.FONT_DISPLAY
	var n := parts.size()
	var cols := mini(n, 2)
	var rows := ceili(n / 2.0)
	var cell := Vector2(area.size.x / cols, area.size.y / rows)
	var fs := int(minf(cell.y * 0.62, cell.x * 0.62))
	for i in n:
		var c := Rect2(area.position + Vector2((i % cols) * cell.x, floorf(float(i) / cols) * cell.y), cell).grow(-3.0 * s)
		var chosen := chosen_speed == int(parts[i])
		var pill := StyleBoxFlat.new()
		pill.bg_color = Look.MUSTARD if chosen else Color(ink, 0.07)
		pill.set_corner_radius_all(int(round(6.0 * s)))
		pill.anti_aliasing = true
		draw_style_box(pill, c)
		var y := c.get_center().y + font.get_ascent(fs) * 0.36
		draw_string(font, Vector2(c.position.x, y), parts[i], HORIZONTAL_ALIGNMENT_CENTER, c.size.x, fs, ink)


func _draw_symbols(content: Rect2, symbols: Array, s: float) -> float:
	var chip_h := 22.0 * s
	var gap := 3.0 * s
	var max_w := content.size.x - 6.0 * s
	var rows: Array[Array] = [[]]
	var row_w := 0.0
	for sym: Dictionary in symbols:
		var w := minf(_chip_width(sym, chip_h, s), max_w)
		var needed := w if (rows.back() as Array).is_empty() else row_w + gap + w
		if needed > max_w and not (rows.back() as Array).is_empty():
			rows.append([])
			row_w = 0.0
			needed = w
		(rows.back() as Array).append([sym, w])
		row_w = needed
	var total_h := rows.size() * chip_h + (rows.size() - 1) * gap + 4.0 * s
	var y := content.end.y - total_h
	for row: Array in rows:
		var width := 0.0
		for item: Array in row:
			width += float(item[1])
		width += gap * (row.size() - 1)
		var x := content.position.x + (content.size.x - width) * 0.5
		for item: Array in row:
			_draw_chip(Rect2(x, y, float(item[1]), chip_h), item[0], s)
			x += float(item[1]) + gap
		y += chip_h + gap
	return total_h


func _chip_width(sym: Dictionary, chip_h: float, s: float) -> float:
	var label := _amount_label(str(sym.get("kind", "")), int(sym.get("amount", 1)))
	var icon_px := chip_h * 0.76
	var w := icon_px + 8.0 * s
	if label != "":
		w += 2.0 * s + Look.FONT_DISPLAY.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(chip_h * 0.58))).x
	return w


func _draw_chip(r: Rect2, sym: Dictionary, s: float) -> void:
	var kind := str(sym.get("kind", ""))
	var mandatory := kind in ["plus", "heat", "scrap", "adjust_limit"]
	var accent := Palette.symbol_color(kind)
	var chip := StyleBoxFlat.new()
	chip.set_corner_radius_all(int(round(5.0 * s)))
	chip.anti_aliasing = true
	if mandatory:
		chip.bg_color = Look.INK
	else:
		chip.bg_color = Color(Look.INK, 0.07)
		chip.set_border_width_all(maxi(1, int(round(1.2 * s))))
		chip.border_color = Color(Look.INK, 0.4)
	draw_style_box(chip, r)
	var icon_px := int(round(r.size.y * 0.76))
	var label := _amount_label(kind, int(sym.get("amount", 1)))
	var fs := int(round(r.size.y * 0.58))
	var icon_color := accent.lightened(0.1) if mandatory else accent.darkened(0.45)
	var x := r.position.x + 4.0 * s
	draw_texture(Icons.tex(Icons.for_symbol(kind), icon_px, icon_color),
		Vector2(x, r.position.y + (r.size.y - icon_px) * 0.5))
	if label != "":
		var text_color := Look.TEXT if mandatory else Look.TEXT_ON_LIGHT
		draw_string(Look.FONT_DISPLAY, Vector2(x + icon_px + 2.0 * s, r.get_center().y + fs * 0.37),
			label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_color)


static func _amount_label(kind: String, amount: int) -> String:
	if kind in ["refresh", "direct_play", "accelerate"]:
		return ""
	if kind == "adjust_limit":
		return "%+d" % amount
	return str(amount) if amount > 1 or kind in ["heat", "scrap", "cooldown", "salvage", "slipstream", "reduce_stress"] else ""


func _draw_rules(area: Rect2, s: float, style: Dictionary, max_h: float) -> float:
	var font := Look.FONT_BODY
	var fs := maxi(14, int(round(10.0 * s)))
	var width := area.size.x - 10.0 * s
	var line_h := font.get_height(fs)
	var lines := clampi(int(max_h / line_h), 0, 3)
	if lines == 0:
		return 0.0
	var h := font.get_multiline_string_size(rules_text, HORIZONTAL_ALIGNMENT_CENTER, width, fs, lines).y
	var top := area.end.y - h - 3.0 * s
	draw_multiline_string(font, Vector2(area.position.x + 5.0 * s, top + font.get_ascent(fs)), rules_text,
		HORIZONTAL_ALIGNMENT_CENTER, width, fs, lines, Color((style["ink"] as Color), 0.8))
	return h + 5.0 * s


func _draw_resolved_badge(rect: Rect2, s: float) -> void:
	var d := 34.0 * s
	var c := Vector2(rect.end.x - d * 0.42, rect.position.y + d * 0.42)
	draw_circle(c + Vector2(0, 2.0 * s), d * 0.5, Color(0, 0, 0, 0.35))
	draw_circle(c, d * 0.5, Look.MUSTARD)
	draw_circle(c, d * 0.5, Look.INK, false, 2.0 * s, true)
	var fs := int(round(20.0 * s))
	draw_string(Look.FONT_DISPLAY, Vector2(c.x - d * 0.5, c.y + fs * 0.36), str(resolved_speed),
		HORIZONTAL_ALIGNMENT_CENTER, d, fs, Look.TEXT_ON_LIGHT)


func _draw_back(rect: Rect2, radius: int, s: float) -> void:
	var body := StyleBoxFlat.new()
	body.bg_color = Look.ASPHALT
	body.set_corner_radius_all(radius)
	body.set_border_width_all(maxi(2, int(round(3.0 * s))))
	body.border_color = Look.SURFACE_TOP
	body.anti_aliasing = true
	draw_style_box(body, rect)
	var inner := rect.grow(-9.0 * s)
	# Diagonal kerb sash across the card.
	var band_h := 26.0 * s
	var cy := inner.get_center().y
	var stripe := 10.0 * s
	var x := inner.position.x - band_h
	var flip := false
	while x < inner.end.x:
		var color := Look.RACE_RED if flip else Look.KERB_WHITE
		var x0 := maxf(x, inner.position.x)
		var x1 := minf(x + stripe, inner.end.x)
		if x1 > x0:
			draw_colored_polygon(PackedVector2Array([
				Vector2(x0, cy - band_h * 0.5 + (x0 - inner.position.x) * -0.18),
				Vector2(x1, cy - band_h * 0.5 + (x1 - inner.position.x) * -0.18),
				Vector2(x1, cy + band_h * 0.5 + (x1 - inner.position.x) * -0.18),
				Vector2(x0, cy + band_h * 0.5 + (x0 - inner.position.x) * -0.18)]), color)
		flip = not flip
		x += stripe
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.set_corner_radius_all(maxi(2, radius - 4))
	frame.set_border_width_all(1)
	frame.border_color = Color(Look.MUSTARD, 0.5)
	draw_style_box(frame, inner)
	var icon_px := int(round(28.0 * s))
	# Neutral back (no word, no flame) so face-down cards never read as Heat cards.
	var ring := inner.get_center()
	draw_circle(ring, 15.0 * s, Color("10151d"))
	draw_arc(ring, 15.0 * s, 0.0, TAU, 32, Look.MUSTARD, 2.0 * s, true)
	draw_texture(Icons.tex(&"flag", icon_px, Look.MUSTARD), ring - Vector2(icon_px, icon_px) * 0.5)


static func _fit(font: Font, text: String, max_width: float, start: int, minimum: int) -> int:
	var fs := start
	while fs > minimum and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_width:
		fs -= 1
	return fs
