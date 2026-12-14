class_name Townsfolk
extends RefCounted
## Background survivors who make places feel lived in: they patch barricades, keep watch at the gates,
## chat in pairs and wander about. Each is a generator person with a first name and a few lines for when
## you press E. They aren't neighbours (no friendship, gifts or quests) and aren't saved: the people for a
## map are made again, the same way, each time you arrive (seeded by the world and the day).

## Who lives where. "repair" stands at a barricade, sandbag or rubble pile; "guard" at a gate; "chat" in
## pairs; "walk" wanders. Camps gather around a campfire.
const PLACES := {
	"town": {"repair": 3, "chat": 2, "walk": 3, "kid": 2, "play": 1, "tend": 3, "patrol": 2, "queue": 1, "drill": 1, "fireside": 4},      # plus an armed guard at every road in (TownDress.POSTS)
	"residential": {"camp": 3},
	"riverlands": {"camp": 2},
	# shoppers and patients: they browse the shop floor, away from the counter
	"store": {"browse": 2}, "ranch": {"browse": 1}, "forge": {"browse": 1}, "clinic": {"browse": 2}, "workshop": {"browse": 1}, "guild": {"browse": 2},
}
const SHOP_FLOOR_Y := 6      # shoppers stay at or below this row, so the counter and the tiles in front of it stay clear
const DAY := [360, 1260]      # 6 am to 9 pm; guards stay on all night

const NAMES := ["Abe", "Bea", "Cal", "Dot", "Eli", "Fay", "Gus", "Hana", "Ivo", "Jun", "Kit", "Lee", "Mae", "Ned", "Ola", "Pia",
	"Quin", "Rosa", "Sol", "Tess", "Uri", "Vi", "Walt", "Xan", "Yara", "Zeke", "Bo", "Cleo", "Dane", "Ezra", "Gwen", "Hal Jr."]
const LINES := {
	"repair": ["Every night they lean on this wall, and every morning I nail it back.", "Hand me that board? No? Fine, I've got it.",
		"Sandbags don't fill themselves. Believe me, I've asked them.", "If you see Jo, tell her we're out of nails again."],
	"guard": ["Quiet so far. I don't trust quiet.", "Nothing gets through this gate without me seeing it.",
		"Keep your eyes on the treeline after dark.", "You heading out there? Come back before the lights go off."],
	"chat": ["We were just saying the tomatoes came in early this year.", "Did you hear the radio last night? Static, mostly. Then a voice.",
		"Ruth says the tavern might open again. Can you imagine?", "Don't mind us. Just catching up."],
	"tend": ["Everyone waters, everyone eats. That's the rule.", "Beans are coming in nicely. Don't tell the crows.",
		"I used to grow roses. Turns out cabbages are prettier when you're hungry.", "Grab a can and help, if you've got a minute."],
	"patrol": ["Keep moving, friend. Nothing to see but road.", "East road's quiet. West road's quiet. I hate quiet.",
		"Two more laps and I can sleep.", "If you see anything at the treeline, shout. Loud."],
	"queue": ["The line moves. Slowly, but it moves.", "Oats again. Better than nothing, better than last winter.",
		"They say there might be eggs today. They always say that.", "Keep your ledger card handy or they send you to the back."],
	"server": ["One share per family, love. Next!", "Card, please. Thank you. Oats, potatoes, beans. Next!",
		"If you've got food to spare, the depot takes it. Everyone eats.", "We run out by noon most days. Come early."],
	"drill": ["Breathe out, then squeeze. Breathe out, then squeeze.", "My arms are going to fall off.",
		"Cole says we'll be ready by winter. Cole says a lot of things.", "Sorry, can't talk, he's watching."],
	"instructor": ["Elbows in! You're holding a rifle, not a baby.", "Again. And this time, hit the target.",
		"Every one of them stands a night on the wall by summer.", "Want to join? Afternoons, here. Bring boots."],
	"crowd": ["Best day of the season, this. Don't let anyone tell you otherwise.", "Have you tried the stew? Ruth's outdone herself.",
		"Feels almost like before, doesn't it? Almost.", "My kids have been counting down to this for a week."],
	"curio_keeper": ["Mind the cabinets, dear. Everything in them was somebody's."],
	"browse": ["Just looking. Well, looking and counting what I can afford.", "They had flour last week. I live in hope.",
		"Don't mind me, I'm waiting my turn.", "Good to have somewhere warm to stand for a minute."],
	"walk": ["Busy day. Busy every day, now.", "Morning. Or afternoon? I've stopped keeping track.",
		"Mind the road, the carts don't stop for anybody.", "Nice to see a new face that isn't chewing on anything."],
	"fireside": ["Cold one tonight. Come warm your hands.", "We take turns keeping it fed. Nobody sleeps on watch.",
		"Fire keeps them back, mostly. Mostly.", "Grab a log off the pile if you're staying."],
	"camp": ["Sit a minute if you like. The fire's warm.", "We'll move on when the roads clear. If they clear.",
		"Brightwater's got walls? Maybe we'll head that way.", "Got any spare food? No? That's all right."],
}
const EMOTES := ["dots", "music", "question", "heart", "dots", "sweat"]
## Dec 7: Ilse Voss, Mara's young daughter (the Modern Interiors kids set), and what she says
const ILSE := {"child": true, "skin": "#e8b48f", "mi_body": "kid_2", "mi_eyes": "kid_3", "mi_outfit": "kid_2", "mi_hair": "kid_3_2", "mi_acc": ""}
const ILSE_LINES := ["Mama says I have to stay where she can see me.", "I'm not scared of the dark. I just don't like it.",
	"Do you have a dog? I wish I had a dog.", "I drew a picture of the bridge. It's for you, maybe."]
const PLAY_LINES := ["We're playing zombies! You can be the zombie. You walk like this. Braaains.", "I'm not it! Tag is over. Ball now!",
	"My gun shoots invisible bullets. Pew! Pew! ...You're dead now.", "When I grow up I'm going to guard the gate like the real guards.",
	"Catch! ...Aw. You weren't ready."]
