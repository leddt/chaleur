class_name KitFx
extends RefCounted
## Shared lookups of the Look / Sfx autoloads for widgets that must also run
## without them (tests, demos): one copy instead of a `_motion` / `_sfx` per file.


## [param seconds] scaled by the animation-speed setting (Look.motion), or
## unchanged when [param node] is outside the tree or Look is absent.
static func motion(node: Node, seconds: float) -> float:
	var look := node.get_node_or_null(^"/root/Look") if node != null and node.is_inside_tree() else null
	return float(look.call(&"motion", seconds)) if look != null else seconds


## Plays Sfx cue [param cue] when the Sfx autoload is there.
static func sfx(node: Node, cue: StringName) -> void:
	var player := node.get_node_or_null(^"/root/Sfx") if node != null and node.is_inside_tree() else null
	if player != null and player.has_method(&"play"):
		player.call(&"play", cue)


## Gives [param control] the keyboard focus at the end of the frame, if it
## can still take it then (visible, enabled, focusable).
static func focus_later(control: Control) -> void:
	if control != null:
		_focus_now.call_deferred(control)


static func _focus_now(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_visible_in_tree() or control.focus_mode == Control.FOCUS_NONE:
		return
	if control is BaseButton and (control as BaseButton).disabled:
		return
	control.grab_focus()
