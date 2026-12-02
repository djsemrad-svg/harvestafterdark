class_name Refugees
extends RefCounted
## The refugees (roadmap item 30, Nov 22). Story thread 3 in design/STORY_OUTLINE.md.
##
## Summer 5: the Voss family comes up the river road in the night. A peace officer holds them at the south end of
## the bridge until the town decides. Talk to Mara Voss: speak up for them (the town warms to them sooner) or keep
## out of it. Either way they're let in, and more follow.
## From then on a camp grows on the river's south bank, east of the bridge: patched tarps, a cookfire, laundry
## lines, tired people in worn clothes, and two peace officers keeping order. It grows a shelter a week.
## Nell, the camp cook, keeps a list of what the camp needs (window "camp"): bring it in like Ruth's ledger.
## Each one finished raises the camp's goodwill and changes something.
## Autumn 10: someone breaks into Hal's store and the town blames the camp. Two things don't fit: a torn Dry Creek
## MC patch behind the store and boot prints heading for the east gate. Autumn 13 on, Ruth holds a town meeting at
## her ledger: clear the camp with the evidence, let it stay under a curfew, or send it away.
## Winter (Nov 30): Nell adds Winter Warmth to her list from autumn 21. If it isn't done by winter 14, two families
## walk out into the snow (goodwill down). If the town sent the camp away, the families winter in tents on the beach
## at Gull Point, with their own short list (Mara's). Winter 30 is the Long Night Supper on the square (Festivals):
## sit at the long table with town and camp for goodwill and friendship.
## Spring 1 of Year 2 (MOVE_DAY) everyone moves into Riverside Row, below the south bank, whatever the town decided.
## How well the Row does depends on the goodwill you built up (see Riverside).
## Kept in state.refugees; camp objects are marked "camp" and rebuilt each morning.

const ARRIVE_DAY := 35        # summer 5
const LET_IN_DAYS := 3        # if nobody speaks for them, the town lets them in after this many days anyway
const THEFT_DAY := 70         # autumn 10
const MEETING_DAY := 73       # autumn 13
const WARM_FROM := 81         # autumn 21: Nell adds Winter Warmth to the list
const COLD_DAY := 104         # winter 14: without it, two families leave in the cold
const MOVE_DAY := 121         # spring 1, Year 2: everyone moves into Riverside Row
const COAST_TARPS := [[57, 34], [61, 34], [65, 34]]     # Gull Point (coast map tiles), if the town sent the camp away
const COAST_FIRE := Vector2i(61, 36)
const COAST_BOARD := Vector2i(56, 37)
const BRAZIERS := [66, 81, 96]     # winter fires between the shelters once Winter Warmth is done
const CAMP := Rect2i(62, 74, 49, 6)      # town tiles: the south bank east of the bridge
const TARPS := [63, 68, 73, 78, 83, 88, 93, 98, 103]     # shelter x positions (3 wide), on row TARP_Y
const TARP_Y := 78
const BONFIRE := Vector2i(80, 75)
const COOKPOT := Vector2i(70, 75)
const BOARD := Vector2i(66, 75)
const LINES_AT := [Vector2i(86, 75), Vector2i(96, 75)]
const BRIDGE := [[56, 76, "up"], [57, 76, "up"], [58, 77, "up"]]     # the family waiting at the south end of the bridge
const BRIDGE_OFFICER := [60, 76, "left"]
const CLUE_PATCH := "clue_patch"       # behind Hal's store
const CLUE_PRINTS := "clue_prints"     # by the east gate

const FAMILY := ["Mara", "Tomas", "Ilse"]
const OFFICERS := ["Officer Dunn", "Officer Reyes-Kahn"]
const COOK := "Nell"

