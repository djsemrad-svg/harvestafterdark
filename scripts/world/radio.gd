class_name Radio
extends RefCounted
## The ham radio (Dec 2, Daniel's idea). A set on a little desk in the farmhouse from day 1 (a built-in, so older
## saves get it when the house is refitted). Every morning Lou, a voice on the Valley Relay, reads a bulletin:
##   - the weather today and tomorrow, with a word on what it means (frost, blizzards, storms);
##   - town news: festivals coming up, birthdays;
##   - now and then a horde sighted somewhere you can reach (put every one of them down for a reward), or a supply
##     cache left behind with infected round it (open it for good loot). Each lasts a few days, then it's gone;
##   - now and then a recipe a listener shared (a skill-locked recipe you can make early).
## The radio's light blinks red until you've listened to today's bulletin. Press E at it to listen.
## State: Game.state.radio = {log: [bulletins], heard: day, events: {id: {...}}, recipes: [recipe ids], n: counter}.

const VOICE := "Lou"
const STATION := "the Valley Relay"

## Where hordes and caches turn up, once you can get there.
const PLACES := {
	"mountain": {"name": "the Ridge Path", "open": "", "tags": ["wilderness", "vehicle"]},
	"residential": {"name": "the Residential District", "open": "residential", "tags": ["home", "police", "clothing"]},
	"industrial": {"name": "the Industrial District", "open": "industrial", "tags": ["hardware", "construction", "garage"]},
	"riverlands": {"name": "the Riverlands", "open": "riverlands", "tags": ["wilderness", "military"]},
	"halvorsen": {"name": "Halvorsen Biomedical", "open": "riverlands", "tags": ["lab", "military"]},
	"dry_creek": {"name": "the road to Dry Creek", "open": "industrial", "tags": ["garage", "gun_store"]},
	"coast": {"name": "Gull Point", "open": "coast", "tags": ["vehicle", "wilderness", "home"]},
}
const TABLE := [["shambler", 46], ["lurcher", 18], ["runner", 12], ["crawler", 10], ["screamer", 6], ["spitter", 8]]

const HORDE_CHANCE := 0.35       # each morning with no horde out there (from day 3)
const CACHE_CHANCE := 0.30       # each morning with no cache out there (from day 2)
const RECIPE_CHANCE := 0.18      # each morning from day 4, at most one every RECIPE_GAP days
const RECIPE_GAP := 4
const HORDE_DAYS := 3            # a horde is out there for this many days (today counts)
const CACHE_DAYS := 4
const KEEP_LOG := 14

const WEATHER := {
	"sun": ["Clear skies.", "Clear and dry. A good day to be outside."],
	"rain": ["Rain.", "Rain most of the day. It'll water your crops for you."],
	"storm": ["Thunderstorms.", "Thunderstorms: heavy rain and lightning. Your crops get watered; solar panels won't do much."],
	"wind": ["High winds.", "High winds. Hold on to your hat."],
	"fog": ["Fog.", "Thick fog, mostly in the low ground. Watch your step out there."],
	"snow": ["Snow.", "Snow. Wrap up warm if you're out after dark."],
	"blizzard": ["A blizzard.", "A blizzard. The cold gets into you fast out there, day or night. Stay near a fire or keep it short."],
}
const INTROS := ["This is %s on %s. Here's what we know this morning.", "Morning, everyone. %s here, on %s.", "%s on %s. Pour yourself something hot and listen up.",
	"You're listening to %s on %s. Let's get to it.", "Still here, still talking. %s, %s."]
const OUTROS := ["Stay safe. Lock your gates.", "That's the news. Look after each other.", "Keep your head down and your boots dry.",
	"If you've got something to share, you know where to find me. %s, signing off." % VOICE, "Same time tomorrow. Make sure you're there to hear it."]

static func st() -> Dictionary:
	if not Game.state.has("radio") or not (Game.state.radio is Dictionary):
		Game.state.radio = {}
	var r: Dictionary = Game.state.radio
	for k in [["log", []], ["heard", 0], ["events", {}], ["recipes", []], ["n", 0], ["last_recipe", -99]]:
		if not r.has(k[0]): r[k[0]] = k[1]
	return r

