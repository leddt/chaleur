# UI kit (`game/ui/kit/`, `game/ui/theme/`, `game/ui/text/`)

Everything is drawn in code: no image assets, crisp at 720p and 1440p. Open
`res://ui/kit/kit_demo.tscn` to see every component with mock data, or render the
reference screenshots (saved in `docs/shots/kit/`):

```
tools/shot.sh res://ui/kit/kit_demo.tscn -- --shots=$PWD/docs/shots/kit
```

## Look (autoload `Look`, `ui/theme/look.gd`)

| What | API |
|---|---|
| Surfaces | `BG`, `ASPHALT`, `SURFACE_LO`, `SURFACE`, `SURFACE_HI`, `SURFACE_TOP`, `LINE`, `LINE_SOFT`, `INK`, `SCRIM`, `CARDBOARD*` |
| Text | `TEXT`, `TEXT_MUTED`, `TEXT_FAINT`, `TEXT_ON_LIGHT`, `text_on(bg)` |
| Brand (v1) | `RACE_RED`, `MUSTARD` (= `PRIMARY`, `SELECTION`), `FUEL_BLUE`, `KERB_WHITE` |
| Semantic | `HEAT` (orange-red), `COOLDOWN` (cyan), `STRESS` (violet), `WARNING` (mustard), `SUCCESS`, `DANGER`, `INFO`, `BOOST`, `ADRENALINE`, `SLIPSTREAM`; `symbol_color(kind)`, `heat_ramp(ratio)` |
| Seats | `player_color(i)`, `player_color_name(i)` (Bleu, Vert, Rose, Blanc, Acier, Bronze), `player_color_count()`; never reuse semantic hues |
| Type | `FONT_DISPLAY` (Archivo Black), `FONT_BODY` (Barlow Condensed Medium), `FONT_BODY_REGULAR`; sizes `FS_XS` 14 · `FS_S` 16 · `FS_M` 18 · `FS_L` 22 · `FS_XL` 28 · `FS_XXL` 40 · `FS_HUGE` 64 |
| Shape / motion | `RADIUS_S/M/L`; `T_FAST/MED/SLOW`; `Look.motion(seconds)` scales gameplay animations by `Settings.anim_speed` (0 / "instant" = no animation) |
| Theme | `Look.theme`, applied to the root window and merged into the default theme (so CanvasLayer HUDs get it too) |
| BBCode | `Palette.hex(color)` |

### Theme type variations (`theme_type_variation`)

- **Label**: `Title`, `Heading` (Archivo), `Subheading`, `Eyebrow` (small muted caps), `Caption`, `Muted`, `Stat` (mustard number), `BigNumber`.
- **Button**: default = secondary; `PrimaryButton`, `SecondaryButton`, `GhostButton`, `DangerButton`, `IconButton` (prefer `KitButton`).
- **PanelContainer**: default = `Surface`; `Raised`, `Inset` (recessed well), `Glass` (translucent over the board), `ModalPanel`, `Banner`, `Pill`, `Keycap`.
- Styled controls: LineEdit, SpinBox, OptionButton + PopupMenu, CheckBox, CheckButton (switch), H/VSlider, scroll bars, ItemList, ProgressBar, TabBar/TabContainer, separators, RichTextLabel, tooltips, Window/AcceptDialog.

`KitBackdrop` = screen background (asphalt gradient + static paper grain/vignette, `ui/theme/paper_grain.gdshader`); add it first in a screen. `KitKerb` = the kerb stripe (`scroll_speed` to animate).

## Icons (`Icons`)

`Icons.tex(name, size_px, color) -> Texture2D` (cached by name/size/colour), `Icons.render(...) -> Image`,
`Icons.has(name)`, `Icons.names()`, `Icons.for_symbol(kind)`.
Set: heat, cooldown, stress, reduce_stress, boost, adrenaline, slipstream, corner, discard, scrap, deck, hand,
gear, plus, adjust_limit, salvage, refresh, direct_play, accelerate, car, flag, trophy, journal, bot, human,
network, check, cross, lock, eye, eye_off, help, info, warning, menu, play, pause, fast_forward, settings,
volume, arrow_up/down/left/right. Authored for this project as 24×24 SVG (`icon_shapes.gd`, duotone, 2 px round strokes).
Use white icons on buttons (`KitButton.icon_name`) so the theme tints them per state.

