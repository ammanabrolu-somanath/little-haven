# Phase 2 Report — Resource Gathering & Inventory

**Date:** 2026-12-14
**Engine:** Godot 4.5 stable (`4.5.stable.official.876b29033`)
**Project:** `C:\Users\ADMIN\Desktop\little haven`
**Result:** Implemented and validated. Phase 1 suite **62/62** and Phase 2 suite
**159/159** checks pass. No Phase 3 features were started.

---

## 1. Implementation summary

Phase 2 adds the first gameplay loop: walking up to a resource, collecting it
with `E`, and managing the collected items in an `I`-toggled inventory.

Four resources are gatherable in Greenfield Farm: **Wood** from oak/pine trees,
**Stone** from large rocks, **Berries** from berry bushes, and **Mushrooms**
from mushroom patches. Each placed node exports its item type, quantity,
interaction range, harvest amount and regeneration settings, so designers can
tune or repurpose nodes per instance without code changes.

The interaction system is a separate `InteractionController` node and the
inventory is a plain data model (`Inventory`). `scripts/player/player.gd` was
not modified: movement, animation, collision and camera behavior from Phase 1
are untouched. The inventory overlay blocks gathering while open but leaves
WASD movement fully functional.

The Phase 1 world layout is preserved exactly: all 115 original prop positions
and the terrain tile data are identical to the Phase 1 commit, and the oak
texture is pixel-identical. Eight fixed mushroom spots were added without
consuming RNG or moving existing props.

## 2. Features implemented

- **Gathering with `E`**
  - Closest harvestable node within its own interaction range is targeted.
  - Contextual prompt: `E  Gather Mushrooms (2 left)`.
  - One harvest per key press (edge-triggered, so holding `E` does not repeat).
  - Node quantity updates immediately; prompt shows the new remainder.
  - Floating `+N Item` world text and a brief sprite "pop" for feedback.
  - Depletion fades and shrinks the sprite, then hides it and disables
    collision; depleted nodes regenerate after a configurable delay.
  - "Inventory full" and "Nothing to gather nearby" feedback messages.
- **Per-node configuration** (`ResourceNode` exports)
  - `item_id`, `initial_quantity`, `interaction_range`, `harvest_amount`.
  - Regeneration: `regeneration_enabled`, `regeneration_seconds`,
    `disappear_duration`, `regrow_duration`, `disappear_scale`.
  - The original `depleted_modulate`, `depleted_sprite_scale` and
    `hide_when_depleted` exports were removed on 2026-12-15 (see the addendum).
- **Item database** (`data/item_database.gd`)
  - Stable IDs (`wood`, `stone`, `berries`, `mushrooms`), display names, icons
    and max stack sizes, shared by inventory, nodes and UI.
- **Inventory model** (`Inventory`)
  - 20 slots; stack-aware; configurable `capacity`, `default_max_stack`, and
    per-item `stack_overrides`.
  - `can_add_item()` verifies the **complete** requested quantity.
  - `add_item()` / `remove_item()` are atomic and reject zero, negative and
    unknown-item requests.
  - `changed` / `item_added` / `item_removed` signals; no UI code in the model.
- **Inventory UI**
  - `I` toggles a centered panel over a dimmed game view.
  - 5 × 4 grid (20 slots) with icon, name, quantity, capacity label
    (`N / 20 slots`) and empty-slot styling.
  - Live refresh when the inventory changes while open.
  - Readable at the project's 1280 × 720 viewport.
  - While open: interaction targeting is suspended, `E` gathering is blocked,
    and WASD movement still works.
- **HUD**
  - Bottom-center interaction prompt and top-center feedback toast.
- **World integration**
  - Trees, rocks and berry bushes gained the resource component; original
    sprites and collisions are unchanged.
  - New `berry_bush.tscn` (reuses the Phase 1 bush silhouette plus berries) and
    `mushroom_patch.tscn` (non-solid, walkable).
  - World generator places 8 fixed mushroom patches after all Phase 1 props.
- **Tooling and tests**
  - Extended placeholder art generator with berry bush, mushroom patch and
    four item icons.
  - New `tests/test_phase2.gd` suite and `tools/capture_phase2.gd` QC capture.

