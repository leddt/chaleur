extends GutTest
## Command-line parsing for boot (session/launch_args.gd).

const LaunchArgs := preload("res://session/launch_args.gd")


func test_defaults_open_the_menu() -> void:
	var o := LaunchArgs.parse(PackedStringArray())
	assert_eq(o["mode"], "menu")
	assert_eq(o["bots"], 4)
	assert_eq(o["seed"], -1)
	assert_eq(o["garage"], "off")
	assert_false(o["fast"])
	assert_eq((o["errors"] as Array).size(), 0)


func test_demo_race_with_every_option() -> void:
	var o := LaunchArgs.parse(PackedStringArray([
		"--demo-race=42", "--bots=6", "--track=orsainville", "--laps=2", "--garage=draft",
		"--shots=/tmp/x", "--fast"]))
	assert_eq(o["mode"], "demo")
	assert_eq(o["seed"], 42)
	assert_eq(o["bots"], 6)
	assert_eq(o["track"], "orsainville")
	assert_eq(o["laps"], 2)
	assert_eq(o["garage"], "draft")
	assert_eq(o["shots_dir"], "/tmp/x")
	assert_true(o["fast"])
	assert_eq((o["errors"] as Array).size(), 0)


func test_scene_and_resume() -> void:
	assert_eq(LaunchArgs.parse(PackedStringArray(["--scene=results"]))["scene"], &"results")
	assert_eq(LaunchArgs.parse(PackedStringArray(["--scene=results"]))["mode"], "scene")
	assert_eq(LaunchArgs.parse(PackedStringArray(["--resume"]))["mode"], "resume")


func test_bad_values_are_reported_and_clamped() -> void:
	var o := LaunchArgs.parse(PackedStringArray(["--bots=99", "--garage=maybe", "--laps=x", "--what"]))
	assert_eq(o["bots"], 6)
	assert_eq(o["garage"], "off")
	assert_eq(o["laps"], 0)
	assert_eq((o["errors"] as Array).size(), 3)


func test_garage_options() -> void:
	assert_false(LaunchArgs.garage_options("off")["enabled"])
	assert_true(LaunchArgs.garage_options("draft")["enabled"])
	assert_false(LaunchArgs.garage_options("draft")["quick_start"])
	assert_true(LaunchArgs.garage_options("quick")["quick_start"])
