extends RefCounted
## Per-viewer event filtering. Events carrying `"private_to": p` lose their
## private keys for every other viewer (the `count` field stays).

const OMNISCIENT := -1
## Keys stripped from private events for other viewers.
const PRIVATE_KEYS: Array[String] = ["cards"]


static func redact(events: Array[Dictionary], viewer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in events:
		out.append(redact_event(ev, viewer))
	return out


static func redact_event(ev: Dictionary, viewer: int) -> Dictionary:
	if viewer == OMNISCIENT or not ev.has("private_to") or int(ev["private_to"]) == viewer:
		return ev.duplicate(true)
	var copy := ev.duplicate(true)
	for key in PRIVATE_KEYS:
		copy.erase(key)
	return copy
