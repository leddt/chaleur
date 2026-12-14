extends "res://ui/screens/race_cockpit_flow.gd"
## Race screen flow (DESIGN §5.2 + session/README.md pacing contract): after
## the director drains, apply the snapshot, then pump bots (short readable
## delay), ask the waiting local human (plan / handoff / checklist), or end
## the race. Who the cockpit shows and the hot-seat hand cover: the base,
## race_cockpit_flow.gd.

signal input_opened(kind: String, player: int)

const HandoffScreen := preload("res://presentation/race/handoff_screen.gd")
const MusicMood := preload("res://presentation/race/music_mood.gd")
const UpgradesIntro := preload("res://presentation/race/upgrades_intro.gd")
const ScreenMusic := preload("res://ui/screens/common/screen_music.gd")
const BOT_DELAY := 0.35
const END_DELAY := 1.0
const PUMP_RETRIES := 4

var held := false
var planner := -1 ## human whose plan is open (after the handoff)
var planned_cards: Dictionary = {} ## p -> Array[String] submitted this round
var _prefer := -1
var _handoff: Control
var _ending := false
## Music context from the on-screen state (fed by the screen's beat / busy signals).
var mood := MusicMood.new()
var _pump_failures := 0
var _intro := UpgradesIntro.new()


func _init() -> void:
	mood.name = "MusicMood"
	add_child(mood)


## Called when the director has played everything.
func advance() -> void:
	if held or _ending or screen.director.is_busy() or not Session.has_match():
		return
	screen.sync_from_snapshot()
	mood.refresh()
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


func _exit_tree() -> void:
	_intro.close()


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
		_hide_hand()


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
	if not screen.demo.enabled:
		_intro.maybe_show(screen, next, screen.name_of(next))
	screen.hud.hints.offer("plan")
	input_opened.emit("plan", next)


func _ask_resolve(p: int) -> void:
	var hs := humans()
	_human_asked()
	if screen.resolve.is_showing(p) and hand_visible() and cockpit_owner == p:
		return  # same decision still open: keep the selection
	if hs.size() >= 2 and (cockpit_owner != p or screen.hud.cockpit.is_covered()):
		_set_owner(p, true)
		_show_reveal_prompt(p)
		input_opened.emit("cover", p)
		return
	_set_owner(p, false)
	var mode: String = screen.resolve.open(p, screen.color_of(p), int(screen.beats.vm.player(p).get("gear", 0)))
	if mode == "":
		_show_watching()
		return
	_focus_primary()
	input_opened.emit(mode, p)


## Hot-seat: [param p] must act but their hand is covered. Say so in the
## action panel, with a primary button (Entrée) that shows the hand.
## Called by the plan controller once a human's plan is in.
func on_planned(p: int, cards: Array[String]) -> void:
	planned_cards[p] = cards
	if humans().size() >= 2:
		planner = -1
		screen.hud.cockpit.set_cover(R.HAND_HIDDEN, false)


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
	screen.hud.cockpit.set_cover(R.HAND_HIDDEN, false)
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


## Plays the track's song in the context the race is in (once the view model is loaded).
func start_music() -> void:
	mood.setup(screen.beats.vm, get_node_or_null(^"/root/Music"))
	mood.start(ScreenMusic.race_song())


## The hot-seat cover was tapped: show the hand and the actions.