static func register(d) -> void:
	d.obj_defs["ham_radio"] = {"solid": true, "name": "Ham radio", "returns": "ham_radio", "indoor": true}
	d.obj_defs["radio_cache"] = {"solid": true, "fixture": true, "name": "Supply cache"}
	if d.items.has("ham_radio"):
		d.items.ham_radio.erase("todo")
		d.items.ham_radio.desc = "Listen to %s on %s each morning: the weather, town news, hordes, supply caches and the odd recipe. Your farmhouse already has one." % [VOICE, STATION]
		d.items.ham_radio.place = "ham_radio"
	d.weather_info["blizzard"] = {"name": "Blizzard", "waters": true}
	d.weather_info["wind"].name = "High winds"

static func rng_for(day: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(Game.state.seed) ^ (day * 1103515245) ^ 0x5ad10
	return r

# ================================================================ the morning bulletin
## Runs every morning (and on the first day). rep: the morning report, or null.
static func morning(rep) -> void:
	var R := st()
	var day := int(Game.state.day)
	if not R.log.is_empty() and int(R.log[-1].day) == day:
		return
	var r := rng_for(day)
	var items := []
	var special := false
	# 1. weather
	var today: String = str(Game.state.weather)
	var tomorrow: String = str(Game.state.weather_tomorrow)
	items.append({"kind": "weather", "icon": "weather", "text": "Today: %s Tomorrow: %s" % [WEATHER.get(today, ["", ""])[1], WEATHER.get(tomorrow, ["", ""])[0]]})
	if Game.state.get("frost_night", false):
		items.append({"kind": "weather", "icon": "weather", "text": "Frost tonight. Cover your young crops or they'll be set back."})
	if day == 1:
		items.append({"kind": "news", "icon": "sym_bulb", "text": "If you can hear this, your set works. I'm on every morning: the weather, the news from Brightwater, and anything worth going out for."})
	if day == 5:      # Dec 7: the story's first hint (Story, Elias's beat "elias_lights")
		items.append({"kind": "news", "icon": "sym_bulb", "text": "A couple of folks on the south road say they saw lights up at the old Halvorsen campus last night. First time since the first winter. Probably nothing. Stay clear all the same."})
	# 2. old events end
	for id in R.events.keys():
		var ev: Dictionary = R.events[id]
		if ev.get("done", false) or day > int(ev.until):
			if not ev.get("done", false):
				items.append({"kind": "news", "icon": "sym_hourglass", "text": ("The horde near %s has moved on." if ev.kind == "horde" else "Someone else got to the cache near %s.") % ev.where})
			end_event(id)
	# 3. town news
	for f in Data.festivals:
		for ahead in [0, 1, 3]:
			var dd: int = day + int(ahead)
			if Game.season(dd) == f.season and Game.day_of_season(dd) == int(f.day):
				var fd: Dictionary = Festivals.FEST.get(f.name, Festivals.PLAIN)
				var when: String = ["Today", "Tomorrow", "In three days"][[0, 1, 3].find(ahead)]
				items.append({"kind": "town", "icon": "sym_star", "text": "%s: the %s, on the Brightwater square from %s." % [when, f.name, Game.fmt_time(int(fd.open))]})
	for n in Data.npcs:
		var b: Dictionary = Data.npcs[n].birthday
		if b.season == Game.season() and int(b.day) == Game.day_of_season():
			items.append({"kind": "town", "icon": "sym_gift", "text": "Somebody in Brightwater has a birthday today: %s. Go on, bring something." % Data.npcs[n].name.split(" ")[0]})
	# 4. hordes and caches
	if day >= 3 and not has_kind("horde") and r.randf() < HORDE_CHANCE:
		var ev := start_horde(r)
		if not ev.is_empty():
			items.append({"kind": "horde", "icon": "sym_bolt", "text": ev.text, "ev": ev.id}); special = true
	if day >= 2 and not has_kind("cache") and r.randf() < CACHE_CHANCE:
		var ev2 := start_cache(r)
		if not ev2.is_empty():
			items.append({"kind": "cache", "icon": "sym_box", "text": ev2.text, "ev": ev2.id}); special = true
	# 5. a recipe
	if day >= 4 and day - int(R.last_recipe) >= RECIPE_GAP and r.randf() < RECIPE_CHANCE:
		var rc := teach_recipe(r)
		if rc != "":
			items.append({"kind": "recipe", "icon": "sym_book", "text": rc}); special = true
	var b2 := {"day": day, "intro": INTROS[r.randi() % INTROS.size()] % [VOICE, STATION], "outro": OUTROS[r.randi() % OUTROS.size()], "items": items}
	R.log.append(b2)
	while R.log.size() > KEEP_LOG: R.log.pop_front()
	if rep != null and special:
		rep.lines.append("The radio in the farmhouse is blinking: there's news worth hearing.")

static func has_kind(kind: String) -> bool:
	return st().events.values().any(func(ev): return ev.kind == kind and not ev.get("done", false))

static func today() -> Dictionary:
	var R := st()
	if R.log.is_empty(): return {}
	return R.log[-1] if int(R.log[-1].day) == int(Game.state.day) else {}

## True while today's bulletin hasn't been heard yet (the radio blinks).
static func news() -> bool:
	return not today().is_empty() and int(st().heard) < int(Game.state.day)

static func listen() -> void:
	st().heard = int(Game.state.day)

## The places a horde or cache can be today: open regions only.
static func open_places() -> Array:
	var out := []
	for mid in PLACES:
		var need: String = PLACES[mid].open
		if not Game.maps.has(mid): continue
		if need != "" and not Game.state.get("unlocked", {}).get(need, false): continue
		out.append(mid)
	return out

## A spot on the map you can walk to from where you come in: open ground with room round it, away from the way in.
## One flood fill from the entrances (respecting cliffs and steps), then a random pick from what it reached.
static func reachable(m: GameMap) -> Dictionary:
	var seen := {}
	var q := []
	for w in m.warps:
		var t := _free_near(m, int(w.x), int(w.y))
		if t.x >= 0: q.append(t)
	var head := 0
	for t in q: seen[t] = true
	while head < q.size():
		var p: Vector2i = q[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if seen.has(n) or not m.in_bounds(n.x, n.y) or m.is_solid(n.x, n.y): continue
			if not m.can_step(p.x, p.y, n.x, n.y): continue
			seen[n] = true
			q.append(n)
	return seen

static func pick_spot(m: GameMap, r: RandomNumberGenerator, solid_thing := false) -> Vector2i:
	var reach := reachable(m)
	if reach.is_empty(): return Vector2i(-1, -1)
	var starts := []
	for w in m.warps: starts.append(Vector2i(int(w.x), int(w.y)))
	var keys: Array = reach.keys()
	for tries in 200:
		var t: Vector2i = keys[r.randi() % keys.size()]
		if not m.tile_free(t.x, t.y) or m.is_ramp(t.x, t.y): continue
		if starts.any(func(s0): return Vector2(s0).distance_to(Vector2(t)) < 14.0): continue
		var room := 0
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if reach.has(t + Vector2i(dx, dy)): room += 1
		if room < 16: continue
		if solid_thing:      # a cache is solid: it may not cut off any part of the map
			m.solid_mask[t.y * m.w + t.x] = 1
			var after := reachable(m)
			m.solid_mask[t.y * m.w + t.x] = 0
			if after.size() < reach.size() - 1: continue
		return t
	return Vector2i(-1, -1)

static func _free_near(m: GameMap, x: int, y: int) -> Vector2i:
	for rad in 6:
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if m.in_bounds(x + dx, y + dy) and m.tile_free(x + dx, y + dy): return Vector2i(x + dx, y + dy)
	return Vector2i(-1, -1)

## "the north end of the Residential District" and so on, so the bulletin says roughly where.
static func where_text(m: GameMap, at: Vector2i, mid: String) -> String:
	var fx := float(at.x) / float(m.w)
	var fy := float(at.y) / float(m.h)
	var part := ""
	if fy < 0.33: part = "north"
	elif fy > 0.66: part = "south"
	if fx < 0.33: part = (part + "west") if part != "" else "west"
	elif fx > 0.66: part = (part + "east") if part != "" else "east"
	var nm: String = PLACES[mid].name
	if part == "": return "the middle of %s" % nm
	if part in ["north", "south", "east", "west"]: return "the %s end of %s" % [part, nm]
	return "the %s corner of %s" % [part, nm]

static func start_horde(r: RandomNumberGenerator, only := "") -> Dictionary:
	var places := [only] if only != "" else open_places()
	if places.is_empty(): return {}
	var mid: String = places[r.randi() % places.size()]
	var m: GameMap = Game.maps[mid]
	var at := pick_spot(m, r)
	if at.x < 0: return {}
	var R := st()
	R.n = int(R.n) + 1
	var size := clampi(8 + int(Game.state.day) / 12, 8, 16)
	var ev := {"id": "horde_%d" % int(R.n), "kind": "horde", "map": mid, "x": at.x, "y": at.y, "total": size, "left": size,
		"until": int(Game.state.day) + HORDE_DAYS - 1, "where": where_text(m, at, mid),
		"gold": 150 + size * 30, "tags": PLACES[mid].tags}
	ev.text = "A horde of about %d has gathered at %s. Clear out every last one of them and there's a reward on it: %d gold from the town, and whatever they're carrying. They'll move on in %d days." % [size, ev.where, int(ev.gold), HORDE_DAYS]
	R.events[ev.id] = ev
	return ev

static func start_cache(r: RandomNumberGenerator, only := "") -> Dictionary:
	var places := [only] if only != "" else open_places()
	if places.is_empty(): return {}
	var mid: String = places[r.randi() % places.size()]
	var m: GameMap = Game.maps[mid]
	var at := pick_spot(m, r, true)
	if at.x < 0: return {}
	var R := st()
	R.n = int(R.n) + 1
	var ev := {"id": "cache_%d" % int(R.n), "kind": "cache", "map": mid, "x": at.x, "y": at.y, "until": int(Game.state.day) + CACHE_DAYS - 1,
		"where": where_text(m, at, mid), "guards": clampi(3 + int(Game.state.day) / 30, 3, 6), "tags": PLACES[mid].tags}
	ev.text = "A supply run left a cache at %s, marked with a red flag. There are infected all around it. Get there in the next %d days and it's yours." % [ev.where, CACHE_DAYS]
	m.add_obj(at.x, at.y, "radio_cache", {"ev": ev.id})
	R.events[ev.id] = ev
	return ev

static func end_event(id: String) -> void:
	var R := st()
	var ev: Dictionary = R.events.get(id, {})
	if ev.is_empty(): return
	if ev.kind == "cache" and Game.maps.has(ev.map):
		var m: GameMap = Game.maps[ev.map]
		var o = m.get_obj(int(ev.x), int(ev.y))
		if o != null and o.type == "radio_cache": m.remove_obj(int(ev.x), int(ev.y))
	if Game.map != null and Game.map.id == ev.map:
		for e in Game.enemies.duplicate():
			if e.get("radio_id", "") == id or e.get("radio_guard", "") == id: Game.enemies.erase(e)
	R.events.erase(id)

## A recipe someone shared over the air: one you'd otherwise unlock with a skill level.
static func teach_recipe(r: RandomNumberGenerator) -> String:
	var R := st()
	var pool := []
	for rc in Data.recipes:
		if R.recipes.has(rc.id) or not Data.items.has(rc.out) or Data.items[rc.out].has("todo"): continue
		if rc.unlock.type == "skill" and Game.skill_level(rc.unlock.skill) < int(rc.unlock.level): pool.append(rc)
		# recipes from people the town never meets (the item sheet's Bea, Dot, Sgt. Kole...): they call in on the radio
		elif rc.unlock.type == "reward" and "haven't met" in str(rc.unlock.get("text", "")) and not Game.state.flags.get("recipe_" + rc.out, false) \
				and not ("Tomas" in str(rc.unlock.get("text", ""))): pool.append(rc)      # Tomas teaches his himself, at Riverside Row
	if pool.is_empty(): return ""
	var rc: Dictionary = pool[r.randi() % pool.size()]
	R.recipes.append(rc.id)
	R.last_recipe = int(Game.state.day)
	var who: Array = ["A listener out past Saltmere", "Someone on the coast road", "An old trucker who calls in most nights", "A woman with a farm up the valley", "A kid who says his mom taught him"]
	var t := str(rc.unlock.get("text", ""))
	if "recipe from " in t:      # the caller is named in the item sheet
		var nm := t.get_slice("recipe from ", 1).get_slice(",", 0).strip_edges()
		who = ["%s, calling in from up the valley," % nm]
	var where: String = Data.items[rc.out].name
	return "%s shared how to make %s. I wrote it down for you: it's in your crafting list now (%s)." % [who[r.randi() % who.size()], where,
		Game.ui.STATION_NAMES.get(str(rc.station), str(rc.station).capitalize()) if Game.ui else str(rc.station).capitalize()]

static func knows(recipe_id: String) -> bool:
	return Game.state.has("radio") and Game.state.radio is Dictionary and Game.state.radio.get("recipes", []).has(recipe_id)

# ================================================================ out in the world
## When you arrive on a map: the horde that's left, or the cache's guards.
static func spawn_on_map(m: GameMap, w) -> void:
	if not Game.state.has("radio"): return
	for id in st().events:
		var ev: Dictionary = st().events[id]
		if ev.map != m.id or ev.get("done", false): continue
		var have := Game.enemies.filter(func(e): return e.get("radio_id", "") == id or e.get("radio_guard", "") == id).size()
		var want: int = int(ev.left) if ev.kind == "horde" else (int(ev.guards) if m.get_obj(int(ev.x), int(ev.y)) != null else 0)
		var table: Array = m.foes.get("table", TABLE) if m.foes is Dictionary else TABLE
		var pt: Vector2i = w.player_tile()
		var placed := have
		var rad := 4 if ev.kind == "horde" else 3
		for tries in 300:
			if placed >= want: break
			var x := int(ev.x) + Game.rng.randi_range(-rad, rad)
			var y := int(ev.y) + Game.rng.randi_range(-rad, rad)
			if Vector2i(x, y) == Vector2i(int(ev.x), int(ev.y)) or not m.tile_free(x, y): continue
			if Vector2(x - pt.x, y - pt.y).length() < 6.0: continue
			var z: Dictionary = w.spawn_enemy(w.pick_foe(table), x, y, {"asleep": Game.rng.randf() < 0.25})
			if ev.kind == "horde": z.radio_id = id
			else: z.radio_guard = id
			placed += 1

## An infected from a radio horde goes down.
static func on_kill(e: Dictionary, w) -> void:
	var id: String = str(e.get("radio_id", ""))
	var ev: Dictionary = st().events.get(id, {})
	if ev.is_empty() or ev.get("done", false): return
	ev.left = maxi(0, int(ev.left) - 1)
	if int(ev.left) > 0:
		if int(ev.left) <= 3:
			Game.toast("%d left from the radio's horde." % int(ev.left), "ui:sym_bolt")
		return
	ev.done = true
	var gold := int(ev.gold)
	Game.state.money = int(Game.state.money) + gold
	var got := Arsenal.roll_loot(ev.tags, Game.rng, Game.rng.randi_range(3, 4), 0.35)
	for g in got:
		w.spawn_drop(g[0], int(g[1]), e.pos + Vector2(0, -4))
	Game.state.stats.radio_hordes = int(Game.state.stats.get("radio_hordes", 0)) + 1
	Sfx.play("coin")
	Game.toast("That's the last of the horde. %s pays the town's %d gold reward, and they dropped a few things." % [VOICE, gold], "ui:coin", "gold")

## Opening the cache.
static func open_cache(o: Dictionary, w) -> void:
	var id: String = str(o.get("ev", ""))
	var ev: Dictionary = st().events.get(id, {})
	var near := Game.enemies.filter(func(e): return e.get("radio_guard", "") == id and e.pos.distance_to(Game.player.pos) < 16.0 * 5.0 and e.state != "asleep")
	if not near.is_empty():
		Game.ui.say("", "Not with infected this close. Deal with them first.")
		return
	var tags: Array = ev.get("tags", ["military", "home"])
	var got := Arsenal.roll_loot(tags, Game.rng, Game.rng.randi_range(4, 6), 0.45)
	var gold := Game.rng.randi_range(100, 250)
	Game.state.money = int(Game.state.money) + gold
	var names := ["%d gold" % gold]
	for g in got:
		Game.add_item(g[0], int(g[1]))
		names.append("%d %s" % [int(g[1]), Data.items[g[0]].name])
	Game.map.remove_obj(int(o.x), int(o.y))
	if not ev.is_empty(): ev.done = true
	Game.state.stats.radio_caches = int(Game.state.stats.get("radio_caches", 0)) + 1
	Sfx.play("pick")
	Game.ui.say("", "You pry the cache open: %s." % ", ".join(names))

## Pins for the picture map: [{map, x, y, kind, label}].
static func pins() -> Array:
	var out := []
	if not Game.state.has("radio"): return out
	for id in st().events:
		var ev: Dictionary = st().events[id]
		if ev.get("done", false): continue
		out.append({"map": ev.map, "x": int(ev.x), "y": int(ev.y), "kind": ev.kind,
			"label": ("Horde (%d left)" % int(ev.left)) if ev.kind == "horde" else "Supply cache"})
	return out
