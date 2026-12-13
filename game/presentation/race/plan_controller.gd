extends RefCounted
## Plan screen logic (DESIGN §5.2, steps 1–2 for one local human): gear
## shifter + hand + live summary (cards for the gear, double-shift Heat, Speed
## range with unknown Stress, ghost car and corner forecast). "Valider" is
## disabled with the engine's own reason (Session.check); "Modifier" unplans.

signal submitted(player: int, cards: Array[String])
signal withdrawn(player: int)

const PlanSummary := preload("res://presentation/race/plan_summary.gd")
const R := preload("res://ui/text/txt_race.gd")
const RaceHud := preload("res://presentation/race/race_hud.gd")

var hud: RaceHud
var player := -1
var gear := 1
var _opts: Dictionary = {}
var _hand: Array = []
var _lines: Array[Label] = []
var _open := false
var _reach := 0.0 ## Progress the plan camera frames at least (car + likely reach).


func _init(p_hud: RaceHud) -> void:
	hud = p_hud
	hud.cockpit.shifter.gear_selected.connect(_on_gear)
	hud.cockpit.hand.selection_changed.connect(func(_ids: Array[String]) -> void: _refresh())


func is_open() -> bool:
	return _open


## Shows the plan of local human [param p] (planned or not).
func open(p: int, player_name: String, color: Color) -> void:
	player = p
	_lines.clear()
	_open = true
	_opts = Session.options(p).get("plan", {})
	var me: Dictionary = Session.view_snapshot(p).get("me", {})
	_hand = me.get("hand", [])
	var cockpit := hud.cockpit
	cockpit.set_hand_owner(R.hand_owner(player_name), color)
	cockpit.set_cover("")
	cockpit.set_empty_message("")
	cockpit.set_hand_cards(_hand)
	cockpit.shifter.set_current(int(_opts.get("current_gear", 1)))
	cockpit.shifter.set_options(_opts.get("gears", []))
	var planned: Variant = me.get("plan")
	if bool(_opts.get("planned", false)) and planned is Dictionary:
		gear = int((planned as Dictionary).get("gear", 1))
		cockpit.shifter.select(gear, false)
		_show_locked(player_name, color, (planned as Dictionary).get("cards", []))
		return
	gear = int(_opts.get("current_gear", 1))
	cockpit.shifter.interactive = true
	cockpit.hand.set_highlighted_ids([])
	cockpit.hand.set_selected([])
	hud.action.show_header(R.PLAN_EYEBROW, R.plan_title(player_name), R.PLAN_HINT, color)
	_lines.clear()
	_lines.append(hud.action.add_line("", Look.TEXT, Look.FS_M, &"gear"))
	_lines.append(hud.action.add_line("", Look.HEAT, Look.FS_S, &"heat"))
	_lines.append(hud.action.add_line("", Look.TEXT, Look.FS_M, &"boost"))
	_lines.append(hud.action.add_line("", Look.WARNING, Look.FS_S, &"info"))
	_apply_gear(gear)
	var from := int(Session.public_snapshot()["players"][p].get("progress", 0))
	_reach = from + PlanSummary.likely_reach(_hand)
	hud.board.frame_span(p, _reach)
	hud.board.highlight_car(p)
	_wire_focus()


## Keyboard: the shifter has the focus first; Tab goes shifter → hand → Valider.
func _wire_focus() -> void:
	var shifter: Control = hud.cockpit.shifter
	var hand: Control = hud.cockpit.hand
	var primary: Control = hud.action.primary_button()
	shifter.focus_next = shifter.get_path_to(hand)
	hand.focus_previous = hand.get_path_to(shifter)
	hand.focus_next = hand.get_path_to(primary)
	primary.focus_previous = primary.get_path_to(hand)
	primary.focus_next = primary.get_path_to(shifter)
	KitFx.focus_later(shifter)


## Hides the plan widgets (ghost, forecast, interactive shifter).
func close() -> void:
	_open = false
	hud.cockpit.shifter.interactive = false
	hud.cockpit.clear_shift_costs()
	hud.forecast.visible = false
	hud.board.hide_ghost(player)


func set_gear(g: int) -> void:
	hud.cockpit.shifter.select(g, true)
	_on_gear(g)


func select_cards(ids: Array) -> void:
	hud.cockpit.hand.set_selected(ids)


## Current summary (PlanSummary.compute) of the plan being built.
func summary() -> Dictionary:
	return PlanSummary.compute(_opts, _hand, hud.cockpit.hand.selected_ids(), gear)


func command() -> Dictionary:
	return {"type": "plan", "gear": gear, "cards": hud.cockpit.hand.selected_ids()}


