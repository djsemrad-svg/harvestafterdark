extends Node
## Every tunable number in Harvest Afterdark lives here.
## Change a value, save, and run the game. No other code needs to change.

const TILE := 16
const SAVE_VERSION := 1
const SLOTS_PER_MODE := 3
const MODES := ["survivor", "adventure"]

var time := {
	"real_sec_per_10_min": 7.0,   # 10 in-game minutes = 7 real seconds
	"day_start": 6 * 60,          # 6:00 AM
	"midnight": 24 * 60,          # tiredness warning
	"pass_out": 26 * 60,          # 2:00 AM (minutes past the day's midnight)
	"late_sleep_start": 24 * 60,  # sleeping after this restores less energy
}

var calendar := {
	"days_per_season": 30,
	"seasons": ["spring", "summer", "autumn", "winter"],
	"weekdays": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
}

var player := {
	"walk_speed": 60.0,   # pixels per second (Dec 7: was 66; walking no longer outruns everything, running does)
	"max_health": 100,
	"max_energy": 160,      # Dec 7: was 120 (Daniel: tapped out 2-3 floors into the mine)
	"start_money": 500,
	"swing_sec": 0.26,
	"tool_speed_per_tier": 0.05,      # Dec 2: each tool upgrade swings 5% faster (Aurium, tier 5: 25%)
	"melee_speed_by_rarity": {"Normal": 1.0, "Rare": 1.04, "Epic": 1.08, "Legendary": 1.12},
	"farm_swing_sec": 0.38,      # axe, pickaxe, hoe and watering can: the farmer poses need a little longer
	"iframes_sec": 1.1,
}

var inventory := {
	"survivor_slots": 24,   # every new game starts with the toolbar row plus one more row (both modes; Nov 30, was 12)
	"adventure_slots": 24,
	"backpack_bonus": 12,   # old "Large Backpack" service; kept for saves that bought it
	"max_slots": 48,
	# Hal's pack upgrades: each tier is the pack size it brings you to (a row of 12 each), with gold and materials.
	# A bag found while scavenging (Satchel, Hiking Pack, Military Rucksack) skips one tier for free.
	"pack_tiers": [
		{"size": 36, "price": 1500, "mats": [["cloth", 10], ["thread", 5]]},
		{"size": 48, "price": 6000, "mats": [["leather", 10], ["rope", 5]]},
	],
	"toolbar_size": 12,
	"chest_slots": 24,
	"fridge_slots": 24,
}

var energy := {
	"tool_base_cost": 1.2,        # Dec 7: was 1.6 (Nov 30: 2.0); Daniel: still drained too fast
	"skill_cost_reduction_per_level": 0.04,
	"late_sleep_restore": 0.75,
	"pass_out_restore": 0.5,
}

var survival := {   # Survivor Mode only
	"hunger_max": 100.0,
	"thirst_max": 100.0,
	"hunger_drain_per_hour": 3.0,
	"thirst_drain_per_hour": 4.4,
	"overnight_hunger_drain": 12.0,
	"overnight_thirst_drain": 16.0,
	"low_threshold": 25.0,
	"critical_threshold": 10.0,
	"low_speed_mult": 0.9,
	"low_tool_energy_mult": 1.25,
	"zero_speed_mult": 0.72,
	"zero_tool_energy_mult": 1.6,
	"low_sleep_energy_mult": 0.8,
	"zero_sleep_energy_mult": 0.5,
	"grace_minutes": 120,          # time at zero before health starts dropping
	"health_loss_per_hour": 6.0,
	"health_loss_growth_per_hour": 3.0,   # gets worse every hour past the grace period
	"skill_drain_reduction": 0.03,
	"summer_heat_thirst_mult": 1.3,
}

