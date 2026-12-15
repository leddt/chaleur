extends RefCounted
## Client-side "viewer engine": a RaceEngine rebuilt from a viewer-redacted
## snapshot (`RaceEngine.snapshot(viewer)`), so that `check`, `preview_move`
## and `options` answer synchronously on a client (ClientBackend).
##
## Built ONLY from what the viewer may see: every hidden card (other hands,
## every deck, the Engine piles, other discards below the top card, face-down
## play areas, the Stress reserve, the Garage deck) becomes a placeholder id
## `x_…` with a neutral def. The RNG and seed are zero. Never submit to it.
##
## Exact: positions, gears, track, turn state (speed parts, crossings, limit
## adjust, symbols), own hand / play / discard / plan, Engine counts, draft
## market and picks → `preview_move` for every car, `check` of plan / discard /
## cooldown / slipstream / use_symbol / direct_play / draft picks.
## Approximate: anything reading a hidden pile's content (own deck: Boost's
## "a Speed card in deck + discard" test) or another player's hand / plan.
## ClientBackend corrects the parameterless actions with the host's options.

## Def given to hidden hand / deck / face-down cards.
const HIDDEN_DEF := "speed_1"
const ENGINE_DEF := "heat"
const RESERVE_DEF := "stress"


## Null if [param view] is not a usable viewer snapshot.
static func build(view: Dictionary) -> RaceEngine:
	if not (view.get("players") is Array and view.get("track") is Dictionary and view.get("config") is Dictionary):
		return null
	var viewer := int(view.get("viewer", -2))
	var me: Dictionary = view["me"] if view.get("me") is Dictionary else {}
	var turn: Dictionary = view["turn"] if view.get("turn") is Dictionary else {}
	var defs := {}
	var d := view.duplicate(true)
	var players: Array = []
	for pd: Dictionary in d["players"]:
		var own := int(pd.get("id", -1)) == viewer and not me.is_empty()
		pd["secret"] = _player(pd, own, me, turn, int(view.get("round", 0)), defs)
		players.append(pd)
	d["players"] = players
	d["omniscient"] = true
	var cfg: Dictionary = d["config"]
	cfg["seed"] = 0
	d["secret"] = {
		"card_defs": defs, "card_serials": {},
		"stress_reserve": _fill(defs, "x_r", int(view.get("stress_reserve", 0)), RESERVE_DEF),
		"rng_seed": "0", "rng_state": "0",
		"garage": _garage(view.get("garage"), defs),
	}
	return RaceEngine.from_snapshot(d)


static func _player(pd: Dictionary, own: bool, me: Dictionary, turn: Dictionary, round_number: int, defs: Dictionary) -> Dictionary:
	var pid := int(pd["id"])
	var tag := "x_p%d_" % pid
	var public_play: Array = pd.get("play", [])
	var finished := bool(pd.get("finished", false))
	var rank := int(pd.get("rank", 0))
	var s := {
		"id": pid, "name": str(pd.get("name", "")), "gear": int(pd.get("gear", 1)),
		"progress": int(pd.get("progress", 0)), "spot": int(pd.get("spot", 0)),
		"finished": finished, "rank": rank,
		"finish_round": round_number if finished and rank == 0 else 0,
		"engine": _fill(defs, tag + "e", int(pd.get("engine", 0)), ENGINE_DEF),
		"deck": _fill(defs, tag + "d", int(pd.get("deck_count", 0)), HIDDEN_DEF),
		"play_revealed": not public_play.is_empty(),
		"planned": bool(pd.get("planned", false)),
		"plan_gear": 0, "plan_cards": [],
		"cluttered": int(turn.get("player", -1)) == pid and bool(turn.get("cluttered", false)),
		"stats": (pd.get("stats", {}) as Dictionary).duplicate(),
	}
	if own:
		s["hand"] = _known(defs, me.get("hand", []))
		s["play"] = _known(defs, me.get("play", []))
		s["discard"] = _known(defs, me.get("discard", []))
		if me.get("plan") is Dictionary:
			var plan: Dictionary = me["plan"]
			s["plan_gear"] = int(plan.get("gear", 0))
			s["plan_cards"] = (plan.get("cards", []) as Array).duplicate()
		return s
	s["hand"] = _fill(defs, tag + "h", int(pd.get("hand_count", 0)), HIDDEN_DEF)
	if public_play.is_empty():
		s["play"] = _fill(defs, tag + "p", int(pd.get("play_count", 0)), HIDDEN_DEF)
	else:
		s["play"] = _known(defs, public_play)
	var discard := _fill(defs, tag + "x", maxi(0, int(pd.get("discard_count", 0)) - 1), HIDDEN_DEF)
	if pd.get("discard_top") is Dictionary:
		discard.append_array(_known(defs, [pd["discard_top"]]))
	s["discard"] = discard
	return s


static func _garage(view: Variant, defs: Dictionary) -> Variant:
	if not view is Dictionary:
		return null
	var g: Dictionary = view
	var order: Array = g.get("order", [])
	var picker := int(g.get("picker", -1))
	var drafted: Array = []
	for picks: Variant in g.get("drafted", []):
		drafted.append(_known(defs, picks as Array))
	return {
		"round": int(g.get("round", 0)),
		"deck": _fill(defs, "x_g", int(g.get("deck_count", 0)), HIDDEN_DEF),
		"market": _known(defs, g.get("market", [])),
		"order": order.duplicate(),
		"pick_index": order.find(picker) if picker >= 0 else order.size(),
		"drafted": drafted, "discard": [], "ready": (g.get("ready", []) as Array).duplicate(),
		"quick_start": bool(g.get("quick_start", false)),
	}


## Registers known cards (wire format) and returns their ids.
static func _known(defs: Dictionary, cards: Array) -> Array:
	var out: Array = []
	for c: Variant in cards:
		if c is Dictionary and (c as Dictionary).has("id"):
			defs[str(c["id"])] = str(c.get("def", HIDDEN_DEF))
			out.append(str(c["id"]))
	return out


## [param count] placeholder ids `<prefix><i>` with [param def_id].
static func _fill(defs: Dictionary, prefix: String, count: int, def_id: String) -> Array:
	var out: Array = []
	for i in clampi(count, 0, 200):
		var id := "%s%d" % [prefix, i]
		defs[id] = def_id
		out.append(id)
	return out
