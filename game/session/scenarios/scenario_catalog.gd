extends RefCounted
## Every QA scenario (`--scenario=<name>`, session/scenarios/README.md).
## Seats: humans first (Léa, then Max), then bots. Seeds are pinned so each
## condition is reached quickly; tests/unit/scenarios checks all of them.

const Scenario := preload("res://session/scenarios/scenario.gd")
const C := preload("res://session/scenarios/scenario_conditions.gd")
const Policies := preload("res://session/scenarios/scenario_policies.gd")

const USER_TRACK_ID := "user:piste_d_essai"
const USER_TRACK_NAME := "Piste d'essai"


static func names() -> Array[String]:
	var out: Array[String] = []
	for s in all():
		out.append(s.name)
	return out


## The scenario called [param scenario_name], or null.
static func find(scenario_name: String) -> Scenario:
	for s in all():
		if s.name == scenario_name:
			return s
	return null


static func all() -> Array[Scenario]:
	var out: Array[Scenario] = []
	var s := _new("plan_2p", "Limoilou, Léa vs 1 bot, round 2: Léa's plan screen (gear + hand + forecast)", "limoilou", 3)
	s.with_seats(1, 2)
	s.until = C.plans(0, 2)
	out.append(s)

	s = _new("reveal_2p", "Limoilou 2 cars, round 2: the last plan comes in, plans and cards are revealed on screen", "limoilou", 3)
	s.with_seats(1, 2)
	s.until = C.both(C.just("plans_revealed"), C.round_at_least(2))
	s.live = true
	s.shot_beat = "cards_revealed"
	s.shot_delay = 0.9
	out.append(s)

	s = _new("react_slipstream", "Limoilou 4 cars: Léa is offered a slipstream (Aspiration choices in the action panel)", "limoilou", 5)
	s.with_seats(1, 4)
	s.until = C.at_step(0, RaceStep.SLIPSTREAM)
	out.append(s)

	s = _new("discard_step", "Limoilou 2 cars, round 2+: Léa's discard step (pick cards to discard)", "limoilou", 3)
	s.with_seats(1, 2)
	s.until = C.at_step(0, RaceStep.DISCARD, 2)
	out.append(s)

	s = _new("corner_penalty", "Limoilou 2 cars: Léa takes a corner too fast and pays Heat (corner badge)", "limoilou", 3)
	s.with_seats(1, 2)
	s.policy = Policies.reckless()
	s.until = C.just("corner", 0, func(ev: Dictionary) -> bool: return int(ev.get("heat_paid", 0)) > 0 and bool(ev.get("ok", true)))
	s.live = true
	s.shot_beat = "corner"
	s.shot_delay = 0.5
	out.append(s)

	s = _new("spin_out", "Limoilou 2 cars: reckless Léa spins out in a corner (spin banner, Stress to hand)", "limoilou", 3)
	s.with_seats(1, 2)
	s.policy = Policies.reckless()
	s.until = C.just("spin_out", 0)
	s.live = true
	s.shot_beat = "spin_out"
	s.shot_delay = 0.9
	out.append(s)

	s = _new("garage_draft", "Garage draft, 4 cars, round 2: Léa picks an upgrade in the market", "limoilou", 3)
	s.with_seats(1, 4)
	s.garage = "draft"
	s.until = C.drafting(0, 2)
	out.append(s)

	s = _new("hotseat_handoff", "Hot-seat Léa + Max + 1 bot, round 2: « pass the device » handoff before planning", "limoilou", 3)
	s.with_seats(2, 3)
	s.until = C.all_plan([0, 1] as Array[int], 2)
	out.append(s)

	s = _new("six_cars_midrace", "Orsainville, 6 cars, round 5+: Léa reacts mid-pack (6-car standings, React checklist)", "orsainville", 3)
	s.with_seats(1, 6)
	s.until = C.at_step(0, RaceStep.REACT, 5)
	out.append(s)

	s = _new("final_lap", "Limoilou 2 laps, 3 cars: leader on the final lap, Léa to plan", "limoilou", 3, 2)
	s.with_seats(1, 3)
	s.until = C.final_lap(0)
	out.append(s)

	s = _new("podium", "Limoilou 1 lap, 4 cars: race over, results screen with podium and stats", "limoilou", 3)
	s.with_seats(1, 4)
	s.until = C.finished()
	s.settle = 3.0
	out.append(s)

	s = _new("user_track", "Player track « Piste d'essai » (snowy Orsainville copy, embedded in the save), Léa to plan", USER_TRACK_ID, 3)
	s.with_seats(1, 3)
	s.track_doc = user_track_doc()
	s.until = C.plans(0, 2)
	out.append(s)
	return out


## The player track of `user_track`: Orsainville renamed, on snow.
static func user_track_doc() -> Dictionary:
	var doc := TrackLibrary.read_document("orsainville").duplicate(true)
	doc["name"] = USER_TRACK_NAME
	doc["ground_theme"] = TrackGround.SNOW
	return doc


static func _new(n: String, doc: String, track: String, seed_value: int, laps: int = 1) -> Scenario:
	var s := Scenario.new()
	s.setup(n, doc, track, seed_value, laps)
	return s

