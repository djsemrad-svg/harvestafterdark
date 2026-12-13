class_name Detector
extends RefCounted
## The Metal Detector (Nov 30, Daniel's design). Things lie buried on outdoor maps (Game.state.buried, a few per
## map, topped up each morning). With the detector in your hand it beeps, faster the closer you are; step within a
## tile of something and it pings and marks the ground with a little flag (object "detector_mark"). Dig the flag up
## with your hoe: junk, ore and bars by rarity, coins, ammo, now and then a weapon, relics, gems, or a buried
## infected that claws its way out.

const MAPS := ["homestead", "mountain", "residential", "industrial", "riverlands", "halvorsen", "dry_creek", "coast", "hollow", "highlands"]
const PER_TILES := 700        # one buried thing per this many tiles of map, between MIN and MAX
const MIN := 3
const MAX := 9
const RANGE := 8.0            # tiles: it starts beeping this far away
const PING := 1.5             # tiles: close enough to ping and mark the spot
const GROUND := ["grass", "dirt", "sand", "farmland"]

# what comes up: [kind, weight]
const TABLE := [["junk", 26], ["common", 22], ["coins", 9], ["ammo", 9], ["relic", 9], ["uncommon", 11], ["gem", 4], ["rare", 4.5],
	["zombie", 3.5], ["weapon", 1.5], ["ultra", 0.6]]
const POOLS := {
	"junk": [["old_can", 1, 1], ["bent_fork", 1, 1], ["rusty_food_tin", 1, 1], ["dead_battery", 1, 1], ["broken_glasses", 1, 1], ["empty_bottle", 1, 1], ["torn_boot", 1, 1]],
	"common": [["stone", 3, 6], ["clay", 2, 4], ["scrap", 2, 5], ["nails", 5, 12], ["copper_ore", 2, 4], ["iron_ore", 1, 3], ["coal", 2, 4], ["copper_wire", 1, 3]],
	"uncommon": [["silver_ore", 1, 3], ["gold_ore", 1, 2], ["copper_bar", 1, 2], ["iron_bar", 1, 2], ["tin_ore", 2, 4], ["lead_ore", 2, 4], ["quartz", 1, 2], ["unusual_stone", 1, 1]],
	"rare": [["silver_bar", 1, 2], ["gold_bar", 1, 1], ["rare_unusual_stone", 1, 1], ["steel_bar", 1, 2], ["precision_parts", 1, 1]],
	"ultra": [["diamond", 1, 1], ["aurium_ore", 1, 2], ["epic_unusual_stone", 1, 1], ["legendary_unusual_stone", 1, 1]],
	"gem": [["amethyst", 1, 1], ["topaz", 1, 1], ["garnet", 1, 1], ["jade", 1, 1], ["emerald", 1, 1], ["ruby", 1, 1], ["sapphire", 1, 1], ["opal", 1, 1], ["peridot", 1, 1], ["citrine", 1, 1], ["aquamarine", 1, 1], ["onyx", 1, 1]],
	"ammo": [["ammo_9mm", 6, 15], ["ammo_22lr", 8, 20], ["buckshot", 4, 10], ["ammo_45acp", 5, 12], ["ammo_556", 5, 12], ["arrow", 4, 10]],
}

static func st() -> Dictionary:
	if not Game.state.has("buried"): Game.state.buried = {}
	return Game.state.buried

static func spots(mid: String) -> Dictionary:
	var b := st()
	if not b.has(mid): b[mid] = {}
	return b[mid]

static func _digable(m: GameMap, x: int, y: int) -> bool:
	if not m.in_bounds(x, y) or m.is_solid(x, y) or m.get_obj(x, y) != null or m.structure_at(x, y) != null: return false
	if m.soil.has(GameMap.k(x, y)) or m.is_ramp(x, y): return false
	if not str(m.tile_at(x, y)) in GROUND: return false
	for w in m.warps:
		if Rect2i(int(w.x) - 2, int(w.y) - 2, int(w.get("w", 1)) + 4, int(w.get("h", 1)) + 4).has_point(Vector2i(x, y)): return false
	return true

## Each morning: top every map up to its share of buried things (new ones in fresh spots).
static func morning(maps: Dictionary, r: RandomNumberGenerator) -> void:
	for mid in MAPS:
		var m: GameMap = maps.get(mid)
		if m == null: continue
		var have := spots(mid)
		for kk in have.keys():      # something has been built or planted on it since: it's gone
			var p := GameMap.unk(kk)
			if m.get_obj(p.x, p.y) != null and m.get_obj(p.x, p.y).type != "detector_mark": have.erase(kk)
		var want := clampi(m.w * m.h / PER_TILES, MIN, MAX)
		var tries := 0
		while have.size() < want and tries < 300:
			tries += 1
			var x := r.randi_range(1, m.w - 2)
			var y := r.randi_range(1, m.h - 2)
			if _digable(m, x, y) and not have.has(GameMap.k(x, y)):
				have[GameMap.k(x, y)] = {"x": x, "y": y}

