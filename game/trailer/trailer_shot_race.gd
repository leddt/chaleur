extends "res://trailer/trailer_shot_ui.gd"
## Trailer shot, race helpers (debug only; tools/trailer/README.md): open the
## real race screen at a scenario's moment or start a race, freeze / release
## the flow, play humans' choices through the real UI (plan, checklists),
## wait for director beats, hide the HUD.

const Catalog := preload("res://session/scenarios/scenario_catalog.gd")
const Runner := preload("res://session/scenarios/scenario_runner.gd")
const Scenario := preload("res://session/scenarios/scenario.gd")
const Cond := preload("res://session/scenarios/scenario_conditions.gd")
const Policies := preload("res://session/scenarios/scenario_policies.gd")
const LaunchArgs := preload("res://session/launch_args.gd")

## Live command of the opened scenario ({} or {"p", "cmd"}), see play_live().
var live: Dictionary = {}
var _hold_next := false
var _pilot := false
var _pilot_pace := 1.0
var _hud_hidden := false


## Opens the real screen at a scenario's moment: [param which] is a catalog
## name (`--scenario-list`) or a Scenario built in the shot (Scenario.new(),
## setup(), with_seats(), until = Cond.…). [param hold]: the race flow is
## frozen on arrival (no bot plays, the live command waits for play_live()).
func open_scenario(which: Variant, hold: bool = true) -> bool:
	var sc: Scenario = Catalog.find(str(which)) if not which is Scenario else which
	if sc == null:
		_fail("unknown scenario '%s'" % which)
		return false
	var r := Runner.run(sc)
	if not bool(r["ok"]):
		_fail(str(r["error"]))
		return false
	live = r["live"]
	Session.end_match()
	if not Session.open_save_data(r["save"], false):
		_fail("scenario '%s' did not open (%s)" % [sc.name, Session.last_error])
		return false
	Session.launch_options = {"shots_dir": "", "fast": false, "demo_humans": 0, "scenario": sc.name}
	return await _open_match(hold)


## Starts a fresh local race (never saved). Keys: track ("limoilou"), seats
## (4), humans (1: Léa, Max… first, then bots), seed (1), laps (0 = track
## default), garage ("off" | "draft" | "quick").
func start_race(opts: Dictionary = {}, hold: bool = false) -> bool:
	var sc := Scenario.new()
	sc.with_seats(int(opts.get("humans", 1)), int(opts.get("seats", 4)))
	var cfg := RaceConfig.make([], int(opts.get("laps", 0)), int(opts.get("seed", 1)))
	cfg.garage = LaunchArgs.garage_options(str(opts.get("garage", "off")))
	Session.end_match()
	if not Session.start_local(cfg, str(opts.get("track", "limoilou")), sc.seats, false):
		_fail("race refused (%s)" % Session.last_error)
		return false
	return await _open_match(hold)


func _open_match(hold: bool) -> bool:
	_hold_next = hold
	if not Router.route_changed.is_connected(_on_route):
		Router.route_changed.connect(_on_route)
	if not await go(Session.entry_route()):
		_fail("screen %s did not open" % Session.entry_route())
		return false
	if hold and race() != null and not Session.bots_pending():
		# Held, but a waiting human still gets the plan / checklist on screen.
		race().flow.held = false
		race().flow.advance()
		race().flow.held = true
	return true


func _on_route(_route: StringName) -> void:
	for i in 10:  # route_changed comes before the scene swap is flushed
		if screen() != null:
			break
		await get_tree().process_frame
	var r := race()
	if r == null:
		return
	if _hold_next:
		r.flow.held = true
	r.flow.input_opened.connect(_on_input)


# --- Accessors ---------------------------------------------------------------

func race() -> RaceScreen:
	return screen() as RaceScreen


## The race board, else the first BoardView on screen (editor, previews).
func board() -> BoardView:
	if race() != null:
		return race().hud.board
	return find_first(func(n: Node) -> bool: return n is BoardView and (n as BoardView).is_visible_in_tree()) as BoardView


# --- Flow --------------------------------------------------------------------

## Unfreezes the race flow: bots play on, humans are asked.
func release_flow() -> void:
	_hold_next = false
	if race() != null:
		race().flow.held = false
		race().flow.advance()


## Plays the scenario's live command: a human's plan through the plan UI
## (gear, cards clicked one by one, « Valider »), any other human command
## submitted directly; a bot's by releasing the flow. Also releases the flow.
func play_live(pace: float = 1.0) -> void:
	if live.is_empty():
		release_flow()
		return
	var p := int(live["p"])
	var cmd: Dictionary = live["cmd"]
	if not Session.seats[p].is_human():
		release_flow()
		return
	if str(cmd.get("type", "")) == "plan" and race() != null and race().plan.is_open() and race().plan.player == p:
		await plan(p, int(cmd["gear"]), cmd["cards"], pace)
	else:
		Session.submit(p, cmd)
	release_flow()


