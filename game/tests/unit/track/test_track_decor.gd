extends GutTest


func test_parse_item_and_type_fallback() -> void:
	var item := TrackDecor.parse_item({"type": "ROCK", "position": [3.5, -1.25], "seed": 7, "rotation": 0.5, "scale": 9})
	assert_eq(item.type, TrackDecor.ROCK)
	assert_eq(item.position, Vector2(3.5, -1.25))
	assert_eq(item.rng_seed, 7)
	assert_eq(item.rotation, 0.5)
	assert_eq(item.scale, TrackDecor.MAX_SCALE)
	assert_eq(TrackDecor.parse_item({"type": "bush", "position": [0, 0]}).type, TrackDecor.TREE)
	assert_null(TrackDecor.parse_item({"type": "tree"}), "position is required")
	assert_null(TrackDecor.parse_item(42))


func test_from_document_skips_invalid_entries() -> void:
	var items := TrackDecor.from_document({"decorations": [
		{"type": "tree", "position": [1, 2]}, "junk", {"type": "rock"},
	]})
	assert_eq(items.size(), 1)
	assert_eq(TrackDecor.from_document({}).size(), 0)


func test_bleachers_size_and_tiers() -> void:
	var item := TrackDecor.parse_item({"type": "bleachers", "position": [0, 0], "scale": 2.0})
	assert_eq(item.size, TrackDecor.BLEACHER_DEFAULT_SIZE)
	assert_eq(item.scale, 1.0, "bleachers ignore scale")
	assert_eq(TrackDecor.bleacher_tier_count(item.size), 3)
	var big := TrackDecor.clamp_bleacher_size(Vector2(1000, 100))
	assert_eq(big.x, TrackDecor.BLEACHER_MAX_WIDTH)
	assert_eq(TrackDecor.bleacher_tier_count(big), 14)
	assert_almost_eq(big.y, 14.0 * TrackDecor.BLEACHER_TIER_DEPTH, 0.001)


func test_shapes_are_seed_stable() -> void:
	var a := TrackDecor.parse_item({"type": "tree", "position": [0, 0], "seed": 99})
	var b := TrackDecor.parse_item({"type": "tree", "position": [5, 5], "seed": 99})
	var c := TrackDecor.parse_item({"type": "tree", "position": [0, 0], "seed": 100})
	assert_eq(TrackDecor.tree_shape(a).canopy_radius, TrackDecor.tree_shape(b).canopy_radius)
	assert_eq(TrackDecor.tree_shape(a).blobs.size(), TrackDecor.tree_shape(b).blobs.size())
	assert_ne(TrackDecor.tree_shape(a).highlight_angle, TrackDecor.tree_shape(c).highlight_angle)
	var rock := TrackDecor.rock_shape(a)
	assert_between(rock.radii.size(), 5, 8)
	var stands := TrackDecor.parse_item({"type": "bleachers", "position": [0, 0], "seed": 7})
	assert_gt(TrackDecor.bleacher_shape(stands).spectators.size(), 0)
	assert_eq(TrackDecor.bleacher_shape(stands).spectators.size(), TrackDecor.bleacher_shape(stands).spectators.size())


func test_shapes_match_v1_rng_sequence() -> void:
	# Values computed with v1 TrackDecor.params_for (seed 1234).
	var tree := TrackDecor.tree_shape(TrackDecor.parse_item({"type": "tree", "position": [0, 0], "seed": 1234}))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	assert_eq(tree.canopy_radius, rng.randf_range(14.0, 22.0))
	assert_eq(tree.blobs.size(), rng.randi_range(4, 6))


func test_item_xform() -> void:
	var item := TrackDecor.parse_item({"type": "tree", "position": [10, 20], "rotation": PI * 0.5, "scale": 2.0})
	var p := item.xform() * Vector2(1, 0)
	assert_almost_eq(p.x, 10.0, 0.001)
	assert_almost_eq(p.y, 22.0, 0.001)


func test_shipped_tracks_have_decorations() -> void:
	assert_eq(TrackLibrary.load("limoilou").decorations.size(), 55)
	assert_eq(TrackLibrary.load("orsainville").decorations.size(), 61)
