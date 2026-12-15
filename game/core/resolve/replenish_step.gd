extends RefCounted
## Step 9 — Replenish: play area to discard (Garage Refresh cards go on top of
## the draw deck instead), then draw back up to 7.

const Piles := preload("res://core/state/piles.gd")
const UpgradeEffects := preload("res://core/garage/upgrade_effects.gd")


static func skip_reason(_state: RaceState) -> String:
	return ""


static func enter(state: RaceState) -> bool:
	var p := state.player(state.turn.player)
	UpgradeEffects.refresh_cards(state, p)
	if not p.play.is_empty():
		var played := p.play
		p.play = []
		p.discard.append_array(played)
		state.emit({"type": "discard", "p": p.id, "cards": state.cards(played), "cause": "replenish"})
	p.play_revealed = false
	draw_to_hand_size(state, p)
	return true


## Draws up to the hand size; emits a private `draw` event (also when nothing
## could be drawn, so the UI can show it).
static func draw_to_hand_size(state: RaceState, p: PlayerState) -> void:
	var missing := PlayerState.HAND_SIZE - p.hand.size()
	if missing <= 0:
		return
	var res := Piles.draw(state, p, missing)
	var drawn: Array[String] = res["cards"]
	state.emit({
		"type": "draw", "p": p.id, "count": drawn.size(), "cards": state.cards(drawn),
		"reshuffled": res["reshuffled"], "private_to": p.id,
	})
