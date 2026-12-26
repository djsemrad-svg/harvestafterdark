class_name FarmCave
extends RefCounted
## Roadmap 12 (Dec 21): the hidden cave behind the old pines at the back of the farm. Daniel: the pines take a
## tier 3 (silver) axe and look bigger than other trees (art: tools/cave_pine_art.py); a small cave for now.
## Inside: the previous owner's cache (once, in a crate), their journal page on a post, and Hollowroot, a rare
## healing root that grows back 30 days after you pick it. Dec 21 (Daniel: "only limezu assets"): every picture in
## here is LimeZu (tools/farm_cave_art.py): the cliff walls, the dirt floor and the camping props.
## Later (roadmap 12b): the boarded-up tunnel at the back can become the start of the shortcut network.

const ID := "farm_cave"
const NAME := "Old Pine Cave"
const LAYOUT := "farm_cave_v2"
const W := 22
const H := 15
const HERB := Vector2i(16, 4)            # under the crack of daylight at the back
const HERB_DAYS := 30
const HERB_ITEM := "hollowroot"
const ENTRY := Vector2i(10, 13)          # just inside the mouth
## The mouth on the farm: the two open tiles at the foot of the rock cave picture.
const MOUTH := [Vector2i(63, 9), Vector2i(64, 9)]
const CACHE := [["silver_bar", 3], ["gold_bar", 1], ["antibiotics", 2], ["bandage", 4], ["canned_beans", 4], ["jerky", 3],
	["quality_fertilizer", 10], ["ammo_9mm", 30], ["flashlight", 1], ["hollowroot", 1]]
const JOURNAL := [
	"A page torn from a notebook, pinned to the rock with a nail. The handwriting is neat, then less neat.",
	"\"The pines out front were my grandfather's. He said never cut them, and I never did. Best door a cave ever had.\"",
	"\"Root grows where the light comes through the roof. One a month, if you leave it be. It closed my leg up in two days when nothing else would.\"",
	"\"I left what I could spare in the chest. If you're reading this, it's yours. The farm too, I suppose.\"",
	"\"The old tunnel at the back runs further than you'd think. I boarded it up after the noises started. Don't open it unless you mean to.\"",
]

static func register(d) -> void:
	d.def_item(HERB_ITEM, {"name": "Hollowroot", "cat": "forage", "price": 450, "stack": 99,
		"edible": {"hunger": 6, "thirst": 4, "energy": 60, "hp": 100},
		"desc": "A pale, knotted root that grows in the farm's hidden cave, where daylight slips through the roof. Heals fully. Grows back 30 days after it's picked.",
		"icon": {"s": "leaf", "c": "#d9c48a"}})
	d.obj_defs["cave_journal"] = {"solid": true, "fixture": true, "name": "Journal Page"}
	d.obj_defs["cave_herb"] = {"solid": false, "fixture": true, "name": "Hollowroot"}
	d.obj_defs["boarded_tunnel"] = {"solid": true, "fixture": true, "w": 2, "name": "Boarded-Up Tunnel"}
	d.obj_defs["cave_cache"] = {"solid": true, "fixture": true, "storage": 24, "name": "Old Crates", "w": 2}
	for t in ["cave_campfire", "cave_bedroll", "cave_lantern", "cave_backpack", "cave_logs", "cave_barrel",
			"cave_rock_0", "cave_rock_1", "cave_rock_2", "cave_rock_3", "cave_mush_0", "cave_mush_1"]:
		d.obj_defs[t] = {"solid": not t in ["cave_bedroll", "cave_mush_0", "cave_mush_1"], "fixture": true}
	d.location_names[ID] = NAME
	for r in d.regions:
		if r.id == "homestead" and not r.maps.has(ID): r.maps.append(ID)

