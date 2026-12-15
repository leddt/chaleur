extends RefCounted
## The player's online identity (name, colour) on the lobby screen
## (lobby.gd): taken from the entry fields before hosting / joining, or
## edited in the room's driver table. Remembered in Settings.online_identity
## once it is ours: at once on the host (its own seats), from the lobby view
## on a client (the host may refuse a name or colour: Net.identity_refused).


## Entry fields → Net before hosting / joining. False (and the error shown)
## when the name is empty.
static func apply_entry(entry: Node) -> bool:
	var player_name: String = entry.player_name()
	if player_name == "":
		entry.show_error(Txt.Net.error("name_empty"))
		entry.name_edit.grab_focus()
		return false
	_remember(player_name, int(entry.color_index))
	return true


## Own seat edited in the room. "" or a Net error key (client:
## Net.set_identity; kept by confirm once the host's view has it).
static func change(entry: Node, player_name: String, color: int) -> String:
	if Net.is_client():
		return Net.set_identity(player_name, color)
	entry.setup(player_name, color, entry.server_edit.text)
	_remember(player_name, color)
	return ""


## Client: the host's lobby view shows the identity we sent: Net,
## Settings and the entry fields (for the next visit) keep it.
static func confirm(entry: Node, player_name: String, color: int) -> void:
	entry.setup(player_name, color, entry.server_edit.text)
	_remember(player_name, color)


static func _remember(player_name: String, color: int) -> void:
	Net.player_name = player_name
	Net.color_index = color
	Settings.online_identity = {"name": player_name, "color": color}
