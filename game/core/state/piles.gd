extends RefCounted
## Deck / discard / engine operations shared by every step. All randomness goes
## through `state.rng` so races are reproducible from the seed.


## Fisher–Yates shuffle in place with the race RNG (any array).
static func shuffle(state: RaceState, pile: Array) -> void:
	for i in range(pile.size() - 1, 0, -1):
		var j := state.rng.randi_range(0, i)
		var tmp: Variant = pile[i]
		pile[i] = pile[j]
		pile[j] = tmp


## When the draw deck is empty, shuffles the discard pile into a new deck
## (play area excluded). Returns true if a reshuffle happened.
static func refill_deck(state: RaceState, p: PlayerState) -> bool:
	if not p.deck.is_empty() or p.discard.is_empty():
		return false
	p.deck = p.discard
	p.discard = []
	shuffle(state, p.deck)
	return true


## Draws up to `count` cards into the hand. Returns `{"cards": Array[String],
## "reshuffled": bool}`; fewer cards when deck and discard run out.
static func draw(state: RaceState, p: PlayerState, count: int) -> Dictionary:
	var drawn: Array[String] = []
	var reshuffled := false
	for _i in count:
		if refill_deck(state, p):
			reshuffled = true
		if p.deck.is_empty():
			break
		var id: String = p.deck.pop_front()
		p.hand.append(id)
		drawn.append(id)
	return {"cards": drawn, "reshuffled": reshuffled}


## True if a basic Speed card exists in the draw deck or the discard pile.
static func speed_available(state: RaceState, p: PlayerState) -> bool:
	for id in p.deck + p.discard:
		if state.def_of(id).is_basic_speed():
			return true
	return false


## Flips the top of the draw deck until a basic Speed card shows; other cards
## are discarded. The Speed card goes to the play area. Emits a `flip` event.
## Returns the Speed card id, or "" when no Speed card is left anywhere.
static func flip_until_speed(state: RaceState, p: PlayerState, cause: String, source: String) -> String:
	var discarded: Array[String] = []
	var reshuffled := false
	var result := ""
	while result.is_empty():
		if p.deck.is_empty():
			if not speed_available(state, p):
				break
			reshuffled = refill_deck(state, p) or reshuffled
		var id: String = p.deck.pop_front()
		if state.def_of(id).is_basic_speed():
			result = id
			p.play.append(id)
		else:
			discarded.append(id)
			p.discard.append(id)
	var result_card: Variant = null
	if not result.is_empty():
		result_card = state.card(result)
	state.emit({
		"type": "flip", "p": p.id, "cause": cause, "source": source,
		"discarded": state.cards(discarded), "result": result_card,
		"reshuffled": reshuffled,
	})
	return result


## Moves `amount` Heat from the Engine to the discard pile (clamped to what the
## Engine holds). Emits `heat_paid` when something was paid. Returns the amount paid.
static func pay_heat(state: RaceState, p: PlayerState, amount: int, cause: String) -> int:
	var paid := mini(amount, p.engine.size())
	for _i in paid:
		p.discard.append(p.engine.pop_back())
	if paid > 0:
		p.add_stat("heat_spent", paid)
		state.emit({"type": "heat_paid", "p": p.id, "amount": paid, "cause": cause})
	return paid
