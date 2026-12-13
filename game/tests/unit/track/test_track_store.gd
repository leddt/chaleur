extends GutTest

## TrackLibrary write API on scratch folders (never the real user tracks).

const SCRATCH_USER := "user://test_tracks_store"
const SCRATCH_BUILTIN := "user://test_tracks_builtin"


func before_each() -> void:
	_wipe(SCRATCH_USER)
	_wipe(SCRATCH_BUILTIN)
	TrackLibrary.user_dir = SCRATCH_USER
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.clear_cache()


func after_each() -> void:
	_wipe(SCRATCH_USER)
	_wipe(SCRATCH_BUILTIN)
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.builtin_dir = TrackLibrary.BUILTIN_DIR
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.clear_cache()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute("%s/%s" % [dir, f])
	DirAccess.remove_absolute(dir)


func _oval() -> Dictionary:
	return TrackDocument.create_default().to_dict()


func test_save_user_slugs_the_name_and_lists_after_builtins() -> void:
	var id := TrackLibrary.save_user(_oval(), "  Côte-Nord, l'été !  ")
	assert_eq(id, "user:cote_nord_l_ete")
	assert_eq(TrackLibrary.last_error, "")
	assert_true(FileAccess.file_exists(SCRATCH_USER + "/cote_nord_l_ete.json"))
	var all := TrackLibrary.list()
	assert_eq(all.size(), 3)
	assert_true(all[0].is_builtin and all[1].is_builtin)
	assert_false(all[2].is_builtin)
	assert_eq(all[2].id, id)
	assert_eq(all[2].name, "Côte-Nord, l'été !")
	assert_eq(TrackLibrary.list_user().size(), 1)
	assert_eq(TrackLibrary.list_builtin().size(), 2)


func test_groups_are_sorted_by_name() -> void:
	TrackLibrary.save_user(_oval(), "Zèbre")
	TrackLibrary.save_user(_oval(), "abc")
	TrackLibrary.save_user(_oval(), "Mid")
	var names: Array = TrackLibrary.list_user().map(func(t: TrackInfo) -> String: return t.name)
	assert_eq(names, ["abc", "Mid", "Zèbre"])


func test_never_overwrites_another_track() -> void:
	var a := TrackLibrary.save_user(_oval(), "Piste")
	assert_eq(TrackLibrary.save_user(_oval(), "Piste"), "", "same name refused")
	assert_eq(TrackLibrary.last_error, "name_taken")
	assert_eq(TrackLibrary.save_user(_oval(), "limoilou"), "", "built-in names are taken too")
	var b := TrackLibrary.save_user(_oval(), "Piste!")
	assert_ne(b, a, "same slug, other file")
	assert_eq(b, "user:piste_2")


func test_overwrite_with_existing_id_keeps_the_id() -> void:
	var id := TrackLibrary.save_user(_oval(), "Avant")
	var model := TrackLibrary.load(id)
	var doc := TrackDocument.parse(model.document)
	doc.default_laps = 4
	assert_eq(TrackLibrary.save_user(doc.to_dict(), "Après", id), id)
	var again := TrackLibrary.load(id)
	assert_ne(again, model, "cache invalidated on save")
	assert_eq(again.name, "Après")
	assert_eq(again.default_laps, 4)
	assert_eq(TrackLibrary.save_user(doc.to_dict(), "Après", id), id, "own name is not 'taken'")


func test_bad_names_and_documents() -> void:
	assert_eq(TrackLibrary.save_user(_oval(), "   "), "")
	assert_eq(TrackLibrary.last_error, "name_empty")
	assert_eq(TrackLibrary.save_user(_oval(), "x".repeat(TrackLibrary.MAX_NAME_LENGTH + 1)), "")
	assert_eq(TrackLibrary.last_error, "name_too_long")
	assert_eq(TrackLibrary.save_user({"version": 1}, "Vide"), "")
	assert_eq(TrackLibrary.last_error, "invalid_document")
	assert_eq(TrackLibrary.slugify("!!!"), "piste")


func test_duplicate_builtin_gives_a_user_copy() -> void:
	var name := TrackLibrary.unique_name("Limoilou")
	assert_eq(name, "Limoilou (copie)")
	var id := TrackLibrary.duplicate_track("limoilou", name)
	assert_true(TrackLibrary.is_user_id(id))
	var copy := TrackLibrary.load(id)
	assert_eq(copy.space_count(), TrackLibrary.load("limoilou").space_count())
	assert_eq(TrackLibrary.unique_name("Limoilou"), "Limoilou (copie 2)")
	assert_true(TrackLibrary.info(id).playable)


func test_rename_and_delete() -> void:
	var id := TrackLibrary.save_user(_oval(), "Un")
	assert_true(TrackLibrary.rename(id, "Deux"))
	assert_eq(TrackLibrary.info(id).name, "Deux")
	assert_false(TrackLibrary.rename("limoilou", "Autre"))
	assert_eq(TrackLibrary.last_error, "builtin_readonly")
	assert_false(TrackLibrary.delete_user("limoilou"))
	assert_eq(TrackLibrary.last_error, "builtin_readonly")
	assert_true(TrackLibrary.delete_user(id))
	assert_null(TrackLibrary.load(id))
	assert_false(TrackLibrary.delete_user(id))
	assert_eq(TrackLibrary.last_error, "not_found")


func test_builtin_writes_need_the_source_tree() -> void:
	TrackLibrary.builtin_dir = SCRATCH_BUILTIN
	TrackLibrary.builtin_writable_override = false
	var doc := _oval()
	doc["name"] = "Usine"
	assert_eq(TrackLibrary.save_builtin(doc, "usine"), "")
	assert_eq(TrackLibrary.last_error, "builtin_readonly")
	TrackLibrary.builtin_writable_override = true
	assert_eq(TrackLibrary.save_builtin(doc, "Usine"), "usine")
	assert_true(TrackLibrary.info("usine").is_builtin)


func test_can_write_builtin_only_from_sources() -> void:
	assert_eq(TrackLibrary.can_write_builtin(), OS.has_feature("editor"))


func test_ids_never_reach_outside_the_folders() -> void:
	assert_false(TrackLibrary.is_valid_id("../secret"))
	assert_false(TrackLibrary.is_valid_id("user:../../x"))
	assert_false(TrackLibrary.is_valid_id("user:"))
	assert_null(TrackLibrary.load("user:../x"))
	assert_true(TrackLibrary.is_valid_id("user:ma_piste-2"))