var modes := {
	"survivor": {
		"label": "Survivor Mode", "difficulty": "Hard",
		"bites_kill": true, "survival_meters": true,
		"tool_energy_mult": 1.15, "debris_respawn_mult": 0.8, "forage_mult": 0.8,
		"collapse_money_pct": 0.10, "collapse_money_max": 1000,
		"collapse_health_restore": 0.35, "collapse_hours_lost": 3,
		"pass_out_money_pct": 0.10, "pass_out_money_max": 1000,
		"bonus_reward_mult": 1.25,
		"injury_mult": 1.0,
	},
	"adventure": {
		"label": "Adventure Mode", "difficulty": "Normal / Relaxed",
		"bites_kill": false, "survival_meters": false,
		"tool_energy_mult": 1.0, "debris_respawn_mult": 1.0, "forage_mult": 1.0,
		"collapse_money_pct": 0.05, "collapse_money_max": 300,
		"collapse_health_restore": 0.6, "collapse_hours_lost": 2,
		"pass_out_money_pct": 0.05, "pass_out_money_max": 500,
		"bonus_reward_mult": 1.0,
		"injury_mult": 0.5,          # Adventure Mode: injuries and sickness half as often
	},
}

var farming := {
	"empty_soil_revert_chance": 0.25,
	"can_base_capacity": 40,
	"can_capacity_per_tier": 30,
}

var world := {
	"debris_per_night": 4,
	"forage_cap_per_map": 6,
	"forage_per_day": 3,
}

var fishing := {
	"bite_min_sec": 1.5, "bite_max_sec": 6.0, "react_sec": 1.0,
	"bar_base": 0.24, "bar_per_level": 0.012,
	"bar_lift": 2.0, "bar_gravity": 1.8, "bar_max_speed": 0.95,
	"gain_per_sec": 0.34, "loss_per_sec": 0.18, "start_progress": 0.3,
	"junk_chance": 0.12,
}

var combat := {
	"weapon_hit_range": 20.0,
	"knockback": 60.0,
	# Dec 2 (Daniel: melee had almost no knockback). Melee pushes and stuns by weapon type, a little more for each
	# rarity step; a stunned infected's wind-up or lunge is cut off. Stuns on the same infected within daze_sec get
	# shorter (x daze_mult each), so nothing can be held frozen. Knock-immune infected (Brutes, bosses) barely move.
	"melee_push": 150.0,
	"melee_push_max": 380.0,
	"push_by_type": {"Blunt": 1.15, "Heavy": 1.3, "Axe": 1.0, "Blade": 0.9, "Polearm": 1.1, "stab": 0.6, "Power Tool": 0.4},
	"stun_by_type": {"Blunt": 0.45, "Heavy": 0.6, "Axe": 0.4, "Blade": 0.35, "Polearm": 0.4, "stab": 0.3, "Power Tool": 0.15},
	"rarity_step": {"Normal": 0.0, "Rare": 0.1, "Epic": 0.2, "Legendary": 0.3},
	"daze_sec": 1.5,
	"daze_mult": 0.7,
	"telegraph_sec": 0.65,   # infected wind-up before a lunge (always visible)
	"lunge_sec": 0.26,
	"lunge_speed": 120.0,
	"bite_reach": 11.0,
	"recover_sec": 0.7,
}

## Weapons. Stats per weapon live in design/weapons.csv (see tools/build_gear.py).
var weapons := {
	"crit_mult": 2.0,             # critical hits do this much damage
	"stamina_to_energy": 0.10,    # the sheet's Stamina Cost x this = energy per attack (Dec 7: was 0.13; Nov 30: 0.15)
	"sneak_mult": 1.5,            # any hit on an infected that hasn't noticed you
	"noise_tiles": 2.8,           # gunshot heard this many tiles away per point of Noise
	"melee_noise_tiles": 1.0,
	"reach_px": 6.0,              # added to the weapon's range for melee hits
	"cone": 0.35,                 # how wide a normal swing is (dot product; lower is wider)
	"wide_cone": -0.15,
	"bullet_speed": 520.0, "pellet_speed": 460.0, "arrow_speed": 300.0, "bolt_speed": 340.0,
	"stone_speed": 260.0, "thrown_speed": 250.0, "boomerang_speed": 210.0, "flare_speed": 240.0,
	"max_range_tiles": 32.0,      # projectiles stop after this far, whatever the sheet says
	"hit_radius": 9.0,
	"chain_tiles": 3.0,
	"stomp_damage": 30.0,
	"shove_damage": 4.0,
	"shove_energy": 2.0,
	"shove_cooldown": 0.8,
}