const KID_NAMES := ["Pip", "Rory", "Tilly", "Max", "Nora", "Finn", "Lulu", "Sam", "Wren Jr.", "Theo"]
const KID_LINES := ["Mom says I can't go past the wall. I wasn't going to. Much.", "Do you have any candy? No? OK.",
	"I'm on lookout. If I see a zombie I yell really loud.", "My dad fixes the fence every day. He's the best at it.",
	"Tag! You're it. ...You're not going to play, are you."]
const SKIN := ["#f2c9a6", "#e8b48f", "#d39a72", "#b57a52", "#8d5a3a", "#6a4028"]
const WALKABLE := ["grass", "road", "pave", "dirt", "sand", "bridge", "floor", "floor_oak", "floor_tile", "floor_carpet", "floor_concrete"]

static var folk: Array = []
static var map_id := ""
static var _day := -1

## Make (or keep) the people for the map you're on.
static func refresh(m: GameMap) -> void:
	_refresh(m)
	Faces.dress(folk)      # Dec 14: each person looks like their conversation face

static func _refresh(m: GameMap) -> void:
	if m == null:
		folk = []
		groups = []
		map_id = ""
		return
	if m.id == map_id and int(Game.state.day) == _day:
		return
	map_id = m.id
	_day = int(Game.state.day)
	folk = []
	groups = []
	var plan: Dictionary = PLACES.get(m.id, {}).duplicate()
	var fest := Festivals.today()
	if m.id == "town" and not fest.is_empty():
		plan["crowd"] = 5 if str(fest.get("id", "")) == "supper" else 10
		plan["merchant"] = 1
	var camp: bool = m.id == "town" and Game.state.has("day") and (Refugees.stage() == 1 or Refugees.camp_up())
	# the refugees elsewhere: wintering at Gull Point, or living in Riverside Row; and at the Long Night Supper
	var row: bool = Game.state.has("day") and ((m.id == "coast" and Refugees.at_coast()) or (m.id in [Riverside.ID, "rv_voss"] and Refugees.moved_in()))
	var supper: bool = m.id == "town" and Game.state.has("day") and str(fest.get("id", "")) == "supper" and Refugees.stage() >= 2
	if m.id == "archive" and Relics.open():
		plan = {"curio_keeper": 1, "browse": 1}
	if m.id.begins_with("thome_"):
		plan = {"resident": 1}
	var tav: bool = m.id == "tavern" and Game.state.has("day") and Restoration.done("tavern")      # Dec 12: an evening crowd
	if plan.is_empty() and not camp and not row and not supper and not tav:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d|%d" % [m.id, int(Game.state.seed), _day])
	var used := {}
	var anchors := {"repair": [], "guard": [], "camp": [], "tend": [], "queue": [], "drill": [], "fire": []}
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.get("rpost", false): continue      # the riverbank posts have their own guards
		match str(o.type):
			"sandbags", "barricade", "rubble", "fence": anchors.repair.append(o)
			"district_gate": anchors.guard.append(o)
			"campfire_ring", "campfire": anchors.camp.append(o)
			"watch_fire": anchors.fire.append(o)
			"garden_bed": anchors.tend.append(o)
			"ration_stall": anchors.queue.append(o)
			"range_target": anchors.drill.append(o)
	if m.id == "town":
		# armed guards on every road into town, facing out
		var guns := ["carbine", "bolt_action_rifle", "double_barrel_shotgun", "carbine"]
		for p in TownDress.POSTS:
			var spot := Vector2i(int(p[0]), int(p[1]))
			if not _ok(m, spot.x, spot.y) or used.has(spot): continue
			used[spot] = true
			var g := _make(r, "guard", spot, str(p[2]))
			g.post = str(p[2])
			g.gun = guns[r.randi() % guns.size()]
			folk.append(g)
		# Dec 5: two guards on each riverbank post, out day and night: one walks its length, one watches the river
		for bank in RiverPosts.banks(m):
			var sp: Array = RiverPosts.guard_spots(bank)
			var pg := _make(r, "patrol", sp[0], "right")
			pg.gun = guns[r.randi() % guns.size()]
			pg.beat = [Vector2(sp[0].x * 16 + 8, sp[0].y * 16 + 14), Vector2(sp[1].x * 16 + 8, sp[1].y * 16 + 14)]
			pg.hours = [0, 1440]
			pg.rpost = true
			folk.append(pg)
			used[sp[0]] = true
			if not m.objects.has(GameMap.k(sp[2].x, sp[2].y)):
				var wg := _make(r, "guard", sp[2], "up")
				wg.post = "up"
				wg.gun = guns[(r.randi() + 1) % guns.size()]
				wg.rpost = true
				folk.append(wg)
				used[sp[2]] = true
	if camp:
		_camp_folk(m, r, used)
	if row:
		_row_folk(m, r, used)
	if supper:
		_supper_folk(m, r, used, fest)
	if tav:
		folk.append_array(Tavern.patrons(m, r, used))
		# a server walks the floor between the tables
		var sv := _make(r, "browse", Vector2i(12, 8), "down")
		sv.hours = [Tavern.OPEN, Tavern.CLOSE]
		sv.name = "Della"
		sv.lines = ["Be with you in a minute, hon.", "Table six wants another round. Table six always wants another round.", "Mind your feet, these trays are heavy."]
		folk.append(sv)
	for role in plan:
		for i in int(plan[role]):
			match role:
				"repair", "guard":
					var list: Array = anchors[role]
					if list.is_empty(): continue
					var o: Dictionary = list[r.randi() % list.size()]
					# guards stand on the road through their gate; repairers by their wall
					var spot := _free_near(m, int(o.x), int(o.y) + 1, r, used, ["road", "dirt", "bridge", "pave"] if role == "guard" else WALKABLE)
					if spot.x < 0: continue
					folk.append(_make(r, role, spot, "up"))
				"chat":
					var spot := _random_spot(m, r, used, ["pave"])
					if spot.x < 0: continue
					var a := _make(r, "chat", spot, "right")
					var b := _make(r, "chat", spot + Vector2i(2, 0), "left")
					a.mate = folk.size() + 1; b.mate = folk.size()
					folk.append(a); folk.append(b)
				"tend":
					# someone weeding a communal bed, crouched at its front edge
					if anchors.tend.is_empty(): continue
					var o: Dictionary = anchors.tend[r.randi() % anchors.tend.size()]
					var spot := _free_near(m, int(o.x) + r.randi_range(0, 1), int(o.y) + 1, r, used)
					if spot.x < 0: continue
					folk.append(_make(r, "tend", spot, "up"))
				"patrol":
					var spot := _random_spot(m, r, used, ["road"])
					if spot.x < 0: continue
					var g := _make(r, "patrol", spot, "right")
					g.gun = ["carbine", "bolt_action_rifle", "double_barrel_shotgun"][r.randi() % 3]
					g.beat = [g.pos, g.pos + Vector2(16 * (8 if r.randf() < 0.5 else -8), 0)]
					folk.append(g)
				"queue":
					# a line at the ration depot, with someone handing out shares behind the stall
					if anchors.queue.is_empty(): continue
					var o: Dictionary = anchors.queue[0]
					var sx := int(o.x); var sy := int(o.y)
					var line := [[sx + 1, sy + 1, "up"], [sx + 3, sy + 2, "left"], [sx + 5, sy + 2, "left"], [sx + 7, sy + 2, "left"], [sx + 9, sy + 2, "left"]]
					for q in line:
						var c := Vector2i(int(q[0]), int(q[1]))
						if not m.in_bounds(c.x, c.y) or m.is_solid(c.x, c.y) or used.has(c): continue
						used[c] = true
						folk.append(_make(r, "queue", c, str(q[2])))
					var srv := Vector2i(sx + 2, sy - 1)
					if m.in_bounds(srv.x, srv.y) and not m.is_solid(srv.x, srv.y):
						folk.append(_make(r, "server", srv, "down"))
				"drill":
					# volunteers with rifles facing the targets, and an instructor watching them
					if anchors.drill.size() < 2: continue
					var t0: Dictionary = anchors.drill[0]
					var tx := int(t0.x); var ty := int(t0.y)
					for k in 3:
						var c := Vector2i(tx + 1 + k * 2, ty + 4)
						if m.is_solid(c.x, c.y): continue
						var d := _make(r, "drill", c, "up")
						d.gun = "bolt_action_rifle"
						folk.append(d)
					var ins := Vector2i(tx - 1, ty + 5)
					if not m.is_solid(ins.x, ins.y): folk.append(_make(r, "instructor", ins, "right"))
				"crowd":
					# festival-goers round the fountain (Festivals.center), out for the festival's hours
					var spot := _free_near(m, Festivals.center.x + r.randi_range(-8, 8), Festivals.center.y + r.randi_range(-4, 6), r, used, ["pave", "grass"])
					if spot.x < 0: continue
					var cf := _make(r, "crowd", spot, ["up", "left", "right", "down"][r.randi() % 4])
					cf.hours = [int(fest.open), int(fest.close)]
					folk.append(cf)
				"merchant":
					for kk in m.objects:
						var so: Dictionary = m.objects[kk]
						if so.get("merchant", false):
							var mc := _make(r, "merchant", Vector2i(int(so.x) + 1, int(so.y) - 1), "down")
							mc.name = str(fest.keeper).capitalize()
							mc.hours = [int(fest.open), int(fest.close)]
							if Data.shops.has("festival"): Data.shops.festival.look = mc.look
							folk.append(mc)
							break
				"resident":
					# whoever lives here, pottering about at home while the door is open (TownDress.RESIDENTS)
					var idx := int(m.id.substr(6))
					var spot := _free_near(m, 6, 6, r, used)
					if spot.x < 0: continue
					var rs := _make(r, "resident", spot, "down")
					rs.name = str(TownDress.resident(idx)[0])
					rs.lines = TownDress.resident(idx)[1]
					rs.hours = [TownDress.OPEN, TownDress.CLOSE]
					folk.append(rs)
				"curio_keeper":
					# Mabel behind her counter during shop hours
					var mk := _make(r, "curio_keeper", Vector2i(6, 3), "down")
					mk.name = Relics.KEEPER
					mk.look = Relics.KEEPER_LOOK.duplicate()
					mk.hours = [Relics.OPEN, Relics.CLOSE]
					folk.append(mk)
				"browse":
					var spot := Vector2i(-1, -1)
					for tries in 60:
						var c := Vector2i(r.randi_range(1, m.w - 2), r.randi_range(SHOP_FLOOR_Y, m.h - 3))
						if _ok(m, c.x, c.y) and not used.has(c) and absi(c.x - m.w / 2) > 0:
							spot = c
							break
					if spot.x < 0: continue
					used[spot] = true
					folk.append(_make(r, "browse", spot, "up"))
				"walk":
					var spot := _random_spot(m, r, used, ["pave", "road"])
					if spot.x < 0: continue
					folk.append(_make(r, "walk", spot, "down"))
				"play":
					# Dec 7 (Daniel: kids playing, "pretend zombie attack", throwing a ball, tag, toy guns): a group of
					# four on an open patch of ground, taking turns at games (`_play_group`)
					var pc := _open_patch(m, r, used, 3)
					if pc.x < 0: continue
					var g := {"c": Vector2(pc.x * 16 + 8, pc.y * 16 + 14), "kids": [], "game": "", "t": 0.0, "it": 0, "say_t": 0.0, "ball": {}}
					for k in 4:
						var kf := _make(r, "play", pc + Vector2i([-1, 1, -1, 1][k], [0, 0, 1, 1][k]), "down")
						kf.look = MiChars.child_look(r.randi() % 1000)
						kf.name = KID_NAMES[r.randi() % KID_NAMES.size()]
						kf.lines = PLAY_LINES
						kf.hours = [480, 1110]
						kf.group = g
						kf.gi = k
						kf.home = kf.pos
						g.kids.append(kf)
						folk.append(kf)
					groups.append(g)
				"kid":
					# Dec 7: town children (the Modern Interiors kids set), wandering about by day like the walkers
					var spot := _random_spot(m, r, used, ["pave", "road", "grass"])
					if spot.x < 0: continue
					var kf := _make(r, "walk", spot, "down")
					kf.look = MiChars.child_look(r.randi() % 1000)
					kf.name = KID_NAMES[r.randi() % KID_NAMES.size()]
					kf.lines = KID_LINES
					kf.hours = [480, 1140]      # home before dark
					folk.append(kf)
				"fireside":
					# two people warming their hands at a watch fire, at two of the fires each day (Dec 2)
					if anchors.fire.is_empty(): continue
					anchors.fire.sort_custom(func(a1, b1): return int(a1.x) * 1000 + int(a1.y) < int(b1.x) * 1000 + int(b1.y))
					var fo: Dictionary = anchors.fire[(i / 2 + _day) % anchors.fire.size()]
					var off2: Vector2i = [Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(1, 0)][i % 2 + (2 if r.randf() < 0.3 else 0)]
					var spot := _free_near(m, int(fo.x) + off2.x, int(fo.y) + off2.y, r, used)
					if spot.x < 0: continue
					var dx2 := int(fo.x) - spot.x
					var dy2 := int(fo.y) - spot.y
					var dir2 := ("right" if dx2 > 0 else "left") if absi(dx2) >= absi(dy2) else ("down" if dy2 > 0 else "up")
					folk.append(_make(r, "fireside", spot, dir2))
				"camp":
					if anchors.camp.is_empty(): continue
					var c: Dictionary = anchors.camp[0]
					var around := [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-1, -2)]
					var off: Vector2i = around[i % around.size()]
					var spot := _free_near(m, int(c.x) + off.x, int(c.y) + off.y, r, used)
					if spot.x < 0: continue
					var dir := "right" if off.x < 0 else ("left" if off.x > 0 else ("up" if off.y > 0 else "down"))
					folk.append(_make(r, "camp", spot, dir))

