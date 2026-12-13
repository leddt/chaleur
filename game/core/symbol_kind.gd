class_name SymbolKind
extends RefCounted
## Upgrade symbol kind strings (binding wire values, DESIGN §3.1).

const PLUS := "plus"
const HEAT := "heat"
const SCRAP := "scrap"
const ADJUST_LIMIT := "adjust_limit"
const SALVAGE := "salvage"
const COOLDOWN := "cooldown"
const SLIPSTREAM := "slipstream"
const REDUCE_STRESS := "reduce_stress"
const REFRESH := "refresh"
const DIRECT_PLAY := "direct_play"
const ACCELERATE := "accelerate"

const ALL: Array[String] = [
	PLUS, HEAT, SCRAP, ADJUST_LIMIT, SALVAGE, COOLDOWN,
	SLIPSTREAM, REDUCE_STRESS, REFRESH, DIRECT_PLAY, ACCELERATE,
]
const MANDATORY: Array[String] = [PLUS, HEAT, SCRAP, ADJUST_LIMIT]


## True for symbols the player must resolve (cannot decline).
static func is_mandatory(kind: String) -> bool:
	return kind in MANDATORY