## Gun balance (Nov 21, see design/gun_balance_nov21.csv). Guns used to outclass melee; now a legendary
## melee weapon beats normal and rare guns, is about even with epic guns and below legendary guns.
## Target sustained DPS (with reloads) by rarity: Normal 40, Rare 50, Epic 65, Legendary 85, times a role
## factor (SMG and shotgun 1.15, sniper 1.2, machine gun 1.25, revolver 0.85, others 1.0). Guns more than 15
## percent over their target came down to 10 percent over: automatics lose fire rate and damage, semi-autos
## mostly fire rate, slow guns only damage. Weapons not listed keep the sheet's numbers.
var gun_tuning := {
	"pistol_9mm": {"damage": 20.0, "aps": 2.7},
	"pistol_45": {"damage": 28.0, "aps": 2.2},
	"compact_smg": {"damage": 10.0, "aps": 8.0},
	"smg_45": {"damage": 13.0, "aps": 6.0},
	"pump_shotgun": {"damage": 9.0, "aps": 1.0},
	"carbine": {"damage": 21.0, "aps": 2.4},
	"battle_rifle": {"damage": 29.0, "aps": 1.9},
	"assault_rifle": {"damage": 12.0, "aps": 4.9},
	"light_machine_gun": {"damage": 13.0, "aps": 5.7, "auto": true},
	"match_grade_9mm_pistol": {"damage": 24.0, "aps": 2.9},
	"extended_compact_smg": {"damage": 11.0, "aps": 8.4},
	"ported_pump_shotgun": {"damage": 12.0, "aps": 1.0},
	"custom_assault_rifle": {"damage": 15.0, "aps": 5.1},
	"tuned_light_machine_gun": {"damage": 15.0, "aps": 6.0, "auto": true},
	"shock_trooper_smg": {"damage": 13.0, "aps": 9.6},
	"acid_etched_assault_rifle": {"damage": 18.0, "aps": 5.6},
	"turncoat": {"damage": 19.0, "aps": 7.6, "auto": true},
}

## Achievements that unlock legendary gear.
var achievements := {
	"marksman_tiles": 15,         # Marksman: critical kills from at least this far away
	"marksman_count": 100,
	"heavy_metal_count": 1000,    # Heavy Metal: chainsaw kills
}

## Fruit trees from saplings (item sheet): days to grow up before they fruit.
var trees := {"grow_days": 28,
	"seed_chance": 0.35,         # a felled tree drops an Acorn or Pine Cone
	"sapling_days": 12,          # a planted seed becomes a full tree
	"stump_regrow_days": 7,      # wild stumps left this long can sprout again
	"stump_sprout_chance": 0.3,  # each night after that
}

## Searching wrecks, suitcases and crates.
var loot := {"respawn_days": 7,
	# Dec 7 (Daniel: "a TON of drops from searching cars and stuff"): each search roll can come up empty, and
	# material stacks from searches are smaller; common leftovers (cloth, scrap) drop less often from kills.
	"search_empty_chance": 0.35, "search_amount_mult": 0.6, "kill_common_mult": 0.55}

## Moving around.
var movement := {
	"sprint_mult": 1.6,             # Dec 7: running (was 1.45 as "sprint"): 96 px/s, faster than any infected
	"sprint_energy_per_sec": 0.3,   # Dec 7: was 1.0 (Nov 30: 1.2); running away should be a real choice
	"sprint_detect_mult": 1.35,   # infected notice you from farther while you run
	"crouch_mult": 0.6,
	"crouch_detect_mult": 0.6,
	"dash_speed": 260.0, "dash_sec": 0.18,
	# dodge roll (Nov 30, everyone): a quick low dive; nothing touches you while you're in it
	"roll_sec": 0.32, "roll_dist": 44.0, "roll_energy": 4.0, "roll_cooldown": 0.35,
}