## The refugees (Refugees): the Voss family waiting at the bridge, or the camp on the south bank with its cook,
## people round the fire and by the shelters, and two peace officers walking its edge. Worn, faded, grimy clothes.
static func _camp_folk(m: GameMap, r: RandomNumberGenerator, used: Dictionary) -> void:
	if Refugees.stage() == 1:
		for i in Refugees.BRIDGE.size():
			var b: Array = Refugees.BRIDGE[i]
			var f := _make(r, "arrival_lead" if i == 0 else "arrival", Vector2i(int(b[0]), int(b[1])), str(b[2]))
			f.name = Refugees.FAMILY[i] + " Voss"
			if Refugees.FAMILY[i] == "Ilse": f.look = ILSE.duplicate(true); f.lines = ILSE_LINES      # Dec 7: Mara's young daughter
			f.look.grimy = true
			f.hours = [0, 1440]
			used[Vector2i(int(b[0]), int(b[1]))] = true
			folk.append(f)
		var ob: Array = Refugees.BRIDGE_OFFICER
		var o := _make(r, "officer", Vector2i(int(ob[0]), int(ob[1])), str(ob[2]))
		o.name = Refugees.OFFICERS[0]
		o.look.mi_acc = "06_Policeman_Hat_01"
		o.hours = [0, 1440]
		folk.append(o)
		return
	var curfew := str(Refugees.st().outcome) == "curfew"
	var c := Refugees.BONFIRE
	var ring := [Vector2i(-2, -1), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(2, 1), Vector2i(0, -1), Vector2i(-3, 0), Vector2i(3, 0)]
	var n := mini(ring.size(), 2 + Refugees.shelters() - (2 if curfew else 0))
	for i in n:
		var spot := _free_near(m, c.x + ring[i].x, c.y + ring[i].y, r, used)
		if spot.x < 0: continue
		var dir := "right" if spot.x < c.x else ("left" if spot.x > c.x else ("down" if spot.y < c.y else "up"))
		var f := _make(r, "refugee", spot, dir)
		f.look.grimy = true
		if i == 0: f.name = "Mara"; f.mara = true
		if i == 1:      # Dec 7: Ilse by the fire, close to her mother
			f.name = "Ilse"; f.look = ILSE.duplicate(true); f.look.grimy = true; f.lines = ILSE_LINES
		if curfew: f.hours = [360, 1260]
		if _supper_today(): f.hours = [0, Festivals.FEST["Long Night Supper"].open]
		folk.append(f)
	var ck := _make(r, "camp_cook", Refugees.COOKPOT + Vector2i(-1, 0), "right")
	ck.name = Refugees.COOK
	ck.look.grimy = true
	if _supper_today(): ck.hours = [0, Festivals.FEST["Long Night Supper"].open]
	folk.append(ck)
	for i in 2:
		var g := _make(r, "patrol", Vector2i(Refugees.CAMP.position.x + 1 + i * 20, Refugees.CAMP.position.y), "right")
		g.role = "officer"
		g.name = Refugees.OFFICERS[i]
		g.look.mi_acc = "06_Policeman_Hat_0%d" % (1 + i)
		g.gun = "pistol_9mm"
		g.beat = [g.pos, g.pos + Vector2(16 * 18, 0)]
		g.hours = [0, 1440]
		folk.append(g)

