extends RefCounted
## Race screen narration: the action panel while the director plays, and
## the journal lines (live, or replayed when a saved race is resumed).

const R := preload("res://ui/text/txt_race.gd")

var screen: Node


func _init(owner_screen: Node) -> void:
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
		Txt.step_description(step) if step != "" else R.WATCH_HINT, screen.color_of(a))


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
	screen.hud.journal.add_sentence(Txt.event(ev, screen.names(), screen.colors(), Session.card_face))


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
