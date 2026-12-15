extends RefCounted
## Forecast over the board during a local human's RESOLVE decisions
## (DESIGN §5.2 "what happens if I…"): React (stop now + Boost range),
## speed choice (lowest / highest value), costs, slipstream (per choice).
## Reads only Session.preview_move; rows come from PlanSummary.

const PlanSummary := preload("res://presentation/race/plan_summary.gd")
const RaceHud := preload("res://presentation/race/race_hud.gd")
const R := preload("res://ui/text/txt_race.gd")


## Shows the forecast fitting [param mode] ("react", "costs", "choice").
static func show(hud: RaceHud, p: int, opts: Dictionary, mode: String) -> void:
	match mode:
		"react":
			_react(hud, p, opts)
		"choice":
			var values := choice_values(opts)
			if values.is_empty():
				hud.forecast.visible = false
				return
			var low := Session.preview_move(p, int(values.min()))
			var high := Session.preview_move(p, int(values.max()))
			hud.forecast.show_forecast(PlanSummary.corner_range_rows(low, high),
				R.speed_range(int(low.get("speed", 0)), int(high.get("speed", 0))), false, bool(high.get("finish", false)))
		"costs":
			var now := Session.preview_move(p, 0)
			hud.forecast.show_forecast(PlanSummary.corner_rows(now), R.speed_range(int(now.get("speed", 0)), 0),
				false, bool(now.get("finish", false)))
		_:
			hud.forecast.visible = false


## Slipstream choice of [param boost] extra spaces: ghost + crossed corners.
static func slipstream(hud: RaceHud, p: int, boost: int, distance: int) -> Dictionary:
	var preview := Session.preview_move(p, 0, true, boost)
	hud.forecast.show_forecast(PlanSummary.corner_rows(preview), R.current_speed(int(preview.get("speed", 0))),
		false, bool(preview.get("finish", false)), R.slip_forecast_title(distance))
	return preview


## Every value offered in REVEAL_CHOICE (options garage.choices).
static func choice_values(opts: Dictionary) -> Array:
	var out: Array = []
	var g: Variant = opts.get("garage")
	if g is Dictionary:
		for ch: Dictionary in (g as Dictionary).get("choices", []):
			for v: Variant in ch.get("speeds", []):
				out.append(int(v))
	return out


static func _react(hud: RaceHud, p: int, opts: Dictionary) -> void:
	var now := Session.preview_move(p, 0)
	var notes: Array[String] = []
	if bool(opts.get("actions", {}).get("boost", {}).get("ok", false)):
		var rows := PlanSummary.corner_range_rows(Session.preview_move(p, 1), Session.preview_move(p, 4))
		notes.append(boost_note(rows))
	hud.forecast.show_forecast(PlanSummary.corner_rows(now), R.current_speed(int(now.get("speed", 0))), false,
		bool(now.get("finish", false)), R.FORECAST_NOW_TITLE, notes)


## Boost note from corner_range_rows over +1..+4: the worst corner.
static func boost_note(rows: Array[Dictionary]) -> String:
	var worst: Dictionary = {}
	for r in rows:
		if bool(r["spin"]):
			return R.boost_forecast(int(r["number"]), int(r["heat"]), true)
		if worst.is_empty() or int(r["heat"]) > int(worst["heat"]):
			worst = r
	if worst.is_empty():
		return R.boost_forecast(0, 0, false)
	return R.boost_forecast(int(worst["number"]), int(worst["heat"]), false)
