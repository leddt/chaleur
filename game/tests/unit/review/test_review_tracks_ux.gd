extends GutTest
## UX playtest findings (review): expected to FAIL until fixed.
## Player tracks live in a scratch folder, wiped before and after each test.

const SCRATCH := "user://review_ux_tracks"


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.clear_cache()


func after_each() -> void:
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.clear_cache()
	_wipe()


## French names starting with an accented capital (É, Î, Ô…) must sort with
## their base letter, not after Z: « Épingle » belongs between « Charlesbourg »
## and « Vanier » in every picker.
func test_user_tracks_sort_ignoring_accents() -> void:
	for n in ["Vanier", "Épingle à cheveux", "Charlesbourg", "Île d'Orléans"]:
		assert_ne(TrackLibrary.save_user(TrackDocument.create_default(n).to_dict(), n), "")
	var names: Array[String] = []
	for info in TrackLibrary.list_user():
		names.append(info.name)
	assert_eq(names, ["Charlesbourg", "Épingle à cheveux", "Île d'Orléans", "Vanier"] as Array[String])


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(SCRATCH):
		return
	for f in DirAccess.get_files_at(SCRATCH):
		DirAccess.remove_absolute(SCRATCH.path_join(f))
	DirAccess.remove_absolute(SCRATCH)
