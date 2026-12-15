extends RefCounted
## Shared state and helpers of the race beats (see race_beats.gd). The screen
## provides `ctx` (duck-typed): cockpit_player() -> int, hand_visible() -> bool,
## shot(key) (awaitable screenshot hook, no-op outside demos).

const CardFly := preload("res://presentation/cards/card_fly.gd")
const FloatText := preload("res://presentation/fx/float_text.gd")
const ScreenFlash := preload("res://presentation/fx/screen_flash.gd")
const StepStates := preload("res://presentation/race/step_states.gd")
const ViewModel := preload("res://presentation/race/race_view_model.gd")
const CaptionFeed := preload("res://presentation/race/caption_feed.gd")
const R := preload("res://ui/text/txt_race.gd")
const RaceHud := preload("res://presentation/race/race_hud.gd")
const MAX_FLYING := 5

## Runs a coroutine in the background (to act or shoot mid-animation).
class Job:
	extends RefCounted
	signal finished
	var done := false

	func run(task: Callable) -> Job:
		_go(task)
		return self

	func wait() -> void:
		if not done:
			await finished

	func _go(task: Callable) -> void:
		await task.call()
		done = true
		finished.emit()


var hud: RaceHud
var director: Node ## director.gd
var ctx: Object
var vm: ViewModel = ViewModel.new()
var steps: StepStates = StepStates.new()
var names: Array[String] = []
var colors: Array[Color] = []
var final_lap_announced := false
var _skip_spin_move := {}


func setup(p_hud: RaceHud, p_director: Node, p_ctx: Object, p_names: Array[String], p_colors: Array[Color]) -> void:
	hud = p_hud
	director = p_director
	ctx = p_ctx
	names = p_names
	colors = p_colors


func name_of(p: int) -> String:
	return names[p] if p >= 0 and p < names.size() else "?"


func color_of(p: int) -> Color:
	return colors[p] if p >= 0 and p < colors.size() else Look.MUSTARD


func instant() -> bool:
	return director == null or bool(director.call(&"instant"))


func wait(base: float) -> void:
	if director != null:
		await director.call(&"wait", base)


## Short caption over the board (Txt.caption of the event, coloured by tone).
func caption(ev: Dictionary, text_override: String = "") -> void:
	var text_value := text_override if text_override != "" else Txt.caption(ev, names, Session.card_face)
	if text_value == "" or instant():
		return
	var p := int(ev.get("p", -1))
	if p >= 0 and not text_value.contains(name_of(p)):
		text_value = "%s : %s" % [name_of(p), text_value]
	hud.captions.push(text_value, Txt.caption_tone(ev), color_of(p) if p >= 0 else Color.TRANSPARENT)


func sfx(cue: StringName, opts: Dictionary = {}) -> void:
	if instant():
		return
	var s := hud.get_node_or_null(^"/root/Sfx") if hud.is_inside_tree() else null
	if s != null:
		s.call(&"play", cue, opts)


func is_cockpit(p: int) -> bool:
	return ctx != null and int(ctx.call(&"cockpit_player")) == p


## True when [param p]'s hand is on screen (cockpit owner, not covered).
func hand_shown(p: int) -> bool:
	return is_cockpit(p) and bool(ctx.call(&"hand_visible"))


func shot(key: String) -> void:
	if ctx != null and ctx.has_method(&"shot"):
		await ctx.call(&"shot", key)


## Screen position of a car (centre of the free area if unknown).
func car_screen(p: int) -> Vector2:
	var b: BoardView = hud.board
	return b.get_global_transform() * b.world_to_screen(b.car_position(p))


## Point just right of the standings column, level with [param p]'s row
## (floats there never cover the names); [param dy] staggers two floats.
func beside_row(p: int, dy: float = 0.0) -> Vector2:
	return Vector2(RaceHud.LEFT + 10.0, hud.standings.row_center(p).y + dy)


## Banner over the screen; returns when gone. [param shot_key] shoots mid-banner.
func banner(title: String, subtitle: String, color: Color, hold: float = 1.0, shot_key: String = "") -> void:
	if instant() or not hud.is_inside_tree():
		return
	var job := Job.new().run(func() -> void: await KitBanner.play(hud, title, subtitle, color, hold))
	if shot_key != "":
		await wait(0.45)
		await shot(shot_key)
	await job.wait()


## Cockpit counters of the cockpit player from the view model.
func sync_counters(animate: bool = true) -> void:
	var q := int(ctx.call(&"cockpit_player")) if ctx != null else -1
	var st := vm.player(q)
	if st.is_empty():
		return
	hud.cockpit.set_counters(int(st["engine"]), int(st["deck"]), int(st["discard"]), animate and not instant())


## Flies up to MAX_FLYING copies of [param card] between two points.
func fly_copies(card: Dictionary, amount: int, from: Vector2, to: Vector2) -> void:
	if instant() or amount <= 0:
		return
	var cards: Array = []
	for i in mini(amount, MAX_FLYING):
		cards.append(card)
	await CardFly.fly_many(hud.fx_layer, cards, from, to, {"seconds": director.call(&"seconds", 0.5) * _anim(), "stagger": 0.08})


## Corner id of the corner numbered [param number] (-1 if unknown).
func corner_id(number: int) -> int:
	var model := hud.board.track() as TrackModel
	if model == null:
		return -1
	for c in model.corners():
		if c.number == number:
			return c.id
	return -1


func _anim() -> float:
	var s := hud.get_node_or_null(^"/root/Settings") if hud.is_inside_tree() else null
	return maxf(float(s.get(&"anim_speed")), 0.01) if s != null else 1.0
