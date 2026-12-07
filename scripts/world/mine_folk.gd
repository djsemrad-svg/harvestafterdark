class_name MineFolk
extends RefCounted
## Dec 7 evening (Daniel: "some other zombie types ... armed hostile survivors to be hiding in the mines ... with
## evidence that they've been surviving there (a fire, clothing hanging to dry, trash) ... melee weapons and the
## occasional low end firearm ... entire floors of survivors deeper into the mine with better equipment").
##
## Survivor camps (`camp`, called from MapBuilder.mine_floor): from floor 3 a floor may have a small camp in a
## quiet corner: a campfire, a tent or bedrolls, washing hung on a line, bottles and junk about, and a stash crate.
## Two to four scavengers live there: knives, pipes and bats, now and then an old pistol. Below floor 20 some floors
## belong to survivors outright: two or three camps, five to nine of them with better guns and armour and a camp
## boss, and few infected. People's gunfire draws the infected, as everywhere.
## New infected (mine bands): Miners (hard hats, tough, coal and ore in their pockets) in the worked mine, and
## Bloaters (slow, swollen; they burst into a pool of acid when they go down) from floor 11.

const ENEMIES := {
	"scavenger": {"name": "Scavenger", "human": true, "grimy": true, "hp": 85, "wander_speed": 14.0, "chase_speed": 44.0, "sight": 104.0, "damage": 12, "xp": 18, "ai": "walker",
		"telegraph": 0.38,
		"looks": {"shirt": ["#5a4a3a", "#4a4a40", "#3a3a3a", "#5a5040"], "pants": ["#3a3430", "#2a2a2a", "#4a4030"], "shirt_style": ["Hoodie", "Jacket", "T-Shirt"],
			"acc": ["Beanie", "Bandana", "None", "None"], "acc_color": ["#4a3a2a", "#2a2a2a", "#6a5a3a"]},
		"drops": [["scrap", 0.25], ["cloth", 0.2], ["canned_beans", 0.15], ["bandage", 0.1], ["water_bottle", 0.1]]},
	"scav_shooter": {"name": "Scavenger with a Pistol", "human": true, "grimy": true, "hp": 75, "wander_speed": 12.0, "chase_speed": 36.0, "sight": 120.0, "damage": 10, "xp": 22, "ai": "gunner",
		"gun": {"dmg": 9, "cd": 1.15, "range": 110.0, "speed": 230.0, "mag": 6, "reload": 2.6, "spread": 0.12, "n": 1},
		"looks": {"shirt": ["#4a4a40", "#5a4a3a", "#3a3a30"], "pants": ["#3a3430", "#2a2a2a"], "shirt_style": ["Jacket", "Hoodie"], "acc": ["Cap", "Beanie", "None"], "acc_color": ["#3a3a30", "#4a3a2a"]},
		"drops": [["ammo_22lr", 0.4], ["ammo_9mm", 0.25], ["canned_beans", 0.12]]},
	"scav_veteran": {"name": "Tunnel Veteran", "human": true, "grimy": true, "hp": 210, "wander_speed": 14.0, "chase_speed": 46.0, "sight": 118.0, "damage": 22, "xp": 48, "ai": "walker",
		"telegraph": 0.34, "armor": 0.12,
		"looks": {"shirt": ["#3a3a30", "#2a2a2a", "#4a3a2a"], "pants": ["#2a2a2a", "#3a3020"], "shirt_style": ["Vest", "Jacket"], "acc": ["Bandana", "Beanie"], "acc_color": ["#2a2a2a", "#5a2a2a"]},
		"drops": [["med_kit", 0.08], ["scrap", 0.4], ["precision_parts", 0.04], ["canned_beans", 0.2]]},
	"scav_rifleman": {"name": "Tunnel Rifleman", "human": true, "grimy": true, "hp": 140, "wander_speed": 12.0, "chase_speed": 38.0, "sight": 150.0, "damage": 12, "xp": 46, "ai": "gunner",
		"armor": 0.08, "gun": {"dmg": 17, "cd": 1.0, "range": 150.0, "speed": 300.0, "mag": 5, "reload": 2.4, "spread": 0.05, "n": 1},
		"looks": {"shirt": ["#3a4030", "#2a2a2a", "#4a4a3a"], "pants": ["#2a2a2a", "#3a3a2a"], "shirt_style": ["Jacket", "Vest"], "acc": ["Cap", "Beanie"], "acc_color": ["#2a2a2a", "#3a4030"]},
		"drops": [["ammo_308", 0.4], ["ammo_556", 0.3], ["gunpowder", 0.15]]},
	"scav_boss": {"name": "Camp Boss", "human": true, "grimy": true, "hp": 420, "wander_speed": 12.0, "chase_speed": 40.0, "sight": 150.0, "damage": 20, "xp": 110, "ai": "gunner",
		"armor": 0.15, "gun": {"dmg": 9, "cd": 1.1, "range": 96.0, "speed": 240.0, "mag": 4, "reload": 2.8, "spread": 0.22, "n": 5},
		"looks": {"shirt": ["#1e1e22"], "pants": ["#2a2a2a"], "shirt_style": ["Vest"], "acc": ["Bandana"], "acc_color": ["#7a2a2a"], "hair_style": ["Long", "Buzz"]},
		"drops": [["buckshot", 0.7], ["med_kit", 0.3], ["gold_bar", 0.15], ["precision_parts", 0.15]]},
}
const INFECTED := {
	"miner": {"name": "Miner", "hp": 80, "wander_speed": 12.0, "chase_speed": 32.0, "sight": 90.0, "damage": 18, "xp": 10, "ai": "walker",
		"looks": {"skin": ["#8a9a7a", "#7f8f70", "#94a080"], "shirt": ["#5a5a5a", "#4a4a40", "#6a5a3a"], "pants": ["#3a3a40", "#2a2a30"], "bodies": [0, 2, 4], "extra": "worker"},
		"drops": [["coal", 0.3], ["copper_ore", 0.12], ["iron_ore", 0.06]]},
	"bloater": {"name": "Bloater", "hp": 150, "wander_speed": 10.0, "chase_speed": 22.0, "sight": 80.0, "damage": 20, "xp": 16, "ai": "walker",
		"burst": true, "immune": ["corrode"],
		"looks": {"skin": ["#9aae5a", "#a8b860", "#8ea050"], "shirt": ["#6a6a4a", "#5a4a3a"], "pants": ["#3a3a2a"], "bodies": [3, 6], "scale": 1.4, "extra": "drool"},
		"drops": [["spitter_gland", 0.2], ["rotten_flesh", 0.3]]},
}
const CAMP_FROM := 3            # first floor a camp can turn up on
const CAMP_CHANCE := 0.13       # floors 3-20
const DEEP_CAMP_CHANCE := 0.08  # deeper floors, a single camp
const HOLD_CHANCE := 0.12       # deeper floors held by survivors