const NEEDS := [
	{"id": "meals", "name": "Warm Meals", "who": "Nell", "desc": "The camp eats one pot a day, mostly beans.",
		"unlock": "The camp eats properly. Nell shares what she cooks: a few seeds from the families' own pockets.",
		"needs": [["cat:cooked", 12]], "goodwill": 15, "give": [["potato_seed", 10], ["snapbean_seed", 10]]},
	{"id": "shelter", "name": "Real Shelter", "who": "Mara", "desc": "Tarps leak, and autumn is coming.",
		"unlock": "The tarps come down and proper tents go up.",
		"needs": [["wood", 60], ["cloth", 15], ["rope", 4]], "goodwill": 15, "give": []},
	{"id": "medicine", "name": "Fever Medicine", "who": "Tomas", "desc": "A fever is going round the shelters.",
		"unlock": "The fever breaks. Tomas gives you a stone he carried all the way from the coast.",
		"needs": [["bandage", 5], ["antibiotics", 2]], "goodwill": 20, "give": [["rare_unusual_stone", 1]]},
	{"id": "work", "name": "Tools to Work", "who": "Mara", "desc": "People want to earn their keep, not wait for rations.",
		"unlock": "Mara opens a swap blanket at the camp board: cheap salvage, and she buys forage.",
		"needs": [["iron_bar", 5], ["wood", 40], ["nails", 30]], "goodwill": 15, "give": []},
	{"id": "warmth", "name": "Winter Warmth", "who": "Nell", "from": WARM_FROM, "desc": "Tarps and tents won't keep a winter out. Firewood, coal and blankets, before the hard frost.",
		"unlock": "Braziers burn between the shelters, and every family has a blanket.",
		"needs": [["wood", 80], ["coal", 20], ["cloth", 15]], "goodwill": 15, "give": []},
	{"id": "coast_stores", "where": "coast", "name": "Winter Stores", "who": "Mara", "desc": "A beach is no place to winter in a tent. Food and cloth would see us through to spring.",
		"unlock": "The families at Gull Point have enough to last until spring.",
		"needs": [["canned_beans", 10], ["cloth", 10], ["wood", 40]], "goodwill": 20, "give": []},
	{"id": "roofs", "where": "row", "name": "Mend the Roofs", "who": "Tomas", "desc": "Half the Row's roofs are tin and tarp. Proper boards and nails would keep the rain out.",
		"unlock": "The roofs are boarded and tarred. Nobody sleeps under a bucket any more.",
		"needs": [["wood", 60], ["nails", 40], ["iron_bar", 3]], "goodwill": 20, "give": []},
	{"id": "well", "where": "row", "name": "A Proper Well", "who": "Mara", "desc": "Every bucket comes up from the river. A well would be cleaner and closer.",
		"unlock": "The Row has its own well, and the river's for washing now.",
		"needs": [["stone", 80], ["iron_bar", 5], ["rope", 3]], "goodwill": 20, "give": []},
	{"id": "gardens", "where": "row", "name": "Seed for the Gardens", "who": "Nell", "desc": "The terraces are dug. They just need something to grow.",
		"unlock": "The terraces are planted. Nell's already planning soups.",
		"needs": [["cat:seed", 30]], "goodwill": 15, "give": [["quality_fertilizer", 5]]},
]

const LINES := {
	"refugee": ["We walked eleven days. I stopped counting after that.", "The coast? Gone quiet. Then gone loud. Then gone.",
		"Thank you for the fire. You don't know what a fire means.", "My boy asks when we go home. I tell him this is home now.",
		"Some of the town folk look at us like we brought it with us.", "If there's work, I'll do it. Any work."],
	"refugee_low": ["Keep walking. We're not hurting anyone.", "They watch us all day. Like we're the infected.",
		"We'll be gone soon enough. That's what they want, isn't it?", "Don't stand too close. People talk."],
	"officer": ["Keeping the peace. Both ways.", "Most of them are just tired. Tired and scared.",
		"Curfew's at nine. I don't make the rules.", "If anyone gives you trouble down here, come find me."],
	"camp_cook": ["Soup's on at six. It's always soup.", "Got anything spare? The board's got a list.",
		"I fed forty people from one pot last night. Don't ask me how."],
	"arrival": ["Please. We don't need much.", "Grandpa's feet are bad. We walked all night.",
		"Is it true you have walls here? Real walls?"],
	"coast_camp": ["The sea's loud at night. Louder than the infected, at least.", "Mara says we'll go back when they want us. I say we wait for spring.",
		"There are men with harpoons down the beach. We keep the fire small.", "Nobody here sent us away. That's something."],
	"town_grumble": ["Another family came over the bridge last night. Where does it end?", "Hal says his stock's going faster than ever.",
		"I don't mind them. I mind not knowing them.", "Ruth says we were all strangers once. Easy for Ruth."],
}

