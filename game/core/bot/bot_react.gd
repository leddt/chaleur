extends RefCounted
## RESOLVE decisions of a bot: Heat costs, speed choices, React, Slipstream.
## Each option is weighed with `preview_move()` against doing nothing.

const BotView := preload("res://core/bot/bot_view.gd")
const BotEval := preload("res://core/bot/bot_eval.gd")
const BotCards := preload("res://core/bot/bot_cards.gd")

## Minimum gain (spaces) to Direct Play a card now rather than keep it.
const DIRECT_PLAY_THRESHOLD := 0.3


## REVEAL_COSTS: cool down first (Heat back to the Engine), then pay.
static func settle_costs(view: BotView) -> Dictionary:
	if view.options["actions"]["cooldown"]["ok"]:
		return {"type": "cooldown"}
	var costs: Array = view.options["garage"]["costs"]
	for c: Dictionary in costs:
		if c["ok"]:
			return {"type": "pay_cost", "card": c["card"], "symbol": c["symbol"]}
	var first: Dictionary = costs[0]
	return {"type": "pay_cost", "card": first["card"], "symbol": first["symbol"]}


## REVEAL_CHOICE: the value of the first pending multi-speed card that scores best.
static func choose_speed(view: BotView) -> Dictionary:
	var choice: Dictionary = view.options["garage"]["choices"][0]
	var best_speed := -1
	var best := -INF
	for v: Variant in choice["speeds"]:
		var s := _turn_score(view, int(v), 0)
		if s > best:
			best = s
			best_speed = int(v)
	return {"type": "choose_speed", "card": choice["card"], "speed": best_speed}


## REACT: one command per call; `end_react` once nothing is worth doing.
static func react(view: BotView) -> Dictionary:
	var actions: Dictionary = view.options["actions"]
	if actions["cooldown"]["ok"]:
		return {"type": "cooldown"}
	var garage: Variant = view.options["garage"]
	if garage != null:
		var symbol := _use_symbol(view, garage["symbols"])
		if not symbol.is_empty():
			return symbol
	var base := _turn_score(view, 0, 0)
	if actions["adrenaline"]["ok"] and _turn_score(view, 1, 0) > base:
		return {"type": "adrenaline"}
	if actions["boost"]["ok"] and _boost_gain(view, base) > view.profile.boost_threshold:
		return {"type": "boost"}
	if garage != null:
		var direct := _direct_play(view, garage["direct_play"], base)
		if not direct.is_empty():
			return direct
		var accelerate := _accelerate(view, garage)
		if not accelerate.is_empty():
			return accelerate
	return {"type": "end_react"}


## SLIPSTREAM: take it when it gains ground without a worse corner outcome.
static func slipstream(view: BotView) -> Dictionary:
	if not view.options["actions"]["slipstream"]["ok"]:
		return {"type": "slipstream", "use": false}
	var heat := view.engine_heat()
	var stay := BotEval.judge(view.engine.preview_move(view.player, 0), heat)
	var best := {"type": "slipstream", "use": false}
	var best_score: float = BotEval.score(view, stay, heat)
	var choices: Array[int] = [0]
	for c in view.options["actions"]["slipstream"].get("boost_choices", []):
		choices.append(int(c))
	for boost in choices:
		var move := BotEval.judge(view.engine.preview_move(view.player, 0, true, boost), heat)
		if move["spin"]:
			continue
		if view.profile.slipstream_heat_free and int(move["heat"]) > int(stay["heat"]):
			continue
		var score: float = BotEval.score(view, move, heat)
		if score > best_score:
			best_score = score
			best = {"type": "slipstream", "use": true}
			if choices.size() > 1:
				best["boost"] = boost
	return best


## Score of the turn if the car moves `extra` more spaces after spending
## `cost` Heat from the Engine first (Boost, Direct Play cost).
static func _turn_score(view: BotView, extra: int, cost: int) -> float:
	return _value(view, _judge(view, extra, cost), cost)


static func _judge(view: BotView, extra: int, cost: int) -> Dictionary:
	var preview := view.engine.preview_move(view.player, extra + _accelerate_extra(view))
	return BotEval.judge(preview, view.engine_heat() - cost)


static func _value(view: BotView, judged: Dictionary, cost: int) -> float:
	return BotEval.score(view, judged, view.engine_heat() - cost)


## Expected gain of a Boost over not boosting; -INF when too risky.
static func _boost_gain(view: BotView, base: float) -> float:
	return _flips_gain(view, 0, 1, 1, base)


## Expected gain of moving `fixed` + `flips` flipped Speed cards, paying `cost`
## Heat; -INF when the spin risk exceeds the profile's.
static func _flips_gain(view: BotView, fixed: int, flips: int, cost: int, base: float) -> float:
	var dist := BotEval.flip_distribution(flips)
	var total := 0.0
	var spin_risk := 0.0
	for v: int in dist:
		var prob: float = dist[v]
		var judged := _judge(view, fixed + v, cost)
		if judged["spin"]:
			spin_risk += prob
		total += prob * _value(view, judged, cost)
	if spin_risk > view.profile.max_spin_risk + 0.0001:
		return -INF
	return total - base


## Salvage the best cards of the discard, clear Stress from the hand. Refresh
## stays on (its default).
static func _use_symbol(view: BotView, symbols: Array) -> Dictionary:
	for s: Dictionary in symbols:
		if not s["ok"]:
			continue
		var picks: Array[String] = []
		match str(s["kind"]):
			SymbolKind.REDUCE_STRESS:
				for c: Dictionary in view.hand():
					if c["kind"] == CardKind.STRESS and picks.size() < int(s["amount"]):
						picks.append(str(c["id"]))
			SymbolKind.SALVAGE:
				picks = BotCards.best_cards(view.discard_pile(), int(s["amount"]), view.profile.heat_value)
			_:
				continue
		return {"type": "use_symbol", "card": s["card"], "symbol": s["symbol"], "args": {"cards": picks}}
	return {}


static func _direct_play(view: BotView, entries: Array, base: float) -> Dictionary:
	for dp: Dictionary in entries:
		if not dp["ok"] or not dp["cost_payable"]:
			continue
		var card := view.hand_card(str(dp["card"]))
		var flips := BotCards.symbol_total(card, SymbolKind.PLUS)
		var speeds: Array = dp["speeds"]
		var values: Array = speeds if not speeds.is_empty() else [0]
		for v: Variant in values:
			if _flips_gain(view, int(v), flips, int(dp["cost"]), base) > DIRECT_PLAY_THRESHOLD:
				var cmd := {"type": "direct_play", "card": dp["card"]}
				if speeds.size() > 1:
					cmd["speed"] = int(v)
				return cmd
	return {}


## Turns one more Accelerate icon on when the extra Speed pays off.
static func _accelerate(view: BotView, garage: Dictionary) -> Dictionary:
	var bonus := int(garage["accelerate_bonus"])
	if bonus <= 0:
		return {}
	for acc: Dictionary in garage["accelerate"]:
		if acc["ok"] and not acc["on"] and _turn_score(view, bonus, 0) > _turn_score(view, 0, 0):
			return {"type": "set_accelerate", "card": acc["card"], "symbol": acc["symbol"], "on": true}
	return {}


## Speed the Accelerate icons already turned on will add at `end_react`.
static func _accelerate_extra(view: BotView) -> int:
	var garage: Variant = view.options["garage"]
	if garage == null or not garage.has("accelerate"):
		return 0
	var on := 0
	for acc: Dictionary in garage["accelerate"]:
		if acc["on"]:
			on += 1
	return on * int(garage["accelerate_bonus"])
