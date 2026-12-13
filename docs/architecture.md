# Harvest Afterdark: architecture

## Engine and target
- Godot 4.7.2, GDScript, GL Compatibility renderer.
- Viewport 480 x 270, integer-scaled to 1440 x 810 (3x), `stretch=canvas_items`, aspect `expand`.
- 16 px tiles; people 16 x 32 (LimeZu generator). Outdoor maps in `MapScale.SCALED` are designed on a grid and built 2x.
- Repo `djsemrad-svg/harvestafterdark`, branch `godot-phase1`. Main scene `HarvestAfterdark.tscn` (`scripts/main.gd`).
- Addons: Dialogic 2 (conversations), LimboAI 1.8.1 GDExtension (behaviour trees).

## Autoloads (load order)
`Balance` (numbers) > `Data` (content) > `Art` (pictures) > `Sfx` > `Soundscape` > `Game` (state and rules) > `Dialogic`.

## Core loop
- **Clock:** 10 game minutes = 7 real s (`Balance.time.real_sec_per_10_min`). Day 6:00 am to 2:00 am pass-out; midnight warning. Clock stops in any overlay, dialogue or the fishing minigame.
- **Calendar:** 4 seasons x 30 days, 120-day year (`Game.season()`, `day_of_season()`, `year()`).
- **Frame:** `main._process` > `World.step(dt)` (input, player, tools, combat, `Infected.update`, `Combat.update_projectiles`, NPCs, `Townsfolk`, `Wildlife`) > `WorldView` redraw (ground, y-sorted things, weather, overlay above the dark) > `UI.update_hud`.
- **Night:** darkness from time of day; lights from objects (`obj_defs.light`), structures and `map.lights`; occluder shadows (`LightShadows`).
- **Farming:** hoe tills `map.soil`, seeds plant `soil.crop`, watering sets `soil.w`; growth, quality, pests, frost, crows overnight.
- **Scavenging:** district and wild maps rebuilt per visit; containers roll `Arsenal.roll_loot` by loot tags, refill after 7 days.
- **Infected:**
  - Spawned per map visit by table (day and night counts).
  - Behaviour via `Brains` trees, else the code in `Infected`.
  - Night raids on the farm from `Balance.raids` (grace 4 days, chance grows per season, 6 pm warning, 10 pm arrival).
  - Raider raids from Dry Creek. Horde nests per district. Radio hordes.
- **End of day:** `Game.end_day(reason)`:
  1. advance the day
  2. crops
  3. animals and conditions
  4. overnight jobs (tool upgrades, Jo and Hal builds, yard, greenhouse)
  5. trade crate sales
  6. daily content and festivals
  7. quests, story, radio, Yard and Winter morning hooks
  8. report
  9. save
  10. 6:00 am

## State and saves
- `Game.state`: one Dictionary, everything saved (character, mode, day, time, money, meters, inventory, tools, `maps_dyn`, npcs, quests, flags, terrain plans, story, restore, etc.).
- `Game.maps`: persistent maps rebuilt each load from `state.seed` by `MapBuilder` and modules. Dynamic `objects` and `soil` are the same Dictionaries stored in `state.maps_dyn[id]`, so they save automatically.
- A map whose `layout` id changed is rebuilt fresh. `Game._fit_house` carries the farmhouse contents over.
- Files: `user://saves/<mode>_<slot>.json` (Survivor and Adventure, 3 slots each), `user://backups/`, `user://settings.json`.
- `Balance.SAVE_VERSION`: newer saves are refused; older ones are migrated by fill-ins and once-only flags (`state.flags._*`, `state.terrain._*`).
- Saving happens only at the end of the day (bed, pass-out) and at new-game creation. Survivor bites roll back to the last bed save.
- **Signals:** `Game.state_loaded`. Everything else is direct calls: `Game.quest_event(type, data)`, `Game.toast()`, `Game.emote()`, `Game.change_map()`, `Sfx.play()`, `Talk.play()` (Dialogic signal events `shop`, `give`, `gold`, `friend`, `flag`, `quest`, `toast`, `story:<x>`).

## Content model
- Content is GDScript dictionaries, not Resources: `Data.items`, `obj_defs`, `crops`, `fish`, `npcs`, `shops`, `quests`, `regions`, `festivals`, `weather`.
- Modules add their own content in `static func register(d)`, called from `Data._init`.
- Item and gear spreadsheets are converted by tools into `items_db.gd` and `gear_db.gd` (generated; do not edit).
- Art override: any PNG under `res://art/` replaces code-drawn art.
  - `tiles/<type>[_<season>][_<v>]`
  - `objects/<type>[_<season>][_<v>]`, `_c<mask>` for joined fences, `_f<n>` for animation frames
  - `icons/<id>`, `held/<id>`, `decor/<n>`, `trees/<kind>_<season>`
- `tools/import_packs.py <packs> art` rebuilds `art/` from the asset packs; tools are chained at its end.

## Conventions (strict)
- **Art:** LimeZu first ("IF LIMEZU HAS IT, USE IT"). Draw only what no pack has, in LimeZu's palette with its slate outline (#3a3a50 / #46465e). No Stardew IP.
- **Height:** every map or world idea includes height (`Terrain` rises, steps, trails).
- **Numbers** go in `Balance`, **content** in `Data` or a module's `register`, **pictures** come from a tool in `tools/`.
- Module = `class_name X extends RefCounted` with static functions; per-world state in `Game.state.<key>` via `X.st()`.
- Things placed by a module each load carry a marker flag (`holiday`, `fest`, `camp`, `rpost`, `ridge_power`) and are removed and re-added.
- **Comments:** a `##` block at the top of each module; dated notes quoting Daniel where they drove a change.
- **Tests:**
  - `tests/test_runner.gd`: one `run_<name>()` per feature, `check(name, pass, detail)`. Run one with `-- --only=<name>`. The full run takes about 7 min and must pass.
  - Screenshots: `tests/screenshots.gd -- --only=<mode>` (`tour`, `wholemap`, `tiledump`).
- **Git:** commit as Claude with the co-author trailer, push `godot-phase1`, check with `git ls-remote`.
- **Reports to Daniel:** plain words, no em dashes, numbered steps, pictures for anything visual, never claim untested features work.

## Folder structure
```
HarvestAfterdark.tscn, project.godot
scripts/autoload/   Balance Data Art Sfx Soundscape Game + Arsenal Catalog MiChars IconGen DistrictArt ZombieDecay, *_db (generated)
scripts/world/      World (logic), WorldView (drawing), GameMap, MapBuilder, MapScale, Terrain, one file per system
scripts/ai/         LimboAI behaviour-tree tasks (bt_*.gd)
scripts/ui/         UI, UIKit, Keys, PictureMap
dialogue/           Dialogic timelines (*.dtl), characters/, harvest_style.tres
design/             items.csv, weapons.csv, weapons_added.csv, gear.csv, gun_balance_nov21.csv, STORY_OUTLINE.md, DIALOGUE_GUIDE.md, limezu_refs/
tools/              Python art and data converters (import_packs.py and ~75 chained tools)
art/                generated pictures (tiles objects trees icons held decor ui characters terrain street ...); art_orig/ = pre-recolour originals (ignored by Godot)
audio/              music/, ambience/, sfx/, CREDITS.md
tests/              test_runner.gd(.tscn), screenshots.gd(.tscn)
addons/             dialogic, limboai
```