# ================================================================ state
static func st() -> Dictionary:
	if not (Game.state.get("refugees") is Dictionary):
		Game.state.refugees = {"stage": 0, "goodwill": 0, "camp_day": -1, "needs": {}, "theft": 0, "clues": [], "outcome": ""}
	return Game.state.refugees

static func stage() -> int:
	return int(st().stage) if Game.state.has("day") else 0

## Is the camp on the south bank? (not after the town sent it away, and not once they've moved into the Row)
static func camp_up() -> bool:
	return stage() == 2 and str(st().outcome) != "left"

## Sent away: wintering on the beach at Gull Point until spring.
static func at_coast() -> bool:
	return stage() == 2 and str(st().outcome) == "left"

## Living in Riverside Row (spring of Year 2 on).
static func moved_in() -> bool:
	return stage() >= 3

## Which list the board shows: the camp's, Mara's at the coast, or the Row's.
static func where_now() -> String:
	return "row" if moved_in() else ("coast" if at_coast() else "camp")

static func goodwill() -> int:
	return int(st().goodwill) if Game.state.has("day") else 0

static func register(d) -> void:
	for id in ["camp_tarp", "camp_tent"]:
		d.obj_defs[id] = {"solid": true, "fixture": true, "w": 3}
	d.obj_defs["camp_bonfire"] = {"solid": true, "fixture": true, "light": 90, "shape": "fire"}
	d.obj_defs["camp_cookpot"] = {"solid": true, "fixture": true, "w": 2, "light": 50, "shape": "fire"}
	d.obj_defs["laundry_line"] = {"solid": false, "fixture": true, "w": 4}
	d.obj_defs["laundry_line_2"] = {"solid": false, "fixture": true, "w": 4}
	d.obj_defs["camp_board"] = {"solid": true, "fixture": true}
	d.obj_defs[CLUE_PATCH] = {"solid": false, "fixture": true}
	d.obj_defs[CLUE_PRINTS] = {"solid": false, "fixture": true}
	d.def_item("dry_creek_patch", {"name": "Torn MC Patch", "cat": "quest", "price": 0, "stack": 1,
		"desc": "A cloth patch torn off a jacket: a grinning skull on a wheel, DRY CREEK MC stitched round it. Found behind Hal's store.",
		"icon": {"c": "#5a4a3a"}})
	d.def_item("boot_print_sketch", {"name": "Boot Print Sketch", "cat": "quest", "price": 0, "stack": 1,
		"desc": "A sketch of the muddy boot prints by the east gate: heavy biker boots, heading out toward the Dry Creek road.",
		"icon": {"c": "#8a7a5a"}})
	d.shops["camp_swap"] = {"name": "Mara's swap blanket", "owner": "ruth", "keeper": "Mara", "resident": true, "look": {},
		"map": "town", "open": 480, "close": 1140, "closed_days": [], "daily_sale": false,
		"buys": ["forage", "fruit"],
		"stock": [{"id": "wood", "price": 8}, {"id": "cloth", "price": 30}, {"id": "rope", "price": 45}, {"id": "nails", "price": 4},
			{"id": "duct_tape", "price": 40}, {"id": "canned_beans", "price": 35}, {"id": "bandage", "price": 60}]}
	Riverside.register(d)