## Components

| Component | Purpose / key API |
|---|---|
| `KitButton` | `KitButton.make(text, Variant.PRIMARY/SECONDARY/GHOST/DANGER, icon, hotkey)`; `hotkey` shows a keycap and binds the shortcut ("Entrée", "Échap", "Espace", letters); `set_disabled_reason(fr_text)` disables with an explanatory tooltip (`""` re-enables), `disabled_reason()`. Hover/press scale animation; plays `Sfx` `ui_hover` / `ui_click`. |
| `KitTooltip` | `KitTooltip.build(text, icon)`: first line = title when multi-line. Use in `_make_custom_tooltip`. Kit components already do. |
| `KitKeycap` | `KitKeycap.make("Entrée")` key hint. |
| `KitModal` | `var ok: bool = await KitModal.confirm(self, title, body, ok, cancel, danger)`; `await KitModal.inform(self, title, body)`. Échap cancels, Entrée confirms. |
| `KitToast` | `KitToast.show_on(self, text, &"info"/&"success"/&"warning"/&"danger", seconds)`, `KitToast.clear_all(self)`. |
| `KitBanner` | `await KitBanner.play(self, "Tour de Léa", "1er à jouer", color, hold)` full-width caption (hold scaled by anim speed). `KitBanner.preview(...)` for static use. |
| `SceneTransition` | For the Router: `await SceneTransition.cover(get_tree())` → change scene → `await SceneTransition.reveal(get_tree())`. |
| `StepTracker` | Top-bar 9-step tracker. `set_round(round, lap, laps)`, `set_actor(name, color)`, `set_steps([{status, reason}]×9)` with status `pending/active/done/skipped`, `set_step(step_key_or_number, status, reason)`, `set_plan_mode()` (1–2 active), `compact`, `step_status(i)`. Skipped steps are struck through with the reason as tooltip; the active one pulses in the actor's colour. |
| `CardView` | `CardView.make(card_wire_dict, CardView.Size.S/M/L, face_up)`. Sizes 76×108 / 104×148 / 150×214. Properties `selected`, `highlighted`, `disabled`, `dim`, `glow` (Color, pulsing), `resolved_speed` (Stress badge), `chosen_speed` (multi-speed), `hover_lift`, `face_up`; `await flip()`, `await pop()`; signals `clicked`, `hovered`. Tooltip = French title + rules (from `Txt`). L cards print short rules. |
| `HandView` | `set_cards(dicts)`, `layout` FAN/ROW, `card_size`, `max_selection` (0 off, -1 unlimited), `selected_ids()`, `set_selected(ids)`, `toggle(id)`, `set_disabled_ids(ids, reason)`, `set_highlighted_ids(ids)`, `view_of(id)`, `reflow()`, `await fly_in(card, from_global, flip)`, `await fly_out(id, to_global)`. Keys: ←/→, Espace, 1–9 (Entrée is never consumed: it reaches the primary button). Signals `selection_changed(ids)`, `card_clicked(id)`. |
| `GearShifter` | H-pattern gate. `set_current(gear)`, `set_options(options.plan.gears)` (`[{gear, ok, cost, reason}]`), `select(gear, animate)`, `is_allowed(g)`, `cost_of(g)`, `interactive`; signal `gear_selected(gear)`; ↑/↓ or 1–4 when focused. Shows ±2 Heat cost pills and cooldown marks (3/1/0/0). |
| `CounterBadge` | `CounterBadge.make(icon, caption, color)`, `set_value(n, animate)` (bump + flash). |
| `PlayerBadge` | Standings row: `set_player(name, color, race_position)`, `set_stats(gear, engine_heat, lap, laps)`, `set_status(&"waiting"/&"planned"/&"active"/&"finished")`, `set_kind(&"human"/&"bot"/&"network")`, `active`. |
| `KitFlameText` | Burning text. `KitFlameText.make(text, font_size, Style.TITLE/WINNER/SUBTLE)`: TITLE = the glyph burns (main menu), WINNER = tinted glyph with tall flames (podium winner), SUBTLE = low flames that grow on hover (header prototype, off: `HEADER_FLAMES`, `KitFlameText.wordmark()`). Minimum size = the text box; flames overdraw outside it (`overdraw()`, `flame_rect()`), never put it in a clipping parent. `set_amount(0..1)` (shorter flames), `douse()` / `ignite(seconds)`, `still` + `still_phase` (default: OS reduced-motion flag). Colours from Palette (`FlameBake.colors()`). Text rasterized once at screen resolution + a CPU-baked plume (`flame_bake.gd`), then `ui/shaders/flame_text.gdshader` (6 texture samples/px). Plain Label until baked (and in headless runs). Shots/bench: `ui/kit/demo/flame_shots.tscn` → `docs/shots/flames/`. Not for in-race HUD. |
| `KitChromeText` (`kit_chrome_text.gd`) | Embossed chrome display text with a slow light sweep (main-menu tagline). Font size fitted to a width (`make`) or to the parent's width (`spanning`); rasterized once, shaded by `ui/shaders/chrome_text.gdshader`; still under OS reduced motion. |
| `ChecklistRow` | React checklist line: `ChecklistRow.make(icon, label, detail, action_text, mandatory, accent)`, `set_state(&"available"/&"required"/&"done"/&"disabled", detail)`; signal `action_pressed`. Mandatory rows show an "OBLIGATOIRE" tag and a red edge. |
| `TrackPicker` | Scrolling track list for any number of tracks: « Circuits officiels » then « Mes circuits » (group headers with counts), rows with `TrackThumb`, name, « Officiel » / « Perso » badge (+ « Incomplet » for drafts) and stats; search field from 7 tracks (case/accent-insensitive); empty « Mes circuits » state with « Créer un circuit ». `playable_only` (race pickers), `show_create`, `type_to_search` (letters typed on a row go to the search field; on in `TrackPickerDialog`, off in « Circuits » whose letters are shortcuts), `reload(select_id)`, `set_tracks(infos, select_id)`, `select(id, emit)`, `selected_id()`, `selected_info()`, `focus_selection()`; signals `track_selected(id)`, `track_activated(id)` (Entrée / double click), `create_requested`. ↑/↓ move the selection, ↓ from the search goes to the list. State without widgets: `track_picker_model.gd`. |
| `TrackPickerDialog` | Modal chooser (picker + large thumbnail, badge, stats): `var id: String = await TrackPickerDialog.pick(self, current_id, allow_create)`; `""` = cancelled, `TrackPickerDialog.CREATE` = the empty-state CTA. Entrée picks, Échap cancels. |
| `TrackThumb` | Cheap track outline (road, start, corner dots) fitted to its rect: `set_info(info)` / `set_model(model, key)`; shapes cached per id + `TrackInfo.revision` (bumped on every save), at most 256 (`cache_size()`, `clear_cache()`). |

