extends RefCounted
## Parses the debug/QA command-line user args (after `--`), see README
## "Command line". Pure: [method parse] takes the argument list.
##
## Result keys: `mode` ("menu" | "demo" | "scene" | "resume" | "scenario" |
## "scenario_list"), `scenarios` (Array[String], `--scenario=a,b`), `hold`
## (bool: stay open after the shots), `hints` (bool: scenario keeps the first-time hints), `seed` (int, -1 =
## random), `bots` (1..6), `track` (String, "" = default), `laps` (0 = track
## default), `garage` ("off" | "draft" | "quick"), `shots_dir` (String),
## `fast` (bool), `demo_humans` (int, scripted human seats in a demo), `scene` (StringName route), `errors` (Array[String]).

const DEFAULT_BOTS := 4
const GARAGE_MODES: Array[String] = ["off", "draft", "quick"]


static func parse(args: PackedStringArray) -> Dictionary:
	var out := {
		"mode": "menu", "seed": -1, "bots": DEFAULT_BOTS, "track": "", "laps": 0,
		"garage": "off", "shots_dir": "", "fast": false, "demo_humans": 0, "scene": &"",
		"scenarios": [] as Array[String], "hold": false, "hints": false, "errors": [] as Array[String],
	}
	var errors: Array[String] = out["errors"]
	for arg in args:
		var key := arg.get_slice("=", 0)
		var has_value := arg.contains("=")
		var value := arg.substr(key.length() + 1) if has_value else ""
		match key:
			"--demo-race":
				out["mode"] = "demo"
				if has_value:
					out["seed"] = _int(value, -1, errors, arg)
			"--bots":
				out["bots"] = clampi(_int(value, DEFAULT_BOTS, errors, arg), 1, RaceConfig.MAX_PLAYERS)
			"--track":
				out["track"] = value
			"--laps":
				out["laps"] = clampi(_int(value, 0, errors, arg), 0, 9)
			"--garage":
				if value in GARAGE_MODES:
					out["garage"] = value
				else:
					errors.append("bad value: " + arg)
			"--shots":
				out["shots_dir"] = value
			"--fast":
				out["fast"] = true
			"--demo-humans":
				out["demo_humans"] = clampi(_int(value, 0, errors, arg), 0, RaceConfig.MAX_PLAYERS)
			"--scene":
				out["mode"] = "scene"
				out["scene"] = StringName(value)
			"--resume":
				out["mode"] = "resume"
			"--scenario":
				out["mode"] = "scenario"
				var names: Array[String] = out["scenarios"]
				for n in value.split(",", false):
					names.append(n.strip_edges())
				if names.is_empty():
					errors.append("bad value: " + arg)
			"--scenario-list":
				out["mode"] = "scenario_list"
			"--hold":
				out["hold"] = true
			"--hints":
				out["hints"] = true
			_:
				errors.append("unknown argument: " + arg)
	return out


## Garage options for RaceConfig.garage from a `garage` mode string.
static func garage_options(mode: String) -> Dictionary:
	return {
		"enabled": mode != "off", "regular": true, "advanced": false, "quick_start": mode == "quick",
	}


static func _int(value: String, fallback: int, errors: Array[String], arg: String) -> int:
	if value.is_valid_int():
		return value.to_int()
	errors.append("bad value: " + arg)
	return fallback