## Durability repairs (Varga Forge and Mercer Workshop).
var repair := {
	"base_pct": 0.05,      # of the item's price, always
	"wear_pct": 0.45,      # of the price, times wear ^ curve
	"curve": 1.6,          # above 1: the last stretch before breaking costs the most
	"broken_pct": 0.4,     # extra for a broken item (Adventure Mode)
	"min_gold": 10,
	"units_per_wear": 4,
	"broken_units": 2,
	"mats": {"Normal": "scrap", "Rare": "copper_bar", "Epic": "iron_bar", "Legendary": "gold_bar", "Cosmetic": "cloth"},
}

## Armour: damage taken is multiplied by 1 - armor / (armor + armor_k).
var armor := {"armor_k": 60.0}

var mining := {
	"ladder_chance_per_rock": 0.035,
	"lift_every": 10,
	# Dec 2 (Daniel): how hard a pickaxe or axe hits, by tool tier (basic, copper, iron, silver, gold, Aurium), and how
	# much tougher mine rock gets every 20 floors (1-20 x1, 21-40 x1.5 ... 81-100 x3)
	"tool_power": [1.0, 1.5, 2.0, 3.0, 4.0, 5.0],
	"depth_hp_step": 0.5,
	"rock_hp": 3.0, "ore_hp": 4.0, "gem_hp": 5.0, "geode_hp": 4.0,          # a lift on floor 1 and every 10th floor
	"max_floor_phase1": 100,   # the bottom of the mine (floors 21-100 added Nov 21)
	"loot_boxes": [0, 1],      # small loot boxes per floor, on your first visit to that floor each day (Dec 7: was 1-3)
	# Dec 7 (Daniel: gems and Unusual Stones far too easy to find): no more rocks that always hold a stone; any rock
	# can give one instead (this chance on floor 1, rising a little with depth, at most stone_chance_max), and gem
	# rocks are a third as common as the bands list them
	"stone_chance": 0.012, "stone_chance_per_floor": 0.0003, "stone_chance_max": 0.035, "gem_mult": 0.2, "geodes": false, "dark_chance": 0.22, "dark_from": 2,
	"supply_crate": [0.06, 0.004, 0.3],      # chance of an old supply crate: base + per floor, at most
}

var friendship := {
	"points_per_heart": 100, "max_hearts": 10,
	"talk_points": 12, "gift_love": 80, "gift_like": 45, "gift_neutral": 20, "gift_dislike": -25,
	"gifts_per_week": 2, "birthday_mult": 8, "daily_decay": 2,   # points lost each day you don't talk
}

var skills := {
	"xp_table": [0, 100, 380, 770, 1300, 2150, 3300, 4800, 6900, 10000, 15000],
	"max_level": 10,
}

var services := {
	"geode_fee": 25,
	## Hal repairs the farmhouse one stage at a time (done overnight). "to" is the new condition (see Data.CONDITIONS).
	"house_repairs": [
		{"to": 2, "name": "Seal the farmhouse", "desc": "Patch the roof holes, replace the broken glass and pull the vines.", "price": 600, "mats": [["wood", 60], ["stone", 20]]},
		{"to": 3, "name": "Fortify the farmhouse", "desc": "Iron-strapped door, taped windows, sandbags and a tarp over the worst of the roof.", "price": 2000, "mats": [["wood", 120], ["stone", 60], ["copper_bar", 2]]},
		{"to": 4, "name": "Restore the farmhouse", "desc": "New shingles, fresh paint, curtains and flower boxes. A real home again.", "price": 5000, "mats": [["wood", 150], ["iron_bar", 3]]},
	],
	# Hal's work inside the farmhouse (MapBuilder.house). "needs" is the outside repair stage (house_condition) first.
	"house_upgrades": [
		{"to": 1, "needs": 0, "name": "Clean up the farmhouse", "desc": "Scrub, patch the floor and walls, a proper table and chairs, a reading corner and a plant.", "price": 3000, "mats": [["wood", 80], ["cloth", 10]]},
		{"to": 2, "needs": 3, "name": "Kitchen and bedroom", "desc": "Knock through to the old storeroom: a long kitchen, a bedroom nook with a big bed and wardrobe, and a hearth.", "price": 10000, "mats": [["hardwood", 60], ["glass", 10], ["iron_bar", 5]]},
		{"to": 3, "needs": 4, "name": "Spare room and cellar", "desc": "A spare room on the east side and a dry cellar with two big built-in chests.", "price": 25000, "mats": [["hardwood", 100], ["brick", 60], ["iron_bar", 10]]},
	],
	"refine_fee_per_bar": {"copper_bar": 15, "iron_bar": 30, "silver_bar": 60, "gold_bar": 100, "aurium_bar": 250},
}