# ================================================================ the days
## Each morning (Game overnight): the story moves on.
static func overnight(rep: Dictionary) -> void:
	if not Game.state.has("day"): return
	var s := st()
	var day := int(Game.state.day)
	var flags: Dictionary = Game.state.flags
	if int(s.stage) == 0 and day >= ARRIVE_DAY:
		s.stage = 1
		s.arrived = day
		rep.lines.append("Strangers came up the river road in the night: a family of three. A peace officer is holding them at the south end of the bridge until the town decides.")
	elif int(s.stage) == 1 and (flags.get("refugees_vouched", false) or flags.get("refugees_heard", false) or day >= int(s.get("arrived", day)) + LET_IN_DAYS):
		s.stage = 2
		s.camp_day = day
		if flags.get("refugees_vouched", false):
			s.goodwill = int(s.goodwill) + 10
			rep.lines.append("After you spoke up for the Vosses, Ruth put it to the town and it said yes. More families came over the bridge by morning; they're camping on the south bank.")
		else:
			rep.lines.append("The town let the Voss family stay. More families came over the bridge by morning; they're camping on the south bank, east of the bridge.")
	elif int(s.stage) >= 2:
		# needs finished yesterday take effect (the camp's, Mara's at the coast, or the Row's)
		for n in NEEDS:
			var ns: Dictionary = need_state(n.id)
			if ns.get("ready", false) and not ns.get("done", false):
				ns.done = true
				s.goodwill = int(s.goodwill) + int(n.goodwill)
				for g in n.give:
					if Data.items.has(g[0]): Game.add_item(g[0], int(g[1]))
				rep.lines.append("%s: %s %s" % [{"camp": "The camp", "coast": "Gull Point", "row": "Riverside Row"}[str(n.get("where", "camp"))], n.name, n.unlock])
		if camp_up():
			if int(s.theft) == 0 and day >= THEFT_DAY and str(s.outcome) == "":
				s.theft = 1
				rep.lines.append("Someone broke into Hal's General Store overnight and took the cash box. Half the town is already saying it was someone from the camp.")
			elif int(s.theft) == 1 and day >= MEETING_DAY:
				s.theft = 2
				rep.lines.append("Ruth has called a town meeting about the break-in. Go to her ledger in the square and have your say.")
			if day >= WARM_FROM and not s.get("warm_said", false):
				s.warm_said = true
				rep.lines.append("Nell has added Winter Warmth to the camp's list. The nights are getting cold on the south bank.")
			if day >= COLD_DAY and not s.get("cold_checked", false):
				s.cold_checked = true
				var nw := need_state("warmth")
				if not (nw.done or nw.ready):
					s.cold_failed = true
					s.goodwill = int(s.goodwill) - 10
					rep.lines.append("The first hard frost came down on the camp. Two families couldn't face a winter under tarps and walked out into the snow.")
		if at_coast() and not s.get("coast_said", false):
			s.coast_said = true
			if Game.state.unlocked.get("coast", false):
				rep.lines.append("Word came back about the camp: the families went east to the coast. They're wintering in tents on the beach at Gull Point.")
			else:
				rep.lines.append("Word came back about the camp: the families went east, toward the coast. Gull Point, someone said, past the Riverlands.")
		if int(s.stage) == 2 and day >= MOVE_DAY:
			_move_in(rep)
	setup(Game.maps)

## Spring of Year 2: the camp (or the families at the coast) move into Riverside Row.
static func _move_in(rep: Dictionary) -> void:
	var s := st()
	var came_back := str(s.outcome) == "left"
	if str(s.outcome) == "":
		s.outcome = "quiet"      # the meeting was never held; the clues stop mattering
		s.theft = 3
	s.stage = 3
	s.moved = int(Game.state.day)
	if Data.items.has("fish_tacos") and not Game.state.flags.get("recipe_fish_tacos", false):      # Dec 2: Tomas's recipe from the item sheet
		Game.state.flags.recipe_fish_tacos = true
		rep.lines.append("Tomas left a note on your door: his fish tacos, written out in full. It's in your crafting list.")
	var tr := Riverside.tier()
	if came_back:
		rep.lines.append("Ruth went up the coast road herself and asked the families back. This time the town said yes and meant it. They're building homes in the hollow below the south bank: Riverside Row.")
	else:
		rep.lines.append("The camp came down overnight. In the hollow below the south bank, the families have started homes of their own: Riverside Row. The path is where the tarps used to be.")
	rep.lines.append(["The Row is patched together from salvage, and most of the town keeps its distance.",
		"The homes are plain and solid, and Nell has a kitchen going for anyone who sits down.",
		"Half the town turned out with hammers. Gardens, lamps, a trading post: the Row won't forget who stood by them, and neither will Brightwater."][tr])
	if tr == 2:
		for id in Game.state.npcs:
			Game.state.npcs[id].points = int(Game.state.npcs[id].points) + 30

