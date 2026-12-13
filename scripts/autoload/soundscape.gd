extends Node
## Music and ambience (Nov 22): Daniel's music packs, picked by where you are, the time and what's happening,
## and looping background sounds (weather, birds, insects, night, water and fires by distance, caves).
## Files: res://audio/music, res://audio/ambience (made by tools/import_audio.py). Sound effects stay in Sfx.
##
## Music works like Stardew: a track from the place's playlist, then a quiet gap with just the ambience, then
## another. Moving somewhere with a different playlist fades across. Fights fade in combat music (boss music for
## bosses) with no gaps, and back out a few seconds after the last attacker is gone.
## Every list is plain track names, easy to change after listening.

const PLAYLISTS := {
	"title": ["title_screen"],      # Dec 7: Daniel's own tracks, named for where they play
	"farm": ["happy_walking", "joyful", "world_wanderer", "magic_cliffs", "up_and_right", "going_up", "exploration"],
	"farm_spring": ["title_screen", "spring_1", "spring_2", "spring_3"],      # Dec 7: the title theme on the homestead too
	"farm_summer": ["title_screen", "summer_1", "summer_2", "summer_3"],
	"farm_autumn": ["title_screen", "fall_1", "fall_2", "fall_3", "fall_4"],
	"farm_winter": ["title_screen", "winter_1", "winter_2", "winter_3", "winter_4"],
	"ocean": ["ocean_1", "ocean_2"],      # Gull Point by day
	"shop": ["shopping_1", "shopping_2"],
	"evening": ["summer_nights", "lost_in_thought", "hurt_and_heart", "last_journey"],
	"town": ["dark_happy_world", "joyful", "happy_walking", "going_up", "up_and_right", "world_wanderer"],
	"night": ["lost_in_thought", "last_journey", "distalgia", "hurt_and_heart", "mystery"],
	"wild": ["into_the_woods", "mystic_forest", "exploration", "magic_cliffs", "lost_and_notfound"],
	"district": ["lost_and_notfound", "industrial", "dark_ambient_1", "expansion", "mystery"],
	"danger_night": ["dark_ambient_2", "dark_ambient_3", "anxiety", "magic_fx_6", "dark_ambient_1"],
	"lab": ["anxiety", "dark_ambient_3", "expansion", "magic_fx_6"],
	"mine": ["mine_1", "mine_2", "mine_3"],
	"festival": ["joyful", "jump_run_duck", "arcade", "happy_walking"],
	"combat": ["battle_encounter", "long_preparation", "hurry_up_and_run", "maniac", "never_ending_race", "nesquence", "outrunner", "moonlight"],
	"boss": ["boss_battle", "fantasy_dragon", "magic_fx_7"],
}
## Quiet between tracks, in seconds (min, max); fights and festivals have none
const GAP := {"combat": [0, 0], "boss": [0, 0], "festival": [2, 6], "title": [0, 0], "shop": [4, 10]}
## Dec 7: Daniel's tracks are short loops made to repeat: each plays whole loops for about this long (seconds),
## then fades out into the usual quiet gap. 0 = keep looping (the title screen).
## Dec 7 (Daniel: "loop sound tracks for a while longer"): about 4 to 5 minutes each now, the mine's longest.
const LOOPED := {"title_screen": 0, "spring_1": 260, "spring_2": 260, "spring_3": 260, "summer_1": 260, "summer_2": 260,
	"summer_3": 260, "fall_1": 260, "fall_2": 260, "fall_3": 260, "fall_4": 260, "winter_1": 260, "winter_2": 260,
	"winter_3": 260, "winter_4": 260, "town_1": 300, "town_2": 260, "mine_1": 330, "mine_2": 330, "mine_3": 330,
	"shopping_1": 180, "shopping_2": 180, "ocean_1": 280, "ocean_2": 280}
## Town by day: Daniel's town themes, with the season's tracks mixed in
const TOWN_SEASON := {"spring": ["spring_1", "spring_2", "spring_3"], "summer": ["summer_1", "summer_2", "summer_3"],
	"autumn": ["fall_1", "fall_2", "fall_3", "fall_4"], "winter": ["winter_1", "winter_2", "winter_3", "winter_4"]}