static func _supper_today() -> bool:
	return str(Festivals.today().get("id", "")) == "supper"

## The refugees away from the south bank: the families wintering on the beach at Gull Point (Mara keeps a list),
## or Riverside Row (Mara at her trading post, Nell at her kitchen, neighbours about the lane and the gardens,
## and while the Row is struggling a peace officer still walks past in the evening), or Tomas at home.
static func _row_folk(m: GameMap, r: RandomNumberGenerator, used: Dictionary) -> void:
	if m.id == "coast":
		var c := Refugees.COAST_FIRE
		var ring := [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-1, -2)]
		for i in ring.size():
			var spot := _free_near(m, c.x + ring[i].x, c.y + ring[i].y, r, used)
			if spot.x < 0: continue
			var f := _make(r, "coast_mara" if i == 0 else "coast_camp", spot, "right" if spot.x < c.x else "left")
			f.look.grimy = true
			f.hours = [0, 1440]
			if i == 0: f.name = "Mara"
			folk.append(f)
		return
	if m.id == "rv_voss":
		var spot := _free_near(m, 6, 6, r, used)
		if spot.x < 0: return
		var t := _make(r, "resident", spot, "down")
		t.name = "Tomas Voss"
		t.lines = Riverside.LINES.tomas
		t.hours = [Riverside.OPEN, Riverside.CLOSE]
		folk.append(t)
		return
	var tr := Riverside.tier()
	var cy := Riverside.CROSS_Y
	var lines: Array = Riverside.LINES["row_%d" % tr]
	var mara := _make(r, "rv_mara", Vector2i(7, cy + 3), "down")
	mara.name = "Mara"
	mara.hours = [480, 1140]
	used[Vector2i(7, cy + 3)] = true
	folk.append(mara)
	var nell := _make(r, "rv_nell", Vector2i(30, cy + 3), "down")
	nell.name = Refugees.COOK
	nell.hours = [600, 1260]
	used[Vector2i(30, cy + 3)] = true
	folk.append(nell)
	for i in 2 + tr * 2:
		var at := Vector2i([4, 12, 18, 25, 35, 40][i % 6], cy + (0 if i % 2 == 0 else 1))
		var spot := _free_near(m, at.x, at.y, r, used)
		if spot.x < 0: continue
		var f := _make(r, "row", spot, ["up", "down", "left", "right"][r.randi() % 4])
		f.lines = lines
		if tr == 0: f.look.grimy = true
		folk.append(f)
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type == "garden_bed" and r.randf() < 0.5:
			var spot := _free_near(m, int(o.x), int(o.y) + 1, r, used)
			if spot.x < 0: continue
			var g := _make(r, "tend", spot, "up")
			g.lines = lines
			folk.append(g)
	if tr == 0:
		var o := _make(r, "officer", Vector2i(3, cy), "right")
		o.name = Refugees.OFFICERS[1]
		o.look.mi_acc = "06_Policeman_Hat_02"
		o.gun = "pistol_9mm"
		o.beat = [o.pos, o.pos + Vector2(16 * 36, 0)]
		o.hours = [1080, 1440]
		folk.append(o)

