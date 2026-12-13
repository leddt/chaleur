extends RefCounted
## Mock matches for screens opened standalone (`--scene=<route>`, screenshot
## driver, tests): a fresh Garage draft, or a finished all-bot race.

const TRACK := "limoilou"


## A 4-seat Garage draft (Léa on this device + 3 computers) unless the
## Session already shows a garage phase. False if it could not start.
## [param persist] true only for the screenshot driver's own save store (a
## mock match never writes over the player's save otherwise).
static func ensure_draft(seed_value: int = 4242, persist: bool = false) -> bool:
	if Session.has_match() and Session.entry_route() == &"garage":
		return true
	Session.end_match()
	var seats: Array[SeatInfo] = [
		SeatInfo.human(Txt.UI.default_name(0), 0),
		SeatInfo.bot(Txt.UI.default_name(1), 1, SeatInfo.AGGRESSIVE),
		SeatInfo.bot(Txt.UI.default_name(2), 2, SeatInfo.BALANCED),
		SeatInfo.bot(Txt.UI.default_name(3), 3, SeatInfo.PRUDENT),
	]
	var config := RaceConfig.make([], 0, seed_value)
	config.garage = {"enabled": true, "regular": true, "advanced": true, "quick_start": false}
	# Throwaway match: seat 0 is human, but it must not replace the player's save.
	return Session.start_local(config, TRACK, seats, persist)


## A finished race of [param cars] computers, run headless (no save written).
static func ensure_finished(cars: int = 5, seed_value: int = 77, laps: int = 1) -> bool:
	if Session.is_finished():
		return true
	Session.end_match()
	var seats: Array[SeatInfo] = []
	var levels := [SeatInfo.BALANCED, SeatInfo.AGGRESSIVE, SeatInfo.PRUDENT]
	for i in cars:
		seats.append(SeatInfo.bot(Txt.UI.default_name(i), i, levels[i % levels.size()]))
	var config := RaceConfig.make([], laps, seed_value)
	var was := Session.auto_pump
	Session.auto_pump = true
	var ok := Session.start_local(config, TRACK, seats, false)
	Session.auto_pump = was
	if ok and not Session.is_finished():
		Session.run_bots()
	return ok and Session.is_finished()