var _loop_t := 0.0
var _out_t := 0.0
const DEFAULT_GAP := [25, 70]
const FADE := 2.5               # seconds to fade between playlists
const COMBAT_TILES := 9.0       # attackers this close and after you can start the fight music
## Dec 7 (Daniel: the music "switching 4 to 5 times on a single level" in the cave): one zombie noticing you no
## longer starts the fight music. It takes a real fight: a boss, a pack (2 attackers, 3 in the mine), or being
## chased for a while (4 s, 10 s in the mine). Once on, it stays until 12 s after the last attacker. Coming back
## from a fight, or from a short trip somewhere else, picks the track you were hearing back up where it was.
const COMBAT_HOLD := 12.0
const FIGHT_PACK := 2
const FIGHT_PACK_MINE := 3
const FIGHT_SECS := 4.0
const FIGHT_SECS_MINE := 10.0
const RESUME_SECS := 180.0      # how long a track waits to be picked back up
var _chased_t := 0.0
var _resume := {}               # playlist -> {track, pos, loop_t, at}

## Ambience loops and the most each plays at (0-1 of the Ambience bus)
const AMB := ["rain_calm", "rain_strong", "wind_calm", "wind_forest", "forest_birds", "cicadas", "night",
	"river_moderate", "stream_calm", "waterfall_calm", "waterfall_strong", "firecamp_small", "firecamp_medium",
	"fire_big", "cave_drips", "cave_dark", "cave_deep", "sea",
	"meadow", "rain_leaves", "drone_eerie", "bunker",      # Dec 7: Daniel's second batch
	"ocean_shore", "sea_storm", "waterfall_far", "acid_hiss", "neon_hum", "computer_hum", "power_hum", "river_bank"]      # and the third
const RIVER_MAPS := ["town", "riverlands", "hollow"]       # their water is a river; elsewhere ponds and lakes (a calm stream)

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _cur: AudioStreamPlayer
var _list := ""
var _track := ""
var _gap := 0.0
var _fade_t := 0.0
var _combat_t := 0.0
var _amb := {}          # name -> AudioStreamPlayer
var _amb_target := {}
var _scan_t := 0.0
var _streams := {}
var enabled := true     # the test runner turns real playback off
var last_list := ""     # for tests: the playlist chosen last
var last_amb := {}      # for tests: ambience targets chosen last

