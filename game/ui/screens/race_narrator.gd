extends RefCounted
## Race screen narration: the action panel while the director plays, and
## the journal lines (live, or replayed when a saved race is resumed).

const R := preload("res://ui/text/txt_race.gd")

var screen: RaceScreen


func _init(owner_screen: RaceScreen) -> void:
	screen = owner_screen


## Action panel while the director plays: what is happening now.
func narrate(ev: Dictionary) -> void:
	var type := str(ev.get("type", ""))
	if type == "round_started" or (type == "" and screen.beats.vm.phase == RacePhase.PLAN):
		screen.hud.action.show_header(R.round_title(screen.beats.vm.round_number), R.PLAN_TITLE, R.ROUND_SUB, Look.MUSTARD)
		return
	if type == "plans_revealed":
		screen.hud.action.show_header(R.round_title(screen.beats.vm.round_number), R.PLANS_REVEALED, R.PLANS_REVEALED_HINT, Look.MUSTARD)
		return
	var a: int = screen.beats.vm.active
	if a < 0:
		return
	var step: String = str(ev.get("step", screen.beats.steps.active_key()))
	if step.begins_with("REVEAL_"):
		step = "REVEAL"
	screen.hud.action.show_header(R.step_eyebrow(step) if step != "" else "", R.turn_title(screen.name_of(a)),
		Txt.step_description(step, a in Session.local_humans()) if step != "" else R.WATCH_HINT, screen.color_of(a))


func journal_line(ev: Dictionary) -> void:
	var type := str(ev.get("type", ""))
	if type == "round_started":
		screen.hud.journal.add_header(R.round_title(int(ev.get("round", 1))), Look.MUSTARD)
		return
	if type == "turn_started":
		var p := int(ev.get("p", -1))
		screen.hud.journal.add_header(R.journal_header(screen.beats.vm.round_number, screen.name_of(p)), screen.color_of(p))
		return
	if type == "step" and str(ev.get("status", "")) != "skipped":
		return
	if _redundant(ev):
		return
	screen.hud.journal.add_sentence(Txt.event(ev, screen.names(), screen.colors(), Session.card_face))


## Events whose journal line would repeat the next or previous one: a "+"
## symbol (its `flip` line says it), the slipstream move (the `slipstream`
## line gives the distance) and the corner Heat (the `corner` line gives it).
static func _redundant(ev: Dictionary) -> bool:
	match str(ev.get("type", "")):
		"symbol_used":
			return str(ev.get("kind", "")) == "plus"
		"move":
			return str(ev.get("cause", "")) == "slipstream"
		"heat_paid":
			return str(ev.get("cause", "")) == "corner"
	return false


## Fresh race: animate the start; resumed race: past events go to the journal.
func attach_journal() -> void:
	var past := Session.journal()
	var started := false
	for ev in past:
		if str(ev.get("type", "")) == "turn_started":
			started = true
			break
	if not started:
		var intro: Array = []
		for ev in past:
			if str(ev.get("type", "")) in ["race_started", "round_started"]:
				intro.append(ev)
		screen.director.enqueue(intro)
		return
	for ev in past:
		journal_line(ev)
	restore_turn(past)


## Resumed mid-turn: the step tracker, turn header, played strip and action
## panel show the current turn (from the past events) before any input.
func restore_turn(past: Array) -> void:
	var vm := screen.beats.vm
	if vm.phase != RacePhase.RESOLVE or vm.active < 0:
		return
	var start := -1
	for i in range(past.size() - 1, -1, -1):
		if str(past[i].get("type", "")) == "turn_started":
			start = i
			break
	var steps := screen.beats.steps
	steps.reset_turn()
	var a := vm.active
	var hud := screen.hud
	hud.strip.begin(a, screen.name_of(a), screen.color_of(a))
	for i in range(maxi(start, 0), past.size()):
		var ev: Dictionary = past[i]
		match str(ev.get("type", "")):
			"step":
				steps.apply(ev)
			"cards_revealed":
				hud.strip.add_cards(ev.get("cards", []), true)
			"speed_total":
				hud.strip.set_speed(int(ev.get("speed", 0)), hud.strip.in_card_order(ev.get("parts", [])))
	var tracker := hud.top_bar.tracker
	tracker.set_actor(screen.name_of(a), screen.color_of(a))
	tracker.set_steps(steps.states)
	tracker.set_round(vm.round_number, int(vm.player(a).get("lap", 1)), vm.laps)
	hud.board.highlight_car(a)
	hud.board.follow_car(a)
	narrate({"step": steps.active_key()})
