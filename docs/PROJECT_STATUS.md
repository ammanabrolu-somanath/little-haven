# Project Status — Little Haven

**Last updated:** 2026-12-14
**Stage:** Phase 1 complete — player movement, camera and Greenfield Farm
**Engine:** Godot 4.5 stable (official build `876b29033`)

## Status

Phase 1 is implemented and passing its automated checks:

- Playable top-down player with continuous 360° WASD movement.
- Reusable smooth follow camera with world bounds.
- Greenfield Farm starting map with grass, dirt paths, pond, trees, rocks,
  bushes, flowers and a farmhouse placeholder.
- Headless test suite: **62/62 checks passing** (see `tests/test_phase1.gd`).

No gameplay systems from Phase 2+ (inventory, farming, economy, NPCs, etc.)
have been started.

## Engine & binary

- Binary: `C:\Users\ADMIN\Desktop\Dushyanth_ Folder\Dushyanth_Stored_files\Engine\Godot_v4.5-stable_win64.exe`
- Not on the system PATH (PATH intentionally unchanged).
- Run the game:

  ```powershell
  & "C:\Users\ADMIN\Desktop\Dushyanth_ Folder\Dushyanth_Stored_files\Engine\Godot_v4.5-stable_win64.exe" --path "C:\Users\ADMIN\Desktop\little haven"
  ```

## Project configuration (`project.godot`)

| Setting | Value |
| --- | --- |
| Renderer | `gl_compatibility` |
| Viewport | 1280 × 720 |
| Stretch | `canvas_items`, integer scale, keep aspect |
| Texture filtering | Nearest (pixel art) |
| 2D snapping | Transforms + vertices |
| Input actions | `move_up/down/left/right` = WASD + arrow keys |

## Folder structure

```
little haven/
├── project.godot
├── icon.svg
├── assets/
│   ├── art/
│   │   ├── characters/player/     # placeholder sprite sheet + SpriteFrames
│   │   ├── environment/           # trees, rocks, plants, house, shadow
│   │   ├── ui/
│   │   ├── audio/ (music, sfx)
│   │   └── fonts/
│   └── tilesets/                  # 16px Greenfield tileset + TileSet resource
├── data/
├── docs/                          # PROJECT_STATUS.md, PHASE_1_REPORT.md
├── scenes/
│   ├── main.tscn                  # entry scene, instances Greenfield Farm
│   ├── world/greenfield_farm.tscn # generated map + props + player + camera
│   ├── player/player.tscn
│   ├── camera/game_camera.tscn
│   └── environment/               # reusable tree/rock/bush/flower/house scenes
├── scripts/
│   ├── player/player.gd
│   └── camera/game_camera.gd
├── tests/test_phase1.gd
├── tools/
│   ├── generate_placeholder_art.py
│   ├── build_greenfield.gd        # rebuilds tileset + world scene
│   └── capture_preview.gd         # renders QC screenshots
└── .godot/                        # generated cache (git-ignored)
```

## Map at a glance

- 48 × 32 tiles of 16 px (768 × 512 world pixels).
- Spawn: `(400, 352)` on the north/south dirt path, in front of the farmhouse.
- Farmhouse at `(296, 320)` with solid footprint collision.
- Pond in the upper-right; animated water with solid collision.
- 62 trees, 9 large rocks, 7 bushes placed with collision; flowers, small rocks
  and pebbles are decorative and walkable.
- World boundary walls + camera limits keep the player inside the map.

## Commands

```powershell
$godot = "C:\Users\ADMIN\Desktop\Dushyanth_ Folder\Dushyanth_Stored_files\Engine\Godot_v4.5-stable_win64.exe"
$project = "C:\Users\ADMIN\Desktop\little haven"

# Play
& $godot --path $project

# Automated tests (non-zero exit on failure)
& $godot --headless --path $project --script res://tests/test_phase1.gd

# Re-import assets after changing PNGs
& $godot --headless --path $project --import

# Rebuild Greenfield Farm (overwrites the world scene + tileset)
& $godot --headless --path $project --script res://tools/build_greenfield.gd
```

## Next steps

Phase 2 has not been started. Candidates: farming plots, inventory, UI/HUD,
audio, and expanding the map beyond the starting farm.
