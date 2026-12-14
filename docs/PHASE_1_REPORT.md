# Phase 1 Report — Player Movement, Camera & Greenfield Farm

**Date:** 2026-12-14
**Engine:** Godot 4.5 stable (`4.5.stable.official.876b29033`)
**Project:** `C:\Users\ADMIN\Desktop\little haven`
**Result:** Implemented and validated. Automated suite: **62/62 checks pass**.
No Phase 2 features were started.

---

## 1. Implementation summary

Phase 1 adds a playable top-down character, a reusable follow camera and the
first explorable area, Greenfield Farm. Movement is free 360° vector movement
with no grid or 8-direction snapping. The farm is a compact 48×32 tile
(768×512 px) map built from a 16 px tileset with solid trees, rocks, bushes,
water and a farmhouse, plus walkable grass/path terrain.

The project keeps the existing display/rendering configuration (1280×720,
Compatibility renderer, nearest filtering, integer scaling) and only adds the
input map plus new scenes, scripts and assets.

## 2. Features implemented

- `CharacterBody2D` player with floating motion mode.
- WASD + arrow-key movement via the Input Map (`move_up/down/left/right`).
- Accelerometer-free, direct velocity assignment → responsive stop.
- `Input.get_vector` + normalisation: diagonal speed equals cardinal speed.
- Continuous direction support (partial input strengths produce non-45°
  headings; verified by test).
- Idle + walk animations for down/up/left/right (2-frame idle, 4-frame walk).
- Facing tracking that persists while idle.
- Reusable `GameCamera` scene: exported target, world bounds, smoothing speed,
  integer 2× zoom, limits matching the map, no shake.
- Greenfield Farm map: grass variations, dirt paths, animated pond with shore,
  farmhouse, trees (oak/pine), large/small rocks, bushes, flowers, pebbles.
- Collision: player ↔ world layer separation; trees, large rocks, bushes,
  farmhouse and water block movement; flowers, pebbles and small rocks do not.
- Y-sorted entities so the player walks behind/in front of props correctly.
- World boundary collision + camera clamping.
- Repeatable world generator and automated test suite.

## 3. Files created

```
assets/tilesets/greenfield_tileset.png
assets/tilesets/greenfield_tileset.tres
assets/art/characters/player/player_sheet.png
assets/art/characters/player/player_frames.tres
assets/art/environment/trees/tree_oak.png
assets/art/environment/trees/tree_pine.png
assets/art/environment/rocks/rock_large.png
assets/art/environment/rocks/rock_small.png
assets/art/environment/plants/bush.png
assets/art/environment/plants/flowers.png
assets/art/environment/buildings/farmhouse.png
assets/art/environment/misc/shadow.png
scenes/player/player.tscn
scenes/camera/game_camera.tscn
scenes/environment/tree_oak.tscn
scenes/environment/tree_pine.tscn
scenes/environment/rock_large.tscn
scenes/environment/rock_small.tscn
scenes/environment/bush.tscn
scenes/environment/flowers.tscn
scenes/environment/farmhouse.tscn
scenes/world/greenfield_farm.tscn
scripts/player/player.gd
scripts/camera/game_camera.gd
tests/test_phase1.gd
tools/generate_placeholder_art.py
tools/build_greenfield.gd
tools/capture_preview.gd
docs/PHASE_1_REPORT.md
```
Plus the standard Godot `.import` files and `.uid` files generated on import.

## 4. Files modified

- `project.godot` — added the four movement input actions (WASD + arrows).
  Rendering, display and pixel-art settings were preserved.
- `scenes/main.tscn` — now instances `res://scenes/world/greenfield_farm.tscn`
  (kept as the entry scene so menus can be added above the world later).
- `docs/PROJECT_STATUS.md` — rewritten for the Phase 1 state.
- Removed redundant `.gitkeep` files from folders that now contain content
  (`scripts/`, `assets/art/characters/`, `assets/art/environment/`).

## 5. Architecture decisions

- **Entry scene wrapper.** `main.tscn` stays the project main scene and only
  instances the world. This preserves the working `run/main_scene` setting and
  leaves room for a title/menu layer without touching the map.
- **Generated, committed world.** `tools/build_greenfield.gd` builds the
  tileset resource, terrain TileMapLayer, prop placement, bounds, player and
  camera, then saves `greenfield_farm.tscn`. Generating keeps collision,
  terrain and prop positions consistent and makes the layout reviewable in one
  place. The resulting scene is a normal `.tscn` committed to the repo; manual
  editor tweaks are possible but would be overwritten by a rebuild.
- **Tile-based ground.** 16 px tileset: grass (4 variants), dirt (4), water
  (one 4-frame animated tile with a full-tile collision polygon), shore (4).
- **Layering.** `Terrain` (TileMapLayer) → `GroundDecor` (z=1, flowers,
  pebbles) → `Entities` (z=2, `y_sort_enabled`) for correct depth sorting.
- **Collision layers.** Layer 1 = world/static, Layer 2 = player. Player masks
  layer 1 and drives `move_and_slide()`; static bodies do not mask anything.