## How many shelters stand: four to start, one more a week, up to nine.
static func shelters() -> int:
	var s := st()
	var n := 4 + int(maxi(0, int(Game.state.day) - int(s.camp_day)) / 7)
	if str(s.outcome) == "curfew": n -= 2
	if s.get("cold_failed", false): n -= 2
	return clampi(n, 2, TARPS.size())

# ================================================================ the camp on the map
## Put the camp (or the clues) on the town map; cleared and rebuilt every morning and on load.
static func setup(maps: Dictionary) -> void:
	if not maps.has("town"): return
	var m: GameMap = maps.town
	for mm in [m, maps.get("coast")]:
		if mm == null: continue
		for kk in mm.objects.keys():
			var o = mm.objects.get(kk)
			if o != null and (o.get("camp", false) or o.type in [CLUE_PATCH, CLUE_PRINTS]):
				mm.remove_obj(int(o.x), int(o.y))
	Riverside.setup(maps)
	if not Game.state.has("day"): return
	var s := st()
	if camp_up():
		# clear brush off the bank first
		for y in range(CAMP.position.y, CAMP.end.y):
			for x in range(CAMP.position.x, CAMP.end.x):
				var o = m.get_obj(x, y)
				if o != null and Terrain.NATURAL.has(str(o.type)): m.remove_obj(int(o.x), int(o.y))
		var tent := "camp_tent" if need_state("shelter").get("done", false) else "camp_tarp"
		for i in shelters():
			_put(m, TARPS[i], TARP_Y, tent, {"v": i % 4})
		_put(m, BONFIRE.x, BONFIRE.y, "camp_bonfire")
		_put(m, COOKPOT.x, COOKPOT.y, "camp_cookpot")
		_put(m, BOARD.x, BOARD.y, "camp_board")
		for i in LINES_AT.size():
			if i < 1 or shelters() >= 6:
				_put(m, LINES_AT[i].x, LINES_AT[i].y, "laundry_line" if i == 0 else "laundry_line_2")
		if need_state("warmth").get("done", false):
			for x in BRAZIERS: _put(m, x, TARP_Y, "campfire")
	if at_coast() and maps.has("coast"):
		var cm: GameMap = maps.coast
		for i in COAST_TARPS.size():
			_put(cm, COAST_TARPS[i][0], COAST_TARPS[i][1], "camp_tarp", {"v": (i + 2) % 4})
		_put(cm, COAST_FIRE.x, COAST_FIRE.y, "campfire")
		_put(cm, COAST_BOARD.x, COAST_BOARD.y, "camp_board", {"where": "coast"})
	if int(s.theft) >= 1 and str(s.outcome) == "":
		if not s.clues.has("patch"): _put_near(m, "store", Vector2i(2, 1), CLUE_PATCH)
		if not s.clues.has("prints"): _put_east_gate(m)

static func _put(m: GameMap, x: int, y: int, type: String, extra := {}) -> void:
	var w := int(Data.obj_defs.get(type, {}).get("w", 1))
	for dx in w:
		var o = m.get_obj(x + dx, y)
		if o != null:
			if o.get("camp", false) or Terrain.NATURAL.has(str(o.type)) or str(o.type) == "dune_grass": m.remove_obj(int(o.x), int(o.y))
			else: return
		if not m.in_bounds(x + dx, y) or m.tile_at(x + dx, y) == "water": return
	var e := {"camp": true}
	e.merge(extra, true)
	m.add_obj(x, y, type, e)

## A clue on open ground just behind (north of) a building, or beside it.
static func _put_near(m: GameMap, kind: String, off: Vector2i, type: String) -> void:
	for b in m.structures:
		if str(b.get("kind", "")) != kind and str(b.get("id", "")) != kind: continue
		for dy in range(-1, 3):
			for dx in range(-2, int(b.get("w", 4)) + 2):
				var x := int(b.x) + dx; var y := int(b.y) - 1 - dy
				if m.in_bounds(x, y) and not m.is_solid(x, y) and m.get_obj(x, y) == null and not m.is_clear(x, y):
					m.add_obj(x, y, type, {})
					return
	# no store found: anywhere on open grass near the square
	_put_any(m, type, Vector2i(m.w / 2, m.h / 3))

