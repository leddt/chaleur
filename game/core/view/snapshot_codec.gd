extends RefCounted
## RaceState <-> snapshot dictionaries. Viewer snapshots hide every secret
## (other hands, plans, deck order, RNG, and the config seed the whole race is
## derived from); `viewer == OMNISCIENT` includes
## everything and can be loaded back with `load_state`.

const GarageOptions := preload("res://core/view/garage_options.gd")

const OMNISCIENT := -1
const VERSION := 1


static func snapshot(state: RaceState, viewer: int) -> Dictionary:
	var omniscient := viewer == OMNISCIENT
	var players: Array[Dictionary] = []
	for p in state.players:
		players.append(_player(state, p, omniscient))
	var d := {
		"version": VERSION, "viewer": viewer, "omniscient": omniscient,
		"config": _config(state, omniscient), "track": state.track.to_dict(),
		"phase": state.phase, "round": state.round_number, "step": state.step,
		"sub_step": state.sub_step, "awaiting": state.awaiting, "active": state.active(),
		"turn_order": state.turn_order.duplicate(), "turn_index": state.turn_index,
		"adrenaline": state.adrenaline.duplicate(), "grid_order": state.grid_order.duplicate(),
		"started_count": state.started_count, "hall_of_fame": state.hall_of_fame.duplicate(),
		"stress_reserve": state.stress_reserve.size(),
		"turn": _turn(state),
		"garage": GarageOptions.draft_view(state) if state.garage != null else null,
		"players": players,
	}
	if viewer >= 0 and viewer < state.players.size():
		d["me"] = _private_view(state, state.player(viewer))
	if omniscient:
		d["secret"] = {
			"card_defs": state.card_defs.duplicate(), "card_serials": state.card_serials.duplicate(),
			"stress_reserve": state.stress_reserve.duplicate(),
			"rng_seed": str(state.rng.seed), "rng_state": str(state.rng.state),
			"garage": state.garage.to_dict() if state.garage != null else null,
		}
	return d


## Rebuilds a RaceState from an omniscient snapshot (JSON round-trip safe).
## Returns null for redacted snapshots.
static func load_state(d: Dictionary) -> RaceState:
	if not bool(d.get("omniscient", false)) or not d.has("secret"):
		return null
	var state := RaceState.new()
	var secret: Dictionary = d["secret"]
	state.config = RaceConfig.from_dict(d["config"])
	state.track = RaceTrack.from_dict(d["track"])
	state.phase = str(d["phase"])
	state.round_number = int(d["round"])
	state.step = str(d["step"])
	state.sub_step = str(d.get("sub_step", ""))
	state.awaiting = bool(d["awaiting"])
	state.turn_order = _ints(d["turn_order"])
	state.turn_index = int(d["turn_index"])
	state.adrenaline = _ints(d["adrenaline"])
	state.grid_order = _ints(d["grid_order"])
	state.started_count = int(d["started_count"])
	state.hall_of_fame = _ints(d["hall_of_fame"])
	state.stress_reserve.assign(secret["stress_reserve"])
	state.card_defs = (secret["card_defs"] as Dictionary).duplicate()
	for k: String in secret["card_serials"]:
		state.card_serials[k] = int(secret["card_serials"][k])
	state.rng.seed = int(str(secret["rng_seed"]))
	state.rng.state = int(str(secret["rng_state"]))
	if d["turn"] != null:
		state.turn = TurnState.from_dict(d["turn"])
	if secret.get("garage") != null:
		state.garage = GarageState.from_dict(secret["garage"])
	for pd: Dictionary in d["players"]:
		state.players.append(PlayerState.from_dict(pd["secret"]))
	return state


## The race replays deterministically from the seed, so only the omniscient
## snapshot carries it.
static func _config(state: RaceState, omniscient: bool) -> Dictionary:
	var d := state.config.to_dict()
	if not omniscient:
		d.erase("seed")
	return d


static func _player(state: RaceState, p: PlayerState, omniscient: bool) -> Dictionary:
	var d := {
		"id": p.id, "name": p.name, "gear": p.gear, "progress": p.progress, "spot": p.spot,
		"lap": mini(state.track.lap_of(p.progress), state.track.laps), "finished": p.finished, "rank": p.rank,
		"on_board": p.on_board(), "engine": p.engine.size(), "hand_count": p.hand.size(),
		"deck_count": p.deck.size(), "discard_count": p.discard.size(),
		"discard_top": _top_card(state, p.discard),
		"play_count": p.play.size(),
		"play": _public_play(state, p),
		"planned": p.planned, "stats": p.stats.duplicate(),
	}
	if omniscient:
		d["secret"] = p.to_dict()
	return d


static func _private_view(state: RaceState, p: PlayerState) -> Dictionary:
	return {
		"id": p.id,
		"hand": state.cards(p.hand),
		"play": state.cards(p.play),
		"discard": state.cards(p.discard),
		"plan": _plan(p),
	}


static func _turn(state: RaceState) -> Variant:
	if state.turn == null:
		return null
	return state.turn.to_dict()


static func _top_card(state: RaceState, pile: Array[String]) -> Variant:
	if pile.is_empty():
		return null
	return state.card(pile.back())


## Play area cards are public once revealed; before that only the count is.
static func _public_play(state: RaceState, p: PlayerState) -> Array[Dictionary]:
	if not p.play_revealed:
		return []
	return state.cards(p.play)


static func _plan(p: PlayerState) -> Variant:
	if not p.planned:
		return null
	return {"gear": p.plan_gear, "cards": p.plan_cards.duplicate()}


static func _ints(raw: Array) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in raw:
		out.append(int(v))
	return out
