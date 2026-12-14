extends "res://trailer/shots/_race_kit.gd"
## S18 « Tout se joue maintenant. » (storyboard bars 35-36): Orsainville,
## 6 cars packed within 5 spaces (round 3). Plans are revealed and the pack
## moves car after car at a fast pace (turn banners skipped, moves at
## « Rapide » speed). Board only, no banners; the camera travels along the
## pack from the last car to the front. Hard cut at the end (bar 37).

const SEED := 2
const LAST_PLAN := 52

var _rear_at := 0.0
var _lead_at := 0.0
var _t0 := -1.0


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# Command 52 = Noah's plan, the last one of round 3: the 6 turns follow.
	await open_scenario(moment("orsainville", SEED, 1, 1, 6, LAST_PLAN))
	hold_before("move")
	autopilot(true, 0.2)  # Léa's own steps go by quickly
	board_only()
	show_hud(false)  # also the turn banners
	await play_live()
	await held_at()
	_rear_at = 999.0
	_lead_at = -999.0
	for p in Session.seats.size():
		_rear_at = minf(_rear_at, shown_progress(p))
		_lead_at = maxf(_lead_at, shown_progress(p))
	cam_lock(true)
	cam().move(_along(), cam().fit_zoom() * 3.0, 0.0)


func timeline() -> void:
	_t0 = now()
	cam().move(_along, cam().fit_zoom() * 2.6, duration, true, Tween.TRANS_LINEAR)
	await at(0.2)
	# Quick turns (no turn banner: they are hidden anyway), moves readable.
	pace_by_beat({"move": 1.8, "turn_started": 0.0}, 6.0)
	cue()


## The travelling: along the track (not across the grass), from the last
## car to a little past the leader.
func _along() -> Vector2:
	var u := clampf((now() - _t0) / duration, 0.0, 1.0) if _t0 >= 0.0 else 0.0
	u = u * u * (3.0 - 2.0 * u)
	return track_point(lerpf(_rear_at - 0.5, _lead_at + 3.0, u))
