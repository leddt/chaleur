# Track module (`game/track/`)

Pure data + geometry for the race tracks (`game/assets/tracks/*.json`, v1 format, see
`docs/audit/architecture.md` §4.1). No Nodes, no dependency on presentation. The only
outward dependency is `core/` `RaceTrack`/`CornerDef`, produced by `to_race_track`.

| File | Role |
|---|---|
| `track_library.gd` `TrackLibrary` | `list() -> Array[TrackInfo]`, `load(id) -> TrackModel` (cached), `from_document(dict, id)` (e.g. a track received from the host). Ids: built-in = file basename (`limoilou`), player tracks in `user://tracks` = `user:<basename>`. Inside the class, call it as `TrackLibrary.load` (a bare `load` is Godot's). |
| `track_model.gd` `TrackModel` | A loaded track. Rules: `to_race_track(laps)`. Geometry (play indices): `space_count()`, `corners()` (`TrackCorner`: `id`, `number`, `limit`, `badge_position`), `corner(id)`, `space_center(space)`, `pose(progress: float, spot: float) -> Transform2D` (continuous; negative progress = start grid; x axis = driving direction), `corner_line(id)` / `start_line()` (`TrackLine` `a` (inside edge), `b`, `forward`), `bounds()`. Style: `style` (`TrackStyle`), `ground_theme`, `decorations`, raw `document`. Painter helpers use geometric indices (`segmentation`, `start_geom`, `geom_*`). |
| `track_document.gd` `TrackDocument` | The one JSON parser (geometric indices). |
| `track_spline.gd`, `track_segmenter.gd`, `track_segmentation.gd` | v1 spline + segmentation, numerically unchanged (golden tests pin every frontier and car pose against v1 output). |
| `track_geometry.gd` `TrackGeometry` | Fixed constants (road half width 28, spot inset 0.45, outer spot pulled back 4, bake intervals…). |
| `track_style.gd`, `track_ground.gd`, `track_decor.gd` | `colors` block, `ground_theme` presets, seeded decoration shapes (same RNG sequence as v1). |

Tests: `tools/test.sh track` (includes `tests/unit/track/golden/*.json`, generated from v1 `SplineTrackBind`).
