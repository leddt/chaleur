# Track module (`game/track/`)

Pure data + geometry for the race tracks (`game/assets/tracks/*.json`, v1 format, see
`docs/audit/architecture.md` §4.1). No Nodes, no dependency on presentation. The only
outward dependency is `core/` `RaceTrack`/`CornerDef`, produced by `to_race_track`.

| File | Role |
|---|---|
| `track_library.gd` `TrackLibrary` | Read side: `list(playable_only := false)`, `list_builtin()`, `list_user()` (`TrackInfo`, built-ins first then player tracks, each sorted by name with accents folded: « Épingle » sorts with E, `sort_key(name)`), `info(id)` (served from the persistent summary index when the file's content is known: no model built), `load(id) -> TrackModel` (cached, reloaded when the file's mtime changes), `from_document(dict, id)` (trusted), `from_remote(variant, id)` (untrusted: `TrackDocGuard` first), `read_document(id)` (raw JSON for the editor), `invalidate(id)`, `clear_cache()`, `is_user_id` / `is_builtin_id` / `is_valid_id`, `path_for(id)`. Write side (below). Inside the class, call it as `TrackLibrary.load` (a bare `load` is Godot's). |
| `track_store.gd` | Implementation of the write API (use it through `TrackLibrary`). Atomic writes: `<file>.tmp`, checked, then renamed over the file. |
| `track_index.gd` | Persistent summary cache (`user://track_index.cfg`, ConfigFile keyed by the file's MD5, `VERSION` bumped when validation changes): listing 50 tracks does not rebuild and validate 50 models at each launch. Internal to `TrackLibrary`. |
| `track_info.gd` `TrackInfo` | Picker summary: `id`, `name`, `is_builtin`, `path`, `modified` (unix s), `revision` (new on every rebuilt summary: cache key of thumbnails), `default_laps`, `space_count`, `corner_count`, `playable`, `issues`. |
| `track_validator.gd` `TrackValidator` | Playability checks → `[{key, severity: "error"/"warning", detail}]`; text `Txt.Tracks.issue(issue)`. |
| `track_doc_guard.gd` `TrackDocGuard` | `check(variant) -> ""/"doc_invalid"/"doc_too_large"/"doc_too_heavy"` for documents received from the network; `scenery_error(items)` (drawing budget). The same limits are validator errors. |
| `track_model.gd` `TrackModel` | A loaded track. Rules: `to_race_track(laps)`. Geometry (play indices): `space_count()`, `corners()` (`TrackCorner`: `id`, `number`, `limit`, `badge_position`), `corner(id)`, `space_center(space)`, `pose(progress: float, spot: float) -> Transform2D` (continuous; negative progress = start grid; x axis = driving direction), `corner_line(id)` / `start_line()` (`TrackLine` `a` (inside edge), `b`, `forward`), `bounds()`. Style: `style` (`TrackStyle`), `ground_theme`, `decorations`, `document` (normalized `TrackDocument.to_dict()`, what is sent online / embedded in saves). Painter helpers use geometric indices (`segmentation`, `start_geom`, `geom_*`). |
| `track_document.gd` `TrackDocument` | The one JSON parser (geometric indices) and writer: `parse(dict)`, `to_dict()` (v1 layout, exact round trip of the shipped files, unknown keys kept), `create_default(name)` (v1 default oval). Fields are plain vars: the editor mutates them and calls `to_dict()`. |
| `track_spline.gd`, `track_segmenter.gd`, `track_segmentation.gd` | v1 spline + segmentation, numerically unchanged (golden tests pin every frontier and car pose against v1 output). |
| `track_geometry.gd` `TrackGeometry` | Fixed constants (road half width 28, spot inset 0.45, outer spot pulled back 4, bake intervals…). |
| `track_style.gd`, `track_ground.gd`, `track_decor.gd` | `colors` block, `ground_theme` presets, seeded decoration shapes (same RNG sequence as v1). |

## Built-in vs player tracks

| | Built-in | Player |
|---|---|---|
| Folder | `res://assets/tracks` (shipped) | `user://tracks` |
| Id | file basename (`limoilou`) | `user:` + basename (`user:ma_piste`) |
| Players can | race, duplicate | race, edit, rename, delete |
| Online | referenced by id (every install has it); the document travels too when the host runs from the sources (`can_write_builtin()`: it may have been edited in place) | the document travels (lobby view, START / SYNC) |
| Save | referenced by id (document embedded in developer builds) | the document is embedded in the save; resume uses it, never a newer file |

Ids are `[a-z0-9_-]` basenames (`is_valid_id`): an id never becomes a path
outside the two folders. Pickers show both groups (`Txt.Tracks.group_title`,
`kind_badge`); race pickers use `list(true)` (playable only).

## Music key

A document may carry `"music": "<song id>"` (`[a-z0-9_]`, ≤ 40 chars,
`MusicCatalog.is_valid_id`): the song its races play (`game/audio/README.md`
"Songs"). Built-ins: `limoilou` → `reel_du_pilote`, `orsainville` →
`grille_de_depart`; tracks made in the editor start with `paddock_74`, copies
pin their source's song (editor copies, « Dupliquer » in « Circuits » and a save
that has to give a track a new id all write the song the source played, since a
new id would hash to another default). The key is optional: `TrackDocument.music` is `""`
when absent (older player tracks; `to_dict` then writes nothing, so v1 files
still round-trip exactly) and a malformed value is dropped on parse. Missing or
unknown to this build → `MusicCatalog.default_for_track(id)` (stable hash of the
id, same on every install). `TrackValidator` warns `music_unknown` (never an
error); `TrackDocGuard` refuses a non-string or malformed value (`doc_invalid`);
`TrackInfo.music` is the song to show (« Musique : <titre> » in « Circuits »).
`track/` reads `MusicCatalog` (pure constants in `game/audio/`) for the id list.

## Writing (editor)

All writes return `""` / `false` on failure with a key in
`TrackLibrary.last_error` (`Txt.Tracks.error(key)`), and invalidate the cache.

```gdscript
var doc := TrackDocument.create_default(Txt.Tracks.NEW_TRACK_NAME)
var id := TrackLibrary.save_user(doc.to_dict(), "Ma piste")          # "user:ma_piste"
id = TrackLibrary.save_user(edited.to_dict(), "Ma piste", id)       # overwrite, same id
var copy := TrackLibrary.duplicate_track("limoilou", TrackLibrary.unique_name("Limoilou", Txt.Tracks.COPY_SUFFIX))
TrackLibrary.rename(copy, "Limoilou de nuit")
TrackLibrary.delete_user(copy)                                      # built-ins: "builtin_readonly"
if TrackLibrary.can_write_builtin():                                # sources only (feature "editor")
	TrackLibrary.save_builtin(doc.to_dict(), "nouvelle")
```

- `save_user(doc, name, existing_id := "")`: name trimmed, 1–40 chars, unique
  among all tracks, case-insensitive (`name_empty`, `name_too_long`,
  `name_taken`). With an existing `user:` id the same file is overwritten
  (the id never changes, even on rename); otherwise a new file named after
  `slugify(name)` (accents folded, `[a-z0-9_]`, ≤ 40), `_2`, `_3`… if taken:
  never overwrites another track. The document must parse
  (`invalid_document`), but unplayable drafts can be saved.
- `can_write_builtin()`: true only when running from the project sources
  (`OS.has_feature("editor")`, i.e. `tools/godot.sh`). Exported games, debug
  or release, can never modify built-ins (unlike v1's `OS.is_debug_build()`,
  an exported debug build has a read-only pack). Tests use
  `builtin_writable_override` and redirect `builtin_dir` / `user_dir`.
- Writes are atomic (`write_atomic`: temporary `<file>.tmp`, `store_string`
  and `get_error()` checked, content read back, then renamed over the
  file). A crash or a full disk leaves the previous version; the failure is
  `write_failed`. Listing ignores `*.tmp`.
- Errors: `name_empty`, `name_too_long`, `name_taken`, `invalid_document`,
  `write_failed`, `not_found`, `builtin_readonly`.

## Validation

`TrackValidator.check(dict)` (editor: parse + name + rules) and
`check_model(model)` (rules only; `TrackInfo.issues`, `Session.start_*`).
Errors (unplayable): `invalid_document`, `degenerate`, `name_empty`,
`name_too_long`, `too_few_spaces` (< 12), `start_cards` (Heat/Stress outside
0–12), `no_corner`, `corner_limit` (outside 1–8). Warnings: `short_track`
(< 30 spaces), `corner_out_of_range`, `corner_on_grid` (a corner line between
the start-grid rows of a 6-car field), `corners_adjacent`,
`self_intersection`, `road_overlap`, `music_unknown` (a song this build does
not have: the default plays). Every key: `TrackValidator.KEYS`.

TrackDocGuard's limits are validator errors too, so **playable implies
network-safe** (a track the editor saves and Session hosts is always accepted
by clients): `too_many_points` (> 256), `too_much_scenery` (> 3000),
`too_many_bleachers` (> 200), `crowd_too_large` (Σ bleacher width × tiers >
100000), `out_of_bounds` (a point, handle, sign offset or item beyond
±20000), `track_too_long` (control polygon > 120000), else `network_unsafe`
(the guard refused for another reason). Scenery positions are clamped into
±20000 when parsed; the editor clamps drags and refuses points / items past
the caps.

## Untrusted documents

`TrackDocGuard.check` (used by `from_remote`): Dictionary of plain values
only (no objects, finite floats, String keys, depth ≤ 6), ≤ 1 MiB
(`var_to_bytes`; above what the item caps can weigh, so the caps bind
first), ≤ 256 spline points, coordinates / handles within ±20000,
tension ≤ 10, car length 8–400, ≤ 64 corners, 512 kerbs, 64 flips, 3000
decorations, start cards ≤ 20, colours numeric arrays, control polygon
≤ 120000 units (segmentation stays cheap; spaces are clamped to 8–180),
and a drawing budget: ≤ 200 bleachers, crowd (Σ width × tiers) ≤ 100000
(`doc_too_heavy`; 1300 maximal bleachers froze a client for ~6 s).

Tests: `tools/test.sh track` (includes `tests/unit/track/golden/*.json`, generated from v1 `SplineTrackBind`).
