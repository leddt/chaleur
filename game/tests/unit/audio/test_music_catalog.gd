extends GutTest
## Song per track: built-ins, stable defaults, unknown / malformed ids,
## TrackValidator warning, TrackDocGuard caps, TrackInfo.

const Fixtures := preload("res://tests/unit/track/track_fixtures.gd")
const MatchTrack := preload("res://session/match_track.gd")


func test_builtin_tracks_play_their_song() -> void:
	assert_eq(TrackLibrary.load("limoilou").document.get("music"), "reel_du_pilote")
	assert_eq(MusicCatalog.for_track("limoilou", TrackLibrary.load("limoilou").document), &"reel_du_pilote")
	assert_eq(MusicCatalog.for_track("orsainville", TrackLibrary.load("orsainville").document), &"grille_de_depart")
	assert_eq(TrackLibrary.info("limoilou").music, &"reel_du_pilote")


func test_missing_key_gets_a_stable_default_from_the_id() -> void:
	var a := MusicCatalog.for_track("user:ma_piste", {})
	assert_has(MusicCatalog.DEFAULT_POOL, a)
	assert_eq(MusicCatalog.for_track("user:ma_piste", {}), a, "same id, same song")
	assert_eq(MusicCatalog.default_for_track("user:ma_piste"), a)
	var seen := {}
	for i in 30:
		seen[MusicCatalog.default_for_track("user:piste_%d" % i)] = true
	assert_eq(seen.size(), MusicCatalog.DEFAULT_POOL.size(), "ids spread over the whole pool")


func test_unknown_song_falls_back_to_the_default_with_a_warning() -> void:
	var doc := Fixtures.sample_document()
	doc["music"] = "chanson_retiree"
	assert_eq(MusicCatalog.for_track("user:x", doc), MusicCatalog.default_for_track("user:x"))
	var issues := TrackValidator.check(doc)
	var found := issues.filter(func(i: Dictionary) -> bool: return i["key"] == "music_unknown")
	assert_eq(found.size(), 1)
	assert_eq(found[0]["severity"], TrackValidator.WARNING)
	assert_ne(Txt.Tracks.issue(found[0]), "")
	doc["music"] = "paddock_74"
	assert_true(TrackValidator.check(doc).filter(func(i: Dictionary) -> bool: return i["key"] == "music_unknown").is_empty())


func test_document_round_trips_music_and_drops_malformed_ids() -> void:
	var doc := Fixtures.sample_document()
	assert_false(TrackDocument.parse(doc).to_dict().has("music"), "absent stays absent")
	doc["music"] = "grille_de_depart"
	assert_eq(TrackDocument.parse(doc).to_dict()["music"], "grille_de_depart")
	doc["music"] = "../Etc Passwd"
	assert_false(TrackDocument.parse(doc).to_dict().has("music"), "malformed id dropped")


func test_guard_caps_the_music_key() -> void:
	var doc := Fixtures.sample_document()
	doc["music"] = "paddock_74"
	assert_eq(TrackDocGuard.check(doc), "")
	doc["music"] = "inconnue_mais_bien_formee"
	assert_eq(TrackDocGuard.check(doc), "", "unknown but well formed: the client plays its default")
	for bad: Variant in ["x".repeat(41), "Majuscule", "a-b", "", 12, ["paddock_74"]]:
		doc["music"] = bad
		assert_eq(TrackDocGuard.check(doc), "doc_invalid", "refused: %s" % str(bad))


func test_client_track_from_host_document_plays_the_host_song() -> void:
	var doc := TrackLibrary.load("limoilou").document.duplicate(true)
	doc["music"] = "paddock_74"
	var model := MatchTrack.for_client("user:piste_hote", doc)
	assert_not_null(model)
	assert_eq(MusicCatalog.for_track("user:piste_hote", model.document), &"paddock_74")
	var builtin := MatchTrack.for_client("orsainville", null)
	assert_eq(MusicCatalog.for_track("orsainville", builtin.document), &"grille_de_depart")


func test_duplicating_a_track_without_music_key_keeps_its_song() -> void:
	var doc := Fixtures.sample_document()
	doc.erase("music")
	var source := TrackLibrary.save_user(doc, TrackLibrary.unique_name("Sans musique"))
	assert_ne(source, "", TrackLibrary.last_error)
	assert_false(TrackLibrary.read_document(source).has("music"), "an older track: no key")
	var heard := MusicCatalog.for_track(source, TrackLibrary.read_document(source))
	var copy := TrackLibrary.duplicate_track(source, TrackLibrary.unique_name("Sans musique"))
	assert_ne(copy, "", TrackLibrary.last_error)
	assert_eq(str(TrackLibrary.read_document(copy).get("music", "")), String(heard), "« Dupliquer » pins the song")
	assert_eq(MusicCatalog.for_track(copy, TrackLibrary.read_document(copy)), heard)
	TrackLibrary.delete_user(copy)
	TrackLibrary.delete_user(source)
