class_name FarmHand
extends RefCounted
## Roadmap (Dec 21, Daniel: "use your picks"): the old trailer on the farm, repaired, and a farm hand living in it.
## 1. The trailer can always be entered (map "trailer"). Inside, the board lists the repair: materials and gold
##    left there, and Jo's crew fixes it up overnight.
## 2. Once it's fixed the board asks for a farm hand. People from the refugee camp come forward once the camp
##    trusts you (the town let them in, camp goodwill HIRE_GOODWILL or more). Pick one of three.
## 3. A hand lives in the trailer, works the farm by day and talks like any neighbour (friendship, gifts).
##    Each morning, if you can pay WAGE gold: waters crops that need it, looks after the animals, and at night helps
##    hold off a raid. Each is better at one of these. You can let them go at the board.

const WAGE := 30
const HIRE_GOODWILL := 30
const REPAIR := [["wood", 150], ["scrap", 40], ["iron_bar", 8], ["cloth", 20]]
const REPAIR_GOLD := 2500
const ID := "farmhand"
const MAP := "trailer"
const BOARD := Vector2i(7, 2)
## The three who come forward. Faces are spares from Daniel's portrait set, kept back for them (Faces.RESERVED).
const PEOPLE := {
	"roz": {"name": "Roz Pike", "face": "unassigned_extra_32", "skill": "water", "role": "Farm hand (grower)",
		"birthday": {"season": "spring", "day": 19}, "loves": ["cat:seed", "tomato", "quality_fertilizer"], "likes": ["cat:crop", "bread_loaf"], "dislikes": ["cat:junk"],
		"pitch": "Roz Pike: grew vegetables on a rooftop for four years. Waters twice as many plants.",
		"intro": ["Roz Pike. I kept a rooftop garden going through the worst of it. Four years, never lost a harvest.", "Show me the beds and leave the watering to me."],
		"generic": ["The soil here is good. Better than any rooftop.", "I did the rows by the house first. They were thirstiest.", "If you ever want to try peppers, I know a trick with old tires."]},
	"hank": {"name": "Hank Ferro", "face": "unassigned_extra_22", "skill": "guard", "role": "Farm hand (guard)",
		"birthday": {"season": "autumn", "day": 6}, "loves": ["jerky", "coffee", "ammo_9mm"], "likes": ["cat:cooked", "iron_bar"], "dislikes": ["cat:flower"],
		"pitch": "Hank Ferro: drove a supply truck through three states. Holds off twice as many at night.",
		"intro": ["Hank Ferro. I drove supply runs till the roads went bad. Slept with one eye open the whole way.", "I'll do the chores. And nothing gets over that fence at night while I'm here."],
		"generic": ["Walked the fence line before sunup. Two posts need looking at.", "Quiet night. I like the quiet ones.", "Your crops won't water themselves. I'll do what I can."]},
	"wes": {"name": "Wes Okoye", "face": "unassigned_extra_23", "skill": "animals", "role": "Farm hand (animals)",
		"birthday": {"season": "summer", "day": 23}, "loves": ["cat:fish", "honey", "apple"], "likes": ["hay", "cat:crop"], "dislikes": ["cat:junk"],
		"pitch": "Wes Okoye: worked a dairy before the Fall. Animals warm to everyone twice as fast.",
		"intro": ["Wes Okoye. I grew up on a dairy farm, up north. Cows, goats, one very angry goose.", "Animals settle when someone's around every day. That'll be me."],
		"generic": ["The animals know my whistle already.", "Fed, watered, counted. All present.", "Even the chickens have names now. Don't ask me to choose a favourite."]},
}
const DAY := {"water": 40, "guard": 2}

static func st() -> Dictionary:
	if not (Game.state.get("farm_hand") is Dictionary):
		Game.state.farm_hand = {"fixed": false, "fix_day": -1, "who": "", "since": -1, "unpaid": 0}
	return Game.state.farm_hand

static func fixed() -> bool:
	return Game.state.has("day") and bool(st().fixed)

static func hired() -> String:
	return str(st().who) if Game.state.has("day") else ""

static func register(d) -> void:
	d.obj_defs["trailer_board"] = {"solid": true, "fixture": true, "name": "Trailer Notice Board"}
	d.location_names[MAP] = "Old Trailer"
	for r in d.regions:
		if r.id == "homestead" and not r.maps.has(MAP): r.maps.append(MAP)

