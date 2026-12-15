extends RefCounted
## Pure helpers for the plan panel (DESIGN §5.2 "Plan screen"). They only read
## engine options / previews: the gear rules and plan validity come from
## `options.plan` and `Session.check`, never re-implemented here.
##
## Speed range: printed values are known; each Stress card and each "+" symbol
## flips an unknown Speed card (1 to 4), multi-speed cards span their values.

const UNKNOWN_MIN := 1
const UNKNOWN_MAX := 4


## Summary of a plan being built. [param plan_opts] = options(p).plan,
## [param hand] = card dicts, [param selected] = card ids, [param gear] = chosen gear.
static func compute(plan_opts: Dictionary, hand: Array, selected: Array, gear: int) -> Dictionary:
	var g := gear_option(plan_opts, gear)
	var required := int(g.get("cards_required", gear))
	var speed := speed_of(hand, selected)
	return {
		"gear": gear,
		"current_gear": int(plan_opts.get("current_gear", 1)),
		"required": required,
		"count": selected.size(),
		"left": required - selected.size(),
		"cluttered": bool(g.get("cluttered", false)),
		"cost": int(g.get("cost", 0)),
		"gear_ok": bool(g.get("ok", true)),
		"gear_reason": str(g.get("reason", "")),
		"low": int(speed["low"]),
		"high": int(speed["high"]),
		"unknown": int(speed["unknown"]),
		"stress": int(speed["stress"]),
		"plus": int(speed["plus"]),
	}


## The `options.plan.gears` entry of [param gear] ({} if absent).
static func gear_option(plan_opts: Dictionary, gear: int) -> Dictionary:
	for g: Variant in plan_opts.get("gears", []):
		if g is Dictionary and int(g.get("gear", 0)) == gear:
			return g
	return {}


## {low, high, unknown, stress, plus}: Speed bounds of the selected cards;
## unknown = stress (Stress cards) + plus ("+" symbols), each a surprise card.
static func speed_of(hand: Array, selected: Array) -> Dictionary:
	var low := 0
	var high := 0
	var stress := 0
	var plus := 0
	for c: Variant in hand:
		if not (c is Dictionary) or not (str(c.get("id", "")) in selected):
			continue
		var card: Dictionary = c
		var kind := str(card.get("kind", ""))
		if kind == "stress":
			stress += 1
			continue
		if kind == "heat":
			continue
		var speeds: Array = card.get("speeds", [])
		if speeds.is_empty() and int(card.get("speed", -1)) >= 0:
			speeds = [int(card.get("speed", 0))]
		if not speeds.is_empty():
			low += int(speeds.min())
			high += int(speeds.max())
		for s: Variant in card.get("symbols", []):
			if s is Dictionary and str(s.get("kind", "")) == "plus":
				plus += int(s.get("amount", 1))
	var unknown := stress + plus
	return {"low": low + unknown * UNKNOWN_MIN, "high": high + unknown * UNKNOWN_MAX, "unknown": unknown,
		"stress": stress, "plus": plus}


## Spaces the plan camera should show ahead of the car: the four best
## Speeds of [param hand] (a Stress or a "+" may give up to 4), at least 8.
static func likely_reach(hand: Array) -> int:
	var best: Array[int] = []
	for c: Variant in hand:
		if c is Dictionary:
			var card: Dictionary = c
			var speeds: Array = card.get("speeds", [])
			var top := int(speeds.max()) if not speeds.is_empty() else maxi(0, int(card.get("speed", 0)))
			best.append(UNKNOWN_MAX if str(card.get("kind", "")) == "stress" else top)
	best.sort()
	best.reverse()
	var total := 0
	for v in best.slice(0, 4):
		total += v
	return maxi(8, total)


## Corner forecast rows from a `preview_move` result:
## [{number, limit, speed, heat, spin}] in crossing order.
static func corner_rows(preview: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var spin := bool(preview.get("spin_out", false))
	var spin_corner := int(preview.get("spin_corner", 0))
	var spun := false
	for c: Variant in preview.get("corners", []):
		if not (c is Dictionary):
			continue
		var number := int(c.get("corner_number", 0))
		var row := {
			"number": number, "limit": int(c.get("limit", 0)), "speed": int(c.get("speed", 0)),
			"heat": maxi(0, int(c.get("excess", 0))), "spin": false,
		}
		if spin and not spun and number == spin_corner:
			row["spin"] = true
			spun = true
		out.append(row)
		if spun:
			break  # nothing after a spin-out is checked
	return out


## Corner rows over a Speed range: [param low] / [param high] are
## `preview_move` results at the lowest and highest Speed. Each row of the
## high preview gets `heat_low` / `spin_low` (cost at the lowest Speed; 0 when
## the low landing stops before that corner).
static func corner_range_rows(low: Dictionary, high: Dictionary) -> Array[Dictionary]:
	var lows := {}
	for r in corner_rows(low):
		lows[int(r["number"])] = r
	var out: Array[Dictionary] = []
	for r in corner_rows(high):
		var l: Dictionary = lows.get(int(r["number"]), {})
		r["heat_low"] = mini(int(l.get("heat", 0)), int(r["heat"]))
		r["spin_low"] = bool(l.get("spin", false))
		out.append(r)
	return out


## True when any row may cost Heat or spin out.
static func risky(rows: Array[Dictionary]) -> bool:
	for r in rows:
		if int(r["heat"]) > 0 or bool(r["spin"]):
			return true
	return false


## Heat-card ids of the hand (shown disabled unless the hand is cluttered).
static func unplayable_ids(plan_opts: Dictionary, hand: Array, cluttered: bool) -> Array[String]:
	var playable: Array = plan_opts.get("playable", [])
	var heat: Array = plan_opts.get("heat_cards", [])
	var out: Array[String] = []
	for c: Variant in hand:
		if not (c is Dictionary):
			continue
		var id := str(c.get("id", ""))
		if id in playable or (cluttered and id in heat):
			continue
		out.append(id)
	return out
