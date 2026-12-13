extends RefCounted
## Steps 1–2 rules: legal gears, cards required, cluttered hand.

## Gear jump that costs 1 Heat (larger jumps are illegal).
const PAID_SHIFT := 2


## Heat cost to shift from `from` to `to`, or -1 if the jump is illegal.
static func shift_cost(from: int, to: int) -> int:
	var jump := absi(to - from)
	if jump > PAID_SHIFT:
		return -1
	return 1 if jump == PAID_SHIFT else 0


## Why `p` cannot select `gear` this round ("" if it can).
static func gear_reason(p: PlayerState, gear: int) -> StringName:
	if gear < PlayerState.MIN_GEAR or gear > PlayerState.MAX_GEAR:
		return &"invalid_gear"
	var cost := shift_cost(p.gear, gear)
	if cost < 0:
		return &"gear_jump_too_big"
	if cost > p.engine.size():
		return &"need_heat"
	return &""


static func playable_in_hand(state: RaceState, p: PlayerState) -> Array[String]:
	return p.hand.filter(func(id: String) -> bool: return state.def_of(id).is_playable())


static func heat_in_hand(state: RaceState, p: PlayerState) -> Array[String]:
	return p.hand.filter(func(id: String) -> bool: return state.def_of(id).is_heat())


## Cluttered hand: fewer playable cards than the gear requires.
static func is_cluttered(state: RaceState, p: PlayerState, gear: int) -> bool:
	return playable_in_hand(state, p).size() < gear


## Number of cards a plan in `gear` must contain (a cluttered hand short on
## Heat fillers plays fewer).
static func cards_required(state: RaceState, p: PlayerState, gear: int) -> int:
	var playable := playable_in_hand(state, p).size()
	if playable >= gear:
		return gear
	return playable + mini(gear - playable, heat_in_hand(state, p).size())


## Validates the card list of a plan in `gear` (gear itself already valid).
static func check_cards(state: RaceState, p: PlayerState, gear: int, cards: Array[String]) -> CmdResult:
	var seen := {}
	for id in cards:
		if seen.has(id):
			return CmdResult.fail(&"duplicate_card", {"card": id})
		seen[id] = true
		if not id in p.hand:
			return CmdResult.fail(&"card_not_in_hand", {"card": id})
	var required := cards_required(state, p, gear)
	if cards.size() != required:
		return CmdResult.fail(&"wrong_card_count", {"need": required, "got": cards.size()})
	if is_cluttered(state, p, gear):
		for id in playable_in_hand(state, p):
			if not id in cards:
				return CmdResult.fail(&"cluttered_must_play_all", {"card": id})
		return CmdResult.success()
	for id in cards:
		if state.def_of(id).is_heat():
			return CmdResult.fail(&"heat_not_playable", {"card": id})
	return CmdResult.success()