## The trailer inside, run-down or fixed up. LimeZu furniture (the farmhouse's pieces).
static func trailer(is_fixed: bool) -> GameMap:
	var m := GameMap.new(MAP, 11, 7, "floor_oak" if is_fixed else "floor_concrete")
	m.indoor = true
	m.dressed = true      # furnished by hand below (no pictures or plants added in the run-down one)
	m.layout = "trailer%d_v1" % (1 if is_fixed else 0)
	var wall := "wall_panel" if is_fixed else "wall"
	m.fill(0, 0, 11, 1, "walltop"); m.fill(0, 1, 11, 1, wall)
	m.fill(0, 0, 1, 7, "walltop"); m.fill(10, 0, 1, 7, "walltop"); m.fill(0, 6, 11, 1, "walltop")
	m.set_tile(5, 6, m.tile_at(5, 5))
	m.warps.append({"x": 5, "y": 6, "w": 1, "h": 1, "to": "homestead", "tx": 18, "ty": 9, "dir": "down", "door": true})
	m.add_obj(BOARD.x, BOARD.y, "trailer_board")
	m.add_obj(3, 1, "window"); m.add_obj(8, 1, "window")
	if is_fixed:
		m.add_obj(1, 2, "bed", {"h": 2}); m.add_obj(2, 2, "hs_nightlamp")
		m.add_obj(3, 2, "kitchen_counter", {"v": 0}); m.add_obj(4, 2, "stove"); m.add_obj(5, 2, "fridge", {"items": [], "fixture": true})
		m.add_obj(8, 4, "table"); m.add_obj(7, 4, "chair")
		m.add_obj(1, 5, "armchair"); m.add_obj(2, 5, "hs_floor_lamp"); m.add_obj(9, 5, "hs_plant_small")
		m.dress_flat = [{"n": "hs_rug_green", "p": Vector2(3.4 * 16, 3.6 * 16), "rug": true}]
		m.lights = [{"x": 5, "y": 3, "r": 80}]
	else:
		m.add_obj(1, 2, "crate"); m.add_obj(2, 2, "crate"); m.add_obj(1, 3, "barrel")
		m.add_obj(9, 2, "barrel"); m.add_obj(9, 5, "crate"); m.add_obj(4, 4, "chair")
		m.lights = [{"x": 5, "y": 3, "r": 50}]
	return m

## Swap in the fixed-up trailer (what was left inside the old one is not kept: crates and junk).
static func rebuild(maps: Dictionary) -> void:
	var m := trailer(fixed())
	Game.state.maps_dyn[MAP] = {"objects": m.objects, "soil": m.soil, "layout": m.layout}
	maps[MAP] = m
	if Game.map != null and Game.map.id == MAP: Game.map = m

## The neighbour list gets the hand while one is hired (and loses them otherwise). Before Game.npcs is made.
static func sync_npc() -> void:
	var who := hired()
	if who == "" or not PEOPLE.has(who):
		Data.npcs.erase(ID)
		return
	var p: Dictionary = PEOPLE[who]
	var look := {"skin": "#e8b48f"}
	Faces.wear(look, str(p.face))
	Data.npcs[ID] = {"name": p.name, "role": p.role, "birthday": p.birthday, "look": look,
		"loves": p.loves, "likes": p.likes, "dislikes": p.dislikes,
		"schedules": {
			"default": [[0, MAP, 2, 4, "down"], [390, "homestead", 18, 10, "down"], [600, "homestead", 35, 14, "down"], [900, "homestead", 22, 11, "left"], [1170, MAP, 7, 4, "left"]],
			"rain": [[0, MAP, 2, 4, "down"], [480, MAP, 7, 4, "left"], [720, "homestead", 18, 10, "down"], [840, MAP, 7, 4, "left"]]},
		"dialogue": {"intro": p.intro, "generic": p.generic,
			"rain": ["Rain's doing my watering for me today. I'll take it."],
			"winter": ["Not much growing. I'm mending tools and keeping the animals warm."],
			"hearts": ["This is the first place since the Fall that felt like it might last.", "Thanks for taking a chance on me. I mean it."],
			"gift": {"love": "For me? You didn't have to. Thank you.", "like": "That's kind. Thanks.", "neutral": "Thanks. I'll find a use for it.", "dislike": "Oh. Well, thanks anyway."}}}
	if not Game.state.npcs.has(ID): Game.state.npcs[ID] = {"points": 0, "talked_day": 0, "gifted_day": 0, "met": false, "known": {}}

static func interact(o: Dictionary) -> bool:
	if str(o.type) != "trailer_board": return false
	if not fixed():
		_repair_board()
	elif hired() == "":
		_hire_board()
	else:
		var p: Dictionary = PEOPLE[hired()]
		Game.ui.choice("Old Trailer", "%s lives here and works the farm for %d gold a day.%s" % [p.name, WAGE, " You couldn't pay them lately, so the chores were skipped." if int(st().unpaid) > 0 else ""], [
			{"label": "Let %s go" % str(p.name).split(" ")[0], "fn": func(): Game.ui.confirm("Let %s go? They'll go back to the camp." % p.name, func(): let_go())},
			{"label": "Close", "fn": func(): pass}])
	return true

static func _repair_board() -> void:
	if int(st().fix_day) >= 0:
		Game.ui.say("", "Jo's crew will be out tonight to fix up the trailer.")
		return
	var have := REPAIR.all(func(r): return Game.count_item(str(r[0])) >= int(r[1])) and int(Game.state.money) >= REPAIR_GOLD
	var list := ", ".join(PackedStringArray(REPAIR.map(func(r): return "%d %s (you have %d)" % [int(r[1]), Data.items[r[0]].name, Game.count_item(str(r[0]))])))
	var text := "A list taped to the board: what it would take to make this trailer livable. %s, and %d gold for Jo's crew. They'd do it overnight." % [list, REPAIR_GOLD]
	var opts := [{"label": "Close", "fn": func(): pass}]
	if have:
		opts.push_front({"label": "Leave the materials and gold", "fn": func(): pay_repair()})
	Game.ui.choice("Old Trailer", text, opts)

