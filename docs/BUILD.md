# Build, tools and CI

Developer notes. Player-facing overview: [README.md](../README.md) (French).
Architecture and rules: [DESIGN.md](DESIGN.md).

## Requirements

- Godot **4.7.2** standard build (not .NET) as `godot` on `PATH`, or `GODOT=/path/to/godot`.
- `bash`, `flock` (util-linux), `timeout` (coreutils). `xvfb-run` for screenshots without a display.
- Export only: the 4.7.2 export templates in `~/.local/share/godot/export_templates/4.7.2.stable/`
  (editor: *Editor → Manage Export Templates*), and `zip` or `python3` for packaging.

## Running Godot: `tools/godot.sh`

Every Godot invocation goes through `tools/godot.sh`:

- **flock-serialized** on `${TMPDIR:-/tmp}/chaleur-godot.lock`. Several agents/terminals share one
  project and concurrent imports corrupt `game/.godot/`. A call waits while another one runs.
- **Silent by default**: it passes `--audio-driver Dummy`. Set `CHALEUR_AUDIO=1` to hear the game.
- `GODOT=/path/to/godot` overrides the binary (used by CI).
- Arguments are passed to Godot after `--path game`; game flags go after `--`.

```bash
tools/godot.sh --headless --import          # refresh imports and the class cache
tools/godot.sh                              # play (windowed, silent)
CHALEUR_AUDIO=1 tools/godot.sh              # play with sound
tools/godot.sh -e                           # open the editor
```

## Launch flags (debug / QA)

Parsed by `game/session/launch_args.gd` (see `game/session/README.md`), given after `--`:

| Flag | Effect |
|---|---|
| `--demo-race[=seed]` | All-bot race through the real UI |
| `--bots=N` | Number of cars (1–6, default 4) |
| `--track=limoilou\|orsainville` | Track (default: first track) |
| `--laps=N` | Laps (0 = track default) |
| `--garage=off\|draft\|quick` | Garage module: off, full draft, quick start |
| `--demo-humans=N` | Scripted "human" seats, to exercise the human UI paths |
| `--shots=DIR` | Save numbered PNGs at key beats, quit at the end |
| `--fast` | Quicker pacing (instant without `--shots`) |
| `--scene=<route>` | Open one screen directly with mock data (`setup`, `garage`, `results`, …) |
| `--resume` | Resume the saved local race |

```bash
tools/godot.sh -- --demo-race=42 --bots=5 --track=orsainville --garage=draft --fast
```

## Tests

```bash
tools/test.sh            # whole GUT suite (res://tests/unit, subfolders included)
tools/test.sh core       # one area: audio, core, net, race, screens, session, track, ui
```

`tools/test.sh` imports first, then runs `addons/gut/gut_cmdln.gd … -gexit`; its exit code is GUT's
(non-zero on failure). Tests live in `game/tests/unit/<area>/test_*.gd`, shared fixtures in
`game/tests/support/`.

## Screenshots

Headless rendering needs a virtual display and the OpenGL driver:

```bash
X='xvfb-run -a -s "-screen 0 1280x720x24"'
# Race through the real UI:
eval $X tools/godot.sh --rendering-driver opengl3 -- --demo-race=7 --bots=4 --shots=/abs/dir
# Menu-side screens (setup, garage, results, settings, how to play…):
eval $X tools/godot.sh --rendering-driver opengl3 res://ui/screens/common/screens_shots.tscn -- --shots=/abs/dir [--only=setup,garage]
# Online lobby / client / host race, with in-process puppets on 127.0.0.1:
eval $X tools/godot.sh --rendering-driver opengl3 res://ui/screens/online/online_shots.tscn -- --shots=/abs/dir [--only=lobby,client,host_race]
# Board only, and the UI kit catalogue:
eval $X tools/godot.sh --rendering-driver opengl3 res://presentation/board/board_demo.tscn -- --shots=/abs/dir
eval $X tools/godot.sh --rendering-driver opengl3 res://ui/kit/kit_demo.tscn -- --shots=/abs/dir
```

Reference captures are kept in `docs/shots/`.

## Export

```bash
tools/export.sh                 # Linux + Windows release builds
tools/export.sh linux           # one platform
tools/export.sh --zip           # also build/dist/Chaleur-<version>-<platform>-x86_64.zip
tools/smoke.sh [binary] [secs]  # headless, silent demo race of the Linux build (default 20 s)
```

- Presets: `game/export_presets.cfg` (`Linux`, `Windows`; x86_64, PCK embedded in the binary).
  Output: `build/linux/Chaleur.x86_64`, `build/windows/Chaleur.exe` (`build/` is git-ignored).
- Version: `config/version` in `game/project.godot` (also the Windows file/product version, which
  must stay numeric `X.Y.Z`); `CHALEUR_VERSION` overrides the zip name only.
- Icon: `config/icon` (`res://icon.svg`); the Windows preset leaves its icon empty so the project
  icon is used.
- Not shipped (`exclude_filter`): `tests/`, `addons/gut/`, `*.md`, and the debug drivers
  `screens_shots*`, `online_shots*`, `online_puppet*`, `board_demo*`, `kit_demo*`, `ui/kit/demo/`.
  `ui/screens/common/mock_match.gd` **is** shipped: `garage.gd` and `results.gd` use it for
  `--scene=…`. If a shipped script starts preloading one of the excluded files, remove it from the
  filter (the smoke run or a `--scene` launch of the build will show the missing file).
- macOS is not configured (needs its templates and signing/notarization).

## CI (`.github/workflows/`)

- `ci.yml` — every push and pull request: downloads Godot 4.7.2 (cached), imports twice (the first
  pass builds the class cache), runs `tools/test.sh` with `GODOT` pointing at the downloaded binary.
- `release.yml` — on `v*` tags (or manual dispatch with a label): downloads Godot and the export
  templates, runs `tools/export.sh --zip linux windows` with `CHALEUR_VERSION=<tag>`, smoke-runs the
  Linux build, uploads the zips as workflow artifacts and attaches them to a GitHub Release.

Releasing: bump `config/version` in `game/project.godot`, commit, then `git tag v2.0.0 && git push --tags`.