static func register(d) -> void:
	for id in ENEMIES:
		var e: Dictionary = ENEMIES[id].duplicate(true)
		e.look = d.enemies.shambler.look.duplicate(true)
		e.look.infected = false
		e.look.erase("sprite")
		e.drops = e.drops.filter(func(dr): return d.items.has(dr[0]))
		d.enemies[id] = e
	for id in INFECTED:
		var e2: Dictionary = INFECTED[id].duplicate(true)
		e2.look = d.enemies.shambler.look.duplicate(true)
		e2.drops = e2.drops.filter(func(dr): return d.items.has(dr[0]))
		d.enemies[id] = e2
	# the mine's infected: Miners in the worked mine, Bloaters from the Flooded Works down
	for b in d.mine_bands:
		var f0: int = int(b.floors[0])
		if f0 <= 20: b.enemies.append({"id": "miner", "w": 4 if f0 <= 10 else 2})
		if f0 >= 11: b.enemies.append({"id": "bloater", "w": 1 if f0 <= 20 else 2})

## Survivors on this floor? Picks the camp (or the whole floor) and places it. Returns the note shown on arrival.
static func camp(m: GameMap, r: RandomNumberGenerator, entry: Vector2i) -> String:
	var fl: int = m.floor_n
	if fl < CAMP_FROM or fl % 10 == 0 or fl == 1: return ""
	var hold: bool = fl > 20 and r.randf() < HOLD_CHANCE
	if not hold and r.randf() >= (CAMP_CHANCE if fl <= 20 else DEEP_CAMP_CHANCE): return ""
	var n_camps := r.randi_range(2, 3) if hold else 1
	var made := 0
	for i in n_camps:
		# a camp with its washing out needs a 5 x 6 clearing; without, 5 x 4 will do
		if _one_camp(m, r, entry, fl, hold, i == 0 and hold, 6) or _one_camp(m, r, entry, fl, hold, i == 0 and hold, 4): made += 1
	if made == 0: return ""
	if hold:
		# their floor: the infected mostly cleared out
		m.spawns = m.spawns.filter(func(s): return Data.enemies.get(str(s.type), {}).get("human", false) or r.randf() < 0.25)
		return "Voices echo off the rock, and the smell of cooking. People have made this floor their own."
	return "Woodsmoke. Someone's been living down here."