static func pay_repair() -> void:
	for r in REPAIR: Game.remove_item(str(r[0]), int(r[1]))
	Game.state.money = int(Game.state.money) - REPAIR_GOLD
	st().fix_day = int(Game.state.day)
	Game.toast("Jo's crew will fix up the trailer tonight.", "", "gold")

static func can_hire() -> String:
	if Refugees.stage() < 2: return "Nobody's looking for farm work yet. Maybe when more people come to Brightwater."
	if Refugees.goodwill() < HIRE_GOODWILL: return "Nell says a few people at the camp could use the work, once the camp knows you better. (Camp goodwill %d of %d.)" % [Refugees.goodwill(), HIRE_GOODWILL]
	return ""

static func _hire_board() -> void:
	var why := can_hire()
	if why != "":
		Game.ui.say("", "The board is ready for a help-wanted notice. " + why)
		return
	var opts := []
	for who in PEOPLE:
		var w: String = who
		opts.append({"label": str(PEOPLE[w].name), "fn": func(): Game.ui.confirm("%s\n\nHire them for %d gold a day?" % [PEOPLE[w].pitch, WAGE], func(): hire(w))})
	opts.append({"label": "Not now", "fn": func(): pass})
	var info := "Three people from the camp answered your notice. Each will water, see to the animals and help at night, and is better at one of them. Wage: %d gold a day." % WAGE
	Game.ui.choice("Hire a farm hand", info, opts)

static func hire(who: String) -> void:
	st().who = who
	st().since = int(Game.state.day)
	st().unpaid = 0
	sync_npc()
	Game.npcs[ID] = {"id": ID, "map": "", "pos": Vector2.ZERO, "dir": "down", "path": null, "entry": null, "frame": 0, "walk_t": 0.0}
	Game.toast("%s moves into the trailer." % PEOPLE[who].name, "", "gold")

static func let_go() -> void:
	st().who = ""
	Data.npcs.erase(ID)
	Game.npcs.erase(ID)
	Game.toast("Your farm hand packed up and went back to the camp.")

## Overnight: the repair, then the hand's morning chores (paid first).
static func overnight(rep: Dictionary) -> void:
	var s := st()
	if not bool(s.fixed) and int(s.fix_day) >= 0 and int(Game.state.day) > int(s.fix_day):
		s.fixed = true
		s.fix_day = -1
		rebuild(Game.maps)
		rep.lines.append("Jo's crew fixed up the old trailer overnight. It's livable now. Someone could stay in it.")
	var who := hired()
	if who == "": return
	if int(Game.state.money) < WAGE:
		s.unpaid = int(s.unpaid) + 1
		rep.lines.append("You couldn't pay %s today, so the chores were left undone." % str(PEOPLE[who].name).split(" ")[0])
		return
	Game.state.money = int(Game.state.money) - WAGE
	s.unpaid = 0
	var nm: String = str(PEOPLE[who].name).split(" ")[0]
	var watered := water(Game.maps.get("homestead"), DAY.water * (2 if PEOPLE[who].skill == "water" else 1))
	var tended := tend_animals(2 if PEOPLE[who].skill == "animals" else 1)
	var bits := []
	if watered > 0: bits.append("watered %d plants" % watered)
	if tended > 0: bits.append("looked after %d animals" % tended)
	rep.lines.append("%s %s (paid %d gold)." % [nm, " and ".join(PackedStringArray(bits)) if not bits.is_empty() else "found nothing that needed doing", WAGE])

## Water planted soil that is dry, nearest the house first.
static func water(m: GameMap, cap: int) -> int:
	if m == null: return 0
	var dry := []
	for kk in m.soil:
		var s: Dictionary = m.soil[kk]
		if s.get("crop") != null and not s.crop.get("dead", false) and int(s.w) == 0: dry.append(kk)
	var home := Vector2(MapBuilder.HOME_HOUSE_DOOR)
	dry.sort_custom(func(a, b): return Vector2(GameMap.unk(a)).distance_squared_to(home) < Vector2(GameMap.unk(b)).distance_squared_to(home))
	var n := mini(cap, dry.size())
	for i in n: m.soil[dry[i]].w = 1
	return n

## Pet every animal (as you would), and with the herder's touch a little extra friendship.
static func tend_animals(mult: int) -> int:
	var n := 0
	for a in Game.state.get("animals", []):
		if int(a.get("petted_day", -1)) >= int(Game.state.day) - 1: continue
		a.petted_day = int(Game.state.day) - 1
		a.friendship = mini(1000, int(a.friendship) + int(Balance.animals.fed_points) * mult)
		n += 1
	return n

## During a raid: how many the hand holds off (and only on a paid day).
static func raid_kills(left: int) -> int:
	var who := hired()
	if who == "" or int(st().unpaid) > 0: return 0
	return mini(left, DAY.guard * (2 if PEOPLE[who].skill == "guard" else 1))
