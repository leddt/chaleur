class_name RaceStep
extends RefCounted
## Turn step strings for the RESOLVE phase (steps 3–9 of the rules), plus the
## REVEAL sub-steps used by the Garage module.

const REVEAL := "REVEAL"
const ADRENALINE := "ADRENALINE"
const REACT := "REACT"
const SLIPSTREAM := "SLIPSTREAM"
const CORNER := "CORNER"
const DISCARD := "DISCARD"
const REPLENISH := "REPLENISH"
## Sub-step of REVEAL: mandatory Heat costs on upgrades (Garage).
const REVEAL_COSTS := "REVEAL_COSTS"
## Sub-step of REVEAL: choosing the value of multi-speed upgrades (Garage).
const REVEAL_CHOICE := "REVEAL_CHOICE"

## Order of the per-player steps; every turn emits one `step` event per entry.
const ORDER: Array[String] = [REVEAL, ADRENALINE, REACT, SLIPSTREAM, CORNER, DISCARD, REPLENISH]
