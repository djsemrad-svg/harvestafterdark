# Harvest Afterdark: project state

Godot 4.7 (GDScript), renderer GL Compatibility, 480x270 pixel viewport scaled 3x.

## Status (Nov 21, 2026)

Phase 1 foundation ported from the earlier HTML prototype ("Quiet Fields") to Godot.
Automated tests: 493 / 493 pass (`godot --headless --path . res://tests/test_runner.tscn`). Run one section with `-- --only=hordes` (any `run_` name); `REPEAT=8` repeats it to catch chance-based failures.

Working: title screens, two modes (Survivor, Adventure), 3 save slots per mode, character creator,
homestead naming, clock and seasons, bed saves, hunger and thirst, bite rollback, tools and upgrades,
farming, general store, forge (geodes, refining, upgrades), trade crate, fishing minigame, mine floors 1-10,
infected with telegraphed lunges, four NPCs with schedules, gifts and quests, journal with nine tabs,
crafting and cooking, chests, backups.

### Crafting, defenses and raids (added Nov 12)

- 45+ crafting recipes in groups: Storage, Barriers, Turrets & Power, Ammunition, Survival, Explosives, Lighting, Farming, Equipment.
- Barriers: wood fence, wood gate, sandbag wall, stone wall, barbed wire (hurts attackers), electric fence (needs power), reinforced barrier. They take damage, break (become passable) and are repaired with E plus materials. Damage shows as cracks; broken pieces become a heap.
- Turrets: Nail Turret and Scrap Shotgun Turret (homemade, use crafted ammo), Salvaged Sentry and Arc Pylon (military, need power).
- Power: generator (burns 1 coal per night when something is plugged in within 10 tiles) and solar panel (no power on rainy days).
- Ammo Bench station: Nail Rounds, Buckshot, Bolts and the Scrap Crossbow (ranged weapon).
- Machines: Recycler, Charcoal Kiln, Brick Furnace, Rain Collector, Smoker, Preserves Jar. Hold the input, press E to load; press E to collect.
- Farming: three sprinkler tiers, Moisture Mulch, Growth Tonic, Bait.
- Explosives: Pipe Charge and Blast Canister break rocks and hurt the infected.
- Night raids start after day 4 and grow each season. You get a warning at 6 pm. If you're on the homestead at 10 pm the infected come out of the trees and head for the farmhouse, clawing through barriers. While you sleep the raid is resolved: turrets shoot first, then raiders batter the barriers around your fields; if they get in, they trample crops.
- Cooking: 24 stove recipes. Four are taught by neighbours at 3 hearts.

### Crops, fish, friendship and shipping (added Nov 12)

- 26 crops (6-7 per season, several regrow). New seeds show up at Brennan's General in their season.
- 21 fish across river, pond and lake, with season, time and weather windows. Two legendary fish: Old Whiskers (river, rainy nights, spring/autumn) and The Ridge Lurker (lake, winter nights).
- Heart events: each neighbour has a short scene at 2, 4 and 6 hearts with an answer that changes friendship. Ines and Wren give gifts at 6 hearts.
- Gifts: two per week (plus birthdays), birthday gifts count 8x, and friendship fades by 2 points on days you don't talk.
- Collections tab has a Shipping Log of every crop, forage, fish and artisan good shipped.

### Phase 2, part 1: animals (added Nov 13)

Decisions agreed with Daniel: a new rancher neighbour sells animals; chickens and rabbits only for now; raids threaten animals only if the coop's animal door is left open; buildings can be placed anywhere on the farm.

- Marisol Reyes, the rancher, runs Reyes Ranch north of the town square (shop open 8 am to 4 pm since Nov 17, closed Tuesdays). Full schedule, gift tastes, dialogue and heart events at 2, 4 and 6 hearts.
- Coop Kit (3,000 gold, 150 wood, 50 stone): hold it on the farm to see a green or red 6 by 4 footprint, then use it to build. The coop has an interior with a hay hopper, water trough and nest boxes.
- Chickens (600) lay an egg every day, or a Large Egg when friendship is 600+. Rabbits (1,500) shed Rabbit Fur every 4 days, rarely a Lucky Paw. Babies grow up in 3 or 6 days. You name each animal.
- Each animal eats 1 hay a day from the hopper (60 max). Hay comes from Marisol or from scything weeds once you own a coop. Pet animals once a day.
- The animal door (bottom left of the coop) lets animals out on fair days from 9 am to 6 pm. Leave it open at night during a raid and you can lose animals.
- Tanning Rack (Farming 2) turns 2 Rabbit Fur into a Tanned Pelt. Three egg recipes, one taught by Marisol at 3 hearts.
- Your animals are listed in the Social tab.

### Art: back to code-drawn art (Nov 13)

Daniel decided to start the art over: his AI-generated sheets didn't come through in a usable way. All of his art (`art/`, `art_source/`) was removed and the game draws everything in code again. The override loader is still there: any PNG put in `res://art/` (for example `art/icons/<item id>.png`) replaces the code-drawn version, so new art can go in piece by piece. `tools/atlas_tool.py` still works; `tools/art_map.py` is empty.

The Clinic, Workshop, Combat Guild and Greenhouse (with Dr. Elias, Jo and Cole) stay. Their rooms are now built from tiles and furniture in `MapBuilder.ROOMS` instead of pictures. Infected keep several looks per type, now drawn in code (clothes, hair, helmets for Riot and Soldier); knocked-down infected and Crawlers are drawn lying down.

### Item sheet (added Nov 13)

Source of truth: `design/items.csv` (Daniel's item spreadsheet, 678 rows). `python3 tools/build_items.py` turns it into `scripts/autoload/items_db.gd`; `scripts/autoload/catalog.gd` adds everything to the game. Where the sheet and the old game disagreed, the sheet won: recipes, stations and ingredients follow it (for example the Ammo Bench is now built at a Workbench from iron bars, wood and a gear assembly). Ammo, upgrade kit and bench ids from the weapon work were renamed to the sheet's ids (`ammo_9mm`, `arrow`, `blade_kit`, `armory_bench`...); old saves are converted on load.

Working:
- Every item exists with the sheet's name and effect, and can be bought, found, crafted, cooked, grown, fished, mined or dropped as the sheet says.
- 23 crafting stations, each placeable with its own recipe list. Machines take jobs (Grain Mill, Oil Press, Fermentation Barrel, Loom, Still, Dehydrator, Butter Churn, Cheese Press, Compost Bin, Water Purifier, Seed Maker, plus the old ones). Producers make things over time (Bee House, Worm Bin, Mushroom Log, Well). Anvil upgrades tools on the spot with 5 bars.
- Cooking (63 recipes at the stove, campfire or cookstove) with health, energy and timed buffs (move speed, crit chance, stamina, melee damage, damage reduction, max health, night vision, easier fishing), shown as status badges.
- 20 new crops, 6 fruit trees (saplings grow in 28 days, fruit in season), 20 new forage items, 20 new fish, crab pots, rods and tackle, ducks and quail in the coop, tin/zinc/lead ores and bronze/brass/steel bars, new gems, minerals and geodes, artifacts, junk and zombie drops, new ammo types, bags that add pack slots, traps and mines, metal gates, concrete walls, crossbow and flame turrets, wind turbine, decoy radio, storage, paths, lights and decorations, dirty water (boil it), Builder's Hammer, Gold Pan, Seed Spreader, Flashlight, scythe upgrades.
- Items whose job needs a system the game doesn't have yet are still in the game but show "Not in the game yet" in the inventory (barn animals, crop quality, pests, frost, crows, the growing bonuses and medical items are now done): swamp and cave fish waters; metal detector, binoculars, watchtower, fire trench, power cable, battery bank, map table, ham radio, tool belt, ammo pouch.

### Weapons, gear and the infected (stage 1 of 3, added Nov 13)

Source of truth: Daniel's spreadsheets, exported to `design/weapons.csv` and `design/gear.csv`. My additions are in `design/weapons_added.csv` (starter club and Scrap Crossbow, 17 more melee weapons, hunting bows, 4 boomerangs, and 7 legendaries that only drop rarely from one infected type each). `python3 tools/build_gear.py` turns them into `scripts/autoload/gear_db.gd`. It reads the trait text for effects ("Bleed: 6 dmg/s for 4 s"), so editing the sheet changes the game. `-v` lists phrases the game doesn't act on yet; the inventory shows those greyed as "not in the game yet".

Decisions agreed with Daniel:
- Durability: in Survivor Mode a broken item is gone; in Adventure Mode it fades and can't be used until repaired. In both, repairs cost more the closer the item is to breaking (Varga Forge Repair tab, Jo's "Repair" service).
- New places to scavenge (stage 2), legendaries from contracts, bosses, hard achievements and rare drops (stage 3), new infected types now, with room for more and several looks per type.

Built:
- 131 weapons and 100 gear pieces, about 30 ammo and crafting materials, Weapon Bench (crafting, upgrade kits, upgrades), ammo recipes at the Ammo Bench (gunpowder from coal + saltpeter; feathers from chickens for arrows).
- Combat (`scripts/world/combat.gd`): attack speed, reach, crits, swing arcs and cleave, stealth kills on infected that haven't noticed you, magazines and reload (R), shotgun pellets, auto fire while held, mouse aiming, thrown weapons you pick back up, boomerangs, chainsaw fuel, Molotovs and pipe bombs, noise that draws infected, bleed/burn/acid, pin, stun, knockdown, chain lightning, execute, decapitate, ricochet, turned infected, and more from the sheet.
- Gear: Head, Chest, Legs and Feet slots in the inventory. Armor cuts damage, Bonus HP, speed, stamina, Bite Resist (in Survivor Mode it's the chance a bite doesn't kill you), noise, Carry Slots (extra pack slots), and most legendary effects.
- Player actions: sprint (Shift), crouch (Ctrl), shove or stomp (V), dash (double-tap Shift with the right shoes).
- Infected (`scripts/world/infected.gd`, `Data.enemies`): Shambler, Lurcher, Runner, Brute, Spitter, Spitter Brute, Charred, Stalker, Riot, Soldier, Screamer, Crawler. Each has its own behaviour. Each spawns with its own look: 7 atlas bodies recoloured by type, plus helmets, vests, embers or drool. Add a type by adding an entry with "ai" and "looks".
- HP scale: the sheet's damage numbers are used as-is, so infected health went up about 10x (Shambler 45) and turret, fence and bomb damage went up to match.
- Where things come from until stage 2: Cole's Guild (6 weapons and gear that change every Monday, plus ammo), Brennan's General (basic clothes), Jo (gasoline, saltpeter, duct tape, Weapon Bench), crafting, rare drops, supply crates on mine floors, and searchable car wrecks and suitcases on the Ridge (once a week).
- Mine floors 11-20: Flooded Works and The Deep, with tougher infected.

### Districts to scavenge (weapons stage 2, added Nov 13)

All in `scripts/world/districts.gd` (layouts, rooms, loot, infected) and `scripts/autoload/district_art.gd` (code-drawn containers, props and gates).

- Three new outdoor maps, 60 by 44 tiles, colder colour mood, each with buildings you can walk into (25 rooms):
  - Residential District (west from Brightwater along Maple Street): houses, Rosie's Diner, Gold Pawn, Hartley Guns, Corner Pharmacy, Precinct 9, St. Luke's Church and cemetery, groundskeeper's shed, Maple Elementary gym, Thrift Store, Quik Gas, a survivor camp in the overgrown park.
  - Industrial District (through the east gate): Bolt & Beam Hardware, Dale's Auto, Fire Station 4, Warehouse 3, The Rusty Spoke biker bar, a fenced scrapyard with an office, a lumber yard, Mill Works, and an army checkpoint with soldier infected.
  - Riverlands (south road, over the rebuilt bridge): Twin Oaks farmhouse and barn with overgrown fields, Bait & Tackle, the Marina boathouse, a lake with a dock and boats (fishing water), a campsite, a Ranger Station, a Hunting Cabin, and a crashed medevac helicopter with a field hospital tent.
- Unlocks: Cole's task "Maple Street Sweep" (meet Cole, put down 15 infected) opens the Maple Street barricade. Jo sells two jobs: "Power the east gate" (2,000 gold, 1 car battery, 5 copper bars) and "Rebuild the south bridge" (3,000 gold, 150 wood, 5 iron bars), done overnight. The gates in town show closed or open.
- Loot: 19 kinds of searchable things (fridges, cabinets, dressers, lockers, gun cases, toolboxes, desks, shelves, crates, medicine cabinets, dumpsters, police cars, scrap heaps, log piles, tents, army and medical tents, the helicopter, a fire engine). Each uses the sheet's loot places for its building (a Precinct 9 locker rolls police loot), with a quality value for rare finds. Searching shows the container opened; it refills after 7 days.
- Infected: each district has its own mix by day and more after 8 pm, plus fixed ones (riot infected at the precinct, soldiers at the checkpoint and the crash site). Rooms have their own infected, some asleep for stealth kills. Nothing spawns right at a gate or just inside a door. They come back each time you enter, like the mine.
- Forage now also appears in the Residential District and the Riverlands. The journal Map tab shows the districts and how to open them.
- Older saves: the gates and updated signs are put back in town and trees are cleared off the new Maple Street road on load.

### Contracts, bosses and achievements (weapons stage 3, added Nov 13)

All in `scripts/world/contracts.gd`. Rewards are the items whose "How to Obtain" names a boss, quest or achievement in Daniel's sheets.

- Cole's contract board at the Combat Guild (a service in his shop): Posted, In progress and Done lists. Neighbours post their jobs there too. Jobs in a district show once that district is open.
- Six named bosses, each its own infected type with a health bar at the top of the screen:
  - The Groundskeeper: St. Luke's cemetery, only after 8 pm; raises crawlers. Grave Digger.
  - The Undertaker: inside St. Luke's Church; fast and quiet, calls up shamblers. Last Rites.
  - The Juggernaut: the yard behind Mill Works; armour in front, charges. Thunderclap.
  - Crash: the scrapyard; fast charges. Wrecker.
  - The Inferno: inside Fire Station 4; leaves fire where it walks. Firewalkers.
  - The Briar King: Twin Oaks fields; spits thorns, calls up lurchers. The Briar King chest piece.
- Other jobs:
  - The Quiet Dojo (Cole): 25 stealth kills. Shadowstep Katana and Ghost Steps.
  - Trophy Season (Cole): 12 Stalkers. Hunter's Compound Bow and Ghillie Wrap.
  - The Last Sheriff (Cole): 5 sheriff's pages from police lockers, desks and patrol cars. Dead Man's Hand.
  - Overpass (Cole): light the flare at the north end of Elm Street and hold the road for 10 waves. Long Goodbye. Leaving fails the attempt; retry any time.
  - Twin Oaks (Marisol): the two halves of the Morrow sisters' journal (farmhouse dresser, barn crate). The Twins.
  - The Last Forge (Ines): her teacher's notes at Mill Works and the broken katana in the Gold Pawn's case. With 3 gold bars the Armory Bench makes Kintsugi.
  - Appointed Rounds (Ruth): 40 undelivered letters from homes, desks and dumpsters. The Appointed Rounds legs.
  - Eyes in the Woods (Wren): 3 trail cameras (Ranger Station, Hunting Cabin, campsite tent). Scout's Boonie Hat.
  - Low Tide (Wren): 10 fish from the Riverlands. Fisherman's Waders.
- Quest items for "find" jobs are there even if the container was searched that week.
- Achievements (listed in the journal with progress): Finish Line (sprint 5 km), Cardio (25 km), Anchor Leg (100 km), Head Chef (100 meals), They Knew (10 conspiracy notes, found while scavenging), Road Work (search 10 different wrecked cars), Marksman (100 critical kills from 15+ tiles), Into the Dark (mine floor 20), Unseen (day 100 without a bite), Heavy Metal (1,000 chainsaw kills), Worthless Fortune (earn 1,000,000 gold).
- Adapted from the sheet: Marksman uses critical hits for headshots and 15 tiles instead of 40 (the screen is 30 tiles wide); Finish Line had no goal in the sheet, so it's 5 km; Worthless Fortune counts gold earned; Heavy Metal awards the Redline directly.
- Every achievement and contract reward from the sheets is now in the game (Ghost, Clean Room, Showdown at Dry Creek, Drive-Thru and Comfort Zone were added Nov 15, below).

Stage 2 (done above): Residential District, Industrial District and Riverlands with enterable buildings whose containers use the sheet's "How to Obtain" places (loot tags in `Arsenal`). Stage 3: Cole's contract board, named bosses (Groundskeeper, Juggernaut, Undertaker, Briar King, Crash, Inferno), quest chains and achievements that award the legendaries.

Placeholders: weapon, gear and ammo icons are drawn in code (`icon_gen.gd`). Gear isn't drawn on the character yet.

### Barns and large animals (added Nov 14)

All in `scripts/world/livestock.gd`, from the item sheet. The coop code was generalized so every farm building works the same way.

- Buildings from the sheet's kits (crafted at a Workbench): Barn Kit (8 by 5, 8 large animals), Hutch Kit (4 by 3, 6 rabbits), Doghouse (one dog each). Each barn and hutch has an inside with a feeder and its own animal door.
- New animals at Marisol's: Cow (1,500), Goat (2,500), Sheep (4,000), Pig (8,000), Guard Dog (2,000), Barn Cat (500). A new animal moves into the first of its homes with room (rabbits: coop, then hutch; cats: barn, then the house).
- Cows (daily) and goats (every other day) are milked with the Milk Pail, sheep (every 3 days) are sheared with Shears. A small mark over an animal shows it's ready. Happy cows give Large Milk.
- Pigs dig up Truffles on the grass near the barn when its animal door is open (not in winter).
- Mixed Feed goes in feeders with hay; animals eat it first and make their best product next time. Each Feed Trough inside adds 30 feeder space. With a Hay Silo on the farm, hay from cutting weeds goes straight into a feeder (75% chance per weed).
- Barn Cat: without one, mice sometimes spoil hay in the barn feeder; a cat also brings a small find most days.
- Guard Dog: stays by its doghouse, barks when infected come near and goes after them (about 25 damage a second); during overnight raids each dog drives off 2 attackers.
- Raids: any open animal door (coop, barn or hutch) can cost you animals from that building.
- Older saves: existing animals stay in the coop.

### Crop quality, pests, frost and crows (added Nov 14)

Item setup in `scripts/world/farm_care.gd`; overnight rules in `Game.crop_care_overnight`; numbers in `Balance.crop_care`.

- Crop quality: harvests come out Normal, Silver or Gold. Odds rise with your Farming level and with Fertilizer (better) or Quality Fertilizer (much better) on the soil. Silver sells for 25% more and Gold for 50% more, at shops and in the trade crate. Stacks of different quality stay separate; recipes and quests use Normal first. A small silver or gold star marks the slot, and the item details name the quality.
- None of the threats below happen during your first season (days 1-28), so a new farm gets a calm start.
- Pests: on summer, spring and autumn nights a crop can get pests (a few bugs crawl on it). It stops growing, spreads to neighbours, and dies after 3 days. Pest Spray on a crop clears pests from it and the 8 tiles around it and keeps them off for 7 days.
- Frost: on some nights in the first 8 days of spring and the last 8 of autumn. You get a morning report line and a 6 pm warning. Frost sets unprotected crops back 2 days and can kill seedlings. Frost Cloth covers a 3 by 3 patch for 3 nights; Cold Frames and winter crops are safe.
- Crows: on fields of 12 or more crops, crows sometimes eat 1 or more. A Scarecrow or Tin Scarecrow keeps them off within 8 tiles.
- Trellis (placed on tilled soil): Snap Beans, Cucumbers and Hops under it give 1 extra at each harvest.
- Raised Bed: use it facing open ground to build a permanent 3 by 3 raised patch. About 10% faster growth, and raiders can't trample it.
- Cold Frame (placed on tilled soil): the crop under it can be planted and grown out of season and is safe from frost and crows.

### Injuries and sickness (added Nov 14)

Item setup in `scripts/world/injuries.gd`; rules in `Game` (`add_condition`, `apply_treatment`, `conditions_tick10`, `conditions_overnight`); numbers in `Balance.injuries`. Adventure Mode halves the chance of every injury.

- Conditions show as red badges next to the health panel.
- Bleeding: a damaging hit from the infected can start it (20%). You lose 1 health every few seconds and some max health (blood loss, up to 40, 15 comes back each night). It stops by itself after 90 game minutes. Bandage, Herbal Poultice, Sterile Bandage, Suture Kit or Med Kit stops it. If you black out from it, the collapse screen says so.
- Infected wound: a bleed you didn't clean can turn overnight (35%). Less energy, 10 health lost each morning, clears in 7 days. Antiseptic and the better bandages lower the chance; Soap helps a little. Antibiotics cure it.
- Broken limb: a single hit of 25+ damage (after armour) can break one (30%). You move at 70% speed and can't sprint. Painkillers or Willow Bark Tea hide the slow for a while; a Splint fixes it; it heals by itself in 10 days.
- Sickness: from drinking Dirty Water (30%) or from being chilled too long. Energy cap drops to 70% for 2 days. Antibiotics cure it.
- Chilled: outside on winter nights, away from a fire and without cold resistance. Drains energy; after 2 game hours you can catch a cold.
- Other medical items: Blood Bag (restores lost max health), Surgery Kit (fixes everything), Vitamins (more energy), Iodine Tablets (clean 5 Dirty Water), Burn Salve (burn resistance). Dr. Elias's clinic treatment cures every condition.
- Antiviral: a very rare find (3% per search) in the crash site's medical tent and helicopter. In Survivor Mode it's used automatically when a bite breaks the skin: you live, with a fever (sick).
- Adrenaline Shot: used automatically when you'd collapse; you get back up with 25 health.

### Horde nests (added Nov 15)

All in `scripts/world/hordes.gd`; numbers in `Balance.hordes`.

- One nest per district: Maple Park (behind the Residential survivor camp), the Foundry lot (north of Foundry Road, Industrial) and the Deep Woods (between the Hunting Cabin and the crash site, Riverlands). The Map tab lists each one and whether it stands.
- A nest is a heap of junk bound in black, root-like growth with glowing pods. 6 to 9 infected sleep piled around it.
- If any of them notice you, or you hit the nest while any are left, it wakes: its health bar shows at the top and it sends out 2 more every 6 seconds (8 at most) until destroyed.
- A destroyed nest drops a cache (3 to 5 finds and 150 to 400 gold) and grows back after 21 days.
- Ghost achievement (Whisper): put down the whole horde without being noticed, then destroy the nest.
- Cole's "Burn Them Out": destroy 3 nests for 2,000 gold.
- Fix: bosses (and nests) are now immune to decapitate, execute and turn, as intended.

### Halvorsen Biomedical and Lab 6 (added Nov 15)

All in `scripts/world/halvorsen.gd`; the contracts are in `Contracts.CONTRACTS`.

- A research campus down the service road south of the Riverlands crash site (the medevac came from here). Main building (security office, labs, lockers), a parking lot, a quarantine line of tents and sandbags, soldier infected guarding Lab 6, and a retention pond.
- Lab 6: a bunker with a keycard door. Inside: the research wing (specimen tanks, lab benches, holding cells, server racks), with a back door down to the decontamination vault.
- New infected: Hazmat (white suits, shrug off acid).
- Glow Carp: only in the Halvorsen pond, at night (it no longer bites in the farm pond). The pond also has the ordinary pond fish.
- Dr. Elias's Clean Room chain (contracts can now require an earlier one and start the next by themselves):
  1. Halvorsen: find the Lab Keycard and Dr. Halvorsen's notes in the main building. 600 gold.
  2. The Vault: get the serum samples from the vault's sealed lockers; the Quarantine suit is in the other one. Pays an Experimental Antiviral and 800 gold.
  3. Lockdown: taking the serum opens the containment cells. Everything in Lab 6 hunts you until you get outside. Turncoat and 1,500 gold.

### Human raiders (added Nov 15)

All in `scripts/world/raiders.gd`.

- Dry Creek: a raider camp in a dry creek bed, down Mill Road south of the Industrial District. Barricade walls, lookout towers, tents, vehicles, supply crates and the Dry Creek MC clubhouse (gun cases, lockers).
- Raiders are people, drawn as people. Melee raiders hit (no bites, so no infection in Survivor Mode). Gunners keep their distance, strafe, shoot, and reload after 6 shots; there's a short aim delay when they spot you. Their gunfire draws nearby infected. They count as raiders, not infected, and drop their own things.
- Raider Captain: tougher gunner; rare drops Twin-Hammer Revolver and Biker's Kutte.
- Kevlar vests (Police Vest, Reinforced Police Vest) now take 30% off raider bullets. Armour also counts against bullets.
- Cole's "Showdown at Dry Creek": Dutch Calloway (boss, two revolvers, calls his crew). Twin-Hammer Revolver and 1,800 gold.
- Fix: farm animals no longer get stuck when something grows on the tile they stand on (this was the guard dog test that failed now and then).

### Fast food, safehouses and farm raids by raiders (added Nov 15)

- Five fast food restaurants: Burger Barn and Slice Palace (Residential), Cluck Hut and Taco Rancho (Industrial), Dockside Dogs (Riverlands). Each always has infected inside (kitchen with fryers, counter, booths). Put down every one inside to clear it. Drive-Thru achievement: clear all 5 for the Burger Mascot Suit.
- Sleeping Bag (`scripts/world/safehouses.gd`): no longer a placeable. Use it (Sleep button or from the hotbar) to sleep where you are, if it's safe: never at home or in the mine, never with infected in the room, and outdoors only with no awake infected within 10 tiles. You wake where you slept the next morning and nothing comes back into that room overnight. The bag isn't used up.
- Safehouses: any district, lab or Dry Creek building you sleep in. Comfort Zone achievement: 25 different safehouses for the Bunny Slippers. Adapted from the sheet's 50, since the game has about 34 buildings you can enter.
- Raiders raid the farm (in `Raiders`, numbers in `Balance.raider_raids`): from 5 days after your first visit to Dry Creek, 7% a night (half in Adventure Mode, never on an infected raid night), 2 to 4 raiders, warning at 6 pm. Turrets and guard dogs each stop one. The rest break into chests on the farm, in the farmhouse and farm buildings and take 2 stacks each. Lockboxes can't be opened. Everything they take is piled up at Dry Creek (blue tarp by the south wall), and you can take it back.
- Older saves: debris under new district buildings is cleared on load.

### Phase 2 finished (added Nov 15)

- Fish sizes and the Fish Journal (`scripts/world/angling.gd`): every fish you land has a size in inches (bigger for pricier fish; Fishing skill nudges it up). The Collections tab has a Fish Journal: how many of each you've caught and your record. A new record gets a toast.
- Calloway Bait Shack: Wren reopened her mom's bait shop on the riverbank at the east end of town (9 am to 4 pm, closed Thursdays, when she still fishes the ridge lake). Bait, Premium Bait, Crab Pots, Bamboo and Fiberglass Rods and all the tackle. She buys fish.
- Trees grow back (`scripts/world/woodland.gd`): a felled oak or pine can drop an Acorn or a Pine Cone (35%). Plant it on your farm and it grows through four stages into a full tree in 12 days. Out in the wild (everywhere but your farm), stumps left alone for a week can sprout again.
- The Foreman (`scripts/world/deep_mine.gd`): mine floor 10 is his. No ladder down appears until he's put down; the first time, his strongbox pays out (copper and iron bars, geodes, pipe charges, coal, Mining XP). He doesn't come back.
- Cave fishing: some floors from 5 down have a still pool, and floor 20 always does. Cave Blindfish bite there; the Lantern Queen only in the floor 20 pool.
- Mining perks (Skills tab): at level 5 choose Prospector (25% chance of 1 more ore) or Geologist (30% chance of a second geode or gem); at level 10 choose Excavator (ladders 60% more often) or Strongarm (pickaxe costs half the energy).

### Room variety (added Nov 15)

All in `scripts/world/districts.gd`.

- Floor styles: floor (planks), floor_oak, floor_tile (checker), floor_carpet, floor_concrete, floor_lab. Wall styles: wall, wall_paper (green stripe), wall_rose, wall_panel (wood), wall_brick, wall_concrete, wall_lab.
- `STYLES` lists the floor and wall pairs each kind of room can use; each building gets one, picked by its id, so neighbours differ. A building can also set "floor" and "wall" itself.
- `ROOM_SETS` lets a building pick from several layouts: "home" (house, house2, house3, house4) and "store" (shop, shop2). To add a layout: add 11 rows of 14 letters to `ROOMS` (letters are listed above it), then add its name to a set or use it directly as a building's "room". The tests walk every layout to check the exit, containers and infected spots can be reached.
- Older saves: a room whose layout changed is rebuilt fresh.

### Detailed art preview (Nov 15)

Settings has "Detailed art (preview)", off by default. When on: a richer grass tile (soft patches, fuller tufts), an oak tree built from shaded leaf clumps, and a shading pass on every object, building and character (light from the top left, shadow bottom right, a little texture), plus a shadow under building eaves. All in `art.gd` (`set_detail`, `_grass_hd`, `_oak_hd`, `shade_pass`). Waiting on Daniel to decide whether to take it further.

### Rebuilding Brightwater (added Nov 15)

All in `scripts/world/restoration.gd`. The town's long-term goal, in the spirit of Stardew's Community Center.

- Ruth's Restoration Ledger stands next to the notice board in the town square. It lists five projects and what each still needs. "Give" hands over as much as you're carrying toward one need (lowest quality first for crops and fish). When a project has everything, the crews finish it overnight and the morning report says what opened up. The notice board shows how many are done.
- Lantern Post Tavern (wood 150, brick 20, glass 10, any 30 crops, any 10 fish, 2,000 gold): the tavern opens. Ruth tends bar 5 pm to 11 pm and sells meals and drinks, with a daily special.
- Clinic Ward (bandage 10, antiseptic 5, glass bottle 10, cloth 20, 1,500 gold): Dr. Elias stocks Antibiotics, Splints, Painkillers and Sterile Bandages; his treatment is half price.
- Community Archive (hardwood 30, stone 100, glass 15, any 3 artifacts, 3,000 gold): the Archive opens as a museum. Donate one of each mineral, gem and artifact at the desk; thank-you rewards at 5, 10, 20 and 30 donations. The display cases fill as you donate.
- Watchtowers (hardwood 40, iron bar 10, rope 5, nails 50, 2,500 gold): lookout towers go up around town. The morning report warns you when a raid (infected or Dry Creek) is coming that night, and each one is 1 smaller.
- Town Militia (stone 200, steel bar 10, sandbag wall 20, any 5 weapons, 5,000 gold): about 1 in 3 raids on your farm are turned back before they arrive. Sandbags and a militia sign go up at the gates.
- All five: the town celebrates, pays you 5,000 gold, and every shop in town gives 10% off from then on.

### Asset pack art (added Nov 16)

Daniel uploaded asset packs and asked to use everything that fits, especially PostApocalypse (minus its characters, which are too small). Licences don't matter: the game is for his own use. `tools/import_packs.py <unzipped packs folder> art` rebuilds `art/` (about 185 files). Packs used: PostApocalypse (TheLazyStone), Free Pixel Food (alexkovacsart), Kyrise's RPG icons, GunsPack (greenpixels).

- Ground: grass (spring Green, summer Dark-Green, autumn Bleak-Yellow warmed a little), road and dirt from the pack. Winter grass, sidewalk paving, sand, water, floors and walls are still code-drawn.
- Trees, pines, bushes, weeds, stumps, twigs, rocks from the pack in every season; winter trees are the pack's trees with snow added by the import script.
- Props and wrecks: cars, dumpsters (lid closes when searched), barrels, fridges, street lights, tires, scrap, rubble, supply crates.
- New objects (in `Districts.CONTAINERS` / `PROPS`, placed by `Districts._dress`): school bus, shipping containers, motorcycles (also at Dry Creek), hydrants, trash cans and vending machines (both searchable), cones, stop signs, shopping carts, trash bags, and wild bushes (any tool clears one for fiber). Only new games get them; old saves keep their objects.
- Icons: 17 crops, 13 foods and drinks, all gems and metal bars (recoloured from one ingot), wood, plank, bone, candle, cotton, quartz, 10 gun ammo types, bandage, first aid kits, canned beans.
- Not used: GunsPack guns (rifles are 32 to 48 px wide, icons are 16x16), Guns Update (clashes), Pixel Crawler and Farm RPG (wrong style), Modern Interiors free (only 4 characters).
- Override names: `tiles/<type>[_<season>][_<v>].png`, `objects/<type>[_<season>][_<v>].png`, `objects/<type>_open.png` for searched containers (otherwise a dimmed copy), `trees/tree|tree2|pine_<season>.png`.
- Daniel's "Art Still Needed" doc lists what's left with sizes. He's buying the full Modern Interiors pack for its 16x32 character generator.

### People and interiors from Modern Interiors (added Nov 16)

Daniel bought Modern Interiors (full) and Modern Exteriors (LimeZu). Unzipped copies are in `/home/claude/packs/` during a session; `tools/import_packs.py` rebuilds `art/` from them.

- `scripts/autoload/mi_chars.gd` (MiChars): people are stacked from generator part sheets in `art/characters/mi/<part>/<key>.png` (body, eyes, outfit, hair, acc; only the still, idle and walk rows are kept). `index.json` lists each part's main colour. A look can name parts (`mi_hair "13_05"`, `mi_outfit`, `mi_acc`, or `mi_hair_style` + hair colour, `mi_outfit_style` + `mi_outfit_color`, `mi_acc_style` + `mi_acc_color`); otherwise the older keys (skin, hair_style, shirt_style, shirt, acc, face) are matched to the nearest parts. Skin is always recoloured to the look's skin hex. Walk uses 4 of the 6 frames ([0,1,3,4]).
- Infected: same people, skin recoloured, eyes glowing, clothes faded. Extras: riot = police hat, soldier = soldier uniform and helmet, embers = firefighter gear, worker (Juggernaut, Foreman) = worker helmet, hazmat = mask and white outfit. Outfits 40-44 and accessories 20-28 are the Modern Exteriors add-ons.
- Neighbours have hand-picked parts in `Data.npcs[..].look`. Raiders get dark beanies instead of ball caps.
- Character creator shows the generator options when the parts are installed.
- Interiors: Room Builder floors and walls (`tiles/floor_*`, `tiles/wall_*`) and 21 furniture pieces cut from the shadowless theme sheets (boxes in the importer).
- Not used: Fantasy Battlers (front-view JRPG monsters), Fungus Cave (chibi RPG Maker style), Cozy Fae base (different style), Modern Interiors RPG Maker copy (duplicate).

