extends RefCounted
## Pure: turns `options(p)` into the action checklist of a local human's turn
## (DESIGN §5.2). Each row: {key, icon, label, detail, action, mandatory,
## state (available/required/done/disabled), cmd (command to submit, {} = none),
## pick ("" | "salvage" | "reduce_stress": cards to choose first), amount,
## tone (Look colour name), speed (preview value for choices, -1 none)}.
## Every disabled row carries its reason (Txt.reason) as detail.

const R := preload("res://ui/text/txt_race.gd")
const INTERACTIVE_SYMBOLS: Array[String] = ["salvage", "reduce_stress", "refresh"]


## Which panel the options call for: "costs", "choice", "react", "slipstream",
## "discard" or "" (nothing to do for this player now).
static func mode(opts: Dictionary) -> String:
	if not bool(opts.get("waiting", false)) or str(opts.get("phase", "")) != RacePhase.RESOLVE:
		return ""
	match str(opts.get("sub_step", "")):
		"REVEAL_COSTS":
			return "costs"
		"REVEAL_CHOICE":
			return "choice"
	match str(opts.get("step", "")):
		"REACT":
			return "react"
		"SLIPSTREAM":
			return "slipstream"
		"DISCARD":
			return "discard"
	return ""


## Rows for [param opts]; [param card_name] (id -> String) names upgrade cards;
## [param gear] (current gear, 0 = unknown) explains a gear without cooldown.
static func rows(opts: Dictionary, card_name: Callable, gear: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var garage: Variant = opts.get("garage")
	var g: Dictionary = garage if garage is Dictionary else {}
	match mode(opts):
		"costs":
			for c: Dictionary in g.get("costs", []):
				out.append(_cost_row(c, card_name))
			out.append(_cooldown_row(opts, gear))
		"choice":
			for ch: Dictionary in g.get("choices", []):
				for v: Variant in ch.get("speeds", []):
					out.append(_row("choice_%s_%d" % [ch["card"], int(v)], &"gear", R.choice_label(card_name.call(str(ch["card"])), int(v)),
						R.CHOICE_ROW_DETAIL, R.BTN_CHOOSE, false, "available",
						{"type": "choose_speed", "card": ch["card"], "speed": int(v)}, &"info", int(v)))
		"react":
			out.append(_cooldown_row(opts, gear))
			out.append(_boost_row(opts))
			var adr := _adrenaline_row(opts)
			if not adr.is_empty():
				out.append(adr)
			for s: Dictionary in g.get("symbols", []):
				if str(s.get("kind", "")) in INTERACTIVE_SYMBOLS and str(s.get("state", "")) != "void":
					out.append(_symbol_row(s, card_name))
			for d: Dictionary in g.get("direct_play", []):
				out.append_array(_direct_rows(d, card_name))
			for a: Dictionary in g.get("accelerate", []):
				out.append(_accelerate_row(a, int(g.get("accelerate_bonus", 0)), card_name))
	return out


## [param rows] ordered so nothing to do sinks to the bottom of a scrolling
## panel: mandatory, then available choices, then done, then disabled rows
## (stable within each group).
static func by_priority(rows_in: Array[Dictionary]) -> Array[Dictionary]:
	var rank := {"required": 0, "available": 1, "done": 2, "disabled": 3}
	var keyed: Array = []
	for i in rows_in.size():
		keyed.append([int(rank.get(str(rows_in[i]["state"]), 1)), i])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out: Array[Dictionary] = []
	for k: Array in keyed:
		out.append(rows_in[int(k[1])])
	return out


## The single primary button: {text, ok, reason, cmd}.
static func primary(opts: Dictionary) -> Dictionary:
	match mode(opts):
		"costs":
			return {"text": R.COSTS_PRIMARY, "ok": false, "reason": R.COSTS_PRIMARY_REASON, "cmd": {}}
		"choice":
			return {"text": R.CHOICE_PRIMARY, "ok": false, "reason": R.CHOICE_PRIMARY_REASON, "cmd": {}}
		"react":
			var a: Dictionary = opts.get("actions", {}).get("end_react", {})
			return {"text": R.ACTION_END_REACT, "ok": bool(a.get("ok", false)),
				"reason": _reason(a), "cmd": {"type": "end_react"}}
	return {}


## Slipstream choices: [{text, distance, boost, cmd}] (largest first), then "Non merci".
static func slipstream_choices(opts: Dictionary) -> Array[Dictionary]:
	var a: Dictionary = opts.get("actions", {}).get("slipstream", {})
	var out: Array[Dictionary] = []
	if not bool(a.get("ok", false)):
		return out
	var base := int(a.get("base_distance", 2))
	var choices: Array = a.get("boost_choices", [])
	var extras: Array[int] = []
	for v: Variant in choices:
		if int(v) > 0 and not (int(v) in extras):
			extras.append(int(v))
	extras.sort()
	extras.reverse()
	for e in extras:
		out.append({"text": R.slipstream_boost_button(base + e, e), "distance": base + e, "boost": e,
			"cmd": {"type": "slipstream", "use": true, "boost": e}})
	out.append({"text": R.slipstream_button(base), "distance": base, "boost": 0,
		"cmd": {"type": "slipstream", "use": true, "boost": false}})
	return out


static func _cooldown_row(opts: Dictionary, gear: int) -> Dictionary:
	var a: Dictionary = opts.get("actions", {}).get("cooldown", {})
	var left := int(a.get("left", 0))
	var mx := int(a.get("max", 0))
	var ok := bool(a.get("ok", false))
	var detail := R.cooldown_row_detail(left, mx) if ok else _reason(a)
	var state := "available" if ok else ("done" if mx > 0 and left == 0 else "disabled")
	if state == "done":
		detail = R.COOLDOWN_DONE
	elif mx <= 0:
		detail = R.cooldown_none(Txt.gear_name(gear) if gear > 0 else "")
	return _row("cooldown", &"cooldown", R.ACTION_COOLDOWN, detail, R.BTN_COOLDOWN, false, state,
		{"type": "cooldown"}, &"cooldown")


static func _boost_row(opts: Dictionary) -> Dictionary:
	var a: Dictionary = opts.get("actions", {}).get("boost", {})
	var turn: Dictionary = opts.get("turn", {}) if opts.get("turn") is Dictionary else {}
	if bool(turn.get("boost_used", false)):
		return _row("boost", &"boost", R.ACTION_BOOST, R.BOOST_DONE, R.BTN_BOOST, false, "done", {}, &"boost")
	var ok := bool(a.get("ok", false))
	return _row("boost", &"boost", R.ACTION_BOOST, R.BOOST_DETAIL if ok else _reason(a), R.BTN_BOOST, false,
		"available" if ok else "disabled", {"type": "boost"}, &"boost")


static func _adrenaline_row(opts: Dictionary) -> Dictionary:
	var turn: Dictionary = opts.get("turn", {}) if opts.get("turn") is Dictionary else {}
	if not bool(turn.get("adrenaline", false)):
		return {}
	if bool(turn.get("adrenaline_used", false)):
		return _row("adrenaline", &"adrenaline", R.ACTION_ADRENALINE, R.ADRENALINE_DONE, R.BTN_USE, false, "done", {}, &"adrenaline")
	var a: Dictionary = opts.get("actions", {}).get("adrenaline", {})
	var ok := bool(a.get("ok", false))
	return _row("adrenaline", &"adrenaline", R.ACTION_ADRENALINE, R.ADRENALINE_DETAIL if ok else _reason(a), R.BTN_USE,
		false, "available" if ok else "disabled", {"type": "adrenaline"}, &"adrenaline")


static func _cost_row(c: Dictionary, card_name: Callable) -> Dictionary:
	var ok := bool(c.get("ok", false))
	var amount := int(c.get("amount", 0))
	return _row("cost_%s_%d" % [c.get("card", ""), int(c.get("symbol", 0))], &"heat",
		R.cost_label(amount, card_name.call(str(c.get("card", "")))),
		R.COST_DETAIL if ok else _reason(c), R.pay_button(amount), true, "required" if ok else "disabled",
		{"type": "pay_cost", "card": c.get("card", ""), "symbol": int(c.get("symbol", 0))}, &"heat")


static func _symbol_row(s: Dictionary, card_name: Callable) -> Dictionary:
	var kind := str(s.get("kind", ""))
	var amount := int(s.get("amount", 1))
	var card := str(s.get("card", ""))
	var label := R.symbol_label(Txt.symbol_name(kind), card_name.call(card))
	var key := "sym_%s_%d" % [card, int(s.get("symbol", 0))]
	var used := str(s.get("state", "")) == "used"
	var ok := bool(s.get("ok", false))
	if kind == "refresh":
		var on := bool(s.get("on", true))
		var detail := (R.REFRESH_ON if on else R.REFRESH_OFF) if ok or used else _reason(s)
		return _row(key, &"refresh", label, detail, R.ACTION_OFF_BTN if on else R.ACTION_ON_BTN, false,
			"available" if ok else ("done" if used else "disabled"),
			{"type": "use_symbol", "card": card, "symbol": int(s.get("symbol", 0)), "args": {"on": not on}}, &"info")
	var row := _row(key, StringName(kind), label,
		Txt.symbol_description(kind, amount) if ok else (R.SYMBOL_USED if used else _reason(s)),
		R.BTN_USE, false, "available" if ok else ("done" if used else "disabled"),
		{"type": "use_symbol", "card": card, "symbol": int(s.get("symbol", 0)), "args": {"cards": []}}, &"info")
	row["pick"] = kind
	row["amount"] = amount
	return row


static func _direct_rows(d: Dictionary, card_name: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var card := str(d.get("card", ""))
	var ok := bool(d.get("ok", false))
	var speeds: Array = d.get("speeds", [])
	var values: Array = speeds if speeds.size() > 1 else [speeds[0] if not speeds.is_empty() else -1]
	for v: Variant in values:
		var detail := R.direct_play_detail(int(d.get("cost", 0)), bool(d.get("cost_payable", true))) if ok else _reason(d)
		out.append(_row("direct_%s_%d" % [card, int(v)], &"direct_play", R.direct_play_label(card_name.call(card), int(v), speeds.size() > 1),
			detail, R.BTN_PLAY, false, "available" if ok else "disabled",
			{"type": "direct_play", "card": card, "speed": int(v)}, &"info", int(v)))
	return out


## Accelerate (DESIGN §2.11): one-shot `use_symbol`, moves the car at once by
## the "+" used so far ([param bonus] = options garage.accelerate_bonus).
static func _accelerate_row(a: Dictionary, bonus: int, card_name: Callable) -> Dictionary:
	var ok := bool(a.get("ok", false))
	var used := str(a.get("state", "")) == "used"
	var detail := R.ACCELERATE_DONE if used else (R.accelerate_row_detail(bonus) if ok else _reason(a))
	return _row("acc_%s_%d" % [a.get("card", ""), int(a.get("symbol", 0))], &"accelerate",
		R.symbol_label(R.ACTION_ACCELERATE, card_name.call(str(a.get("card", "")))), detail,
		R.accelerate_button(bonus), false, "done" if used else ("available" if ok else "disabled"),
		{"type": "use_symbol", "card": a.get("card", ""), "symbol": int(a.get("symbol", 0)), "args": {}}, &"boost")


static func _row(key: String, icon: StringName, label: String, detail: String, action: String, mandatory: bool,
		state: String, cmd: Dictionary, tone: StringName, speed: int = -1) -> Dictionary:
	return {"key": key, "icon": icon, "label": label, "detail": detail, "action": action, "mandatory": mandatory,
		"state": state, "cmd": cmd, "pick": "", "amount": 0, "tone": tone, "speed": speed}


static func _reason(a: Dictionary) -> String:
	var key := str(a.get("reason", ""))
	if key == "":
		return ""
	var args := a.duplicate()
	for k: String in ["ok", "reason"]:
		args.erase(k)
	return Txt.reason(key, args)