## The Long Night Supper: the camp (or, if the town sent it away, Mara and a few who came down from the coast for
## the night; or the Row in later years) along the near side of the long table, from 5 pm.
static func _supper_folk(m: GameMap, r: RandomNumberGenerator, used: Dictionary, fest: Dictionary) -> void:
	var n := 6
	if Refugees.camp_up(): n = 2 + Refugees.shelters()
	elif Refugees.at_coast(): n = 3
	var k := mini(n, Festivals.seats.size())
	for i in k:
		var sp: Array = Festivals.seats[i * Festivals.seats.size() / maxi(1, k)]     # spread along the bench
		var tile: Vector2i = sp[0]
		if used.has(tile) or m.is_solid(tile.x, tile.y): continue
		used[tile] = true
		var f := _make(r, "refugee" if Refugees.stage() == 2 else "row", tile, "up")
		if Refugees.stage() == 2: f.look.grimy = true
		else: f.lines = Riverside.LINES["row_%d" % Riverside.tier()]
		if i == 0: f.name = "Mara"
		f.hours = [int(fest.open), int(fest.close)]
		f.seated = true
		folk.append(f)

static func _make(r: RandomNumberGenerator, role: String, tile: Vector2i, dir: String) -> Dictionary:
	var look := {"skin": SKIN[r.randi() % SKIN.size()]}
	for part in ["body", "eyes", "outfit", "hair"]:
		var ks: Array = MiChars.keys(part)
		# leave out the add-on uniforms (soldier, firefighter...) and keep townsfolk in everyday clothes
		# (Dec 7: the Modern Farm work clothes, 50 and up, are everyday clothes too)
		ks = ks.filter(func(k): return not (part == "outfit" and int(str(k).substr(0, 2)) >= 40 and int(str(k).substr(0, 2)) < 50))
		if not ks.is_empty(): look["mi_" + part] = ks[r.randi() % ks.size()]
	var accs: Array = MiChars.keys("acc").filter(func(k): return int(str(k).substr(0, 2)) < 20)
	look.mi_acc = accs[r.randi() % accs.size()] if (r.randf() < 0.35 and not accs.is_empty()) else ""
	var p := Vector2(tile.x * 16 + 8, tile.y * 16 + 14)
	return {"name": NAMES[r.randi() % NAMES.size()], "look": look, "role": role, "pos": p, "home": p, "dir": dir,
		"face": dir, "frame": 0, "walk_t": 0.0, "moving": false, "t": r.randf() * 3.0, "goal": null, "line": r.randi() % 4,
		"seed": r.randi() % 1000}

static func _ok(m: GameMap, x: int, y: int) -> bool:
	return m.in_bounds(x, y) and not m.is_solid(x, y) and str(m.tile_at(x, y)) in WALKABLE and not m.objects.has(GameMap.k(x, y))

static func _free_near(m: GameMap, x: int, y: int, r: RandomNumberGenerator, used: Dictionary, kinds := WALKABLE) -> Vector2i:
	for rad in range(0, 7):
		for tries in 12:
			var tx := x + r.randi_range(-rad, rad); var ty := y + r.randi_range(-rad / 2, rad)
			if _ok(m, tx, ty) and str(m.tile_at(tx, ty)) in kinds and not used.has(Vector2i(tx, ty)):
				used[Vector2i(tx, ty)] = true
				return Vector2i(tx, ty)
	return Vector2i(-1, -1)

