extends RefCounted
## Scores `preview_move()` forecasts in "spaces gained" for a bot profile.

const BotView := preload("res://core/bot/bot_view.gd")

## Each Heat missing from the profile's reserve costs this many Heat values.
const RESERVE_WEIGHT := 2.0


## Corner outcome of `preview` with `heat` in the Engine and every limit
## raised by `limit_bonus` (Adjust Speed Limit not yet in the preview):
## `{"gain": int, "heat": int, "spin": bool, "finish": bool}`.
static func judge(preview: Dictionary, heat: int, limit_bonus: int = 0) -> Dictionary:
	var paid := 0
	var spin := false
	for c: Dictionary in preview["corners"]:
		var excess := maxi(0, int(c["speed"]) - int(c["limit"]) - limit_bonus)
		if paid + excess > heat:
			spin = true
			break
		paid += excess
	var gain := int(preview["to"]["progress"]) - int(preview["from"]["progress"])
	return {"gain": 0 if spin else gain, "heat": paid, "spin": spin, "finish": bool(preview["finish"])}


## Value of a judged outcome with `heat` in the Engine before the corners:
## spaces gained plus the worth of the Heat left (`BotView.engine_worth`),
## minus a spin-out (fixed cost, Engine emptied) and the reserve shortfall.
static func score(view: BotView, judged: Dictionary, heat: int) -> float:
	if judged["spin"]:
		return float(judged["gain"]) - view.profile.spin_cost
	var left := heat - int(judged["heat"])
	var value := float(judged["gain"]) + view.engine_worth(left)
	if not judged["finish"]:
		value -= RESERVE_WEIGHT * view.heat_value(0) * maxi(0, view.profile.reserve - left)
	return value


## Probability distribution of the sum of `flips` cards flipped until a Speed
## card (each 1..4, assumed uniform): `{sum: probability}`.
static func flip_distribution(flips: int) -> Dictionary:
	var dist := {0: 1.0}
	for _i in flips:
		var next := {}
		for total: int in dist:
			for v in range(1, 5):
				next[total + v] = float(next.get(total + v, 0.0)) + float(dist[total]) * 0.25
		dist = next
	return dist
