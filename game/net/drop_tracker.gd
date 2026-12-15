extends RefCounted
## Host (net_host.gd): remote seats whose player dropped mid-race and that no
## bot has taken over yet. Each one either counts down to an automatic
## takeover or is waited for (the host pressed "Attendre", or there is no
## automatic takeover); either way the host may still hand it to a bot.

## seat -> seconds left before the automatic takeover.
var _timers: Dictionary = {}
## seat -> true: waited for, no timer.
var _waiting: Dictionary = {}


## [param seat] dropped; [param timeout_s] <= 0: no automatic takeover.
func add(seat: int, timeout_s: float) -> void:
	if timeout_s > 0.0:
		_timers[seat] = timeout_s
	else:
		_waiting[seat] = true


## No automatic takeover for [param seat] any more (it stays dropped).
func wait(seat: int) -> void:
	if _timers.erase(seat):
		_waiting[seat] = true


func has(seat: int) -> bool:
	return _timers.has(seat) or _waiting.has(seat)


## The player is back, or a bot took over.
func forget(seat: int) -> void:
	_timers.erase(seat)
	_waiting.erase(seat)


func clear() -> void:
	_timers.clear()
	_waiting.clear()


## Counts down; returns the seats whose timer ran out (still listed until
## forget()).
func tick(delta: float) -> Array[int]:
	var due: Array[int] = []
	for seat: int in _timers.keys():
		_timers[seat] = float(_timers[seat]) - delta
		if float(_timers[seat]) <= 0.0:
			due.append(seat)
	return due


## Every dropped seat, sorted.
func seats() -> Array[int]:
	var out: Array[int] = []
	out.assign(_timers.keys())
	out.append_array(_waiting.keys())
	out.sort()
	return out
