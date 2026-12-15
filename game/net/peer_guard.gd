extends RefCounted
## Host-side peer guard (net_host.gd): hello deadlines, delayed kicks (a
## refused or kicked peer is ignored until dropped), and flood caps: the
## messages a client may send per second (above: dropped) and how often it
## may ask for a full SYNC (each costs a snapshot + zstd + a START-sized
## packet). Pure: the caller passes the clock (ms) and drops the peers.

## Messages per second above which a peer is dropped (a player sends a
## command every few seconds at most; tests driving bots over loopback
## send a few hundred).
const MAX_PER_SECOND := 500
## Minimum delay between two resyncs answered for the same peer.
const RESYNC_INTERVAL_MS := 2000

## peer -> seconds left to say hello.
var _greeting: Dictionary = {}
## peer -> seconds left before it is dropped (messages ignored meanwhile).
var _kicks: Dictionary = {}
## peer -> [window start ms, count].
var _windows: Dictionary = {}
## peer -> ms of the last resync answered.
var _resyncs: Dictionary = {}


## A new peer must say hello within [param timeout_s].
func greet(peer: int, timeout_s: float) -> void:
	_greeting[peer] = timeout_s


## The peer said a valid hello.
func greeted(peer: int) -> void:
	_greeting.erase(peer)


## Ignore [param peer] from now on and drop it after [param delay_s].
func kick_later(peer: int, delay_s: float) -> void:
	_greeting.erase(peer)
	_kicks[peer] = delay_s


func is_kicked(peer: int) -> bool:
	return _kicks.has(peer)


## Counts down; returns the peers to drop now (late hello, kick due).
func tick(delta: float) -> Array[int]:
	var due: Array[int] = []
	for table: Dictionary in [_greeting, _kicks]:
		for peer: int in table.keys():
			table[peer] = float(table[peer]) - delta
			if float(table[peer]) <= 0.0:
				table.erase(peer)
				due.append(peer)
	return due


## Counts a message of [param peer]; false when it floods (then ignored
## and dropped on the next tick).
func allow(peer: int, now_ms: int) -> bool:
	var w: Array = _windows.get(peer, [now_ms, 0])
	if now_ms - int(w[0]) >= 1000:
		w = [now_ms, 0]
	w[1] = int(w[1]) + 1
	_windows[peer] = w
	if int(w[1]) > MAX_PER_SECOND:
		kick_later(peer, 0.0)
		return false
	return true


## True when a resync of [param peer] may be answered now (and records it).
func allow_resync(peer: int, now_ms: int) -> bool:
	if _resyncs.has(peer) and now_ms - int(_resyncs[peer]) < RESYNC_INTERVAL_MS:
		return false
	_resyncs[peer] = now_ms
	return true


## The peer is gone.
func forget(peer: int) -> void:
	for table: Dictionary in [_greeting, _kicks, _windows, _resyncs]:
		table.erase(peer)