static func _random_spot(m: GameMap, r: RandomNumberGenerator, used: Dictionary, kinds: Array) -> Vector2i:
	for tries in 200:
		var tx := r.randi_range(2, m.w - 3); var ty := r.randi_range(2, m.h - 3)
		if str(m.tile_at(tx, ty)) in kinds and _ok(m, tx, ty) and _ok(m, tx + 2, ty) and not used.has(Vector2i(tx, ty)):
			used[Vector2i(tx, ty)] = true
			return Vector2i(tx, ty)
	return Vector2i(-1, -1)

## Is this person out right now?
static var groups := []      # Dec 7: kids' play groups in the current map

## The middle of an open patch of ground (every tile within rad walkable), or (-1, -1).
static func _open_patch(m: GameMap, r: RandomNumberGenerator, used: Dictionary, rad: int) -> Vector2i:
	for tries in 300:
		var c := Vector2i(r.randi_range(rad + 2, m.w - rad - 3), r.randi_range(rad + 2, m.h - rad - 3))
		if not str(m.tile_at(c.x, c.y)) in ["grass", "pave"]: continue
		var ok := true
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if not _ok(m, c.x + dx, c.y + dy) or used.has(Vector2i(c.x + dx, c.y + dy)): ok = false; break
			if not ok: break
		if ok:
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1): used[Vector2i(c.x + dx, c.y + dy)] = true
			return c
	return Vector2i(-1, -1)

const PLAY_R := 52.0      # how far from the middle of their patch the kids run
const GAMES := ["tag", "zombie", "ball", "soldiers"]

## One play group's turn: switch games now and then, then move every kid for the game being played.
static func _play_group(m: GameMap, g: Dictionary, dt: float) -> void:
	g.t = float(g.t) - dt
	g.say_t = float(g.say_t) - dt
	var kids: Array = g.kids
	if float(g.t) <= 0.0 or str(g.game) == "":
		var i := GAMES.find(str(g.game))
		g.game = GAMES[(i + 1 + randi() % 2) % GAMES.size()] if i >= 0 else GAMES[randi() % GAMES.size()]
		g.t = randf_range(16.0, 24.0)
		g.it = randi() % kids.size()
		g.ball = {"from": 0, "to": 1, "u": 0.0}
		for k in kids.size():
			var kf: Dictionary = kids[k]
			kf.erase("gun")
			if (g.game == "zombie" and k != int(g.it) and k % 2 == 0) or g.game == "soldiers":
				kf.gun = "toy_gun" if k % 2 == 0 else "toy_gun_blue"
		_kid_say(kids[int(g.it)], {"tag": "You're it!", "zombie": "I'm the zombie! Braaains!", "ball": "Catch!", "soldiers": "Squad, follow me!"}[g.game], g)
	var it: Dictionary = kids[int(g.it)]
	match str(g.game):
		"tag":
			var tgt = _nearest_kid(kids, it)
			if float(it.get("rest", 0.0)) > 0.0:
				it.rest = float(it.rest) - dt
				_kid_move(m, it, Vector2.ZERO, 0.0, dt, g)
			elif tgt != null:
				_kid_move(m, it, tgt.pos - it.pos, 40.0, dt, g)
				if it.pos.distance_to(tgt.pos) < 9.0:
					_kid_say(it, ["Tag! You're it!", "Got you!", "You're it!"][randi() % 3], g, true)
					g.it = int(tgt.gi)
					tgt.rest = 1.2
			for kf in kids:
				if is_same(kf, it): continue
				var away: Vector2 = kf.pos - it.pos
				_kid_move(m, kf, away if away.length() < 44.0 else _drift(kf), 38.0 if away.length() < 44.0 else 12.0, dt, g)
		"zombie":
			var tgt2 = _nearest_kid(kids, it)
			if tgt2 != null:
				_kid_move(m, it, tgt2.pos - it.pos, 16.0, dt, g)
				if float(g.say_t) <= 0.0: _kid_say(it, ["Braaains!", "Rrraaagh!", "Brains... brains..."][randi() % 3], g)
				if it.pos.distance_to(tgt2.pos) < 9.0:
					_kid_say(tgt2, "Nooo! I'm a zombie now!", g, true)
					it.erase("gun")
					g.it = int(tgt2.gi)
					tgt2.erase("gun")
			for kf in kids:
				if is_same(kf, it): continue
				var away2: Vector2 = kf.pos - it.pos
				if kf.has("gun"):
					# the brave ones stand and "shoot"
					_kid_move(m, kf, away2 if away2.length() < 22.0 else Vector2.ZERO, 30.0, dt, g)
					kf.dir = _face(it.pos - kf.pos)
					if float(g.say_t) <= 0.0 and randf() < 0.5: _kid_say(kf, ["Pew! Pew!", "Bang bang!", "Take that, zombie!"][randi() % 3], g)
				else:
					_kid_move(m, kf, away2 if away2.length() < 50.0 else _drift(kf), 36.0 if away2.length() < 50.0 else 10.0, dt, g)
					if away2.length() < 30.0 and float(g.say_t) <= 0.0 and randf() < 0.3: _kid_say(kf, "Aaah! Zombie!", g)
		"ball":
			var a: Dictionary = kids[0]
			var b: Dictionary = kids[1]
			_kid_move(m, a, (g.c + Vector2(-30, 0)) - a.pos, 30.0, dt, g)
			_kid_move(m, b, (g.c + Vector2(30, 0)) - b.pos, 30.0, dt, g)
			if a.pos.distance_to(g.c + Vector2(-30, 0)) < 3.0: a.dir = "right"
			if b.pos.distance_to(g.c + Vector2(30, 0)) < 3.0: b.dir = "left"
			var bl: Dictionary = g.ball
			bl.u = float(bl.u) + dt / 1.1
			if float(bl.u) >= 1.0:
				bl.u = 0.0
				var f0 := int(bl.from)
				bl.from = int(bl.to); bl.to = f0
				if randf() < 0.15: _kid_say(kids[int(bl.from)], ["Got it!", "Nice throw!", "Catch!"][randi() % 3], g)
			for k in range(2, kids.size()):
				var kf2: Dictionary = kids[k]
				_kid_move(m, kf2, (g.c + Vector2(-12 + (k - 2) * 24, 20)) - kf2.pos, 24.0, dt, g)
				kf2.dir = "up"
		"soldiers":
			# the leader walks a small square; the rest follow in a line, toy guns up; at the end they all aim
			var lead: Dictionary = kids[0]
			var corners := [Vector2(-36, -16), Vector2(36, -16), Vector2(36, 16), Vector2(-36, 16)]
			var leg := int(g.get("leg", 0)) % 4
			var goal: Vector2 = g.c + corners[leg]
			if float(g.t) > 4.0:
				_kid_move(m, lead, goal - lead.pos, 22.0, dt, g)
				if lead.pos.distance_to(goal) < 3.0: g.leg = leg + 1
				for k in range(1, kids.size()):
					var prev: Dictionary = kids[k - 1]
					var kf3: Dictionary = kids[k]
					var to: Vector2 = prev.pos - kf3.pos
					_kid_move(m, kf3, to if to.length() > 12.0 else Vector2.ZERO, 22.0, dt, g)
			else:
				for kf4 in kids:
					_kid_move(m, kf4, Vector2.ZERO, 0.0, dt, g)
					kf4.dir = "right"
				if float(g.say_t) <= 0.0: _kid_say(lead, ["Ready... aim... fire!", "Pew pew pew!"][randi() % 2], g)

