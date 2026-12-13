class_name CarToken
extends Node2D

## One car on the board: body, upright number plate, soft shadow, exhaust,
## optional highlight ring and draft streaks. Holds its logical pose
## (progress/spot) so BoardView can animate it along the track.
## The node itself never rotates; parts rotate by `heading` (+ lean, + spin).

const Parts := preload("res://presentation/board/car_parts.gd")
const Fx := preload("res://presentation/board/board_fx.gd")

const PLATE_OFFSET := Vector2(-6.6, 0.0)
const EXHAUST_OFFSET := Vector2(-16.0, 0.0)
const MAX_LEAN := 0.32 ## rad
const LEAN_GAIN := 0.09 ## lean per rad/s of turning
const LEAN_RATE := 9.0

var player: int = -1
## Logical position on the track (fractional while animating).
var progress: float = 0.0
var spot: float = 0.0
## Driving direction (rad).
var heading: float = 0.0
## Extra yaw added on top of heading (spin-outs).
var spin: float = 0.0
## Shows exhaust puffs.
var moving: bool = false:
	set(value):
		moving = value
		_exhaust.emitting = value

var _body: CarSprite
var _plate: Parts.Plate
var _shadow: Parts.Shadow
var _ring: Parts.Ring
var _draft: Parts.Draft
var _exhaust: CPUParticles2D
var _lean := 0.0
var _last_heading := 0.0


func _init() -> void:
	_shadow = Parts.Shadow.new()
	_ring = Parts.Ring.new()
	_ring.visible = false
	_exhaust = Fx.exhaust()
	_draft = Parts.Draft.new()
	_draft.strength = 0.0
	_body = CarSprite.new()
	_plate = Parts.Plate.new()
	for part: Node2D in [_shadow, _ring, _exhaust, _draft, _body, _plate]:
		add_child(part)


## Identity and colour.
func setup(p: int, color: Color, number: int) -> void:
	player = p
	name = "Car%d" % p
	_body.body_color = color
	_ring.color = color
	_plate.number = number
	_plate.queue_redraw()


func body_color() -> Color:
	return _body.body_color


## Moves the car to a world pose (x axis = driving direction).
func set_pose(xf: Transform2D) -> void:
	position = xf.origin
	heading = xf.get_rotation()
	_apply_parts()


func set_highlighted(on: bool) -> void:
	_ring.visible = on


## 0..1 strength of the slipstream draft streaks.
func set_draft(strength: float) -> void:
	_draft.strength = strength


## World position of a point given in car-local coordinates (x forward).
func local_to_world(local: Vector2) -> Vector2:
	return position + local.rotated(heading + spin + _lean)


func _process(delta: float) -> void:
	# Lean (drift) into corners, from the heading's angular velocity.
	var turn := wrapf(heading - _last_heading, -PI, PI)
	_last_heading = heading
	var target := clampf(turn / maxf(delta, 0.0001) * LEAN_GAIN, -MAX_LEAN, MAX_LEAN) if moving else 0.0
	_lean = lerpf(_lean, target, 1.0 - exp(-LEAN_RATE * delta))
	_apply_parts()


func _apply_parts() -> void:
	var yaw := heading + spin + _lean
	_body.rotation = yaw
	_draft.rotation = yaw
	_shadow.heading = yaw
	_plate.position = PLATE_OFFSET.rotated(yaw)
	_exhaust.position = EXHAUST_OFFSET.rotated(yaw)
	_exhaust.rotation = yaw
