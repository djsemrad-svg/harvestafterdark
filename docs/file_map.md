# Harvest Afterdark: file map
Repo `djsemrad-svg/harvestafterdark` @ `godot-phase1`. 95 scripts, about 47,000 lines of GDScript. Line counts are approximate.
Format: `file` (lines) responsibility. **Public:** main functions.

## Core
- `scripts/main.gd` (64) Main scene: creates World, WorldView and UI and runs the frame.
- `autoload/game.gd` (4.3k) All saved state and rules: saves, calendar, inventory, shops, quests, NPCs, `end_day`. **Signal:** `state_loaded`. **Public:** `new_game, load_game, write_save, read_slot, end_day, change_map, season, day_of_season, weekday, add_item, remove_item, count_item, can_fit, toast, emote, quest_event, shop_stock, shop_buy, house_level, set_house_level, rebuild_house, sync_npcs`.
- `autoload/balance.gd` (423) Every tunable number (time, player, raids, farming, mining, services, loot). `SAVE_VERSION`.
- `autoload/data.gd` (1.1k) Content dictionaries: items, obj_defs, crops, fish, npcs, shops, quests, regions, festivals, weather. Calls each module's `register`. **Public:** `def_item, item, cat_info`.
- `autoload/art.gd` (3.3k) Picture loading and caching, overrides, tiles, shores, dirt edges, snow caps, ice, building wear and icicles, characters. **Public:** `get_tile, obj_override, joined_override, override, building_art, char_image, shore_tile, dirt_tile, ice_tile, snowcap, hash2`.
- `world/world.gd` (2.6k) Per-frame world logic: input, movement, tools, farming, fishing, interact, sitting, footsteps. **Public:** `step, use_selected, interact, move_entity, box_blocked, target_tile, burst, spawn_drop`.
- `world/world_view.gd` (2.6k) Draws maps: ground, details, y-sorted things, doors, shadows, lights, weather, overlay. **Public:** `snap_camera, view_size, player_anim, update_weather, draw_weather, draw_overlay, fx_weather`.
- `world/game_map.gd` (233) One map: tiles, height, ramps, ice, objects, soil, structures, warps, tov overlays. **Public:** `tile_at, set_tile, add_obj, remove_obj, get_obj, is_solid, tile_free, level, is_ramp, add_structure`.
- `world/map_builder.gd` (928) Builds the homestead, farmhouse levels 0-3, cellar, shops, rooms and mine floors. **Public:** `homestead, house, cellar, store, forge, ranch, room, mine_floor, find_path, orient_chairs`.
- `world/map_scale.gd` (338) 2x outdoor maps, art-fitted footprints, porches and decks. **Public:** `fit_to_art, upscale, t, porch, deck`.
- `world/terrain.gd` (782) Raised ground (earth, stone, turf, boulder), steps and trails, per-world plans. **Public:** `setup, apply, plan`.
- `world/climate.gd` (169) Latitude, wind and gusts, snow amount, tree kinds, regional critters and decor, frozen ponds, cold-slowed infected. **Public:** `lat, wind, gust, snow_mult, tree_kinds, critters, dress, freeze, is_ice, cold_slow`.
- `world/winter.gd` (~290) Holiday decor, northern lights, snowballs, sled, Ridge turbines and power poles. **Public:** `setup, draw_over, aurora_night, draw_sky, pack, throw, snowball_step, start_sled, sled_step, power`.
- `world/street_look.gd` (364) Curbs, edging, road wear and winter street pictures. **Public:** `overlay, decor, sand_snow`.
- `world/path_shape.gd`, `bridges.gd`, `light_shadows.gd`, `prof.gd`: path wobble, bridge pictures, light occluders, lag timer.

