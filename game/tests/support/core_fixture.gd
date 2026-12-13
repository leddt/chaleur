extends RefCounted
## Helpers to stage rules scenarios on a RaceEngine (tests only).
## Default track (rules-core §5): 24 spaces, 2 spots, corners after spaces
## 5 (limit 4), 11 (5), 17 (3), 21 (6).

const RoundFlow := preload("res://core/resolve/round_flow.gd")

const CORNERS: Array = [[5, 4], [11, 5], [17, 3], [21, 6]]


static func track(laps: int = 1) -> RaceTrack:
	return RaceTrack.simple(24, CORNERS, laps)


static func engine(players: int = 1, laps: int = 1, seed_value: int = 1) -> RaceEngine:
	var names: Array[String] = []
	for i in players:
		names.append("P%d" % i)
	return RaceEngine.create(RaceConfig.make(names, laps, seed_value), track(laps))


## Config with the Garage module on.
static func garage_config(
	players: int, regular: bool = true, advanced: bool = false, quick_start: bool = false, seed_value: int = 1
) -> RaceConfig:
	var names: Array[String] = []
	for i in players:
		names.append("P%d" % i)
	var c := RaceConfig.make(names, 1, seed_value)
	c.garage = {"enabled": true, "regular": regular, "advanced": advanced, "quick_start": quick_start}
	return c


## Picks the first market card for every pick until the draft is over.
static func draft_all(e: RaceEngine) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	while e.state.phase == RacePhase.DRAFT:
		var picker := e.state.garage.picker()
		events.append_array(e.submit(picker, {"type": "draft_pick", "card": e.state.garage.market[0]}).events)
	return events


## Engine whose cars are staged at `positions` (`[[progress, spot], …]` per
## player), with turn order / Adrenaline recomputed. Default: one car at 0.
static func staged(positions: Array = [[0, 0]], laps: int = 1) -> RaceEngine:
	var e := engine(positions.size(), laps)
	for i in positions.size():
		place(e, i, int(positions[i][0]), int(positions[i][1]))
	restart_round(e)
	return e


## Replaces a pile ("hand", "deck", "discard", "play", "engine") of player `p`
## with fresh cards of the given defs (deck: first = top). Returns their ids.
static func set_pile(e: RaceEngine, p: int, pile: String, defs: Array) -> Array[String]:
	var ids: Array[String] = []
	for def_id: Variant in defs:
		ids.append(e.state.new_card("t%d" % p, str(def_id)))
	var ps := e.state.player(p)
	match pile:
		"hand":
			ps.hand = ids.duplicate()
		"deck":
			ps.deck = ids.duplicate()
		"discard":
			ps.discard = ids.duplicate()
		"play":
			ps.play = ids.duplicate()
		"engine":
			ps.engine = ids.duplicate()
	return ids


## Engine with `n` Heat cards.
static func set_heat(e: RaceEngine, p: int, n: int) -> void:
	var defs: Array = []
	for _i in n:
		defs.append(CardDb.HEAT)
	set_pile(e, p, "engine", defs)


static func place(e: RaceEngine, p: int, progress: int, spot: int = 0) -> void:
	e.state.player(p).progress = progress
	e.state.player(p).spot = spot


## Re-opens the current round so turn order and Adrenaline follow staged positions.
static func restart_round(e: RaceEngine) -> void:
	e.state.round_number -= 1
	RoundFlow.start_round(e.state)
	e.state.take_events()


## Submits a plan in `gear` using hand cards matching `defs` (in order).
static func plan(e: RaceEngine, p: int, gear: int, defs: Array) -> CmdResult:
	var ids: Array[String] = []
	var hand := e.state.player(p).hand.duplicate()
	for def_id: Variant in defs:
		for id in hand:
			if e.state.def_id_of(id) == str(def_id) and not id in ids:
				ids.append(id)
				break
	return e.submit(p, {"type": "plan", "gear": gear, "cards": ids})


## Gives `p` a hand of `defs` and plans all of them in gear = defs.size()
## (current gear set to that gear so the shift is free).
static func plan_cards(e: RaceEngine, p: int, defs: Array) -> CmdResult:
	set_pile(e, p, "hand", defs)
	e.state.player(p).gear = defs.size()
	return plan(e, p, defs.size(), defs)


## Plans every player that has not planned yet with a single speed_1 (gear 1).
static func plan_others(e: RaceEngine) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for p in e.state.racing():
		if not p.planned and e.state.phase == RacePhase.PLAN:
			events.append_array(plan_cards(e, p.id, ["speed_1"]).events)
	return events


## Answers the active player's pending steps with neutral choices until it is
## no longer `p`'s turn. Returns the events.
static func finish_turn(e: RaceEngine, p: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	while e.state.phase == RacePhase.RESOLVE and e.state.active() == p:
		events.append_array(e.submit(p, neutral_cmd(e)).events)
	return events


## Plays neutral commands for other players until it is `p`'s turn (or the
## round/race ends). Returns the events.
static func run_until_turn(e: RaceEngine, p: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	while e.state.phase == RacePhase.RESOLVE and e.state.active() != p:
		events.append_array(e.submit(e.state.active(), neutral_cmd(e)).events)
	return events


## Plays neutral commands until player `p` waits on `step` (or the round ends).
## `step` may be a REVEAL sub-step.
static func advance_to(e: RaceEngine, p: int, step: String) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	while e.state.phase == RacePhase.RESOLVE and not (
		e.state.active() == p and step in [e.state.step, e.state.sub_step] and e.state.awaiting
	):
		events.append_array(e.submit(e.state.active(), neutral_cmd(e)).events)
	return events


## Plans every listed player with a Speed-0 starter (they stay put).
static func plan_stay(e: RaceEngine, players: Array) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for p: Variant in players:
		events.append_array(plan_cards(e, int(p), [CardDb.STARTER_SPEED_0]).events)
	return events


## A legal "do nothing" command for the active step (Garage sub-steps: pay
## the first payable cost, choose the first value).
static func neutral_cmd(e: RaceEngine) -> Dictionary:
	match e.state.sub_step:
		RaceStep.REVEAL_COSTS:
			var cost: Dictionary = e.state.turn.mandatory_left()[0]
			if e.state.player(e.state.active()).engine.size() < int(cost["amount"]):
				return {"type": "cooldown"}
			return {"type": "pay_cost", "card": cost["card"], "symbol": cost["symbol"]}
		RaceStep.REVEAL_CHOICE:
			var card: String = e.options(e.state.active())["garage"]["choices"][0]["card"]
			return {"type": "choose_speed", "card": card, "speed": e.state.def_of(card).speeds[0]}
	match e.state.step:
		RaceStep.REACT:
			return {"type": "end_react"}
		RaceStep.SLIPSTREAM:
			return {"type": "slipstream", "use": false}
		RaceStep.DISCARD:
			return {"type": "discard", "cards": []}
	return {}


static func of_type(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	return events.filter(func(ev: Dictionary) -> bool: return ev["type"] == type)


static func types(events: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for ev in events:
		out.append(str(ev["type"]))
	return out


## `[step, status, reason]` triples of the `step` events of player `p`.
static func steps(events: Array[Dictionary], p: int) -> Array:
	var out: Array = []
	for ev in of_type(events, "step"):
		if int(ev["p"]) == p:
			out.append([ev["step"], ev["status"], ev.get("reason", "")])
	return out


static func def_ids(e: RaceEngine, ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in ids:
		out.append(e.state.def_id_of(str(id)))
	return out