func _ready() -> void:
	for bus_name in ["Music", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	_a = _player("Music"); _b = _player("Music")
	_cur = _a
	for n in AMB:
		var p := _player("Ambience")
		p.volume_db = -60.0
		_amb[n] = p
	process_mode = Node.PROCESS_MODE_ALWAYS

func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

func _stream(path: String, loop: bool) -> AudioStream:
	if _streams.has(path): return _streams[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
		if s is AudioStreamOggVorbis: (s as AudioStreamOggVorbis).loop = loop
	_streams[path] = s
	return s

func set_volume(amb_pct: float) -> void:
	var i := AudioServer.get_bus_index("Ambience")
	if i < 0: return
	# Dec 7 (Daniel: keep the nature sounds from overpowering the music): was 0.8. The loops are mastered 8 dB below
	# the music; at the default settings this puts them about 10 dB under it.
	var lin := amb_pct / 100.0 * 0.4
	AudioServer.set_bus_mute(i, lin <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(lin, 0.001)))

# ================================================================ choosing
## Which playlist fits right now.
func pick_list() -> String:
	if Game.screen == "title" or Game.state.is_empty():
		return "title"
	var m: GameMap = Game.map
	if m == null: return "title"
	if _combat_t > 0.0:
		return "boss" if _boss_near() else "combat"
	var t := int(Game.state.get("time", 720))
	var night: bool = t >= 20 * 60 or t < 6 * 60
	var region := region_of(m)
	match region:
		"mine": return "mine"
		"shop": return "shop"
		"lab": return "lab"
		"district", "wild":
			if not night and (str(m.district) == "coast" or m.fish_zone == "ocean") and m.outdoor: return "ocean"      # Dec 7
			return "danger_night" if night else region
	if region == "town" and Festivals.on_now():
		return "festival"
	if night: return "night"
	if t >= 18 * 60 and Game.season() in ["summer", "spring"]: return "evening"
	if region == "farm":
		return {"spring": "farm_spring", "summer": "farm_summer", "autumn": "farm_autumn", "winter": "farm_winter"}.get(Game.season(), "farm")
	return "town"

## The kind of place a map is: farm, town, district, wild, lab or mine.
func region_of(m: GameMap) -> String:
	if m.mine: return "mine"
	if not m.outdoor and _is_shop(m): return "shop"
	var d := str(m.district)
	if d in ["residential", "industrial", "dry_creek"]: return "district"
	if d == "halvorsen": return "lab" if not m.outdoor else "district"
	if d == "riverlands" or m.id in ["riverlands", "mountain", "hollow", "highlands"] or d == "coast": return "wild"
	if m.id == "sandbox": return "district"
	if m.id in ["homestead", "house", "cellar"] or m.farmable or str(m.id).begins_with("coop") or str(m.id).begins_with("barn") or str(m.id).begins_with("hutch"):
		return "farm"
	return "town"

## Dec 7: a room with a shop counter (the store, forge, ranch, clinic, guild, workshop, Curio Cabinet...).
var _shops := {}
func _is_shop(m: GameMap) -> bool:
	var k := m.get_instance_id()
	if not _shops.has(k):
		if _shops.size() > 60: _shops.clear()
		_shops[k] = m.objects.values().any(func(o): return o.has("shop"))
	return _shops[k]

func _boss_near() -> bool:
	for e in Game.enemies:
		if e.get("boss", false) and e.get("hp", 1) > 0 and e.pos.distance_to(Game.player.pos) < 16 * 16: return true
	return false

## Something is coming for you: an awake attacker close by.
func in_fight() -> bool:
	return attackers() > 0

## How many awake attackers are close by and after you.
func attackers() -> int:
	if Game.state.is_empty() or Game.map == null: return 0
	var pp: Vector2 = Game.player.pos
	var n := 0
	for e in Game.enemies:
		if e.get("turned", 0.0) > 0 or float(e.get("hp", 1)) <= 0: continue
		if str(e.get("state", "")) in ["chase", "lunge", "telegraph", "recover", "scream"] and e.pos.distance_to(pp) < COMBAT_TILES * 16:
			n += 1
	return n

# ================================================================ playing
func _process(dt: float) -> void:
	if not enabled: return
	if Game.screen == "game" and not Game.state.is_empty():
		var n := attackers()
		_chased_t = _chased_t + dt if n > 0 else 0.0
		var mine: bool = Game.map != null and Game.map.mine
		var real: bool = n > 0 and (_boss_near() or n >= (FIGHT_PACK_MINE if mine else FIGHT_PACK) \
			or _chased_t >= (FIGHT_SECS_MINE if mine else FIGHT_SECS))
		if real or (_combat_t > 0.0 and n > 0): _combat_t = COMBAT_HOLD
		else: _combat_t = maxf(0.0, _combat_t - dt)
	else:
		_combat_t = 0.0
		_chased_t = 0.0
	var want := pick_list()
	last_list = want
	if want != _list:
		_switch(want)
	elif not _cur.playing and _fade_t <= 0.0:
		_gap -= dt
		if _gap <= 0.0: _next(false)
	# Dec 7: a looping track has had its turn: fade it out, then the quiet gap
	if _loop_t > 0.0 and _cur.playing and _fade_t <= 0.0:
		_loop_t -= dt
		if _loop_t <= 0.0: _out_t = 3.0
	if _out_t > 0.0:
		_out_t = maxf(0.0, _out_t - dt)
		_cur.volume_db = linear_to_db(maxf(_out_t / 3.0, 0.001))
		if _out_t <= 0.0: _cur.stop()
	if _fade_t > 0.0:
		_fade_t = maxf(0.0, _fade_t - dt)
		var k := 1.0 - _fade_t / FADE
		_cur.volume_db = linear_to_db(maxf(k, 0.001))
		var old := _b if _cur == _a else _a
		old.volume_db = linear_to_db(maxf(1.0 - k, 0.001))
		if _fade_t <= 0.0: old.stop()
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_amb_target = _capped(ambience_targets())
		last_amb = _amb_target
	for n in _amb:
		var p: AudioStreamPlayer = _amb[n]
		var tv: float = float(_amb_target.get(n, 0.0))
		var cur := db_to_linear(p.volume_db) if p.playing else 0.0
		var nv := move_toward(cur, tv, dt * 0.5)
		if nv > 0.005:
			if not p.playing:
				var s := _stream("res://audio/ambience/%s.ogg" % n, true)
				if s == null: continue
				p.stream = s
				p.play(randf() * 5.0)
			p.volume_db = linear_to_db(nv)
		elif p.playing:
			p.stop()

## Dec 7: when several loops play at once (rain, wind, a river, a fire), they're turned down together so the
## whole stays about as loud as one loop near full.
const AMB_TOTAL := 1.1
func _capped(t: Dictionary) -> Dictionary:
	var sum := 0.0
	for k in t: sum += float(t[k])
	if sum <= AMB_TOTAL: return t
	var out := {}
	var f: float = AMB_TOTAL / sum
	for k in t: out[k] = float(t[k]) * f
	return out

func _switch(want: String) -> void:
	var prev := _list
	# remember where the track we're leaving had got to, so it can carry on later
	if prev != "" and _track != "" and _cur.playing and _out_t <= 0.0:
		_resume[prev] = {"track": _track, "pos": _cur.get_playback_position(), "loop_t": _loop_t, "at": Time.get_ticks_msec()}
	_list = want
	var r: Dictionary = _resume.get(want, {})
	_resume.erase(want)
	if not r.is_empty() and (Time.get_ticks_msec() - int(r.at)) / 1000.0 < RESUME_SECS and _resume_track(r):
		return
	# going somewhere new: fade straight to a new track
	_next(prev != "")

## Pick a remembered track back up where it was, fading in.
func _resume_track(r: Dictionary) -> bool:
	var tr := str(r.track)
	var g: Array = GAP.get(_list, DEFAULT_GAP)
	var s := _stream("res://audio/music/%s.ogg" % tr, int(g[1]) == 0 or LOOPED.has(tr))
	if s == null: return false
	_track = tr
	_gap = randf_range(float(g[0]), float(g[1]))
	_out_t = 0.0
	_loop_t = float(r.loop_t)
	var at := fmod(float(r.pos), maxf(1.0, s.get_length()))
	if _cur.playing:
		_cur = _b if _cur == _a else _a
		_cur.stream = s
		_cur.volume_db = -60.0
		_cur.play(at)
		_fade_t = FADE
	else:
		_cur.stream = s
		_cur.volume_db = 0.0
		_cur.play(at)
	return true

func _next(crossfade: bool) -> void:
	var names: Array = PLAYLISTS.get(_list, [])
	if _list == "town" and ResourceLoader.exists("res://audio/music/town_1.ogg"):
		names = ["town_1", "town_1", "town_2", "town_2"] + TOWN_SEASON.get(Game.season(), PLAYLISTS.town)
	var choices := names.filter(func(n): return n != _track and ResourceLoader.exists("res://audio/music/%s.ogg" % n))
	if choices.is_empty(): choices = names.filter(func(n): return ResourceLoader.exists("res://audio/music/%s.ogg" % n))
	if choices.is_empty():
		_cur.stop()
		return
	_track = str(choices[randi() % choices.size()])
	var g: Array = GAP.get(_list, DEFAULT_GAP)
	_gap = randf_range(float(g[0]), float(g[1]))
	var looped: bool = LOOPED.has(_track)
	var s := _stream("res://audio/music/%s.ogg" % _track, int(g[1]) == 0 or looped)
	_out_t = 0.0
	_loop_t = 0.0
	# the title theme loops for as long as you're on the title screen; on the farm it takes a turn like the others
	var secs: float = float(LOOPED.get(_track, 0)) if not (_track == "title_screen" and _list == "title") else 0.0
	if _track == "title_screen" and _list != "title": secs = 160.0
	if looped and secs > 0.0 and s != null:
		var ln: float = maxf(1.0, s.get_length())
		_loop_t = ceilf(secs / ln) * ln - 0.05      # whole loops, then fade
	elif looped and secs > 0.0:
		_loop_t = secs
	if crossfade and _cur.playing:
		_cur = _b if _cur == _a else _a
		_cur.stream = s
		_cur.volume_db = -60.0
		_cur.play()
		_fade_t = FADE
	else:
		_cur.stream = s
		_cur.volume_db = 0.0
		_cur.play()

func stop_all() -> void:
	_a.stop(); _b.stop(); _list = ""; _track = ""; _resume.clear(); _combat_t = 0.0; _chased_t = 0.0

# ================================================================ ambience
## How loud each loop should be here and now (0-1).
func ambience_targets() -> Dictionary:
	var out := {}
	if Game.screen != "game" or Game.state.is_empty() or Game.map == null:
		return out
	var m: GameMap = Game.map
	var t := int(Game.state.get("time", 720))
	var night: bool = t >= 20 * 60 or t < 5 * 60
	var season: String = Game.season()
	var w := str(Game.state.get("weather", "sun"))
	var rain: bool = w in ["rain", "storm"] and season != "winter"      # winter rain falls as snow
	if m.mine:
		var fl := int(m.floor_n)
		out[("cave_drips" if fl <= 20 else ("cave_dark" if fl <= 60 else "cave_deep"))] = 0.8
		return out
	if not m.outdoor:
		if Halvorsen.LAB_MAPS.has(m.id):
			# Lab 6: ventilation and a low hum
			out["bunker"] = 0.7
			out["drone_eerie"] = 0.25
			out["neon_hum"] = 0.3      # the lab still has power
			var rack := _nearest_obj(m, ["server_rack"], 7)
			if rack < 7: out["computer_hum"] = clampf(1.0 - rack / 7.0, 0.0, 1.0) * 0.6
		if rain: out["rain_calm"] = 0.25 if w == "rain" else 0.0
		if rain and w == "storm": out["rain_strong"] = 0.25
		_fires(m, out, 0.6)
		return out
	if rain:
		# light rain in the woods falls through leaves (Dec 7)
		var leafy: bool = m.id in ["mountain", "riverlands", "homestead", "hollow", "highlands"] and w == "rain"
		out["rain_strong" if w == "storm" else ("rain_leaves" if leafy else "rain_calm")] = 0.85
	elif w == "blizzard":
		out["wind_forest"] = 0.95; out["wind_calm"] = 0.7
	elif season == "winter" or w == "wind":
		out["wind_calm"] = 0.6 if season == "winter" else 0.5
	# Dec 13: the wind rises and falls with the gusts you see (Climate.wind): hardest up north and in winter, a breath
	# in a southern summer; past a point it roars in the trees
	var wv := Climate.wind(m, season, w)
	if not rain and wv > 0.22:
		out["wind_calm"] = maxf(float(out.get("wind_calm", 0.0)), clampf((wv - 0.2) * 1.1, 0.0, 0.85))
	if not rain and wv > 0.5 and (Climate.north(m) or season == "winter"):
		out["wind_forest"] = maxf(float(out.get("wind_forest", 0.0)), clampf((wv - 0.45) * 1.4, 0.0, 0.9))
	if not rain:
		if night:
			# crickets and night insects: loudest on summer nights, softer in spring and autumn, warmer in the south
			if season != "winter":
				var nv: float = {"summer": 0.85, "spring": 0.5, "autumn": 0.4}.get(season, 0.6)
				out["night"] = clampf(nv + (0.1 if Climate.south(m) else (-0.15 if Climate.north(m) else 0.0)), 0.0, 1.0)
		else:
			if season != "winter" and t < 19 * 60:
				# Dec 7: open fields hum with birds and insects; the woods keep the forest birds
				var rg := region_of(m)
				if rg in ["farm", "town"]: out["meadow"] = 0.55 if season != "autumn" else 0.35
				else: out["forest_birds"] = 0.55 if rg == "wild" else 0.25
			if season == "summer" and t >= 11 * 60 and t < 19 * 60: out["cicadas"] = 0.45
	# Dec 7: something is wrong at Halvorsen, and the dead districts feel it at night
	if m.id == "halvorsen": out["drone_eerie"] = 0.4
	elif m.mood == "cold" and night: out["drone_eerie"] = 0.18
	if m.id in ["mountain", "riverlands", "hollow", "highlands"] and not rain:
		out["wind_forest"] = maxf(float(out.get("wind_forest", 0.0)), 0.35)
	# water and waterfalls, louder the closer you are
	var pt := Vector2i(int(Game.player.pos.x) / 16, int(Game.player.pos.y - 4) / 16)
	if m.fish_zone == "ocean":
		# the sea: heard all over Gull Point, louder down on the sand; surf breaking close by; heavy seas in a storm
		var sd := _nearest_water(m, pt, 16)
		var rough: bool = w in ["storm", "wind", "blizzard"]
		out["sea_storm" if rough else "sea"] = 0.25 + clampf(1.0 - sd / 16.0, 0.0, 1.0) * 0.65
		if sd < 7 and not rough: out["ocean_shore"] = clampf(1.0 - sd / 7.0, 0.0, 1.0) * 0.7
		_fires(m, out, 1.0)
		return out
	var wd := _nearest_water(m, pt, 10)
	if wd < 99:
		out["river_moderate" if m.id in RIVER_MAPS else "stream_calm"] = clampf(1.0 - wd / 10.0, 0.0, 1.0) * 0.8
		if m.id in RIVER_MAPS and wd < 3.5:
			out["river_bank"] = clampf(1.0 - wd / 3.5, 0.0, 1.0) * 0.6      # Dec 7: right at the water's edge
	for r in m.rises:
		var fx := int(r.get("fall", -1))
		if fx < 0: continue
		var fc := Vector2(fx + 1, int(r.y) + int(r.h))
		var d := fc.distance_to(Vector2(pt))
		if d < 16:
			out["waterfall_strong" if d < 6 else "waterfall_calm"] = clampf(1.0 - d / 16.0, 0.0, 1.0) * 0.9
		if d < 28:
			out["waterfall_far"] = maxf(float(out.get("waterfall_far", 0.0)), clampf(1.0 - d / 28.0, 0.0, 1.0) * 0.45)      # heard from further off
	_fires(m, out, 1.0)
	return out

func _nearest_water(m: GameMap, pt: Vector2i, r: int) -> float:
	var best := 99.0
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := pt.x + dx; var y := pt.y + dy
			if m.in_bounds(x, y) and m.tile_at(x, y) == "water":
				best = minf(best, Vector2(dx, dy).length())
	return best

## Campfires, watch fires and anything burning nearby.
func _fires(m: GameMap, out: Dictionary, k: float) -> void:
	var pp: Vector2 = Game.player.pos
	var small := 99.0
	for key in m.objects:
		var o: Dictionary = m.objects[key]
		var ty := str(o.type)
		if not ("campfire" in ty or ty in ["watch_fire", "fire_pit", "fire_barrel", "bonfire", "cookstove"]): continue
		small = minf(small, Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 8).distance_to(pp) / 16.0)
	if small < 8:
		out["firecamp_medium" if Festivals.on_now() and m.id == "town" else "firecamp_small"] = clampf(1.0 - small / 8.0, 0.0, 1.0) * 0.8 * k
	var big := 99.0
	for f in Game.fires:
		if str(f.get("kind", "")) == "fire": big = minf(big, f.pos.distance_to(pp) / 16.0)
	if big < 10:
		out["fire_big"] = clampf(1.0 - big / 10.0, 0.0, 1.0) * 0.9 * k
	# Dec 7: acid puddles bubble and hiss
	var acid := 99.0
	for f in Game.fires:
		if str(f.get("kind", "")) == "acid": acid = minf(acid, f.pos.distance_to(pp) / 16.0)
	if acid < 7:
		out["acid_hiss"] = clampf(1.0 - acid / 7.0, 0.0, 1.0) * 0.6 * k
	# a generator hums while it powers something at night
	var t := int(Game.state.get("time", 600))
	if t >= 18 * 60 or t < 6 * 60:
		var gen := 99.0
		for key in m.objects:
			var o: Dictionary = m.objects[key]
			if o.type == "generator" and o.get("in_use", false):
				gen = minf(gen, Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 8).distance_to(pp) / 16.0)
		if gen < 8:
			out["power_hum"] = clampf(1.0 - gen / 8.0, 0.0, 1.0) * 0.6 * k

## Distance in tiles to the nearest object of these types (99 if none within r).
func _nearest_obj(m: GameMap, types: Array, r: int) -> float:
	var pp: Vector2 = Game.player.pos
	var best := 99.0
	for key in m.objects:
		var o: Dictionary = m.objects[key]
		if types.has(str(o.type)):
			var d := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 8).distance_to(pp) / 16.0
			if d < r: best = minf(best, d)
	return best