## Night raids: groups of infected that come out of the treeline onto the homestead.
var raids := {
	"grace_days": 4,               # no raids before this day
	"base_chance": 0.2,            # chance of a raid on a given night
	"chance_per_season": 0.05,     # grows each season that passes
	"max_chance": 0.55,
	"adventure_chance_mult": 0.6,
	"size_base": 2,
	"size_per_days": 12,           # +1 raider per this many days
	"size_random": 2,
	"max_size": 12,
	"adventure_size_mult": 0.6,
	"warn_time": 1080,             # 6:00 pm warning
	"start_time": 1320,            # 10:00 pm infected arrive (if you are on the homestead)
	"overnight_barrier_damage": 25,  # damage one raider does to a barrier overnight
	"live_barrier_damage": 6,        # damage per swipe while you watch
	"live_attack_sec": 1.2,
	"trample_per_raider": 2,       # crops a raider can ruin once inside
	"xp_per_turret_kill": 3,       # survival xp you earn for each infected your turrets stop
}

## Power for advanced turrets, electric fences and floodlights.
var power := {
	"radius_tiles": 10,            # devices within this many tiles of a source can draw from it
	"coal_per_night": 1,           # a generator burns this much while powering devices overnight
	"generator_fuel_cap": 10,
}

var farming_extra := {
	"tonic_bonus_chance": 0.3,     # Growth Tonic: chance of an extra day of growth
	"mulch_keep_chance": 0.5,      # Moisture Mulch: chance soil stays watered overnight
	"rain_collector_cap": 5,
}

var bombs := {
	"fuse_sec": 1.8,
	"player_damage": 15,
}

## Injuries and sickness (scripts/world/injuries.gd, Game "injuries and sickness").
var raider_raids := {
	"after_days": 5,            # days after your first visit to Dry Creek before they come for you
	"chance": 0.07,             # per night (not on nights the infected raid)
	"adventure_mult": 0.5,
	"size": [2, 4],
	"steal_per": 2,             # stacks each raider that gets through carries off
	"warn_time": 1080,          # 6 pm
}

var hordes := {
	"nest_hp": 900,
	"xp": 200,
	"horde": [6, 9],            # infected asleep around a nest when you arrive
	"asleep": 0.8,
	"radius": 5,                # tiles around the nest they sleep in
	"spawn_cd": 6.0,            # seconds between waves once the nest is awake
	"spawn_n": 2,
	"spawn_cap": 8,             # most of its own a nest keeps out at once
	"regrow_days": 21,
	"cache_rolls": [3, 5],      # things the infected dragged in
	"cache_quality": 0.45,
	"cache_gold": [150, 400],
}

