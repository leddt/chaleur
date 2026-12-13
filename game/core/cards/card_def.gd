class_name CardDef
extends RefCounted
## Static definition of a card design (immutable after CardDb builds it).

var id: String = ""
## One of the `CardKind` constants.
var kind: String = CardKind.SPEED
## Printed speed values: one value = fixed, several = player's choice, none = no
## printed speed (Heat, Stress, "+"-only upgrades).
var speeds: PackedInt32Array = PackedInt32Array()
## `[{"kind": SymbolKind.*, "amount": int}]`, in printed order. Symbols are
## addressed by their index in this array.
var symbols: Array[Dictionary] = []
var discardable: bool = true
## Garage card category (`"4wd"`, `"brakes"`…), empty for basic cards.
var category: String = ""
## Pool the design belongs to: `""`, `"regular"` or `"advanced"`.
var pool: String = ""
## Title as printed on the physical card (reference data, not for display:
## the UI uses `Txt.card_title(id)`).
var printed_title: String = ""


## Basic Speed card (1–4): the only cards a Stress / "+" / Boost flip keeps.
func is_basic_speed() -> bool:
	return kind == CardKind.SPEED


func is_heat() -> bool:
	return kind == CardKind.HEAT


func is_stress() -> bool:
	return kind == CardKind.STRESS


## Heat cards can never be played in step 2 (except as cluttered-hand fillers).
func is_playable() -> bool:
	return kind != CardKind.HEAT


## Single printed speed, or -1 when the card has none or several.
func fixed_speed() -> int:
	return speeds[0] if speeds.size() == 1 else -1


func has_symbol(symbol_kind: String) -> bool:
	for s in symbols:
		if s["kind"] == symbol_kind:
			return true
	return false
