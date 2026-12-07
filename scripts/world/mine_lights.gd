class_name MineLights
## Dec 7 (Daniel: "change [the glowing crystals] to animated lanterns or torches? Perhaps no light at all on some
## floors (randomly) so the player has to rely on the subtle light that emanates from the player character or use a
## flashlight / mining helmet with a light on it").
## - Lit floors: torches and hanging lanterns on the rock faces (`MapBuilder._mine_details`, animated decor
##   `mine/wall_torch_f*`, `mine/wall_lantern_f*`) and a few camping lanterns standing on the floor (`mine_lamp`).
## - Pitch-dark floors (`Balance.mining.dark_chance`, never floor 1, a lift floor or a boss floor): nothing burning
##   but a survivors' fire. Darker than other floors (`WorldView.darkness_level`) and your own glow is small; a
##   lamp on your hat (Hard Hat, Padded Hard Hat, Firefighter's Helmet, The Lighthouse) or the Flashlight's beam
##   are how you see. Jo sells both.

## Whether this floor is pitch dark today (its own dice, so the rest of the floor comes out as it would).
static func pitch_dark(floor_n: int, world_seed: int, day: int) -> bool:
	var M: Dictionary = Balance.mining
	if floor_n < int(M.get("dark_from", 2)) or floor_n % int(M.lift_every) == 0 or floor_n == 1: return false
	if DeepMine.boss_due(floor_n): return false
	var r := RandomNumberGenerator.new()
	r.seed = hash([world_seed, floor_n, day, "dark"])
	return r.randf() < float(M.get("dark_chance", 0.22))

## Camping lanterns stood about the floor, well apart, none by the way in.
static func lamps(m: GameMap, r: RandomNumberGenerator, entry: Vector2i) -> void:
	if m.get_meta("pitch_dark", false): return
	var want := clampi(m.floor_tiles.size() / 140, 2, 6)
	var open := m.floor_tiles.filter(func(t): return absi(t.x - entry.x) + absi(t.y - entry.y) > 4 and not m.objects.has(GameMap.k(t.x, t.y)) \
		and not m.solid_mask[t.y * m.w + t.x])
	open.shuffle()
	var put := []
	for t: Vector2i in open:
		if put.size() >= want: break
		if put.any(func(p): return absi(p.x - t.x) + absi(p.y - t.y) < 9): continue
		if m.lights.any(func(l): return absi(int(l.x) - t.x) + absi(int(l.y) - t.y) < 5): continue
		m.add_obj(t.x, t.y, "mine_lamp")
		m.decor.erase(GameMap.k(t.x, t.y))
		put.append(t)

## Does the player carry their own light (a lamp on the hat, or a flashlight in the pack)?
static func has_light() -> bool:
	if Game.state.is_empty(): return false
	if Game.gear_total().fx.get("light", false): return true
	return Game.count_item("flashlight") > 0

static func register(d) -> void:
	d.obj_defs["mine_lamp"] = {"solid": false, "fixture": true, "light": 48, "name": "Lantern"}
	# Jo keeps a couple of lights for anyone going down the mine
	if d.shops.has("workshop"):
		d.shops.workshop.stock.append({"id": "flashlight", "price": 450})
		d.shops.workshop.stock.append({"id": "hard_hat", "price": 900})
