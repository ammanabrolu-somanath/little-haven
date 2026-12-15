# Project Status — Little Haven

**Last updated:** 2026-12-15
**Stage:** Phase 2 complete — gathering, inventory and resource regeneration
**Engine:** Godot 4.5 stable (official build `876b29033`)

## Status

Phase 1 (movement, camera, Greenfield Farm) and Phase 2 (gathering, inventory,
UI) are implemented and passing their automated checks:

- Playable top-down player with continuous 360° WASD movement.
- Reusable smooth follow camera with world bounds.
- Greenfield Farm starting map with grass, dirt paths, pond, trees, rocks,
  berry bushes, flowers, mushrooms and a farmhouse placeholder.
- Four gatherable resource types — Wood, Stone, Berries, Mushrooms — collected
  with `E` from the closest node in range.
- Slot-based inventory (20 slots) with stacking, configurable stack sizes and
  all-or-nothing add/remove. Toggled with `I`; grid UI with icons, names and
  quantities.
- Depleted resources fade/shrink away, disable collision and regenerate on a
  configurable timer (trees 180 s, rocks 240 s, berries 120 s, mushrooms 90 s)
  with a small regrowth animation. Regeneration runs while the player is away.
- Headless test suites: **62/62** Phase 1 checks, **159/159** Phase 2 checks and
  **77/77** regeneration checks (see `tests/`).

No Phase 3+ systems (farming, crafting, shops, economy, NPCs, fishing, mining
progression, day/night, weather, building, save/load) have been started.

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
| Input actions | `move_up/down/left/right` = WASD + arrows; `interact` = E; `inventory` = I |

## Folder structure

```
little haven/
├── project.godot
├── icon.svg
├── assets/
│   ├── art/
│   │   ├── characters/player/     # placeholder sprite sheet + SpriteFrames
│   │   ├── environment/           # trees, rocks, plants, house, shadow
│   │   ├── ui/icons/              # Wood, Stone, Berries, Mushrooms icons
│   │   ├── audio/ (music, sfx)
│   │   └── fonts/
│   └── tilesets/                  # 16px Greenfield tileset + TileSet resource
├── data/item_database.gd          # item ids, names, icons, max stacks
├── data/resource_database.gd      # per-resource regeneration times
├── docs/                          # status, phase reports, regeneration report
├── scenes/
│   ├── main.tscn                  # entry scene, instances Greenfield Farm
│   ├── world/greenfield_farm.tscn # generated map + props + player + camera + UI
│   ├── player/player.tscn
│   ├── camera/game_camera.tscn
│   ├── environment/               # reusable tree/rock/bush/flower/house scenes
│   └── ui/                        # inventory_slot, inventory_ui, hud
├── scripts/
│   ├── player/player.gd
│   ├── camera/game_camera.gd
│   ├── inventory/inventory.gd
│   ├── resources/resource_node.gd
│   ├── interaction/interaction_controller.gd
│   └── ui/                        # inventory_slot.gd, inventory_ui.gd, hud.gd
├── tests/                         # phase 1, phase 2 and regeneration suites
├── tools/
│   ├── generate_placeholder_art.py
│   ├── build_greenfield.gd        # rebuilds tileset + world scene
│   ├── capture_preview.gd         # renders Phase 1 QC screenshots
│   └── capture_phase2.gd          # renders Phase 2 UI QC screenshots
└── .godot/                        # generated cache (git-ignored)
```

## Map at a glance

- 48 × 32 tiles of 16 px (768 × 512 world pixels).
- Spawn: `(400, 352)` on the north/south dirt path, in front of the farmhouse.
- Farmhouse at `(296, 320)` with solid footprint collision.
- Pond in the upper-right; animated water with solid collision.
- 62 trees, 9 large rocks, 7 berry bushes, 8 mushroom patches — all gatherable.
  Flowers and pebbles are decorative and walkable.
- World boundary walls + camera limits keep the player inside the map.

## Resource gathering and regeneration

| Node | Item | Quantity | Range (px) | Harvest per press | Regeneration |
| --- | --- | --- | --- | --- | --- |
| Tree (oak/pine) | Wood | 3 | 26 | 1 | 180 s |
| Large rock | Stone | 3 | 24 | 1 | 240 s |
| Berry bush | Berries | 4 | 22 | 1 | 120 s |
| Mushroom patch | Mushrooms | 2 | 18 | 1 | 90 s |

All values are exported on `ResourceNode` and can be overridden per placed node.
Regeneration times live in `data/resource_database.gd` and can also be
overridden per node with `regeneration_seconds`.

When a resource is depleted, harvesting stops immediately. The sprite shrinks
and fades over `disappear_duration` (alpha only — the original RGB is never
darkened), then the sprite hides, the node disables its collision and starts a
one-shot physics `Timer`. When the timer expires, the node restores its original
quantity and collision, then plays a small regrowth animation. The same node
instance stays at its original position, so regeneration never creates
duplicates. Timers run independently of the player's location. Gathering is
atomic: the full harvest must fit in the inventory.

## Inventory

- 20 slots (5 × 4), one item type per slot.
- Max stack: Wood 50, Stone 50, Berries 30, Mushrooms 30 (configurable via
  `ItemDatabase` or per-inventory `stack_overrides`).
- `add_item()` / `remove_item()` are all-or-nothing; `can_add_item()` checks the
  complete requested quantity.
- `I` toggles the overlay. While open, `E` gathering is blocked; WASD movement
  stays active. The inventory model is separate from the UI.

## Commands

```powershell
$godot = "C:\Users\ADMIN\Desktop\Dushyanth_ Folder\Dushyanth_Stored_files\Engine\Godot_v4.5-stable_win64.exe"
$project = "C:\Users\ADMIN\Desktop\little haven"

# Play
& $godot --path $project

# Automated tests (non-zero exit on failure)
& $godot --headless --path $project --script res://tests/test_phase1.gd
& $godot --headless --path $project --script res://tests/test_phase2.gd
& $godot --headless --path $project --script res://tests/test_regeneration.gd

# Re-import assets after changing PNGs
& $godot --headless --path $project --import

# Rebuild Greenfield Farm (overwrites the world scene + tileset)
& $godot --headless --path $project --script res://tools/build_greenfield.gd

# Re-render QC screenshots (windowed)
& $godot --path $project --script res://tools/capture_preview.gd
& $godot --path $project --script res://tools/capture_phase2.gd
```

## Next steps

Phase 3 has not been started. Candidates: farming, crafting, shops/economy,
NPCs, audio, save/load, and expanding the map beyond the starting farm.