var injuries := {
	"antiviral_find": 0.03,      # chance per search of the crash site tent or helicopter
	"bleed_chance": 0.2,             # per hit from the infected that does damage
	"bleed_minutes": 90,             # game minutes before bleeding stops by itself
	"bleed_tick_sec": 2.5,           # real seconds between 1 health lost
	"blood_loss_cap": 40,            # max health lost to bleeding, at most
	"blood_loss_recover": 15,        # back each night
	"wound_chance": 0.35,            # an uncleaned bleed turns into an infected wound overnight
	"wound_morning_hp": 10,
	"wound_energy_mult": 0.75,
	"wound_heal_days": 7,            # it clears up by itself eventually
	"fracture_hit": 25.0,            # a single hit this big (after armour) can break a limb
	"fracture_chance": 0.3,
	"fracture_speed_mult": 0.7,
	"fracture_heal_days": 10,
	"sick_energy_mult": 0.7,
	"sick_days": 2,
	"dirty_water_sick": 0.3,
	"chill_energy_per_10min": 1.0,
	"chill_sick_after": 120,         # game minutes chilled before you catch a cold
	"soap_clean": 0.05,
}

## Scratches and bites (Dec 2). Most infected attacks are claws and scratches: plain damage that can start
## bleeding. A bite only comes from a grab you don't break free of in time (shove with V or hit the one holding you).
## Brutes and bosses never grab: they punch. In Survivor Mode a bite starts the turn, a countdown you can stop with an
## Antiviral; in Adventure Mode it's a heavy hit that always bleeds.
var bites := {
	"grab_chance": {"walker": 0.14, "runner": 0.1, "stalker": 0.22, "screamer": 0.08, "spitter": 0.05, "crawler": 1.0},
	"grab_sec": 1.1,                 # time to break free before the bite (an infected's own "grab" overrides it)
	"grab_reach": 26.0,              # it lets go if it's pushed further away than this
	"turn_hours": 48,                # Survivor: game hours from a bite until you turn
	"antiviral_cure_hours": 24,      # an Antiviral cures within this long of the bite; later it only buys this long
	"elias_slow_hours": 24,          # Dr. Elias's treatment slows the turn this much, once per bite
	"fever_energy_mult": 0.8,        # max energy while turning
	"late_hours": 8,                 # the last hours: you lose health
	"late_hp_per_10min": 2.0,
	"adventure_bite_mult": 1.6,      # Adventure Mode: a bite hits this much harder than a scratch, and always bleeds
}

## Crop care (scripts/world/farm_care.gd and Game.crop_care_overnight).
var crop_care := {
	"grace_days": 28,                # no frost, pests or crows during your first season
	"frost_chance": 0.3,             # per night in the first 8 days of spring and the last 8 of autumn
	"frost_kill_seedling": 0.4,      # unprotected seedlings (grown 0-1 days) that die in a frost
	"pest_chance": {"spring": 0.008, "summer": 0.015, "autumn": 0.01},   # per crop per night
	"pest_spread": 0.3,              # to each neighbouring crop per night
	"pest_days_to_kill": 3,
	"pest_spray_days": 7,
	"frost_cloth_days": 3,
	"crow_min_crops": 12,            # crows only bother bigger fields
	"crow_chance": 0.3,
	"raised_bonus_chance": 0.1,      # raised beds: about 10% faster
}

var animals := {
	"coop_capacity": 8,
	"hopper_cap": 60,
	"pet_points": 15,           # friendship for petting once a day
	"fed_points": 5,            # each morning after eating
	"unfed_points": -20,
	"unpetted_points": -5,      # each day you don't pet them
	"big_product_friendship": 600,
	"big_product_chance": 0.5,
	"rare_friendship": 800,
	"rare_chance": 0.08,
	"hay_from_weeds_chance": 0.5,   # once you own a coop, scything weeds can give hay
	"open_door_losses_per": 2,      # one animal lost per this many raiders that reach an open coop
	"outside_start": 540, "outside_end": 1080,
	"mice_chance": 0.15,            # each night, per feeder with no barn cat on the farm
	"cat_find_chance": 0.35,        # a barn cat brings a small find
	"dog_bite": 25,                 # guard dog damage per bite (about once a second)
	"dog_night_kills": 2,           # raiders each guard dog drives off overnight
	"silo_hay_chance": 0.75,        # hay from weeds with a Hay Silo on the farm
}
