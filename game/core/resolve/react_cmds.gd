extends RefCounted
## Step 5 — React commands: `cooldown`, `boost`, `adrenaline`, `end_react`
## (Garage symbol commands live in core/garage/).

const Piles := preload("res://core/state/piles.gd")
const Movement := preload("res://core/resolve/movement.gd")
const TurnGate := preload("res://core/resolve/turn_gate.gd")
const Speed := preload("res://core/resolve/speed.gd")
const GarageReact := preload("res://core/garage/garage_react.gd")
const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")

## Cooldown is also legal while settling Garage costs (REVEAL_COSTS).
const COOLDOWN_STEPS: Array[String] = [RaceStep.REACT, RaceStep.REVEAL_COSTS]


## True if at least one optional React action is possible.
static func any_available(state: RaceState) -> bool:
	return (
		cooldown_reason(state) == &""
		or boost_reason(state) == &""
		or adrenaline_reason(state) == &""
		or GarageReact.any_available(state)
	)


static func cooldown_reason(state: RaceState) -> StringName:
	if state.turn.cooldown_left() <= 0:
		return &"no_cooldown"
	if _heat_cards_in_hand(state).is_empty():
		return &"no_heat_in_hand"
	return &""


static func boost_reason(state: RaceState) -> StringName:
	var p := state.player(state.turn.player)
	if state.turn.boost_used:
		return &"boost_used"
	if p.engine.is_empty():
		return &"need_heat"
	if not Piles.speed_available(state, p):
		return &"no_speed_card"
	return &""


static func adrenaline_reason(state: RaceState) -> StringName:
	if not state.turn.adrenaline:
		return &"no_adrenaline"
	if state.turn.adrenaline_used:
		return &"adrenaline_used"
	return &""


## `{"type": "cooldown", "card": String (optional: which Heat card)}`.
static func validate_cooldown(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REACT, COOLDOWN_STEPS)
	if not r.ok:
		return r
	var reason := cooldown_reason(state)
	if reason != &"":
		return CmdResult.fail(reason)
	var card := str(cmd.get("card", ""))
	if not card.is_empty() and not card in _heat_cards_in_hand(state):
		return CmdResult.fail(&"not_heat_card", {"card": card})
	return CmdResult.success()


## Returns one Heat card from hand to the Engine.
static func apply_cooldown(state: RaceState, p: int, cmd: Dictionary) -> int:
	var ps := state.player(p)
	var card := str(cmd.get("card", ""))
	if card.is_empty():
		card = _default_heat_card(state)
	ps.hand.erase(card)
	ps.engine.append(card)
	state.turn.cooldown_used += 1
	ps.add_stat("cooldowns")
	state.emit({"type": "cooldown", "p": p, "amount": 1, "cards": [state.card(card)]})
	UpgradeEffects.note_cooldown(state, ps)
	return Flow.STAY


static func validate_boost(state: RaceState, p: int, _cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REACT)
	if not r.ok:
		return r
	var reason := boost_reason(state)
	if reason == &"need_heat":
		return CmdResult.fail(reason, {"amount": 1})
	return _ok_unless(reason)


## Pays 1 Heat, flips until a Speed card and moves that many spaces.
static func apply_boost(state: RaceState, p: int, _cmd: Dictionary) -> int:
	var ps := state.player(p)
	state.turn.boost_used = true
	Piles.pay_heat(state, ps, 1, "boost")
	var found := Piles.flip_until_speed(state, ps, "boost", "boost")
	var value := state.def_of(found).fixed_speed()
	state.turn.speed_parts.append({"source": found, "value": value})
	state.turn.symbols_used.append({"source": "boost", "kind": "boost"})
	ps.add_stat("boosts")
	Speed.emit_total(state, ps)
	Movement.advance(state, ps, value, "boost")
	return Flow.STAY


static func validate_adrenaline(state: RaceState, p: int, _cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REACT)
	if not r.ok:
		return r
	return _ok_unless(adrenaline_reason(state))


## +1 Speed: moves one extra space (counts for corner checks).
static func apply_adrenaline(state: RaceState, p: int, _cmd: Dictionary) -> int:
	var ps := state.player(p)
	state.turn.adrenaline_used = true
	state.turn.speed_parts.append({"source": "adrenaline", "value": 1})
	state.emit({"type": "adrenaline_used", "p": p})
	Speed.emit_total(state, ps)
	Movement.advance(state, ps, 1, "adrenaline")
	return Flow.STAY


static func validate_end_react(state: RaceState, p: int, _cmd: Dictionary) -> CmdResult:
	var r := TurnGate.check(state, p, RaceStep.REACT)
	if not r.ok:
		return r
	var left := state.turn.mandatory_left()
	if not left.is_empty():
		return CmdResult.fail(&"mandatory_left", {"count": left.size()})
	return CmdResult.success()


## Ends React; Garage Refresh / Accelerate choices apply now (Accelerate moves the car).
static func apply_end_react(state: RaceState, p: int, _cmd: Dictionary) -> int:
	var ps := state.player(p)
	var bonus := UpgradeEffects.finish_react(state, ps)
	if bonus > 0:
		state.turn.speed_parts.append({"source": "accelerate", "value": bonus})
		Speed.emit_total(state, ps)
		Movement.advance(state, ps, bonus, "accelerate")
	return Flow.FINISH_STEP


static func _ok_unless(reason: StringName) -> CmdResult:
	if reason != &"":
		return CmdResult.fail(reason)
	return CmdResult.success()


static func _heat_cards_in_hand(state: RaceState) -> Array[String]:
	var p := state.player(state.turn.player)
	return p.hand.filter(func(id: String) -> bool: return state.def_of(id).is_heat())


## Plain Heat first, so Heat upgrades stay in hand unless chosen explicitly.
static func _default_heat_card(state: RaceState) -> String:
	var heat := _heat_cards_in_hand(state)
	for id in heat:
		if state.def_id_of(id) == CardDb.HEAT:
			return id
	return heat[0]
