extends GutTest

## Txt.Tracks covers every track key in French (no key or placeholder leaks).

const DETAIL := {"max": 40, "min": 12, "spaces": 9, "corner": 2, "next": 3, "limit": 9, "space": 4, "other": 30}


func test_every_validator_issue_has_a_sentence() -> void:
	for key in TrackValidator.KEYS:
		var text := Txt.Tracks.issue(TrackValidator.issue(key, TrackValidator.ERROR, DETAIL))
		assert_ne(text, "", key)
		assert_false("{" in text, "%s: %s" % [key, text])
		assert_false(key in text, key)


func test_every_error_key_has_a_sentence() -> void:
	for key in ["name_empty", "name_too_long", "name_taken", "invalid_document", "write_failed",
			"not_found", "builtin_readonly", "doc_invalid", "doc_too_large", "track", "track_missing",
			"track_unplayable"]:
		assert_true(Txt.Tracks.has_error(key), key)
		assert_false(key in Txt.Tracks.error(key), key)


func test_kinds_are_labelled() -> void:
	assert_ne(Txt.Tracks.kind_badge(true), Txt.Tracks.kind_badge(false))
	assert_ne(Txt.Tracks.group_title(true), Txt.Tracks.group_title(false))
	assert_eq(Txt.Tracks.severity({"severity": "error"}), Txt.Tracks.SEVERITY_ERROR)
	assert_eq(Txt.Tracks.severity({"severity": "warning"}), Txt.Tracks.SEVERITY_WARNING)