static func _put_east_gate(m: GameMap) -> void:
	# the prints lead out the east road: the right-most walkable road tiles
	var best := Vector2i(-1, -1)
	for y in range(0, m.h):
		for x in range(m.w - 2, m.w / 2, -1):
			if m.tile_at(x, y) == "road" and not m.is_solid(x, y) and m.get_obj(x, y) == null:
				if x > best.x: best = Vector2i(x - 3, y)
				break
	if best.x > 0 and m.get_obj(best.x, best.y) == null and not m.is_solid(best.x, best.y):
		m.add_obj(best.x, best.y, CLUE_PRINTS, {})
	else:
		_put_any(m, CLUE_PRINTS, Vector2i(m.w - 10, m.h / 2))

static func _put_any(m: GameMap, type: String, near: Vector2i) -> void:
	for r in range(0, 30):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var x := near.x + dx; var y := near.y + dy
				if m.in_bounds(x, y) and not m.is_solid(x, y) and m.get_obj(x, y) == null and str(m.tile_at(x, y)) in ["grass", "pave", "road", "dirt"]:
					m.add_obj(x, y, type, {})
					return

## Pressing E on the camp's things and the clues.
static func interact(o: Dictionary) -> bool:
	match str(o.type):
		"camp_board":
			Game.ui.open("camp", {"where": str(o.get("where", where_now()))})
		"supper_table":
			supper_sit()
		"share_crate":
			Riverside.open_share()
		"fest_stall_0":
			if not o.get("trading", false): return false
			Game.ui.open("shop", {"shop": "camp_swap"})
		"camp_bonfire":
			Game.ui.say("", "A cookfire the size of a bonfire. Someone's always feeding it, day and night.")
		"camp_cookpot":
			Game.ui.say("", "Bean soup, again. It smells better than it has any right to.")
		"camp_tarp", "camp_tent":
			Game.ui.say("", "Somebody's whole life, rolled up in a corner of this.")
		"laundry_line", "laundry_line_2":
			Game.ui.say("", "Washing hung out to dry. Children's clothes, mostly.")
		CLUE_PATCH:
			_clue("patch", "dry_creek_patch", "A cloth patch caught on the store's back window: a skull on a wheel, DRY CREEK MC. You take it.")
		CLUE_PRINTS:
			_clue("prints", "boot_print_sketch", "Heavy boot prints in the mud by the east gate, heading out toward the Dry Creek road. Nobody in the camp owns boots like these. You sketch them.")
		_:
			return false
	return true

static func _clue(key: String, item: String, text: String) -> void:
	var s := st()
	if not s.clues.has(key):
		s.clues.append(key)
		Game.add_item(item, 1)
		Sfx.play("sketch" if key == "prints" else "pickup")
	setup(Game.maps)
	Game.ui.say("", text)

static func has_evidence() -> bool:
	return st().clues.has("patch") and st().clues.has("prints")

## The town meeting at Ruth's ledger (theft stage 2). Returns true if it took over the ledger.
static func meeting() -> bool:
	var s := st()
	if int(s.theft) != 2 or str(s.outcome) != "": return false
	if not Talk.play("refugee_meeting_evidence" if has_evidence() else "refugee_meeting"):
		Game.ui.confirm("Ruth's town meeting: let the camp stay, with a curfew?", func(): decide("curfew"), func(): decide("left"))
	return true

## What the town decides (from the meeting's choices): cleared, curfew or left.
static func decide(outcome: String) -> void:
	var s := st()
	if str(s.outcome) != "": return
	s.outcome = outcome
	s.theft = 3
	match outcome:
		"curfew":
			s.goodwill = int(s.goodwill) - 15
		"left":
			s.goodwill = int(s.goodwill) - 30
	match outcome:
		"cleared":
			s.goodwill = int(s.goodwill) + 30
			for id in ["dry_creek_patch", "boot_print_sketch"]:
				if Game.count_item(id) > 0: Game.remove_item(id, 1)
			Game.state.money = int(Game.state.money) + 500
			Game.toast("The town believed you. Hal apologised to the camp and paid you 500 gold for finding out who it was.", "", "gold")
		"curfew":
			Game.toast("The camp stays, under a nine o'clock curfew. Two families packed up and left anyway.", "", "warn")
		"left":
			Game.toast("The town voted the camp out. By morning the south bank was empty.", "", "warn")
	setup(Game.maps)
	Townsfolk.map_id = ""

