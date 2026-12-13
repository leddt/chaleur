extends RefCounted
## What the Garage adds to the React checklist (used to decide whether React
## can be skipped, and by options()).

const GarageCmds := preload("res://core/garage/garage_cmds.gd")
const DirectPlay := preload("res://core/garage/direct_play.gd")


## True if a Garage React action is possible: a usable symbol, an Accelerate
## toggle, or a Direct Play card in hand.
static func any_available(state: RaceState) -> bool:
	if not DirectPlay.cards_in_hand(state, state.player(state.turn.player)).is_empty():
		return true
	for s in state.turn.symbols:
		if s["kind"] == SymbolKind.ACCELERATE and GarageCmds.state_reason(s).ok:
			return true
		if GarageCmds.symbol_reason(state, s).ok:
			return true
	return false