## Engine verdict on the plan being built (reason "" when valid).
func verdict() -> String:
	var r: CmdResult = Session.check(player, command())
	return "" if r.ok else Txt.reason(r.reason, r.reason_args)


func submit() -> bool:
	if not _open or verdict() != "":
		return false
	var cards: Array[String] = hud.cockpit.hand.selected_ids()
	var r: CmdResult = Session.submit(player, command())
	if not r.ok:
		KitToast.show_on(hud, Txt.reason(r.reason, r.reason_args), &"warning")
		return false
	close()
	submitted.emit(player, cards)
	return true


func unplan() -> bool:
	var r: CmdResult = Session.submit(player, {"type": "unplan"})
	if not r.ok:
		KitToast.show_on(hud, Txt.reason(r.reason, r.reason_args), &"warning")
		return false
	withdrawn.emit(player)
	return true


func _on_gear(g: int) -> void:
	if not _open:
		return
	_apply_gear(g)


func _apply_gear(g: int) -> void:
	gear = g
	var opt := PlanSummary.gear_option(_opts, g)
	var cluttered := bool(opt.get("cluttered", false))
	var hand: HandView = hud.cockpit.hand
	hand.max_selection = int(opt.get("cards_required", g))
	hand.set_disabled_ids(PlanSummary.unplayable_ids(_opts, _hand, cluttered), Txt.reason(&"heat_not_playable"))
	if cluttered:
		hud.hints.offer("plan_cluttered")
	_refresh()


func _refresh() -> void:
	if not _open or _lines.size() < 4:
		return
	var s := summary()
	_lines[0].text = R.gear_summary(gear, int(s["required"]))
	_lines[1].text = R.shift_cost(int(s["cost"]))
	_lines[1].get_parent().visible = int(s["cost"]) > 0
	_lines[2].text = R.plan_speed(int(s["low"]), int(s["high"]), int(s["stress"]), int(s["plus"]))
	var note := R.PLAN_CLUTTERED if bool(s["cluttered"]) else R.cards_left(int(s["left"]))
	_lines[3].text = note
	_lines[3].add_theme_color_override(&"font_color", Look.WARNING if bool(s["cluttered"]) or int(s["left"]) > 0 else Look.SUCCESS)
	var reason := verdict()
	hud.action.set_primary(R.PLAN_SUBMIT, submit, reason, &"check")
	_preview(s)


## Ghost at the lowest landing; forecast over the whole Speed range (each
## corner checked at the lowest and the highest Speed).
func _preview(s: Dictionary) -> void:
	if int(s["count"]) == 0:
		hud.board.hide_ghost(player)
		hud.forecast.visible = false
		return
	var low := Session.preview_move(player, int(s["low"]))
	var high := low if int(s["high"]) <= int(s["low"]) else Session.preview_move(player, int(s["high"]))
	var to: Dictionary = low.get("to", {})
	hud.board.show_ghost(player, float(to.get("progress", 0)), float(to.get("spot", 0)))
	var far: Dictionary = high.get("to", to)
	hud.board.frame_span(player, maxf(_reach, float(far.get("progress", 0))))
	var rows := PlanSummary.corner_range_rows(low, high)
	var notes: Array[String] = []
	if int(s["plus"]) > 0:
		notes.append(R.FORECAST_PLUS_NOTE)
	hud.forecast.show_forecast(rows, R.plan_speed(int(s["low"]), int(s["high"]), int(s["stress"]), int(s["plus"])),
		int(s["stress"]) > 0, bool(low.get("finish", false)), "", notes)


func _show_locked(_player_name: String, color: Color, cards: Array) -> void:
	hud.cockpit.shifter.interactive = false
	hud.cockpit.hand.set_disabled_ids([])
	hud.cockpit.hand.max_selection = 0
	hud.cockpit.hand.set_highlighted_ids(cards)
	var waiting: Array[String] = []
	for q in Session.waiting_for():
		waiting.append(Session.names()[q])
	hud.action.show_header(R.PLAN_EYEBROW, R.PLAN_LOCKED, R.waiting_for(waiting), color)
	hud.action.add_line(R.gear_summary(gear, cards.size()), Look.TEXT, Look.FS_M, &"gear")
	hud.action.add_line(R.PLAN_DONE_HINT, Look.TEXT_MUTED, Look.FS_S, &"info")
	hud.cockpit.clear_shift_costs()
	hud.action.set_primary(R.PLAN_UNDO, unplan, "" if bool(Session.options(player).get("actions", {}).get("unplan", {}).get("ok", false)) else Txt.reason(&"not_planned"), &"arrow_left")
	hud.forecast.visible = false
	hud.board.hide_ghost(player)
	_open = false