## Human [param p] plans through the real UI: shifts to [param gear], clicks
## [param cards] one by one, then « Valider ». Waits for the plan to open.
func plan(p: int, gear: int, cards: Array, pace: float = 1.0) -> bool:
	if not await wait_until(func() -> bool: return race() != null and race().plan.is_open() and race().plan.player == p, 30.0):
		return false
	var pc := race().plan
	if gear != pc.gear:
		pc.set_gear(gear)
		await wait(0.45 * pace)
	for id: Variant in cards:
		var hand: HandView = race().hud.cockpit.hand
		await click(hand.view_of(str(id)))
		if not str(id) in hand.selected_ids():  # the click missed: select it directly
			pc.select_cards(hand.selected_ids() + [str(id)])
		await wait(0.3 * pace)
	await wait(0.35 * pace)
	await click(race().hud.action.primary_button())
	await frames(2)
	return not pc.is_open() or pc.submit()


## The bot's choice (BotDriver, BALANCED) for seat [param p]: a legal command.
func decide(p: int) -> Dictionary:
	var backend: Variant = Session.get("_backend")
	return backend.call(&"bot_command", p, SeatInfo.BALANCED) if backend != null else {}


## Human seats play themselves through the real UI (bot decisions, plan
## clicked card by card, checklists answered) at [param pace] (1 = calm).
func autopilot(on: bool = true, pace: float = 1.0) -> void:
	_pilot = on
	_pilot_pace = pace
	var r := race()
	if not on or r == null:
		return
	var waiting := Session.waiting_for_local_humans()
	if r.plan.is_open():  # asked before the autopilot was on
		_on_input("plan", r.plan.player)
	elif r.resolve.current_mode != "" and not waiting.is_empty():
		_on_input(r.resolve.current_mode, waiting[0])
	else:
		r.flow.advance()


func _on_input(kind: String, p: int) -> void:
	if not _pilot:
		return
	await wait(0.5 * _pilot_pace)
	var r := race()
	if r == null:
		return
	match kind:
		"handoff":
			r.flow.accept_handoff()
		"cover":
			r.flow.reveal_hand()
		"plan":
			var cmd := decide(p)
			if str(cmd.get("type", "")) == "plan":
				await plan(p, int(cmd["gear"]), cmd["cards"], _pilot_pace)
		_:
			var cmd := decide(p)
			if cmd.is_empty():
				return
			if kind == "discard" and str(cmd.get("type", "")) == "discard":
				r.hud.cockpit.hand.set_selected(cmd.get("cards", []))
				await wait(0.4 * _pilot_pace)
			r.resolve.perform(cmd)


# --- Director ----------------------------------------------------------------

## Waits for the director's next beat of [param type] ("move", "corner",
## "spin_out", "cards_revealed", "slipstream"… game/core/README.md), of seat
## [param p] (-1 any). Returns the event ({} on timeout).
func beat(type: String, p: int = -1, timeout: float = 30.0) -> Dictionary:
	var got := {}
	var cb := func(ev: Dictionary) -> void:
		if got.is_empty() and str(ev.get("type", "")) == type and (p < 0 or int(ev.get("p", -1)) == p):
			got.merge(ev)
	if race() == null:
		return got
	race().director.beat_started.connect(cb)
	await wait_until(func() -> bool: return not got.is_empty(), timeout)
	if race() != null and race().director.beat_started.is_connected(cb):
		race().director.beat_started.disconnect(cb)
	return got


## Waits until no beat plays and no bot is about to (a human is asked, or held).
func idle(timeout: float = 30.0) -> bool:
	return await wait_until(func() -> bool:
		return race() != null and not race().director.is_busy() and (race().flow.held or not Session.bots_pending()), timeout)


## Shows / hides the race HUD around the board (fades over [param seconds]):
## bars, panels, cockpit, strip, captions, flying cards, and the turn banners
## (also those that appear later). Pair with cam_lock(true) to frame on the
## full screen.
func show_hud(on: bool, seconds: float = 0.0) -> void:
	if race() == null:
		return
	var h := race().hud
	_hud_hidden = not on
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	var parts: Array = [h.top_bar, h.standings, h.cockpit, h.action, h.strip, h.captions, h.hints,
		h.forecast, h.recenter_button, h.fx_layer]
	for banner in get_tree().root.find_children("*", "KitBanner", true, false):
		(banner as CanvasItem).visible = on  # it animates its own modulate
	for w: CanvasItem in parts:
		if seconds <= 0.0:
			w.modulate.a = 1.0 if on else 0.0
		else:
			create_tween().tween_property(w, ^"modulate:a", 1.0 if on else 0.0, seconds)


## Turn banners live on their own CanvasLayer under /root (KitBanner.play).
func _on_node_added(node: Node) -> void:
	if _hud_hidden and node is KitBanner:
		(node as CanvasItem).visible = false
