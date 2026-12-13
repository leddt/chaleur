class_name TurnState
extends RefCounted
## Bookkeeping for the active player's turn (steps 3–9). Reset every turn.

const SymbolState := preload("res://core/garage/symbol_state.gd")

var player: int = -1
## Cluttered hand: no move, gear 1, straight to Replenish.
var cluttered: bool = false
## Index of the next REVEAL stage to run (see resolve/reveal_step.gd).
var reveal_stage: int = 0
## Contributions to Speed for corner checks: `[{"source": card id or tag, "value": int}]`.
var speed_parts: Array[Dictionary] = []
## Corner Lines crossed this turn: `[{"corner_number": int, "progress": k}]`
## (k = progress of the space before the line), in crossing order, unique by k.
var crossings: Array[Dictionary] = []
var adrenaline: bool = false
var adrenaline_used: bool = false
var boost_used: bool = false
var cooldown_max: int = 0
var cooldown_used: int = 0
var slipstream_used: bool = false
## Extra spaces added to a Slipstream (Garage slipstream symbols).
var slipstream_bonus: int = 0
## Modifier applied to every corner limit this turn (Garage Adjust Speed Limit).
var limit_adjust: int = 0
## Symbols used this turn (Accelerate counter): `[{"source": String, "kind": String}]`.
## Core adds Stress flips and Boost; the Garage module adds upgrade symbols.
## Accelerate icons themselves are never listed.
var symbols_used: Array[Dictionary] = []
## Upgrade symbols in play this turn (Garage), one entry per printed icon:
## `{"card": id, "symbol": index, "kind": SymbolKind.*, "amount": int,
##   "state": SymbolState.*, "on": bool (Refresh / Accelerate toggle)}`.
var symbols: Array[Dictionary] = []
## Values chosen for multi-speed upgrades: card id -> speed.
var chosen_speeds: Dictionary = {}


## Speed counted for corner checks (cards + Stress + Boost + Adrenaline; never Slipstream).
func speed() -> int:
	var total := 0
	for part in speed_parts:
		total += int(part["value"])
	return total


func cooldown_left() -> int:
	return maxi(0, cooldown_max - cooldown_used)


## Mandatory symbols still unresolved (Heat costs while settling, Garage):
## `[{"card", "symbol", "kind", "amount"}]`. Always empty in the core game and
## once REVEAL is over.
func mandatory_left() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in symbols:
		if s["state"] == SymbolState.PENDING:
			out.append({"card": s["card"], "symbol": s["symbol"], "kind": s["kind"], "amount": s["amount"]})
	return out


func to_dict() -> Dictionary:
	return {
		"player": player, "cluttered": cluttered, "reveal_stage": reveal_stage,
		"speed_parts": speed_parts.duplicate(true), "crossings": crossings.duplicate(true),
		"adrenaline": adrenaline, "adrenaline_used": adrenaline_used, "boost_used": boost_used,
		"cooldown_max": cooldown_max, "cooldown_used": cooldown_used,
		"slipstream_used": slipstream_used, "slipstream_bonus": slipstream_bonus,
		"limit_adjust": limit_adjust, "symbols_used": symbols_used.duplicate(true),
		"symbols": symbols.duplicate(true), "chosen_speeds": chosen_speeds.duplicate(),
	}


static func from_dict(d: Dictionary) -> TurnState:
	var t := TurnState.new()
	t.player = int(d.get("player", -1))
	t.cluttered = bool(d.get("cluttered", false))
	t.reveal_stage = int(d.get("reveal_stage", 0))
	for part: Dictionary in d.get("speed_parts", []):
		t.speed_parts.append({"source": str(part["source"]), "value": int(part["value"])})
	for c: Dictionary in d.get("crossings", []):
		t.crossings.append({"corner_number": int(c["corner_number"]), "progress": int(c["progress"])})
	t.adrenaline = bool(d.get("adrenaline", false))
	t.adrenaline_used = bool(d.get("adrenaline_used", false))
	t.boost_used = bool(d.get("boost_used", false))
	t.cooldown_max = int(d.get("cooldown_max", 0))
	t.cooldown_used = int(d.get("cooldown_used", 0))
	t.slipstream_used = bool(d.get("slipstream_used", false))
	t.slipstream_bonus = int(d.get("slipstream_bonus", 0))
	t.limit_adjust = int(d.get("limit_adjust", 0))
	t.symbols_used.assign(d.get("symbols_used", []))
	for s: Dictionary in d.get("symbols", []):
		t.symbols.append({
			"card": str(s["card"]), "symbol": int(s["symbol"]), "kind": str(s["kind"]),
			"amount": int(s["amount"]), "state": str(s["state"]), "on": bool(s["on"]),
		})
	var chosen: Dictionary = d.get("chosen_speeds", {})
	for id: String in chosen:
		t.chosen_speeds[id] = int(chosen[id])
	return t