static func _kid_say(f: Dictionary, text: String, g: Dictionary, force := false) -> void:
	if not force and float(g.say_t) > 0.0: return
	g.say_t = 2.2
	if Game.map != null and Game.map.id == map_id:
		Game.floaters.append({"text": text, "pos": f.pos + Vector2(0, -24), "t": 1.4, "color": Color("#fff6d8")})

static func _nearest_kid(kids: Array, me: Dictionary):
	var best = null
	var bd := 1e9
	for k in kids:
		if is_same(k, me): continue
		var d: float = me.pos.distance_to(k.pos)
		if d < bd: bd = d; best = k
	return best

static func _drift(f: Dictionary) -> Vector2:
	# a lazy wander toward a spot of its own near home
	var t := float(Time.get_ticks_msec()) / 1000.0 * 0.6 + float(f.seed)
	return (f.home + Vector2(sin(t) * 20.0, cos(t * 0.8) * 12.0)) - f.pos

static func _face(v: Vector2) -> String:
	return ("left" if v.x < 0 else "right") if absf(v.x) > absf(v.y) else ("up" if v.y < 0 else "down")

## A step for a playing kid: toward v at this speed, kept on walkable ground and near the group's patch.
static func _kid_move(m: GameMap, f: Dictionary, v: Vector2, speed: float, dt: float, g: Dictionary) -> void:
	if v.length() < 1.0 or speed <= 0.0:
		f.moving = false
		return
	var np: Vector2 = f.pos + v.normalized() * speed * dt
	if np.distance_to(g.c) > PLAY_R: np = g.c + (np - g.c).normalized() * PLAY_R
	if not _ok(m, int(np.x / 16), int(np.y / 16)):
		f.moving = false
		return
	f.pos = np
	f.dir = _face(v)
	f.walk_t = float(f.walk_t) + dt
	f.frame = int(f.walk_t / 0.11) % 6
	f.moving = true

static func present(f: Dictionary) -> bool:
	var tm := int(Game.state.time)
	if f.has("hours"): return tm >= int(f.hours[0]) and tm < int(f.hours[1])
	return f.role == "guard" or (tm >= DAY[0] and tm < DAY[1])

static func update(dt: float) -> void:
	var m: GameMap = Game.map
	refresh(m)
	for g in groups:
		if not g.kids.is_empty() and present(g.kids[0]): _play_group(m, g, dt)
	for f in folk:
		f.t = float(f.t) - dt
		if f.role == "play": continue
		if f.role == "walk" or f.role == "browse" or f.role == "resident":
			_walk(m, f, dt)
		elif f.role == "patrol" or (f.role == "officer" and f.has("beat")):
			_patrol(f, dt)
		elif float(f.t) <= 0:
			f.t = 3.0 + float(f.seed % 5)
			match f.role:
				"refugee", "arrival":
					Game.emote(f, ["dots", "sweat", "dots", "question"][(int(f.seed) + int(Game.state.time)) % 4], 1.6)
				"chat", "camp", "crowd", "fireside":
					Game.emote(f, EMOTES[(int(f.seed) + int(Game.state.time)) % EMOTES.size()], 1.6)
				"guard":
					if f.has("post"):
						# mostly watching the road out, now and then a look along the wall
						var side: Array = {"left": ["up", "down"], "right": ["up", "down"], "up": ["left", "right"], "down": ["left", "right"]}[f.post]
						var k: int = (int(f.seed) + int(Game.state.time / 10)) % 5
						f.dir = f.post if k < 3 else side[k - 3]
					else:
						f.dir = ["up", "left", "right", "up"][(int(f.seed) + int(Game.state.time / 10)) % 4]
				"repair", "tend":
					if (int(f.seed) + int(Game.state.time)) % 3 == 0: Game.emote(f, "sweat", 1.2)
				"instructor":
					Game.emote(f, ["dots", "question", "music"][(int(f.seed) + int(Game.state.time)) % 3], 1.4)

