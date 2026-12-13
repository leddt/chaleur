extends RefCounted
## Helpers for the Session tests: an isolated Session node (own save path).

const SessionScript := preload("res://session/session.gd")
const SaveStore := preload("res://session/save_store.gd")
const SAVE_PATH := "user://test_saves/session_test.json"
const TRACK := "limoilou"


## A fresh Session on the test save path ([param clear_save]: delete it first).
static func make_session(test: GutTest, clear_save: bool = true) -> SessionScript:
	var s: SessionScript = SessionScript.new()
	s.save_store = SaveStore.new(SAVE_PATH)
	if clear_save:
		s.save_store.delete()
	test.add_child_autofree(s)
	return s


static func bots(n: int) -> Array[SeatInfo]:
	var seats: Array[SeatInfo] = []
	for i in n:
		seats.append(SeatInfo.bot("Bot%d" % i, i, i % 3))
	return seats


## 2 humans (seats 0 and 2) + 2 bots (1 and 3).
static func hotseat() -> Array[SeatInfo]:
	var seats: Array[SeatInfo] = []
	seats.append(SeatInfo.human("Léa", 0))
	seats.append(SeatInfo.bot("Bot1", 1))
	seats.append(SeatInfo.human("Max", 2))
	seats.append(SeatInfo.bot("Bot3", 3, SeatInfo.AGGRESSIVE))
	return seats


static func config(laps: int = 1, seed_value: int = 11, garage: String = "off") -> RaceConfig:
	var c := RaceConfig.make([], laps, seed_value)
	if garage != "off":
		c.garage = {"enabled": true, "regular": true, "advanced": garage == "advanced", "quick_start": garage == "quick"}
	return c


## Plays every waiting local human with BotDriver (tests only: reads the engine).
static func play_humans(s: SessionScript) -> bool:
	var did := false
	for p in s.waiting_for_local_humans():
		var cmd := BotDriver.decide(s._backend.engine, p)
		var r := s.submit(p, cmd)
		if not r.ok:
			push_error("human stand-in refused: %s" % r.reason)
			return false
		did = true
	return did


## Drives humans + bots until finished or [param max_steps] actions.
static func drive(s: SessionScript, max_steps: int = 20000) -> int:
	var n := 0
	while s.is_active() and n < max_steps:
		if not s.pump() and not play_humans(s):
			break
		n += 1
	return n
