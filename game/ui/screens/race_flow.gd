extends Node
## Race screen flow (DESIGN §5.2 + session/README.md pacing contract): after
## the director drains, apply the snapshot, then pump bots (short readable
## delay), ask the waiting local human (plan / handoff / checklist), or end
## the race. Owns who the cockpit shows and the hot-seat hand cover.

signal input_opened(kind: String, player: int)

const HandoffScreen := preload("res://presentation/race/handoff_screen.gd")
const MusicMood := preload("res://presentation/race/music_mood.gd")
const R := preload("res://ui/text/txt_race.gd")
const BOT_DELAY := 0.35
const END_DELAY := 1.0
const PUMP_RETRIES := 4

var screen: Node ## race.gd
var held := false
var cockpit_owner := -1
var planner := -1 ## human whose plan is open (after the handoff)
var planned_cards: Dictionary = {} ## p -> Array[String] submitted this round
var _prefer := -1
var _handoff: Control
var _ending := false
var _music: StringName = &""
var _pump_failures := 0


func humans() -> Array[int]:
	return Session.local_humans()


## Called when the director has played everything.
func advance() -> void:
	if held or _ending or screen.director.is_busy() or not Session.has_match():
		return
	screen.sync_from_snapshot()
	_update_music()
	if Session.is_finished():
		_ending = true
		await screen.director.wait(END_DELAY)
		screen.race_over()
		return
	if Session.bots_pending():
		_show_watching()
		var plan_phase := Session.phase() == RacePhase.PLAN
		await screen.director.wait(0.12 if plan_phase else BOT_DELAY)
		if held or screen.director.is_busy() or not is_inside_tree():
			return
		if Session.pump():
			_pump_failures = 0
		else:
			_on_pump_failed()
		return
	var waiting := Session.waiting_for_local_humans()
	if waiting.is_empty() or screen.input_locked():
		_show_watching()
		return
	if Session.phase() == RacePhase.PLAN:
		_ask_plan(waiting)
	else:
		_ask_resolve(waiting[0])


## Hand visible = the cockpit owner's cards are on screen (not covered).
func hand_visible() -> bool:
	return cockpit_owner >= 0 and not screen.hud.cockpit.is_covered()


## A turn begins (from the beats): pick what the cockpit shows.
func on_turn_began(p: int) -> void:
	var hs := humans()
	if hs.is_empty():
		_set_owner(p, false)
	elif hs.size() == 1:
		_set_owner(hs[0], false)
	elif p in hs:
		_set_owner(p, p != cockpit_owner or screen.hud.cockpit.is_covered())
	else:
		_set_owner(cockpit_owner if cockpit_owner >= 0 else hs[0], true)


func on_round_began() -> void:
	planned_cards.clear()
	planner = -1
	if humans().is_empty():
		screen.director.stop_skipping()  # spectators: a skip lasts one round


func _ask_plan(waiting: Array[int]) -> void:
	var hs := humans()
	var next := _prefer if _prefer in waiting else waiting[0]
	_prefer = -1
	if screen.plan.is_open() and screen.plan.player == next and planner == next:
		return  # already planning (pause closed, cover tapped): keep the choices
	_human_asked()
	if hs.size() >= 2 and planner != next:
		_show_handoff(next)
		return
	planner = next
	_set_owner(next, false)
	screen.plan.open(next, screen.name_of(next), screen.color_of(next))
	screen.hud.hints.offer("plan")
	input_opened.emit("plan", next)


func _ask_resolve(p: int) -> void:
	var hs := humans()
	_human_asked()
	if screen.resolve.is_showing(p) and hand_visible() and cockpit_owner == p:
		return  # same decision still open: keep the selection
	if hs.size() >= 2 and (cockpit_owner != p or screen.hud.cockpit.is_covered()):
		_set_owner(p, true)
		input_opened.emit("cover", p)
		return
	_set_owner(p, false)
	var mode: String = screen.resolve.open(p, screen.color_of(p), int(screen.beats.vm.player(p).get("gear", 0)))
	if mode == "":
		_show_watching()
		return
	input_opened.emit(mode, p)


