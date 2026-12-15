extends RefCounted
## Tuning knobs of one bot difficulty level. Scores are in "spaces gained";
## Heat is converted to spaces with `heat_value` (scaled by scarcity).

## Base worth of one Heat card, in spaces.
var heat_value: float = 1.0
## Engine Heat the bot tries to keep after its corners (soft).
var reserve: int = 0
## Highest accepted probability of spinning out on a plan.
var max_spin_risk: float = 0.0
## Fixed cost of a spin-out, in spaces (lost gear, Stress, tempo).
var spin_cost: float = 10.0
## Bonus per gear kept at the end of the round (momentum for next round).
var gear_momentum: float = 0.5
## Bonus per Stress card played (clears a dead card from the hand).
var stress_play_bonus: float = 0.5
## Minimum expected gain (spaces) to Boost.
var boost_threshold: float = 0.5
## Slipstream only when it costs no extra Heat at the coming corners.
var slipstream_heat_free: bool = true
## In fast sections, discard Speed cards at or below this value.
var discard_below: int = 1


## Profile of `level` (clamped to 0..2): 0 Prudent, 1 Équilibré, 2 Agressif.
func _init(level: int = 1) -> void:
	match clampi(level, 0, 2):
		0:
			heat_value = 1.3
			reserve = 2
			max_spin_risk = 0.0
			spin_cost = 20.0
			gear_momentum = 0.3
			boost_threshold = 1.5
			slipstream_heat_free = true
			discard_below = 0
		1:
			heat_value = 0.9
			reserve = 1
			max_spin_risk = 0.05
			spin_cost = 16.0
			gear_momentum = 0.5
			boost_threshold = 0.8
			slipstream_heat_free = false
			discard_below = 1
		2:
			heat_value = 0.7
			reserve = 1
			max_spin_risk = 0.08
			spin_cost = 15.0
			gear_momentum = 0.6
			boost_threshold = 0.6
			slipstream_heat_free = false
			discard_below = 1