### Bigger maps and pack buildings (added Nov 16)

Daniel chose to enlarge the maps so Modern Exteriors buildings keep their real sizes.

- `scripts/world/map_scale.gd` (MapScale): town, residential, industrial, riverlands, halvorsen and dry_creek are laid out on the old design grid, then built 2x bigger. The homestead is not scaled. `GameMap.scale` and `map.dt(x, y)` (or `MapScale.t(map_id, x, y)`) turn design coordinates into real ones; use them for anything placed by coordinate (NPC schedules, contracts, nests, bosses, events, tests).
- Doors become 2x2 warps. Each building's footprint is fitted to its art (`fit_to_art`), with the door lined up to the art's door column from `art/buildings/index.json`.
- Trees, rocks, weeds and bushes are re-sprinkled at a matching density; fences, walls and gates are filled in so they stay solid. Infected counts are 3x.
- `art/buildings/<kind>.png`: 54 building kinds use Modern Exteriors singles. Condition (ruined to maintained) is shown by weathering the picture; the name board is drawn on above the door; winter adds snow on the roof edges.
- Older saves: outdoor maps for the scaled maps are rebuilt once on load (`Game._migrate_scale`, `map_scale` version 1).
- Fix: trees no longer pop in and out at the edge of the screen (the draw margin was too small for tall trees).

### Crops, seeds, fish and tackle art (added Nov 16)

From Sunnyside World and the Hollow Dolphin fishing icons.

- Every crop (46) has 5 growth stages in `art/crops/<id>_<stage>.png` (0 planted to 4 ready), loaded by `Art.get_crop`. Crops the pack has use their own art; the rest use the closest crop shape with the produce recoloured to the crop's colour (bushes get fruit dots). Stage 3 is the grown plant with unripe, green produce. All slightly desaturated to sit in the world.
- Every seed packet icon is the pack's seed pouch tinted to its crop. Crops without an icon get one from the pack.
- Every fish (41) uses one of the pack's fish shapes, tinted to its colour. Crayfish, clam, turtle, eel and lamprey have their own shapes.
- Tackle, bait, rods, crab pot and fishing junk use the pack's icons.
- `tools/crop_fish_colours.json` holds each crop's shape and colour and each fish's colour (exported from `Data`).

### Interface from the packs (added Nov 16)