## Text (`Txt`, `game/ui/text/`)

`Txt.step_name/step_title/step_description/step_number(step)` (engine step strings, `SHIFT`/`PLAY`, or 1–9),
`Txt.STEPS`, `Txt.reason(key, args)` (never returns the key; unknown → generic sentence; `{k_s}` plural helper),
`Txt.event(ev, names, colors)` (BBCode, seat-coloured names) / `Txt.event_plain(ev, names)`,
`Txt.card_title(def_id)`, `Txt.card_label(card)`, `Txt.card_rules(face)`, `Txt.card_rules_short(face)`,
`Txt.symbol_name/symbol_description(kind, amount)`, `Txt.glossary()`, `Txt.help_pages()`, `Txt.help_page(id)`,
`Txt.help_page_for_step(step)`, `Txt.ordinal(n)`, `Txt.gear_name(g)`, `Txt.round_label(r, lap, laps)`, `Txt.strip_bbcode(t)`.
Help page ids: `overview`, `round`, `step_SHIFT` … `step_REPLENISH`, `heat`, `corners`, `slipstream`, `garage`.

## Sounds used

`ui_hover`, `ui_click` (KitButton), `ui_error` (refused pick), `card_select`, `card_deselect`, `card_draw`,
`card_play` (HandView), `gear_shift` (GearShifter). All calls are guarded: missing `Sfx` or cue is harmless.

## Licences

Fonts: SIL OFL 1.1 (`game/assets/fonts/`). Icons: original to this project.