## 3. Files created

```
assets/art/environment/plants/berry_bush.png
assets/art/environment/plants/mushroom_patch.png
assets/art/ui/icons/icon_wood.png
assets/art/ui/icons/icon_stone.png
assets/art/ui/icons/icon_berries.png
assets/art/ui/icons/icon_mushrooms.png
data/item_database.gd
scripts/inventory/inventory.gd
scripts/resources/resource_node.gd
scripts/interaction/interaction_controller.gd
scripts/ui/inventory_slot.gd
scripts/ui/inventory_ui.gd
scripts/ui/hud.gd
scenes/environment/berry_bush.tscn
scenes/environment/mushroom_patch.tscn
scenes/ui/inventory_slot.tscn
scenes/ui/inventory_ui.tscn
scenes/ui/hud.tscn
tests/test_phase2.gd
tools/capture_phase2.gd
docs/PHASE_2_REPORT.md
```

Plus the standard Godot `.import` and `.uid` files generated on import.

## 4. Files modified

- `project.godot` — added `interact` (E) and `inventory` (I) input actions.
  Movement actions and all rendering/display settings are unchanged.
- `scenes/environment/tree_oak.tscn`, `tree_pine.tscn`, `rock_large.tscn` —
  attached `resource_node.gd` and set the per-scene resource defaults. Sprites,
  offsets and collision shapes are byte-for-byte unchanged.
- `tools/build_greenfield.gd` — uses `berry_bush.tscn` for the existing bush
  spots, adds eight fixed mushroom spots, and creates `Inventory`,
  `InteractionController`, `InventoryUI` and `HUD` nodes in the world scene.
  Phase 1 spot lists and RNG order are untouched.
- `tools/generate_placeholder_art.py` — new palette entries and generators for
  the berry bush, mushroom patch and four item icons.
- `scenes/world/greenfield_farm.tscn` — regenerated (new props + UI/controller
  nodes; Phase 1 props and terrain unchanged).
- `docs/PROJECT_STATUS.md` — rewritten for the Phase 2 state.

## 5. Architecture decisions

- **Data, interaction and presentation are separate.** `Inventory` is a pure
  slot model, `ResourceNode` owns a node's quantity/visual state,
  `InteractionController` coordinates target selection and atomic gathering,
  and `InventoryUI`/`GameHUD` only read and display. `player.gd` still contains
  nothing but movement/animation.
- **Atomic gathering.** The controller calls
  `get_available_harvest()` → `can_add_item()` exact check → `add_item()` →
  `harvest()`. If the node somehow yields less than planned, the difference is
  rolled back. A full or partially-fitting inventory never consumes the node.
- **Configurable nodes.** All resource gameplay values are exported and
  defaulted in each scene, so the same scripts can later support different
  trees, ore nodes or crops without hardcoded item/quantity/range logic.
- **UI is an overlay, not a pause.** The inventory is a `CanvasLayer` with a
  full-screen dim `Control`. The controller checks `inventory_ui.is_open()` and
  skips scanning and interaction; the player script is unaware of the UI, so
  movement continues. No physics pause is used.
- **Depletion only touches presentation and collision.** Trees, rocks and
  berry bushes keep their original `StaticBody2D` nodes and collision layers;
  depletion fades/hides the sprite and temporarily disables the shapes, then
  restores both on regeneration. The node itself is never freed or
  re-instantiated, so no duplicate resources can appear.
- **Stable item IDs.** String-name IDs and a single item database keep
  inventory slots, icons and names independent of resource node scenes.
- **Deterministic world.** Mushroom spots are a fixed list placed after the
  Phase 1 props without RNG draws. Rebuilding twice produces an identical
  scene (verified by SHA-256), and the original prop positions/terrain match
  the Phase 1 commit.
- **Placeholder art.** New resources and icons are procedural placeholders in
  the same palette; they are not final art.

## 6. Tests performed

### Automated (executed)

1. **Headless import** (`--import`) — assets compile; no import errors.
2. **Headless editor load** (`--headless --editor --quit`) — exit 0; no errors
   or warnings.
3. **Verbose headless run** (`--headless --verbose --quit-after 120`) — main
   scene and all dependencies load; no script errors or warnings.
