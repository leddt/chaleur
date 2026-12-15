class_name PlayerState
extends RefCounted
## Mutable state of one car / player. Piles hold card ids (see RaceState.card_defs).

const HAND_SIZE := 7
const MIN_GEAR := 1
const MAX_GEAR := 4
## Cooldown granted by the current gear (index = gear - 1).
const GEAR_COOLDOWN: Array[int] = [3, 1, 0, 0]

var id: int = 0
var name: String = ""
var gear: int = 1
var progress: int = 0
var spot: int = 0
## Crossed the finish line (confirmed at the end of its turn).
var finished: bool = false
var finish_round: int = 0
## Hall-of-Fame rank (1-based); 0 while the car is still on the board.
var rank: int = 0
var engine: Array[String] = []
var hand: Array[String] = []
var deck: Array[String] = []
var discard: Array[String] = []
var play: Array[String] = []
## Play area cards are face up (after this player's reveal this round).
var play_revealed: bool = false
## PLAN phase: plan submitted (content stays secret until all plans are in).
var planned: bool = false
var plan_gear: int = 0
var plan_cards: Array[String] = []
## This round's revealed plan was a cluttered hand (set when plans are revealed).
var cluttered: bool = false
## Public end-of-race stats.
var stats: Dictionary = _empty_stats()


## True while the car occupies a spot on the track (not yet in the Hall of Fame).
func on_board() -> bool:
	return rank == 0


## True while the player still takes turns (not finished in an earlier round).
func racing() -> bool:
	return not finished


func position() -> Dictionary:
	return {"progress": progress, "spot": spot}


func add_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "gear": gear, "progress": progress, "spot": spot,
		"finished": finished, "finish_round": finish_round, "rank": rank,
		"engine": engine.duplicate(), "hand": hand.duplicate(), "deck": deck.duplicate(),
		"discard": discard.duplicate(), "play": play.duplicate(), "play_revealed": play_revealed,
		"planned": planned, "plan_gear": plan_gear, "plan_cards": plan_cards.duplicate(),
		"cluttered": cluttered,
		"stats": stats.duplicate(),
	}


static func from_dict(d: Dictionary) -> PlayerState:
	var p := PlayerState.new()
	p.id = int(d.get("id", 0))
	p.name = str(d.get("name", ""))
	p.gear = int(d.get("gear", 1))
	p.progress = int(d.get("progress", 0))
	p.spot = int(d.get("spot", 0))
	p.finished = bool(d.get("finished", false))
	p.finish_round = int(d.get("finish_round", 0))
	p.rank = int(d.get("rank", 0))
	p.engine.assign(d.get("engine", []))
	p.hand.assign(d.get("hand", []))
	p.deck.assign(d.get("deck", []))
	p.discard.assign(d.get("discard", []))
	p.play.assign(d.get("play", []))
	p.play_revealed = bool(d.get("play_revealed", false))
	p.planned = bool(d.get("planned", false))
	p.plan_gear = int(d.get("plan_gear", 0))
	p.plan_cards.assign(d.get("plan_cards", []))
	p.cluttered = bool(d.get("cluttered", false))
	var s: Dictionary = d.get("stats", {})
	for k: String in s:
		p.stats[k] = int(s[k])
	return p


static func _empty_stats() -> Dictionary:
	return {"heat_spent": 0, "spin_outs": 0, "slipstreams": 0, "boosts": 0, "max_speed": 0, "cooldowns": 0}
