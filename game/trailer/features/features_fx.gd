extends RefCounted
## Trailer « features » shots helpers (debug only, never reachable from the
## game's UI; game/trailer/ is excluded from exports): a stand-alone board
## backdrop, a blur / darken / vignette veil for title cards, a horizontal
## whip-pan blur, and a UI push-in (scales a screen around its centre).

const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float radius = 10.0;
uniform float darken = 0.5;
uniform float vignette = 0.75;
uniform vec3 tint = vec3(0.10, 0.07, 0.06);
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * radius;
	vec3 c = vec3(0.0);
	float w = 0.0;
	for (int y = -4; y <= 4; y++) {
		for (int x = -4; x <= 4; x++) {
			float k = exp(-float(x * x + y * y) / 10.0);
			c += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px * 0.5, 2.0).rgb * k;
			w += k;
		}
	}
	c /= w;
	c = mix(c, tint, darken);
	vec2 d = (SCREEN_UV - 0.5) * vec2(1.0, 0.8);
	c *= 1.0 - vignette * smoothstep(0.15, 0.75, length(d));
	COLOR = vec4(c, 1.0);
}
"""

const WHIP_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount = 0.0; // blur length, fraction of the screen width
void fragment() {
	vec3 c = vec3(0.0);
	for (int i = -12; i <= 12; i++) {
		c += texture(screen_tex, SCREEN_UV + vec2(amount * float(i) / 12.0, 0.0)).rgb;
	}
	COLOR = vec4(c / 25.0, step(0.0005, amount));
}
"""


## A stand-alone BoardView (full rect under [param parent]) showing
## [param track_id] (or [param doc], a track document) with cars placed at
## [param cars]: Array of [progress, spot] (car i = seat colour i).
static func board(parent: Node, track_id: String, cars: Array = [], doc: Dictionary = {}) -> BoardView:
	var b := BoardView.new()
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	b.set_track(TrackLibrary.from_document(doc, track_id) if not doc.is_empty() else TrackLibrary.load(track_id))
	var positions := {}
	for i in cars.size():
		b.add_car(i, Palette.player_color(i), i + 1)
		positions[i] = {"progress": int(cars[i][0]), "spot": int(cars[i][1])}
	b.place_cars(positions)
	return b


## Full-screen veil that blurs, darkens and vignettes what is drawn under it
## (add it to an overlay layer above the board, below the card).
static func blur_veil(parent: Node, radius: float = 10.0, darken: float = 0.5, vignette: float = 0.75) -> ColorRect:
	var r := _shader_rect(BLUR_SHADER)
	var m := r.material as ShaderMaterial
	m.set_shader_parameter(&"radius", radius)
	m.set_shader_parameter(&"darken", darken)
	m.set_shader_parameter(&"vignette", vignette)
	parent.add_child(r)
	return r


## Full-screen horizontal motion blur, off until whip() animates it.
static func whip_veil(parent: Node) -> ColorRect:
	var r := _shader_rect(WHIP_SHADER)
	(r.material as ShaderMaterial).set_shader_parameter(&"amount", 0.0)
	parent.add_child(r)
	return r


## Animates [param veil]'s blur 0 → [param peak] → 0 (peak at mid-time).
static func whip(veil: ColorRect, seconds: float = 0.2, peak: float = 0.09) -> void:
	var tw := veil.create_tween()
	tw.tween_property(veil.material, ^"shader_parameter/amount", peak, seconds * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(veil.material, ^"shader_parameter/amount", 0.0, seconds * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Scales [param c] (a full-rect screen) from [param from] to [param to]
## around [param focus] (0..1 of its size) over [param seconds].
static func ui_push(c: Control, from: float, to: float, seconds: float, focus: Vector2 = Vector2(0.5, 0.5)) -> Tween:
	c.pivot_offset = c.size * focus
	c.scale = Vector2.ONE * from
	var tw := c.create_tween()
	tw.tween_property(c, ^"scale", Vector2.ONE * to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw


## Holds [param c] at [param zoom] and pans it from [param from_focus] to
## [param to_focus] (0..1 of its size: the point that stays put on screen).
static func ui_pan(c: Control, zoom: float, from_focus: Vector2, to_focus: Vector2, seconds: float) -> Tween:
	c.scale = Vector2.ONE * zoom
	c.pivot_offset = c.size * from_focus
	var tw := c.create_tween()
	tw.tween_property(c, ^"pivot_offset", c.size * to_focus, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw


static func _shader_rect(code: String) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	return r