4. **Phase 1 regression suite** (`tests/test_phase1.gd`) — 62/62 pass.
5. **Phase 2 suite** (`tests/test_phase2.gd`) — 159/159 pass, covering:
   - Input bindings (E/I) and item database entries.
   - World wiring: Inventory, InteractionController, InventoryUI, HUD nodes and
     all four resource sources; 86 resource nodes in total.
   - Scene defaults and preserved tree/rock/bush sprites and collisions.
   - Inventory: stacking, configurable max stacks, exact-fit acceptance,
     partial-fit rejection, zero/negative/unknown rejection, atomic failure,
     removal rules, full-inventory safety, emitted signals.
   - Resource nodes: per-node config, available harvest cap, depletion, visual
     feedback, collision retained during the fade, independent nodes.
   - Interaction: closest-target selection, per-node ranges, out-of-range
     rejection, correct item per resource, prompt text, feedback, depletion,
     inventory-full refusal, partial-fit refusal, same-node retry.
   - UI: `I` open/close, 20 slots, capacity label, slot name/quantity, live
     refresh, prompt hidden while open, E blocked, WASD movement still active,
     prompt restored after closing.
   - Phase 1 regression: normalised diagonal speed (90 px/s), continuous 360°
     heading, immediate stop, spawn/house/terrain/prop counts, camera
     follow/smoothing/limits, tree/rock/water collisions.
