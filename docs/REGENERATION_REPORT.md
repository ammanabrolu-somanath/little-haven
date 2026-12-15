# Resource Disappearance & Regeneration — Completion Report

**Date:** 2026-12-15
**Engine:** Godot 4.5 stable (`4.5.stable.official.876b29033`)
**Project:** `C:\Users\ADMIN\Desktop\little haven`
**Result:** Implemented and verified. Phase 1 **62/62**, Phase 2 **159/159** and
regeneration **77/77** checks pass. No Phase 3 features were started.

---

## 1. Implementation summary

Depleted resources no longer remain as dark silhouettes. A depleted node now:

1. stops being harvestable immediately,
2. shrinks and fades out (alpha only — the original RGB is never darkened),
3. hides completely when the animation finishes,
4. disables its collision shapes so the player can walk through,
5. starts a one-shot regeneration timer,
6. restores quantity, collision, scale and modulation when the timer expires,
7. plays a small regrowth animation, then becomes gatherable again.

The node instance, parent and position never change, so regeneration cannot
create duplicate resources.

## 2. Architecture

- **`data/resource_database.gd`** — central configuration:
  - Wood/trees: 180 s
  - Stone/rocks: 240 s
  - Berries/berry bushes: 120 s
  - Mushrooms/mushroom patches: 90 s
- **`ResourceNode`** — one shared lifecycle state machine used by all four
  resource scenes:

  ```
  AVAILABLE → DISAPPEARING → DEPLETED → REGROWING → AVAILABLE
  ```

  - `regeneration_enabled` (default true)
  - `regeneration_seconds` (default `-1`, meaning use the database)
  - `disappear_duration` (default 0.35 s)
  - `regrow_duration` (default 0.30 s)
  - `disappear_scale` (default 0.2)
  - Signals: `depleted`, `disappear_finished`, `regeneration_started`,
    `regenerated` (plus the existing `harvested`).
- **Physics-process tween and Timer** are used so animations and timers advance
  deterministically with the physics loop and match the existing headless test
  style. The Timer is one-shot, created once per node and stopped until needed.
- **No world manager, no per-frame polling, no re-instantiation.** A node-local
  timer is independent of camera visibility and player distance.
- **`InteractionController` and `Inventory` were not modified.** Existing
  `can_harvest()` gating already excludes disappearing, depleted and regrowing
  nodes from targeting.

## 3. Requested safeguards

1. **Immediate harvest lockout:** `_begin_disappearance()` sets the state before
   signals are emitted, and `can_harvest()` / `harvest()` / `get_available_harvest()`
   all reject non-`AVAILABLE` states.
2. **Original scale and modulation:** cached once in `_ready()` and restored
   exactly after regrowth. Fade/regrow animations only interpolate toward those
   cached values; they never apply a dark RGB tint.
3. **Timer starts after the fade:** the timer is started from
   `_finish_disappearance()`, never from `harvest()`. The new suite verifies the
   timer is stopped during the disappearance and running afterwards.
4. **No accidental restarts / duplicates:** one Timer is created in `_ready()`;
   `_start_regeneration_timer()` is guarded by `DEPLETED` state and the node
   quantity; `_finish_disappearance()`, `_finish_regrowth()` and the timeout
   handler are all state-guarded. Tests confirm exactly one Timer child and one
   `regenerated` signal per cycle.
5. **Repeated cycles for every type:** tree, large rock, berry bush and mushroom
   patch each complete three depletion/regeneration cycles in the suite.

## 4. Files created

```
data/resource_database.gd
tests/test_regeneration.gd
docs/REGENERATION_REPORT.md
```

## 5. Files modified

- `scripts/resources/resource_node.gd` — lifecycle, timer, tweens, collision,
  restoration; removed the old `depleted_modulate`, `depleted_sprite_scale` and
  `hide_when_depleted` exports.
- `scenes/environment/mushroom_patch.tscn` — removed the obsolete depleted
  visual overrides.
- `scenes/world/greenfield_farm.tscn` — removed the same two obsolete property
  lines from the eight mushroom instances. No positions, terrain, names or
  resource counts changed.
