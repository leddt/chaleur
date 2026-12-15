extends RefCounted
## Quick-start Garage: the upgrades were dealt without a draft, so the first
## plan of each local human opens with « Tes améliorations » (title and full
## rules of each dealt card), once per player and race.

const R := preload("res://ui/text/txt_race.gd")

var _shown: Dictionary = {} ## player -> true
var _modal: KitModal


## Shows [param p]'s dealt upgrades if this is a quick-start race not yet
## introduced to them (does not wait for the player to dismiss it).
func maybe_show(host: Node, p: int, player_name: String) -> void:
	if _shown.has(p):
		return
	var g: Variant = Session.public_snapshot().get("garage")
	if not (g is Dictionary) or not bool((g as Dictionary).get("quick_start", false)):
		return
	var drafted: Array = (g as Dictionary).get("drafted", [])
	if p >= drafted.size() or not (drafted[p] is Array) or (drafted[p] as Array).is_empty():
		return
	_shown[p] = true
	var lines: PackedStringArray = []
	for c: Variant in drafted[p]:
		if c is Dictionary:
			lines.append(R.upgrade_line(Txt.card_title(str((c as Dictionary).get("def", ""))), Txt.card_rules(c)))
	# Inside the race screen: the dialog leaves with it.
	_modal = KitModal.inform_in(host, R.upgrades_title(player_name), "\n\n".join(lines), R.HINT_OK)


## Closes the intro if still open (the race screen leaves).
func close() -> void:
	if is_instance_valid(_modal):
		_modal.close()
	_modal = null
