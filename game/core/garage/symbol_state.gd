extends RefCounted
## Lifecycle of an upgrade symbol entry in `TurnState.symbols` (wire values).

## The card's Heat cost is not paid yet: the symbol has no effect for now.
const LOCKED := "locked"
## Mandatory symbol waiting to be resolved (Heat cost while settling, "+",
## Scrap, Adjust Speed Limit inside REVEAL).
const PENDING := "pending"
## Optional symbol available (or passive symbol in effect but not counted yet).
const READY := "ready"
## Resolved / used this turn.
const USED := "used"
## The card fell back (unpaid Heat): the symbol never applies.
const VOID := "void"