- `tests/test_phase2.gd` — two assertions updated (see §7).
- `docs/PROJECT_STATUS.md`, `docs/PHASE_2_REPORT.md` — documentation updates.

Not modified: player, camera, inventory, interaction controller, item database,
UI, world generator RNG/layout, farmhouse, flowers and pebbles.

## 6. Automated test results (actual)

Commands run with the project's Godot 4.5 binary:

```powershell
& $godot --headless --path $project --script res://tests/test_phase1.gd
& $godot --headless --path $project --script res://tests/test_phase2.gd
& $godot --headless --path $project --script res://tests/test_regeneration.gd
& $godot --headless --verbose --path $project --quit-after 120
```

Actual output:

```
tests/test_phase1.gd        62 checks, 0 failure(s)
tests/test_phase2.gd       159 checks, 0 failure(s)
tests/test_regeneration.gd  77 checks, 0 failure(s)
```

The verbose runtime load produced no script errors, missing resources or
unknown-property warnings.

Regeneration suite breakdown:

```
[regeneration database]       7/7
[disappearance]              15/15
[timer configuration]         8/8
[regrowth and restoration]   12/12
[repeated cycles]            17/17
[distance independence]       4/4
[interaction after regrowth]  8/8
[disabled regeneration]       6/6
```

Coverage highlights:

- 180/240/120/90-second configuration and per-node overrides.
- Fade/shrink progression, RGB preservation and final hidden state.
- Collision disabled after the fade and restored before regrowth completes.
- Timer does not run during the fade; starts afterwards with the right wait.
- Regeneration completes while the player is over 1000 px away.
- Quantity, scale, modulation and collision shape restored.
- Resource re-targeted and gathered again after regrowth.
- Three full cycles per resource type, same instance/parent/position, one Timer,
  one signal per cycle, no duplicate resource instances.
- `regeneration_enabled = false` and zero-second regeneration stay depleted
  without duplicate timers or harvests.

### Visual QC (windowed run, not headless)

A tree next to the player was harvested to depletion and captured mid-fade and
after the fade:

```
base modulate=(1.0, 1.0, 1.0, 1.0)        base scale=(1.0, 1.0)
mid-fade modulate=(1.0, 1.0, 1.0, 0.8549) scale=(0.8839, 0.8839) state=DISAPPEARING
depleted modulate=(1.0, 1.0, 1.0, 0.0)    visible=false
collision_disabled=true                   state=DEPLETED  timer_left=179.6
```

The screenshots confirm the tree fades out with its original colours (no black
silhouette), leaves no residue at its position, and is replaced in the
interaction prompt by the next nearest tree.

## 7. Legitimate updates to existing Phase 2 checks

Only two assertions changed, both because they encoded the old presentation that
this feature replaces:

1. `"depleted mushroom patch hides its sprite"` asserted immediate hiding.
   It now asserts that the mushroom starts its disappearance animation.
2. `"depleted tree gets visual feedback"` asserted a changed `modulate` caused by
   the dark tint. It now asserts that the tree starts its disappearance
   animation. The dark tint was the source of the black silhouette.

The Phase 2 suite still contains 159 checks and passes 159/159.

## 8. Known limitations / edge cases

- The configured regeneration delay starts **after** the disappearance
  animation, so total time from depletion is `disappear_duration + timer`.
- The resource is visible and solid during regrowth but becomes harvestable only
  after the growth animation completes.
- If the player stands exactly on a returning resource, collision is restored at
  the timer timeout and Godot must resolve the overlap on movement. No special
  player-push logic was added (outside this scope).
- Regeneration is session-only; it is not persisted across closing/reopening the
  game (save/load is out of scope).
- A node authored with `initial_quantity <= 0` starts hidden and stays depleted;
  it does not enter a regrowth loop.
- Changing `regeneration_seconds` while a timer is already running does not
  change that timer's current wait.

## 9. Scope confirmation

No farming, crafting, shops/economy, NPCs/quests, fishing/mining progression,
day/night, weather, building, save/load or other Phase 3 work was implemented.
No commits or pushes were made.
