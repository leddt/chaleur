extends RefCounted
## Scripted human choices for scenarios that bots would rarely reach on their
## own (scenario.gd `policy`): func(engine, p) -> command, {} = BotDriver.


## Reckless driver: plans the highest affordable gear and its fastest cards
## (ignores corners, so it pays Heat and eventually spins out). Every other
## decision is left to BotDriver.
static func reckless() -> Callable:
	return func(engine: RaceEngine, p: int) -> Dictionary:
		var opts := engine.options(p)
		if str(opts.get("phase", "")) != RacePhase.PLAN or not opts.has("plan"):
			return {}
		var plan: Dictionary = opts["plan"]
		var best: Dictionary = {}
		for g: Dictionary in plan.get("gears", []):
			if bool(g.get("ok", false)) and not bool(g.get("cluttered", false)) \
					and (best.is_empty() or int(g["gear"]) > int(best["gear"])):
				best = g
		if best.is_empty():
			return {}
		var playable: Array = plan.get("playable", []).duplicate()
		playable.sort_custom(func(a: Variant, b: Variant) -> bool:
			return _speed(engine, str(a)) > _speed(engine, str(b)))
		var need := int(best.get("cards_required", int(best["gear"])))
		if playable.size() < need:
			return {}
		var cards: Array[String] = []
		for id: Variant in playable.slice(0, need):
			cards.append(str(id))
		var cmd := {"type": "plan", "gear": int(best["gear"]), "cards": cards}
		return cmd if engine.check(p, cmd).ok else {}


static func _speed(engine: RaceEngine, card_id: String) -> int:
	var face := CardDb.face(engine.state.def_id_of(card_id))
	var top := int(face.get("speed", 0))
	for v: Variant in face.get("speeds", []):
		top = maxi(top, int(v))
	return top