## Called by the plan controller once a human's plan is in.
func on_planned(p: int, cards: Array[String]) -> void:
	planned_cards[p] = cards
	if humans().size() >= 2:
		planner = -1
		screen.hud.cockpit.set_cover(R.HAND_HIDDEN)


func on_withdrawn(p: int) -> void:
	planned_cards.erase(p)
	_prefer = p
	planner = -1


func accept_handoff() -> void:
	if _handoff == null:
		return
	var p := int(_handoff.get_meta(&"player"))
	_close_handoff()
	planner = p
	advance()


func _show_handoff(p: int) -> void:
	_close_handoff()
	screen.hud.cockpit.set_cover(R.HAND_HIDDEN)
	var editable: Array = []
	for q: int in planned_cards.keys():
		if q != p and bool(Session.options(q).get("actions", {}).get("unplan", {}).get("ok", false)):
			editable.append([q, screen.name_of(q)])
	_handoff = HandoffScreen.new()
	_handoff.set_meta(&"player", p)
	_handoff.call(&"setup", screen.name_of(p), screen.color_of(p),
		"%s · %s" % [Txt.round_label(screen.beats.vm.round_number, screen.beats.vm.leader_lap(), screen.beats.vm.laps), R.PLAN_EYEBROW], editable)
	_handoff.accepted.connect(accept_handoff)
	_handoff.edit_requested.connect(func(q: int) -> void:
		# q's own handoff comes first: the device may still be in p's hands.
		_close_handoff()
		_prefer = q
		planner = -1
		screen.plan.player = q
		if not screen.plan.unplan():
			advance())
	screen.hud.overlay.add_child(_handoff)
	var sfx := get_node_or_null(^"/root/Sfx")
	if sfx != null:
		sfx.call(&"play", &"handoff")
	input_opened.emit("handoff", p)


func _close_handoff() -> void:
	if _handoff != null:
		_handoff.queue_free()
		_handoff = null


func _set_owner(p: int, covered: bool) -> void:
	var cockpit = screen.hud.cockpit
	var changed := p != cockpit_owner
	cockpit_owner = p
	if p < 0:
		cockpit.set_hand_owner("", Look.MUSTARD)
		return
	cockpit.set_hand_owner(R.hand_owner(screen.name_of(p)), screen.color_of(p))
	cockpit.set_cover(R.hand_cover(screen.name_of(p)) if covered else "")
	if changed:
		_sync_cockpit(p)
	if changed or not covered:
		screen.refresh_hand()


## Counters and gear of the new cockpit owner (never another player's).
func _sync_cockpit(p: int) -> void:
	var st: Dictionary = screen.beats.vm.player(p)
	if st.is_empty():
		return
	var cockpit = screen.hud.cockpit
	cockpit.set_counters(int(st["engine"]), int(st["deck"]), int(st["discard"]), false)
	if not screen.plan.is_open():
		cockpit.shifter.set_current(int(st["gear"]))
		cockpit.clear_shift_costs()


## A local human is asked something: a sticky skip ends here.
func _human_asked() -> void:
	screen.director.stop_skipping()


## No bot command went through although bots are pending: retry with a
## back-off, then tell the player (the menu still works).
func _on_pump_failed() -> void:
	_pump_failures += 1
	if _pump_failures == 1:
		push_error("Race: bots pending but no bot command went through")
	if _pump_failures > PUMP_RETRIES:
		KitToast.show_on(screen.hud, R.BOTS_STUCK, &"danger", 8.0)
		return
	await get_tree().create_timer(0.5 * _pump_failures).timeout
	if is_inside_tree() and not screen.director.is_busy():
		advance()


func _show_watching() -> void:
	if screen.plan.is_open() or screen.resolve.current_mode != "":
		return
	screen.show_watching()


func _update_music() -> void:
	var music := get_node_or_null(^"/root/Music")
	if music == null:
		return
	var model: TrackModel = Session.track_model()
	var corners: Array = []
	for c in model.corners():
		corners.append(c.id)
	var ctx := MusicMood.context(screen.beats.vm, corners, model.space_count())
	if ctx != _music:
		_music = ctx
		music.call(&"set_context", ctx)


## The hot-seat cover was tapped: show the hand and the actions.
func reveal_hand() -> void:
	if cockpit_owner < 0:
		return
	_set_owner(cockpit_owner, false)
	advance()