- **Camera.** `GameCamera` is a sibling of the player with an exported `target`
  and `world_bounds`; Camera2D's built-in smoothing handles interpolation. The
  camera position is updated in `_physics_process` to match the player.
- **Player script.** Small and focused: read vector → normalise → set velocity →
  `move_and_slide()` → choose animation/facing. No state machine or signals yet.
- **Placeholder art.** All art is original procedural placeholder work generated
  by `tools/generate_placeholder_art.py` with one palette. It is not
  final-quality art and should be replaced by hand-drawn assets later.

## 6. Tests performed

1. **Headless import** (`--import`) — assets compile, no import errors.
2. **Headless editor load** (`--headless --editor --quit`) — project opens with
   no errors or warnings.
3. **Headless game run** (`--quit-after 90`, verbose) — main scene and all
   dependencies load; no errors/warnings.
4. **Automated suite** (`--headless --script res://tests/test_phase1.gd`) —
   movement, normalisation, animation state, static/tree/water collision, world
   bounds, camera follow/smoothing/limits.
5. **Rendered visual QC** — windowed capture at four player positions
   (spawn, pond, field, farmhouse) using `tools/capture_preview.gd`; screenshots
   inspected for framing, palette consistency, prop spacing and path/house
   alignment. Two layout defects found and fixed (farmhouse on a wide dirt
   plinth; overly wide pond shore/trail).
6. **Repeatable build check** — rebuilt the world twice from the generator with
   identical prop counts.

## 7. Actual test results

Automated suite output (final run):

```
[project and world]  12/12 pass
[movement]           29/29 pass
[collisions]         5/5 pass
[camera]             8/8 pass
62 checks, 0 failure(s)   (exit code 0)
```

Notable verified results:

- Diagonal velocity length = 90 px/s (equal to cardinal speed).
- 30-frame diagonal travel = 45.0 px at 0.5 s (no speed gain).
- Partial-strength input produced a 71.57° heading → not 8-way snapped.
- Release-to-stop within one physics frame.
- Tree collision stops the player at trunk offset ≈ 9.07 px.
- Water collision stops the player at ≈ 1 px above the tile edge.
- Camera smoothing lag measured > 1 px after a teleport, converging < 1.5 px.
- Camera screen centre clamped to (≤448, ≤332); player stayed inside 768×512.
- Idle/walk animations exist for all four directions with 2/4 frames.

**Manual tests still required (not executed):**

- Playing with real keyboard presses (all automated input uses
  `Input.action_press`, which exercises the same actions but not physical keys).
- Watching idle/walk animation playback and facing changes at runtime.
- Subjective feel of camera smoothing and movement on the target laptop.
- Windowed/fullscreen appearance at non-720p monitor resolutions.

## 8. Known bugs and limitations

- **Placeholder art only.** Character and props are procedural and simple.
- Diagonal movement uses the dominant-axis walk animation; exactly equal X/Y
  input falls back to the vertical facing (no diagonal sprites exist).
- Path edges are hard tile edges; no grass-to-dirt transition autotiles.
- The pond water animation is global (all water tiles share one phase).
- The map is intentionally compact (768×512), so camera panning is limited.
- Bushes are solid by design; flowers, pebbles and small rocks are walkable.
- No gamepad bindings; keyboard only.
- Regenerating the world overwrites `greenfield_farm.tscn` (documented).
- No audio, UI, HUD, save/load or gameplay systems (out of Phase 1 scope).

No known critical errors, broken references or missing resources.

## 9. Remaining tasks

Phase 2 and later only (do not start without approval):

- Farming plots, crop planting/growth, inventory, economy.
- UI/HUD and pause menu; audio buses and music/SFX.
- NPCs, quests, shops, day/night, weather, save/load.
- Final hand-drawn art pass to replace placeholders.
- Expand the map and add more regions beyond Greenfield Farm.

## 10. How to launch and test

```powershell
$godot = "C:\Users\ADMIN\Desktop\Dushyanth_ Folder\Dushyanth_Stored_files\Engine\Godot_v4.5-stable_win64.exe"
$project = "C:\Users\ADMIN\Desktop\little haven"

# Play
& $godot --path $project

# Open the editor
& $godot --path $project --editor

# Automated tests (non-zero exit code on failure)
& $godot --headless --path $project --script res://tests/test_phase1.gd

# Rebuild the map after editing tools/build_greenfield.gd
& $godot --headless --path $project --import
& $godot --headless --path $project --script res://tools/build_greenfield.gd

# Re-render QC screenshots (windowed)
& $godot --path $project --script res://tools/capture_preview.gd
```

Manual checklist for the reviewer:

1. Launch the game; you should spawn on the path below the farmhouse.
2. Hold W, A, S, D and all four diagonals — movement must be smooth, with the
   same speed diagonally and no grid snapping.
3. Release all keys — the player stops immediately and plays the idle animation
   facing the last direction.
4. Walk into a tree trunk, a large rock, a bush and the pond — movement blocks.
5. Walk through flowers and small rocks — movement is not blocked.
6. Walk to each map edge — camera stops at the boundary and the player cannot
   leave the map.
7. Confirm pixel art stays sharp (no blur) at integer scale.

---

**Phase 1 complete.** Waiting for approval before any Phase 2 work.