static func _one_camp(m: GameMap, r: RandomNumberGenerator, entry: Vector2i, fl: int, deep: bool, boss: bool, rows := 6) -> bool:
	# a 5 x 6 patch of floor with nothing standing on it, well away from the way in
	var cands: Array = m.floor_tiles.filter(func(t): return absi(t.x - entry.x) + absi(t.y - entry.y) > 10)
	cands.shuffle()
	for c in cands:
		var ok := true
		var cells := []
		for dy in rows:
			for dx in 5:
				var t := Vector2i(c.x + dx, c.y + dy)
				if not m.floor_tiles.has(t) or m.solid_mask[t.y * m.w + t.x]: ok = false; break
				var o = m.objects.get(GameMap.k(t.x, t.y))
				if o != null and not str(o.type) in ["rock"]: ok = false; break
				cells.append(t)
			if not ok: break
		if not ok: continue
		# camps on the same floor keep a good distance apart
		var others: Array = m.get_meta("camp_spots", [])
		if others.any(func(o): return absi(int(o.x) - c.x) + absi(int(o.y) - c.y) < 12): continue
		if m.spawns.any(func(s): return absi(int(s.x) - c.x - 2) + absi(int(s.y) - c.y - 2) < 3 and not Data.enemies.get(str(s.type), {}).get("human", false)): continue
		for t in cells:
			m.remove_obj(t.x, t.y)
			m.decor.erase(GameMap.k(t.x, t.y))
		# the fire in the middle (it lights the camp), a tent or bedrolls behind it, washing on a line, junk about
		others.append(c)
		m.set_meta("camp_spots", others)
		var fire := Vector2i(c.x + 2, c.y + 2)
		var fire_solid := MapBuilder._mine_block_ok(m, [fire], entry)
		m.dress_floor.append({"n": "mine_" + ("cookpot" if r.randf() < 0.5 else "campfire"), "x": fire.x, "y": fire.y, "solid": fire_solid, "w": 1})
		if fire_solid: m.solid_mask[fire.y * m.w + fire.x] = 1
		m.lights.append({"x": fire.x, "y": fire.y, "r": 70})
		var tent_cells := [Vector2i(c.x + 1, c.y), Vector2i(c.x + 2, c.y), Vector2i(c.x + 3, c.y)]
		if r.randf() < 0.6 and MapBuilder._mine_block_ok(m, tent_cells, entry):
			m.dress_floor.append({"n": "mine_tent" if r.randf() < 0.6 else "mine_tent_blue", "x": c.x + 1, "y": c.y, "solid": true, "w": 3})
			for dx in 3: m.solid_mask[c.y * m.w + c.x + 1 + dx] = 1
		else:
			m.dress_floor.append({"n": "mine_sleeping_bag", "x": c.x, "y": c.y + 1, "solid": false, "w": 1})
			m.dress_floor.append({"n": "mine_sleeping_bag_2", "x": c.x + 4, "y": c.y + 1, "solid": false, "w": 1})
		# the washing hangs below the fire, clear of it (the line is 4 tiles wide and 3 tall)
		if rows >= 6: m.add_obj(c.x + 1, c.y + 5, "laundry_line" if r.randf() < 0.5 else "laundry_line_2")
		for t in [Vector2i(c.x, c.y + rows - 2), Vector2i(c.x + 4, c.y + 1), Vector2i(c.x, c.y + 3)]:
			m.decor[GameMap.k(t.x, t.y)] = ["lz_bottles", "lz_bottle", "lz_rope", "dirt_pile"][r.randi() % 4]
		m.dress_floor.append({"n": "mine_" + ["backpack", "backpack_2", "tire"][r.randi() % 3], "x": c.x + 4, "y": c.y, "solid": false, "w": 1})
		m.add_obj(c.x, c.y, "supply_crate", {"quality": clampf(fl / 30.0, 0.1, 0.9), "loot": ["home", "garage", "military"] if deep else ["home", "garage"]})
		# the people
		var who: Array
		if deep: who = ["scav_veteran", "scav_rifleman", "scav_shooter", "scavenger", "scav_veteran"]
		else: who = ["scavenger", "scavenger", "scav_shooter", "scavenger"]
		var n := r.randi_range(2, 4) if not deep else r.randi_range(3, 4)
		var spots := [Vector2i(c.x + 1, c.y + 2), Vector2i(c.x + 3, c.y + 2), Vector2i(c.x + 2, c.y + 3), Vector2i(c.x + 4, c.y + 2), Vector2i(c.x, c.y + 2)]
		for i in n:
			var s: Vector2i = spots[i]
			var ty: String = who[r.randi() % who.size()]
			if boss and i == 0: ty = "scav_boss"
			elif not deep and ty == "scav_shooter" and r.randf() < 0.5: ty = "scavenger"      # guns stay the odd one out up top
			m.spawns.append({"x": s.x, "y": s.y, "type": ty})
		return true
	return false

## A Bloater goes down: a pool of acid where it stood.
static func burst(e: Dictionary, w) -> void:
	w.cb.add_fire(e.pos, 28.0, 6.0, 5.0, "acid")
	w.burst(e.pos + Vector2(0, -8), Color("#9ab040"), 18)
	Sfx.play("splash")
