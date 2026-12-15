extends GutTest
## Adversarial review of the core rules engine (rules review wave). Each test
## asserts the rule-correct behaviour of a confirmed defect.

const F := preload("res://tests/support/core_fixture.gd")

## Any seed other than RaceConfig's default (1), so a stripped seed cannot
## accidentally match.
const SECRET_SEED := 424242


## DESIGN §3.7: a viewer snapshot never exposes "any deck order, RNG state".
## The race is deterministic from `config.seed`, so a viewer snapshot that
## carries the seed lets that viewer rebuild the race and read every hand and
## deck. Rebuilding from what a viewer receives must not reproduce another
## player's hidden hand.
func test_viewer_snapshot_does_not_leak_the_rng_seed() -> void:
	var names: Array[String] = ["A", "B", "C"]
	var e := RaceEngine.create(RaceConfig.make(names, 1, SECRET_SEED), F.track())
	var snap := e.snapshot(0)
	var rebuilt := RaceEngine.create(
		RaceConfig.from_dict(snap["config"]), RaceTrack.from_dict(snap["track"])
	)
	assert_ne(
		rebuilt.state.player(1).hand, e.state.player(1).hand,
		"viewer 0 rebuilt player 1's secret hand from its own snapshot"
	)
	assert_ne(
		rebuilt.state.player(1).deck, e.state.player(1).deck,
		"viewer 0 rebuilt player 1's deck order from its own snapshot"
	)