## World and places
- `town_dress.gd` (717) Dresses Brightwater: homes, yards, sidewalks, street props, survival scene.
- `districts.gd` (812) Residential, Industrial, Riverlands: layouts, rooms, containers, unlocks.
- `coast.gd` (459) Gull Point: sea, beach finds, the Drowned, Wreckers.
- `hollow.gd` (265) Cedar Hollow and its grove forage.
- `halvorsen.gd` (164) Halvorsen campus and Lab 6.
- `raiders.gd` (267) Dry Creek and farm raider raids.
- `riverside.gd` (292) Riverside Row.
- `refugees.gd` (478) The refugee camp and story thread.
- `restoration.gd` (280) The Ledger's five projects.
- `tavern.gd` (252) Lantern Post interior and patrons.
- `relics.gd` (295) Curio Cabinet and relics.
- `river_posts.gd` (204) Riverbank guard posts.
- `zoo_dress.gd` (224) Modern Zoo props.
- `tall_grass.gd` (147) Tall grass.
- `woodland.gd` (54) Tree regrowth.
- `dresser.gd` (343) Auto room dressing.
- `decorate.gd` (209) Move furniture.
- `sandbox.gd` (68) Weapons test arena.
- `yard.gd` (144) Jo's work yard. **Public:** `built, tier, setup, morning, build, apply`.

## Farming and animals
- `farm_care.gd` (59) Crop quality, fertilizer, pests, frost, crows.
- `livestock.gd` (111) Barns, hutches, doghouses, animals.
- `first_week.gd` (110) Day 1-7 goals.
- `tutorial.gd` (163) First-steps tutorial.
- `angling.gd` (85) Fish sizes, journal, bait shack.
- `fish_spots.gd` (95) Bubbling fishing spots.

## Zombies and combat
- `infected.gd` (492) Infected looks, sight, movement, attacks. **Public:** `make_look, spawn, sight, update`.
- `combat.gd` (1.1k) Attacks, projectiles, damage, status effects, explosions, fire. **Public:** `attack, aim, damage, stun, update_projectiles, impact`.
- `brains.gd` (199) and `scripts/ai/bt_*.gd` (16 tasks) LimboAI trees: investigate, groan, herd, way round, patch up, enrage, last stand.
- `autoload/zombie_decay.gd` (487) Decay stages, wounds, posture, limp.
- `gore.gd` (219) Blood, bodies, stuck arrows, glowing eyes.
- `hordes.gd` (47) Horde nests.
- `injuries.gd` (69) Bleeding, infection, breaks, sickness items.
- `repairs.gd` (83) Raid damage to structures.
- `contracts.gd` (189) Cole's board, bosses, achievements.
- `mine_folk.gd`, `mine_lights.gd`, `deep_mine.gd` (298), `stones.gd`: mine survivors, mine lights, floors 1-100 loot and lifts, Unusual Stones.

## Inventory and crafting
- `autoload/arsenal.gd` (315) Weapons, gear, ammo, loot tables. **Public:** `register, roll_loot, weapon_desc, gear_desc`.
- `autoload/catalog.gd` (620) Items from items.csv, station footprints, recipes. `FOOTPRINT`.
- `autoload/items_db.gd`, `gear_db.gd`: generated. Do not edit.
- `autoload/icon_gen.gd` (356) Fallback icons.
- `detector.gd` (165) Metal detector and buried finds.
- `safehouses.gd` (28) Sleeping bag.

## NPCs, story, audio
- `townsfolk.gd` (792) Background people and roles. **Public:** `refresh, update, anim, talk`.
- `wildlife.gd` (374) Critters, including hares, frogs and gulls.
- `story.gd` (156) Year 1 story beats.
- `festivals.gd` (641) and `fest_games.gd` (519) Festival days, range, maze.
- `radio.gd` (370) Ham radio bulletins.
- `talk.gd` (117) Dialogic bridge.
- `describe.gd` (204) E-lines.
- `autoload/mi_chars.gd` (520) LimeZu character composition.
- `autoload/sfx.gd` (388) Sound effects and voices. **Public:** `play, step, voice, zombie`.
- `autoload/soundscape.gd` (474) Music playlists and ambience. **Public:** `ambience_targets`.

## UI
- `ui/ui.gd` (3.9k) Title, creator, HUD, every window. **Public:** `open, close_all, say, dialogue, update_hud, build_hud`.
- `ui/ui_kit.gd` (712) Theme, frames, fonts, meters.
- `ui/keys.gd` (93) Rebinding and controller. **Public:** `move_dir, held, label`.
- `ui/picture_map.gd` (140) Map-tab picture.

