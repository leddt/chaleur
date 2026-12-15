extends RefCounted
## Steps 1–2 for a bot: picks the gear and cards whose expected outcome
## (over unknown Stress / "+" flips) scores best, within the profile's spin risk.

const BotView := preload("res://core/bot/bot_view.gd")
const BotEval := preload("res://core/bot/bot_eval.gd")
const BotCards := preload("res://core/bot/bot_cards.gd")

## Tiny preference for keeping high cards in hand when outcomes tie.
const KEEP_HIGH_CARDS := 0.02
## Next-round lookahead: a corner this close to the landing, taken in this
## gear, is likely to cost Heat or a paid downshift.
const LOOKAHEAD_CARD_SPEED := 1.5
const LOOKAHEAD_SPACES_PER_GEAR := 2.5
const LOOKAHEAD_WEIGHT := 0.5
## A cluttered plan is a last resort.
const CLUTTERED_SCORE := -1000.0


## `plan` command for `view.player` (PLAN phase).
static func decide(view: BotView) -> Dictionary:
	var plan: Dictionary = view.options["plan"]
	var forecasts := {}
	var best: Dictionary = {}
	var best_safe: Dictionary = {}
	for g: Dictionary in plan["gears"]:
		if not g["ok"]:
			continue
		var candidates: Array[Dictionary] = []
		if g["cluttered"]:
			candidates.append(_cluttered(plan, g))
		else:
			for cards in _combos(view, plan["playable"], int(g["gear"])):
				candidates.append(_evaluate(view, int(g["gear"]), int(g["cost"]), cards, forecasts))
		for c in candidates:
			if best.is_empty() or c["score"] > best["score"]:
				best = c
			if c["safe"] and (best_safe.is_empty() or c["score"] > best_safe["score"]):
				best_safe = c
	var pick := best_safe if not best_safe.is_empty() else best
	return {"type": "plan", "gear": pick["gear"], "cards": pick["cards"]}


static func _cluttered(plan: Dictionary, g: Dictionary) -> Dictionary:
	var playable: Array = plan["playable"]
	var fillers := (plan["heat_cards"] as Array).slice(0, int(g["cards_required"]) - playable.size())
	return {
		"gear": int(g["gear"]), "cards": playable + fillers, "safe": true,
		"score": CLUTTERED_SCORE + int(g["cards_required"]) - int(g["cost"]),
	}


## Distinct card subsets of size `size` (cards with the same def are interchangeable).
static func _combos(view: BotView, playable: Array, size: int) -> Array[Array]:
	var out: Array[Array] = []
	var seen := {}
	_combos_from(view, playable, size, 0, [], seen, out)
	return out


static func _combos_from(
	view: BotView, ids: Array, size: int, start: int, current: Array, seen: Dictionary, out: Array[Array]
) -> void:
	if current.size() == size:
		var defs: Array[String] = []
		for id: String in current:
			defs.append(str(view.hand_card(id)["def"]))
		defs.sort()
		var key := ",".join(defs)
		if not seen.has(key):
			seen[key] = true
			out.append(current.duplicate())
		return
	for i in range(start, ids.size()):
		current.append(ids[i])
		_combos_from(view, ids, size, i + 1, current, seen, out)
		current.pop_back()


## Expected score of planning `cards` in `gear` (`cost` = shift Heat).
static func _evaluate(view: BotView, gear: int, cost: int, cards: Array, forecasts: Dictionary) -> Dictionary:
	var mix := _mix(view, gear, cost, cards)
	var heat_in_hand := 0
	for c: Dictionary in view.hand():
		if c["kind"] == CardKind.HEAT:
			heat_in_hand += 1
	var cool_cap := PlayerState.GEAR_COOLDOWN[gear - 1] + int(mix["cooldown"]) + (1 if view.has_adrenaline() else 0)
	var cools := mini(cool_cap, heat_in_hand)
	var heat := view.engine_heat() - cost - int(mix["heat_cost"]) + cools
	var hv := view.heat_value(maxi(0, view.engine_heat() - 1))
	var adrenaline := [0, 1] if view.has_adrenaline() else [0]
	var expected := 0.0
	var spin_risk := 0.0
	var expected_gain := 0.0
	var dist := BotEval.flip_distribution(int(mix["flips"]))
	for flips: int in dist:
		var best := -INF
		var best_judged: Dictionary = {}
		for extra: int in mix["flex"]:
			for a: int in adrenaline:
				var total := int(mix["fixed"]) + flips + extra + a
				var judged := BotEval.judge(_forecast(view, total, forecasts), heat, int(mix["asl"]))
				var s := BotEval.score(view, judged, heat)
				if s > best:
					best = s
					best_judged = judged
		var prob: float = dist[flips]
		expected += prob * best
		expected_gain += prob * int(best_judged["gain"])
		if best_judged["spin"]:
			spin_risk += prob
	expected += view.profile.gear_momentum * gear
	expected += view.profile.stress_play_bonus * (int(mix["stress"]) + int(mix["stress_cleared"]))
	expected -= KEEP_HIGH_CARDS * int(mix["fixed"])
	expected -= _lookahead_penalty(view, gear, roundi(expected_gain), hv)
	return {
		"gear": gear, "cards": cards, "score": expected,
		"safe": spin_risk <= view.profile.max_spin_risk + 0.0001,
	}


