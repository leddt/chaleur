extends RefCounted
## Effects of upgrade symbols (advanced rules p. 4), shared by the reveal and
## Direct Play. Every use emits `symbol_used` (Heat costs emit `cost_paid`) and
## is recorded in `TurnState.symbols_used` (the Accelerate counter).

const Piles := preload("res://core/state/piles.gd")
const SymbolBook := preload("res://core/garage/symbol_book.gd")
const SymbolState := preload("res://core/garage/symbol_state.gd")

## Symbols resolved automatically as soon as their card is active.
const RESOLVED_ON_ACTIVATION: Array[String] = [SymbolKind.SCRAP, SymbolKind.ADJUST_LIMIT]


## Makes the symbols of `card_id` effective (no Heat cost, or cost paid):
## "+", Scrap and Adjust Speed Limit become PENDING (resolved by the caller),
## Cooldown raises the quota, Slipstream boost raises the distance, Refresh is
## off until the player switches it on (optional, like every non-mandatory symbol).
static func activate(state: RaceState, card_id: String) -> void:
	for s in SymbolBook.of_card(state, card_id):
		if s["state"] != SymbolState.LOCKED:
			continue
		var kind := str(s["kind"])
		s["state"] = SymbolState.PENDING if SymbolKind.is_mandatory(kind) else SymbolState.READY
		match kind:
			SymbolKind.COOLDOWN:
				state.turn.cooldown_max += int(s["amount"])
			SymbolKind.SLIPSTREAM:
				state.turn.slipstream_bonus += int(s["amount"])
			SymbolKind.REFRESH:
				s["on"] = false


## Marks an entry used, counts it `uses` times for Accelerate and emits
## `symbol_used` with `details`.
static func use(state: RaceState, p: PlayerState, s: Dictionary, details: Dictionary = {}, uses: int = 1) -> void:
	s["state"] = SymbolState.USED
	for _i in uses:
		state.turn.symbols_used.append({"source": str(s["card"]), "kind": str(s["kind"])})
	var ev := {
		"type": "symbol_used", "p": p.id, "card": s["card"], "symbol": s["symbol"],
		"kind": s["kind"], "amount": s["amount"],
	}
	ev.merge(details)
	state.emit(ev)


## Resolves the pending "+" symbols of `card_id`: one flip until a Speed card
## per "+". Returns the Speed cards found (already in the play area).
static func resolve_plus(state: RaceState, p: PlayerState, card_id: String) -> Array[String]:
	var found: Array[String] = []
	for s in SymbolBook.of_card(state, card_id):
		if s["kind"] != SymbolKind.PLUS or s["state"] != SymbolState.PENDING:
			continue
		var results: Array[String] = []
		for _i in int(s["amount"]):
			var id := Piles.flip_until_speed(state, p, "plus", card_id)
			if not id.is_empty():
				results.append(id)
		found.append_array(results)
		use(state, p, s, {"results": state.cards(results)}, results.size())
	return found


## Resolves the pending Scrap and Adjust Speed Limit symbols of `card_id`.
static func resolve_mandatory(state: RaceState, p: PlayerState, card_id: String) -> void:
	for s in SymbolBook.of_card(state, card_id):
		if s["state"] != SymbolState.PENDING or not s["kind"] in RESOLVED_ON_ACTIVATION:
			continue
		if s["kind"] == SymbolKind.SCRAP:
			use(state, p, s, scrap(state, p, int(s["amount"])))
		else:
			state.turn.limit_adjust += int(s["amount"])
			use(state, p, s, {"limit_adjust": state.turn.limit_adjust})


## Discards the top card of the draw deck `n` times (reshuffling the discard
## when the deck runs out). Returns `{"cards": [cards], "reshuffled": bool}`.
static func scrap(state: RaceState, p: PlayerState, n: int) -> Dictionary:
	var scrapped: Array[String] = []
	var reshuffled := false
	for _i in n:
		reshuffled = Piles.refill_deck(state, p) or reshuffled
		if p.deck.is_empty():
			break
		var id: String = p.deck.pop_front()
		p.discard.append(id)
		scrapped.append(id)
	return {"cards": state.cards(scrapped), "reshuffled": reshuffled}


