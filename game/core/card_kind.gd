class_name CardKind
extends RefCounted
## Card kind strings used in CardDb and in the card wire format (`"kind"`).

const SPEED := "speed"
## Heat cards: the Engine stock, the Starting "Heat" upgrade and the Extra Heat upgrades.
const HEAT := "heat"
const STRESS := "stress"
## Garage upgrade designs (upg_01 … upg_48, except the Extra Heat ones).
const UPGRADE := "upgrade"
## Starting upgrades Speed 0 / Speed 5 (core game only).
const STARTER := "starter"