## Up and down a stretch of road with a rifle, pausing at each end.
static func _patrol(f: Dictionary, dt: float) -> void:
	var beat: Array = f.beat
	var goal: Vector2 = beat[int(f.get("leg", 0)) % 2]
	var d: Vector2 = goal - f.pos
	if d.length() < 2.0:
		f.moving = false
		f.frame = 0
		if float(f.t) <= 0:
			f.leg = int(f.get("leg", 0)) + 1
			f.t = 2.5
		return
	f.pos += d.normalized() * minf(d.length(), 22.0 * dt)
	f.dir = ("left" if d.x < 0 else "right") if abs(d.x) > abs(d.y) else ("up" if d.y < 0 else "down")
	f.walk_t = float(f.walk_t) + dt
	f.frame = int(f.walk_t / 0.14) % 6
	f.moving = true

static func _walk(m: GameMap, f: Dictionary, dt: float) -> void:
	if f.goal == null:
		f.moving = false
		if float(f.t) > 0: return
		# pick somewhere nearby that can be walked to in a straight line
		for tries in 20:
			var reach := 120.0 if tries < 10 else 60.0
			if f.role == "browse" or f.role == "resident": reach = 40.0
			var g: Vector2 = f.home + Vector2(randf_range(-reach, reach), randf_range(-reach * 0.75, reach * 0.75))
			var ok: bool = not (f.role == "browse" and int(g.y / 16) < SHOP_FLOOR_Y)
			var lv := m.level(int(f.pos.x / 16), int(f.pos.y / 16))
			for s in 12:
				var q: Vector2 = f.pos.lerp(g, (s + 1) / 12.0)
				if not _ok(m, int(q.x / 16), int(q.y / 16)) or m.level(int(q.x / 16), int(q.y / 16)) != lv: ok = false; break
			if ok:
				f.goal = g
				break
		f.t = 1.5 + randf() * 3.0
		return
	var d: Vector2 = f.goal - f.pos
	if d.length() < 2.0:
		f.goal = null
		return
	f.pos += d.normalized() * minf(d.length(), 28.0 * dt)
	f.dir = ("left" if d.x < 0 else "right") if abs(d.x) > abs(d.y) else ("up" if d.y < 0 else "down")
	f.walk_t = float(f.walk_t) + dt
	f.frame = int(f.walk_t / 0.12) % 6
	f.moving = true

## The animation each person shows now: [anim, frame].
static func anim(f: Dictionary, t: float) -> Array:
	if f.role == "patron": return Tavern.anim(f, t)
	if f.get("moving", false):
		return ["walk6", int(f.frame)]
	if f.role == "repair" or f.role == "tend":
		var cyc := fmod(t + float(f.seed) * 0.37, 1.4)
		return ["hit", int(cyc / 0.1)] if cyc < 0.6 else ["idle", 0]
	return ["idle", int(t / 0.18) + int(f.seed)]

## The person in front of the player, or null.
static func in_front(pos: Vector2, dirv: Vector2i) -> Variant:
	var f2: Vector2 = pos + Vector2(dirv.x * 14, -6 + dirv.y * 14)
	for f in folk:
		if present(f) and (f.pos + Vector2(0, -6)).distance_to(f2) < 14.0:
			return f
	return null

static func talk(f: Dictionary) -> void:
	if f.role == "arrival_lead":
		if not Talk.play("refugee_arrival"):
			Game.ui.say_as(f.name, f.look, Refugees.line("arrival", 0))
		return
	if f.role == "camp_cook":
		if not Talk.play("camp_nell"): Game.ui.open("camp")
		return
	if f.role == "rv_mara":
		Game.ui.open("shop", {"shop": "camp_swap"})
		return
	if f.role == "rv_nell":
		if Riverside.tier() >= 1: Game.ui.open("shop", {"shop": "rv_kitchen"})
		else: Game.ui.say_as(f.name, f.look, "I can barely feed the Row, love, let alone sell to anyone. If the board's list gets done, maybe.")
		return
	if f.role == "coast_mara":
		Game.ui.open("camp", {"where": "coast"})
		return
	if f.role == "coast_camp":
		f.dir = {"up": "down", "down": "up", "left": "right", "right": "left"}[Game.player.dir]
		f.t = 4.0
		Game.ui.say_as(f.name, f.look, Refugees.line("coast_camp", int(f.line) + int(Game.state.day)))
		return
	if f.role in ["refugee", "arrival", "officer", "camp_cook"]:
		f.dir = {"up": "down", "down": "up", "left": "right", "right": "left"}[Game.player.dir]
		f.t = 4.0
		var k: int = int(f.line) + int(Game.state.day)
		if f.get("mara", false) and Refugees.need_state("work").get("done", false):
			Game.ui.say_as(f.name, f.look, "My blanket's out by the board when I'm not cooking. Salvage for cheap, and I'll take any forage you've got.")
			return
		Game.ui.say_as(f.name, f.look, Refugees.line(f.role if f.role != "arrival" else "arrival", k))
		return
	if f.role == "curio_keeper":
		if not Talk.play("curio_mabel"):
			Game.ui.open("shop", {"shop": Relics.SHOP_ID})
		return
	if f.role == "merchant" and Data.shops.has("festival"):
		# a conversation written in Dialogic if there is one (Talk), otherwise straight to the stall
		if not Talk.play(str(Festivals.today().get("talk", ""))):
			Game.ui.open("shop", {"shop": "festival"})
		return
	var lines: Array = f.lines if f.has("lines") else LINES.get(f.role, LINES.walk)
	if Refugees.camp_up() and f.role in ["chat", "walk", "queue"] and (int(f.seed) + int(Game.state.day)) % 2 == 0:
		lines = Refugees.LINES.town_grumble
	elif Refugees.moved_in() and Game.map.id == "town" and f.role in ["chat", "walk", "queue", "tend", "crowd"] and (int(f.seed) + int(Game.state.day)) % 2 == 0:
		lines = Riverside.LINES["town_%d" % Riverside.tier()]
	f.dir = {"up": "down", "down": "up", "left": "right", "right": "left"}[Game.player.dir]
	f.t = 4.0
	Game.ui.say_as(f.name, f.look, lines[(int(f.line) + int(Game.state.day)) % lines.size()])