static func on_signal(arg: String) -> void:
	var p := arg.split(":")
	if p.size() >= 2 and p[0] == "camp": decide(p[1])
	if p.size() >= 2 and p[0] == "supper": _supper_done()

# ================================================================ the Long Night Supper (winter 30, Festivals)
static func supper_key() -> String:
	return "supper_sat_%d" % Game.year()

## E on the long table at the Long Night Supper: sit down with everyone.
static func supper_sit() -> void:
	if not Festivals.on_now():
		Game.ui.say("", "A long table, wiped down and waiting.")
		return
	if Game.state.flags.get(supper_key(), false):
		Game.ui.say("", "You've had your fill. Someone keeps topping up your cup anyway.")
		return
	var tl := "supper_row"
	if camp_up(): tl = "supper_together" if goodwill() >= Riverside.TIER_AT[0] else "supper_uneasy"
	elif at_coast(): tl = "supper_empty"
	if not Talk.play(tl):
		_supper_done()
		Game.ui.say("", "You sit down at the long table. Somebody passes you bread, somebody else a bowl. For a few hours nobody talks about the dark.")

static func _supper_done() -> void:
	if Game.state.flags.get(supper_key(), false): return
	Game.state.flags[supper_key()] = true
	if int(st().stage) == 2: st().goodwill = goodwill() + 10
	for id in Game.state.npcs:
		Game.state.npcs[id].points = int(Game.state.npcs[id].points) + 20
	Game.state.hunger = Balance.survival.hunger_max
	Game.state.energy = minf(Game.max_energy(), float(Game.state.energy) + 40.0)
	Game.toast("The Long Night Supper: a full belly, and everyone at the table thinks a little better of you.", "", "gold")

# ================================================================ the camp's needs (like Ruth's ledger)
## The needs one board shows: the camp's (Winter Warmth from autumn 21), Mara's at the coast, or the Row's.
static func needs_for(where: String) -> Array:
	return NEEDS.filter(func(n): return str(n.get("where", "camp")) == where and int(Game.state.day) >= int(n.get("from", 0)))

static func need(id: String) -> Dictionary:
	for n in NEEDS:
		if n.id == id: return n
	return {}

static func need_state(id: String) -> Dictionary:
	var s := st()
	if not s.needs.has(id): s.needs[id] = {"given": [], "ready": false, "done": false}
	var g: Array = s.needs[id].given
	while g.size() < need(id).needs.size(): g.append(0)
	return s.needs[id]

static func give(id: String, idx: int) -> int:
	var n := need(id)
	var ns := need_state(id)
	if n.is_empty() or ns.done or ns.ready: return 0
	var want: Array = n.needs[idx]
	var left: int = int(want[1]) - int(ns.given[idx])
	var put := 0
	for slot in Restoration.matching(want):
		if put >= left: break
		var sl: Dictionary = Game.state.inventory[slot]
		var take: int = mini(int(sl.qty), left - put)
		sl.qty = int(sl.qty) - take
		if int(sl.qty) <= 0: Game.state.inventory[slot] = null
		put += take
	Game.gear_changed()
	ns.given[idx] = int(ns.given[idx]) + put
	if put > 0: Sfx.play("pickup")
	if range(n.needs.size()).all(func(i): return int(ns.given[i]) >= int(n.needs[i][1])):
		ns.ready = true
		Game.toast("%s: the camp has everything it needs. You'll see the difference tomorrow." % n.name, "", "gold")
	return put

## What townsfolk and camp people say depends on how things stand.
static func line(role: String, k: int) -> String:
	if role == "coast_camp": return LINES.coast_camp[k % LINES.coast_camp.size()]
	var r := role
	if role == "refugee" and (goodwill() < 10 or str(st().outcome) == "curfew"): r = "refugee_low"
	var l: Array = LINES.get(r, LINES.refugee)
	return l[k % l.size()]
