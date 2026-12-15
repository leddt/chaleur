class_name RaceState
extends RefCounted
## All mutable race state, plus the transient event buffer of the command in
## progress. Only RaceEngine and its internal modules mutate it.

## Box total of Stress cards; the reserve holds what the decks did not take.
const STRESS_IN_BOX := 37

var config: RaceConfig
var track: RaceTrack
var phase: String = RacePhase.PLAN
var round_number: int = 0
## Current RESOLVE step (`RaceStep.*`), "" outside RESOLVE.
var step: String = ""
## Sub-state of REVEAL waiting for input (`RaceStep.REVEAL_COSTS` /
## `RaceStep.REVEAL_CHOICE`, Garage), "" otherwise.
var sub_step: String = ""
## True while the current step waits for a command from the active player.
var awaiting: bool = false
## Frozen turn order of the current round (front to back).
var turn_order: Array[int] = []
var turn_index: int = 0
## Players eligible for Adrenaline this round.
var adrenaline: Array[int] = []
## Starting grid order (pole first).
var grid_order: Array[int] = []
var started_count: int = 0
var players: Array[PlayerState] = []
var stress_reserve: Array[String] = []
## Ranked players, best first.
var hall_of_fame: Array[int] = []
## Every card instance of the race: card id -> def id.
var card_defs: Dictionary = {}
## Next serial per card-id prefix (e.g. "p2" -> 19).
var card_serials: Dictionary = {}
var rng := RandomNumberGenerator.new()
## Active player's turn bookkeeping (null outside a turn).
var turn: TurnState = null
## Garage module draft state (null when the Garage module is off).
var garage: GarageState = null
## Events emitted by the command being processed (not serialized).
var events: Array[Dictionary] = []


func emit(event: Dictionary) -> void:
	events.append(event)


## Returns and clears the event buffer.
func take_events() -> Array[Dictionary]:
	var out := events
	events = []
	return out


## Player whose turn it is during RESOLVE, else -1.
func active() -> int:
	if phase != RacePhase.RESOLVE or turn == null:
		return -1
	return turn.player


func player(p: int) -> PlayerState:
	return players[p]


## Creates a card instance `"<prefix>_c<NN>"` and registers its definition.
func new_card(prefix: String, def_id: String) -> String:
	var n := int(card_serials.get(prefix, 0))
	card_serials[prefix] = n + 1
	var id := "%s_c%02d" % [prefix, n]
	card_defs[id] = def_id
	return id


func def_id_of(card_id: String) -> String:
	return str(card_defs.get(card_id, ""))


func def_of(card_id: String) -> CardDef:
	return CardDb.get_def(def_id_of(card_id))


## Card wire format (DESIGN §3.1) for a card instance.
func card(card_id: String) -> Dictionary:
	var d := CardDb.face(def_id_of(card_id))
	d["id"] = card_id
	return d


func cards(card_ids: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in card_ids:
		out.append(card(id))
	return out


## Players whose cars are on the board (not in the Hall of Fame).
func on_board() -> Array[PlayerState]:
	var out: Array[PlayerState] = []
	for p in players:
		if p.on_board():
			out.append(p)
	return out


## Players still racing (have not crossed the finish line).
func racing() -> Array[PlayerState]:
	var out: Array[PlayerState] = []
	for p in players:
		if p.racing():
			out.append(p)
	return out