## Cached forecast for a plan of total Speed `total`.
static func _forecast(view: BotView, total: int, forecasts: Dictionary) -> Dictionary:
	if not forecasts.has(total):
		forecasts[total] = view.forecast(total)
	return forecasts[total]


## Card mix summary: fixed speed, possible extras from multi-speed cards
## ("flex", chosen after flips), unknown flips (Stress, "+", fallbacks),
## upgrade Heat costs, limit adjust, cooldown symbols, Stress played and
## Stress a Reduce Stress symbol would clear from the hand.
static func _mix(view: BotView, gear: int, shift_cost: int, cards: Array) -> Dictionary:
	var mix := {"fixed": 0, "flips": 0, "heat_cost": 0, "asl": 0, "cooldown": 0, "stress": 0, "stress_cleared": 0}
	var flex: Array[int] = [0]
	var budget := view.engine_heat() - shift_cost + PlayerState.GEAR_COOLDOWN[gear - 1]
	var stress_in_hand := 0
	for c: Dictionary in view.hand():
		if c["kind"] == CardKind.STRESS and not c["id"] in cards:
			stress_in_hand += 1
	for id: String in cards:
		var card := view.hand_card(id)
		if card["kind"] == CardKind.STRESS:
			mix["stress"] += 1
			mix["flips"] += 1
			continue
		var cost := BotCards.symbol_total(card, SymbolKind.HEAT)
		if cost > budget:
			mix["flips"] += 1  # unpayable: falls back to a random Speed card
			continue
		budget -= cost
		mix["heat_cost"] += cost
		var speeds: Array = card["speeds"]
		if speeds.size() == 1:
			mix["fixed"] += int(speeds[0])
		elif speeds.size() > 1:
			flex = _add_choice(flex, speeds)
		mix["flips"] += BotCards.symbol_total(card, SymbolKind.PLUS)
		mix["asl"] += BotCards.symbol_total(card, SymbolKind.ADJUST_LIMIT)
		mix["cooldown"] += BotCards.symbol_total(card, SymbolKind.COOLDOWN)
		mix["stress_cleared"] += mini(stress_in_hand, BotCards.symbol_total(card, SymbolKind.REDUCE_STRESS))
	mix["flex"] = flex
	return mix


## Every sum of one value of `speeds` added to each of `sums` (deduplicated).
static func _add_choice(sums: Array[int], speeds: Array) -> Array[int]:
	var out: Array[int] = []
	for s in sums:
		for v: Variant in speeds:
			if not (s + int(v)) in out:
				out.append(s + int(v))
	return out


## Expected trouble next round: ending in a high gear just before a slow
## corner forces a paid downshift or Heat. Scored in spaces.
static func _lookahead_penalty(view: BotView, gear: int, gain: int, hv: float) -> float:
	if gear < 3:
		return 0.0
	var next := view.corners_ahead(view.progress() + gain, 1)
	if next.is_empty():
		return 0.0
	var corner: Dictionary = next[0]
	var reach := gear * LOOKAHEAD_SPACES_PER_GEAR
	if float(corner["distance"]) > reach:
		return 0.0
	var likely_speed := (gear - 1) * LOOKAHEAD_CARD_SPEED
	return maxf(0.0, likely_speed - int(corner["limit"])) * hv * LOOKAHEAD_WEIGHT
