# Love Gotchi

Godot 4 project scaffold for **Love Gotchi**, an open-world 16-bit cozy-noir sandbox dating simulator, murder mystery, and psychological exploration game set in **Pinehollow** and **Apt. 8**.

## Structure

- `project.godot` — Godot 4.3+ (`GL Compatibility`) project file configured for nearest-neighbor pixel art (`640×360` scaled to `1280×720`) and modular autoloads.
- `scenes/main.tscn` — Playable Apt. 8 vertical-slice prototype scene (`Stage` + `HUD`).
- `scripts/`
  - `main.gd` — Wires exploration, door knocking, Detective Vance dialogue, basement reopen toggle, and notebook updates.
  - `prototype_world_data.gd` — **Provisional** room layouts, test evidence, and test thoughts (kept separate so canon `res://data/` stays untouched).
  - `prototype_stage.gd` — Procedural 2.5D isometric diorama cutaway renderer (floating slab, cutaway walls, depth-sorted props/NPCs, warm-vs-noir lighting, rain) and 8-directional floor movement.
  - `prototype_hud.gd` — Location strip, dialogue box with choices, toast notifications, and `Tab`/`J` Notebook (`Residents`, `Evidence`, `Thoughts`).
- `scripts/autoload/`
  - `data_registry.gd` — Loads separate JSON data domains from `res://data/`.
  - `game_state.gd` — Separates permanent world state, active murder configuration, triggered events, and Partial Legacy snapshots.
  - `relationship_system.gd` — Separate friendship, romance, and trust tracks with no passive decay, activity preferences, and freeze-on-death legacy snapshots.
  - `investigation_system.gd` — Evidence tracking across the four reasoning categories (`opportunity`, `motive_or_intent`, `pattern`, `responsibility`).
  - `thought_system.gd` — 4-stage Hybrid Internalization (`ENCOUNTERED`, `DISCOVERED`, `INTERNALIZING`, `INTEGRATED`) with limited active slots (never gating essential clues).
  - `dialogue_manager.gd` — JSON dialogue graph loader and condition checker.
- `data/` — Separate canon data domains:
  - `core/game_info.json`
  - `characters/characters.json`
  - `relationships/relationships.json`
  - `dialogue/schema.json`
  - `murders/murder_config.json`
  - `evidence/evidence.json`
  - `thoughts/thoughts.json`
  - `events/events.json`
  - `locations/locations.json`
  - `endings/endings.json`
- `assets/` — Placeholder folders for `sprites/`, `tilesets/`, `ui/`, `audio/`, and `fonts/`.

## Provisional Technical & Prototype Defaults (Not Canon)

These defaults are easy to adjust once final specs are confirmed:
- Godot target feature flag: `4.3` (`GL Compatibility` renderer)
- Base viewport: `640x360` scaled to `1280x720` (`viewport` stretch mode, nearest-neighbor filter)
- Active thought slots: `3` (`ThoughtSystem.max_active_slots`)
- Temporary floor layout (`1F–4F` door placement for Miku, Nova, Dr. Elena, Clara, Lilith, Vivienne, Maya), test evidence, and `[PROTOTYPE]` lines live strictly in `scripts/prototype_world_data.gd` and `scripts/main.gd`.

## Canon Safeguard

Only facts established in Parts 1 & 2 of the master design prompt are populated in `data/`. Unestablished details (apartment assignments, occupations, biographies, businesses, extra residents, exact murder clues, and endings) are left `null` or empty to be filled from your existing character and lore documentation.

## Playing the Prototype in Godot

1. Open **Godot 4.3+** (Project Manager).
2. Click **Import** and select `love_gotchi/project.godot`.
3. Press **F5** to launch straight into Apt. 8 (Front Entrance).
4. **Controls:**
   - `W` / `A` / `S` / `D` or `Arrow Keys` — Walk in 2.5D isometric space
   - `E` / `Enter` / `Space` — Interact, enter doors, climb stairs, knock, advance dialogue
   - `Tab` or `J` — Open/close MC's Notebook (**Residents**, **Evidence**, **Thoughts**)
   - `Esc` — Close Notebook or advance dialogue
5. Talk to **Detective Vance** outside Apt. 8 to test the basement reopen option and inspect the scrubbed-clean boiler room downstairs.