## Pays a Heat cost entry from the Engine (`heat_paid` cause "upgrade", then
## `cost_paid`) and activates the card.
static func pay_cost(state: RaceState, p: PlayerState, s: Dictionary) -> void:
	var amount := int(s["amount"])
	Piles.pay_heat(state, p, amount, "upgrade")
	s["state"] = SymbolState.USED
	state.turn.symbols_used.append({"source": str(s["card"]), "kind": SymbolKind.HEAT})
	state.emit({"type": "cost_paid", "p": p.id, "card": s["card"], "symbol": s["symbol"], "amount": amount})
	if SymbolBook.pending_costs(state).all(func(c: Dictionary) -> bool: return c["card"] != s["card"]):
		activate(state, str(s["card"]))


## Unpaid Heat cost: the upgrade is discarded with no effect at all and a
## random basic card is played instead (flip until a Speed card, cause
## "fallback"; not counted for Accelerate). Emits `flip` then `cost_fallback`.
## Returns the replacement Speed card id ("" when none is left).
static func fall_back(state: RaceState, p: PlayerState, card_id: String) -> String:
	for s in SymbolBook.of_card(state, card_id):
		s["state"] = SymbolState.VOID
	p.play.erase(card_id)
	p.hand.erase(card_id)
	p.discard.append(card_id)
	var replacement := Piles.flip_until_speed(state, p, "fallback", card_id)
	state.emit({
		"type": "cost_fallback", "p": p.id, "card": card_id,
		"replacement": state.card(replacement) if not replacement.is_empty() else null,
	})
	return replacement


## A cooldown was just spent: it is attributed to the first unused Cooldown
## symbol, which then counts as used.
static func note_cooldown(state: RaceState, p: PlayerState) -> void:
	var ready := SymbolBook.find(state, SymbolKind.COOLDOWN, SymbolState.READY)
	if not ready.is_empty():
		use(state, p, ready[0])


## Slipstream taken with a boost: the chosen Slipstream symbols are used
## (each reports its own amount; the others stay unused).
static func note_slipstream(state: RaceState, p: PlayerState, chosen: Array[Dictionary]) -> void:
	for s in chosen:
		use(state, p, s, {"distance": int(s["amount"])})


## End of React: Refresh symbols left on are used.
static func finish_react(state: RaceState, p: PlayerState) -> void:
	for s in SymbolBook.find(state, SymbolKind.REFRESH, SymbolState.READY):
		if s["on"]:
			use(state, p, s)


## Accelerate used now: +1 Speed for every "+" symbol used so far this turn.
## Not itself counted. Returns the Speed added (the caller moves the car).
static func accelerate(state: RaceState, p: PlayerState, s: Dictionary) -> int:
	var bonus := SymbolBook.used_count(state)
	s["state"] = SymbolState.USED
	state.emit({
		"type": "symbol_used", "p": p.id, "card": s["card"], "symbol": s["symbol"],
		"kind": s["kind"], "amount": s["amount"], "bonus": bonus,
	})
	return bonus


## Step 9: cards whose Refresh was used go back on top of the draw deck
## instead of the discard. Emits `refresh`. Returns the cards moved.
static func refresh_cards(state: RaceState, p: PlayerState) -> Array[String]:
	var ids: Array[String] = []
	for s in SymbolBook.find(state, SymbolKind.REFRESH, SymbolState.USED):
		var id := str(s["card"])
		if id in p.play and not id in ids:
			ids.append(id)
	for id in ids:
		p.play.erase(id)
		p.deck.push_front(id)
	if not ids.is_empty():
		state.emit({"type": "refresh", "p": p.id, "cards": state.cards(ids)})
	return ids
