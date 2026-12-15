extends "res://trailer/trailer_shot.gd"
## S16 (bar 32, 4 beats): the editor's « Réglages », the Musique list.
## b1 the list opens (real click), b2-b3 the highlight runs Ligne droite →
## Paddock 74 → Reel du pilote, b4 Reel du pilote is picked (its one-line
## theme appears under the list). Tight, still framing on the list.
## 1 s handles: the action runs t = 1.0 .. 2.667.

const Fx := preload("res://trailer/features/features_fx.gd")
const In := preload("res://trailer/features/features_input.gd")
const HANDLE := 1.0
const ZOOM := 1.6

var e: Node
var music: OptionButton


func _init() -> void:
	duration = HANDLE + 4 * 60.0 / 144.0 + HANDLE
	bpm = 144.0


func setup() -> void:
	await go(&"track_editor", {"new": true})
	e = screen()
	await wait(0.5)
	await _draw_s15_track()
	e.set_mode(TrackEditorState.Mode.SETTINGS)
	await wait(0.4)
	music = e.inspector.current().get(&"music")
	var r := music.get_global_rect()
	var c := e as Control
	# Pivot that puts the list (and its popup below) at the centre of the frame.
	var target := Vector2(r.get_center().x, r.end.y + 30.0)
	var pivot := (c.size * 0.5 - target * ZOOM) / (1.0 - ZOOM)
	pivot.x = c.size.x  # the screen's right edge stays on the frame's
	Fx.ui_push(c, ZOOM, ZOOM, 0.01, pivot / c.size)
	music.get_popup().content_scale_factor = ZOOM


func timeline() -> void:
	Fx.ui_push(e as Control, ZOOM, ZOOM * 1.03, duration, (e as Control).pivot_offset / (e as Control).size)
	await at(HANDLE - 0.06)
	await click(music, 0.06)
	hover_at(Vector2(-4000, -4000))
	var pop := music.get_popup()
	var order := [MusicCatalog.SONGS.find(&"ligne_droite"), MusicCatalog.SONGS.find(&"paddock_74"),
			MusicCatalog.SONGS.find(&"reel_du_pilote")]
	for i in order.size():
		await at(HANDLE + beat_seconds(1 + i * 0.5))
		if pop.visible:
			pop.set_focused_item(int(order[i]))
	await at(HANDLE + beat_seconds(3))
	var pick := int(order[2])
	if pop.visible:
		pop.id_pressed.emit(pop.get_item_id(pick))
		pop.hide()
	if music.selected != pick:
		music.select(pick)
		music.item_selected.emit(pick)


## Pre-roll: the same track as S15 (three real drags, a corner at the dent,
## limit 2), so the editor is valid (no warning) and the cut matches.
func _draw_s15_track() -> void:
	const DRAGS := [[2, Vector2(470, 410)], [1, Vector2(870, 500)], [3, Vector2(70, 500)]]
	var b: Control = e.board
	for d: Array in DRAGS:
		var from: Vector2 = b.get_global_transform() * b.world_to_screen(e.ed.doc.spline.get_point(int(d[0])).position)
		await In.drag(self, from, d[1], 0.1)
		await wait(0.1)
	e.set_mode(TrackEditorState.Mode.SPACES)
	await wait(0.3)
	var dent: Vector2 = b.get_global_transform() * b.world_to_screen(e.ed.doc.spline.get_point(2).position)
	hover_at(dent)
	await frames(1)
	_mouse_button(dent, true)
	await frames(2)
	_mouse_button(dent, false)
	await wait(0.2)
	e.tools.spaces.toggle_corner(2)
	hover_at(Vector2(-4000, -4000))
	await wait(0.5)
