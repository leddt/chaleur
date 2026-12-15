extends RefCounted
## Garage module setup (advanced rules p. 3): the draft (DRAFT phase), the
## review of the cars (GARAGE_REVIEW) or the quick start, then the race begins.
## Commands: `draft_pick`, `garage_ready`.

const Piles := preload("res://core/state/piles.gd")
const RaceSetup := preload("res://core/setup/race_setup.gd")
const Flow := preload("res://core/resolve/flow_directive.gd")

## Card-id prefix of the Garage deck cards.
const CARD_PREFIX := "g"
## Upgrades dealt to each player by the quick start.
const QUICK_START_CARDS := 3


## Why the Garage options cannot start a race ("" if they can): a draft needs
## at least one pool (the quick start always uses the Regular cards).
static func config_error(config: RaceConfig) -> String:
	if not config.garage_enabled() or bool(config.garage.get("quick_start", false)):
		return ""
	if not bool(config.garage.get("regular", true)) and not bool(config.garage.get("advanced", false)):
		return "garage_pool"
	return ""


## Runs right after the grid is placed: opens the draft, or deals the quick
## start upgrades and begins the race.
static func start(state: RaceState) -> void:
	var g := GarageState.new()
	state.garage = g
	for _p in state.players:
		g.drafted.append([] as Array[String])
	var quick := bool(state.config.garage.get("quick_start", false))
	if quick:
		_quick_start(state, g)
		return
	var regular := bool(state.config.garage.get("regular", true))
	var advanced := bool(state.config.garage.get("advanced", false))
	g.deck = _new_deck(state, CardDb.pool_cards(regular, advanced))
	state.phase = RacePhase.DRAFT
	_open_round(state, g, 1)


## Pick order of a draft round: back to front on the grid in rounds 1 and 3,
## front to back in round 2.
static func pick_order(state: RaceState, round_number: int) -> Array[int]:
	var order := state.grid_order.duplicate()
	if round_number != 2:
		order.reverse()
	return order


## Whether `p` may pick now (ignoring which card).
static func can_pick(state: RaceState, p: int) -> CmdResult:
	if state.phase != RacePhase.DRAFT:
		return CmdResult.fail(&"wrong_phase")
	if state.garage.picker() != p:
		return CmdResult.fail(&"not_your_pick")
	return CmdResult.success()


## `{"type": "draft_pick", "card": String}` (a market card id).
static func validate_pick(state: RaceState, p: int, cmd: Dictionary) -> CmdResult:
	var r := can_pick(state, p)
	if not r.ok:
		return r
	var card := str(cmd.get("card", ""))
	if not card in state.garage.market:
		return CmdResult.fail(&"card_not_in_market", {"card": card})
	return CmdResult.success()


static func apply_pick(state: RaceState, p: int, cmd: Dictionary) -> int:
	var g := state.garage
	var card := str(cmd["card"])
	g.market.erase(card)
	(g.drafted[p] as Array).append(card)
	g.pick_index += 1
	state.emit({
		"type": "draft_pick", "p": p, "round": g.round_number, "card": state.card(card),
		"next": g.picker(),
	})
	if g.picker() < 0:
		_close_round(state, g)
	return Flow.STAY


## Whether `p` may confirm their car now.
static func can_ready(state: RaceState, p: int) -> CmdResult:
	if state.phase != RacePhase.GARAGE_REVIEW:
		return CmdResult.fail(&"wrong_phase")
	if p in state.garage.ready:
		return CmdResult.fail(&"already_ready")
	return CmdResult.success()


## `{"type": "garage_ready"}`.
static func validate_ready(state: RaceState, p: int, _cmd: Dictionary) -> CmdResult:
	return can_ready(state, p)


static func apply_ready(state: RaceState, p: int, _cmd: Dictionary) -> int:
	var g := state.garage
	g.ready.append(p)
	state.emit({"type": "garage_ready", "p": p})
	if g.ready.size() == state.players.size():
		_begin_race(state, g)
	return Flow.STAY


## Players the draft / review waits on.
static func pending(state: RaceState) -> Array[int]:
	var out: Array[int] = []
	match state.phase:
		RacePhase.DRAFT:
			out.append(state.garage.picker())
		RacePhase.GARAGE_REVIEW:
			for p in state.players:
				if not p.id in state.garage.ready:
					out.append(p.id)
	return out


static func _open_round(state: RaceState, g: GarageState, round_number: int) -> void:
	g.round_number = round_number
	g.order = pick_order(state, round_number)
	g.pick_index = 0
	var size := mini(state.players.size() + GarageState.MARKET_EXTRA, g.deck.size())
	g.market = g.deck.slice(0, size)
	g.deck = g.deck.slice(size)
	state.emit({
		"type": "draft_round", "round": round_number, "market": state.cards(g.market),
		"order": g.order.duplicate(), "picker": g.picker(),
	})


## Leftovers are discarded; then the next round or the review.
static func _close_round(state: RaceState, g: GarageState) -> void:
	var leftovers := g.market
	g.market = []
	g.discard.append_array(leftovers)
	state.emit({"type": "draft_discard", "round": g.round_number, "cards": state.cards(leftovers)})
	if g.round_number < GarageState.ROUNDS:
		_open_round(state, g, g.round_number + 1)
		return
	g.order = []
	g.pick_index = 0
	state.phase = RacePhase.GARAGE_REVIEW
	_emit_done(state, g)


static func _quick_start(state: RaceState, g: GarageState) -> void:
	g.quick_start = true
	g.round_number = GarageState.ROUNDS
	g.deck = _new_deck(state, CardDb.pool_cards(true, false))
	for p in state.players:
		var dealt := g.deck.slice(0, QUICK_START_CARDS)
		g.deck = g.deck.slice(QUICK_START_CARDS)
		g.drafted[p.id] = dealt
	_emit_done(state, g)
	_begin_race(state, g)


static func _emit_done(state: RaceState, g: GarageState) -> void:
	var drafted: Array = []
	for p in state.players:
		drafted.append(state.cards(g.drafted_by(p.id)))
	state.emit({"type": "draft_done", "drafted": drafted, "quick_start": g.quick_start})


## Each player shuffles their upgrades into the draw deck, then draws 7.
static func _begin_race(state: RaceState, g: GarageState) -> void:
	for p in state.players:
		p.deck.append_array(g.drafted_by(p.id))
		Piles.shuffle(state, p.deck)
	RaceSetup.begin_race(state)


static func _new_deck(state: RaceState, defs: Array[String]) -> Array[String]:
	var ids: Array[String] = []
	for def_id in defs:
		ids.append(state.new_card(CARD_PREFIX, def_id))
	Piles.shuffle(state, ids)
	return ids