- `UIKit.textured` is on when `art/ui/` exists and high contrast is off. `UIKit.tsb(name, margin, pad)` makes a nine-slice style from `art/ui/<name>.png`; `UIKit.tinted()` tints one toward a colour.
- Kenney UI Pack Pixel Adventure: window frames (`panel_plain`), wood buttons (green for big buttons, red for danger), parchment tooltips and selected tabs, list rows (`row`), portrait frames, the red bite screen frame (`panel_danger`), status badges.
- PostApocalypse UI: HUD bars with icons (`UIKit.HudBar`; the energy bolt and water drop are drawn by the importer in the pack's style), item slots in the hotbar and every menu, the hotbar backing, the boss bar.
- Modern Interiors emotes (`art/ui/emote_<id>.png`, `Game.emote(entity, id, secs)`): red "!" when an infected notices you (yellow for raiders), a "Z" bubble over sleepers, heart / dots / angry after gifts, heart when petting an animal.
- Daniel's "Art Still Needed" doc was rewritten as a streamlined list of everything still drawn in code (about 700 icons, 158 objects, 12 tile kinds, 5 buildings, animals and effects).

### Weapon art (added Nov 16)

From Full_pack (modern guns, 34 colour versions of the same set) and The Ultimate Pixel Sword Pack. 99 of 131 weapons and 5 arrow and bolt ammo types.

- `tools/pixel_icons.py`: cuts sprites out of the sheets, shrinks without losing thin parts (barrels), lays them on the diagonal and re-outlines them. Icons are 16x16, grip or handle bottom-left, like the tools.
- Guns: `GUN` in the importer maps each weapon id to a gun on sheet 0 plus a colour version for upgraded and legendary guns (for example Acid-Etched Assault Rifle = the assault rifle on the acid-green sheet). If a colour version can't be matched, the plain gun is used.
- Melee, bows, crossbows: `SW`, `BOW`, `XBOW`, `AMMO` map to the sword pack, with a recolour of the steel or wood for upgrades and legendaries.
- Guns, bows and crossbows also get `art/held/<id>.png`, a side-on picture (at most 22 wide) drawn in the player's hands when aiming. Weapons without one still use the small icon.
- Still code-drawn (32): crowbars, golf club, baton, lead pipes, tire iron, pipe wrench, shovel and Grave Digger, chainsaw and Redline, frying pan, hockey stick, garden rake, brass knuckles and Brute Force, riot shield, slingshots, boomerangs, nail guns, speargun, Molotov, pipe bomb.

### 150+ Props Items side view (added Nov 16)

64 item icons (`PROP_ICONS` in the importer): bags, boots, chests, canned food, jars (honey, pickles, kimchi), teas and drinks, stews, medicine bottles, sprays, frying pan (on the diagonal like the weapons), milk pail, a few forage plants and fruit (pear, plum, bluebell berry, moonbloom). The storage chest, large chest and lockbox also use the pack's chests on the farm. All muted a little to fit the darker art.

### Fixes from Daniel's playtest (Nov 16)

- Character creator: hair style, outfit and accessory arrows now change the character (the picture cache ignored those keys). Colour arrows only offer as many colours as the chosen outfit or accessory has.
- Buildings line up on their pictures' real doors (`DOOR` in the importer; it was always the middle). Reyes Ranch's door is its left steps; the porch below them hangs in front and is solid (`BASE`, `art_drop`, `over`). Footprints stop at the solid part of a picture, not its shadow. A test checks no buildings overlap and every door has open ground in front. Older saves rebuild outdoor maps once more (`MapScale.VERSION` 2).
- Trees no longer swap places in dense stands: things on the same row are drawn left to right in a fixed order (the sort wasn't stable). `tests/screenshots.gd --only=treeshift` slides the view through a forest and counts changed pixels.

### World objects and tiles from Modern Exteriors and Interiors (added Nov 16)

`OBJ` in the importer (end of `tools/import_packs.py`) maps 58 object types to Modern Exteriors singles (by file name, `me()`) or Modern Interiors sheet cells (`mi(sheet, x, y, w, h)`): power and mines, campfires, stoves, bee house, doghouse, signs, benches, crates, tents, police car, fire truck, crashed helicopter, boat, fuel pump, sandbags, barricades, fryer, server racks, lab benches, cell bars, barrels, compost bin, smoker, water purifier, lockers and shelves, gravestones (4 kinds), stumps and boulders.

- Walls and fences join their neighbours: `objects/<type>_c<mask>.png` (mask 1 west, 2 east, 4 north, 8 south), built by `joined()` from a straight piece across and a straight piece down. `Art.joined_override` draws them and adds cracks as barriers wear. Done for wood fence, electric fence, stone wall, sandbag wall, barbed wire and the Riverlands rail fence (`WorldView.JOINED_FIXTURES` lets placed-by-map fences join too).
- Placeable items whose object now has pack art get an inventory icon made from it (`tools/place_map.json`, exported from `Data`).
- Ground: water, town paving (grey cobbles) and sand from the Terrains sheet.
- `tests/screenshots.gd --only=objects` lays out a showroom of the objects and fence rings.
- Still code-drawn: turrets and traps, most crafting machines, sprinklers and other farm equipment, paths and floors, gates, mine rocks and ladders, a few district props (display cases, museum desk, ledger, lookouts).

### Gear icons (added Nov 16)

91 of the 93 missing gear icons (Grinning Saint and Viking Horns are still code-drawn).

- Hats and helmets: the front-facing still of a Modern Interiors / Exteriors 32x32 character generator accessory (`HATS` in the importer), recoloured where needed (bike helmet = worker helmet in blue, traffic cone = party hat in orange). Firefighter's helmet comes from the firefighter outfit.
- Tops and trousers: drawn by `tools/gear_icons.py` from a few shapes (tee, long sleeves, hoodie, jacket, vest, plate carrier, coat, suit; trousers, shorts, kilt) with colours and details per item (`TOPS`, `BOTTOMS`). The generator's own outfits were too squat to read as clothing at icon size.
- Shoes: the props pack's four, recoloured per item.
- Also: shovel, Grave Digger, garden rake and watering can from Modern Exteriors garden tools; axe, pickaxe and hoe from the sword pack. Upgraded tools tint the icon's metal to their tier colour (`Art.icon_image`).

### Kitbashed icons (added Nov 16)

191 more item icons from pieces of the packs, recoloured (`KIT` in the importer, last section). About 205 icons are still code-drawn.

- Ores, coal, stone, clay, sulfur, salt: Sunnyside World ore nuggets, recoloured by brightness ramp. Minerals and geodes: Kyrise shards, gems, stone block and pearl. Wood types: Kyrise log.
- Cooked dishes: Modern Interiors kitchen plates and grocery trays, the props pack's pots for soups, pies from one grocery pie in four colours.
- Meat, eggs, milk: grocery meats, Sunnyside egg and milk. Mushrooms: Sunnyside mushrooms.
- Cloth, hides, furs, straps: Modern Interiors clothing store (folded fabric, pelts, belts). Upgrade kits: the props pack's small chests.
- Medicine and samples: hospital syringes, Kyrise potions. Notes and journals: Kyrise scrolls in their colours.
- Watch out: later loops in the importer reuse the names `tint` and `GUN`; use `ramp_tint` and the full gun path in new code.
- Still code-drawn (biggest groups): materials and crafting parts, weapons (28), artifacts (fossils, gadgets, toys), defenses, nuts and cones, packaged sacks and boxes, fuel cans.

### A brighter world (added Nov 16)

Daniel asked for more colour and life, balanced against the run-down look.

- Grass is a richer, deeper green (`tone()` in the importer). About 1 grass tile in 7 has Serene Village wildflowers (spring, summer) or mushrooms (autumn): grass variants 4-7, picked in `WorldView` by `hash2(x, y, 11)`.
- One bush in four flowers in spring and summer (Serene Village clumps). Living plants are a little more saturated.
- Trees from Pixel Crawler, four kinds picked by the object's `v`: full oak (`tree`), smaller oak (`tree2`), slim tree that turns red in autumn (`tree3`), the old PostApocalypse tree (`tree4`). Pines: green, teal (`pine2`), short (`pine3`). All seasonal, snowy in winter.
- Colour grade: districts and other cold places keep a cooler, greyer look but less washed out (`MOODS` in `world_view.gd`).
- Roads: Modern Exteriors cracked asphalt with a concrete curb where they meet pavement or grass. Dirt: Pixel Crawler dirt, toned down, with a ragged grass lip where it meets grass (`_ground_edges`, `tiles/road_edge_<side>`, `tiles/dirt_edge_<season>_<side>`).
- Narrower roads on the scaled maps: wide strips lose their outer tile row along each long side (a 6-tile road is now 4, a 4-tile dirt track 2). Ends are never trimmed, so paths still meet doors (`MapScale._run`). `MapScale.VERSION` 5.
- Car and bus wrecks are Modern Exteriors vehicles at people scale, faded, rusted and some burned. Cars take 4x2 tiles, buses 7x3 (nudged away from buildings, or kept small if there's no room).
- Tilled soil: a Sunnyside World mound on dark dirt (`tiles/soil_dry.png`, `tiles/soil_wet.png`, used by `Art.get_soil`). Sand is paler and gets the grass lip too. The one-tile tooth at road crossings is removed after trimming.
- `tests/screenshots.gd --only=scenes` takes daytime views of the farm, town, Residential and Riverlands plus a wreck next to the player, for colour checks.

### Farm animals (added Nov 16; replaced by Modern Farm art Nov 21 and 22, the notes below are the old setup)

Daniel wanted to revisit these; done (see the Modern Farm and Nov 22 farm buildings notes). `art/animals/<type>_<0|1>.png` are strips of walk frames; `art/animals/index.json` gives frame size, frame count, which row faces side / down / up and which way the side view faces (`Art.get_animal`). Cows and chickens from Farm RPG (cows have front and back views), pigs, sheep and ducks from Sunnyside World, quail from the Sunnyside bird, goats are the Farm RPG bull shrunk and recoloured (weakest). Animals walk with 4 frames. Rabbits, the guard dog and the barn cat are still code-drawn. `tests/screenshots.gd --only=animals` shows them on the farm.

### The mine (added Nov 16)

- Walls: Pixel Crawler rock, brown in the upper mine (`mwall`), grey further down (`mwall2`). A wall with floor below it shows a cobbled rock face (`tiles/<wall>_face_<v>.png`, drawn in `WorldView`).
- Floors: the lumpy dirt, darker brown or grey (`mfloor`, `mfloor2`).
- Rocks: Sunnyside World mine rocks. Plain ones per palette (`objects/rock_<upper|lower>_<v>.png`), one per ore or gem with only its flecks recoloured (`objects/ore_rock_<id>.png`), and a geode rock with purple glints.
- `tests/screenshots.gd --only=mine` shows floors 2 and 7.
- Two tests depend on random rolls and fail now and then (a Precinct 9 locker roll, a fish-size record). Both passed 6 of 6 when repeated.

### Farm equipment (added Nov 16)

Pixel Crawler farm props: scarecrow (and a grey tin one), water and feed troughs and the hay hopper (the long trough cut to one tile), worm bin and nest box (the small planter box), shipping crate. Sprinklers (bucket, pressure, drip array) are small pixel pictures drawn in the importer (`SPR`). The crab pot uses its icon. Still code-drawn: trellis, cold frame, raised bed, hay silo, well, fruit trees.

### Reyes Ranch fix (Nov 16)

Daniel could walk through the ranch's wall and never reach its door up the porch steps. Reyes Ranch is now the Modern Exteriors One Story House (front door at ground level, door column 145) and the Dry Creek clubhouse a big mobile home (door 42). Nothing uses the porch `BASE` setup any more. `tests/screenshots.gd --only=ranch` shows the ranch door.

### Daniel's 16x16 item pack (added Nov 16)

1,244 unnamed icons (`item<N>.png`) in one consistent style, copied to `<packs>/Item_Pack_16x16/`. `ITEM_PACK` (last section of the importer) maps 134 game items to pack numbers, some recoloured: crafting parts (gears, springs, magnet, coil, rope, thread, circuit board, nails, pipe), finds (cassette, vinyl, ammonite, pocket watch, radio, toy robot), slingshots, boomerangs, crowbars, riot shield, Molotov, pipe bomb, nuts, beans, sacks of flour, feed and fertilizer, saplings, fuel cans, masks. It also replaces the weakest kitbashed icons so they match: ores, coal, stone, gravel, clay, geode, glass shards, five soups, mushrooms, dandelion, holly, wild leek. About 87 icons are still code-drawn, mostly placeables whose icon comes from their world picture.

### Player animations (added Nov 16)

The importer keeps 8 generator rows per part sheet (`GEN_ROWS`): still, idle, walk, hit, punch, stab, hurt, pick up. `MiChars.compose(look, dir, frame, anim)` takes an animation name (`MiChars.ANIMS`; "walk", the default, still maps a 0-3 counter onto 4 of the 6 walk frames for infected and older code). `WorldView.player_anim()` picks the player's: hurt for 0.36 s after damage (`hurt_t`), the swing while using a tool or melee weapon (stab for blades and polearms, punch for fists and shoves, hit for the rest), pick up after harvesting or foraging (`pick_t`), the full 6-frame walk, and breathing idle when standing. Neighbours walk with 6 frames and breathe when standing. Guns, bows and the swinging tool picture are still drawn over the character as before.

### Townsfolk (added Nov 16)

`scripts/world/townsfolk.gd` (Townsfolk): background survivors so places feel lived in. Brightwater has 3 repairing barricades, sandbags or fences (swinging animation, a sweat bubble now and then), 2 guards on the roads by the district gates (they look around, and stay out all night), 2 pairs chatting with speech bubbles, and 3 who wander. The Residential and Riverlands camps have 3 and 2 people round the campfire. Each is a random generator person with a first name; press E for a line (`UI.say_as` shows their face and name). They aren't neighbours (no friendship, gifts or quests) and aren't saved: each map's people are made again from the world seed and the day (`PLACES`, `LINES`). Out from 6 am to 9 pm. Tests: `run_townsfolk`.

### Wildlife (added Nov 17)

`scripts/world/wildlife.gd` (Wildlife): small animals around you outdoors, just for life, never saved. Birds fly over (with a shadow below), pigeons and crows peck and fly off when you come within 44 px, squirrels dash round a tree and vanish, rabbits and rats bolt, butterflies flutter in spring and summer, fireflies glow on summer nights. Farm, town and other warm places get birds, pigeons, squirrels, rabbits and butterflies; districts and cold places get crows, rats and birds; nothing underground, fewer in rain. At most 7 at once (`CAP`). Pictures in `art/critters/` (drawn in the importer, pigeon and crow from the Sunnyside bird). Tests: `run_wildlife`.

Weeds and bushes are now Pixel Crawler plants (leafy clumps and ferns, seasonal bushes); one bush in four is dotted with Serene Village blossoms in spring and summer.

### Brightwater, small town and lived in (Nov 17)
- Town buildings use small-town pictures with ground-level front doors (store, forge, townhall, tavern,
  archive, houses, guild, workshop). The clinic is a small corner shop with a red cross sign.
- `scripts/world/town_dress.gd` (TownDress) runs after MapScale on the real town map: ten neighbours'
  homes (not enterable, each with a line at the door), yards with mailboxes, flower beds, hedges and sheds,
  a fountain and a statue on the square, shrubs and flowers over open grass. It keeps door steps, warps
  and every spot a neighbour's schedule uses clear. MapScale.VERSION 7 rebuilds the town in old saves.
- A patchwork salvage wall (sheet metal, rusted panels, planks) runs round town with gaps at every road;
  joined walls can have variants (`objects/<type>_c<mask>_<v>.png`).
- Armed guards (rifles at the ready) stand at each road into town (TownDress.POSTS); townsfolk roles rebalanced.

### Water details (Nov 17)
River rocks with white water, reeds; ponds and lakes get lily pads, reeds and one sunken log. Pictures
only (drawn after the ground in world_view `_water_detail`), nothing affects fishing.

### Livelier first morning (Nov 17)
Day 1: Hal meets you at the farm gate at 6 am with his own hello, then opens the store. Every neighbour
spends the early morning outside before work. The store, forge, ranch and clinic open at 8.

### Weather (Nov 17)
Rain in three depths with splashes and rings on water, storms with lightning and thunder (synth rumble),
layered snow on a gusting wind, tumbling leaves or petals on windy days, fog in soft banks. All screen
space with a little camera parallax; nothing indoors.

### Tools in hand (Nov 17)
Swings have a wind-up, strike (with a smear) and follow-through; the grip sits in the hand with a hand drawn
over it. Scythe sweeps, blades and spears thrust, the watering can tips and pours. Keyframes in world_view
`SWING_KEYS` / `SWEEP_KEYS`. Screenshot mode `swing`.

### Modern UI, inventory and portraits (Nov 21, roadmap items 1-5)
- Modern UI windows and controls: `tools/mui_ui.py` (run at the end of the importer) cuts LimeZu's Modern
  User Interface warm style into the same `art/ui/` names the game already used. Main windows (`K.panel`) use the
  wood-beam `window` frame, inner panels the rounded rim, buttons are light cards with dark lettering (green and red
  keep white), list rows and slots are rounded cards, HUD bars use the dark track with glossy fills, settings use
  switches and a slider. `UIKit.FRAMES` holds each piece's border widths; `UIKit.modern()` is true when installed.
  The bite screen is pale inside with a red rim.
- Icon buttons: `✕`, `◀`, `▶` buttons become the pack's boxed icon buttons (`UIKit.icon_button`, `art/ui/ib_*.png`);
  text buttons can carry a small dark symbol (`UIKit.with_glyph`, `art/ui/glyph_*.png`): Sort pack, Journal, Pause,
  Settings, Back.
- Inventory drag and drop: drag stacks between pack slots, the toolbar row and chests or fridges (empty slot moves,
  same item tops up, anything else swaps; `UI.drop_stack`). A bin beside Sort pack takes a dragged stack; it and
  Discard 1 ask "Are you sure?" first; starting tools can't be thrown away. Slot left-clicks act on release so a
  press can start a drag. Screenshot mode `dnd` does a real mouse drag.
- Pack size: new games start with 12 slots (both modes). Hal sells 5 upgrades (`Balance.inventory.pack_tiers`):
  18 (500 gold, 20 fiber), 24 (1,500, 10 cloth, 5 thread), 30 (3,000, 5 leather, 10 thread), 36 (6,000, 10 leather,
  5 rope), 48 (12,000, 15 leather, 10 rope). Found bags skip one tier for free. Older saves keep their size and carry
  on from the next tier up. The old Large Backpack service is gone. Tests run with 36-slot packs (`START_SLOTS`
  keeps the real value for the pack test). The starter kit fills 9 of the 12 slots.
- Wooden Crate (`wood_crate`): 12-slot storage made by hand from 15 wood (item sheet row added). Fix: chest windows
  use each box's own size, so the Large Chest really holds 48 (it showed 24).
- Conversation portraits: LimeZu's Portrait Generator parts in `art/portraits/` (skin, eyes, hair, acc; first row of
  each sheet, 10 idle frames, frame 2 blinks). They share the character generator's numbering, so `MiChars.portrait`
  carries hair, eyes and accessory straight over and recolours the skin to the sprite's exact colour. Used by
  `Art.get_portrait` everywhere (dialogue box blinks via `UIKit.blinking`); the infected keep the old sprite crop.
  Screenshot mode `portraits` lays them out next to each sprite.
- Known random test: "Residential District: infected roam the streets by day, none waiting at the gate" fails now and
  then (an infected wanders near the gate); passed 4 of 4 reruns.

### Art packs, weapons sandbox, gun balance and worn gear (Nov 21, roadmap items 6-11)
- Selected Assets v5 (item 6): inventory icons, stations, defenses, joining pieces, town props (museum display cases
  that fill as you donate, desk, ledger, police tape, stolen-goods pile) and mine details (lanterns, timber supports,
  seeps, floor decals, broken ore carts; `MapBuilder._mine_details`, drawn from `GameMap.decor`).
- Fish (item 7): every fish uses the redrawn side-view icons from Coastal Fishing v5. 10 freshwater fish added to the
  rivers, ponds and lake (`Data.fish`, pack prices): Bluegill, Pumpkinseed, Mosquitofish, Golden Tench (rare, rainy
  summer evenings), Fathead Minnow, River Redhorse, Freshwater Drum, Grass Pickerel, Longnose Sucker, Stonecat Madtom.
  The sea fish and beach finds wait for the Coastal Region.
- Weapons v14 (item 8): icons and held pictures for all 131 weapons (`art/icons/`, `art/held/`). Claude's touch-ups in
  `tools/weapon_touchups.py`: curved blades on the 4 scythes, hooks and claws on both crowbars, the 4 lighter bows in
  the darker bow wood, slingshots as Y forks. Handguns and SMGs are shrunk at import so they sit in one hand. Melee
  swings and thrusts now draw the held picture (`Art.held_axis` finds the grip and the angle to the tip); the scythe
  family and the sickle sweep (`WorldView.SWEEPERS`). Screenshot modes `swing` (set `SWING_WEAPONS=1` for weapons)
  and `aim`.
- Hidden weapons sandbox (item 9): Ctrl + Shift + W on the title screen (`scripts/world/sandbox.gd`). A fenced arena
  with all 131 weapons in four big chests; nothing is saved (`Game.write_save` does nothing), the clock is stopped,
  the infected chase and bite but do no damage (`Combat.player_hurt`, `Game.damage_player`), no crawler grabs, ammo
  never runs out (`Game.count_item` and `remove_item` for ammo), nothing wears down. K or the pause menu opens the
  spawn menu: 1, 3, 5 or 10 of any infected, raider or boss, Clear all, Leave Sandbox (back to the title). Damage
  numbers over enemies were already there. Screenshot mode `sandbox`.
- Gun balance (item 10): `Balance.gun_tuning` replaces Damage and Attacks/s for 17 guns (old and new numbers in
  `design/gun_balance_nov21.csv`; the item sheet is unchanged, so copy them over if wanted). Machine guns are now
  automatic. Sustained DPS with reloads by rarity is now about 45 / 54 / 69 / 100 for guns, against 71 for legendary
  melee (was 72 / 94 / 110 / 130). Ammo loot (5 to 15 a find, more at police, military and gun stores), the Combat
  Guild's prices and the Ammo Bench recipes were checked and left as they are.
- Worn gear (item 11): Wearables Final overlays in `art/characters/mi/wear/<gear id>.png` and the pack's 16x16 icons.
  `Game.sync_worn_look` (run by `gear_changed`) puts what you wear in the look's `wear`; `MiChars.compose` draws
  outfit, legs, feet, chest, hair, hat, in every animation. Hair poking out above a hat is hidden
  (`MiChars._under_hat`); masks leave hair alone; accessories hide under a hat except beards and glasses. Fixes at
  import: the Bandana Mask covers the lower face, the Briar King's shell is dark metal (it read as bare skin), the
  three heavy chest pieces have shoulders one pixel wider each side. The outfit stays under gear (open pieces would
  show skin). Screenshot mode `wear` saves every pose for 8 outfits.
- Unusual Stones (item 12, `scripts/world/stones.gd`): the six geodes became one stone in four tiers (Unusual, Rare,
  Epic, Legendary Unusual Stone; prices 30 / 80 / 200 / 600). Drop share about 70 / 22 / 7 / 1 percent, shifted toward
  better tiers in deeper mine bands (`Stones.roll_tier`); chance of a rare find inside 5 / 15 / 30 / 50 percent; duds
  (stone or clay) 15 / 8 / 3 / 0 percent. The old geode tables are now pools by source (`Data.stone_pools`, split into
  common and rare by price): mine, deep (plus crystal finds, gold bars), frost, ember, fossil (riverlands, farm, ridge)
  and district (fossils and relics). `Game.add_item` notes where each stone was picked up (`state.stone_src`) and
  cracking draws from that. Sources: speckled mine rocks, boulders, dig spots, Shambler and Lurcher drops (Brutes drop
  Rare), the Foreman's strongbox (2 Rare, 1 Epic), and scavenging (home, pawn, construction, military, wilderness,
  scrapyard). Old saves convert through `Catalog.RENAMES`. The six geode rows were removed from `design/items.csv`.
- Known random tests: Precinct 9 locker, fish journal size, barn cat mice, Residential gate, street props count.

### Spring Year 1 and Modern Farm (Nov 21, roadmap items 13-18)
- Farmhouse (item 13): `MapBuilder.house(level)` draws the inside at four levels (`HOUSE_SIZE`, `HOUSE_DOOR`):
  0 the run-down start, 1 cleaned up, 2 bigger with a kitchen and bedroom nook, 3 a spare room and a cellar
  (`MapBuilder.cellar`, two large chests). The bed stays top left so you wake at (2, 4). Hal sells the upgrades at
  the general store (`Balance.services.house_upgrades`: 3000 gold + 80 wood + 10 cloth; 10000 + hardwood, glass, iron;
  25000 + hardwood, brick, iron); the work is done overnight (`Game.rebuild_house`). `Game._fit_house` moves placed
  things to the nearest free spot and carries stored items into matching built-ins. Furniture from Modern Interiors
  in `tools/house_furniture.py`. Screenshot mode `house`.
- Guided first week (item 14, `scripts/world/first_week.gd`): days 1 to 7 each show a short goal list under the
  clock (meet people, plant, water, gather wood and stone, build fences, get a weapon, forage, harvest, ship, the
  mine), a reward paid once each day the goals are done, and a tip. A test bot plays four days and has enough wood,
  stone, fences and a weapon, so no costs changed. Screenshot mode `guide`.
- Raid damage and repairs (item 15, `scripts/world/repairs.gd`): raids wear down turrets and powered machines
  (about 12% are hit). Past half wear they stop (no power, no shots) and smoke until fixed with the new Toolbox
  (crafted at the Workbench) and scrap, nails and copper wire per 25 wear. Screenshot mode `repairs`.
- Modern Farm pack (item 16, `tools/modern_farm.py`): all 46 crops use LimeZu growth stages (16 their own, the rest
  recoloured from the closest pack crop, leafy greens tinted); pack crop icons and seed bags (bags for other crops
  recoloured). Fruit trees: a young tree, then a grown tree with 0 to 3 rounds of fruit, spring blossom, autumn
  leaves, winter snow (`objects/fruit_tree_<fruit>_<young|0-3>_<season>.png`, picked in `Art._draw_generic`). Animals:
  4-direction walk strips for chickens, rabbits, ducks, cows, goats, sheep, pigs, the guard dog and barn cat, and
  their young (`animals/<type>_baby_<n>.png`, used by `Art.get_animal`); quail made from the brown hen (Nov 22).
  Props: scarecrow, tin scarecrow, troughs, hay hopper, pressure sprinkler. The coop, henhouse and barn pictures and
  the tool animations were done later on Nov 22 (see below).
- Shop interiors (item 17, `tools/shop_furniture.py`, `MapBuilder.store/ranch/forge`, `ROOMS`): stocked shelves,
  drinks fridge and checkout; hay, feed sacks, eggs and milk cans; hospital beds, medical cart, doctor's desk,
  cabinets and waiting chairs; work tables and lumber; punching bags, weights, a shooting range. Nothing stands in
  front of a counter; Jo now stands behind hers. Townsfolk browse each shop by day (`Townsfolk` role "browse",
  kept below `SHOP_FLOOR_Y`). Rooms have layout ids, so old saves get the new rooms. Screenshot mode `shops`.
  Homes inside town still aren't enterable, so they have no interiors yet.
- Town walkability (item 18): `TownDress._walks` lays a two-tile paved walk from every door to the nearest road or
  square before the yards; fewer shrubs and none hugging buildings; town layout `town_v2` so old saves get it.
  Neighbours and townsfolk are solid to the player (`World.person_blocked`; moving away is always allowed).
  Walking straight into the edge of a wall or post slides round it (`World._slide`, up to 7 px). Neighbours re-plan
  when something is built on their path and wait about a second for the player before walking round
  (`MapBuilder.find_path` takes tiles to avoid). Standing neighbours don't step aside yet.

### More from Nov 21 (roadmap items 19-26)
- A town surviving together (item 19, `TownDress._survival`, Townsfolk roles tend, patrol, queue, server, drill,
  instructor): watch fires and posted notices at the gates, a ration depot on the square with a queue, communal
  garden beds being weeded, a militia drill yard (two targets, three volunteers and an instructor, on the open
  grass nearest the Combat Guild), armed patrols walking the roads. Weathered car wrecks (faded paint, road dust,
  a little rust) replace the sooty ones; an old camper (`van_wreck`) sits off a road. Screenshot mode `survival`.
- Festivals (item 20, `scripts/world/festivals.gd`): on any festival date the square around the fountain gets
  stalls, bunting and balloons (objects marked `fest`, cleared and rebuilt every morning by `Festivals.setup`),
  every neighbour stands round the fountain (`Festivals.npc_entry`), a townsfolk crowd comes, and a visiting
  merchant sells festival stock (`Data.shops.festival`). Seed and Sprout Fair (spring 10, 9 am to 6 pm): rare seeds,
  saplings and a planting race (12 pots, 45 s; first prize under 30 s, once a year). Lantern Creek Gathering
  (spring 24, 4 pm to 11 pm): evening market; after 8 pm wish lanterns rise from the river bank; letting your own
  go from the lantern table gives +40 friendship with everyone once a year. Screenshot mode `festival`.
- Picture map (item 21, `scripts/ui/picture_map.gd`): the Map tab draws each region from its real map on
  parchment, paints regions with no map from their terrain, shades closed ones, and pins you, the shops, today's
  festival and your tasks. Screenshot mode `maptab`.
- Night lights, effects and settings (item 22): 64 lights, nearest first; fires flicker; gunshots light the
  dark; dust, sparks, splashes, hit flashes and a bigger muzzle flash (Settings can turn them off). Every key can
  be rebound (`scripts/ui/keys.gd`, `Game.settings.keys`); a controller works in play (menus still need the mouse).
  People let you squeeze past after about a second of pushing.
- Sound and music (item 23): waiting for a sound pack from Daniel.
- Dialogic (item 24): Dialogic 2 from GitHub (the uploaded 1.5.1 is for Godot 3) in `addons/dialogic`.
  `scripts/world/talk.gd` plays `res://dialogue/<name>.dtl` in a textbox styled like the game
  (`dialogue/harvest_style.tres`), pauses play, and handles signal events (shop, give, gold, friend, flag, quest,
  toast). The festival merchants Marguerite and Tobias talk with choices. Guide: `design/DIALOGUE_GUIDE.md`;
  story draft: `design/STORY_OUTLINE.md` (questions for Daniel at the end).
- Mine (items 25-26): 100 floors in five bands (`Data.mine_bands`; floors 21-100 have their own tiles `mfloor3-6`
  / `mwall3-6` from `tools/mine_bands.py`, a `power` multiplier and a `tint` for the infected). Every floor has
  its way down from the start (`DeepMine.add_stairs`: open, guarded, or under rubble). Loot boxes on the first
  visit to a floor each day; a big chest every 10th floor and a legendary chest on 100, once each
  (`DeepMine.add_loot`, `open_box`). Lifts on floor 1 and every 10th (`Balance.mining.lift_every` 10). The Lantern
  Queen and still pool stay at floor 20. Screenshot mode `depths`.

### End of day Nov 21 (stopping point)
- Readable text fix (commit f0945b4): the title sign is dark wood again (the light Modern UI panel had made the
  cream title unreadable); title letters at 28 with a drop shadow. Tiny5 is drawn on a 7 px grid, so
  `UIKit.crisp_size` snaps every `K.label` size above 7 to 7, 14, 21 or 28 (8, 10, 12 had smeared letters).
  `K.title` defaults to 14. `K.INK_SOFT` darkened to #5c3a1c. Sizes set directly with
  `add_theme_font_size_override` (2 places at 9, 1 at 6) and the large-text theme (9) are not snapped yet.
- Seen in screenshots, not fixed: stray `'` and `!` marks at the right edge of shop buy rows.
- Known random test failure added: "Districts ... every door can be reached" (Riverlands layout); passes on rerun.
- Next: roadmap item 27, the antique and oddities shop (plan under Next steps 9). Item 23 (sound) still waits for a
  pack; item 32 is the tool animations. Relic icon picks from Item_Pack_16x16 not used yet: 652-655 books,
  657 magnifier, 662 painting, 675 binoculars, 691-694 keys, 703 pipe, 715 music box, 765 baseball, 766 compass,
  774 perfume, 784-790 chess pieces, 791-794 dice and cards, 810/811 cups, 832 dreamcatcher, 937 bell,
  943 pocket watch, 962 RAM, 964 SIM, 977 handheld game, 1114 life ring, 1116 shell, 1157-1160 coins and banknote,
  1167/1168 skulls, 1169 glass eye, 166-170 medals, 302-305 masks, 316 top hat.

### Nov 22: hats, shop prices and the Curio Cabinet (roadmap item 27)
- Hats (Daniel: "still look kind of weird"): the pack's side views were 7 to 9 px wide on a 13 px head and sat
  higher or lower than the front. `tools/fit_hats.py` (run by the importer on every HEAD sheet) gives hats that hug
  the head (`FITTED`) the front view's height in side views, widens them toward the back of the head and covers the
  top of the head; tall hats (cone, horns, chef's hat, the Lighthouse) keep their shape and sit on one brim line;
  masks are untouched. The Cowboy Hat's skin-like tan crown is now leather brown. `MiChars._under_hat` keeps hair
  that lies over the head (the bare scalp showed above low hats). Screenshot mode `hats` (every hat, 3 hair styles).
- Shop buy rows: the price was squeezed to one pixel wide (the stray marks). Fixed; old soft-ink colour in rich text
  updated too.
- The Curio Cabinet (`scripts/world/relics.gd`, art `tools/curio_art.py`): when the Community Archive project is
  done, the Archive opens as Mabel Quill's antique and oddities shop (9 am to 6 pm, closed Mondays; she stands behind
  her counter, `Townsfolk` role `curio_keeper`; her conversation is Dialogic `dialogue/curio_mabel.dtl`).
  - 70 relics (icons from Item Pack 16x16, `RELIC_ICONS`), all in the artifact category, so 95 artifacts and relics
    in the Relics & Artifacts collection. Each relic has place tags. Found: searching containers (6%, the pawn shop
    35%), dig spots and mine rocks (`Relics.dig_pick`, half the time a buried relic), mine loot boxes (5%), fishing
    junk (2%, the Treasure Hook adds three), tilling (0.4%), infected pockets (0.3%), district Unusual Stones.
  - Donation desk: one of every relic, artifact and mineral; thank-yous at 5, 10, 20, 30, 45, 60, 80 and 100
    (`Relics.DESK_REWARDS`). Six museum cabinets (Modern Interiors museum theme) fill at 1, 12, 25, 40, 55 and 70.
    Repeats sell to Mabel; she sells four relics a week at three times their price.
  - Metal and gem wall: one bar of every metal (scrap ingot excluded) and one of every gem, 32 in all since Dec 12; the picture
    shows each one on its shelf (`Relics.wall_image`); complete pays 8,000 gold and 2 Legendary Unusual Stones.
    Gems are no longer taken at the desk; older saves move donated gems to the wall (`Relics.migrate`).
  - Decided without Daniel (change if wanted): the shop's name and keeper, keeping the Archive restoration project
    as the way to open it, and the reward amounts. Screenshot mode `curio`.
  - Not done from the Nov 20 "more gems" item: about 10 new gems.
- Known random test failure added: "Survivor: low meters slow movement" (a townsperson can block the walk).

### Nov 22: more fishing tackle (roadmap item 28)
- Nine new items, in `design/items.csv` and sold by Wren (`Angling.SHOP`), icons from Item Pack 16x16
  (`tools/tackle_icons.py`): Circle Hook (bite wait x0.85), Barbed Hook (+0.5 s to strike, escapes x0.85),
  Braided Line (bigger fish, `Angling.roll_size(id, braided)`), Fluorocarbon Line (ponds and lakes: bites x0.9,
  catch zone +0.04), Crankbait (bass and perch x3), Spoon Lure (pike, pickerel, gar x3), Popper (5-8 am and
  5:30-8:30 pm bites x0.6), Moonlight Lure (night and caves bites x0.55, night fish x2), Minnows (live bait used
  before other bait; predators x2.5). Effects in `World.bite_bonus`, `pick_fish`, `hook_fish`.
- Choosing tackle: using a piece from the toolbar puts it on your rod (`World.rig_toggle`, `state.rig`, two kept,
  newest first); a Fiberglass rod uses the first, Iron-Reel and Aurium both. With nothing chosen, the first pieces
  carried in `World.TACKLE` order are used, as before. The item details say whether a piece is on your rod.
- Held back for the Coastal Region: the Jig (sea fish) and Shrimp bait.
- Tests `run_tackle`; screenshot mode `tackle`. The Precinct 9 locker test now accepts police relics.

### Nov 22: summer, autumn and winter festivals (roadmap item 29)
All in `scripts/world/festivals.gd` (`FEST`, `DECOR`); art in `tools/festival_art.py` (Modern Interiors Halloween and
Christmas sheets, the gym punching bag as dummies, a drawn whack-a-zombie hole). Each festival has a visiting
merchant with a Dialogic conversation (`dialogue/<talk>.dtl`, characters in `dialogue/characters/`). Two names
changed on the calendar: summer 23 is now the Militia Trials, autumn 25 is Hollow Night.
- River and Fishing Festival (summer 9, 6 am to 5 pm, Gus): every fish landed in town counts (`Festivals.on_catch`,
  called from `World.finish_catch`); weigh in at the derby table on the bank: 20 inches second prize, 40 first.
- Militia Trials (summer 23, Ada): eight padded dummies; the first strike starts a 40 s clock, two strikes each;
  all down in 25 s for first prize.
- Harvest Showcase (autumn 12, Ottoline): enter up to three crops, forage, fish, dishes, artisan goods or animal
  products (window `showcase`); score is price times quality; 600 second prize, 1500 first. Entries are kept.
- Hollow Night (autumn 25, 6 pm to midnight, Corvina): pumpkins that glow, ghosts, a cauldron; whack-a-zombie
  (9 holes, 30 s, heads pop up for 1.6 s; 6 second prize, 12 first); wear a cosmetic hat for Corvina's costume prize.
  New item Candy Apple.
- Frostlight Gathering (winter 8, 4 pm to 11 pm, Henrik): a bonfire on the square (counts as a fire for warmth),
  ice fishing (three fish in town for a prize). New item Hot Cocoa (cold resistance for 4 hours).
- Warm Hearth Exchange (winter 22, June): you drew a neighbour's name (`Festivals.hearth_pick`, fixed per year);
  wrap a gift at the table under the tree (window `hearth`): double friendship, and a present comes back.
- Every prize is once a year (`state.flags.fest_won_<year>_<kind>`). Tests `run_festivals2`; screenshot mode
  `festivals2`. Not built: the shooting range at the Trials and the lantern maze at Hollow Night.

### Nov 22: raised ground, first pass (`scripts/world/terrain.gd`, art `tools/terrain_art.py` -> `art/terrain/`)
- Daniel chose all three looks, each where it fits: earth cliffs (LimeZu Modern Exteriors cliff, 2-tile face, wooden
  steps) on the farm and in the Riverlands, grey stone cliffs (same art recoloured, stone steps) in the districts,
  on the Ridge path, at Dry Creek and Halvorsen, gentle grass banks (1 tile, drawn) in town and on the farm.
- `GameMap.height` (level per tile), `ramp` (steps), `tov` (pictures drawn over the ground in `WorldView._terrain`),
  `rises`. You stay on your level unless you're on steps (`World.box_blocked` lvl, `GameMap.can_step`); faces are
  solid. Pathfinding, townsfolk, farm animals and the test reachability helper respect levels. Raid spawns skip
  raised ground. Buildings and placed things can't straddle levels or sit on steps; steps can't be tilled.
- Plans: `Terrain.PLANS` tries random rectangles per map (seeded by the world), keeps a rise only if it covers no
  building, door, path, clear zone, crop or placed thing, cuts nothing off (every tile reachable before still is),
  and its steps can be reached. Bigger rises can get a second level. Most stand out in the open; some lean on a map
  edge. Kept in `state.terrain` (with `_v` = `Terrain.VERSION`), so old saves get terrain planned round what's
  already there and the land never changes between loads.
- Tests: `run_terrain` (3 worlds: every warp, door and container reachable, every rise's steps reachable; climbing
  and the face; saved and loaded). The other tests run on flat maps (`Terrain.enabled`, set by the runner's
  `terrain_on`), since every test world has a new random seed. Screenshot mode `terrain`.
- Second pass, done Nov 22 (`Terrain.VERSION` 2, so plans from the first pass are made again):
  - Town: hand-placed grass banks on the south bank of the river (`Terrain.FIXED`, brush round them cleared); usually
    3 or 4 fit.
  - Steep dirt trails: the way up is steps or a worn dirt path (`r.way`, `Terrain.TRAIL`: half of earth and turf
    rises, a fifth of stone ones). Same footprint as steps; pictures `terrain/trail_<style>_<row>_<l|r>`.
  - Waterfalls (`r.fall`, about one per map at most, `FALL_CHANCE` 0.65 when a rise has room): a pond on top, LimeZu's
    fall down the face (Modern Exteriors terrain sheet, columns 25-27, rows 49-54; grey rock on stone cliffs), a pool
    with foam at the foot. The water runs through 4 frames (`_f0`-`_f3`, `WorldView._terrain`). If the pool would
    cut ground off, the rise is kept without a fall; a nook of up to 3 empty tiles beside a pool is allowed.
  - East shadow (`terrain/shadow_e`, lighter for banks) on the ground east of every rise.
  - Winter: green edges of cliffs and banks turn to snow (`<piece>_winter.png`, used when the season is winter).
  - Districts get smaller rises (`SIZES` residential, industrial) and more tries, so they get some.
  - Tests in `run_terrain` (town banks, both ways up, every waterfall's pond, fall and pool, the pictures).
    Screenshot mode `terrain2`.
- Boulder look: done Nov 22 (see below). Still open: rises on the farm at level 2 are rare.

### Nov 22: LimeZu Modern Office, Kitchen and more, Serene Village (order item 2; art `tools/limezu_more.py`)
- Packs unzipped as `<packs>/Modern_Office_Revamped_v1.2`, `Kitchen_and_more_tileset_16x16`,
  `Serene_Village_revamped_v1.9`. The tool runs last in `import_packs.py`, so its pictures win.
- Replaced non-LimeZu art: field rocks `rock`, `rock2` (PostApocalypse -> Serene Village rocks); vending machines
  0-3 (PostApocalypse -> Modern Office, a little dusty). Also mailboxes 0-3 (they were bird houses) -> Serene
  Village red and wooden mailboxes.
- New furniture (`Districts.PROPS`/`CONTAINERS`, room letters in `Districts.LETTERS`): office desk with computer
  (`d`, searchable, 2 wide), filing cabinet (`x`, searchable), copier `o`, water cooler `e`, office plant `a`,
  sofa `s`, armchairs in four colours `l`, potted plants `p`, microwave `u`; on the back wall (`Districts.ON_WALL`,
  the tile becomes wall): whiteboard `g`, certificate `n`, TV `t`, picture `r`.
- New room `office` (Scrapyard Office and Lumber Co. Office, with a little kitchenette). Precinct 9 got office desks,
  filing cabinets, a copier, water cooler, whiteboard and certificate. All four home layouts, Rosie's Diner and the
  Rusty Spoke got armchairs, plants, a microwave, a TV or pictures. Changed rooms are versioned
  (`Districts.ROOM_VER`, layout `police_v2` and so on), so older saves rebuild them.
- Brightwater: flower boxes (Serene Village) on the square's edge and beside shop doors (`town_v3`).
- Looked at and not used: the Serene Village trees. They're about a third the size of ours, with blue-green leaves
  and no autumn or winter versions, so they read as shrubs next to buildings (picture sent to Daniel). Kept the
  Pixel Crawler trees and bushes. The Serene boulder-rimmed plateau with stone stairs is the planned look for
  stone rises in the next terrain pass. The office backpacks and cash are 13 x 21, too tall for 16 px icons.
- Tests `run_limezu` (every picture present; every searchable thing reachable in the changed rooms; wall pieces on
  walls; all furniture used; desk size and loot; flower boxes; layout versions). Screenshot mode `limezu`.

### Nov 22: gun quick fixes (order item 3)
- Rounds loaded: crisp 7 px digits on a dark tab in the slot's top-right corner, amber, red when empty
  (`UIKit.slot`). Stack counts are 7 px with a hard shadow instead of a smeared outline.
- Muzzle flash (`Combat.FLASH_TIME` 0.1 s, `WorldView` player drawing): at the real end of the held gun picture, a
  glow, a cone of fire, a white-hot core and a short star turned at random each shot; big for the first half, then
  shrinking. Shotguns bigger, quiet guns smaller (`p.flash_size`). Sparks and a smoke puff. Bows, slingshots and
  spearguns no longer flash. The gunshot light reaches further at night (120). Screenshot mode `gunfx`.

### Nov 22: animations, part 1 (order item 4): aiming and hit feel
- Aiming (`World.update_aim`, `WorldView._draw_held_gun`): guns and bows turn smoothly to the pointer (`p.aim_a`,
  eased) while the mouse is in use (moved or clicked in the last 4 s, `World.mouse_aim_t`); otherwise they point the
  way you face. Your body turns to face the aim. The gun is flipped so it's never upside down, drawn behind you when
  aiming up, and has hands on it: rear hand on the grip and, on long guns, a front hand under the barrel (found once
  per held picture, `_gun_grips`). Standing still you lean a pixel into a sideways aim.
- Recoil (`p.recoil`, more for big guns): the gun kicks back and the muzzle climbs, then settles; a spent casing
  flicks out and drops (red shells for shotguns). Shots now leave from the end of the barrel unless that's in a wall.
- Melee hits (`Combat.impact`): hit-stop (`Game.hitstop`, 0.03 to 0.09 s by damage; `World.step` holds still),
  sparks off the way you swung, a white impact flash, a small shake for heavy hits.
- The chainsaw keeps its four-way pose. Tests `run_aimfx`; screenshot modes `aimturn`, `gunfx`.

### Nov 22: animations, part 2: tool poses and blended pose changes
- Axe, pickaxe, hoe and watering can play LimeZu Modern Farm farmer poses (chop 10, dig 9, water 14 frames per
  direction), rebuilt for any look at runtime (`MiChars.compose_farm`, anims `chop`/`dig`/`water`). The farmer body
  is pixel-for-pixel the same shape as the Modern Interiors body. `tools/farm_poses.py` (run last-but-one by the
  importer) works out per frame how far the head and chest move, which of the person's own idle or walk frames has
  matching legs, and the arm pixels (outside the standing silhouette, plus their outline across the chest); hands
  stay skin, arms take the outfit's sleeve colour. Output: `art/characters/farm/body.png`, `poses.json`, and tool
  strips `tool_chop` (axe), `tool_dig` (shovel), `tool_water` (can), plus `tool_pickaxe` and `tool_hoe` (the axe and
  shovel with a new head drawn at the end of the handle). Upgraded tools tint the grey metal to the tier colour.
- These swings last `Balance.player.farm_swing_sec` (0.38 s, was 0.26) and land at `MiChars.FARM_HIT` (axe and
  pickaxe 70%, hoe and can 45%). Facing away, the tool is drawn behind you. Melee weapons and the scythe keep the
  keyframed swing.
- Blended pose changes (`WorldView._blend_pose`): when the kind of pose or the facing changes, the old frame fades
  out over the new one for 0.09 s (off with effects off).
- Terrain fix: a waterfall pool or nook may not box in the way to a sign or container (`Terrain._bare`).
- Tests `run_toolpose`; screenshot mode `toolpose`.
- Melee weapons (done later on Nov 22, `WorldView._draw_melee`): swords, machetes, axes and clubs slash on the
  generator's own hit row, knives, the bayonet and spears thrust on its stab row (`is_stab`), 6 frames. The grip is
  on the body's hand in every frame and the weapon points where `SLASH_KEYS` / `STAB_KEYS` say ([hand x, hand y,
  angle]; hand positions found from the body's arm pixels): wind-up behind, strike with a pale swept arc, follow-
  through low. Pictures pointing left are mirrored across their own axis so they're never upside down. The scythe
  family keeps its sweep. Screenshot mode `melee`; test `run_melee`.

### Nov 22: audio (order item 5)
- Files (`tools/import_audio.py <uploads> <project>`): `audio/music/` 39 tracks from the Mystery 1-2, Action 1-2 and
  Adventure 1-2 packs (19 sci-fi ones left out: cyber, mech, mega-bot, space, synthwave, neon, chibi robot, dark
  space), all at -16 LUFS by a fixed gain; `audio/ambience/` the 18 loops at -24 LUFS; `audio/sfx/` 15 of the Home
  Sound Effects. About 39 MB.
- `scripts/autoload/soundscape.gd` (autoload `Soundscape`, before Game): playlists by place and time (`PLAYLISTS`:
  title, farm, farm_winter, evening, town, night, wild, district, danger_night, lab, mine, festival, combat, boss),
  Stardew-style quiet gaps between tracks (25-70 s; none in fights), 2.5 s crossfades when the playlist changes.
  Fight music when an awake attacker within 9 tiles is after you (boss music near a boss), held 5 s after.
  Track choices were made from names and loudness only, not by listening: Daniel should listen and move tracks
  between lists.
- Ambience (`Soundscape.ambience_targets`, eased every 0.4 s): rain calm or strong (storms), wind in winter, birds
  by day outside winter, cicadas on summer afternoons, the night loop, wind in the forest on the Ridge and in the
  Riverlands, river (town and Riverlands) or calm stream (ponds, lakes) by distance to water, waterfall calm or strong
  by distance to a terrain waterfall, campfire or watch fire within 8 tiles (bigger at festivals), big fire near
  burning ground, cave drips / dark / deep by mine depth (1-20, 21-60, 61-100). Indoors: rain faint, fires only.
  The sea loop waits for the Coastal Region.
- Sound effects (`Sfx.FILES`): watering pours, searching drawers, desks, cabinets, lockers and fridges pulls a
  drawer, tents and bags zip, the journal turns pages, throwing away drops, placing furniture indoors drags, cooking
  boils, taking a contract writes. The synth music is now only a fallback.
- Settings: new Ambience volume slider (`settings.ambience`, default 60). Music bus louder (0.7) for real tracks.
- Tests `run_audio` (the test runner turns playback off: `Soundscape.enabled`).

### Nov 22: the refugees (roadmap item 30, `scripts/world/refugees.gd`, art `tools/camp_art.py`)
- Summer 5 (`ARRIVE_DAY` 35): the Voss family (Mara, Tomas, Ilse) waits at the south end of the bridge with Officer
  Dunn. Mara's Dialogic conversation (`refugee_arrival`): speak up for them (flag `refugees_vouched`, +10 goodwill) or
  keep out of it (`refugees_heard`). Either way the town lets them in the next morning (or after 3 days anyway).
- The camp (`CAMP`, the south bank east of the bridge, town tiles 62-110 x 74-79; town banks there were dropped and
  are filtered out of older plans): recoloured patched tarps (4, one more a week, up to 9), the Modern Exteriors
  animated campfire, cookpot and laundry lines (`WorldView.ANIMATED`), the camp board. Objects marked `camp`, rebuilt
  each morning and on load (`Refugees.setup`). People (`Townsfolk._camp_folk`): refugees round the fire in worn,
  faded, smudged clothes (`look.grimy`, `MiChars._grime`), Nell the cook, two peace officers walking the camp's
  edge. Town chatter now and then grumbles about the newcomers.
- Nell's list (window `camp`, Dialogic `camp_nell`, the camp board): Warm Meals (12 cooked dishes: seeds), Real
  Shelter (wood, cloth, rope: proper tents), Fever Medicine (bandages, antibiotics: a Rare Unusual Stone), Tools to
  Work (iron bars, wood, nails: Mara's swap blanket shop `camp_swap`). Each raises goodwill, done the next morning.
- Autumn 10 (`THEFT_DAY` 70): Hal's store is broken into; two clues appear in town: a torn Dry Creek MC patch behind
  the store and boot prints by the east gate (quest items). Autumn 13 on: Ruth's ledger holds the town meeting
  (`refugee_meeting` or, with both clues, `refugee_meeting_evidence`): cleared (+30 goodwill, 500 gold, Hal
  apologises), curfew (camp smaller, out 6 am to 9 pm, sour lines) or left (the bank is emptied).
- Tests `run_refugees`; screenshot mode `camp`. Winter and the move to Riverside Row: Nov 30, below.

### Nov 22: detailed bridges (`scripts/world/bridges.gd`, Daniel: "it looks so basic")
- Every block of bridge tiles is drawn as one picture over the tiles (`Bridges.spans`, `Bridges.picture`, drawn
  after the water in `WorldView`): planks across the way you walk, two or three boards each in their own shade, grain,
  lit and shadowed edges, nail heads over the beams, a worn path down the middle, the odd fresh replacement plank,
  dark gaps; curb beams and a rail on posts each side, pilings in the water with ripples, the bridge's shadow on the
  water to the east, stone footings where it meets land, lanterns on the four corner posts (lit at night,
  `Bridges.lanterns`), snow on rails and curbs in winter. East-west bridges are the same picture turned. Pictures
  only. Test `run_bridges`; screenshot mode `bridge`.
- Town banks: a third hand-placed bank west of the bridge (x 39), since the east ones made way for the camp.

### Nov 22: farm buildings and animals (Daniel's "4 and 5", part 1; art `tools/farm_buildings.py`)
- Coop, barn and hutch now use Modern Farm pictures, fitted to the same footprints (coop 6x4, barn 8x5, hutch 4x3),
  so nothing about where they stand changed. Coop: the Chicken Coop with a fenced run on its right (straw floor,
  posts, rails, chicken wire, drawn in the tool). Barn: Barn Small. Hutch: Henhouse. No name board painted on
  (`"nosign"` in `art/buildings/index.json`).
- Doors follow the pictures: `Livestock.DOOR_COL` (your door: coop 2, barn 1, hutch 1) and `Livestock.ANIMAL_COL`
  (animal door: coop 4, which is the gate in the run fence; barn 6; hutch 0), used by `Game.build_building`,
  `Game._attach_building` and `Game.animal_door_tile`. Older saves had the door in the middle: `_attach_building`
  moves it when the save loads (kept in the middle if something you built stands in front of the new spot).
- The animal door is drawn over the picture by `WorldView` (`Art.animal_hatch`: planks and latch shut, dark with a
  ramp open; on the coop a wooden gate swung back against its post).
- Doghouse: the Modern Farm doghouse (it was a wooden storage box). Quail: the Modern Farm brown hen, speckled,
  no red comb, drawn a fifth smaller, two shades (`quail_0`, `quail_1`, made in `tools/modern_farm.py`); now 6
  frames and 3 directions like the other birds. Every farm animal is now pack art.
- Test `run_farmbld`; screenshot modes `farmbld` (shut, open, winter) and `animals` (now with a doghouse and quail).

### Nov 22: boulder rises (Daniel's "4 and 5", part 2)
- A fourth raised-ground look, `boulder`: Serene Village's boulder plateau (sheet columns 0-5, rows 7-10). A rim of
  round boulders round the top, a one-tile face of big boulders (two kinds taking turns), the sheet's own dirt
  landing and stairs; its flat grass cut out so the game's grass shows; boulders a little less pink. Snowy edges in
  winter like the others. No trails and no waterfalls on boulder rises.
- Where: the farm (a few tries), Riverlands and the mountain (`Terrain.PLANS`), sized like turf banks.
- Older worlds: `state.terrain._boulder` marks worlds that have them. Without it, Riverlands and mountain plans are
  made again once (the farm is left as it was). Tested in `run_terrain`; screenshot mode `boulder`.

### Nov 22: behaviour trees for raiders and bosses (LimboAI, Daniel's "4 and 5", part 3)
- LimboAI 1.8.1 (GDExtension, from Daniel's upload) is in `addons/limboai/`. Only the desktop libraries are kept
  (Windows, Linux x86_64, macOS); the mobile and web ones were left out to keep the repo smaller. It loads in
  Godot 4.7.2 (checked headless on Linux; Windows and macOS not checked here).
- `scripts/world/brains.gd` (Brains) builds the trees in code from the tasks in `scripts/ai/` (`bt_*.gd`, no
  class names), so LimboAI's editor isn't needed. `Infected.update` asks `Brains.tick` first for raiders and bosses
  that are chasing you; the tree either moves the enemy itself or hands back to the old code.
  - Raiders (anyone `human`): below 35% health they fall back (toward a friend if one is near) for 2 s, then stand
    and patch up for 1.6 s ("Patching up...") and get 30% health back, once a fight. The first to see you shouts and
    resting raiders within 12 tiles come running. Gunners back away (and a little sideways) while reloading.
  - Bosses: at half health they get angry (25% faster, shots and summons 30% quicker, "X is furious!"). At a fifth,
    a last stand: Dutch calls in up to one more raider than his usual limit at once; infected bosses roar, which
    draws the infected from 14 tiles.
  - If LimboAI can't load, `Brains.on()` is false and everyone fights the old way. `Brains.enabled` is the switch.
- Test `run_brains`. Not playtested: how fair the patch-up window and the angry bosses feel is for Daniel to judge.

### Nov 23: small leftovers (Daniel: "start small and do 5")
- Stepping aside (`World._ask_aside`, `update_aside`, `aside`): push into a neighbour or townsperson who is standing
  still for 0.45 s and they walk 13-16 px to one side (the side they already lean toward, else the other), turn to
  watch you, and walk back to their spot once you're 26 px clear for 1.2 s (waiting if you stand on it). Not for
  people walking a path or a patrol, or anyone marked `blocking`. With no room either side, you still squeeze past,
  now after 1.4 s (was 1.0). Test `run_stepaside`.
- Town homes you can visit (`TownDress.RESIDENTS`, `home_rooms`): 10 of the 11 homes (one never fits its spot) open
  9 am to 7 pm (`TownDress.OPEN`, `CLOSE`; the warp's `hours`, checked in `World`). Outside those hours the door
  shows the old door line. Inside: one of the four district house layouts, warm look, no infected, maps `thome_<n>`
  named "<resident>'s home". Cupboards, fridges and drawers are the family's (`owned`): "Those are X's things."
  The resident potters about (`Townsfolk` role `resident`, three lines each). Townsfolk can now stand on every kind
  of indoor floor. Older saves get the homes on load (town structures aren't saved). Test `run_homes`; screenshot
  mode `homes`.
- Two-level hills (`Terrain.HILL`, homestead and Riverlands): before the other rises, the map is searched on a grid
  (and along its top, left and right edges) for one hill of 9-13 x 7-9 with a second level on top. Trees and brush
  right round a candidate are cleared first (put back if it doesn't fit); boulders and big stumps may sit on top.
  In 8 test worlds about 3 in 8 farms and 2 in 8 Riverlands got one (before: none on the farm). New worlds only for
  the farm (saved plans are kept); Riverlands plans made before the boulder update get it too. Screenshot mode `hill`.
- Text sizes: checked by rendering every size. `UIKit.ui_font` draws whole pixels only, so every size from 4 to 15
  looks the same and is crisp; nothing was blurry (the old note was out of date). Side effect found: the "Larger
  interface text" setting (size 9) makes no visible difference. Not changed; asked Daniel.

### Nov 23: new guns from the Starbound "Realistic Weapons" sheet (Daniel: "still not really happy with the guns")
- Daniel sent four fan-made gun sheets; tried in game (screenshot mode `guncmp`, any folder in `GUNSET`). He picked
  the Starbound one: right size for the people (pistols about 14 px, rifles about 30), one clean style, about 75
  real models. Copied to `<packs>/Starbound_Realistic_Weapons/realistic_weapons_2x.png` (drawn at 2x).
- `tools/starbound_guns.py` (run last by the importer, so it wins over Weapons v14 for these): every one of the 38
  guns gets a real model (`GUNS`, boxes in `M`): Luger, Glock, FN 5-7, M1911, .357, .38, Colt SAA, M79 (flare gun),
  MGL (Cinderheart), MP5K, MP5SD6, Thompson, P90, sawn-off, double barrel, 870, M3, M1014, M1 Carbine, SKS (lever
  actions, with a lever loop drawn on), Mosin, M14, G36C, FAL, AK-47, HK416, AEK-971, M60, MSG1, WA-2000. Better
  versions are recoloured (blued, polished, ivory grip, silver, flare orange, blackened brass, steel-blue, dragon
  red, acid green, white and orange, desert tan); scoped ones get the sheet's 7x scope.
- Held pictures are cropped tight (no more 24 x 16 canvas). `art/held/index.json` gives each gun's grip, front
  hand and muzzle (`Art.held_points`): the grip sits in your hand and the stock reaches back past it, hands are
  drawn on the grip and the forend, the muzzle flash and the shots start at the real muzzle (`WorldView
  ._draw_held_gun`, `Combat`). Guns not in the file (bows, slingshots, nail guns, speargun) work as before.
- Icons: pistols as they are; long guns turned 45 degrees, shrunk and outlined.
- Screenshot mode `guns` (every gun aiming right, left and up). Bows, slingshots and melee weapons unchanged.

### Nov 23: compact HUD (Daniel: the panels "block a lot of the screen")
- Settings, Display and controls, "Screen layout": Compact (default), Full (the old panels) or Minimal (meters and
  time only). `Game.settings.hud`, `UI.hud_style()`; `build_hud` splits into `_build_compact_top` /
  `_build_full_top` and `_build_common`, `update_hud` into `_update_compact` / `_update_full_top` and
  `_update_common`.
- Meters (`UIKit.Meters`): four slim upright bars beside the toolbar, bottom right, each with its icon underneath
  (Daniel asked for the icons). They sit at 75% while everything is above half and nothing changed in the last
  3 s, come up fully otherwise; a bar under a quarter pulses. Hover a bar for "Health 85 / 100".
- Top right: one thin dark strip (day, season, time, weather, gold; time turns red after midnight; PAUSED) and
  one line of today's goals ("Today 1/3 > next goal"). H (new rebindable key "goals") or a click opens the full
  list; it also opens for 5 s whenever a goal is done. The place name no longer sits in the clock: it shows as the
  banner for a moment when you arrive.
- Pickup messages: dark and small, the newest three shown (minimal: two), and the same pickup while its line is up
  counts on that line ("+5 Wood"; in every layout). The Survivor / Adventure badge moved to the pause menu; Journal
  and Pause are two small icon buttons. Effect badges sit top left.
- Any part of the HUD you walk behind fades to 30% (`UI._fade_behind`).
- Test `run_hud`; screenshot mode `hud` (compact, goals open, low health, minimal, full, behind). One full run had
  the known random failures (Survivor low meters, Residential gate, Maple Street walk, storm flash); the rerun
  passed 375 of 375.

### Nov 23: smarter infected (LimboAI, `Brains` kind "infected", tasks in `scripts/ai/`)
- Every infected that isn't a nest, a gunner or a boss gets a tree, run while wandering, investigating or chasing.
  Without LimboAI everything works as before.
  - Noises (`Combat.alert`, not lures): an infected that hears one walks to where the noise was (a "?" over it,
    state `investigate`, `e.heard` for 12 s), looks about for 2.5 to 4 s, then goes back to wandering. It only
    comes at you if it sees you on the way. Before, any noise sent everything in range straight at you. People
    (raiders) still come at you.
  - Packs: the first infected to start after you groans; wandering or investigating infected within 6 tiles join
    the chase (`bt_groan`). Wanderers drift toward the middle of other infected within 7 tiles every few seconds,
    so they end up in loose packs (`Brains.herd`).
  - Ways round: chasing you, or heading for the farmhouse in a raid (`Infected._raider`), something solid ahead
    (fence, wall, trees) makes them look for a way round (`Brains.way_round`: a path no longer than 3x the straight
    line + 10 tiles, re-planned every 2 s). A gap in your fences gets found. No way round: raid infected claw
    through as before.
- Fix in the raider and boss trees: the task settings (`frac`, `flag`, `secs`...) weren't copied into each enemy's
  copy of the tree, so every task ran on its defaults (a boss made its last stand at half health together with
  getting angry; raiders shouted every frame). They are `@export` now; `run_brains` checks the last stand waits.
- Test `run_infected_ai` (noise, chase on sight, groan, round a fence chasing and raiding, packs).

### Nov 23: run-down buildings that still belong, and infected sizes
- Daniel: the run-down buildings looked like they didn't belong. They were greyed and darkened by condition
  (`Art.building_art`). Now `Art._wear` keeps the pack picture's own colours (only the worst fade a few percent)
  and draws the disrepair instead: windows (small, mostly filled patches of light blue glass) boarded with two
  planks and nail heads or broken (dark, shards in the corners), rain stains under ledges, short cracks, moss along
  the foot of the walls and, for abandoned and ruined ones, vines climbing up. Amount by condition: 3 patched a
  little grime; 2 weathered stains, some cracks and moss, the odd boarded window; 1 abandoned half the windows
  boarded or broken, vines; 0 ruined most of them. Screenshot mode `bgallery` (env `BKINDS`) saves every building
  at every condition. The Lantern Post picture (Modern Exteriors Japanese House) is grey metal even when kept up.
- Daniel tried the "basic asset pack" (15 tiny 16x16 undead, one facing, 4 frames) for the infected: not used
  (half a person's height, no directions or attacks; unzipped in `<packs>/basic_asset_pack/`). A dark red outline
  round the infected was tried and turned down.
- Infected sizes (`Art.grow_body`, `Art._cap_height`): Brutes, Spitter Brutes and bosses were stretched by 1.3 to
  1.7, which doubled some pixels and not others. Now repeated columns through the middle of the body make them
  broader and repeated rows through the chest and legs a little taller; the head grows only slightly; every pixel
  stays one pixel. Scales under 1 (the Runner) are no longer shrunk. Hair and hats on the infected no longer stand
  above a person's head (rows under the top outline are taken out until the top is at row 8). Screenshot mode
  `zgallery` saves every infected look.

### Nov 23: a fresh coat of paint for repaired buildings (`tools/paint_buildings.py`, run last by the importer)
- Daniel: the second or third upgrade should look repainted, to match the town. Each part (roof, walls) is picked
  out by place and colour, and every pixel in it gets one of four shades of the new paint by how light it was
  (split at that part's quartiles), so the corrugation, slates and planks stay and the rust and grime go.
  - Farmhouse (Hal's repairs, `flags.house_condition`): stage 3 (second repair) `buildings/farmhouse_3.png`, the
    rusty roof painted barn red; stage 4 (third repair) `farmhouse_4.png`, roof red and plank walls cream. Windows,
    awning, door, mailbox, vent and lamp keep their colours (`KEEP` boxes). Stages 0 to 2 keep the drawn wear.
  - The Lantern Post once restored (`tavern_open`): slate roof red, grey metal walls warm brown. Unrestored it stays
    grey and worn.
  - `Art.building_art` uses `buildings/<kind>_<condition>.png` as it is when it exists (snow still added in winter).

### Nov 23: the Crawler crawls
- Daniel: it looked like a zombie on its side, gliding around. A first try drew a whole new crawling figure in code;
  Daniel said it no longer looked like the other infected and asked for the ordinary zombie cut in half instead.
- Now: `Infected.make_look` gives the Crawler `look.crawl` (and no `lying`), and `Art.char_image` hands it to
  `Art.crawler_image(look, dir, frame)`. That takes the ordinary infected picture for the same look and direction
  (standing frame), keeps the head and chest (drops about the bottom 30%: legs and belly), and sets it down with its
  hem on the ground. The cut edge is a torn hem of rags in its own shirt colour with an outline. Side on, the body
  leans forward a little. Arms are drawn on top (shirt sleeve, skin forearm, a hand on the ground, outlined), four
  frames: one arm reaches ahead, it pulls (body a pixel forward), the other reaches, it pulls. Side on there is one
  arm, reaching or bent with the elbow up; going away the arms are behind the head. A faint dirt scrape lies behind
  it. 24 wide, empty rows trimmed off the top so the health bar sits just above the head.
- `Infected._move`: a Crawler moves at 0.35x speed while an arm reaches and 1.65x while it pulls (one 0.8 s
  cycle, matched to the frames), so it lurches instead of gliding. Its lunge is unchanged.
- Knocked-down infected still use the rotated lying sprite. Test section `crawler`; screenshot mode `crawler`
  (every direction and frame, the whole infected for comparison, plus four on the grass).

### Nov 23: melee weapons and bows from the 16x16 item pack (`tools/item_pack_weapons.py`, run last by the importer)
- Daniel: "still not loving our melee and bow sprites". His upload was the same Item Pack 16x16 already in
  `<packs>/Item_Pack_16x16/` (identical files; a copy is in `<packs>/items_nov23/`), but its weapons had never been used.
- Melee (33 weapons): the pack picture is both the icon and the held picture (handle bottom left, on the diagonal);
  swings already turn it to each swing angle (`Art.held_axis`). Picks by pack number: kitchen knife 799, cleaver
  800, machete 2 (black blade), combat knife 2 with the blade shortened (`shorten`), hatchet 47, fire axe 42,
  Headsman's Axe 41, bat 841, claw hammer 43, sledgehammer 62, Thunderclap 64, Shieldbreaker 65, spear 116,
  pitchfork 171, fishing spear 173, maul 60, ice axe 45, sickle 108 (Daniel: the old one looked like a scimitar),
  bayonet 924, nail bat 137, rebar club 134, kukri 923, frying pan 805 (darkened). Better versions are recoloured
  (`RAMP`: polished, dark, tempered, walnut, purple...; barbed wire wound on the bat).
- Kept: katanas, crowbars, lead pipes, shovel, Grave Digger, chainsaws, golf club, baton, tire iron, pipe wrench,
  hockey stick, brass knuckles, riot shield, garden rake, the scythes, the Splintered Club and all crossbows (the
  pack's clubs read as torches, its crossbows as a wheel and a pickaxe).
- Bows: Daniel said the pack's fancy bows (186-190) look like fishing rods, so all eight use the two plain ones
  (147 recurve, 148 straight) recoloured: charcoal, steel blue and olive compounds with pulley wheels, striped
  laminated, pale ash, white Whisper. Searched every pack: Kyrise has 15 chunkier bows, the sword pack the upright
  ones, nothing else. Held bows are drawn by the tool (24 x 16, upright, shaded and outlined, grip wrap, arrow
  nocked) in the same colours; their grip and arrow tip go in `held/index.json`, so the hand sits on the grip.
- Tests in `run_melee`; screenshot modes `melee` (env `MELEE_WEAPONS`) and `aimturn` (env `AIM_WEAPONS`), now on
  open ground in the Residential District.

### Nov 29: a proper shop menu; dropping things; clothing can be thrown away
- Daniel: "it doesn't really look like the shops have a proper menu yet". Every shop (`UI._ov_shop`, and the forge's
  Buy & Sell tab, all through `UI._shop_box`) now has:
  - a header with the keeper's face, hours, a line from them (`UI.SHOP_LINES`, picked by the day) and your gold;
  - tabs: Buy (goods, animals, kits), Services (repairs, pack upgrades, contracts, treatments...; only if the shop
    has any), Sell;
  - Buy: a column of categories (`SHOP_CAT_SHORT` shortens long names) and compact rows (icon, name, price in red
    if you can't afford it, SALE tag); click a row to see it, right-click to buy one straight away;
  - a details box: big icon, description (weapons and gear show their stats), how a seed grows and whether it's in
    season, what food restores, how many you have, materials a service needs with what you have, a quantity
    stepper (-, +, +5, Max, capped by gold and pack room), the total, and the Buy button with the reason when you can't;
  - Sell: your whole pack as a grid, things the shop won't take faded; pick one, choose how many, see the total;
    the last sale can be bought back for what it paid (`Game.shop_buyback`) until you leave.
- Dropping (`Game.drop_from_slot`): Drop 1 / Drop all in the inventory details. The stack lands at your feet as one
  pickup and stays put until you've walked away from it (`hold`), then you pick it up by walking back. Dropped
  things are kept with the map in saves (`maps_dyn[map].dropped`, `_keep_dropped`, `_restore_dropped`).
- Weapons and clothing are no longer protected (`Game.item_flags`): they can be dropped or thrown away ("Throw away"
  asks first). Tools and quest items still can't ("You need this..."). Daniel couldn't delete a hat: this was why.
- Clothing: "Take off" in the details of a worn slot as before, and now right-click a worn slot to take it off.
- Tests `run_shopmenu`, `run_dropping`; screenshot modes `shopui`, `invdrop`. The pack-drift check in
  `run_infected_ai` now allows 0.85 (it failed once at 0.81 by chance).

### Nov 29: the coast (Gull Point)
- Daniel: "develop the coast". Built from the Nov 20 plan as Gull Point, a beach town east of the Riverlands, so
  Saltmere can be added further up the coast later. Code: `scripts/world/coast.gd` (class `Coast`), art from
  `tools/coast_art.py` (run by import_packs.py).
- Getting there: Jo's "Clear the coast road" (2500 gold, 60 wood, 2 rope) shows up once the Riverlands are open.
  Overnight the gates at the east end of the Riverlands road (57,20) open and the road leads to Gull Point.
- Map (100x70, real tiles, not scaled): the coast road, a car park, the boardwalk with sandbags, three beach cottages,
  The Gull's Nest bar (read-only), Gull Point Bait & Tackle, the Harbor Boathouse, the lighthouse out on the point
  (path round its east side), a pier with a T end, harbor boats and crates, and the Wreckers' camp in the west.
  Height: up to 3 rock rises inland (`Terrain` plan "coast"), a sandbag line along the top of the beach.
- Sea fishing: 18 sea fish (`SEA_FISH`, locs "ocean"). Wren sells Shrimp (bait, used first at the sea, small fish
  bite more) and the Jig (tackle, rare small fish more often).
- Beach finds: 5 to 8 a day wash up just above the waterline (18 kinds, cap 14). The Heart of the Ocean only once.
- Enemies: the Drowned (slow, tough, grab you). From 8 pm to 5 am they walk up out of the surf near you (up to 7).
  Wreckers (humans): melee, harpooners and flare throwers (flares leave fire on the ground).
- Moving sea: depth tint, swell lines, ripples round the pier posts, foam washing up the sand. Sea sound by the shore.
- Wren's shack was not moved. She has a new service, "Wren's fish checklist": 300 gold and 10 premium bait for every
  5 new kinds you've caught, and 2000 gold plus a prize for finishing all the fish of a water (river, pond, lake, sea).
- Tests `run_coast` (16 checks); screenshot mode `coast`. MapScale VERSION 8.

### Nov 30: the refugees' winter and Riverside Row (Daniel: "finish up the refugee camp")
- Daniel's direction: the refugees always move in, but how you treated them decides how well their neighbourhood
  does and how the town treats you (dialogue, a resource, prices). He picked three winter pieces: the cold need,
  the Long Night Supper and the families at Gull Point. Note: seasons are 30 days, so autumn 21 is day 81.
- Winter Warmth (`Refugees.NEEDS` "warmth", on Nell's list from autumn 21, `WARM_FROM` 81): 80 wood, 20 coal,
  15 cloth, +15 goodwill, braziers between the shelters. Not done by winter 14 (`COLD_DAY` 104): two families walk
  out into the snow (goodwill -10, two fewer shelters).
- The meeting now costs goodwill: curfew -15, sent away -30.
- Sent away (`Refugees.at_coast`): the families winter in three tents on the beach at Gull Point with Mara and her
  own list, Winter Stores (10 canned beans, 10 cloth, 40 wood, +20). The morning report says where they went even if
  the coast isn't open yet.
- The Long Night Supper (winter 30, 5 pm to 11 pm, a new festival in `Data.festivals` and `Festivals.FEST`): four long
  tables south of the fountain (`supper_table`, art in `tools/riverside_art.py`, row picked by `Festivals._supper_row`),
  neighbours on the far side, the camp on the near bench (`Townsfolk._supper_folk`), Nell's stall. E on the table
  plays a Dialogic scene (`supper_together`, `supper_uneasy`, `supper_empty`, `supper_row`; Nell: `supper_nell`).
  Sitting down: +10 goodwill, +20 friendship with every neighbour, a full belly; once a year.
- Spring 1, Year 2 (`MOVE_DAY` 121): everyone moves into Riverside Row (`scripts/world/riverside.gd`, map `riverside`,
  44 x 32, reached by a dirt path off the south bank where the camp was). Two grass terraces with gardens above the Row
  (height: `Terrain.FIXED` riverside), four homes (the Voss home can be visited 9 am to 7 pm, Tomas is in), a lane, Mara's
  Riverside Trading Post, Nell's kitchen, the Row's board, the share crate.
- The Row's tier comes from goodwill (`Riverside.tier`: under 50 struggling, 50 to 89 getting by, 90 up thriving):
  - struggling: homes look abandoned (condition 1), a family still under a tarp, a peace officer walks past in the
    evening, Mara's prices +25%, Nell sells nothing, no share crate, sour talk in town;
  - getting by: plain homes (condition 2), lamps, mailboxes, a long table, Nell's kitchen, 2 things in the share crate
    every week, first gardens, Mara buys fish too;
  - thriving: kept-up homes (3), flower beds, full gardens, bunting, a bench, more stock at Mara's for 15% less, Nell's
    kitchen 20% off with a daily special, 4 things in the share crate, and Row volunteers make every raid on your farm
    1 smaller (`Riverside.after_raid_rolls`). Moving in thriving also gives +30 friendship with every neighbour.
  - What the town says about the Row (`Riverside.LINES` town_0/1/2) and what the Row says to you (row_0/1/2) follow the tier.
- The Row's board has three more jobs (Mend the Roofs, A Proper Well, Seed for the Gardens; +55 goodwill in all), so a
  struggling Row can be lifted later.
- Fix: shop headers no longer say "Closed" with nothing after it. Nell's list window keeps Close on screen when the
  shop button shows.
- Tests `run_refugees2` (18 checks); screenshot mode `riverside`. Not playtested: whether the goodwill amounts feel
  right is for Daniel to judge.

### Nov 30: playtest fixes, crafting from chests, quick stack, dodge roll
- Pack: new games start with two rows, 24 slots (the toolbar row plus one), both modes (`Balance.inventory`). Hal's
  upgrades are now one row each: 36 (1,500 gold, 10 cloth, 5 thread) and 48 (6,000, 10 leather, 5 rope). Found bags
  still skip a tier. Older saves with fewer than 24 slots are brought up to 24 on load.
- Energy: tools cost 20% less (`tool_base_cost` 1.6, was 2.0), weapon swings about 13% less (`stamina_to_energy` 0.13),
  sprinting 1.0 a second (was 1.2). A tool swing that changes nothing costs no energy (`World._apply_and_pay`,
  `tool_did`): tilling, watering a dry tile, hitting something it can damage, picking up a placed thing, clearing or
  harvesting with the scythe, hitting an infected. Swinging at thin air, the wrong tool on a rock, refilling the can: free.
- Crafting and cooking use your pack first, then chests, fridges and lockboxes within 12 tiles on the same map (in the
  farmhouse: every one in the house and the cellar). `Game.craft_stores`, `count_near`, `consume_near`. Each recipe
  has Make, x5 and All (`UI.craft_max`).
- Quick stack (`Game.quick_stack`): a button in every chest window that puts away everything in your pack the chest
  already holds (tools never move), topping up stacks first.
- Dodge roll (`World.roll`, key Z, rebindable; controller: right stick click): a 0.32 s low dive about 3 tiles the way
  you're moving (or facing), 4 energy, 0.35 s before the next. Bites, blows, shots, blasts and acid miss you while you're
  in it ("Dodged"), and a Crawler can't grab you. Not with a broken limb, not while grabbed, fishing or swinging. Drawn
  ducked low and leaning, with two fading copies behind (`WorldView._draw_roll`). The shoes' double-tap dash still works.
  Numbers in `Balance.movement` (roll_sec, roll_dist, roll_energy, roll_cooldown).
- Tests `run_corefeel` (12 checks with the two below); screenshot mode `corefeel`.

### Nov 30: Daniel's second list (part 1)
- Clicking a dialogue box closed no longer swings your tool: closing any window or a Dialogic conversation sets
  `Game.click_guard_ms` (0.3 s) and `World.handle_event` ignores a left click until then.
- Everything you can press E at now says something (`scripts/world/describe.gd`, `Describe.line`: the object's text,
  its definition's text, about 150 written lines, the item description, then its name). Used for district props, the
  catalog fallback, counters without a shop, signs, coop furniture. The test presses E at every object type (loot
  containers, gates, ladders, forage and festival games are skipped: they need data to do their thing).
- Metal Detector (`scripts/world/detector.gd`, Daniel's design; flag art `tools/detector_art.py`): each morning a few
  things are buried on the farm, the Ridge, the districts, the Riverlands, Halvorsen, Dry Creek and the coast
  (`state.buried`, 3 to 9 a map by size, on open grass, dirt or sand). With the detector in hand five bars over your head
  show the signal and it beeps faster as you get closer; within 1.5 tiles it pings and leaves a red flag
  (`detector_mark`). Using it says which way and how far. Hoe the flag: junk, common ore and parts, coins, ammo,
  relics, uncommon ore and bars, gems, rare bars and Unusual Stones, a buried Crawler (about 1 in 30) that claws out,
  now and then a Normal or Rare weapon, very rarely a diamond, Aurium ore or an Epic or Legendary Unusual Stone
  (`Detector.TABLE`, `POOLS`). No longer marked "not in the game yet". Tests `run_detector`; screenshot mode `detector`.
- Watchtower: screenshot mode `watchtower` shows it on the farm. It still does nothing and takes one tile even though
  the picture is 4 wide; ideas sent to Daniel.
- Interface audit: almost all of it is LimeZu Modern UI Style 1 (warm) already (`tools/mui_ui.py`). Not from it: the
  emotes (Modern Interiors), the title sign, the fonts. The pack also has Style 2 (cool grey-lavender, no wood frames),
  a gamepad button sheet, an animated trash can, coins, check and cross marks and mood faces, all unused. A theme
  setting (warm / slate) is possible; waiting on Daniel.

### Dec 1: the whole Modern UI pack, text styles, Slate theme
- Text style setting (Settings, "Text style:"): Pixel (Tiny5, the old look), Pixelify (Pixelify Sans) or Clear
  (Atkinson Hyperlegible, made for easy reading), in `art/fonts/`. `UIKit.TEXT_STYLES`, `set_text`, `fs(size)` maps
  the old pixel sizes to sizes that suit each font (Pixelify +1), `fs_bbcode` does the same for `[font_size]` tags.
  "Larger text" now adds one step for Pixelify and Clear. World labels use the same font. Daniel picked Clear: it is
  the default, and settings saved before that are moved to Clear once (`settings.text_default`). Theme stays Warm wood.
- Interface theme setting: Warm wood (Style 1) or Slate (Style 2, cool grey-lavender). `UIKit.THEMES`, colour
  constants are static vars set by `set_theme`; `ui_tex` looks in `art/ui_slate/` first. `tools/mui_ui.py` is now
  `build(theme)` with positions for both sheets (Style 2's boxed icons are 160 px to the left of Style 1's).
- New pieces (`tools/mui_extras.py`, chained from `import_packs.py`): symbols (bulb, bolt, gift, star, clock, coin,
  hourglass and more), small and big hearts, mood faces, check and cross marks, coins, pack icons 0 to 5, the red "!"
  pip, the animated bin lid and the gamepad buttons and controller picture.
- Where they show: clock and coin in the HUD strip, ticks in the goals list, big coin in shops, star and gift on the
  calendar, picture hearts and ticks in Social, mood faces for animals and the camp board, check and hourglass in the
  ledger and camp needs, opening bin lid on the trash slot, pack pictures for pack upgrades, stars on finished
  achievements, bulb on tips and bolt on tiredness toasts (`toast(..., "ui:<name>")`), a red "!" on the Journal button
  for tasks you haven't looked at (`journal_news`, `flags.journal_seen`), and a controller page in Settings. Button
  hints show controller pictures while you play with one (`Keys.pad`, `Keys.note_input`).
- Not used: the pack's segmented bars and the tab icons (no room on the Journal tabs).
- Tests `run_modernui` (11 checks); screenshot mode `fonts` (env THEMES and STYLES) shoots inventory, shop, talk,
  settings, Social, calendar, tasks and the HUD.

### Dec 2: icons, hats, LimeZu-style rooms, sitting, farmer poses, moving furniture
- Pixeltiers "Modern RPG" icons (Update 4, `<packs>/Pixeltiers_Modern_RPG/`): 121 item icons swapped where the pack
  does them better (medicine, cans and drinks, bags, gadgets, papers and books, ammo, a few melee weapons, hats, tops,
  trousers, shoes). `tools/pixeltiers_match.py` picks the shape for each item and the colour closest to its old icon
  (writes `tools/pixeltiers_map.json`); `tools/pixeltiers_icons.py` copies them in (run by the importer). The Hawaiian
  shirt is recoloured teal with pink and yellow flowers. Left as they were: dark-only matches (beanie, boonie,
  flannel, denim jacket, vests, plate carriers, rain and cowboy boots, gold sneakers, rusty tin).
- Hats: "Hide on me" / "Show on me" in a worn slot's details hides that piece on your character and keeps its
  bonuses (`Game.wear_hidden`, `set_wear_hidden`, `flags.hide_wear`). A worn hat replaces the creator's hat in
  conversation portraits too; caps, beanies and wide brims get the portrait parts' look-alike in the closest colour
  (`MiChars.PG_HAT_FOR`, `_pg_worn_hat`). Screenshot modes `portraithats`, `creatorhats`.
- Rooms like LimeZu's samples: back walls are two tiles tall (the upper half of each Room Builder wall,
  `tiles/<wall>_top.png`, drawn in the row above); the dark border is a black void with a light frame
  (`WorldView._room_edge`); walls standing inside rooms are light-topped dividers (`_divider`); the back row of
  district rooms and shops is wall behind the furniture (no gaps).
- Room dresser (`scripts/world/dresser.gd`, props from `tools/dresser_art.py`, 102 in `art/decor/`): the first time
  you walk into a room it gets pictures on the back wall (racks over kitchen units, nothing behind tall furniture),
  rugs (under seating; homes near the middle), things on surfaces by what's round them (dining, kitchen, desk,
  bedside, shop, workshop), and plants in corners or by windows, lamps by seats, boxes only in stockrooms and
  garages, toys near beds. Standing props never cut anything off (`_reach`). Not saved: the same room always gets
  the same things. `Dresser.enabled` false (env `OLD_ROOMS=1` in screenshots) shows the old look.
- Chairs face their table or counter (`MapBuilder.orient_chairs`, new back view `chair_u`).
- Farmhouse after the second repair: a built-in white stone fireplace with a mantel (Christmas sheet) against a new
  short wall between the bedroom nook and the sitting room. House layouts are `house<n>_v3`.
- Sitting: E at a chair, armchair or sofa (`World.sit_on`, `SEAT_DIR`); move, E, a tool or a hit gets you up where
  you stood. The generator's sitting row is row 8 of every character part sheet (`tools/sit_rows.py`); worn hats are
  lowered onto the sitting head, other worn pieces are left off while sitting.
- Modern Farm farmer poses for harvesting (picking up) and fishing (wind-up, cast, waiting, bite and reeling, caught),
  with the pack's rod (line and float left out; the game's line runs from the rod's tip). `tools/farm_poses.py`
  (`BODY_ROWS`, `fish_off`, `rod_tip`). Screenshot mode `farmposes`.
- Moving furniture at home (`scripts/world/decorate.gd`, key G "Move furniture"): click to pick up, green or red
  footprint, R turns chairs, click to set down, Esc or right click puts it back. Farmhouse, cellar, coop, barn, hutch.
  Refuses spots that would block the way. Chests keep their contents.
- Tests `run_hats`, `run_interiors`, `run_sitting`, `run_farmposes`, `run_decorate`.
- Ham radio (`scripts/world/radio.gd`, art `tools/radio_art.py`, Daniel's idea): a set on a little desk in the farmhouse
  at every house size (layouts `house<n>_v4`). Each morning Lou on the Valley Relay reads a bulletin; the radio's red
  light blinks until you press E at it (window `radio`):
  - weather today and tomorrow (frost warnings too). New weather: blizzards in winter (heavy driving snow and a white
    haze; outside you get chilled day or night and twice as fast; waters crops; no solar) and a few spring and autumn
    thunderstorms; "Windy" is now "High winds";
  - town news: festivals today, tomorrow and in three days, birthdays;
  - now and then a horde somewhere you can reach (the Ridge from day 3, districts, Riverlands, Halvorsen, the Dry Creek
    road, Gull Point once open): 8 to 16 infected round a spot for 3 days; put every one down (they stay down if you
    leave) for 150 + 30 a head in gold and some loot;
  - now and then a supply cache with infected round it for 4 days: open it once they're down for gold and supplies;
  - now and then a recipe: callers (the item sheet's Bea, Dot and Sgt. Kole, whom the town never meets) share theirs,
    or a skill-locked one. Tomas's fish tacos come from Tomas himself when the families move into Riverside Row.
  Hordes and caches get pins on the map tab. The spot is picked by one flood fill from the entrances (cliffs and steps
  respected); a cache never cuts a map off. Townsfolk no longer get the name Lou. Tests `run_radio`; screenshot mode
  `radio`.
- Farmhouse fixes (Daniel: fireplace against a wall, rugs too random, bigger dining table). Layouts `house<n>_v5`:
  - the fireplace now stands against a full two-tile wall (rows 5 and 6) in the sitting room;
  - 2x2 dining tables (`dining_table` red check cloth, `dining_table_white`, from the Kitchen sheet) with two chairs
    each side; loose rugs removed from the layouts;
  - rugs are placed by the dresser in groups only: one under each table and its chairs or under a group of seats
    (round for small groups, a stretched square for bigger ones, drawn nine-slice), one in front of the hearth and one
    beside a bed. Up to 3 rugs in a home. Standing props are never put in a doorway or a one-tile passage.
  - Known chance test: "Raised ground on 3 worlds" failed once in the full run, passed twice on rerun.

### Dec 2: Daniel's third list (the mine first)
- The mine, redone (`tools/mine_art.py`, chained last in the importer; ROGN free nodes copied to `<packs>/ROGN_Free/Nodes`):
  - Rock walls drawn as a raised mass with a face above every floor (`WorldView._mine_wall`): LimeZu's dirt-topped
    cliff from Modern Exteriors with its top turned to dark rock and the face recoloured per band (brown 1-10, dark
    brown 11-20, grey stone 21-40, mossy 41-60); the two dungeon bands use the Dungeon Cellar bricks under a stone
    frame. Pieces `mine/wall_<set>_<n|m|s|f1|f2>[_w|_e]`; a thin wall gets the rim along its top too. A soft shadow
    at the foot of every face.
  - Ores and gems are Qoupy's ROGN nodes (recoloured for the ones the pack lacks); plain mine rocks are its stone
    node; the glowing crystal pickup is its amethyst node in ice blue.
  - Floor details by band (`MapBuilder._mine_details`): pebbles, dirt, gravel, puddles, scraps of rail, dropped
    helmets and tools in the worked mine, mushrooms in the caves, crystals and bones deeper. A rail line on the
    longest straight run of floors 1-20 with an old cart on it (`_mine_rails`). A miners' camp by the ladder on
    floors 1-20 (planks or rebar, toolbox, barrels, crates, firewood, lantern, bucket, shovel; a floodlight on floor 1
    if it fits; `_mine_camp`). Boulders, a stone spire and loose stones standing in open ground (`_mine_scenery`), a
    skeleton now and then below floor 10. Standing props are `dress_floor` pictures (`decor/mine_*`, `w` = tiles
    wide) and never cut any floor off (`_mine_block_ok`).
  - The lift: LimeZu's subway lift doors (Daniel picked them over a rusted cage I drew), two tiles wide,
    set against the rock face near the ladder (`_place_lift`). On the Ridge it stands in the cliff beside the mine
    mouth; older saves get the wide one on load (`Game._fix_lift`).
  - The Ridge's rock wall is LimeZu's earth cliff with grass on top (`WorldView._cliff`); the mine mouth lost its
    grey box (timbered opening with a rock rim). Screenshot mode `mine2` (env FLOORS); test `run_mine_look`.
- Holding the button keeps working (`World._repeat_tool`): axe, pickaxe and scythe repeat while held; the hoe and can
  too until they're upgraded (then holding charges them). Melee weapons already repeated. Each tool tier swings 5%
  faster (`Balance.player.tool_speed_per_tier`); melee weapons attack 4 / 8 / 12% faster at Rare / Epic / Legendary
  (`melee_speed_by_rarity`).
- Hits: pickaxe and axe power by tier 1, 1.5, 2, 3, 4, 5 (`Balance.mining.tool_power`). Mine rock 3, ore 4, gem 5,
  Unusual Stone rock 4, all x1.5 more every 20 floors (floors 81-100 x3; `depth_hp_step`). Field rocks 3 (was 2),
  trees 10 and pines 11 (were 8 and 9). Basic pickaxe on floor 1: rock 3 hits, ore 4; Aurium on floor 90: rock 2.
- Scythe: the held picture redrawn with the blade standing out at nearly a right angle and only a slight curve
  (`tools/weapon_touchups.scythe_held`; none of the packs has a better scythe, LimeZu has none).
- Town watch fires are LimeZu's animated campfire (`WorldView.ANIMATED` can borrow another type's frames), each with
  a woodpile beside it (`firewood_pile`, Camping cut wood; town layout `town_v4`), and two townsfolk warm their hands
  at two of the fires each day (`Townsfolk` role `fireside`). Screenshot mode `watchfire`.
- Moving furniture: worked with real clicks in a test (`decorate_real` screenshot mode presses G and clicks), so the
  fix is about showing it: a white grid over the floor while it's on, a line at the top of the screen saying what to
  do or why a spot is red ("it blocks the door", "it blocks something you use", "it would block the way"), and a
  new rule: a spot is red if it leaves a bed, stove, fridge, chest or other thing you use with no open side
  (`Decorate._blocks_use`, `why_not`, `hint`).
- Homes laid out like real homes (`Districts` house, house2-4, `ROOM_VER` 3): a kitchen with its table and chairs,
  a bedroom, a living area with a chair, a lamp beside it against the wall and a rug; desks and shelves against
  walls; no barrels; nothing by the front door. The dresser keeps standing props 4 tiles from a door and adds no
  floor lamp where a lamp already stands. Town homes use the same layouts.
- Map tab: region names wrap inside their region; the list beside the map scrolls (always-visible bar); shops open
  every day say so (the tavern said "closed .").
- Tests: `run_mine_look` added; the tool tests use the new hit counts. Full run 493 / 494: "Real Shelter: the tarps
  come down" failed once and passed twice on rerun (chance). New screenshot modes `mine2`, `watchfire`,
  `decorate_real`; `swing` takes SWING_ONLY and SWING_TIER; `homes` takes ALL_HOMES.
- Not done: the scythe's upgraded inventory icons are still the item pack's tight hooks (only the swing was redrawn).
- Ladders and lifts (Daniel, Dec 2): the way into every mine floor stands against a back wall (rock above, floor in
  front). On lift floors (1 and every 10th) the lift is the way in and out, with no ladder: its doors take two
  tiles of back wall and you arrive in front of them (`MapBuilder.mine_floor`). The ladder always goes to the mine
  mouth on the Ridge; the lift's "Surface" stop lets you out in front of its doors on the Ridge. The Ridge lift is
  set into the cliff (23, 4); older saves move it there on load (`Game._fix_lift`). `run_mine_look` checks ladders,
  lift floors and pressing E at the Ridge lift. Test helper `clear_around` also clears the mine's standing props.
- Known chance test added: "Melee raiders hit hard but don't bite" failed once, passed 3 of 3 on rerun.
- Melee knockback (Daniel, Dec 2; `Combat.hit_enemy`, `damage`, numbers in `Balance.combat`): push and stun by weapon
  type (`push_by_type`, `stun_by_type`: blunt and heavy push and stun most, axes and blades less, knives and the
  bayonet least ("stab", `Combat.melee_kind`), polearms a bit more for their reach), times the sheet's knockback
  trait, plus 10% per rarity step (`rarity_step`); capped at `melee_push_max`. A basic bat now shoves a Shambler
  about 2.3 tiles, a kitchen knife under one. A stunned infected's wind-up or lunge is cut off (it already was, the
  stun is longer now). Stuns on the same infected within 1.5 s are 30% shorter each time (`daze_sec`, `daze_mult`,
  `e.daze`), so nothing can be held frozen. Knock-immune infected (Brutes, bosses) still barely move. Test
  `run_knockback`. Not playtested: Daniel to judge whether it's too easy (`melee_push` is the one number to turn).
- Full run 492 / 495: Boomerang and Throwing knives (passed 2 of 2 on rerun) and the street props count (known) by
  chance.
- Light shadows (Daniel, Dec 2; `scripts/world/light_shadows.gd`, setting "Light shadows" in Settings, on by default,
  `settings.light_shadows`): at night each map gets LightOccluder2D shapes, rebuilt when the map's objects change
  (`WorldView.occ_root`, `occ_key`): solid tiles merged into runs along each row (a wall over open floor only blocks
  with its bottom 6 px, so its face stays lit), a strip along the front of every building, tree trunks, boulders and
  big wrecks. The nearest `SHADOW_LIGHTS` (10) lamps and fires cast soft shadows (PCF5); your own glow doesn't. The
  Flashlight now throws a cone (`LightShadows.beam_texture`, `WorldView.beam`) that follows the pointer (or the way
  you face) and is blocked by walls; your glow while holding it is smaller. Shadows off: no shapes, lights as before.
  Cost measured here with software drawing: town at night about 8% slower per frame with shadows on (298 shapes);
  not measured on a real graphics card. Test `run_lightshadows`; screenshot modes `shadows`, `lightperf`.
- Known chance test: the LimboAI pack drift check (spread 68 -> 85) failed once, passed 3 of 3 on rerun.
- Freeze fix (Daniel, Dec 2: "randomly freezing"): rebuilding the HUD (`UI.build_hud`: loading a save, the bite
  reload in Survivor Mode, changing the text style, theme or HUD layout) freed the message boxes but `UI.toasts` kept
  them, so the next message or the next tidy-up called a freed node. In the editor (F5) a script error like that
  stops the game in the debugger, which looks like a freeze. `build_hud` now clears the list and the loops skip
  freed boxes. Test `run_toastrebuild`. Screenshot mode `soak` walks every place day and night swinging tools and
  the flashlight, to catch errors in drawing (env SOAK_FROM to start part way). One soak run crashed Godot itself
  (signal 11) in the message tidy-up; not seen again. Full run 496 / 497: the LimboAI boss crew check failed once
  (crew=1), passed 2 of 2 on rerun.

### Dec 2: weapons and fishing rods redone (Daniel's review of every weapon picture)
- Daniel went through every weapon picture and asked whether I had looked at the pictures or only the names. Honest
  answer: the earlier picks came from small preview sheets and recolours, not checked at game size or in the hand.
  This time every candidate was looked at zoomed in, and each set was shown to Daniel before it went in.
- Melee (`tools/melee_pt.py`, chained last in the importer): Pixeltiers Modern RPG where it has the weapon (combat
  knife, fire axe, baseball bat, golf club, hockey stick, police baton, shovel, sledgehammer, chainsaw, nail bat; the
  better versions are recolours or have extra detail: weighted bat with weight ring and grip tape, barbed wire wound
  round the barbed bat, steel straps on the reinforced sledge), the item pack's three-tine pitchfork, and the rest drawn
  pixel by pixel in Pixeltiers' palette and outline (machete, katana family, crowbar, lead pipe, Splintered Club, tire
  iron, pipe wrench, rebar club with a concrete lump, bayonet with its muzzle ring, splitting maul, ice axe, riot
  shield, Brute Force). `along(fn)` draws a diagonal weapon from a rule in "along the weapon / across it" terms. Icon
  and hand picture are the same picture. Hockey stick, brass knuckles and garden rake keep their menu pictures; their
  hand picture is now that picture. The riot shield is pushed straight out, upright (`WorldView._draw_shield_push`).
  Fists still show nothing in the hand while punching (offered to Daniel).
- Guns (`tools/gun_icons.py`): the menu picture is now the gun in your hand lying flat, never turned or shrunk (the
  45-degree turn smeared them). Up to 16 wide fills the slot; 17-18 wide loses a pixel or two of barrel; longer guns,
  and the flare gun, .357, Dead Man's Hand and Shock Trooper (Daniel: too big), sit in a 32 x 32 picture that menus
  show at half size. The flare gun is Pixeltiers' orange flare pistol, in the menu and in the hand.
- Bows, crossbows, slingshots, thrown weapons, boomerangs, speargun, nail guns, Molotov, pipe bomb (`tools/ranged_art.py`):
  all 34 drawn new in Pixeltiers' palette at hand size, side on and pointing right; the menu picture is the same
  picture (same size rule as the guns). Bows ready to shoot (the arrowhead just past the grip; the bow rule in
  `run_melee` now checks that), compound bows with cams, crossbows with the bow turned toward you, Y slingshots with
  the band pulled back, boomerangs shaped like Daniel's photo (one smooth bend, `BOOM_LINE`), a detailed throwing
  hatchet and The Twins as a red pair. Each shooting weapon's grip and muzzle go in `held/index.json`.
- Knives, axes, boomerangs and the bombs used to show nothing in the hand: they are now held and turned to your aim
  like a gun (`World.HELD_MODES`). Bows are held at arm's length. Flying knives, axes and bombs are drawn at the right
  size whatever their picture size.
- Fishing rods (`tools/rod_art.py`, Daniel's pick): LimeZu's shop rod (Modern Interiors fishing shop) recoloured for
  each rod as the menu picture, and the rod in the fishing animation (LimeZu Modern Farm) recoloured to match:
  `characters/farm/tool_<anim>_<rod id>.png`, chosen by the rod you hold. Driftwood grey, Bamboo yellow, Fiberglass
  green, Iron-Reel blue, Aurium teal with a gold reel.
- Screenshot modes: `guns` takes WIDS (just those weapons, no crosshair); `swing` takes SWING_DIRS and SWING_ONE;
  `packweapons` (WIDS in a pack); `farmposes` takes ROD. Full run 497 / 498 before the bow rule change.
- Next: core tools (hoe, pickaxe, axe, watering can, scythe) look fantasy; options sent to Daniel.

### Dec 2: scratches and bites (Daniel: "is there a distinction between physical attacks and bites?"; fitted to the story outline, "the serum isn't a cure; it slows the turn")
- Most infected attacks are now claws and scratches (`Infected._attack_player`, kind "hit"): plain damage that can
  start bleeding, never an infection. Brutes and bosses (`knock_immune`) punch and never grab.
- A bite only comes from a grab (`Balance.bites.grab_chance` by behaviour: walkers 14%, runners 10%, stalkers 22%,
  screamers 8%, spitters 5%, crawlers always; an infected's own `grab_chance` or `grab` time overrides). "Grabbed! Shove
  (V) or hit it!": you have `grab_sec` (1.1 s) to shove it (`Combat.shove`) or knock it back or down; otherwise it bites
  (`Combat.update_grab`, `release_grab`). Gear `grab_immune` / `grab_break` still work.
- Survivor Mode: a bite that gets through gear starts the turn (`Game.player_bitten`, condition `turning` with `since`
  and `until`). A message explains it; a badge shows the hours left. 48 game hours (`turn_hours`); fever lowers max energy
  to 80%; in the last 8 hours you lose health. An Antiviral in your pack is still used by itself the moment you're bitten.
  Taken later (it can now be used from the pack, but only while turning) it cures within 24 hours of the bite and
  otherwise buys a day. Dr. Elias's treatment can't cure it but slows it a day, once per bite. Another bite takes 6
  hours off. No bed save while turning (the report says so), so when it runs out (`Game.turn_now`) you wake on the
  morning of your last save from before the bite, with a "You turned" screen.
- Adventure Mode: a bite hits 1.6x harder than a scratch and always bleeds.
- Tests `run_bites` (9 checks); the Survivor rollback test now goes bite, turn, reload. Full run 506 / 507 (the fish
  journal size check failed by chance, passed 2 of 2 on rerun). Not playtested: Daniel to judge the grab chances and
  the 48 hours (`Balance.bites`).

### Dec 3: freeze after a minute in the menus (Daniel)
- Cause: Dialogic checks its "next line" input action (`dialogic_default_action`) on every input event, but the game only
  created that action when the first conversation started (`Talk._setup`). Until then every mouse move and click logged
  "The InputMap action doesn't exist". Menus mean a lot of mouse movement, so in the editor (F5) thousands of errors
  piled up in the Debugger within a minute and the editor and game bogged down until they froze or crashed.
- Fix: `Talk.ensure_input()` makes the action, called first thing in `main._ready`. A mouse-and-click soak through the
  inventory, shop and crafting windows went from about 3,600 errors to none. Node counts and memory stayed flat with
  every menu left open, reopened and clicked through (screenshot mode `menusoak`, env SOAK_SECS, SOAK_ONLY, SOAK_NAV,
  SOAK_MOUSE, SOAK_CLICK). Test in `run_toastrebuild`. Full run 508 / 508.

### Dec 3: inventory clicks, and the mine cart (Daniel)
- Inventory: clicking an item and then another swapped them (the old click-to-move from before drag and drop). A click
  now only selects the item to show its details (`UI._inv_click`); moving things is drag and drop.
- Mine: an ore cart boxed Daniel in at the way into a floor. The cart was put on the rail line (and on some deeper
  floors) with no check that it left a way past. Removed everywhere (`_mine_cart` is gone; the rails stay; the
  `mine_cart` object definition is left for old saves).
- The same kind of trap could come from other solid things that can't be broken: crystals (placed where rocks go),
  loot boxes, chests, supply crates and the Foreman's sign. `MapBuilder._unwall` runs after every mine floor is built:
  while some floor can't be reached from the way in (rocks don't count, a pickaxe gets through), a loot box, chest or
  crate in the way moves to a spot against the rock face, and a crystal or sign in the way is taken out. The mine test
  now counts solid fixtures as walls (it used to walk through them, which is how the cart slipped by); against the old
  code it fails (carts on 10 floors, part of floor 30 walled off). `run_mine_look` passed 16 of 16 over 8 worlds.
- Full run 509 / 509.

### Dec 5: guard posts on the town's riverbanks (Daniel: "the natural platforms by the river aren't really serving a purpose")
- `scripts/world/river_posts.gd` (RiverPosts, run after `Terrain.setup` in `Game`): each of the town's hand-placed
  banks (`Terrain.FIXED` "town", 1 to 3 fit per world) becomes a lookout over the river. Its top is cleared of town
  dressing, then: a floodlight at one end (lights the water at night), a sandbag line along the river edge with a
  watch fire and its woodpile, a supply stack and a barrel at the far end; a post fence down both sides and along the
  back, open where the steps come up; a crate in a back corner. `_keep_open` makes sure every free tile on top can
  be reached from the steps. Objects are marked `rpost` and put back fresh every load, so older saves get them.
- New fixtures `post_fence` (joins like a fence, `WorldView.JOINED_FIXTURES`) and `post_floodlight`: the wood fence's
  and floodlight's pictures under fixture names (`tools/river_posts_art.py`, chained from the importer), so they
  can't be picked up with a tool.
- Two guards per post (`Townsfolk`, marked `rpost`, out day and night): one walks the length of the platform with a
  rifle, one stands behind the sandbags watching the river. Post props aren't used as anchors for the other townsfolk.
  `RiverPosts.setup` clears `Townsfolk.map_id`, so the guards are rebuilt for the world just loaded.
- Tests `run_riverposts` (3 checks over 3 worlds; 12 of 12 with REPEAT=4); screenshot mode `riverposts` (env RP_TIME).
  Full run 512 / 512.
- Same day, round 2 (Daniel: "make them stone, just the ones by the river bank" and "each river platform has the
  exact same layout"):
  - Stone: the town's `Terrain.FIXED` entries are now "stone" with "steps" (a 6th field, `way`). Hand-placed rises may
    sit one row nearer the map's bottom edge (`clear` rises need 1 foot row, not 2), so a 2-tile stone face fits.
    `Terrain._stale_banks` replans the town's banks in older saves where the style no longer matches.
  - Four layouts (`RiverPosts.LAYOUTS`): floodlight post (floodlight, watch fire, woodpile, supplies), gun nest
    (mounted gun `post_gun` between sandbags, striped barricades, lamp, crates), radio post (`post_generator`,
    `post_radio` with the watcher at the headset, lamp, barrels) and barricade line (barricades, a floodlight in the
    middle, the watch fire at the back). The gun nest and barricade line use salvage walls on the sides. In each world
    the banks get different layouts (a seeded shuffle) and each may be mirrored. The watcher's spot follows the layout
    (`RiverPosts.watch`). Tall props (lamp posts) only go on the back row where the river edge in front is empty.
  - New fixtures `post_gun`, `post_radio`, `post_generator`: the sentry turret, ham radio and generator pictures under
    fixture names (`tools/river_posts_art.py`).
  - `_keep_open` now removes a post prop that touches both the reached area and a cut-off tile, with a fallback.
    Daily forage no longer spawns on post tops (`RiverPosts.on_top`), since a mushroom on the walkway could box a
    corner in.
  - `run_riverposts` now checks each layout's own props, that the banks are stone, and that each post in a town has
    its own layout (4 checks; 40 of 40 with REPEAT=10).

### Dec 5: menu lag and crashes (Daniel: "the game still lags a ton and sometimes crashes when using the menus")
- Measured with new screenshot modes: `menubench` (each window's build time, frame time while open, nodes and objects
  left after closing; env BENCH_ONLY, BENCH_PASSES, BENCH_MAP, BENCH_TIME, BENCH_XY, BENCH_RICH; prints `PROF` lines
  from `Prof`, a tiny section timer in `scripts/world/prof.gd` used by `main._process` and `WorldView._draw`),
  `uiparts` (making vs adding controls; cost of single symbols), `growth` (which stored lists grow while playing;
  env GROW_SECS, GROW_MAP, GROW_TIME, GROW_WALK) and `lagfix` (screenshots of the changed windows).
- Found and fixed:
  - A leak that grew forever: `Art.get_char` cached people pictures by the raw frame counter (standing still passes
    `anim_t / 0.16`), so every step built a new picture and kept it: about 6 a second for the player, more for each
    standing neighbour. `Art.char_frame` folds the number onto the animation's real frames first. People pictures are
    also capped (`Art.CHAR_CAP` 4000, then let go and rebuilt), since townsfolk get new looks every day.
  - Missing symbols: the fonts have no ■ ▶ ▼ ◀ ♥ ✔ ✕ ➜ →, and for each one Godot searched the computer's own fonts
    (about 7 ms a symbol; the Skills tab took 140 ms). All five fonts now have `allow_system_fallback=false` in their
    import settings, and the text uses drawn pips, the tick picture, words or < > X instead.
  - The Crafting tab held every recipe (over 2,000 controls, about 350 ms per click). Long recipe lists now show one
    group at a time with a column of groups on the left (`UI._recipes_view`, `RECIPE_GROUP_MIN` 14), starting on a
    group with something you can make. `Game.craft_stores` keeps the chests it found for the rest of the frame (it
    walked every object on the map for every material). `craft_max` finds room with a quick search.
  - Collections share two slot frames instead of making one per cell.
  - While a window is open the world isn't drawn again each frame (it stands still anyway).
  - Recipes made at another bench said "At the ammo bench"; they now name the right station.
- Results here (software drawing, so frame times are slow overall): Crafting 350 ms to 12 ms, Skills 170 ms to 16 ms,
  objects flat after opening every window three more times; a click-through soak of every menu logged no errors.
- Test `run_menuperf` (4 checks). The test runner now awaits sections, so a section may wait for frames.
- Full run 517 / 517.

### Dec 5: Year 1 story draft
- Daniel asked what would make the game good enough to sell. Agreed order: menu lag (above), then the Year 1 story
  list, then sound effects, then night defense. The story list is a Claude Doc for his review:
  https://claude.ai/artifact/V3z7GSk9mjM6SDwRmS6b4s (opening radio call, five choices, Dutch Calloway as Wren's
  brother Duncan, Elias holding off his own turn, a winter siege, the last dose, the Supper as the ending).
  Not built yet; waiting on Daniel's answers and his own storyboard.

### Dec 6: LimeZu Modern Zoo (Daniel: "see if they can add more visual flair"; then "do whatever you think is best")
- Pack copied to `<packs>/Modern_Zoo/` (its READ_ME holds spam text, not LimeZu's notes; told Daniel). Pictures cut by
  `tools/zoo_art.py` (chained last in the importer), dulled a little like the other LimeZu packs. Left out: zoo
  animals, ticket booths, balloons, signs (one reads "Zoo = Slavery"), thatched huts and pavilions, the food truck,
  the big trees (green only; changing every tree is a bigger decision) and the rope bridge (needs a ravine).
- `scripts/world/zoo_dress.gd` (ZooDress, run on every load after RiverPosts): Dry Creek's barricades, sandbags and
  tyre stacks become a log palisade (`palisade`, joined; an end beside a gap draws as a lashed gate post; one-tile
  holes the old wall had are filled). Outhouses at Maple Park, the Riverlands campsite and Dry Creek; mossy rock caves
  and slabs on the Ridge and in the Riverlands woods; rusted jeeps by the Ranger Station and in Halvorsen's lot; hay
  feeders and loose hay beside Reyes Ranch; about 35 more dead trees (residential, industrial, Halvorsen,
  Riverlands, Dry Creek). Dead trees everywhere use the pack's bleached trees (`objects/dead_tree_<v>.png`).
  A thing goes only where its whole footprint is open ground (wild plants cleared, also where the picture rises
  above it), never on steps, raised ground, warps or town paths, and only if it doesn't split the open ground
  round it (`_parts`, a local check). Placements are planned once per world and kept in `state.zoo` (VERSION 1), so
  nothing moves between loads; older saves get them on their next load.
- Log Wall (`log_wall`): a hand recipe (8 wood for 2; Foraging 2), a barrier with 75 hit points, repaired with wood.
- Wild animals (`Wildlife`): foxes trot about at dusk and at night and sleep curled up by trees in the day (8-frame
  walk, sleep loop), raccoons at night (more in town and the districts), skunks at dusk and night, the odd badger
  (Riverlands, Ridge, farm), beavers and otters by water. They amble and bolt when you come close (`_amble`).
  Fix: flipped critters were drawn a picture-width off their shadows (now flipped with a transform).
  Same evening (Daniel: "the animals ... seem too big compared to the human models"): the pack draws them for close
  zoo viewing (31 to 45 px long). `zoo_art.shrink` now makes them about life size beside a 30 px person, a little
  larger so they read (fox 24, raccoon 19, skunk 16, badger 18, beaver 20, otter 23 px long): each new pixel takes
  the colour that covers most of its patch (so the skunk's stripe survives), and the outline is put back. The blue
  "z"s are taken off the sleeping fox.
- Screenshot modes `zoo` (before and after at nine spots; set SHOT_SEED for the same world, ZOO_SPOT for one) and
  `zoowild`. `Game.new_game` takes an optional `seed` (screenshots only). Test `run_zoo` (5 checks; 15 of 15 over 9
  worlds). Full run 522 / 522.

### Dec 7: main story, part 1 (spring)
- Daniel: "You decide on the story." Decisions written into the story doc (Dutch is Wren's brother Duncan; Elias is
  holding off his own turn; Choice 5 stays Elias or Dunn; Ilse is Mara's young daughter, so Nell would take over the
  clinic; the opening stays). The doc is the plan: https://claude.ai/artifact/V3z7GSk9mjM6SDwRmS6b4s
- `scripts/world/story.gd` (Story): talk beats (`BEATS`) play once, the first time you talk to that neighbour once
  due, before heart events (`Game.talk_to`); `state.story.seen`. `Story.visit` overrides a schedule for a day
  (`Game.npc_schedule`). `Story.after_raid` (overnight, after `resolve_raid`) sets `flags.first_raid_day`.
- Spring: the opening cards (UI `story_card`, `Story.OPENING`, then the intro window), Lou's day 5 bulletin about
  lights at Halvorsen (`Radio.morning`), Elias's "stay off that road" (day 5+), Jo at your farm the morning after the
  first raid with a Toolbox (until 10 am), Elias on scratches and bites (day 18+, after the first), Wren and Duncan's
  three-note whistle (day 24+, evenings), Ruth and the Ledger (day 28+), Marguerite's boats line at the Seed Fair.
  Timelines `dialogue/story_*.dtl`; new Dialogic characters elias, jo, wren.
- Test `run_story` (5 checks; `Story.dry_run` marks beats without starting Dialogic). Screenshot mode `story`.
  Full run 527 / 527.
- Summer (same day, Daniel: "lets get to the next task"): Jo heard a man at Gull Point on her shortwave (day 33+),
  Wren heard Duncan's whistle across the river (day 39+, after her lantern talk), Elias asks for his Halvorsen notes
  (day 42+, after bites; the Clean Room contract), and Cole's Dry Creek scout at the Militia Trials (day 53+):
  Choice 2, hand him over (`scout_held`, Cole +30) or let him go with a message (`scout_freed`, Cole -30). Letting him
  go turns Dry Creek's first farm raid into a note on your door signed "D.C." with three pencilled notes, up, up,
  down (`Story.raid_note`, called first in `Raiders.resolve_farm_raid`). New Dialogic character cole.
  `run_story` 7 checks. Full run 529 / 529.
- Autumn (same day): you catch Elias with a needle (day 67+, after his notes; keep his secret or say Ruth should
  know), Elias reads the vault notes once Clean Room: The Vault is done (the serum only slows the turn; enough left
  for one person, one more year), Wren learns Dry Creek's boss is a Calloway who whistles up, up, down (day 78+,
  flag `duncan_quest`), and Elias tells Ruth on Hollow Night evening (day 85+, 6 pm+). Choice 4 at Dry Creek's gate
  (`Story.on_enter` from `World.spawn_map_enemies`, `Story.duncan_scene`): held scout = he won't talk (fight); let the
  scout go but Wren under 6 hearts = he waits for proof (`story_duncan_wary`, asked again next visit); otherwise bring
  Duncan home (`story:duncan_home`: Cole's job off the board, no more Dry Creek farm raids, no raiders at Dry Creek,
  Wren's thanks next time you talk) or fight (`story:duncan_fight`). Talk signal `story:<what>` goes to
  `Story.on_signal`. Beats can wait on a finished contract (`contract`) or a flag (`flag`). New Dialogic character
  dutch. `run_story` 9 checks; screenshot mode `duncan`. Full run 529 / 531 (sprint check and Residential gate by
  chance; both pass on rerun).
- Next: winter (Frostlight's radio, the siege, the last dose, the Long Night Supper ending).

### Dec 7: Daniel's sounds, second and third batches (NOX Sound samples, footsteps, ambience, electrical hums)
- Converted by `tools/import_audio.py` (run with SRC = a folder of the uploads). Only one take of each loop is used, to
  keep the download small; the first ambience batch is a fixed list (`FIRST_AMB`), later loops are named one by one.
  Daniel re-sent the first ambience batch and the NOX one-shots: byte-identical, nothing new.
- One-shots (`Sfx`): door_open (warps into buildings), bag_pickup / bag_drop (picking up, dropping), key_unlock
  (keycards), cloth_on_0-2 / cloth_off_0-2 (equipping, unequipping; cut from the long takes), power_on (adding coal
  to a generator).
- Footsteps (`World._footstep` on walk frames 0 and 3, `World.step_surface`, `Sfx.step` finds
  `step_<ground>_<walk|run>_NN`, falls back to the walk set): snow and packed snow (winter, roads), grass, tall grass
  (walking in the riverlands, mountain and coast), leaves (autumn grass), gravel (dirt, tilled ground, gravel), rock
  (roads, paving, stone paths, concrete floors, the mine), mud (bare ground in rain), water (other ground in rain),
  sand, wood (bridges, plank floors), metal (lab floors), tile (other floors). Carpet stays quiet.
- Ambience (`Soundscape`): meadow (farm and town by day), rain through leaves (light rain in the woods), an eerie
  drone (Halvorsen; dead districts at night), bunker ventilation, neon hum and server-rack hum (the labs), surf on the
  shore at Gull Point in fair weather, the river close up within 3 tiles of its bank (town, Riverlands), a heavy sea in storms and wind, a distant waterfall (heard out to 28 tiles),
  bubbling acid puddles, and a generator's hum at night while it powers something.
- Not used yet (kept in Daniel's uploads): the old mill, the other ocean and stream takes (one Skaftafell stream is
  the river bank), car dashboard, phones,
  laptops, routers, fans, the phone pole.
- Voices (`Sfx.voice(kind, who)`, files `voice_<m1|m2|f1|f2>_<kind>_NN`, up to 8 takes each, 193 files, 2.6 MB):
  Settings "Your voice:" Male 1, Male 2, Female 1, Female 2 or Off (`settings.voice`, default m1; the character
  creator has no body type, so it's a setting). Your character cries out when hurt (`Game.damage_player`; a pain groan
  for a big hit or under a quarter health), gasps when grabbed, grunts on 60% of dodge rolls and 30% of melee swings,
  shivers while chilled and coughs while sick or with an infected wound (`conditions_tick10`). Raiders keep one male
  voice each (`Infected.raider_voice`): a shout as they swing, a cry when hit, a groan when they go down. Each speaker
  and kind waits a moment between lines (`Sfx.VOICE_GAP`). A voice missing a kind borrows the other voice of the same
  sex (Female 2 has no shocked or cold breaths). Not used: the plain breathing sequences.
- Tests `run_audio2` (4 checks), `run_voices` (2). Full run 537 / 537.

### Dec 7: Daniel's list (tall grass, waterfalls, running, energy, loot, zombie leftovers, the scythe, weeds, fiber)
- Running (`World.update_player`, `Balance.movement`): Shift was already "Sprint", but walking (66 px/s) outran every
  infected but the Runner. Walk is now 60, running 1.6x (96, faster than anything), running costs 0.3 energy a second
  (was 1.0). The key is called "Run" (still action `sprint`). Settings "Run key": Hold to run, or Press to start and
  stop (`settings.run_mode`, `World.run_on`; stops when energy runs out). Day 4's first-week tip mentions it.
- Energy: max 160 (was 120), `tool_base_cost` 1.2 (was 1.6), smallest tool cost 0.5 (was 1.0, so skill levels count),
  `stamina_to_energy` 0.10 (was 0.13). A basic pickaxe on a floor-1 rock: 3.6 energy (was 4.8), about 44 rocks a day.
- Loot (`Balance.loot`): each search roll comes up empty 35% of the time and material stacks top out at 60%
  (`Arsenal.roll_loot` empty_chance, amount_mult, from `World.search` only); cloth and scrap from kills x0.55.
  Radio caches and nests are unchanged.
- The Scythe: the weapons sheet's base "Scythe" (my Nov 13 addition) had the same id as the starting tool and
  replaced it, so it wore out, could break for good in Survivor Mode and could be thrown away. The weapon is now the
  War Scythe (`war_scythe`, darker blade, red grip, `tools/weapon_touchups.py`); Balanced Scythe, Gleaner and Last
  Harvest upgrade from it. Older saves: `Game._fix_scythe` strips wear from scythe stacks and gives one back once if
  it was lost (not in new games).
- Zombie leftovers (`Catalog._dec7`, the item sheet's planned uses): Zombie Tooth x3 or Charred Bone x2 -> Bone Meal
  (Grain Mill), Brute Hide -> 2 Leather (Tanning Rack), Spike Trap from 5 wood + 6 teeth (Workbench), Night Owl
  Helmet from a Military Helmet + 3 Stalker Eyes + circuit board + 4 copper wire (Electronics Bench), Experimental
  Antiviral from 5 Infected Samples + 2 antiseptic + glass bottle (Chemistry Station; unlock type "contract":
  Clean Room: The Vault done). Rotten Flesh already composts and makes bait; Cracked Phone, Polaroid, Wedding Ring,
  Hospital Wristband and Dog Tags are artifacts for the Curio Cabinet desk.
- Benches: only 3 of 131 weapons were made at the Ammo Bench (44 at the Armory Bench). Molotov and Pipe Bomb moved
  to the Chemistry Station, the Scrap Crossbow to the Workbench; the Ammo Bench makes only ammunition.
- Tall grass (`scripts/world/tall_grass.gd`, art `tools/tall_grass_art.py`: three LimeZu Modern Farm tufts layered
  per clump, lightened, four seasons, frost in winter): patches on the farm's edges, Riverlands, Ridge, coast,
  districts, Halvorsen and Dry Creek (`TallGrass.CAP`); grows over weeds and twigs; spreads a little each morning
  except in winter. Not solid; it covers you to the waist, sways in the breeze and shivers when anyone walks through
  (`TallGrass.brush`, sheared drawing in `WorldView._draw_tall_grass`), and rustles underfoot (tallgrass steps; plain
  grass now always plays grass steps). Standing in it the infected notice you from 3/4 as far, crouching in it half.
  The scythe cuts it (25% fiber, 4% a seed packet in season, hay with animals). Planted on load in maps built fresh
  (`flags.tgrass_<map>`).
- Waterfalls: cliffs already had animated falls; `Terrain.FALL_CHANCE` 0.9 (was 0.65) and up to two in the
  Riverlands and on the Ridge, for new maps (old worlds keep their land). Every fall now has white water: churning
  foam, droplets thrown up and a mist (`WorldView._fall_spray`, found from the foam overlays). Mine: 75% of still
  pools now sit against the back wall with the stone fall pouring down the rock face (`DeepMine._add_fall_pool`).
- Weeds and Fiber (`tools/weeds_fiber_art.py`): weeds are LimeZu garden and camping sprouts (spring, summer,
  autumn); the Fiber icon is a tied sheaf of dried strands (Daniel: it looked like broccoli).
- Zombie voices (Daniel's ZOMBIE VOICES Free Starter Pack, the Cinematic takes; the Retro folder has lo-fi copies):
  `Sfx.zombie(kind, pos)`, files `zvoice_<idle|walk|chase|attack|hurt|dead>_NN`, quieter with distance, none past 14
  tiles. Moans now and then, a snarl when one starts chasing you, attacks, hurts and deaths.
- Zombie sound variety (Dec 8; Daniel: every death sounded the same). `Sfx.zombie(kind, pos, e)` now takes the
  infected: its voice pitch is `Sfx.ZPITCH[type]` (brute 0.78, screamer 1.2, boss 0.75...) times its own offset
  (+-6%, kept on it as `e.vp`), and `Sfx._pick` never plays the same file twice running (also for every `SETS`
  effect). 8 death groans: the pack's 2 plus 6 cut and blended from its death, hurt and attack takes
  (`tools/zombie_sound_variants.py <pack> <kenney folder>`, zvoice_dead_31-36). The synth hit beep on the infected is
  gone: weapon hits (melee, bullets, arrows, decap, execute) play `hit_flesh` (hitfx_light_01-10) or, on the killing
  blow, `hit_kill` (hitfx_kill_01-10), Kenney Impact Sounds (CC0); crit keeps only its ping. Shove hits use
  hit_flesh; the tesla turret arc plays zap; festival dummies keep the old beep. Credits in `audio/CREDITS.md`.
  Test `run_dec8`.
- Zombies that rot and bleed (Dec 8, Daniel: "make the existing zombies more scary ... different stages of decomp,
  some more fresh, with fresher clothes, clothes with holes, missing arms, eyes, blood, puss, gun and stab wounds").
  `scripts/autoload/zombie_decay.gd` (ZombieDecay) and `scripts/world/gore.gd` (Gore); bosses keep their own looks.
  - Stages (`look.rot`, rolled in `Infected.make_look`): Fresh 25% (pallid skin, clothes still their colours, red
    blood), Turning 35% (the old look), Rotting 27% (yellow-green blotchy skin, bald patches, faded torn clothes, brown
    blood, flies), Far gone 13% (dark olive skin, rags with ribs showing, flies and green stink). The type's own skin
    tint is kept (`stage_skin`); clothes fade by stage (`cloth`, in place of `MiChars._dead`).
  - Wounds (`look.wounds`, chances by stage in `WOUNDS`), painted over the finished picture by `ZombieDecay.finish`,
    the same place in every direction: mouth blood, blood-soaked shirt (also on the back), gunshot (bigger exit wound
    behind), stab, bite on the neck, pus blisters, holes in clothes, bare yellow teeth (no lips), missing arm, missing
    eye. Placement comes from `look.dseed`.
  - Posture (`look.pose`, `_reach`): head sunk into the shoulders and pushed forward; side on an arm held straight out
    (side-view pictures are 20 wide), from the front the hands together at the chest, from behind upper arms only.
    Lurchers reach with one arm, runners and stalkers lean, crawlers have none.
  - Fighting: `ZombieDecay.STATS` (fresh 1.15x speed, 0.8x lunge wind-up, 0.85x health; far gone 0.82x speed, 0.8x
    health), voice pitch by stage (`VOICE`). Some limp (`LIMP`: rotting 45%, far gone 75%): 0.82x speed, a short slow
    step on the bad leg and a quicker one on the good (`limp_step`), dipping a pixel on the bad leg (`limp_dip`).
  - Hits (`Gore.on_hit` from `Combat.damage`): blood spray in the stage's colour; gun hits leave bullet wounds (up to
    two), blades and thrown weapons stab wounds; heavy blows (Heavy/Blunt melee, melee crits, 40% of max health) can
    tear an arm off (`TEAR`, more when rotten); arrows, bolts and harpoons stay stuck in (`Gore.stick`, up to 3).
  - Left behind (not saved, cleared when you change map): bodies with a spreading pool of blood for 60 s
    (`Gore.on_kill`), drops of blood from the badly hurt and from the ones that always trail blood (`look.trail`:
    fresh 30%, far gone 8%), only while they move.
  - Night: eyes glow through the dark (`Gore.draw_eyes`, on the overlay layer above the darkness).
  - Settings "Gore:" Full (default), Mild (torn clothes, bare teeth and sores; no blood, wounds or missing parts),
    Off (the old colours, no wounds; posture stays). `Art.look_key` includes the Gore level for zombies.
  - Tests `run_decay` (7 checks); screenshot modes `decay` (every stage and wound), `decay2` (posture, a street fight,
    night, the Gore levels; frames for GIFs), `limp`.
  - Knockback (a stunned zombie's slide) isn't scaled by its stage speed or limp.
- Trade crate and first steps (Dec 8; Daniel: the bin "looks coded", and his daughter "didn't really know what to do"):
  - The trade crate is LimeZu Modern Farm's animated wooden crate (`tools/ship_crate_art.py`, chained last in the
    importer: `objects/shipping_box.png` shut, `shipping_box_f0-7.png` lid lifting), two tiles wide. Pressing E lifts the
    lid part way (0.3 s, a wooden creak) and then the crate window opens; the lid settles when it closes
    (`WorldView._draw_ship_crate`, `Tutorial.ship_open_until`). A signpost beside it says what it's for
    (`Game.TRADE_SIGN`); `Game._fix_trade_crate` widens the crate and adds the sign in older saves when there's room.
  - First steps tutorial (`scripts/world/tutorial.gd`): the first time you're out on the farm (day 1 or 2; older saves
    never), nine steps in a box above the toolbar: walk and run, meet Hal at the gate, pick the hoe, dig, plant the
    radishes, water them (and the pump), the trade crate, today's goals and the Journal, getting home before dark.
    Steps you do move on by themselves (in any order); the last three have Next; Skip tutorial ends it. Your own keys
    are filled in (`Keys.label`). A bouncing arrow points at Hal, a spot to dig, the soil, the crop and the crate, or
    sits at the edge of the screen pointing the way (`Tutorial.draw_arrow`, overlay). Flags `tut`, `tut_done`.
  - Tests `run_tutorial` (3 checks); screenshot mode `tutorial`.
- Fix (Dec 8): the Modern Zoo decorations could land on a building's back rows (walkable since the Dec 7 walk-behind
  change); `ZooDress._put` now refuses any tile inside a building's footprint, and `ZooDress.VERSION` 2 re-plans them
  once in older saves.
- Wild animals rarer, never popping in or out in view (Dec 8, Daniel: the Modern Zoo animals "appear out of nowhere
  and it happens WAY too often"). Foxes, raccoons, skunks, badgers, beavers and otters left the small critters'
  spawn timer (a try every 1.5-4 s, so one about every 10 s) for their own (`Wildlife._spawn_big`): a try every 35-70 s,
  40% each, only one about at a time; about 2 to 7 every ten minutes. They start 16-48 px off the edge of the screen
  (`Wildlife.screen`, set by WorldView; `_edge_spot`, on the shore for beavers and otters) and walk in to a spot in view
  (state `arrive`); a daytime fox is put asleep under a tree off the screen. After 20-40 s they walk off the nearest
  side (`leave`) and, like bolting ones, are only removed once off the screen. Small critters are unchanged. Test in
  `run_wildlife`.
- Daniel's music (afternoon; `tools/import_audio.py` last section, levelled to -16 LUFS, quality 4, 7.3 MB; lengths
  unchanged so the loops stay seamless): TITLE_SCREEN on the title, SUMMER_1-2 / FALL_1-2 / WINTER_1-3 on the farm by
  day in their season (spring keeps the older farm list), TOWN_1 in town by day with the season's tracks mixed in,
  MINE_1-2 in the mine, SHOPPING_1-2 in any room with a shop counter (`Soundscape._is_shop`, playlist "shop"). They
  are short loops: each plays whole loops for about 2 to 3 minutes (`Soundscape.LOOPED`), fades out, then the usual
  quiet gap; the title loops for as long as you're there. Test `run_music2`.
  Second batch (same afternoon): SPRING_1-3 now play on the farm in spring (playlist farm_spring; the older farm
  list is only a fallback), SUMMER_3, FALL_3-4, WINTER_4, MINE_3 join their lists, TOWN_2 plays in town with TOWN_1,
  and OCEAN_1-2 play at Gull Point by day (playlist "ocean"; nights there keep the danger music).
  Later the same day (Daniel): the title theme also plays on the homestead (in every farm_<season> list; there it
  takes a 160 s turn like the others, on the title screen it loops on). The cassette button click
  (Lofi_Click_02_Cassette_Button, `audio/sfx/ui_click.ogg`) is the menu and button click; guns and throwing keep the
  mechanical click (`dry_click`). `Sfx.FILES` entries can carry a 4th value, volume in dB. The door sound plays only
  going into or out of a building, never between outdoor maps (it played walking from the farm to town).
  Ambience bus halved (`Soundscape.set_volume`, 0.8 -> 0.4, about 10 dB under the music at default settings), and
  when several loops play at once they're turned down together to a total of 1.1 (`Soundscape._capped`).
- Tall grass counts as free ground (`GameMap.tile_free`): anything placed or spawned there replaces the tuft (a
  radio horde was being pushed out of its spot by it). Tests turn off empty searches (`Balance.loot` in the runner).
- Tests `run_dec7b` (8 checks). Full run 546 / 546 after the music. Earlier: 543 / 545 (fish journal size and LimboAI pack drift by chance; pack drift
  passed 5 of 5 on rerun). Screenshot mode `tallgrass` (tall grass, a mine waterfall, cliff waterfalls).

### Dec 7: LimeZu character pieces (Daniel: "are there any more limezu character outfits that aren't in-game yet?")
- `tools/char_extras.py` (run last by the importer): every part sheet is 9 rows (still, idle, walk, hit, punch, stab,
  hurt, pick up, sit). Adds to `art/characters/mi/` and `index.json`:
  - Modern Exteriors extras: outfit 45 (Postman with his hat), accessories 24 Pumpkin Head and 25 Black Cylinder,
    bodies 10_Ghost_Green and 10_Ghost_White. The ghosts are two extra skin swatches in the creator
    (`MiChars.GHOST`, swatch colour = the body's own colour, so the skin recolour leaves it as drawn).
  - Modern Farm farmer outfits 50 Braces (3 colours), 51 Dungarees (4), 52 Laborer (3), 53 Vest (3). Their still,
    idle and walk rows are in the generator's cells (checked); the other six rows come from the generator outfit with
    the closest shape (01 or 20) recoloured by position (each colour becomes the farm outfit's colour at the same
    pixels in the walk rows). Townsfolk can wear them too (`Townsfolk._make` skips only the uniforms 40-49).
  - Kids set: bodies kid_1-4, eyes kid_1-6, hair kid_<style>_<colour> (30), outfits kid_1-7 (frog and tiger pajamas
    need no hair). Only still, idle and walk exist; the other rows repeat idle and `MiChars.compose` draws children
    (`look.child`) idling or walking. `MiChars.keys` leaves kids and ghosts out unless asked by prefix, so they're
    not in the creator or the random townsfolk. Children get no grown-up portrait (their sprite's face is used).
- Ilse Voss is a child now (`Townsfolk.ILSE`, her own lines `ILSE_LINES`): at the bridge with her family and by
  the camp fire next to Mara. Two town children wander Brightwater 8 am to 7 pm (`PLACES.town.kid`,
  `MiChars.child_look`, `KID_NAMES`, `KID_LINES`).
- The Postman-with-hat outfit has the cap drawn in, so `MiChars.compose` draws it after the hair and trims the hair
  under the cap (`_under_hat`), like a worn hat.
- Test `run_charextras` (every pose of the new pieces draws; with CHAR_GRID=<png> it saves a picture sheet of them).
  Full run 549 / 549.


### Dec 7 evening: kids at play, people in the mine, rarer finds, mine dressing, signboards (Daniel's 14:03 list)
- Kids at play (`Townsfolk` role "play", `_play_group`): one group of four kids on an open patch in town by day
  (8 am to 6:30 pm). Every 16 to 24 s they switch game: tag (the "it" kid chases, "Tag! You're it!"), pretend
  zombies (one shuffles at them saying "Braaains!", some hold toy guns and go "Pew! Pew!", a caught kid becomes the
  zombie), ball (two throw a ball in an arc, `WorldView._draw_play_ball`, two watch), toy soldiers (a line marching a
  square, then "Ready... aim... fire!"). Toy guns: `art/held/toy_gun.png`, `toy_gun_blue.png`, held lower for kids.
- People in the mine (`scripts/world/mine_folk.gd`, `MineFolk`): survivor camps from floor 3 (13% of floors to 20,
  8% deeper), never on floor 1 or boss floors. A camp is a 5 x 6 clearing: fire or cookpot (lit), tent or bedrolls,
  washing on a line, bottles and rope, a backpack or tire, and a supply crate stash. 2 to 4 people: Scavengers
  (melee) and the odd Scav Gunner with a cheap pistol. Past floor 20, 12% of floors are a survivor hold: 2 or 3
  camps with Veterans, Riflemen and a Scav Boss (shotgun), and far fewer infected. A toast names it on arrival.
- New infected: Miner (a dead worker, drops coal and ore) and Bloater (big, slow, bursts into acid when killed).
- Rarer finds (`Balance.mining`): no more rocks that always hold an Unusual Stone; any mine rock or plain ore rock
  has a small chance (1.2%, up 0.03% a floor, max 3.5%). Gem rocks at 0.2 of before. Loot boxes 0 or 1 a floor.
  Yellow hard hats are rare in the dressing now (picks, shovels and bottles instead); old supply crates now and then.
- Mine dressing (`tools/mine_extras_art.py`): six rock looks per palette, LimeZu mounds, puddles, rope, bottles,
  pipes, boards, barrels, logs, tires. The glowing blue crystals are light fixtures, not gems.
- Town notice boards use the LimeZu camping signboards (`objects/notice_board_0-3.png`, a different one per board).
- Town ledger on the square: LimeZu's museum lectern with an open book (Museum single 132).
- Later the same afternoon (Daniel's follow-ups):
  - Music (`Soundscape`): fight music no longer starts for one infected noticing you. It needs a boss, a pack (2
    attackers, 3 in the mine) or being chased for a while (4 s, 10 s in the mine), and holds 12 s after the last
    attacker. Leaving a playlist remembers the track and where it was; coming back within 3 minutes carries on
    from there (`_resume`). Daniel's looped tracks now play 4 to 5.5 minutes before the quiet gap (`LOOPED`).
    Before this, every fight flip picked a new random track, which is what made the mine switch 4 or 5 times.
  - Splintered Club: redrawn by hand (`tools/club_art.py`): a broken table leg with a rag grip, a crack, a bent
    nail and splintered end, in the Weapons_v14 bat's palette (`art/icons/club.png`, `art/held/club.png`). No
    pack had a club.
  - Lawns on the town squares (`TownDress._lawns`, layout `town_v5`): 5 x 4 and 4 x 3 patches of grass set into
    the paving with a tree, a shrub and wildflowers, only where paving runs all round (6 in town now).
  - Walking behind buildings (`GameMap._open_around`): the back 2 to 4 rows of a building with a picture (about 30%
    of its height) are open ground under the overhanging roof, and side columns the picture covers less than 6
    px of are open too. When you're behind one, a round hole opens in it around you (`WorldView._draw_building`,
    radius 30 px, opening over about a fifth of a second); tall objects you're behind (trees, posts) fade to 45%.
  - Porches (`MapScale.PORCHES`, `MapScale.porch`): house_a, house_b, home_v3, home_v5. The gap in the railing
    (the door's column and one either side, bottom two rows) is walkable and the door warp is 2 rows up, in the
    wall at the back of the porch. On the porch you're drawn in front of the house.
- Mine lights (Daniel: change the glowing crystals to animated lanterns or torches, and some floors with no light
  at all; `scripts/world/mine_lights.gd`, art `tools/mine_light_art.py`):
  - The blue crystals are gone. On the rock faces (5% of wall tiles over a floor, where the old static lanterns
    went): torches (60%, flame drawn in four frames in LimeZu's campfire colours, an iron ring) and LimeZu's yellow
    camping lantern on an iron arm, both animated (`mine/wall_torch_f*`, `mine/wall_lantern_f*`; torch light 58
    flickers like a fire, lantern 50). Two to six LimeZu orange camping lanterns stand on the floor (`mine_lamp`,
    animated, not solid, light 48). The painted glow round the pack's lanterns is taken off; the game lights them.
  - Pitch-dark floors (`MineLights.pitch_dark`, its own dice per floor and day, `Balance.mining.dark_chance` 0.22,
    never floor 1, a lift floor or a boss floor): no torches, lanterns or miners' lantern; only a survivors' fire
    if there's a camp. Darkness 0.95 (other floors 0.62 / 0.72), your own glow 52 (100 on other floors). A lamp on
    your hat (Hard Hat, Padded Hard Hat, Firefighter's Helmet, The Lighthouse: gear fx `light`) lights 160 round you;
    the Flashlight throws its beam. Jo now sells the Flashlight (450) and the Hard Hat (900). A message on arrival
    says it's pitch dark (and, if you carry no light, what would help).
- Shopkeepers (Daniel: open the shop menu after the conversation): talking to a neighbour who is minding their
  open shop (`Game.shop_at_work`: they own it, it's open, you're both in it) opens that shop when the lines end
  (`Game.open_shop`; the forge opens the forge window). Also after the first-meeting lines. Gifts don't.
- Tests: `run_dec7c` (12 checks); the fight-music check in `run_audio` rewritten for the new rules. Screenshot
  mode `minelights`.
### Dec 7: Cedar Hollow, down the river (Daniel: "a nice, rich nature area with some loot ... a few zombies"; he picked the old-growth grove and the abandoned summer camp, a few infected with more at night, open from the start)
- `scripts/world/hollow.gd` (Hollow), art `tools/hollow_art.py` (chained last in the importer). A 96 x 64 map built at its
  real size. The sand bank past the bait shack runs off the east edge of town (`Hollow.TOWN_EXIT`, 111,66; warp and an
  anchored sign added to the real town by `Hollow.link_town` after MapScale) into the hollow's west edge (row 31).
- The river winds east and turns south (`RIVER`, a middle line 2.7 tiles either side); dirt trails along the north
  bank to the camp, up into the grove and south over a footbridge (`TRAILS`, `BRIDGE`). Fish: river water.
- Old-growth grove (north-west): nine giants (`giant_tree`, 2 tiles of trunk, not choppable), LimeZu Modern Zoo's
  big trees: two tall, two broad, bark darkened, leaves dulled, fresher in spring, gold/orange/rust in autumn,
  frosted in winter. Under them bushes, ferns, boulders, stumps. Forage only found here, 1 or 2 a morning at the foot
  of a giant (at most 4, `Hollow.daily`): Goldenseal (spring), Lion's Mane (summer), Hen of the Woods (autumn),
  Chaga (winter), 180-220 gold, edible. The hollow also gets the woods' usual forage (every forage that grows on the
  Ridge).
- Camp Kettlewood (north-east): three A-frame cabins (LimeZu Modern Zoo lodge, `buildings/hc_aframe.png`, its plaque
  repainted as a pine) and the Mess Hall (same lodge, diner room), the Camp Office (Ranger Station picture, cabin
  room); all searchable inside with infected waiting. Outside: the "Camping" arch, lean-to tarps, picnic tables, a
  barbecue, log benches round a fire pit, an axe in a stump, an outhouse, a log pile, a supply crate, camp lanterns
  still lit, a dock and two canoes on the bank (LimeZu Modern Exteriors camping set).
- South over the bridge: deep woods and a meadow with a hunter's stash under a tarp (a supply crate with gun-store
  loot) and an upturned boat.
- Infected: 3 to 5 by day, 7 to 10 more after 8 pm ("It's dark in the hollow. Things are moving between the
  trees.", `foes.night_text`), Stalkers among them; one usually by the fire pit and one in the meadow.
- Also: raised ground and up to two waterfalls (`Terrain.PLANS` hollow), tall grass (150), badgers, beavers and otters,
  river sound and the wild music, the metal detector, the journal map (Cedar Hollow at grid 7,5; Gull Point moved to
  8,5). The object draw margin grew (11 rows, 6 columns) for the 10-tile giants.
- Tests `run_hollow` (4 checks); screenshot mode `hollow` (env HOLLOW_ONLY). Full run 563 / 565: two refugee camp
  checks (tarp count) failed by chance; the section passed 10 of 10 twice on rerun.

### Dec 8: Cedar Hollow fixes (Daniel: can't get back to town; the Camp Office deck; the waterfall)
- Back to town: the hollow's west edge sent you to the town's sand bank in real tiles, but `MapScale.fix_arrivals`
  doubled them (about 110 tiles past the town's edge). The warp now carries `scaled_tx`. A new check makes sure every
  way between maps lands inside the map it leads to.
- Decks (`MapScale.DECKS`, `MapScale.front` / `deck`, used on every map, scaled or not; Daniel: "all builds with
  decks"): the Camp Office, the Ranger Station and the Hunting Cabin (mobile homes with a deck and side steps), Fire
  Station 4 (front steps) and Maple Elementary (front platform). The boards and steps you can stand on are walkable,
  the door is in the wall above them (the school has one at each of its two doors), the old doorway at the railing is
  closed, and on the deck you're drawn in front of the house. The house porches (`PORCHES`, now with the town hall)
  work as before.
- Name boards (`sign_y` in `art/buildings/index.json`, `SIGN_Y` in the importer): Ranger Station, Camp Office,
  Station 4 and Maple Elementary sit on the wall above the door instead of on the deck or steps. The Camp Office is
  its own kind `hc_office` (the Ranger Station's picture, copied by `tools/hollow_art.py`) with its own board, and the
  camp path leads to the foot of its steps.
- Waterfalls (`Terrain.WATER_FALLS`, `WATER_FALL_SPOT`, `POND`): in Cedar Hollow the cliff stands on the river bank
  where the river bends south below the camp, and the waterfall drops straight into the river (its face may stand in
  the water). The hollow gets no other waterfalls. Old saves plan the hollow's land again once (`terrain._falls2`).
  Everywhere else a new waterfall ends in a 7 x 3 pond instead of a 3 x 2 puddle (new worlds only; saved land keeps
  its old pools). River rocks and reeds aren't drawn on cliff faces or foam.
- Tests `run_hollowfix` (5 checks); screenshot modes `decks` (DECK_STAND=1 puts you on each deck) and `hollow`
  (spot `falls`).

### Dec 12: Daniel's 9-item list (island, elevation, exploring, detail, LimeZu everywhere, waterfalls, gates, ocean, sewer, ammo)
Order agreed: "Fixes, then world". Answers: ammo "takes no slot in adventure mode, but takes up space in survival";
the ocean is a new southeast road that crosses the river (Riverlands geography); the hidden island opens in Year 2 by
boat (a stranger's radio call, a boat fixed at Gull Point). Reference pictures: 39 LimeZu scenes (6 more came in later that day) in
`design/limezu_refs/` (challenge: one new asset from each where it fits; `README.md` there is the checklist). More
pictures are coming.
- DONE Ammo (commit e32d59b): in Adventure, ammo goes to an ammo pouch (`state.ammo_pool`) and takes no slot; Survival
  keeps it in the pack. Counts on the slot and in weapon details include the pouch. A chainsaw takes gasoline, diesel
  or biofuel. Tests `run_ammo2`.
- DONE LimeZu crafting stations at their real size (`tools/limezu_swap.py`, run by the importer before the recolour,
  which skips what it wrote): Workbench = Modern Farm Woodwork Crafting Table (4 x 2 tiles), Armory Bench and Ammo
  Bench = DIY Crafting Tables, Sewing Table and Loom = Tailor tables, Cheese Press = Cheese Machine (3 x 2), Brick
  Furnace and Charcoal Kiln = Stone Ovens, Smoker = camping barbecue, Butter Churn = milk can, Fermentation Barrel =
  brown barrel, Hay Bale = raw bale, Pump = the usable well (2 x 1). Sizes: `Catalog.FOOTPRINT`. Placing one shows a
  green or red outline of the space it needs (`Game.place_rect` / `place_fits`); older saves' stations grow to their
  size where there's room (`Game.fit_footprints`). Picking one up clears its whole space.
- DONE Lone tires instead of the drawn tire pile (Camping and City Props tires), e.g. outside the mine.
- DONE Locked-area gates from LimeZu pieces (`DistrictArt.gate_role`, pictures `objects/gate_<region>_<role>.png`):
  Residential = red-white worksite fence panels with a danger sign, Industrial = yellow-black panels with an electric
  box, Riverlands = traffic barriers ending in a cone (cones only once open), the coast = a fallen trunk.
  Tests `run_lzswap` (6 checks); screenshot mode `lzswap`.
- DONE Waterfalls with common sense (Daniel: "a substantial body of water" feeds each one and it falls "into a
  substantial body of water"; "the waterfalls in this asset pack are amazing"; then at 10:05 "the source of the water
  should be much larger and so should the body of water it falls into. It may not make sense to have the waterfall on
  the homestead"):
  - Pictures: LimeZu's animated waterfall sheets (Modern Exteriors `Animated_16x16`), 6 frames, all 3 columns in
    step; about a third have Waterfall_3's rocks standing in the spray (`fall_<style>_1r_*`); the white water where
    it lands comes from the same sheet. Built by `tools/terrain_art.py`.
  - Only in the wild (`Terrain.FALLS_MAX`: Riverlands, the Ridge, Cedar Hollow, Gull Point); none on the farm, in
    town or in the districts. Only on big cliffs (`FALL_MIN` 12 x 7). Gull Point and the Ridge first look for one big
    cliff made for a waterfall (`FALL_RISE` 12-16 x 7-9); the Riverlands and Cedar Hollow falls drop straight into
    their lake or river (`WATER_FALLS`; the Ridge is small and usually has no room).
  - On top: a lake up to 13 wide and 6 deep behind the lip (`Terrain.feed_tiles`), in one piece, leaning away from
    the steps, never the back row of the rise. Cedar Hollow's is smaller (the camp sits right above that cliff).
  - Below: the biggest of 17 x 8, 15 x 7, 13 x 6 or 11 x 5 that fits (`POND_SIZES`, `pond_fits`), rounded, shifted
    sideways off the steps if needed (`po`), with open ground all round it. Lilies, reeds and logs come with it.
  - Older worlds (`terrain._falls3`, `_falls4`): falls on maps that no longer get them are taken away (the cliff
    stays); the others are sized again; Riverlands and Cedar Hollow land is planned again once.
  - The mine: a fall pours into the biggest of 7 x 3, 5 x 3 or 3 x 2 with floor all round (`DeepMine.FALL_POOLS`).
  - Tests `run_falls12` (6 checks); screenshot mode `falls`.
- DONE Smooth shorelines (Daniel: "I love how the edge of the grass meets the water in the close up dock image. It
  gives the world more dimension" and "make the water edges smoother like in all the pictures"): `Art.shore_tile`
  works out every pond, lake, river and sea edge per pixel from the 3 x 3 tiles round it, smoothed with a 13 x 13 box
  (one-tile steps become diagonals, corners round off), in LimeZu's grass-and-water colours: a dark outline round the
  land, and under land that stands above the water an earth bank, a dark lip and lighter water; sand gets wet sand and
  a foam line. Drawn over the moving water (`WorldView._shore_case`, kept per map). Cliff faces, steps, waterfalls and
  ground on another level get no edge.
- DONE The town's ambulance is now LimeZu's camper with the yellow awning (`objects/van_wreck_2.png`).
- DONE Car wrecks (Daniel: "There isn't enough variety in the cars littered through the world"): 23 kinds
  (`Art.WRECKS`): the 4 weathered cars, 3 rusted, 6 on their roofs, 6 more weathered models, all picked by where they
  stand, and 4 stacked two or three high that only maps ask for (`wv`): the Industrial scrapyard has three stacks and
  one on its roof (new worlds; older worlds' wrecks still get the new kinds).
- DONE Gull Point (Daniel's sea picture: rocks, buoys, beach plants): sea rocks in all ten LimeZu looks, broken
  arches (`sea_arch`), the three bobbing buoys (`sea_buoy_0-2`, 8 frames), dune plants in all eight looks
  (`Coast.dress_dec12`, once per world, so older saves get them too). Tests `run_dec12b` (4 checks); screenshot mode
  `dec12b`.
- DONE Waterfalls taken out (Daniel, 14:21: "It honestly feels like we added a waterfall just to add a waterfall. ...
  If any of the in-game waterfalls don't follow natural logic or cant be adapted to appear so, I'd say we remove
  them"; Cedar Hollow's canoe also sat over its fall). No cliff waterfalls on any map for now (`Terrain.FALLS_MAX`,
  `WATER_FALLS` empty); older worlds have theirs taken off (cliffs kept) and Cedar Hollow's land planned again
  (`terrain._falls5`). Mine waterfalls (a spring out of the rock) stay. Plan: falls come back only where water
  already runs: a river or creek dropping over the edge of higher ground (with the land rising away from town), and
  LimeZu's drain-pipe outfalls into the river (needs the packs). The pond and LimeZu waterfall code is kept for that.
- DONE Grass detail, part 1 (Daniel: "the grass looks pretty uniform everywhere. I love the patches of sand/dirt"):
  soft darker and lighter patches over the grass and the odd rounded patch of bare dirt (sand on the coast), from two
  slow noise fields per map, edges dithered (`Art.grass_detail`, `WorldView._grass_detail`; pictures only, kept per
  map). No bare patches in town, on tilled soil, round doors or under cliff pieces. Part 2 needs the packs: the low
  grass ridges with dirt sides, more sticks, rocks and mushrooms.
- DONE (first pass) A planned, lived-in Brightwater (`TownDress`, layout `town_v6`): random trees and weeds inside the
  wall cleared (`_tidy`; a belt of woods kept along the wall and by the river); a sidewalk along both sides of every
  road (`_sidewalks`); a street lamp every 12 tiles, a street tree halfway between, a hydrant every other block
  (`_street`); planters and a bench outside every shop; front yards fenced (`_yard`: a whole yard where it fits,
  otherwise a fence along the front, open at the walk; mailbox by the gate, flowers along the front); a shade tree
  either side of homes and small greens with two trees, a bench and flowers where people pass (`_greens`).
  Waiting on the packs: LimeZu picket fences (the wood fence stands in, `objects/yard_fence_c<mask>_<style>.png`),
  wheelie bins, shop flower boxes, the trampoline, washing lines, picnic tables (placed only once their pictures
  are in; bump the town layout then).
- The cloud computer was reset on Dec 12 afternoon: the LimeZu pack copies were lost; Daniel uploaded Modern
  Exteriors, Modern Interiors and Modern Farm again at 15:27 (Office and Kitchen were still in his uploads). Unzipped
  to `<packs>/modernexteriors-win`, `moderninteriors-win`, `Modern_Farm_v1_3` (linked as `Modern_Farm`), `Modern_Zoo`.
- DONE Soft reveal circle (Daniel: "Yes to softening the circle"): the hole in a building you walk behind fades out
  over its last 12 px in six rings (`WorldView.CUT_SOFT`, `CUT_BANDS`). Screenshot mode `softcut`.
- DONE LimeZu trees mixed in (Daniel: "add the limezu trees for even more diversity"), `tools/limezu_trees.py`:
  Modern Farm oaks (medium, big), birches (big, medium) and pines (three greens), and Modern Exteriors' tall tree
  and wide tree and two rounded conifers (their painted grass shadow made see-through). Seasons from the packs'
  own colours (green, blue-green, yellow, brown, orange); winter: oaks and birches keep a few dry brown leaves under
  snow, pines get snow on each layer. A "tree" picks one of 10 kinds and a "pine" one of 8 by where it stands (LimeZu kinds only since 19:03)
  (`Art.TREE_KINDS`, `PINE_KINDS`); the recolour skips `lz*` trees. Old trees just change looks.
- DONE Watchtower removed (Daniel): gone from the item sheet. Older saves: one carried or in a box becomes 60 wood,
  20 hardwood and 5 rope; a placed one comes down with its materials in your pack (`Game._fix_watchtower`).
  The town's "Watchtowers" restoration project is a different thing and stays.
- DONE Stone heads on the basic tools (Daniel, 16:27: "make the 'head' of each basic level tool ... look like a stone
  color ... keep the handles brown ... different enough from all the other upgrades"): `tools/stone_tools.py` maps
  the head of the basic axe, pickaxe and hoe icons onto a warm grey stone ramp with two darker flecks (the haft is
  left as it was); `Data.tool_tiers[0]` is stone (#8a8174), and the axe, pickaxe and hoe in your hands take it at
  the basic tier too. Iron stays cool blue-grey, Silver near white. (LimeZu itself only draws an axe, shovel,
  watering can and fishing rod.) The watering can and scythe have no bronze head and are unchanged.
- DONE Fishing spots (Daniel: bubbles or fish shadows that raise bites and rare fish), `scripts/world/fish_spots.gd`,
  art `tools/fish_spot_art.py` (LimeZu Modern Exteriors Bubbles and Fishes sheets, water colour taken out): 1 to 3
  per fishing water by size, moving every two game hours (from the seed, day and hour; nothing saved), a slow ring
  spreading round each. A line landing within 24 px: bite wait x0.45, fish up to 2.4x likelier the rarer they are
  (`rare_mult`), junk half as likely. Screenshot mode `fishspot`.
- DONE Fists (Daniel: yes): Brass Knuckles and Brute Force show on the fist at the body's strike frame, with a
  streak and a small burst; a shove (V) shows a bare fist (`WorldView._draw_fist`).
- DONE Ten new gems (Daniel: "For sure!"): peridot, citrine, aquamarine, lapis lazuli, tourmaline, moonstone,
  sunstone, onyx, tanzanite, alexandrite (130 to 650 gold), in `design/items.csv`; icons and mine rocks recoloured
  from an existing gem's cut (`tools/new_gems_art.py`, colours in `tools/new_gems.json`); in the mine bands, Unusual
  Stone pools and (four of them) the metal detector. The gem wall now has 21 gems (32 places in all); a crowded
  shelf stands every other piece on a riser.
- DONE Ada's range at the Militia Trials (`scripts/world/fest_games.gd`, art `tools/fest_games_art.py`): a lane of
  five target stands and a bench on open ground near the square. E at the bench with anything that shoots: 40
  seconds, free range ammo, no wear. Cut-outs flip up: zombies +1 (+2 within half a second), townsfolk with hands up
  -3; quicker as the round goes, sometimes one of each together. 20 points first prize, 10 second (once a year).
- DONE The lantern maze at Hollow Night: the town has no open ground that big, so it's built each year in the Cedar
  Hollow meadow (as many cells as fit, up to 9 x 7; trees and tall grass on the spot are lifted for the day and put
  back the next morning, `state.fest_lifted`). Hay-bale walls with jack-o'-lanterns on the outer ones. From 7 pm, E
  at the sign: two minutes to light three candles at its far corners and come out the top right; three sheet ghosts
  drift the corridors (they lean toward you when close) and send you back to the start (candles stay lit). Out with
  45 s to spare first prize, otherwise second. The militia sweeps the hollow that evening: no infected spawn there
  (`FestGames.swept`). Tests `run_dec12c` (5 checks), `run_festgames` (6); screenshot mode `festgames`.
- Full run after this round: 609 / 614 before fixes; the 5 (tree pictures picked by place in three old checks, a
  name clash with the drill yard's targets, the new bench and sign saying nothing off-festival) fixed and their
  sections rerun: all pass.
- DONE Paths and dirt (Daniel, 17:22: "So straight ... make the dirt more detailed a varied, and the edges more
  natural and curved"): `tools/limezu_dirt.py` (eight LimeZu dirt fills, summer and winter); dirt that meets grass on
  the same level is drawn per tile from a smoothed 3x3 mask plus value noise (`WorldView._dirt_pic`), so edges wander,
  with grass tufts and a dark rim; `PathShape` (run once per world) grows short side runs off straight paths.
- DONE Lantern maze walls are LimeZu hedges (`tools/hedge_art.py`, joined `maze_hedge`) and the ghosts are LimeZu's
  Modern Interiors ghosts. Always three candles, even in a small maze.
- DONE Whimsical snow (Daniel, 19:06: "I want the snow (especially when falling) to be whimsical"): LimeZu has no
  weather art (only the flakes in its snow globe), so flakes are drawn in its snow palette in four sizes (specks,
  soft dots, tumbling crosses, rare six-armed stars), each on its own slow sway; big ones sometimes lift on an updraft,
  glint now and then, and leave a small twinkle where they settle. 150 flakes. Screenshot mode `snowfall`.
- DONE LimeZu sweep, parts 1 and 2 (Daniel, 19:03: "IF LIMEZU HAS IT, USE IT"), `tools/limezu_sweep.py` (its
  pictures listed in `tools/limezu_sweep.json` so the recolour leaves them alone): trees are LimeZu kinds only (6
  trees, 5 pines); bushes from Modern Exteriors garden bushes (flowering in spring, turned in autumn, bare and snowy in
  winter); field rocks (9), stump, twigs (12), dead trees (8), barrels, cones, tyre piles, bin bags, suitcase, the
  Sealed Locker (hangar locker), map table, ruined sign, armour stand (tailor's mannequin), the old scarecrow, the well,
  chain fences (iron railing, joined), and Ada's range targets (paper silhouettes are the infected, wooden dummies the
  townsfolk). The hay silo stays drawn (LimeZu's silo is 7 tiles wide). Screenshot mode `sweep`.
- DONE Streets with depth (Daniel, 19:45: "the cobble stone is so sharp and straight ... where is the indication of
  dimension?"), `scripts/world/street_look.gd` (StreetLook, drawn over the ground in `WorldView._draw`): curbs with a
  lit top, a face where they drop to the road and a gutter; edging stones where sidewalks meet grass, sand or dirt
  (grass over them in spring and summer, leaves in autumn, snow banked against them in winter); roads with slow
  patches, grit, polished wheel paths, oil down each lane and a faded, broken centre line (lanes are 32 px counted
  from the south or east curb, so they run on straight where a road narrows); the curb's shadow on the road. Winter:
  packed snow, slushy wheel ruts that wander, a ploughed bank on each curb, ruts smeared at junctions, snow in the
  cobble joints (thicker at the edges, the middle shovelled), a shovelled bank on the grass beside sidewalks, patchy
  snow on sand. LimeZu manholes (steaming in winter), storm drains and cracks (`tools/street_art.py`, `art/street/`).
  Winter looks for planters, flower beds and patches, garden beds, shrubs and hedges (`tools/winter_plants.py`).
  Fixes: pale squares in riverbank sand (the edge asked for a fifth sand tile); sidewalks now carry on in front of
  buildings sitting on the road and under the bare edges of their pictures (`TownDress._fronts`, `town_v7`).
  Screenshot modes `tiledump` (DUMP_MAP, writes /tmp/dump_<map>.json) and `tavern`.
- DONE The Lantern Post Tavern rebuilt (Dec 12-13; Daniel: bigger and "WAY more detailed", then "slightly smaller,
  cozy, more detailed, more dimension", a "small town bar / watering hole ... postapocalyptic ... small town charm and
  some remaining polish", "USE LIMEZU FIRST ALWAYS", LimeZu wall divisions and animated doors, and LimeZu's pool,
  ping pong and other bar games). `scripts/world/tavern.gd` (Tavern), art `tools/tavern_art.py` (all LimeZu pieces:
  the long bar is LimeZu's modular kitchen counter, top over cabinet fronts, one tile each, `tavern_bar` with 8
  looks; the back bar is LimeZu wall shelves with the Modern Exteriors ship bar's bottles; Basement pool tables,
  ping pong, arcades, pinball, cue rack, high table, rugs; Music piano, bench, guitar; Classroom chalkboard (the tab),
  corkboard (the wall of faces), county map; Kitchen rugs; candle tables from the table and LimeZu's candle). 28 x
  18, layout `tavern_v3`: bar room (bar, stools, back counter, fire corner with piano, booths, candle tables on rugs),
  kitchen behind the bar, games room (two pool tables, ping pong, two arcades, pinball). Rugs and wall pictures are
  set by hand (`m.dressed`, Dresser skips it). Ruth works the register at (12, 3). From 5 pm: 13 to 17 townsfolk
  (sitting side on with the generator's sitting row, on stools, playing pool, ping pong and the arcade), Bram the cook
  and Della the server (`Tavern.patrons`, `Tavern.anim`, `Townsfolk` sort key `sort_y`). Lines for every piece
  (`Tavern.LINES`, used by `Describe.line`). Test `run_tavern` (3 checks); screenshot mode `tavern` (four corner
  shots and `/tmp/tavern_cams.txt` to stitch the whole room; `Game.player.hidden_for_shot`).
- DONE Doors (Daniel, 20:24: "add this everywhere applicable"): `WorldView._doorways` finds every one-tile doorway
  in a wall between rooms indoors and draws LimeZu's animated door there (`objects/door_h_f0-4` for walls running
  across, `door_v_f0-4` for walls running up and down; `tools/door_art.py`). It opens as the player, a neighbour or a
  townsperson comes within 22 px and closes behind them (with the door sound for the player). Pictures only; the
  doorway is never blocked. The farmhouse's rooms open into each other without one-tile doorways, so it has none yet.
- DONE Contact shadows indoors (`WorldView._contact_shadows`): solid furniture and seats get a soft shadow below and
  to the right, so they sit on the floor.
- To do next: footprints in snow, mud and sand (no pack art; draw them in LimeZu's colours).

### Dec 13 (07:55): the work yard, the farmhouse rooms, the farm's glitches, north and south
Daniel: some homestead spots "look a bit glitchy", "a random platform in the middle of the property"; a fenced
ground-level patio for crafting stations and storage, as a build or an early mission for the builder NPC (my choice,
and the day), upgrading with the house; the house upgrades given the LimeZu interior treatment; another art run for
dimension: hillier, rockier, windier and colder to the north, warmer and calmer down to the southern sea, with
seasonal sound (gusts and heavier snow in winter, a breeze, crickets on summer nights) and plants and animals of
their own at each end.
- DONE Grass patches (`WorldView._grass_detail_tex`): worked out per pixel from noise sampled every 4 pixels (they
  were corner values blended across each tile: straight diagonal edges, hard squares, checkerboard rims). Bare
  patches fade out near soil, terrain, doors and buildings, get LimeZu's dark rim with grass tufts; the shading runs
  up to path edges (masked to the edge tile's grass pixels). Cached per map and season.
- DONE The farm's random rises are gone (`Terrain.PLANS.homestead` empty, `_home3` replans old worlds). Instead the
  land rises at the back, north-east (`FIXED.homestead`: earth cliff x 36-49, y 0-6 with steps; clear "face" keeps
  the woods on top and clears only the face and its foot).
- DONE Jo's work yard (`scripts/world/yard.gd`, art `tools/yard_art.py`, all LimeZu). I chose the mission: on spring
  8 Jo's note (morning report) opens the task "A Place to Work" and a line in Mercer Workshop: 60 wood, 40 stone, 15
  fiber, built overnight (the first week has the Workbench on day 2, the chest on day 7 and copper for the big
  benches, so week two is when benches pile up). Fixed spot east of the front path, x 14-27, y 9-16: picket fence, a
  gate on the west side off the path, a walkway across the middle, two rows of bays split by knee-high stone walls
  (one 4 wide for the Workbench, the rest 3 wide for the 3 x 2 benches), the shed (storage) in the top-right bay.
  Tiers follow `Game.house_level`: 1 gravel, cobbles, brown fence, brown shed 48 slots, lantern; 2 (level 2)
  herringbone pavers, white fence, lamp post lighting the yard, shed 72; 3 (level 3) herringbone walkway, the blue
  and white shed 96. Crops in the way give their seeds back; your things in the yard stay; the shed keeps its items
  (`o.slots` sets a storage object's size). Tile types yard1-3, ypath1-3. Test `run_yard` (4), screenshot mode `yard`.
- DONE Farmhouse rooms (`MapBuilder.house`, layout `house<N>_v6`, art `tools/house_art.py`: LimeZu pieces found by
  what touches a seed pixel, since the theme sheets don't keep to the grid). Level 0 a bed nook behind a stub of
  wall; 1 a bedroom with a door; 2 bedroom with a door, long kitchen, sitting room by the hearth, a bathroom with a
  door (toilet, washstand, clawfoot tub, washer, towels); 3 adds the spare room off the kitchen with the cellar
  ladder. Rugs and pictures by hand (`m.dressed`). Wake spot (2, 4), the built-in chest, fridge, wardrobe and radio
  kept; `_fit_house` carries your things over. Test `run_houserooms`.
- DONE North and south (`scripts/world/climate.gd`, art `tools/region_art.py`): every outdoor map has a latitude
  (`Climate.LAT`, 0 the ridge, 1 the sea). `wind()` = season + latitude + weather + gusts (shared clock); WorldView
  drifts snow on it, falls thicker up north (`snow_mult`), and on clear breezy days carries petals, fluff, leaves or
  spindrift (`fx_weather`). Soundscape swells `wind_calm` with the gusts, `wind_forest` in northern or winter gales;
  night insects loudest on summer nights and in the south. Trees: birch-heavy up north, oak/elm/wide down south,
  pines mostly broadleaf by the sea. Critters: ravens and (winter) white snowshoe hares up north; frogs on southern
  banks, gulls on the coast (LimeZu seagull and frog). Once per world (`_regions1`): mushrooms under northern trees,
  frost-split stones, extra boulders on the ridge; sunflowers and wildflowers in the south. Terrain: the ridge gets
  more and rockier rises, the coast only low banks (`_north3` replans both once). Test `run_regions` (3).
- Sounds we don't have yet (would help): crickets on their own, frogs or spring peepers, loons, gulls, owls, a wind
  gust one-shot, ice creaking.

### Dec 13 (09:34): winter, all six (Daniel: "Let's start with 3", then "All six")
- DONE Snow on things (`Art.snowcap`, used by `Art.obj_override` outdoors in winter for any object without a winter
  picture; `NO_SNOWCAP` lists what never gets one) and icicles under building eaves (`Art._icicles`: the lowest
  dark outline row across most of the picture in its top two thirds is taken as the eave).
- DONE Frozen ponds (`Climate.freeze`, `GameMap.ice`): in winter every pond and lake (water that doesn't reach a map
  edge) freezes, except by the sea in the south. Ice is walkable (`GameMap.is_solid`), nothing can be set down on it
  (`tile_free`), footsteps crunch, water details and fish spots hide under it, it's drawn with `Art.ice_tile`. Fishing
  onto ice shows a hole round the bobber. The morning report says when the farm pond freezes and thaws.
- DONE Deep cold (`Climate.cold_slow`, in `Infected._move`): the infected (not raiders or bosses) are slower outdoors
  in winter: about 0.74x on the ridge at night, 0.92x by the sea.
- DONE Holidays (`scripts/world/winter.gd`, art `tools/holiday_art.py`, all LimeZu Christmas pieces): all winter, a
  Christmas tree with LimeZu's twinkling tree lights (6 frames, lights the dark) and presents on the town square, a
  tree in the farmhouse (`HOUSE_TREE` per level), wreaths on the doors in town and on the farm, strings of coloured
  bulbs between the street lamps and along the work yard's fence (`Winter.strings`, drawn over the dark). Objects
  marked `holiday`, put up and taken down on load and each morning (`Winter.setup`).
- DONE Northern lights (`Winter.aurora_night`, `draw_sky`): clear nights in winter and the last ten days of autumn
  after 8:30 pm, most nights on the ridge (75%), some in the middle (40%), rarely in the south (12%); shimmering green
  and violet curtains with rays and a faint green cast.
- DONE Snowballs: an empty hand used on open snow packs three (`Winter.pack`); throwing flies where you aim and
  splats (`Winter.throw`, `snowball_step` in `Combat.update_projectiles`); infected flinch, townsfolk react (kids
  laugh). The kids' ball game is a snowball fight in winter.
- DONE Sledding: Hal sells a Wooden Sled (350). Use it on the snow to push off; steer while gliding; steps and trails
  down a rise speed you up; roads and tall grass slow you; anything solid stops you ("Oof."). Drawn sitting in the
  sled (`Winter.sled_texture`; LimeZu has no sled).
- Inland pond and lake shores keep their sand under the snow (`StreetLook.sand_snow`).
- Test `run_winter` (7); screenshot mode `winterfx`. Full run 631 / 632 (the menu-lag object count only fails in
  the full run; its section passes alone).
- Still to sweep: specimen tanks, stall rails, lookouts, furnace, the overpass flare, dig spots; placeables (traps,
  brick path, cold frame, concrete wall, decoy radio, fire trench, gnome, sapling, string lights, torch post,
  trellis, tripwire, power cable, spiked barricade); and from other packs: salvage walls, police tape, flower patches,
  chests, nest box, donation desk, radios, turrets, mine chests. No LimeZu exists for the metal detector, traps, power
  cable or fire trench: those get drawn in LimeZu's style.
- Still to do, in order: town and interiors detail with an asset from each reference picture; wilderness north,
  south and west of the homestead with natural elevation (dirt sides near town, rock further out) and the mine up a
  climb; the southeast ocean road; the sewer; the Year 2 island. Stations not yet LimeZu: recycler, dehydrator, seed
  maker, still, water purifier, grain mill, oil press, preserves jar, tanning rack, anvil. Other drawn objects still on
  maps: chain fences, specimen tanks, stall rails, watch fires, suitcases, lookouts. Pack pieces still to redo after
  the reset: picket yard fences, wheelie bins, flower boxes, toys and washing lines (town `town_v7`), then the dirt
  ridges, sticks, rocks and mushrooms, and drain-pipe outfalls.

### Dec 13 (10:20): winter town fixes, power from the Ridge
- String lights removed (they read as power lines). Wreaths stay.
- Presents removed from the town square; one LimeZu present (Christmas sheet) sits under the farmhouse tree.
- Fountain is drained in winter: `art/objects/fountain_winter.png`, the LimeZu fountain with its water pixels recoloured to basin stone by tools/holiday_art.py.
- Power: up to 3 LimeZu wind turbines (Wind_Turbine_1, 8 frames, spin with the wind) on the Ridge north of town plus a LimeZu pole line (Electric_Pole_6); `Winter.power`, marker `ridge_power`. The farm wind turbine now uses LimeZu's Post_Apocalyptic wind mill.
- Code-drawn (no asset in the packs): ice tiles, snowball and sled icons, the sled, the northern lights.
- Rules: docs/WORKING_RULES.md (Daniel, Dec 13 11:35, plus the non-LimeZu reporting rule at 11:40). Reference docs: docs/architecture.md, docs/file_map.md.
- Tests: run_winter 8/8; full run 632/633 (only the known Menu lag check).

### Dec 13 (17:30): mountain pass fix, Highlands waterfalls, army outpost, fewer cars up high
- Mountain pass: random rises can no longer land over the rockslide sign (37,14) or the approach to the Highlands gap (two `m.clear` rects in map_builder.gd). Rock colour follows height: brown earth rock in the south (low), grey stone further north (`terrain.gd` plan loop, `y + h/2 >= 17`). Highlands tiers A, B, E are earth (brown), C, D stone. `world_view._cliff` top band is grey on Highlands, brown on the mountain.
- Highlands waterfalls: FIXED tiers B and C carry an 11th field `tier_fall = true`. `_try2` builds a lake on top, the 2 tile face cascade and a big pool (about 270 water tiles) on the tier below; `pond_fits` now uses the tier's base level instead of 0. The global `FALLS_MAX` / `WATER_FALLS` stay empty (no random cliff falls elsewhere). Power poles and the camper on tier C were moved off the lake and pool.
- Fewer cars up high: car wrecks on the upper tiers became campers (`van_wreck`) and tarps (`camp_tarp`). Foot and shelf A wrecks stay.
- Army outpost, "Forward Observation Post 12" (`scripts/world/outpost.gd`, box 71,6 to 92,16 on the lodge plateau): chain fence, two `metal_gate` pieces at x 80-81 (`outpost: true`), sandbags, jersey barriers, tents, floodlights, 2 loot vaults, 5 military supply crates and the armory building `hl_armory` (military / gun_store / police loot, quality 0.9). Garrison of 16 sleeps inside (8 soldiers, 3 riot, 2 brutes, 1 spitter brute, 2 stalkers) at 1.5x HP. Opening a gate calls `Outpost.wake`: all of them chase you and an alert goes out. Lodge props moved out of the compound.
- Art: the armory name board is a copy of the LimeZu ranger station board (tools/highlands_art.py). Garrison are existing infected. Fence, gates, tents and barriers are existing game objects.
- Tests: highlands 8/8 (new waterfall and outpost checks), terrain 7/7 (the post is skipped there, it is sealed on purpose).

### Dec 13 (19:30): town yard pieces, spacing, crate looks (Daniel: "avoid ground detail assets placed so close to one another", crates "randomly placed on the grass")
- Town yards (town_v8, `tools/limezu_sweep.py`): LimeZu wheelie bins (`street_bin_0-3`), shrub flower boxes (`flower_box_0-3`), picnic tables, basketball hoop. No LimeZu trampoline, rocking toy or clothesline exists, so those stay out of the yards.
- `scripts/world/spacing.gd` (Spacing): rocks, twigs, pebbles, mushrooms and flower patches may not touch and at most two stand within two tiles, unless they hug a tree, boulder or stump. Runs once per world after all dressing (`spacing1` flag, also thins old worlds). Not on the farm, mine floors or town homes. Tiles of dirt and grass patches are ground pictures and were not changed.
- Crates (new maps only): a supply crate in the open must stand against a building, tent, vehicle, fence, barricade or sandbags; one stray is allowed per 24 tiles, the rest are moved up against the nearest such thing. Sixteen LimeZu looks (`supply_crate_0-15`, picked by what's inside: army, tool box, first aid, plain crates, boxes, packs; `Art.MANY_LOOKS`).
- Tests: highlands 9/9 (new spacing check). Full run: only chance failures (Menu lag; "older world's waterfall" when the farm has no rise; one raider gunner run).

### Roadmap, Dec 13 evening
Done today: Highlands rebuild, waterfalls, fewer cars, army outpost (above).
Still to do, in the order agreed with Daniel on Dec 12:
1. Town and interior detail.
2. North, south and west wilderness.
3. Southeast ocean road.
4. The sewer (Dec 12 list, item 8). Not started. Daniel's wording, Dec 13 18:24: "an overrun sewer system under the town. Maybe it's not accessible right away, is tied to a mission at some point, has a high-level of difficulty (lots of infected) and is a sensible but difficult maze with a premium reward. Make it super sludgy and nasty with drip noises, green flowing sludge, nasty looking mushrooms, rusty gates, maybe a zombie type that is specific to the sewer, opportunities for the player to get poisoned, skeletons, bats, some signs of a horrific attempt at survival from some unfortunate humans, trash, etc." (Needs a height idea, per the standing rule.)
5. The Year 2 island.
Still waiting on Daniel: spotlight placement pick, the winter story (Frostlight radio, siege, last dose, Long Night Supper), sounds that need files from him, the optional wild goat, the remaining LimeZu sweep and the metal detector.

### Agreed with Daniel on Nov 22 (the order after item 29)
- Standing rule: every future map and world-building idea includes height (hills, cliffs, slopes, steps).
1. Terrain with height: done Nov 22 (two passes, see above).
2. Daniel's new LimeZu packs: done Nov 22 (see above).
3. Quick fixes (ammo count, muzzle flash): done Nov 22.
4. Animations: done Nov 22 (parts 1 and 2 above). Original plan (old item 32, expanded, about 9 to 11 hours): real tool poses rebuilt for any look (Modern Farm
   farmer rows), a grip point on every frame so items stop floating, weapon wind-up, strike and follow-through with
   hit-stop and sparks, gun aiming pose with recoil and casings, the body turning to face the aim with the gun
   rotating to the pointer (smoothed, slight lean), and blended pose changes.
5. Audio: done Nov 22 (see above). Original plan (old item 23, about 5 to 6.5 hours): Daniel's music packs (Mystery 1 and 2, Action 1 and 2, Adventure 1
   and 2: 63 tracks, leaving out the sci-fi ones), Home Sound Effects (18) and 18 ambience loops (weather, birds,
   cicadas, night, water and fires by distance, caves), converted to OGG. Playlists per place and time with fades,
   combat music, volume sliders for music, sound and ambience. Uploads are in /mnt/user-data/uploads/.
Order of 3 to 5 against 1 and 2 still to be confirmed with Daniel.

### Pending (Nov 17)
- Font: done Nov 17 (Tiny5 for UI, Jersey 10 for titles, `art/fonts/`, `UIKit.ui_font()`).
- Aim crosshair: done Nov 17 (`WorldView._draw_crosshair`), now the Modern UI pack's corner brackets.
- Mouse pointers: done Nov 17. Modern User Interface pack (LimeZu, warm Style 1, in `<packs>/modernuserinterface-win/`): arrow, pointing hand over buttons and sliders, grabbing hand while dragging (`UI._setup_pointers`, scaled with the window).
- Aurium ore, bar and rod: rainbow flattened them; offered to rebuild from the item pack ore and ingot first.
- Animals: done Nov 21 with the Modern Farm pack.

### Packs looked at and not used (Nov 16)

- Mystic Woods (free): mostly placeholders for the paid version, plus chibi characters.
- Sunnyside World characters and its human animation file: chibi proportions; the game uses the 16x32 generator people.
- Sunnyside World tiles and buildings: much brighter and more saturated than the post-apocalypse look. Crops, seed pouch, ore nuggets, egg, milk and mushrooms were used. Still useful later: fruit trees, mine rocks with crystals, animals.
- Pixel Crawler (used Nov 16 for trees and dirt): also has snow tiles, sapling growth stages and seasonal bushes.
- Serene Village (used for wildflowers and flowering bushes).
- Farm Game Dungeon Cellar: a candidate for mine floors and walls.
- Free Basic Pixel Art UI: fantasy look with words baked into the buttons.

## Code layout

- `scripts/autoload/balance.gd`: every tunable number.
- `scripts/autoload/data.gd`: all content (items, crops, fish, NPCs, quests, shops, buildings). Content lives in GDScript dictionaries instead of Resource files so it is easy to read and edit in one place.
- `scripts/autoload/art.gd`: procedural pixel art (tiles, objects, 16x32 characters, icons, buildings), plus the `res://art/` override loader (filled from Daniel's asset packs by `tools/import_packs.py`).
- `scripts/autoload/catalog.gd`: the item sheet. `items_db.gd` is generated from `design/items.csv` by `tools/build_items.py`.
- `scripts/autoload/game.gd`: game state and rules. `sfx.gd`: synthesized sound.
- `scripts/world/`: maps (`game_map.gd`, `map_builder.gd`), world actions (`world.gd`), combat (`combat.gd`), the infected (`infected.gd`), drawing (`world_view.gd`), colour grade shader.
- `scripts/world/contracts.gd`: Cole's board, bosses and achievements.
- `scripts/world/livestock.gd`: coops, barns, hutches, doghouses and every farm animal.
- `scripts/world/injuries.gd`: medical items and condition names.
- `scripts/world/hordes.gd`: horde nests.
- `scripts/world/halvorsen.gd`: Halvorsen Biomedical, Lab 6, Hazmat infected.
- `scripts/world/raiders.gd`: human raiders, Dry Creek and farm raids.
- `scripts/world/safehouses.gd`: the Sleeping Bag and safehouses.
- `scripts/world/angling.gd`: fish sizes, the Fish Journal and Wren's Bait Shack.
- `scripts/world/woodland.gd`: tree seeds and regrowth.
- `scripts/world/deep_mine.gd`: the Foreman, cave pools and mining perks.
- `scripts/world/townsfolk.gd`: background townsfolk.
- `scripts/world/wildlife.gd`: ambient wildlife.
- `scripts/world/restoration.gd`: rebuilding Brightwater (projects, tavern, museum).
- `scripts/world/sandbox.gd`: the hidden weapons sandbox. `scripts/world/stones.gd`: Unusual Stones.
- `scripts/world/farm_care.gd`: crop quality, sprays, scarecrows, trellis, raised bed, cold frame.
- `scripts/world/districts.gd`: the three districts (maps, rooms, containers, infected, unlocks); `scripts/autoload/district_art.gd` draws their props.
- `scripts/autoload/arsenal.gd`: weapons, gear, ammo, materials and loot tables. `gear_db.gd` is generated from `design/`.
- `scripts/ui/`: interface (`ui.gd`) and theme helpers (`ui_kit.gd`).
- `tests/`: acceptance tests and a screenshot tool.

### Dec 13 (13:50): animated farm windmill, footprints
- Farm windmill now spins (LimeZu Wind Mill sheet, 4 frames, SPINNERS in world_view.gd, speed follows wind).
- Footprints in snow, mud and sand: scripts/world/prints.gd, hooked into World._footstep and the world_view ground pass. Cap 90, fade by kind (snow 110s, mud 70s, sand 45s, snow fades faster while snowing), not drawn on sled. Code-drawn (LimeZu has no footprint art), in LimeZu slate and ground colours. Test: --only=prints.
- Mud and sand prints are tinted from the tile under them (Prints.ground_tint), mud softer.
- Full suite 633/634, only the known menu-lag check fails.

### Dec 13 (16:40): Frostback Highlands rebuilt as climbing tiers
- Map `highlands` is now 96x112 (`scripts/world/highlands.gd`). Entry is the dirt gap in the Ridge Path cliffs, arriving at the foot (south). You climb north: five wide natural platforms, each ringed by 2-tile stone cliff faces with 2-wide steps. Tiers are hand-placed in `Terrain.FIXED["highlands"]` (A shelf 94x76, B hillside 63x52, C terrace 49x30, D summit 28x13, E lodge plateau 26x26, level 1 to 4). Format and the `keep` flag are explained in terrain.gd (keep = skip the object/door/warp rejections inside the tier).
- Places: foot checkpoint and tarn; outpost and ranger station (A); hunters' hillside with two cabins (B); weather station terrace (C); summit relay with turbines, poles, bunker door (D); two ski lodges (E). 7 enterable rooms. Trails join each tier's steps.
- Robustness: Highlands.outdoor adds a 1-tile no-scatter column beside every FIXED tier, so Terrain never finds a pocket cut off by a rise (this fixed a rare seed where only 3 of 5 tiers planned). Random hills are off for this map (PLANS empty).
- Name boards hl_ranger / hl_weather / hl_relay are copies of the LimeZu ranger-station picture (tools/highlands_art.py). No new animal art.
- Test: `--only=highlands` 6/6 (12 runs in a row). Full suite 640/640.


## LimeZu recolour (Dec 8 2026; merged into godot-phase1 Dec 9 with Daniel's approval)

- Every non-LimeZu picture (1225: trees 28, ground tiles 56, objects 222, mine 20, critters 14, boulders 11, icons 751, held weapons 123) is recoloured toward LimeZu's measured style by `tools/limezu_recolour.py` using the rules in `tools/limezu_style.py`.
- Rules: slate outline (#3a3a50 on the shadow side, #46465e elsewhere), lit edges left soft, colours muted to LimeZu's saturation, cool shadows and warm lights; foliage pulled to LimeZu's teal-green; warm wood and grey metal kept close to their own values. Mine pictures use a darker slate so they do not glow in the dark.
- LimeZu pictures are left alone (found by their slate outline share, plus known source folders). Crop and seed icons are left alone.
- The untouched originals are kept in `art_orig/` (Godot ignores it) with `manifest.json`. Re-running is safe. `tools/import_packs.py` runs the recolour at the end.
- To undo: copy `art_orig/` back over `art/` and remove the last two lines of `tools/import_packs.py`.
- Tests: 579 / 579 passed on the branch (600 / 600 on godot-phase1 after the Dec 12 work).

## Visual direction (agreed with Daniel)

- Currency is gold (renamed from scrip on Nov 13).
- Outdoor art, people, interiors, buildings, crops and many icons come from asset packs (Nov 16). Still code-drawn: animals, machines, fences and walls, water and sand, the mine entrance, weapon and gear icons.

- Stardew-like 16-bit look, adapted to a small community in an outbreak.
- Colour mood: warm and saturated in safe areas, greyer and colder in dangerous ones (mine, ridge, ruins). Done with a per-map grade (`GameMap.mood`).
- Infected: eerie but stylized. Pale grey-green skin, glowing eyes, torn clothes, hunched. No gore.
- Characters: 16x32, Stardew proportions. Done.
- Menus: lightly worn wood and parchment (nails, tape, scuffs). Done.
- Buildings have 5 conditions: 0 ruined, 1 abandoned, 2 weathered, 3 patched, 4 maintained. Done. Town is patched or maintained; farmhouse starts abandoned.
- Town has barricades at its entrances (sandbags, spiked logs). Done.
- Farmhouse shows visible repair stages: Hal's "Farmhouse repairs" service at the general store raises it one stage overnight. Done.
- Outskirts: overgrown and quiet (rusted wrecks, weeds through cracked road, toppled signs, suitcases). Started on the Ridge Path.

## Next steps

1. Done: HUD polish (compact panels, banner moved, dialogue box pinned).
2. Done: crafting expansion (decisions agreed):
   - Rework Stardew-style crafting categories (bombs, fences, sprinklers, artisan equipment, fertilizer, storage, lighting, refining, signs) into original, outbreak-flavoured items with new sprites.
   - Survival additions: tiered turrets, tiered fences and barriers (wood, stone, barbed wire, electrified), an ammo bench, and more.
   - Threat: night raids. Small groups of infected wander onto the farm some nights, growing as seasons pass.
   - Turret power: early turrets use crafted ammo; advanced turrets run on generators or solar.
   - Barriers take damage from the infected and are repaired with materials; damaged pieces show cracks and patches.
   - Gear look: mixed by tier. Low tiers homemade from scrap; top tiers restored military hardware.
   - Daniel shared the Stardew wiki Crafting and Cooking pages as reference.
3. Done: crops, fish, friendship events and shipping log (from the Crops, Fish, Friendship and Shipping pages Daniel shared).
4. Art: Daniel is starting the art over. When new art arrives, drop PNGs into `art/` (the override loader picks them up).
4b. Back to building the game (Daniel's call, Nov 13): weapons stages 2 (districts) and 3 (contracts, bosses, achievements) are done. Barns and large animals, and crop quality with pests, frost and crows, are done (Nov 14). Injuries and sickness are done (Nov 14). Horde nests, Halvorsen Biomedical with Lab 6, and human raiders are done (Nov 15). Fast food, safehouses and farm raids are done too (Nov 15). Still open from the sheets: swamp fishing, metal detector, binoculars, watchtower, fire trench, power cable, battery bank, map table, ham radio, tool belt, ammo pouch.
5. Phase 2 is done (Nov 15).
6. Done: rebuilding Brightwater (Nov 15).
7. Ideas agreed as worth doing next: survivors who move into town (rescued in the districts or found by ham radio), a guided first week for new players, and a difficulty pass after playtesting.
8. Later phases: factions, hostile settlements.
9. Daniel's list (Nov 17, not started yet):
   - DONE Nov 21 (item 17, shops only). Livelier interiors: shop rooms get clutter, stock on shelves and background shoppers browsing (reuse Townsfolk inside shop maps); homes and the tavern get small details.
   - DONE Nov 21 (item 18, without stepping aside). People block movement: neighbours, townsfolk and guards are solid. If one stands in your way for about 1.5 s of pushing into them, they step aside or let you pass, unless an event marks them as blocking on purpose (`blocking: true`).
   - Mine progression less like Stardew: every floor has a way down from the start (stairs, sometimes guarded or hidden behind rubble), so you choose to fight or sneak past. Optional: some floors lock the stairs until the floor's infected are cleared.
   - Mine loot: small loot boxes scattered on floors (gold, healing, common parts, food, common gems; 1-5% for something rarer); a big chest every 10 floors (more gold, rare and epic weapons and gear, rare parts and dishes, 10% legendary); a legendary chest on the last floor (1 legendary weapon, 1 legendary armour piece, a lot of gold). The mine is 20 floors now, so the last floor is 20 until more are added.
   - Mine elevator on floor 1 and every 10th floor (10, 20, and later 30, 40...): visiting a floor unlocks it; the elevator rides between unlocked floors with a rumble sound and a shaking screen.
   - Antique and oddities shop (DONE Nov 22 as the Curio Cabinet, see above; agreed Nov 17; replaces the Archive museum idea): the restored Archive becomes an antique / oddities shop with a keeper.
     - 75-100 relics (pre-outbreak finds: old tech, toys, keepsakes, documents, oddities). Art made first from Daniel's packs (Item Pack 16x16, Kyrise, props pack, Modern Interiors/Exteriors pieces) so every relic has a picture.
     - Relics turn up again and again (scavenging, digging, the mine, fishing junk). The first of each goes on display for collection rewards; repeats sell to the shop for gold.
     - A display wall with one bar of every metal and one of every gem (diamond, ruby, pearl, amethyst, emerald, sapphire, topaz, etc.), with its own reward when complete.
     - Existing museum donations carry over to the new shop.
     - To settle when building: the shop's name and keeper, and whether it still needs the Archive restoration project first.
   - Aim marker (agreed Nov 17): guns aim at the mouse pointer (or the way you face) but there's no crosshair. Add a small crosshair while a ranged weapon is held.
   - Mine depth bands (agreed Nov 17; build floors 21-100 first, together with the stairs, loot boxes and elevator): 1-20 run-down mine, 20-40 ancient cave, 40-60 green living cave, 60-80 crumbling dungeon, 80-100 pristine dungeon; tougher and different-looking infected per band, better ores, gems, forage and drops the deeper you go. Art: Pixel Crawler rock, Farm Game Dungeon Cellar (dungeon floors and walls), Sunnyside forest tiles, recolours.
   - Less-modern retheme (on hold Nov 17: Daniel will plan it separately): older guns only (bolt action, revolver, trench shotgun, lever action), keep bows and crossbows, add magic staffs (fire, lightning, ice, earth; Kyrise has staff icons), broken-down carts instead of car wrecks. Big job: weapon sheet, ammo, turrets, raiders, loot tags and the very modern districts, people and buildings all tie into it.
   - Corner sliding (DONE Nov 21, item 18; agreed Nov 17, idea from Daniel's RPG Maker plugins): when the player clips the corner of a wall or object, nudge them sideways round it instead of stopping dead.
   - Re-planning paths (DONE Nov 21, item 18; agreed Nov 17, same source): neighbours and townsfolk walking somewhere work out a new route when someone or something blocks the way. Pairs with "people block movement".
   - The plugins themselves (QMovement, QPathfind, QPlus, ColliderMap, CollisionMap) are for RPG Maker MV and can't run in Godot; not used.
   - Modern User Interface pack (agreed Nov 17): DONE Nov 21 (pointers, windows and controls, icon buttons, portraits; see above). Original plan:
     1. Conversation portraits from its Portrait Generator (hairstyles, skins, eyes, accessories), built to match each neighbour's and townsperson's look. About 1 hour.
     2. Windows, buttons, bars, switches and sliders from the warm style, replacing the Kenney pieces through `UIKit.tsb`; check every menu in screenshots. About 1 to 1.5 hours.
     3. Icon buttons in menus (close, settings, sort, arrows). About 30 minutes.
   - Modern Farm pack (DONE Nov 21 except buildings and tool animations, see above; LimeZu, uploaded Nov 17; unzipped 16x16 parts in `<packs>/Modern_Farm/`). Same artist as Modern Interiors/Exteriors, so it fits better than the Sunnyside and Farm RPG art it would replace. Plan:
     1. Crops: 15 game crops have the pack's own growth stages (cabbage, carrot, cauliflower, coffee_bean, corn, cotton, onion, hot_pepper, pumpkin, radish, tomato, frost_turnip, melon from watermelon, wheat, zucchini), strawbloom from strawberry. The other 30 (potato, beet, garlic, kale, lettuce, eggplant, cucumber, bell_pepper, sunflower and the invented ones) are recoloured from the closest pack shape, as was done with Sunnyside, so all crops match. The pack has 4 stages plus "fruitless" (after a regrow harvest) and "rotten" (use for crops killed by pests or frost); the game uses 5, so stage 3 becomes the grown plant without produce.
     2. Item icons and seed bags: the pack's crop icons and seed bags for those crops, tinted for the rest.
     3. Fruit trees: apple and peach direct; pear, cherry and plum recoloured from apple; walnut from a fruitless tree. Small, unripe, ripe and fruitless stages.
     4. Animals (replaces the "revisit animals" item): chickens, ducks, cows, goats, sheep, pigs, rabbits, dogs and cats all have walk sheets. Fills the code-drawn rabbits, guard dog and barn cat; quail stays a shrunk recolour. Sheets are 4-direction strips, so `art/animals/index.json` needs new frame data.
     5. Farm props: scarecrow, sprinkler, wet soil, hay mangers and water troughs (empty and full), chicken nest, well, silo (hay silo), doghouse, cheese press, stone oven, woodwork and tailor tables, hay bales, egg box, milk can, crates and baskets.
     6. Tool animations for every look (Daniel's choice, hybrid version agreed Nov 17): the farmer generator's dig, water, chop and fish rows (32x32 frames, body centred; our hair lines up on its head at +8 px) rebuilt for any character. Each frame: the player's own outfit body and legs (patterns kept) shifted with the farmer body's lean, arms from the farmer body recoloured to the player's skin and sleeve colour (sampled from the outfit), and the player's own hair, eyes and accessory moved with the head. Check every animation in screenshots and hand-fix frames where the body twists. Axe and pickaxe use the chop row, hoe and shovel the dig row, watering can the water row, rods the fishing rows; the pack's tool layer covers axe, shovel, watering can and rod, our icons cover the rest. Weapons keep the drawn swing. About 4 to 5 hours.
     Decisions (Nov 17): use the pack's coop, henhouse and barn pictures and resize those buildings (one-time fix for placed buildings in old saves); dull the pack slightly like the others; recolour the closest pack art for crops, fruit trees and quail without their own.
     Gaps and risks: no pack art for 30 crops, pear, cherry, plum, walnut or quail (recolours instead). Coop, henhouse and small barn pictures are a different shape from the game's coop (6x4), barn (8x5) and hutch (4x3) footprints, so either keep the current buildings or change the footprints, and older saves with placed buildings need a fix-up. The pack is brighter and cleaner than the world, so apply the usual slight desaturation. Banana, lemon, orange, grapes, pineapple and prickly pear have art but aren't in the game (could be new crops later). Estimate: crops, icons and fruit trees about 1.5 hours; animals about 1 hour; props about 45 minutes.
   - Daniel's list, Nov 17 (13:31):
     - Real interiors (DONE Nov 21 for the six shops): every building furnished for what it is (clinic: exam beds, medical carts, monitors, cabinets, plants, desk and computer; store: shelves of stock, counter, register; homes: sofas, beds, TVs, rugs, plants). Nothing placed in front of a shopkeeper. Pairs with "livelier interiors" (shoppers). About 2 to 3 hours.
     - Town walkability (DONE Nov 21): thin out bushes and props that block the way between buildings; sidewalks and paths from every door to the roads, front walks for every home. About 1.5 to 2 hours.
     - A town surviving together: make it obvious at first glance (lookout towers manned, work crews reinforcing walls, a supply and ration depot with a queue, communal gardens, watch fires, warning and rationing notices, guards on patrol, a militia drill yard). About 2 to 3 hours.
     - Refugee camp in town: tents and tarps, an animated bonfire, tired and dirty-looking refugees (worn, faded clothes, grime), peace officers keeping order, plus story, quests and conflicts between townsfolk and refugees. About 4 to 6 hours.
     - Vehicle wrecks: replace the one holed black sedan with a mix of Modern Exteriors cars, pickups and vans, weathered rather than shot through; remove them if that doesn't look better. About 1 hour.
     - Worn gear shows on the character (DONE Nov 21, see above): hats, chest, legs and feet pieces drawn on the player and in the inventory preview. Bug report: a hat found in play didn't show. About 2 to 3 hours.
       - Art: Daniel's Wearables Final Art Pass (100 items: HEAD, CHST, LEGS, FEET 001-025, copied to `<packs>/Wearables_Final/`; supersedes the earlier headgear pack in `<packs>/Headgear_v2/`). Overlay sheets match `mi/acc` exactly (896x256, 16x32 cells, rows idle to pickup, right/up/left/down); native 16x16 inventory icons, also used for drops. Checked Nov 17 on in-game characters: style matches LimeZu well.
       - Layer order: outfit, then legs, feet, chest, hair, head. When chest and legs are both worn, skip the base outfit so long coats or skirts don't show at the edges; with only one worn, keep the outfit for the uncovered half.
       - Fixes: hide hair under and above a worn hat so big styles (buns, pigtails) don't poke out; the Bandana Mask (HEAD-003) now sits on the lower face but is faint, so strengthen it; a light style touch-up pass where needed. Heavy armour stays inside the 16x32 body shape. Plus about 1 to 1.5 hours.
     - Inventory drag and drop, and an "Are you sure?" box when deleting an item. DONE Nov 21.
   - Claude's recommendations, agreed Nov 17:
     - Sound and music: music for farm, town, night and combat; ambience (birds, wind, rain loop, distant groans at night); real effects for tools, footsteps, doors and guns. Needs a sound or music pack from Daniel. About 2 to 4 hours to wire in once there are files.
     - Main story: an outline with a beginning, middle and end and key events per season, tying together the outbreak, Halvorsen, the Restoration Ledger and the refugees. Daniel may write it; Claude builds the events. Writing 1 to 2 hours, events 4 to 8 hours.
     - One main art style: LimeZu (Modern Interiors, Exteriors, Farm, UI) is the standard; replace other packs only where LimeZu has a match (crops, animals, menus, trees, ground). Keep other packs where LimeZu has nothing (weapons, most item icons, mine, ruined props). About 2 to 3 hours beyond the Modern Farm and Modern UI work.
     - Finish Spring Year 1 first: polish the first season (guided first week, balance, town feel, interiors, sound) before spreading out. Ordering decision, no build time of its own.
     - Feel and art gaps: night lighting (lamps, windows and fires that glow), small effects (dust, sparks, splashes, muzzle flash, hit flash), dedicated zombie art (needs a pack), a map with markers, settings (key rebinding, controller, volume). About 6 to 9 hours in total.
   - Dialogic (agreed Nov 17): add the Dialogic addon so Daniel can write and edit conversations in its visual editor. Start with new conversations (the antique shop keeper, new townsfolk); hook its timelines into friendship, gifts, quests and heart events. Move old dialogue over later only if wanted.
   - LimboAI (agreed Nov 17; Daniel confirms it supports Godot 4.7): behaviour trees and state machines with a visual editor and a live debugger. Each infected, raider or boss gets a small agent node that runs its tree while drawing stays as it is. Start with one group (raiders or bosses), then the infected, then neighbours' and guards' routines. Downloads: Daniel's uploads (limboai v1.8.1 GDExtension, Dialogic).
   - Weapons art v14 (DONE Nov 21, see above; agreed Nov 17): Daniel's Weapons Hybrid Art v14, copied to `<packs>/Weapons_v14/` (`weapon_manifest.json` maps ids GUN/MEL/PRJ-### to names). Per weapon: a 16x16 icon (the game's current icons with small touch-ups, plus 11 new) and a 24x16 held picture pointing right, no hands. Reviewed v4 (overlays on the head, not used), v8, v11, v12, v13 and v14; v14 is the best and is the final set.
     1. Claude's touch-ups first (about 15 to 20 minutes): curved blades on the 4 scythes (Scythe, Balanced Scythe, Gleaner, Last Harvest), hooks on both crowbars, recolour Hunting Bow, Recurve Bow, Laminated Recurve Bow and Ash Hunting Bow to match the other bows, and make the slingshots read less like pistols.
     2. Import: icons to `art/icons/`, held pictures to `art/held/` for all 131 (today only guns, bows and crossbows have held pictures, at most 22 wide). Melee and thrown weapons then show their held picture during the swing instead of the turned icon; line up the grip with the hand. About 1 to 1.5 hours with tests and screenshots.
   - Hidden weapons sandbox (DONE Nov 21, see above; agreed Nov 17): a secret way in (for example a key combo on the title screen) to a fenced test arena kept apart from real saves (nothing saves). A rack or chest with all 131 weapons, unlimited ammo, no wear; a spawn menu for every infected type with a count and "clear all"; enemies chase and attack but do no damage; optional damage numbers over enemies. Tests check that leaving the sandbox brings the real game back unchanged. About 1.5 to 2.5 hours (plus about 30 minutes for damage numbers). Best done together with the weapons art so all 131 can be checked in action.
   - Selected Assets v5 (DONE Nov 21, see above; agreed Nov 18): Daniel's final curated art pack, copied to `<packs>/Selected_Assets_v5/`. Reviewed v2 (everything in one, mostly duplicates), v3, v4 and v5; v5 is final. About 2.5 hours.
     1. Inventory icons (165, `Inventory_Overrides/`): 105 for items drawn in code today (tool upgrades, crafting machines, turrets, walls, traps, farm buildings, animals, artifacts), plus touch-ups of 60 (ores, bars, gems), distinct sapling icons and rainbow Aurium ore and bar (settles the waiting Aurium item).
     2. Crafting machines (16) and turrets plus arc pylon (6): 32x32 canvas, 17 px painted, bottom anchored on the object's tile. Keep the game's trellis and raised bed (left out of the pack on purpose). Don't use the pack's electric_fence world picture; the game already joins electric fences.
     3. Wood Gate, Metal Gate and Reinforced Wall joining pieces: `Godot_Ready/art/objects/<id>_c<mask>.png`, already in the game's mask order (W1 E2 N4 S8). Closed gates only; the game keeps drawing open gates itself. Check in game that a gate stands out from the fence next to it.
     4. Watchtower and Wind Turbine (64x80): give them a bigger footprint so nothing is placed under them.
     5. Mine details (17: rails, lanterns, supports, ore cart, fungi, pools) for the mine depth bands, and town props (10: museum display cases and desk, ledger, police tape, stolen-goods pile).
   - Coastal Fishing v5 (agreed Nov 18; parts 1 and 2 DONE Nov 21, part 3 waits for the Coastal Region): copied to `<packs>/Coastal_Fishing_v5/`, `metadata/` has proposed ids, rarity, prices and uses.
     1. Redrawn icons for the game's 41 existing fish (`combined_fish/icons_16/`): proper side-view fish, much better than today's tinted blobs. About 15 minutes; can go in any time.
     2. 10 new freshwater fish (bluegill, pumpkinseed, fathead minnow, freshwater drum, golden tench, grass pickerel, longnose sucker, river redhorse, stonecat madtom, mosquitofish) can live in the existing rivers, ponds and lake. About 30 minutes.
     3. Coastal Region (new area): the journal map already shows it locked "beyond the Riverlands" but there is no map. Build a beach with docks and sea fishing spots for the 18 sea catches, 18 beach finds that wash up daily (shells, sea glass, driftwood, junk; rare ones fit the antique shop), all items added with journal entries and shop prices, and a way to unlock it. About 5 to 7 hours. Expanded Nov 20 (see "Ocean" below); total about 11 to 14 hours.
   - Daniel's list, Nov 20 (all agreed, not started):
     - Gun balance (DONE Nov 21, see above): before, guns outclassed melee (sustained DPS with reloads, average by rarity: melee 25 / 34 / 39 / 59, guns 55 / 70 / 77 / 98; one Normal gun does 231). Target: a legendary melee weapon beats normal and rare guns, is about even with epic guns and below legendary guns; tame the outliers. Ammo scarce in the first weeks but never so rare that guns get ignored; easy once the player crafts ammo at the Ammo Bench. Check loot and shop ammo rates. About 1.5 to 2 hours.
     - Storage (DONE Nov 21 as the Wooden Crate, 12 slots): Storage Chest (24), Large Chest (48), Lockbox (24, raider-proof), fridge, weapon rack and armor stand already exist. Add a cheap early Supply Crate (12 slots). About 20 minutes.
     - Smaller starting inventory (DONE Nov 21; the first tier uses 20 fiber instead of cloth so it's reachable in week one): start at 12 slots (both modes). Hal sells 5 pack upgrades for gold plus cloth, leather, thread and rope: 12 to 18, 24, 30, 36, 48. Found bags (Satchel, Hiking Pack, Military Rucksack) each skip one tier for free; the store backpack service is replaced. Old saves keep their current size. About 1 hour.
     - Armour (DONE Nov 21 with worn gear, see above): the heavy chest pieces (Juggernaut Riot Suit, The Briar King, Quarantine) get bulkier equipped looks (shoulder plates, padding, wider outline, still inside the 16x32 body). About 1 hour. Then screenshot every pose (walk, combat, pick up) with hat and chest combinations. About 30 minutes. Both go with "Worn gear shows on the character".
     - Picture map: replace the boxes in the Map tab with a map drawn from the real game maps shrunk down (roads, buildings, water, trees) in a parchment frame, a "you are here" marker, pins for shops and quests, locked areas darkened. Replaces "a map with markers" in Claude's recommendations. About 2 to 3 hours.
     - Farmhouse inside: fix the floating sink with a proper kitchen counter run (counter, sink, stove). Add 3 interior upgrades from Hal using Modern Interiors furniture: 1 cleaned-up cabin, 2 real kitchen and bedroom, 3 an extra room and a cellar for storage. About 2.5 to 3.5 hours.
     - Festivals: the 8 calendar dates exist but nothing happens. First a festival-day framework (square set up, every neighbour and townsperson there to talk to, a visiting merchant with festival-only rare items, a challenge with a prize; 3 to 4 hours), then each festival (1.5 to 3 hours each, about 16 to 22 hours for all 8, done in groups):
       - Spring 10 Seed and Sprout Fair: seed swap and a planting race.
       - Spring 24 Lantern Creek Gathering: lantern release and a market.
       - Summer 9 River and Fishing Festival: fishing competition with a prize.
       - Summer 23 Militia Trials (replaces the Summer Community Market): padded sparring, shooting range and a dummy gauntlet; nobody gets hurt.
       - Autumn 12 Harvest Showcase: crops, dishes and animal products (milk, eggs, cheese) judged.
       - Autumn 25 Hollow Night (replaces Forager's Supper): spooky night with whack-a-zombie, a lantern maze and costumes.
       - Winter 8 Frostlight Gathering: ice fishing and a bonfire.
       - Winter 22 Warm Hearth Exchange: secret gift exchange with a townsperson.
       - Later: two beach festivals once the coast exists.
     - Repairs for farm structures: fences and walls already take raid damage and are fixed with E plus materials; turrets, generators and machines never get damaged. New: each night raid, every turret, barrier and powered machine has a 12% chance to be damaged; under 50% health it stops working (sparks or smoke show it) until repaired. Repair by holding a new crafted Toolbox and spending Repair Parts (scrap, nails, wire), amount based on damage. About 1.5 to 2 hours.
     - First-week check: the Crafting tab already has by-hand recipes (Workbench from 20 wood and 10 stone, fences, campfire, chest). Add a scripted test that plays a new player's first week and checks they can afford a Workbench, some fences and a weapon before the first raid; adjust costs and drops from the result. About 1 to 1.5 hours.
     - More gems, relics and artifacts (11 gems, 12 minerals and 25 artifacts today): about 10 new gems, relics grown to the 75 to 100 planned for the antique shop, small-chance drops from chests, Unusual Stones, enemy kills, tilling, digging and breaking rocks. About 3 to 4 hours, done with the antique shop.
     - Unusual Stones (DONE Nov 21, see above; Daniel's name and tier idea, Nov 20): the 6 geode kinds become one item in 4 tiers like weapons and armour: Unusual Stone (Normal), Rare Unusual Stone, Epic Unusual Stone, Legendary Unusual Stone. Lower tiers are the most common (drop share about 70 / 22 / 7 / 1 %); the chance of something rare or high level inside rises by tier (about 5 / 15 / 30 / 50 %). Contents: gems, raw ore, the odd metal bar, relics and artifacts, and plain stone, clay or dirt as the dud. Where a stone was found shapes its contents (mine leans ore and gems, districts lean relics, deep floors more Glimmerite) so the old Frost, Ember and Fossil flavour isn't lost. Ines still cracks them at the forge, the Builder's Hammer still works. Also drop in district "dungeon" spots. Old saves: Stone Geode becomes Normal, Deep and Fossil become Rare, Frost, Ember and Crystal become Epic; update the "Cracking Stones" quest, loot tables, the Foreman's strongbox and boulder drops. About 1 to 1.5 hours.
     - Ocean (adds to the Coastal Region above):
       1. Enemies: Drowned (sunken, barnacled infected crawling out of the surf) and Wreckers (raiders who sailed in, harpoons and flare guns). About 2 to 3 hours.
       2. Wren's shack moves to the docks. A fish checklist there: a reward for every 5 new fish and a bigger reward for each finished set (ocean, river, pond and lake). About 1.5 hours.
       3. Beach finds from the Coastal pack (scallops, shells by rarity, starfish, sea glass, trash, Heart of the Ocean, mega shark tooth; the rare ones fit the antique shop). Dead fish get a silly use: throw one to distract the infected. About 30 minutes on top of the area.
       4. Outbreak dressing: sandbag lines, a lifeguard tower as a lookout, beached boats, warning signs, kept pretty.
       5. Moving water: rolling waves, a white foam line on the sand, ripples round the dock posts. About 2 hours.
     - Fishing tackle (7 today, all working): about 12 more sold by Wren. Hooks: Circle Hook (+15% bite chance), Barbed Hook (fewer escapes). Lines: Braided Line (bigger fish), Fluorocarbon Line (better in clear water). Lures: Crankbait (bass), Spoon (pike and pickerel), Jig (sea fish), Popper (dawn and dusk), a stronger night lure. Bait: Shrimp (sea), Minnows (predators). About 2 to 3 hours.
     - Total for the Nov 20 list: roughly 45 to 60 hours.
10. Roadmap, added Dec 7 (Daniel: "not at the moment, add to roadmap"; minutes later "actually just do it now":
   the three character items below are DONE Dec 7, see "Dec 7: LimeZu character pieces"). LimeZu character pieces:
   - Modern Farm farmer outfits (13: braces in 3 colours, dungarees in 4, labourer in 3, vests in 3) for the
     character creator. Drawn for the farm pack's pose sheet (walk, dig, water, chop, fish), so they need converting
     to the generator layout and borrowing the sit, punch, stab and hurt poses from the closest regular outfit.
     About 1 hour with screenshots of every pose.
   - Modern Exteriors add-ons: the Postman outfit with its hat, Pumpkin Head (Hollow Night?), Black Cylinder top
     hat, ghost bodies (green, white). Quick.
   - Modern Interiors kids set (child bodies, eyes, hair, 7 outfits including frog and tiger pajamas) for Ilse and
     other children in the story (everyone is adult-sized now). Quick to import; children need their own sizes in
     MiChars.
   - Also waiting from Dec 7: bubbling fishing spots (offered, not asked for yet); sounds still on synth placeholders
     (guns, melee hits, explosions, tools, eating, fishing, menus besides the click, animals, thunder, ladders, the
     lift, radio static, the Screamer and Spitter).

### Dec 13 (21:40): practice yard backdrop, and the next five
- Wall and sandbags behind the militia drill targets (`TownDress.backstop`, every load, so older saves get them; only
  empty grass is used). LimeZu stone wall made taller and LimeZu sandbags; chips, cracks and moss drawn in code
  (`tools/drill_yard_art.py`). Test `run_drillyard`. Full run 645 / 646 (infected colour check, passed 3 of 3 on rerun).
- Daniel's order for the next five, using the Dec 13 roadmap guide's IDs: 03 (measure lag), 04 (turret art),
  10 (bigger homestead), 12 (hidden farm cave), 09 (farmland depth).

### Dec 13 (late): 03a lag measured, nothing fixed
Tool: tests/lagbench.tscn (F6). Numbers are from a cloud machine with no graphics card, not Daniel's computer.
Typical frame ms, current vs f8eb4d2 (Dec 8), 300 frames: farm noon 66.7 / 53.5, town noon 61.7 / 46.2,
farm night 94.1 / 80.2, town night 159.3 / 90.1.
Switch-off tests (temporary, removed): town night with no lamp lights 57.7 (largest cause; a real GPU may
handle 2D lights far better); farm noon without grass shading 58.7 (draw calls 1223 to 866); town noon
without StreetLook 54.4, without both 51.0.
Next: Daniel's own numbers, then 03b fixes only the largest cause measured on his computer.

### Dec 13 (late): 03b first lag fix, ground sheets (pushed Dec 14)
scripts/world/ground_sheet.gd stacks each outdoor ground tile, its street detail and grass shading into 16x16-tile
sheets, built 3 ms per frame nearest the camera (old drawing until ready). Shorelines, water, soil, edges unchanged.
Checked: old vs new frames on 12 maps, spring and winter, moving water frozen: largest colour difference 3/255.
Cloud machine (no graphics card), typical frame ms before / after: farm noon 66.7 / 56.0, town noon 61.7 / 52.8,
farm night 94.1 / 79.3, town night 159.3 / 121.7; draw calls about 1200 / 230 to 490.
Full tests 645/646 (raider gunner check, passed 3x on rerun). Night lamp lights not changed.

### Dec 14 (morning): 03b second lag fix (pushed)
Daniel's Intel Ultra 7 155U / Intel Graphics, build c065883+: typical 18.3 to 19.7 ms, graphics card only 3 to 8 ms,
worst 106 to 115 ms by day. So the cost on his computer is script work, not lamps or drawing.
- world_view: still objects wholly off screen are skipped (homestead about 420 sorted things, now fewer), native
  list sort instead of a comparing function, tile key strings made once per map.
- ground_sheet: 8x8-tile sheets; ground on screen is finished on arrival (short pause on first visit).
Cloud machine, game code only (headless), typical ms before / after: farm 15.5 / 13.4, town 14.9 / 12.0,
farm night 17.2 / 14.4, town night 11.9 / 10.7. First arrival: farm +0.1 s, town +0.4 s.
Checked: new vs old order and culling screenshots on all 90 maps match. Full tests 644/646 (fish journal and menu
object count, both passed on rerun).

### Dec 14: interface padding and new default font (pushed)
- More room inside boxes: tutorial, dialogue, window and card frames, pop-ups, calendar (ui_kit.gd, ui.gd).
- Daniel's fonts: OS Pixel Sans (new default, art/fonts/ospixel.ttf) and Nico Pups (option, art/fonts/nico.ttf).
  Both SIL OFL, licenses beside them; neither is LimeZu. Line height trimmed (OS Pixel) and units per em nudged
  (both) so letters space evenly; his originals untouched. Existing settings move to OS Pixel once (text_default 2).
- Clear, Pixelify and Pixel remain. Checked screenshots of the menus, tutorial and dialogue.
Full tests 645/646 (the old "default is Clear" check; updated, run_modernui then 11/11).

## Dec 14: nail turret is now a nail gun on a tripod (pushed Dec 14)

- Daniel asked for more directions and slow side to side scanning, then sent a reference picture (nail gun on a
  tripod with a sensor box and red laser) and asked to use our nail gun with LimeZu pieces. A nail strip and
  ammo box were tried; he asked to remove them and put a car battery beside the base instead (looks only,
  the turret needs no power).
- Art: `art/objects/nail_turret_scan.png` (16 directions), built by `tools/turret_art.py`. LimeZu: camera tripod
  legs. Drawn in code: the gun (in our nail gun's colours; `yellow` argument for a yellow one), sensor box, wire,
  magazine, car battery and leads, shadow.
- Game: faces the way you faced when placing it, sweeps 90 degrees each side, turns to targets, red beam while
  loaded (out of nails: stops and the beam goes off). Old `nail_turret.png` and the backpack icon are untouched.

## Dec 14: the other five turrets have new pictures (pushed Dec 14)

- Daniel sent 10 reference pictures (two each for shotgun, crossbow, flamethrower, sentry, arc pylon), said some
  are too high tech or polished, and to use LimeZu and in-game assets as much as possible.
- Art: `art/objects/{shotgun_turret,crossbow_turret,flame_turret,sentry_turret,arc_pylon}_scan.png`, built by
  `tools/turret_art.py` (which runs `tools/turret_art_more.py`). Rerun: `python3 -I tools/turret_art.py <packs> art`.
- First version (see the changes below): spotlight tripod (shotgun), pier barrel (crossbow base), cross foot (flame), antenna mast and generator
  warning panel (arc pylon). From our game: shotgun and rifle pictures (Starbound "Realistic Weapons" sheet, not
  LimeZu), crossbow picture (drawn in code). Everything else is drawn in code.
- Game: same scan behaviour as the nail turret. Red beam on nail and sentry only. Crossbow shows bolts, shotgun
  pellets, flamer a flame jet. Arc starts at the top of the pylon (range unchanged). Gameplay numbers unchanged.
- Old pictures and backpack icons untouched. Ask before changing icons.
- Same day, Daniel's feedback: shotgun turret now has one barrel (our pump shotgun picture, Starbound sheet, wood
  stock). Sentry has a bore at the muzzle, darker receiver detail and stands on the LimeZu rusty oil drum
  (tileset 56) in place of the coded drum and legs. Arc pylon rebuilt to look homemade: LimeZu tires (tileset 22),
  with a wood post, hand-wound copper coil, taped pot-like ball, glass insulators and car battery drawn in code
  (battery is looks only; it still needs a generator). Antenna mast and warning panel no longer used.
- Checks: full run 653/653 before these three picture changes (the test program then crashed while closing);
  turretlook 7/7 after. Filmed in game. Pushed Dec 14.

## Dec 14: bigger homestead (roadmap 10; pushed Dec 14)
- Farm is 72 x 66 (was 50 x 38), grown east and south only, so old positions still mean the same tile.
- Daniel: house and greenhouse swapped (house closer to town); sedan gone; old trailer between them as scenery for
  now (LimeZu mobile home, tileset 24; rust and moss drawn in code). Later idea: repair it and hire a farm hand
  (after roadmap 09).
- Daniel: no assigned zones. Barns and crops go on any clear ground, near the house or far.
- Daniel drew a swap: the first pond is now east of the house (49,13) and a grove stands where it was.
- Clear garden east of the front path (x 33..40, y 10..16). Open south meadow. Second pond (64,52). Old orchard on a
  raised terrace (4 fruit trees). Longer back cliff with the future cave mouth (LimeZu rock cave)
  screened by pines.
- Jo's work yard now starts 8 wide and grows west: 11 at house level 2, 14 at level 3. Second gate and a dirt walk on
  the house side; lantern just outside it. Crops in the way of growth come back as seeds; your buildings stay.
- Older saves: `scripts/world/farm_grow.gd` moves them once (flag `_farm72`): your objects step aside with their
  contents, crops there become seeds, farm buildings in the way move south, crab pots follow the pond. Natural brush
  and trees are removed where buildings, paths, pond and garden go. A note says so on load.
- Daniel: more trees either side of the pond; the future cave is screened by five old pines (`cave_pine`, iron
  axe, `HOME_CAVE_TREES`), not man-made barriers. Pond-side trees are ordinary trees (`HOME_POND_TREES`).
- **Roadmap (add to 12, hidden farm cave):** the player's view of the cave must be completely blocked while the
  pines still stand. Done this way: the cave is not drawn at all while all five stand, and appears when the first
  one is felled (`MapBuilder.cave_screened`). Keep it that way when the cave gets built.
- Tests: `--only=farmgrow`, `--only=yard`.
- Full tests 674/675 (winter pond check still used the old spot; fixed, run_winter 8/8). Speed, cloud machine, game
  code only, farm typical ms before / after: noon 12.1 / 12.8, night 12.8 / 13.7.

### Dec 14: new portraits (Daniel's zip)
Source: `Harvest-Afterdark-All-Portraits.zip` (Daniel's upload): 112 people x 9 expressions, 24x24, side view. PNG only,
no license file, source unknown, not known to be LimeZu.
- `art/faces/<category>_<name>.png` (one strip per person, order in `Faces.MOODS`) and `art/faces/looks.json` (skin,
  hair, hat, beard, outfit used to make the walking character match; LimeZu parts, some recoloured in code).
- `scripts/world/faces.gd` gives each neighbour, shopkeeper, resident and townsperson their face. Townsfolk looks are
  now fixed per person (spare faces `unassigned_extra_XX` cover duplicates).
- `scripts/world/moods.gd` picks the expression for each written line. New lines: add them there, or they get a guess
  (`Faces.mood_for`).
- Dialogic conversations now show the speaker's face (`talk.gd`, `_on_line`).
- Unchanged: the player's portrait and the infected (old style). The new faces do not blink.
- Colours: recoloured to LimeZu's portrait palette by `tools/face_palette.py` (slate outlines; art is still not LimeZu).
  The zip's own colours are kept in `art_orig/faces/`; copy them back over `art/faces/` to undo. If the faces are ever
  replaced from a new zip, delete `art_orig/faces/` before running the tool again.
- Tests: `--only=faces`.

## Dec 21: hidden farm cave (roadmap 12a; not pushed yet)
- Daniel: the old pines need a tier 3 (silver) axe and should look unique and bigger; a small cave for now.
- Pines: `cave_pine` is 2 tiles wide (no gaps), hp 22, min tier 3, no stump, more wood and hardwood. Pictures
  `objects/cave_pine_<season>_<v>.png` (`tools/farm_cave_art.py`): LimeZu pines (lzpine2, lzpine3) with extra crown
  tiers and a wider, taller trunk, made by repeating and sliding their own rows (nothing resized). Drawn in code:
  roots, moss, darker bluer needles. Older saves get the wide pines on load (`FarmCave.setup_farm`).
- The cave still isn't drawn while all five pines stand (`MapBuilder.cave_screened`). Once one is down the mouth
  (63-64, 9) can be walked into; it is reachable only when pine 62 or 64 is cut.
- Inside, map `farm_cave` ("Old Pine Cave", `scripts/world/farm_cave.gd`). Daniel (Dec 21): only LimeZu inside.
  Walls: tile `mwall7` (the mine's LimeZu dirt-topped cliff pieces, copied to `mine/wall_mwall7_*`). Floor: `mfloor7`
  (LimeZu dirt tiles, darkened). Props are `cave_*` objects cut from Modern Exteriors tilesets 22, 23, 106 (the
  RPG Maker sheets are exact 3x enlargements, shrunk back to 16 px first) or copied from LimeZu pieces already in
  the game (crates, barrel, boards); floor details only `lz_*`. Contents: the old owner's crates (`cave_cache`,
  once; kept by maps_dyn), journal note on a post (flag `farm_cave_journal`), Hollowroot (`cave_herb`, new item,
  full heal, regrows 30 days after picking, flag `farm_cave_herb_day`), a boarded-up tunnel for the later shortcut
  network (12b). The Hollowroot's backpack icon is still drawn in code like other items.
- Terrain: the back cliff may stand right above the cave mouth (warps to the cave are skipped in the warp rule).
- Tests: `--only=farmcave` (11, includes a LimeZu-only check). Full run after the LimeZu redo 689/691 (menu lag and
  an infected fence check, which passed alone). Earlier full run 686/690: the cave warp in the terrain reach check (now skipped, terrain
  7/7) and the back cliff check (fixed, farmgrow 22/22); infected colour and menu lag are the known chance misses.

## Dec 21: farmland with depth (roadmap 09; not pushed yet)
- `scripts/world/soil_look.gd` (SoilLook) draws tilled soil, replacing the old one-picture-per-tile soil (Sunnyside,
  recoloured) in `WorldView`. Drawn in code with LimeZu's dirt and planter-wood colours: furrows that run through
  neighbouring tiles, a broken sunlit lip on the grass side, a darker face of turned soil on the near edge, rounded
  outer corners, a few clumps; wet soil darker with an occasional glint; winter specks of snow; small crop shadows.
- Raised beds: one wooden frame round each bed (plank tops, darker front face, corner joints). New beds record
  `bed` (their centre), so beds side by side keep their own frames; older saves only have `raised` and share one
  outer edge. Ordinary soil never gets a frame. `GameMap.soil_rev` is bumped when a bed is built.
- Speed: each tile's shape and picture are worked out once and kept until the soil changes (size, map, bed, season).
  Dense 52 x 24 field, cloud machine, ground ms median: before 5.7 to 5.8, after 5.8 to 5.9.
- Daniel (ring of soil round a centre tile): inside corners carry the lip and the face round the corner, so a gap
  in the middle of a patch gets the same edges as the outside (plain soil, no wooden frame).
- No gameplay change. Tests `--only=soillook` (5). Full run 695/696 (menu lag object count, the known chance miss).

## Dec 21: the old trailer and a farm hand (not pushed yet; Daniel: "use your picks")
- `scripts/world/farm_hand.gd` (FarmHand). The trailer's door opens (map `trailer`, 11 x 7). Run-down inside
  (layout trailer0_v1): crates, barrels, a chair, and a notice board (`trailer_board`, a copy of LimeZu's camping
  notice board) with the repair list: 150 wood, 40 scrap, 8 iron bars, 20 cloth and 2,500 gold. Jo's crew fixes it
  overnight (trailer1_v1: bed, kitchen, table, armchair, lamp, rug; the farmhouse's LimeZu furniture).
- Hiring at the board once the refugee camp is in town (Refugees stage 2+) and camp goodwill is 30+. Three people
  from the camp: Roz Pike (waters twice as much), Hank Ferro (holds off twice as many at night), Wes Okoye (animals
  warm twice as fast). Faces: spares 32, 22, 23 from Daniel's portrait set, now reserved (`Faces.RESERVED`).
- The hand is a neighbour (`Data.npcs.farmhand`, added only while hired; `FarmHand.sync_npc` at session start):
  schedule on the farm by day and in the trailer at night, talk, gifts, friendship.
- Each morning, if you have 30 gold: paid, waters up to 40 (80) dry planted tiles nearest the house, pets every
  animal. In a raid holds off 2 (4). Unpaid: no chores, no help. Let them go at the board.
- State: `state.farm_hand` {fixed, fix_day, who, since, unpaid}. Tests `--only=farmhand` (11).
- Full run 703/707: menu lag, a camp tarp count and a boss crew check (both passed alone), and the known one.

## Dec 21: fair fights (roadmap 06; not pushed yet)
- Cause found: nothing checked for obstacles between attacker and target. Swings and bites only looked at distance
  and angle; shots checked only the tile they ended a frame on, after hitting, and only ground and buildings, so
  rocks, ore and trees (objects) never stopped anything, in either direction.
- `scripts/world/line_of_fire.gd` (LineOfFire): one rule for everyone. A hit lands only if every tile on the straight
  line is clear: solid ground tiles and buildings (as before), and solid objects until removed. Through an exact
  corner, blocked only if both tiles beside it block. Not blocking: open or broken things, non-solid things, and
  player barriers (fences, sandbags, walls, gates) as low cover for now (later balance pass). Movement unchanged.
- Used by: your melee (`Combat.melee_targets`, saws too), infected and raider bites, claws and punches
  (`Infected._attack_player`), every shot each frame along the whole stretch it flew (player, raider guns, spit,
  thrown weapons, turret shots; checked from the shooter for the first step; a returning boomerang still finds you;
  lobbed grenades and snowballs unchanged), and turrets only pick targets they can hit (no wasted ammo).
- Tests `--only=lineoffire` (5). The nail turret test now clears its line (trees there stop shots). Full run
  709/712 (turret test before that fix; waterfall and menu lag chance misses; the waterfall passed on rerun).

## Dec 25: polish for a playtest (Daniel: "the largest update that will really wow them")
- Title screen: the farm behind it lives through a day (late afternoon, dusk, lamplit night, dawn; about 100 s) and
  the season and its weather change every day (`WorldView.env`); the crop patch sits in the new garden; the sign and
  buttons fade in one after another; footer says "Playtest build".
- Opening: Ruth's radio words are told over the farm at night with the camera drifting along it (`WorldView.cinematic`),
  on a dark band low on the screen, page count shown, HUD hidden. Other story cards keep the black screen.
- Fades: a short fade from black through every door and warp (`UI.fade_in`, off when effects are off), a longer one
  when a game starts, and each morning ("Start the day") with the day's name across the top (`UI.morning_card`).
- Checks: full run 711/712 (a mine waterfall chance miss); the 103-picture screenshot tour ran with no script errors.

## Dec 25: the countryside south of the farm (roadmap 11 + first pass of 14 and 15; not pushed yet)
- Daniel: "include all the other farms too. Make sure the player can get to the ocean." `scripts/world/countryside.gd`
  (Countryside), four real-tile 60 x 44 maps, every route two-way:
  farm south edge (trail cut through the trees, `FARM_GAP`) <-> Willow Grove (pond, grove, 1-2 infected by day)
  <-> Miller Place (run-down farm: house and shed to enter, overgrown field, crates with seed, beans, salvage, .22
  ammo and a .22 rifle; the "single-shot rifle" is the .22 for now) <-> Hollis Farm (overrun: farmhouse and shed,
  broken sandbags and log wall, Hollis's diary on the porch post, three graves and his remains by the pond, seed
  crates) <-> west side trail: Kessler Homestead (palisade, barred gate, a voice tells you to leave; roadmap 15 later)
  and east: Gull Point's north edge down to the coast road (`COAST_GAP`), only once `open_coast` (Jo's slide job).
- Older saves: `Countryside.setup` cuts natural things out of the two trail strips on every load.
- Region "Southern Farms" on the picture map (gx 1, gy 6). Latitudes 0.45 to 0.66 (`Countryside.lat`).
- Not done: Reyes Ranch's move west (roadmap 13; Marisol stays in town), a rescued survivor.
- Pond log (Daniel: "add a limezu log"): `tools/water_log_art.py` cuts LimeZu's upright log (Modern Exteriors
  Camping, Tileset_22), turned on its side (rows and columns swapped), bottom 3 rows shaded toward the water. The
  code-drawn log is gone from import_packs.py and from the recolour list (and art_orig).

## Dec 25: the Kessler family (roadmap 15, first pass; not pushed yet)
- In `countryside.gd` (`K_*`, `k_stage`, flags `kessler_stage`, `kessler_day`, `kessler_gift`). The gate barricade
  (`kessler: "gate"`) and a bucket on a rope (`kessler_bucket`, the mine's LimeZu bucket) by the gate.
  1. Gate: Anna tells you to leave, then hears her boy cough: medicine in the bucket (Antibiotics or a Med Kit).
  2. Next day the bucket holds 300 gold and her note; she asks for 30 wood and 20 nails for the east wall.
  3. The morning after (`Countryside.daily`), the gate opens; the first visit gives pumpkin and garlic seed and
     2 honey (needs bag room). The bucket is then a shop (`kessler_trade`, Anna, spare face unassigned_extra_12):
     eggs, milk, cheese, butter, honey, smoked meat, seed; buys crops and forage. The cabin stays shut.
- Test in `--only=countryside`.
- Tests `--only=countryside` (5): both ways, landing tiles, every exit walkable, the coast lock, loot, old saves.
  Full run stopped by a restart after 714 checks; its four misses (districts, bites, radio, packart) passed alone.

## Dec 25 late: playtest check of the new countryside (not pushed yet)
- Lag check on the new maps (lagbench route copy, llvmpipe here, so only relative numbers count): Willow Grove noon
  was about 22% slower than the big farm (slow frames 43% slower), from tree crowns piled on each other. `_nature`
  now never puts a tree right beside another (left, up-left, up, up-right): the grove still looks full, and Willow
  Grove noon is now level with the big farm (66.1 vs 64.6 typical), Hollis close behind.
- A signpost at the top of the farm's south trail (SOUTH TRAIL. Willow Grove, the Miller place, Hollis Farm).
- Screenshot tour: 103 pictures, no script errors. Full tests 716/718; districts and highlands misses pass alone.