## The nearest buried thing on this map to a point (in tiles), or {} if there's none.
static func nearest(m: GameMap, at: Vector2) -> Dictionary:
	var best := {}
	var bd := 1e9
	for kk in spots(m.id):
		var s: Dictionary = spots(m.id)[kk]
		var d := Vector2(int(s.x) + 0.5, int(s.y) + 0.5).distance_to(at)
		if d < bd:
			bd = d
			best = {"x": int(s.x), "y": int(s.y), "d": d}
	return best

## Every frame while the detector is in your hand: beep (faster when closer), and ping and mark the spot when
## you're right on it. Returns the signal strength 0..1 for the meter over your head.
static func tick(dt: float) -> float:
	var p: Dictionary = Game.player
	var s = Game.selected_stack()
	if s == null or s.id != "metal_detector" or Game.map == null or not MAPS.has(Game.map.id):
		p.erase("detect")
		return 0.0
	var at: Vector2 = p.pos / 16.0
	var n := nearest(Game.map, at)
	var strength := 0.0 if n.is_empty() else clampf(1.0 - (float(n.d) - 1.0) / RANGE, 0.0, 1.0)
	var dv: Dictionary = p.get("detect", {"t": 0.0})
	dv.t = float(dv.t) - dt
	dv.s = strength
	p.detect = dv
	if strength <= 0.0: return 0.0
	if float(n.d) <= PING:
		_mark(Game.map, int(n.x), int(n.y))
		return 1.0
	if float(dv.t) <= 0.0:
		Sfx.play("detector_beep")
		dv.t = lerpf(1.1, 0.12, strength)
	return strength

static func _mark(m: GameMap, x: int, y: int) -> void:
	var o = m.get_obj(x, y)
	if o != null and o.type == "detector_mark": return
	if o != null:
		if Terrain.NATURAL.has(str(o.type)): m.remove_obj(int(o.x), int(o.y))
		else: return
	m.add_obj(x, y, "detector_mark", {})
	Sfx.play("detector_ping")
	Game.toast("Ping! Something's buried right here. Dig it up with your hoe.", "metal_detector", "gold")

## The hoe breaks a marked spot: roll what comes up.
static func dig(m: GameMap, x: int, y: int, w) -> void:
	spots(m.id).erase(GameMap.k(x, y))
	var r: RandomNumberGenerator = Game.rng
	var at := Vector2(x * 16 + 8, y * 16 + 8)
	var kind := roll_kind(r)
	match kind:
		"zombie":
			var z: Dictionary = w.spawn_enemy("crawler", x, y)
			z.state = "chase"
			w.burst(at, Color("#6a5236"), 14)
			Game.shake = 0.25
			Game.toast("That wasn't metal. Something buried here claws its way out!", "", "bad")
			return
		"coins":
			var g := r.randi_range(15, 120)
			Game.state.money = int(Game.state.money) + g
			Game.toast("A rusted tin of old coins: %d gold." % g, "", "gold")
			Sfx.play("pickup")
			return
		"relic":
			w.spawn_drop(Relics.dig_pick(r), 1, at)
			return
		"weapon":
			var id := weapon_pick(r)
			if id != "":
				w.spawn_drop(id, 1, at)
				Game.toast("Wrapped in an oilcloth: a %s." % Data.items[id].name, id, "gold")
				return
			kind = "ammo"
	var pool: Array = POOLS.get(kind, POOLS.junk).filter(func(e): return Data.items.has(e[0]))
	if pool.is_empty(): pool = POOLS.junk
	var e: Array = pool[r.randi() % pool.size()]
	w.spawn_drop(e[0], r.randi_range(int(e[1]), int(e[2])), at)
	if kind in ["rare", "ultra", "gem"]:
		Game.toast("Something glints in the dirt!", e[0], "gold")

static func roll_kind(r: RandomNumberGenerator) -> String:
	var tot := 0.0
	for e in TABLE: tot += float(e[1])
	var x := r.randf() * tot
	for e in TABLE:
		x -= float(e[1])
		if x <= 0.0: return e[0]
	return "junk"

## A Normal or Rare weapon (never a legendary or a boss's).
static func weapon_pick(r: RandomNumberGenerator) -> String:
	var list := []
	for id in Data.weapons:
		var wd: Dictionary = Data.weapons[id]
		if str(wd.get("rarity", "")) in ["Normal", "Rare"] and Data.items.has(id) and float(wd.get("price", 0)) > 0:
			list.append(id)
	return "" if list.is_empty() else list[r.randi() % list.size()]