6. **Determinism / Phase 1 preservation checks**
   - World rebuilt twice → identical SHA-256
     (`D72C00C4A92C6436E2DADA9E9E2A2D3A3DF24B88962D692ABA6063C114B731D8`).
   - All 115 Phase 1 prop positions and the terrain `tile_map_data` are
     identical to the Phase 1 commit.
   - Oak sprite pixels are identical to the Phase 1 commit (the original PNG
     was restored after the art generator re-rasterised 120 highlight pixels
     with this machine's Pillow build).
7. **Rendered visual QC** (`tools/capture_phase2.gd`, windowed 1280 × 720) —
   captured interaction prompt, collection toast/floating text, inventory
   panel with four item types, and a depleted resource. Inspected for
   readability, icon/name/quantity alignment, empty-slot rendering, prompt
   clear/refresh and HUD contrast.

### Manual (not executed)

- Physical keyboard play (all automated input uses `Input.action_press`, which
  exercises the same actions but not real key events).
- Subjective feel of prompt/toast timing during normal play.
- Windowed/fullscreen appearance on non-720p monitors and OS scaling.
- Playing until resources are exhausted to judge pacing/economy feel.

## 7. Actual test results

Final automated runs (exit code 0):

```
tests/test_phase1.gd   62 checks, 0 failure(s)
tests/test_phase2.gd  159 checks, 0 failure(s)
```

Phase 2 suite breakdown:

```
[input and data]      23/23 pass
[inventory model]     38/38 pass
[resource nodes]      16/16 pass
[interaction]         35/35 pass
[ui]                  22/22 pass
[regression]          25/25 pass
```

Notable verified results:

- Exact-fit add fills both slots; one item over capacity is refused with the
  inventory unchanged (atomic).
- A harvest needing 2 units is refused in a one-slot inventory that can hold
  only 1; the node keeps all 5 units and the same node collects once the
  harvest fits.
- Full inventory: 0 items collected, node quantity unchanged, error message
  shown.
- Closest valid node wins across mixed ranges (5 px vs 30 px); removing it
  promotes the next closest.
- Opening the inventory clears the target and blocks `E`; the player still
  moved > 4 px with WASD while the panel was open; closing restores gathering.
- HUD prompt updated from 2 to 1 remaining immediately after a harvest.
- Phase 1 regression: diagonal speed 90 px/s, 45 px in 0.5 s, 71.57° heading
  (not 45° snapped), tree/rock stop offsets ≈ 9.07 px, water stop at
  y = 78.93 with the water top at 80.00, camera clamp at (448, 332).
- Deterministic rebuild: identical world hash across two runs; 115/115 Phase 1
  props and terrain data unchanged.

## 8. Known bugs and limitations

- **Placeholder art only.** Berry/mushroom sprites and item icons are
  procedural placeholders.
- **No respawn or regrowth.** *Resolved 2026-12-15 — resources now regenerate on
  a timer (see the addendum).*
- **Depleted solids remain solid.** *Resolved 2026-12-15 — depleted nodes now
  disable their collision and restore it on regeneration (see the addendum).*
- **Inventory is display-only.** No using, dropping, moving or splitting
  items; no drag-and-drop or mouse interaction. Slots fill in insertion order.
- **No pause.** The world keeps processing while the inventory is open (only
  gathering/targeting is blocked).
- **No save/load.** Inventory resets when the game closes.
- **Keyboard only.** No gamepad bindings; `E`/`I` are not remappable in-game.
- **Regenerating the world overwrites `greenfield_farm.tscn`.** Manual editor
  tweaks to the world scene are lost on rebuild (documented since Phase 1).
- **Art generator environment sensitivity.** Regenerating all art may subtly
  re-rasterise the oak's highlight pixels under a different Pillow build; the
  committed Phase 1 oak PNG was kept as-is. New Phase 2 assets reproduce
  normally.
- **Static mushroom spots.** Their positions are a fixed designer list, not
  randomised per playthrough.

No known critical errors, broken references or missing resources.

## 9. Remaining tasks

Phase 3 and later only (do not start without approval):

- Resource regrowth/farming, crafting, shops, economy, mining progression.
- NPCs, quests, fishing, day/night, weather, building, save/load.
- Audio buses, music and SFX; pause menu and settings.
- Mouse/drag-and-drop inventory management (move, split, use, drop).
- Final hand-drawn art pass and UI theme polish.
- Expand the map and add regions beyond Greenfield Farm.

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
& $godot --headless --path $project --script res://tests/test_phase2.gd

# Rebuild the map after editing tools/build_greenfield.gd
& $godot --headless --path $project --import
& $godot --headless --path $project --script res://tools/build_greenfield.gd

# Re-render QC screenshots (windowed)
& $godot --path $project --script res://tools/capture_preview.gd
& $godot --path $project --script res://tools/capture_phase2.gd
```

Manual checklist for the reviewer:

1. Launch the game; you should spawn on the path below the farmhouse.
2. Walk near a tree, rock, berry bush or mushroom patch — a prompt appears
   naming the resource and the remaining amount.
3. Press `E` — the item is added, a `+N` toast/floating text appears, and the
   prompt shows the new remainder. Holding `E` must not repeat automatically.
4. Stand between two resources — the closer one is prompted and collected.
5. Deplete a tree/rock/bush/mushroom patch — its sprite fades and shrinks
   away, and the node can no longer be gathered. It reappears after its
   regeneration time (180/240/120/90 s) and can be gathered again.
6. Press `I` — the inventory opens with a 5 × 4 grid, item icons, names and
   quantities. Movement with WASD still works.
7. While the inventory is open, press `E` — nothing is collected.
8. Press `I` again — the panel closes and prompts/gathering return.
9. Fill the inventory (20 slots or a stack limit) and gather — you get a
   "Inventory full" message and the resource is not consumed.
10. Walk into trees, rocks, bushes and the pond — collisions behave as in
    Phase 1; live resources still block, depleted ones do not.

---

## Addendum — Resource disappearance and regeneration (2026-12-15)

The two resource limitations above are now resolved:

- **Respawn/regrowth:** depleted resources regenerate automatically after a
  configurable delay (trees 180 s, rocks 240 s, berries 120 s, mushrooms 90 s).
  Values live in `data/resource_database.gd` and may be overridden per node.
- **Depleted solids:** depleted resources now fade/shrink away, hide completely
  and disable their collision, so the player can walk through the former
  location. Collision and the original quantity are restored on regeneration.
- Depletion no longer applies a dark `modulate` tint, removing the black
  silhouette left by the old Phase 2 presentation.
- Added `tests/test_regeneration.gd` (77 checks). The existing suites still pass:
  Phase 1 62/62 and Phase 2 159/159. See `docs/REGENERATION_REPORT.md`.

---

**Phase 2 complete.** Waiting for review before any Phase 3 work.
