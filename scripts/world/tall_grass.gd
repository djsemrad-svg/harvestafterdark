class_name TallGrass
## Dec 7 (Daniel: "now that we have tall grass sounds, can we add tall grass into the game? maybe something that
## subtly animates as a player is walking through. Can also be swiped down with a scythe ... small percent chance of
## dropping seeds or fiber").
## Patches of tall grass in the wild places and round the edges of the farm. You walk through it (it isn't solid):
## it sways as anyone passes, your footsteps rustle, and crouching in it makes you hard to spot. The scythe cuts it:
## now and then fiber, rarely a packet of seeds in season, and hay for your feeders if you keep animals.
## It spreads a little each morning (not in winter) up to a cap per map. Pictures: tools/tall_grass_art.py.

## map id -> how many tufts it can hold
const CAP := {"homestead": 60, "hollow": 150, "riverlands": 220, "mountain": 110, "coast": 50, "residential": 80, "industrial": 45,
	"highlands": 60, "halvorsen": 70, "dry_creek": 35}
const GROUND := ["grass", "grass2", "grass3", "grass_dark", "dirt"]
const REPLACES := ["weeds", "twig", "grass_tuft"]      # tall grass grows over these
const FIBER_CHANCE := 0.25
const SEED_CHANCE := 0.04
const HAY_CHANCE := 0.4          # with animals: a little hay goes to your feeders (more with a Hay Silo)
const HIDE_MULT := 0.75          # standing in tall grass: the infected notice you from 3/4 as far
const CROUCH_HIDE_MULT := 0.5    # crouching in it: half as far (on top of crouching itself)

static var rustle := {}          # "x,y" -> seconds of sway left (pictures only, not saved)

static func is_grass(m: GameMap, x: int, y: int) -> bool:
	var o = m.objects.get(GameMap.k(x, y)) if m != null else null
	return o != null and str(o.type) == "tall_grass"

## On load: plant the starting patches in maps that were built fresh (a map loaded from the save keeps its grass,
## cut or grown, as it was).
static func setup(maps: Dictionary) -> void:
	rustle.clear()
	for mid in CAP:
		if not maps.has(mid): continue
		var m: GameMap = maps[mid]
		var saved: bool = Game.state.get("maps_dyn", {}).has(mid) and Game.state.maps_dyn[mid].get("objects") is Dictionary
		if saved and Game.state.flags.get("tgrass_" + mid, false): continue
		if _count(m) > 0: continue
		_plant(m, int(Game.state.get("seed", 1)) + hash(mid))
		Game.state.flags["tgrass_" + mid] = true

static func _count(m: GameMap) -> int:
	var n := 0
	for k in m.objects:
		if str(m.objects[k].type) == "tall_grass": n += 1
	return n

static func ok_spot(m: GameMap, x: int, y: int) -> bool:
	if x < 1 or y < 1 or x >= m.w - 1 or y >= m.h - 1: return false
	var tl := str(m.tile_at(x, y))
	if not (tl.begins_with("grass") or tl == "dirt") or m.solid_mask[y * m.w + x] or m.is_ramp(x, y): return false
	var here = m.objects.get(GameMap.k(x, y))
	if (here != null and not str(here.type) in REPLACES) or m.soil.has(GameMap.k(x, y)): return false
	if m.id == "town" or m.is_clear(x, y): return false
	for wp in m.warps:
		if x >= int(wp.x) - 2 and x <= int(wp.x) + int(wp.get("w", 1)) + 1 and y >= int(wp.y) - 2 and y <= int(wp.y) + int(wp.get("h", 1)) + 1: return false
	for st in m.structures:
		if x >= int(st.x) - 2 and x < int(st.x) + int(st.w) + 2 and y >= int(st.y) - 1 and y < int(st.y) + int(st.h) + 3: return false
	# nothing anyone built or placed nearby (fences, machines, beds): grass keeps to the wild
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var o = m.objects.get(GameMap.k(x + dx, y + dy))
			if o != null and not Terrain.NATURAL.has(str(o.type)) and str(o.type) != "tall_grass": return false
	return true

