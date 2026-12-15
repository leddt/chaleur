extends RefCounted
## Deterministic scripted driver for full-race tests: plays only through the
## public engine API (options / submit) and checks invariants after every command.

const MAX_COMMANDS := 20000


## Plays the race to the end. Returns `{"finished": bool, "events": Array,
## "violations": Array[String]}`.
static func run_race(e: RaceEngine) -> Dictionary:
	var events: Array[Dictionary] = e.setup_events()
	var violations: Array[String] = []
	var totals: Array[int] = []
	var n := 0
	while e.state.phase != RacePhase.FINISHED and n < MAX_COMMANDS:
		if totals.is_empty() and not e.state.phase in [RacePhase.DRAFT, RacePhase.GARAGE_REVIEW]:
			totals = _card_totals(e)
		var pending := e.pending_players()
		if pending.is_empty():
			violations.append("no pending player in %s" % e.state.phase)
			break
		var p := pending[0]
		var r := e.submit(p, decide(e, p))
		if not r.ok:
			violations.append("rejected %s: %s" % [e.state.step, r.reason])
			break
		events.append_array(r.events)
		if not totals.is_empty():
			violations.append_array(_check(e, totals))
		n += 1
	return {"finished": e.state.phase == RacePhase.FINISHED, "events": events, "violations": violations}


## A simple legal choice for `p` derived from `options()`.
static func decide(e: RaceEngine, p: int) -> Dictionary:
	var o := e.options(p)
	var a: Dictionary = o["actions"]
	match str(o["phase"]):
		RacePhase.PLAN:
			return _plan(o["plan"])
		RacePhase.DRAFT:
			var market: Array = o["garage"]["draft"]["market"]
			return {"type": "draft_pick", "card": market[market.size() - 1]["id"]}
		RacePhase.GARAGE_REVIEW:
			return {"type": "garage_ready"}
	match str(o["sub_step"]):
		RaceStep.REVEAL_COSTS:
			return _settle(o)
		RaceStep.REVEAL_CHOICE:
			var choice: Dictionary = o["garage"]["choices"][0]
			var speeds: Array = choice["speeds"]
			return {"type": "choose_speed", "card": choice["card"], "speed": speeds[speeds.size() - 1]}
	match str(o["step"]):
		RaceStep.REACT:
			if a["cooldown"]["ok"]:
				return {"type": "cooldown"}
			if a["adrenaline"]["ok"]:
				return {"type": "adrenaline"}
			if a["boost"]["ok"] and e.state.player(p).engine.size() > 3:
				return {"type": "boost"}
			var garage := _garage_react(o)
			if not garage.is_empty():
				return garage
			return {"type": "end_react"}
		RaceStep.SLIPSTREAM:
			return {"type": "slipstream", "use": true}
		RaceStep.DISCARD:
			var d: Array = o["discardable"]
			return {"type": "discard", "cards": d.slice(0, 1)}
	return {}


## Pays the first payable cost, else cools down to make one payable.
static func _settle(o: Dictionary) -> Dictionary:
	for c: Dictionary in o["garage"]["costs"]:
		if c["ok"]:
			return {"type": "pay_cost", "card": c["card"], "symbol": c["symbol"]}
	return {"type": "cooldown"}


## Uses every Garage React option once: usable symbols (taking all eligible
## cards), Direct Play when the cost is payable, Accelerate on.
static func _garage_react(o: Dictionary) -> Dictionary:
	var g: Variant = o["garage"]
	if g == null:
		return {}
	for s: Dictionary in g["symbols"]:
		if s["ok"] and s["kind"] == SymbolKind.REFRESH and not s["on"]:
			return {"type": "use_symbol", "card": s["card"], "symbol": s["symbol"], "args": {"on": true}}
		if s["ok"] and s["kind"] != SymbolKind.REFRESH:
			return {"type": "use_symbol", "card": s["card"], "symbol": s["symbol"], "args": {"cards": []}}
	for dp: Dictionary in g["direct_play"]:
		if dp["ok"] and dp["cost_payable"]:
			return {"type": "direct_play", "card": dp["card"]}
	for acc: Dictionary in g["accelerate"]:
		if acc["ok"]:
			return {"type": "use_symbol", "card": acc["card"], "symbol": acc["symbol"]}
	return {}


## Highest legal gear up to 3 with the first required playable cards.
static func _plan(plan: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for g: Dictionary in plan["gears"]:
		if g["ok"] and int(g["gear"]) <= 3 and (best.is_empty() or int(g["gear"]) > int(best["gear"])):
			best = g
	var cards: Array = (plan["playable"] as Array).slice(0, int(best["cards_required"]))
	if bool(best["cluttered"]):
		cards = (plan["playable"] as Array) + (plan["heat_cards"] as Array).slice(
			0, int(best["cards_required"]) - (plan["playable"] as Array).size())
	return {"type": "plan", "gear": best["gear"], "cards": cards}


static func _card_totals(e: RaceEngine) -> Array[int]:
	var out: Array[int] = []
	for p in e.state.players:
		out.append(_owned(p))
	return out


## Cards a player holds anywhere (Stress from the reserve included).
static func _owned(p: PlayerState) -> int:
	return p.engine.size() + p.hand.size() + p.deck.size() + p.discard.size() + p.play.size()


static func _check(e: RaceEngine, totals: Array[int]) -> Array[String]:
	var out: Array[String] = []
	var reserve_taken := 0
	for p in e.state.players:
		reserve_taken += _owned(p) - totals[p.id]
		if p.gear < 1 or p.gear > 4:
			out.append("gear %d" % p.gear)
	if reserve_taken + e.state.stress_reserve.size() != 37 - 3 * e.state.players.size():
		out.append("card conservation broken")
	var spots := {}
	for p in e.state.on_board():
		var key := "%d:%d" % [e.state.track.space_of(p.progress), p.spot]
		if spots.has(key):
			out.append("two cars on %s" % key)
		spots[key] = true
	return out
