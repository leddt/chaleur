extends RefCounted
## Builds the initial RaceState: decks, Engines, Stress reserve, random grid,
## starting hands, round 1.

const Piles := preload("res://core/state/piles.gd")
const RoundFlow := preload("res://core/resolve/round_flow.gd")
const ReplenishStep := preload("res://core/resolve/replenish_step.gd")

## Basic Speed cards per value in each starting deck (3 × {1,2,3,4}).
const SPEED_COPIES := 3


## Why `config` cannot start a race on `track` ("" if it can).
static func config_error(config: RaceConfig, track: RaceTrack) -> String:
	if config.player_count() < 1 or config.player_count() > RaceConfig.MAX_PLAYERS:
		return "player_count"
	if track == null or track.space_count <= 0:
		return "track"
	return ""


static func create_state(config: RaceConfig, track: RaceTrack) -> RaceState:
	var state := RaceState.new()
	state.config = config
	state.track = track.duplicate_track()
	if config.laps > 0:
		state.track.laps = config.laps
	state.rng.seed = config.seed
	state.started_count = config.player_count()
	for i in config.player_count():
		state.players.append(_make_player(state, i))
	var reserve := maxi(0, RaceState.STRESS_IN_BOX - state.track.start_stress * config.player_count())
	for _i in reserve:
		state.stress_reserve.append(state.new_card("r", CardDb.STRESS))
	_place_grid(state)
	_emit_race_started(state)
	return state


## Deals the starting hands and opens round 1 (core game; the Garage draft
## runs before this).
static func begin_race(state: RaceState) -> void:
	for p in state.players:
		ReplenishStep.draw_to_hand_size(state, p)
	RoundFlow.start_round(state)


static func _make_player(state: RaceState, i: int) -> PlayerState:
	var p := PlayerState.new()
	p.id = i
	p.name = str(state.config.players[i].get("name", ""))
	var prefix := "p%d" % i
	var heat := maxi(0, state.track.start_heat - state.config.handicap_of(i))
	for _h in heat:
		p.engine.append(state.new_card(prefix, CardDb.HEAT))
	for def_id in CardDb.SPEED_IDS:
		for _c in SPEED_COPIES:
			p.deck.append(state.new_card(prefix, def_id))
	if not state.config.garage_enabled():
		for def_id in CardDb.STARTER_IDS:
			p.deck.append(state.new_card(prefix, def_id))
	for _s in state.track.start_stress:
		p.deck.append(state.new_card(prefix, CardDb.STRESS))
	Piles.shuffle(state, p.deck)
	return p


## Random grid: cars fill grid positions in ascending order (pole first).
static func _place_grid(state: RaceState) -> void:
	var order: Array[int] = []
	for p in state.players:
		order.append(p.id)
	Piles.shuffle(state, order)
	for i in order.size():
		var p := state.player(order[i])
		var pos := state.track.grid_position(i)
		p.progress = int(pos["progress"])
		p.spot = int(pos["spot"])
		state.grid_order.append(p.id)


static func _emit_race_started(state: RaceState) -> void:
	var positions: Array[Dictionary] = []
	for p in state.players:
		positions.append(p.position())
	state.emit({"type": "race_started", "order": state.grid_order.duplicate(), "positions": positions})
