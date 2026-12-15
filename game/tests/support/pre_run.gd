extends GutHookScript
## GUT pre-run hook: keeps the suite off the player's real track summary cache.


func run() -> void:
	preload("res://track/track_index.gd").path = "user://test_track_index.cfg"