## The cave itself. Built fresh each load; what you take or leave is kept in maps_dyn like any other map.
static func build() -> GameMap:
	var m := GameMap.new(ID, W, H, "mwall7")
	m.indoor = true; m.mine = true; m.dark = true
	m.floor_n = 0; m.band = Data.mine_bands[0]
	m.layout = LAYOUT
	m.mood = "cold"
	var open := [Rect2i(8, 9, 6, 5), Rect2i(5, 5, 12, 5), Rect2i(3, 3, 6, 4), Rect2i(12, 2, 6, 4), Rect2i(16, 6, 3, 3), Rect2i(9, 13, 4, 1)]
	var tiles := []
	for r in open:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if m.tile_at(x, y) != "mfloor7":
					m.set_tile(x, y, "mfloor7")
					tiles.append(Vector2i(x, y))
	m.floor_tiles = tiles
	m.entry = ENTRY
	m.warps.append({"x": 9, "y": 14, "w": 4, "h": 1, "to": "homestead", "tx": MOUTH[0].x, "ty": MOUTH[0].y, "dir": "down"})
	# the old owner's corner: crates, a bedroll, a lantern, the fire, the note on its post
	m.add_obj(3, 3, "cave_cache", {"items": cache_items(), "w": 2})
	m.add_obj(5, 3, "cave_bedroll")
	m.add_obj(7, 3, "cave_journal")
	m.add_obj(6, 6, "cave_campfire")
	m.add_obj(3, 5, "cave_lantern")
	m.add_obj(3, 6, "cave_barrel")
	m.add_obj(4, 6, "cave_backpack")
	m.add_obj(8, 5, "cave_logs")
	# the tunnel and the root at the back
	m.add_obj(13, 2, "boarded_tunnel", {"w": 2, "text": "Boards nailed across an old tunnel. Cold air whistles through the gaps."})
	m.add_obj(HERB.x, HERB.y, "cave_herb")
	m.add_obj(17, 3, "cave_mush_1"); m.add_obj(15, 2, "cave_mush_0")
	for r in [[17, 7, 0], [18, 8, 2], [16, 9, 1], [5, 9, 3], [12, 7, 0]]:
		m.add_obj(r[0], r[1], "cave_rock_%d" % r[2])
	m.add_obj(10, 6, "cave_mush_0")
	for d in [[4, 4, "lz_moss_1"], [13, 6, "lz_puddle"], [9, 4, "lz_moss_2"], [17, 5, "lz_moss_1"], [11, 10, "lz_mound_2"], [6, 8, "lz_bottle"], [15, 8, "lz_mound_1"], [12, 12, "lz_rope"], [7, 7, "lz_bottles"]]:
		m.decor[GameMap.k(d[0], d[1])] = d[2]
	m.lights = [{"x": 6, "y": 6, "r": 72}, {"x": 3, "y": 5, "r": 40}, {"x": 16, "y": 4, "r": 46}, {"x": 11, "y": 11, "r": 50}]
	return m

static func cache_items() -> Array:
	var out := []
	for c in CACHE:
		if Data.items.has(c[0]): out.append({"id": c[0], "qty": c[1]})
	return out

## The farm side: the old pines are two tiles wide (no gaps), and the cave mouth can be walked into once you reach it.
## Safe to run on every load; fixes older saves too.
static func setup_farm(m: GameMap) -> void:
	if m == null: return
	for i in MapBuilder.HOME_CAVE_TREES.size():
		var at: Vector2i = MapBuilder.HOME_CAVE_TREES[i]
		var o = m.objects.get(GameMap.k(at.x, at.y))
		if o != null and str(o.type) == "cave_pine" and int(o.get("w", 1)) != 2:
			var keep: Dictionary = o.duplicate()
			m.remove_obj(at.x, at.y)
			var right = m.objects.get(GameMap.k(at.x + 1, at.y))
			if right != null and right.type != "part" and not Data.obj_defs.get(str(right.type), {}).get("fixture", false):
				m.remove_obj(at.x + 1, at.y)      # a weed or twig grown between them
			keep.w = 2
			keep.v = i % 4
			m.add_obj(at.x, at.y, "cave_pine", keep)
	var cave = m.get_obj(MapBuilder.HOME_CAVE.x, MapBuilder.HOME_CAVE.y)
	if cave == null or str(cave.type) != "rock_cave": return
	for t in MOUTH:
		var p = m.objects.get(GameMap.k(t.x, t.y))
		if p != null and p.type == "part": p.walk = true
	if not m.warps.any(func(w): return w.get("to", "") == ID):
		m.warps.append({"x": MOUTH[0].x, "y": MOUTH[0].y, "w": MOUTH.size(), "h": 1, "to": ID, "tx": ENTRY.x, "ty": ENTRY.y, "dir": "up"})

## Called for every object you use. True when the cave handled it.
static func interact(o: Dictionary) -> bool:
	match str(o.type):
		"cave_journal":
			if not o.has("pages"): Game.state.flags["farm_cave_journal"] = true
			Game.ui.dialogue("", o.get("pages", JOURNAL))      # other notes on posts carry their own pages (Countryside)
			return true
		"boarded_tunnel":
			Game.ui.say("", str(o.text))
			return true
		"cave_herb":
			if not Game.can_fit(HERB_ITEM, 1):
				Game.toast("Your inventory is full.", "", "warn")
				return true
			Game.map.remove_obj(int(o.x), int(o.y))
			Game.add_item(HERB_ITEM, 1)
			Game.player.pick_t = 0.0
			Game.add_xp("foraging", 12)
			Game.state.flags["farm_cave_herb_day"] = int(Game.state.day)
			Game.toast("Hollowroot. It should grow back in %d days." % HERB_DAYS, HERB_ITEM, "gold")
			Sfx.play("pickup")
			return true
	return false

## Each morning: the root grows back once 30 days have passed since it was picked.
static func daily(maps: Dictionary) -> void:
	var m: GameMap = maps.get(ID)
	if m == null: return
	var picked := int(Game.state.flags.get("farm_cave_herb_day", -1))
	if picked < 0 or int(Game.state.day) - picked < HERB_DAYS: return
	if m.objects.has(GameMap.k(HERB.x, HERB.y)): return
	m.add_obj(HERB.x, HERB.y, "cave_herb")
	Game.state.flags.erase("farm_cave_herb_day")

## The first time you step inside.
static func entered() -> void:
	if Game.state.flags.get("farm_cave_found", false): return
	Game.state.flags["farm_cave_found"] = true
	Game.toast("You found the %s." % NAME, "", "gold")