## Tests
- `tests/test_runner.gd`: 625+ checks in `run_<name>()` sections, run with `--only=<name>`.
- `tests/screenshots.gd`: screenshot modes, run with `--only=<mode>`.

## Data tables (5-line samples)
`design/items.csv` (692 rows) feeds `tools/build_items.py`, which writes `items_db.gd`.
```
Name,ID,Category,Status,Source,Where / Made At,Ingredients,Use / Effect
Basic Hoe,hoe,Tool,Existing,Starter,Starting gear,,Tills 1 tile
Copper Hoe,hoe_copper,Tool,Existing,Upgrade,Anvil,Basic Hoe + Copper Bar x5,Charge to till 3 tiles in a line
Iron Hoe,hoe_iron,Tool,Existing,Upgrade,Anvil,Copper Hoe + Iron Bar x5,Charge to till 5 tiles in a line
Silver Hoe,hoe_silver,Tool,Existing,Upgrade,Anvil,Iron Hoe + Silver Bar x5,Charge to till a 3x3 area
```
`design/weapons.csv` (98) and `weapons_added.csv` (33) feed `tools/build_gear.py`, which writes `gear_db.gd`.
```
Name,Rarity,Category,Type,Damage,Projectiles,Attacks/s,DPS,Range (tiles),Crit %,Durability,Stamina Cost,Mag Size,Reload (s),Ammo,Noise (0-5),Base Trait,Passive,Combat Ability,Bonus Abilities (Legendary),Base Weapon,How to Obtain,Unique Look,Flavor Text,ID
Kitchen Knife,Normal,Melee,Blade,12,1,2,24.0,1,10,60,4,,,,1,"Fast stab; stealth kill from behind",,,,,"Homes, kitchens, restaurants",,,MEL-001
Splintered Club,Normal,Melee,Blunt,14,1,1.2,16.8,1.3,5,90,7,,,,2,Light stagger on hit,,,,,Starting weapon,,,MEL-000
```
`design/gear.csv` (100) feeds `gear_db.gd`.
```
Name,Rarity,Slot,Weight Class,Armor,Bonus HP,Move Speed %,Stamina Regen %,Bite Resist %,Noise %,Carry Slots,Durability,Base Trait,Passive,Combat Effect,Bonus Abilities (Legendary),Base Item,How to Obtain,Unique Look,Flavor Text,ID
Baseball Cap,Normal,Head,Light,1,0,0,0,0,0,0,40,Shades eyes: +10% vision range in daylight,,,,,"Homes, gas stations, sporting goods stores",,,HEAD-001
```
`design/gun_balance_nov21.csv`: old and new numbers for 17 guns, used by `Balance.gun_tuning`.
```
ID,Name,Rarity,Old Damage,Old Attacks/s,Old sustained DPS,New Damage,New Attacks/s,New sustained DPS
pistol_9mm,9mm Pistol,Normal,22.0,3.0,51.6,20,2.7,43.1
```
JSON indexes written by the tools:
```json
// art/buildings/index.json (71): door column and picture size
{"archive": {"door": 40, "h": 160, "w": 96}}
// art/held/index.json (60): grip, front hand and muzzle on the held picture
{"pistol_9mm": {"grip": [1, 5], "fore": null, "muzzle": [10, 1]}}
// art/animals/index.json (34): frame size, count, direction rows
{"chicken_0": {"fw": 16, "fh": 16, "n": 6, "rows": {"side": 0, "down": 1, "up": 2}, "face": "left"}}
// art/characters/mi/index.json: part -> key -> main colour (body, eyes, outfit, hair, acc)
{"body": {"01": "#bf8b78", "02": "#ffcbb0"}}
```
- `tools/*.json` (limezu_swap, limezu_sweep, winter_plants, pixeltiers_map, place_map, new_gems, crop_fish_colours): lists that tell the art tools which files to skip or map.
- `dialogue/*.dtl` (35): Dialogic timelines; the characters are in `dialogue/characters/`.