static func _plant(m: GameMap, seed_n: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_n
	var cap: int = CAP[m.id]
	var n := 0
	var tries := 0
	while n < int(cap * 0.7) and tries < 400:
		tries += 1
		var at := Vector2i(rr.randi_range(1, m.w - 2), rr.randi_range(1, m.h - 2))
		if m.id == "homestead" and not _farm_edge(m, at): continue
		if not ok_spot(m, at.x, at.y): continue
		# a patch: a short wander from the first tuft
		var size := rr.randi_range(8, 16)
		var p := at
		for i in size * 2:
			if n >= cap: break
			if ok_spot(m, p.x, p.y):
				m.remove_obj(p.x, p.y)
				m.add_obj(p.x, p.y, "tall_grass", {"v": rr.randi_range(0, 3)})
				n += 1
			p += [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rr.randi_range(0, 3)]

## On the farm, only out toward the edges: the middle is for your fields.
static func _farm_edge(m: GameMap, at: Vector2i) -> bool:
	return at.x < 9 or at.x > m.w - 10 or at.y > m.h - 8

## Each morning (not in winter): a few new tufts beside the old ones, up to the map's cap.
static func daily(maps: Dictionary) -> void:
	if Game.season() == "winter": return
	for mid in CAP:
		if not maps.has(mid): continue
		var m: GameMap = maps[mid]
		var have := []
		for k in m.objects:
			if str(m.objects[k].type) == "tall_grass": have.append(m.objects[k])
		if have.size() >= int(CAP[mid]): continue
		if have.is_empty():
			if Game.rng.randf() < 0.15: _plant(m, Game.rng.randi())      # it comes back now and then
			continue
		for i in mini(6, int(CAP[mid]) - have.size()):
			var o: Dictionary = have[Game.rng.randi() % have.size()]
			var d: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][Game.rng.randi_range(0, 3)]
			var x := int(o.x) + d.x
			var y := int(o.y) + d.y
			if mid == "homestead" and not _farm_edge(m, Vector2i(x, y)): continue
			if ok_spot(m, x, y):
				m.remove_obj(x, y)
				m.add_obj(x, y, "tall_grass", {"v": Game.rng.randi_range(0, 3)})

## Cut with the scythe: the little things it might give.
static func cut(at: Vector2, w) -> void:
	var rng: RandomNumberGenerator = Game.rng
	if rng.randf() < FIBER_CHANCE: w.spawn_drop("fiber", 1, at)
	if rng.randf() < SEED_CHANCE:
		var seeds := []
		for id in Data.items:
			var it: Dictionary = Data.items[id]
			if str(it.get("cat", "")) == "seed" and Data.crops.has(str(it.get("crop", ""))) and Data.crops[it.crop].get("seasons", []).has(Game.season()):
				seeds.append(id)
		if not seeds.is_empty(): w.spawn_drop(seeds[rng.randi() % seeds.size()], 1, at)
	if not Game.state.get("buildings", []).is_empty():
		var silo = Game.maps.homestead.objects.values().any(func(q): return q.type == "hay_silo")
		if rng.randf() < (HAY_CHANCE * 1.5 if silo else HAY_CHANCE) and not Game.store_hay(1):
			w.spawn_drop("hay", 1, at)

## Anyone walking through sets the tufts round their feet swaying.
static func brush(m: GameMap, pos: Vector2) -> void:
	var t := Vector2i(int(pos.x) / 16, int(pos.y - 2) / 16)
	if is_grass(m, t.x, t.y):
		var key := "%d,%d" % [t.x, t.y]
		if float(rustle.get(key, 0.0)) < 0.5: rustle[key] = 0.9

static func tick(dt: float) -> void:
	for k in rustle.keys():
		rustle[k] = float(rustle[k]) - dt
		if float(rustle[k]) <= 0.0: rustle.erase(k)

## The sway for a tuft: a slow breeze always, a quick shiver after someone brushes through.
static func sway(x: int, y: int, t: float) -> float:
	var s := sin(t * 1.3 + x * 0.7 + y * 0.4) * 0.06
	var r := float(rustle.get("%d,%d" % [x, y], 0.0))
	if r > 0.0: s += sin(r * 22.0) * 0.32 * r
	return s
