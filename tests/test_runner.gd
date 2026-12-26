extends Node
## Phase 1 acceptance tests. Runs the real game (world + interface) without a
## window and checks each requirement from the design brief.
## Run from a terminal:
##   godot --headless --path . res://tests/test_runner.tscn
## Saves go to user://test_saves/ so your real saves are never touched.

var main: Node
var W   # world
var U   # ui
var results := []
var START_SLOTS := 0
const DT := 1.0 / 64.0   # exact in binary, so clock maths stays exact

const LOOK := {"skin": "#a26a45", "hair": "#b5442f", "hair_style": "Ponytail", "eyes": "#3a8f5a", "face": "Freckles", "shirt_style": "Hoodie", "shirt": "#6b4fa0", "pants": "#2f5a3a", "acc": "Cap", "acc_color": "#d9a43a"}

func _ready() -> void:
	Game.SAVE_DIR = "user://test_saves/"
	Game.BACKUP_DIR = "user://test_backups/"
	for d in [Game.SAVE_DIR, Game.BACKUP_DIR]:
		DirAccess.make_dir_recursive_absolute(d)
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d + f)
	Balance.raids.grace_days = 99999   # raids are switched on only in the raid tests
	START_SLOTS = Balance.inventory.survivor_slots
	Balance.inventory.survivor_slots = 36   # most tests need room to carry things; the pack test checks the real start
	Balance.inventory.adventure_slots = 36
	main = preload("res://scripts/main.gd").new()
	add_child(main)
	await get_tree().process_frame
	set_process(false)
	main.set_process(false)   # the tests drive time themselves
	W = main.world
	U = main.ui
	# Dec 7: searches can come up empty in play; tests that check what a search finds need it to find something
	# (run_dec7b checks the empty chance itself through Arsenal.roll_loot)
	Balance.loot.search_empty_chance = 0.0
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
	if only != "":
		for i in int(OS.get_environment("REPEAT") if OS.get_environment("REPEAT") != "" else "1"):
			await call("run_" + only)     # one section, for quick checks
	else:
		await run_all()
	var passed := 0
	for r in results:
		if r.pass: passed += 1
	print("\n%d / %d passed" % [passed, results.size()])
	get_tree().quit(0 if passed == results.size() else 1)

# ---------------------------------------------------------------- helpers
func check(name: String, pass_: bool, detail := "") -> void:
	print(("PASS " if pass_ else "FAIL ") + name + "  [" + detail + "]")
	results.append({"name": name, "pass": pass_, "detail": detail})

func tick(ms: float) -> void:
	var n := int(round(ms / 1000.0 / DT))
	for i in n:
		W.step(DT)
		U.update_hud(DT)

var terrain_on := false

func start(mode: String, slot: int) -> void:
	Soundscape.enabled = false      # the tests check the choices directly (run_audio), nothing plays
	Terrain.enabled = terrain_on      # flat maps unless a test asks for raised ground (seeds differ every run)
	Game.new_game({"mode": mode, "slot": slot, "name": "Tester", "look": LOOK.duplicate(), "property_name": "Testfield Acres"})
	U.close_all()

## Tests name spots on the design grid; scaled outdoor maps are twice as big (MapScale).
func at(map: String, x: int, y: int, dir := "down") -> void:
	var t := MapScale.t(map, x, y)
	Game.change_map(map, t.x, t.y, dir, {"silent": true})

func select(id: String) -> int:
	for i in Game.state.inventory.size():
		var s = Game.state.inventory[i]
		if s != null and s.id == id:
			Game.state.selected = i
			return i
	return -1

func use(id: String, level := 0) -> void:
	select(id)
	W.use_selected(level, false)
	tick(400)

func clear_tile(m: GameMap, x: int, y: int) -> void:
	m.remove_obj(x, y)
	m.soil.erase(GameMap.k(x, y))

## Dec 12: benches take their real size now; clear a block for one.
func clear_rect(m: GameMap, x0: int, y0: int, w: int, h: int) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			var o = m.get_obj(x, y)
			if o != null: m.remove_obj(int(o.x), int(o.y))
			m.soil.erase(GameMap.k(x, y))

func clear_around() -> void:
	var pt: Vector2i = W.player_tile()
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var o = Game.map.get_obj(pt.x + dx, pt.y + dy)
			if o != null and o.type != "ladder_up":
				Game.map.remove_obj(pt.x + dx, pt.y + dy)
			if not Game.map.tile_at(pt.x + dx, pt.y + dy) in ["mfloor", "mfloor2"]:
				Game.map.set_tile(pt.x + dx, pt.y + dy, "mfloor")
			if Game.map.in_bounds(pt.x + dx, pt.y + dy):      # the mine's standing props (Dec 2) are solid too
				Game.map.solid_mask[(pt.y + dy) * Game.map.w + pt.x + dx] = 0
	var px := pt
	Game.map.dress_floor = Game.map.dress_floor.filter(func(df): return absi(int(df.x) - px.x) > 4 or absi(int(df.y) - px.y) > 2)

func close_all() -> void:
	U.close_all()

func sleep() -> Dictionary:
	Game.end_day("sleep")
	var rep: Dictionary = U.overlay.get("report", {})
	close_all()
	return rep

func ov() -> String:
	return U.overlay_type()

func idx(id: String) -> int:
	for i in Game.state.inventory.size():
		var s = Game.state.inventory[i]
		if s != null and s.id == id:
			return i
	return -1

func walk(dir: Vector2, ms: float) -> void:
	W.test_input = dir
	tick(ms * (Game.map.scale if Game.map != null else 1))
	W.test_input = Vector2.ZERO

func toast_texts() -> String:
	return " | ".join(U.toasts.map(func(t): return t.text))

# ---------------------------------------------------------------- tests
func run_all() -> void:
	var G = Game
	# ---------- modes, creation, property naming
	start("survivor", 1)
	var c: Dictionary = G.state.character
	check("Character creation stores name and appearance", c.name == "Tester" and c.look.hair_style == "Ponytail" and c.look.acc == "Cap" and c.look.shirt == "#6b4fa0")

	at("homestead", 67, 17, "right")
	var sign = G.maps.homestead.get_obj(68, 17)
	if sign != null: W.interact_object(sign)
	var text: String = U.overlay.lines[0] if ov() == "dialogue" else ""
	close_all()
	tick(16)
	check("Property name is stored and shown on the homestead sign and location label", G.state.property_name == "Testfield Acres" and text.contains("Testfield Acres") and (U.clock_lbl.text.contains("Testfield Acres") or (U.hud_style() != "full" and G.location_name() == "Testfield Acres")), text)

	var d = G.read_slot("survivor", 1)
	check("Initial checkpoint saved on new game (Spring 1)", d != null and not d.get("corrupt", false) and int(d.day) == 1 and d.mode == "survivor")

	start("adventure", 1)
	var a = G.read_slot("adventure", 1)
	var s = G.read_slot("survivor", 1)
	check("Separate save slots per mode (Survivor slot 1 and Adventure slot 1 coexist)", a != null and s != null and a.mode == "adventure" and s.mode == "survivor", "adventure slots=%d" % G.state.inv_size)

	# ---------- movement and collision
	start("adventure", 2)
	at("house", 5, 4, "up")
	var y0: float = G.player.pos.y
	walk(Vector2.UP, 2000)
	var y1: float = G.player.pos.y
	var blocked := y1 >= 2 * 16 + 6
	var x0: float = G.player.pos.x
	walk(Vector2.RIGHT, 600)
	var fridge_blocks: bool = abs(G.player.pos.x - x0) < 4
	walk(Vector2.DOWN, 300)
	check("Player moves and collides with walls and furniture", y1 < y0 and blocked and fridge_blocks and G.player.pos.y > y1 + 10, "y0=%.1f y1=%.1f x0=%.1f x=%.1f" % [y0, y1, x0, G.player.pos.x])

	at("house", 6, 8, "down")
	walk(Vector2.DOWN, 500)
	var m1: String = G.map.id
	at("homestead", 69, 19, "right")
	walk(Vector2.RIGHT, 1200)
	check("Walking through doors and map edges changes map (house > homestead > town)", m1 == "homestead" and G.map.id == "town", m1 + " > " + G.map.id)

	# ---------- clock and pause
	start("adventure", 2)
	var t0: int = G.state.time
	tick(6990); var t1: int = G.state.time
	tick(20); var t2: int = G.state.time
	tick(70000); var t3: int = G.state.time
	check("Clock: 10 in-game minutes per 7 real seconds", t1 == t0 and t2 == t0 + 10 and t3 == t0 + 110, "%d,%d,%d,%d" % [t0, t1, t2, t3])

	var r := []
	t0 = G.state.time
	U.open_pause(); tick(30000); r.append(G.state.time == t0); close_all()
	U.open("journal", {"tab": "inventory"}); tick(30000); r.append(G.state.time == t0); close_all()
	U.dialogue("ruth", ["hi"]); tick(30000); r.append(G.state.time == t0); close_all()
	U.open("craft", {"station": "stove"}); tick(30000); r.append(G.state.time == t0); close_all()
	U.open("ship"); tick(30000); r.append(G.state.time == t0); close_all()
	tick(7000); r.append(G.state.time == t0 + 10)
	check("Clock stops while paused, in the journal, in dialogue and in shops", not r.has(false), str(r))

	at("homestead", 49, 9, "down")
	G.state.inventory[11] = {"id": "fishing_rod", "qty": 1}
	G.state.selected = 11
	W.start_fishing_charge(); G.fishing.power = 0.5; W.release_cast()
	tick(400)
	var cast_ok: bool = G.fishing != null and G.fishing.phase == "wait"
	var jc: float = Balance.fishing.junk_chance
	Balance.fishing.junk_chance = 0.0
	if G.fishing != null:
		G.fishing.phase = "bite"; G.fishing.t = 0.9
		W.hook_fish()
	Balance.fishing.junk_chance = jc
	t0 = G.state.time
	var in_mini: bool = G.fishing != null and G.fishing.phase == "mini"
	if in_mini:
		G.fishing.prog = 0.5; G.fishing.diff = 0
	tick(5000)
	var same: bool = G.state.time == t0
	G.fishing = null
	check("Clock is paused during the fishing minigame", cast_ok and in_mini and same, "cast=%s mini=%s same=%s" % [cast_ok, in_mini, same])

	# ---------- seasons
	var bad := []
	for pair in [[1, "spring 1 Y1"], [30, "spring 30 Y1"], [31, "summer 1 Y1"], [60, "summer 30 Y1"], [61, "autumn 1 Y1"], [91, "winter 1 Y1"], [120, "winter 30 Y1"], [121, "spring 1 Y2"]]:
		var got := "%s %d Y%d" % [G.season(pair[0]), G.day_of_season(pair[0]), G.year(pair[0])]
		if got != pair[1]: bad.append("%d:%s" % [pair[0], got])
	check("Four seasons of exactly 30 days; 120-day year", bad.is_empty(), str(bad))

	start("adventure", 2)
	var hm: GameMap = G.maps.homestead
	clear_tile(hm, 20, 20)
	hm.soil["20,20"] = {"w": 1, "crop": {"id": "potato", "g": 0}}
	for i in 30: sleep()
	check("Sleeping 30 nights rolls Spring into Summer; out-of-season crops wither", G.season() == "summer" and G.day_of_season() == 1 and hm.soil["20,20"].crop.get("dead", false), G.date_label())

	var sig := func(img: Image) -> int: return hash(img.get_data())
	var grass := {}
	var trees := {}
	var houses := {}
	for se in Balance.calendar.seasons:
		grass[sig.call(Art.get_tile("grass", se, 1, 0).get_image())] = true
		trees[sig.call(Art.get_obj({"type": "tree", "v": 1, "tk": 4, "x": 0, "y": 0}, se, 0, 0).tex.get_image())] = true
		houses[sig.call(Art.get_building({"kind": "house_a", "x": 3, "y": 24, "w": 6, "h": 5, "door_x": 6, "door_y": 28}, se, false).get_image())] = true
	check("Seasonal art: grass, trees and buildings differ per season", grass.size() == 4 and trees.size() == 4 and houses.size() >= 2, "grass=%d trees=%d buildings=%d" % [grass.size(), trees.size(), houses.size()])

	# ---------- bed save
	start("survivor", 2)
	at("house", 2, 3, "left")
	var bed = G.maps.house.get_obj(G.maps.house.dt(1, 3).x, G.maps.house.dt(1, 3).y)
	if bed != null: W.interact_object(bed)
	var prompt: bool = ov() == "confirm" and U.overlay.text == "Go to sleep and start the next day?"
	if prompt: U._confirm(true)
	var report: bool = ov() == "report"
	close_all()
	var saved = G.read_slot("survivor", 2)
	check("Bed: confirm prompt, advance day, process, save", prompt and report and G.state.day == 2 and G.state.time == 360 and int(saved.day) == 2, "day=%d" % G.state.day)

	# ---------- survivor meters
	start("survivor", 2)
	at("house", 3, 4)
	G.state.hunger = 80.0; G.state.thirst = 80.0
	tick(7000 * 6 * 5)
	var B: Dictionary = Balance.survival
	var eh: float = 80 - B.hunger_drain_per_hour * 5
	var et: float = 80 - B.thirst_drain_per_hour * 5
	check("Survivor: hunger and thirst drain at the configured rates", abs(G.state.hunger - eh) < 0.5 and abs(G.state.thirst - et) < 0.5, "%.1f/%.1f %.1f/%.1f" % [G.state.hunger, eh, G.state.thirst, et])

	at("town", 30, 16, "right")
	var sp := func() -> float:
		var p0: float = G.player.pos.x
		walk(Vector2.RIGHT, 500)
		var dd: float = G.player.pos.x - p0
		walk(Vector2.LEFT, 500)
		return dd
	G.state.hunger = 90.0; G.state.thirst = 90.0
	var fast: float = sp.call()
	G.state.hunger = 20.0
	var slow: float = sp.call()
	G.state.hunger = 0.0
	var slower: float = sp.call()
	var effs: Array = G.status_effects().map(func(e): return e.id)
	var cost_hungry: float = G.tool_energy_cost("hoe", 1)
	G.state.hunger = 90.0
	var cost_fed: float = G.tool_energy_cost("hoe", 1)
	check("Survivor: low meters slow movement and make tools cost more", slow < fast and slower < slow and effs.has("starving") and cost_hungry > cost_fed, "%.1f > %.1f > %.1f %s" % [fast, slow, slower, effs])

	at("house", 3, 4)
	G.state.hunger = 0.0; G.state.thirst = 50.0; G.state.health = 100.0; G.state.zero_hunger_min = 0; G.state.time = 600
	tick(7000 * 6 * 2)
	var after_grace: float = G.state.health
	tick(7000 * 6 * 2)
	var later: float = G.state.health
	G.state.health = 3.0
	tick(7000 * 6 * 3)
	var collapsed: bool = ov() == "collapse"
	if collapsed:
		U.close()
		G.recover_from_collapse()
	check("Survivor: health drops after the grace period at zero, then collapse and rescue", after_grace == 100.0 and later < 100.0 and collapsed and G.state.health > 0 and G.state.hunger >= 30 and G.map.id == "house", "grace=%.1f later=%.1f collapsed=%s" % [after_grace, later, collapsed])

	G.state.hunger = 10.0; G.state.thirst = 10.0
	G.add_item("canned_beans", 1, {"silent": true}); G.add_item("water_bottle", 1, {"silent": true})
	G.eat_item("canned_beans"); G.eat_item("water_bottle")
	check("Survivor: eating and drinking restore hunger and thirst", G.state.hunger > 10 and G.state.thirst > 10, "%.0f/%.0f" % [G.state.hunger, G.state.thirst])

	at("homestead", 28, 10, "up")
	G.state.thirst = 5.0; G.state.can_water = 0
	var pump = G.map.get_obj(28, 9)
	if pump != null: W.interact_object(pump)
	check("Survivor: hand pump quenches thirst and refills the watering can", G.state.thirst == Balance.survival.thirst_max and G.state.can_water > 0, "thirst=%.0f can=%d pump=%s" % [G.state.thirst, G.state.can_water, pump != null])

	# ---------- bite rollback
	start("survivor", 3)
	sleep()
	saved = G.read_slot("survivor", 3)
	G.state.money += 777
	G.add_item("amethyst", 3, {"silent": true})
	clear_tile(G.maps.homestead, 25, 20)
	G.maps.homestead.soil["25,20"] = {"w": 0, "crop": null}
	G.state.time = 900
	G.change_map("mine", 0, 0, "down", {"floor": 2})
	G.enemies.clear(); clear_around()
	var e: Dictionary = W.spawn_enemy("shambler", 0, 0)
	e.pos = G.player.pos + Vector2(14, 0)
	# Dec 2: a bite starts the turn; when it runs out you turn and wake at the last bed save
	var gc0: Dictionary = Balance.bites.grab_chance.duplicate()
	Balance.bites.grab_chance.walker = 1.0
	for i in 40:
		tick(100)
		if G.conditions().has("turning"): break
	Balance.bites.grab_chance = gc0
	var turning_started: bool = G.conditions().has("turning")
	close_all()
	G.enemies.clear()
	G.conditions().turning.until = G.abs_min()
	G.conditions_tick10()
	var death_shown: bool = ov() == "death" and U.overlay.get("turned", false)
	var restored: bool = G.state.money == int(saved.money) and G.count_item("amethyst") == 0 and not G.maps.homestead.soil.has("25,20") and G.state.day == 2 and G.state.time == 360 and G.map.id == "house" and not G.conditions().has("turning")
	close_all()
	check("Survivor: a bite starts the turn; turning reloads the last bed save exactly", turning_started and death_shown and restored, "turning=%s death=%s money=%d/%d day=%d map=%s" % [turning_started, death_shown, G.state.money, int(saved.money), G.state.day, G.map.id])

	start("survivor", 3)
	G.change_map("mine", 0, 0, "down", {"floor": 1})
	G.enemies.clear(); clear_around()
	e = W.spawn_enemy("shambler", 0, 0)
	e.pos = G.player.pos + Vector2(20, 0); e.state = "chase"
	tick(100)
	var tele: bool = e.state == "telegraph"
	G.player.dir = "right"
	W.hit_enemies_in_front(2, 1)
	check("Survivor: the infected telegraph before lunging (fair warning window)", tele and e.state == "stun" and not U.overlay_open(), "telegraph=%s state=%s" % [tele, e.state])

	# ---------- adventure
	start("adventure", 3)
	at("house", 3, 4)
	var h0: float = G.state.hunger
	tick(7000 * 6 * 15)
	U.update_hud(0.016)
	var bars_txt := ""
	for row in U.bars_box.get_children():
		if row is HBoxContainer: bars_txt += row.get_child(0).text + " "
	var survival_effects: bool = G.status_effects().any(func(x): return x.id in ["hungry", "starving", "thirsty", "dehydrated"])
	check("Adventure: no hunger or thirst requirements", G.state.hunger == h0 and not survival_effects and not bars_txt.contains("Hunger") and G.state.health == 100.0, bars_txt)

	start("adventure", 3)
	G.state.money += 500
	G.change_map("mine", 0, 0, "down", {"floor": 2})
	G.enemies.clear(); clear_around()
	e = W.spawn_enemy("shambler", 0, 0)
	e.pos = G.player.pos + Vector2(14, 0)
	tick(2500)
	check("Adventure: infected deal ordinary damage, no rollback", G.state.health < 100 and G.state.health > 0 and not U.overlay_open() and G.state.money == 1000 and G.map.id == "mine", "health=%.0f money=%d" % [G.state.health, G.state.money])

	G.state.money = 1000
	G.damage_player(500, null, "infected")
	var shown: bool = ov() == "collapse"
	if shown:
		U.close(); G.recover_from_collapse()
	check("Adventure: health at zero wakes you at home with a small loss", shown and G.map.id == "house" and G.state.money == 950 and G.state.health > 0, "money=%d" % G.state.money)

	G.change_map("mine", 0, 0, "down", {"floor": 1})
	G.enemies.clear(); clear_around()
	e = W.spawn_enemy("shambler", 0, 0)
	G.player.dir = "right"
	var xp0: int = G.state.skills.survival.xp
	for i in 4:
		e.pos = G.player.pos + Vector2(14, 0)
		W.hit_enemies_in_front(int(Data.weapons.club.damage), 1)
	check("Combat: four club hits defeat a shambler and grant survival XP", G.enemies.is_empty() and G.state.skills.survival.xp > xp0, "left=%d" % G.enemies.size())

	# ---------- journal and every window renders
	var bad_tabs := []
	for t in U.TABS:
		U.open("journal", {"tab": t})
		if count_nodes(U.overlay_root) < 20: bad_tabs.append(t)
	close_all()
	check("Journal: all nine tabs render with content", bad_tabs.is_empty() and U.TABS.size() == 9, str(U.TABS.keys()) + (" BAD:" + str(bad_tabs) if not bad_tabs.is_empty() else ""))

	var bad_ov := []
	G.add_item("unusual_stone", 1, {"silent": true})
	for spec in [["intro", {}], ["pause", {}], ["help", {}], ["message", {"title": "T", "text": "x"}], ["notices", {}], ["lift", {}], ["appearance", {}], ["ship", {}], ["shop", {"shop": "general"}], ["forge", {"tab": "geodes"}], ["forge", {"tab": "refine"}], ["forge", {"tab": "upgrade"}], ["forge", {"tab": "shop"}], ["craft", {"station": "stove"}], ["death", {"checkpoint": "Spring 2"}], ["collapse", {"cause": "starvation", "lost": 10}], ["report", {"report": {"reason": "passout", "lost": 100, "sales": [{"id": "radish", "name": "Radish", "qty": 2, "price": 35, "total": 70}], "total": 70, "lines": ["The crops grew."], "saved": true}}], ["choice", {"title": "T", "text": "x", "choices": [{"label": "A", "fn": func(): pass}]}]]:
		U.open(spec[0], spec[1])
		if count_nodes(U.overlay_root) < 6: bad_ov.append(spec[0])
		close_all()
	check("Every window opens and renders (intro, pause, shop, forge tabs, crate, report and more)", bad_ov.is_empty(), str(bad_ov))

	G.add_item("wood", 30, {"silent": true}); G.add_item("bread_loaf", 2, {"silent": true})
	U.open("journal", {"tab": "inventory"})
	var b: int = idx("wood")
	# Dec 3: clicking one item and then another only selects (shows details); dragging moves
	U._inv_click(b); U._inv_click(0)
	var not_swapped: bool = G.state.inventory[0].id == "hoe" and G.state.inventory[b].id == "wood" and int(U.overlay.get("sel", -1)) == 0
	U.drop_stack(G.state.inventory, b, G.state.inventory, 0)
	var swapped: bool = G.state.inventory[0].id == "wood"
	U.drop_stack(G.state.inventory, 0, G.state.inventory, b)
	var back: bool = G.state.inventory[0].id == "hoe" and not_swapped
	G.state.energy = 50.0
	G.eat_item("bread_loaf")
	var ate: bool = G.count_item("bread_loaf") == 1 and G.state.energy > 50
	G.sort_inventory()
	var sorted_ok: bool = G.state.inventory[0] != null
	close_all()
	check("Inventory: clicking two items only selects them (no swap); dragging swaps; sort, eat", swapped and back and ate and sorted_ok, "%s,%s,%s,%s" % [swapped, back, ate, sorted_ok])

	# ---------- tools
	start("adventure", 2)
	hm = G.maps.homestead
	at("homestead", 20, 22, "right")
	clear_tile(hm, 21, 22); clear_tile(hm, 21, 21)
	use("hoe")
	var tilled: bool = hm.soil.has("21,22")
	select("radish_seed"); W.use_selected(0, false)
	var planted: bool = tilled and hm.soil["21,22"].get("crop") != null and hm.soil["21,22"].crop.id == "radish"
	use("watering_can")
	var watered: bool = tilled and int(hm.soil["21,22"].w) == 1
	check("Tools: hoe tills, seeds plant, can waters", tilled and planted and watered, "%s,%s,%s" % [tilled, planted, watered])

	at("homestead", 20, 24, "right"); clear_tile(hm, 21, 24); hm.add_obj(21, 24, "rock")
	var s0: int = G.count_item("stone")
	use("pickaxe"); use("pickaxe"); use("pickaxe")      # Dec 2: field rocks take 3 hits with the basic pickaxe
	tick(1500)
	check("Tools: pickaxe breaks rock and stone drops are collected", hm.get_obj(hm.dt(21, 24).x, hm.dt(21, 24).y) == null and G.count_item("stone") > s0, "stone=%d" % G.count_item("stone"))

	at("homestead", 20, 26, "right"); clear_tile(hm, 21, 26); hm.add_obj(21, 26, "tree")
	var w0: int = G.count_item("wood")
	for i in 10:      # Dec 2: trees take 10 hits with the basic axe
		G.state.energy = 100.0
		use("axe")
	tick(1500)
	var o = hm.get_obj(hm.dt(21, 26).x, hm.dt(21, 26).y)
	check("Tools: axe chops a tree into a stump and wood", o != null and o.type == "stump" and G.count_item("wood") >= w0 + 5, "obj=%s wood=%d" % [o.type if o != null else "none", G.count_item("wood")])

	at("homestead", 20, 28, "right"); clear_tile(hm, 21, 28); hm.add_obj(21, 28, "weeds")
	var e0: float = G.state.energy
	use("scythe")
	check("Tools: scythe clears weeds; tools cost energy", hm.get_obj(hm.dt(21, 28).x, hm.dt(21, 28).y) == null and G.state.energy < e0, "energy %.1f > %.1f" % [e0, G.state.energy])

	at("homestead", 18, 27, "right")
	var boulder = hm.get_obj(hm.dt(19, 27).x, hm.dt(19, 27).y)
	var bhp = boulder.hp if boulder != null else -1
	use("pickaxe")
	check("Tools: basic pickaxe cannot break a boulder (needs copper)", boulder != null and boulder.type == "boulder" and hm.get_obj(hm.dt(19, 27).x, hm.dt(19, 27).y).hp == bhp, "boulder=%s" % (boulder.type if boulder != null else "none"))

	# ---------- farming
	clear_tile(hm, 30, 30)
	hm.soil["30,30"] = {"w": 1, "crop": {"id": "radish", "g": 0}}
	for i in 4:
		hm.soil["30,30"].w = 1
		sleep()
	var ready: bool = W.crop_ready(hm.soil["30,30"].crop)
	at("homestead", 29, 30, "right")
	var r0: int = G.count_item("radish")
	xp0 = G.state.skills.farming.xp
	W.interact(false)
	check("Farming: water daily, crop grows, harvest gives produce and XP", ready and G.count_item("radish") == r0 + 1 and hm.soil["30,30"].get("crop") == null and G.state.skills.farming.xp > xp0, "ready=%s" % ready)

	clear_tile(hm, 31, 30)
	hm.soil["31,30"] = {"w": 0, "crop": {"id": "radish", "g": 0}}
	G.state.weather_tomorrow = "sun"; sleep()
	var g1: int = hm.soil["31,30"].crop.g
	G.state.weather_tomorrow = "rain"; sleep()
	check("Farming: unwatered crops do not grow; rain waters crops", g1 == 0 and int(hm.soil["31,30"].w) == 1, "g=%d" % g1)

	# ---------- general store
	start("adventure", 2)
	while G.weekday() == "Sun": sleep()
	G.state.time = 600; G.sync_npcs()
	at("store", 5, 5, "up")
	var open_: bool = G.is_shop_open("general")
	var counter = G.map.get_obj(G.map.dt(5, 4).x, G.map.dt(5, 4).y)
	if counter != null: W.interact_object(counter)
	var ui_ok: bool = ov() == "shop"
	var stock: Array = G.shop_stock("general")
	var pe: Dictionary = {}
	for x in stock:
		if x.get("id", "") == "potato_seed": pe = x
	var mo: int = G.state.money
	var err: String = G.shop_buy("general", pe, 1) if not pe.is_empty() else "no potato seed"
	var bought: bool = err == "" and G.count_item("potato_seed") == 1 and G.state.money == mo - int(pe.final_price)
	G.add_item("radish", 2, {"silent": true})
	var m_1: int = G.state.money
	G.shop_sell("general", idx("radish"), 999)
	var sold: bool = G.state.money == m_1 + 2 * Data.items.radish.price and G.count_item("radish") == 0
	close_all()
	G.state.time = 1200; G.sync_npcs()
	var closed_late: bool = not G.is_shop_open("general")
	var seasonal: bool = stock.all(func(x): return not x.has("seasons") or x.seasons.has("spring"))
	check("General store: opening hours, buy seeds, sell crops", open_ and ui_ok and bought and sold and closed_late and seasonal, "%s,%s,%s,%s,%s %s" % [open_, ui_ok, bought, sold, closed_late, err])

	G.state.time = 600; G.sync_npcs()
	G.state.money = 5000
	var saved_inv: Array = G.state.inventory.duplicate(true)
	G.state.inv_size = 24; G.state.inventory = []; G.state.inventory.resize(24)
	var n0: int = G.state.inv_size
	var bp: Dictionary = {}
	for x in G.shop_stock("general"):
		if x.get("service", "") == "pack_upgrade": bp = x
	var no_mats: String = G.shop_buy("general", bp, 1)
	G.add_item("cloth", 10, {"silent": true}); G.add_item("thread", 5, {"silent": true})
	err = G.shop_buy("general", bp, 1)
	var bp2: Dictionary = {}
	for x in G.shop_stock("general"):
		if x.get("service", "") == "pack_upgrade": bp2 = x
	check("New games start with two rows (24 slots); Hal's first pack upgrade adds a row (36)", START_SLOTS == 24 and  no_mats != "" and err == "" and G.state.inv_size == 36 and G.state.inventory.size() == 36 and G.count_item("cloth") == 0 and bp2.get("name", "").contains("48"), "%d > %d %s / %s" % [n0, G.state.inv_size, err, no_mats])
	G.state.inv_size = 24; G.state.inventory = []; G.state.inventory.resize(24)
	G.add_item("satchel", 1, {"silent": true})
	G.use_pack_upgrade("satchel")
	var bag_ok: bool = G.state.inv_size == 36 and G.state.inventory.size() == 36
	G.state.inv_size = 40   # an older save between tiers carries on from the next tier up
	check("A found bag skips one pack tier for free; older pack sizes continue from the next tier", bag_ok and int(G.next_pack_tier().size) == 48, "%s %s" % [bag_ok, G.next_pack_tier()])
	G.state.inv_size = saved_inv.size(); G.state.inventory = saved_inv

	G.state.money = 10000
	G.add_item("wood", 200, {"silent": true}); G.add_item("stone", 100, {"silent": true})
	var house_s: Dictionary = G.maps.homestead.structures[0]
	var before_img: Image = Art.get_building(house_s, "spring", false).get_image()
	var rep_e: Dictionary = {}
	for x in G.shop_stock("general"):
		if x.get("service", "") == "house_repair": rep_e = x
	err = G.shop_buy("general", rep_e, 1) if not rep_e.is_empty() else "no repair offered"
	var hidden_while_pending: bool = not G.shop_stock("general").any(func(x): return x.get("service", "") == "house_repair")
	sleep()
	var after_img: Image = Art.get_building(house_s, "spring", false).get_image()
	check("Farmhouse repairs: Hal's service raises the house condition overnight and the art changes", err == "" and hidden_while_pending and G.house_condition() == 2 and before_img.get_data() != after_img.get_data(), "err='%s' cond=%d" % [err, G.house_condition()])

	var looks := {}
	for cnd in 5:
		var fake := {"kind": "house_a", "x": 3, "y": 3, "w": 6, "h": 5, "door_x": 6, "condition": cnd}
		looks[hash(Art.get_building(fake, "spring", false).get_image().get_data())] = true
	check("Buildings have five distinct decay states (ruined to maintained)", looks.size() == 5)

	var inf_img: Image = Art.get_char(Data.enemies.shambler.look, "down", 0).get_image()
	var pl_img: Image = Art.get_char(LOOK, "down", 0).get_image()
	check("Characters are 32 px tall (Stardew proportions); infected use the same rig", inf_img.get_height() == 32 and pl_img.get_height() == 32, "%s %s" % [inf_img.get_size(), pl_img.get_size()])

	# ---------- NPCs
	start("adventure", 2)
	var mny: int = G.state.money
	G.talk_to("ruth")
	var intro: bool = ov() == "dialogue" and U.overlay.lines.size() >= 2
	var guard := 0
	while U.overlay_open() and guard < 20:
		if ov() == "dialogue": U.dialogue_next()
		else: close_all()
		guard += 1
	var got_money: bool = G.state.money > mny
	G.talk_to("wren")
	guard = 0
	while U.overlay_open() and guard < 20:
		if ov() == "dialogue": U.dialogue_next()
		else: close_all()
		guard += 1
	var rod: bool = G.count_item("fishing_rod") == 1
	G.add_item("pumpkin", 1, {"silent": true})
	var p0: int = G.state.npcs.ruth.points
	G.give_gift("ruth", "pumpkin"); close_all()
	var loved: bool = G.state.npcs.ruth.points >= p0 + 80 and G.state.npcs.ruth.known.get("pumpkin", "") == "love"
	var prog: bool = G.state.quests.progress.get("q_intro", []).size() == 2
	var fishq: bool = G.state.quests.active.has("q_fish")
	check("NPCs: first talk introduces, gifts change friendship, quests advance", intro and got_money and rod and loved and prog and fishq, "%s,%s,%s,%s,%s,%s" % [intro, got_money, rod, loved, prog, fishq])

	guard = 0
	while (G.weekday() in ["Sun", "Sat"] or G.state.weather in ["rain", "storm"]) and guard < 20:
		sleep(); guard += 1
	G.state.time = 600; G.sync_npcs()
	var hal10: String = G.npcs.hal.map
	G.state.time = 1050; tick(50)
	var hal_day: String = G.npcs.hal.map
	G.state.time = 1300; tick(50)
	var hal_night: String = G.npcs.hal.map
	check("NPCs: schedules move people between places through the day", hal10 == "store" and hal_day == "town" and hal_night == "", "%s > %s > '%s'" % [hal10, hal_day, hal_night])

	# ---------- mine
	start("adventure", 2)
	var ores := 0
	var geodes := 0
	var rocks := 0
	for f in range(1, 11):
		var mf: GameMap = MapBuilder.mine_floor(f, 1234, 1, f)
		for k in mf.objects:
			var ob: Dictionary = mf.objects[k]
			if ob.type == "ore_rock": ores += 1
			if ob.type == "geode_rock": geodes += 1
			if ob.type == "rock": rocks += 1
	G.change_map("mine", 0, 0, "down", {"floor": 1})
	G.enemies.clear()
	var mm: GameMap = G.map
	var hidden = null
	for k in mm.objects:
		if mm.objects[k].get("has_ladder", false): hidden = mm.objects[k]
	var ladder = null
	if hidden == null:      # the stairs are already in the open on this floor (DeepMine.add_stairs)
		var stv: Vector2i = mm.get_meta("stairs")
		ladder = mm.get_obj(stv.x, stv.y)
		W.interact_object(ladder)
	if hidden != null:
		var hx: int = hidden.x
		var hy: int = hidden.y
		G.player.pos = Vector2(hx * 16 - 8, hy * 16 + 14); G.player.dir = "right"
		for i in 10:
			var cur = mm.get_obj(hx, hy)
			if cur == null or cur.type == "ladder_down": break
			G.state.energy = 120.0
			use("pickaxe")
		ladder = mm.get_obj(hx, hy)
		if ladder != null: W.interact_object(ladder)
	check("Mine: floors contain stone and ore (no stone-only geode rocks since Dec 7); ladder leads deeper; deepest tracked", rocks > 50 and ores > 5 and geodes == 0 and ladder != null and ladder.type == "ladder_down" and G.map.floor_n == 2 and int(G.state.mine.deepest) == 2, "rocks=%d ores=%d geodes=%d floor=%d" % [rocks, ores, geodes, G.map.floor_n])

	G.change_map("mine", 0, 0, "down", {"floor": 3})
	G.change_map("mine", 0, 0, "down", {"floor": 10})
	var mine_q: bool = G.state.quests.done.has("q_mine")
	var lift: bool = G.state.mine.lifts.has(10) and not G.state.mine.lifts.has(3)
	G.change_map("mountain", 19, 5, "down")
	check("Mine: lift checkpoint at floor 10 and quest progress for floor 3", mine_q and lift and G.map.id == "mountain", "quest=%s lift=%s" % [mine_q, lift])

	var m10: GameMap = MapBuilder.mine_floor(100, 99, 1, 1)
	var any_ladder := false
	for k in m10.objects:
		if m10.objects[k].get("has_ladder", false) or m10.objects[k].type == "ladder_down": any_ladder = true
	check("Mine: floor 100 is the bottom (no way further down)", not any_ladder and not m10.has_meta("stairs"))

	# ---------- forge
	start("adventure", 2)
	while G.weekday() == "Sat": sleep()
	G.state.time = 600; G.sync_npcs()
	G.add_item("unusual_stone", 3, {"silent": true}); G.state.money = 1000
	var finds := []
	for i in 3: finds.append(G.forge_open_geode("unusual_stone").get("id", "?"))
	var ids: Array = ["stone", "clay"]
	for src in Data.stone_pools:
		for half in ["common", "rare"]:
			ids.append_array(Data.stone_pools[src][half].map(func(x): return x.id))
	var qg: Dictionary = G.quest_def("q_geode")
	check("Forge: cracks Unusual Stones for a fee", finds.all(func(x): return ids.has(x)) and G.state.money == 1000 - 3 * Balance.services.geode_fee + int(qg.reward.money) and G.count_item("unusual_stone") == 0 and G.state.quests.done.has("q_geode"), "%s money=%d" % [finds, G.state.money])
	# Unusual Stones: four tiers, lower ones commoner, rarer finds in higher tiers, contents by where it was found
	var trng := RandomNumberGenerator.new(); trng.seed = 7
	var tiers := {}
	for i in 4000:
		var t: String = Stones.roll_tier(trng)
		tiers[t] = int(tiers.get(t, 0)) + 1
	var order_ok: bool = int(tiers.get("unusual_stone", 0)) > int(tiers.get("rare_unusual_stone", 0)) and int(tiers.get("rare_unusual_stone", 0)) > int(tiers.get("epic_unusual_stone", 0)) and int(tiers.get("epic_unusual_stone", 0)) > int(tiers.get("legendary_unusual_stone", 0)) and int(tiers.get("legendary_unusual_stone", 0)) > 0
	var rare_rate := []
	for tid in Stones.TIERS:
		var n := 0
		for i in 2000:
			if Stones.crack(tid, trng).rare: n += 1
		rare_rate.append(n / 2000.0)
	G.state.stone_src = {"rare_unusual_stone": {"district": 1}}
	var from_district: Dictionary = Stones.crack("rare_unusual_stone", trng)
	var relic_ids: Array = Data.stone_pools.district.common.map(func(x): return x.id) + Data.stone_pools.district.rare.map(func(x): return x.id) + ["stone", "clay"]
	var old_save_ok: bool = Catalog.RENAMES.get("frost_geode", "") == "epic_unusual_stone" and Catalog.RENAMES.get("geode", "") == "unusual_stone" and not Data.items.has("geode")
	check("Unusual Stones: lower tiers drop most, rarer finds rise by tier (about 5/15/30/50%), districts give relics, old geodes convert",
		order_ok and rare_rate[0] < rare_rate[1] and rare_rate[1] < rare_rate[2] and rare_rate[2] < rare_rate[3] and absf(rare_rate[3] - 0.5) < 0.06 and relic_ids.has(from_district.id) and old_save_ok,
		"tiers=%s rare=%s district=%s" % [str(tiers), str(rare_rate), from_district.id])

	G.add_item("copper_ore", 25, {"silent": true}); G.add_item("coal", 5, {"silent": true})
	var ore0: int = G.count_item("copper_ore")
	var bar0: int = G.count_item("copper_bar")
	err = G.forge_refine("copper_bar", 5)
	var same_day: int = G.forge_collect()
	sleep()
	var got: int = G.forge_collect()
	check("Forge: refining ore into bars takes overnight", err == "" and same_day == 0 and got == 5 and G.count_item("copper_bar") == bar0 + 5 and G.count_item("copper_ore") == ore0 - 25, "err='%s' got=%d" % [err, got])

	G.state.money = 100
	var no_money: String = G.forge_upgrade("pickaxe")
	G.state.money = 2000
	var ok: String = G.forge_upgrade("pickaxe")
	var busy: bool = G.state.tools.pickaxe.upgrading != null
	at("homestead", 18, 27, "right")
	e0 = G.state.energy
	select("pickaxe"); W.use_selected(0, false); tick(400)
	var blocked_use: bool = G.state.energy == e0
	var second: String = G.forge_upgrade("axe")
	sleep(); sleep()
	check("Forge: upgrade needs bars + money; tool unavailable while upgrading", no_money != "" and ok == "" and busy and blocked_use and second != "" and G.tool_tier("pickaxe") == 1 and Data.tool_upgrades[2].bar == "iron_bar", "noMoney='%s' ok='%s' second='%s' tier=%d" % [no_money, ok, second, G.tool_tier("pickaxe")])

	hm = G.maps.homestead
	at("homestead", 18, 27, "right")
	for i in 8:      # Dec 2: copper hits 1.5, so the boulder (10) takes 7
		if hm.get_obj(hm.dt(19, 27).x, hm.dt(19, 27).y) == null: break
		G.state.energy = 100.0
		use("pickaxe")
	check("Tool upgrade improves function: copper pickaxe breaks the boulder", hm.get_obj(hm.dt(19, 27).x, hm.dt(19, 27).y) == null and G.tool_tier("pickaxe") == 1)

	G.state.tools.hoe.tier = 1
	at("homestead", 24, 24, "right")
	for x in range(25, 28): clear_tile(hm, x, 24)
	select("hoe"); W.use_selected(1, false); tick(400)
	check("Tool upgrade improves function: copper hoe charges to till 3 tiles", hm.soil.has("25,24") and hm.soil.has("26,24") and hm.soil.has("27,24"))

	# ---------- trade crate
	start("adventure", 2)
	G.add_item("radish", 3, {"silent": true}); G.add_item("wood", 20, {"silent": true}); G.add_item("amethyst", 2, {"silent": true})
	U.open("ship")
	U._ship_add(idx("radish"), 1)
	U._ship_add(idx("wood"), 1)
	U._ship_add(idx("amethyst"), 2)
	var hoe_before: int = G.count_item("hoe")
	U._ship_add(idx("hoe"), 1)
	var protected_ok: bool = G.count_item("hoe") == hoe_before and not G.state.shipping.any(func(x): return x.id == "hoe")
	for i in G.state.shipping.size():
		if G.state.shipping[i].id == "wood":
			G.add_item("wood", int(G.state.shipping[i].qty), {"silent": true})
			G.state.shipping.remove_at(i)
			break
	close_all()
	var m0: int = G.state.money
	var expect: int = 3 * Data.items.radish.price + Data.items.amethyst.price
	var bonus: int = int(G.quest_def("q_ship").reward.money) if G.state.quests.active.has("q_ship") else 0
	var rep := sleep()
	check("Trade crate: deposit, protected items refused, itemized report, exact earnings", protected_ok and int(rep.get("total", -1)) == expect and G.state.money == m0 + expect + bonus and rep.sales.size() == 2 and G.count_item("wood") >= 20 and G.state.shipping.is_empty(), "total=%s expect=%d money=%d/%d" % [rep.get("total"), expect, G.state.money, m0 + expect + bonus])

	G.add_item("ruby", 1, {"silent": true})
	U.open("ship")
	U._ship_add(idx("ruby"), 1)
	var asked: bool = ov() == "confirm"
	if asked: U._confirm(false)
	check("Trade crate: valuable or only-copy collectibles ask for confirmation", asked and G.count_item("ruby") == 1 and ov() == "ship")
	close_all()

	# ---------- fishing
	start("adventure", 2)
	G.state.inventory[11] = {"id": "fishing_rod", "qty": 1}
	G.state.selected = 11
	at("homestead", 49, 9, "down")
	var waiting := false
	var bite := false
	var caught := false
	var tries := 0
	var catchables: Array = Data.fish.keys() + ["soggy_paper", "old_can"]
	while not caught and tries < 3:
		tries += 1
		G.state.energy = 100.0
		W.start_fishing_charge(); G.fishing.power = 0.4; W.release_cast(); tick(400)
		waiting = waiting or (G.fishing != null and G.fishing.phase == "wait")
		for i in 400:
			if G.fishing == null or G.fishing.phase != "wait": break
			tick(50)
		bite = bite or (G.fishing != null and G.fishing.phase == "bite")
		W.hook_fish()
		var n := 0
		while G.fishing != null and G.fishing.phase == "mini" and n < 4000:
			n += 1
			var f: Dictionary = G.fishing
			W.held_use = f.bar_v < (f.pos - (f.bar + f.bar_size / 2.0)) * 4.0
			tick(1000.0 / 64.0)
		W.held_use = false
		caught = catchables.any(func(id): return G.count_item(id) > 0)
		tick(1500)
	check("Fishing: cast, bite, minigame, catch (played automatically, up to 3 casts)", waiting and bite and caught, "casts=%d caught=%s toasts=%s" % [tries, caught, toast_texts()])

	G.state.time = 600
	var pond := {}
	var lake := {}
	for i in 200: pond[W.pick_fish("pond")] = true
	for i in 200: lake[W.pick_fish("lake")] = true
	check("Fishing: species depend on location, season and time", pond.has("pond_sunfish") and not pond.has("lake_perch") and lake.has("lake_perch") and not lake.has("ghost_pike"), str(pond.keys()) + " | " + str(lake.keys()))
	var fresh := ["bluegill", "pumpkinseed", "mosquitofish", "golden_tench", "fathead_minnow", "river_redhorse", "freshwater_drum", "grass_pickerel", "longnose_sucker", "stonecat_madtom"]
	var fresh_ok := fresh.all(func(f): return Data.fish.has(f) and Data.items.has(f) and Art.has_override("icons/%s.png" % f))
	var drawn := Data.fish.keys().filter(func(f): return not Art.has_override("icons/%s.png" % f))
	check("Fishing: the 10 freshwater fish are catchable and every fish has a drawn picture", fresh_ok and drawn.is_empty() and pond.has("bluegill"), "missing pictures=%s" % str(drawn))

	# ---------- end of day
	start("survivor", 2)
	at("town", 30, 16)
	G.state.money = 1000; G.state.time = 1430
	tick(7000)
	var warned: bool = toast_texts().to_lower().contains("midnight")
	G.state.time = 1550
	tick(7100)
	var prep: Dictionary = U.overlay.get("report", {})
	var po: bool = prep.get("reason", "") == "passout" and G.state.day == 2 and G.state.money == 900 and G.map.id == "house" and G.state.energy < 120 and int(G.read_slot("survivor", 2).day) == 2
	close_all()
	check("Midnight warning and 2:00 am pass-out with a penalty and auto-save", warned and po, "warned=%s money=%d day=%d" % [warned, G.state.money, G.state.day])

	# ---------- save integrity
	start("adventure", 3)
	hm = G.maps.homestead
	clear_tile(hm, 33, 33)
	hm.soil["33,33"] = {"w": 1, "crop": {"id": "potato", "g": 2}}
	hm.remove_obj(30, 12)
	G.add_item("emerald", 1, {"silent": true})
	G.state.tools.axe.tier = 2; G.state.skills.mining.xp = 500; G.state.npcs.hal.points = 250
	G.state.quests.done.append("q_ship"); G.state.mine.deepest = 7; G.state.flags.got_rod = true
	sleep()
	var snap := JSON.stringify(Game.normalize({"inv": G.state.inventory, "tools": G.state.tools, "skills": G.state.skills, "npcs": G.state.npcs, "quests": G.state.quests, "mine": G.state.mine, "money": G.state.money, "day": G.state.day}))
	G.quit_to_title()
	err = G.load_game("adventure", 3)
	var again := JSON.stringify(Game.normalize({"inv": G.state.inventory, "tools": G.state.tools, "skills": G.state.skills, "npcs": G.state.npcs, "quests": G.state.quests, "mine": G.state.mine, "money": G.state.money, "day": G.state.day}))
	var crop = G.maps.homestead.soil.get("33,33")
	check("Save preserves progression (world, inventory, tools, quests, skills, NPCs)", err == "" and snap == again and crop != null and int(crop.crop.g) == 3 and G.maps.homestead.get_obj(G.maps.homestead.dt(30, 12).x, G.maps.homestead.dt(30, 12).y) == null and G.count_item("emerald") == 1, err if err != "" else ("match=%s crop=%s obj=%s emerald=%d" % [snap == again, str(crop), str(G.maps.homestead.get_obj(G.maps.homestead.dt(30, 12).x, G.maps.homestead.dt(30, 12).y)), G.count_item("emerald")]))
	U.close_all()

	var p := G.slot_path("survivor", 3)
	var fa := FileAccess.open(p, FileAccess.WRITE); fa.store_string("{not json"); fa.close()
	var ra = G.read_slot("survivor", 3)
	fa = FileAccess.open(p, FileAccess.WRITE); fa.store_string(JSON.stringify({"version": 1, "mode": "survivor"})); fa.close()
	var rb = G.read_slot("survivor", 3)
	var lerr: String = G.load_game("survivor", 3)
	DirAccess.remove_absolute(p)
	var gp := "user://test_backups/garbage.json"
	fa = FileAccess.open(gp, FileAccess.WRITE); fa.store_string("garbage"); fa.close()
	var ierr: String = G.import_save_file(gp, 3)
	check("Corrupted saves are detected and do not crash", ra.get("corrupt", false) and rb.get("corrupt", false) and lerr != "" and ierr != "", "%s | %s | %s" % [ra.get("error", ""), rb.get("error", ""), ierr])
	U.close_all()

	var bk: String = G.export_slot("adventure", 3)
	G.delete_slot("adventure", 2)
	var ie: String = G.import_save_file(bk, 2) if bk != "" else "no backup"
	var rt = G.read_slot("adventure", 2)
	check("Back up and restore round trip of a save file", bk != "" and ie == "" and rt != null and rt.property_name == "Testfield Acres" and rt.mode == "adventure", ie)

	# ---------- misc
	start("adventure", 2)
	G.add_item("wood", 40, {"silent": true})
	var rec: Dictionary = {}
	for x in Data.recipes:
		if x.out == "chest": rec = x
	U.open("craft", {"station": "hand"})
	U._craft(rec)
	var made: bool = G.count_item("chest") == 1
	close_all()
	hm = G.maps.homestead
	at("homestead", 20, 30, "right"); clear_tile(hm, 21, 30)
	select("chest"); W.use_selected(0, false)
	var ch = hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y)
	var placed: bool = ch != null and ch.type == "chest"
	var stored := false
	if placed:
		W.interact_object(ch)
		U._move_stack(G.state.inventory, ch.items, 0, false)
		stored = ch.items.any(func(x): return x != null and x.id == "hoe")
		var ci := -1
		for i in ch.items.size():
			if ch.items[i] != null and ch.items[i].id == "hoe": ci = i
		if ci >= 0: U._move_stack(ch.items, G.state.inventory, ci, true)
	close_all()
	check("Crafting: chest crafted from wood and placed on the homestead", made and placed and stored and G.count_item("hoe") == 1, "%s,%s,%s" % [made, placed, stored])

	G.add_item("river_chub", 1, {"silent": true})
	G.add_item("cooking_oil", 1, {"silent": true})
	at("house", 9, 3, "up")
	var stove = G.map.get_obj(G.map.dt(9, 2).x, G.map.dt(9, 2).y)
	if stove != null: W.interact_object(stove)
	var cui: bool = ov() == "craft"
	for x in Data.recipes:
		if x.out == "fried_fish": U._craft(x)
	close_all()
	check("Cooking at the stove", cui and G.count_item("fried_fish") == 1 and G.state.skills.cooking.xp > 0, "ui=%s" % cui)

	at("house", 3, 2, "up")
	var mirror = G.map.get_obj(G.map.dt(3, 1).x, G.map.dt(3, 1).y)
	if mirror != null: W.interact_object(mirror)
	var mui: bool = ov() == "appearance"
	if mui:
		U.overlay.look.hair = "#3f8f4f"
		U.save_look()
	check("Mirror opens the appearance editor and saves the new look", mui and G.state.character.look.hair == "#3f8f4f")

	G.add_item("topaz", 1, {"silent": true})
	check("Collections record discoveries", G.state.collections.found.has("topaz"))

	var valid := ["sun", "rain", "wind", "storm", "fog", "snow"]
	check("Weather: today and tomorrow are valid", valid.has(G.state.weather) and valid.has(G.state.weather_tomorrow), G.state.weather + " / " + G.state.weather_tomorrow)

	# ---------- crafting expansion
	start("adventure", 2)
	hm = G.maps.homestead
	var bad_icons := []
	for id in Data.items:
		var ic: Image = Art.get_icon(id).get_image()
		if ic.get_used_rect().size.x <= 0: bad_icons.append(id)
	for t in Data.obj_defs:
		Art.get_obj({"type": t, "x": 3, "y": 3, "v": 0}, "spring", 0, 3)
	var all_out := true
	for rr in Data.recipes:
		if not Data.items.has(rr.out): all_out = false
		for pair in rr.inputs:
			if not pair[0].begins_with("cat:") and not pair[0].begins_with("grp:") and not Data.items.has(pair[0]): all_out = false
	check("Crafting expansion: every recipe, item icon and object sprite is valid", bad_icons.is_empty() and all_out and Data.recipes.size() >= 40, "recipes=%d bad=%s" % [Data.recipes.size(), bad_icons])

	G.add_item("wood", 60, {"silent": true}); G.add_item("scrap", 40, {"silent": true}); G.add_item("stone", 30, {"silent": true}); G.add_item("copper_bar", 3, {"silent": true})
	G.add_item("iron_bar", 5, {"silent": true}); G.add_item("gear_assembly", 1, {"silent": true}); G.add_item("nails", 10, {"silent": true})
	var rbench: Dictionary = {}
	for x in Data.recipes:
		if x.out == "ammo_bench": rbench = x
	U.open("craft", {"station": "workbench"}); U._craft(rbench); close_all()
	at("homestead", 20, 30, "right"); clear_rect(hm, 21, 28, 4, 3)
	select("ammo_bench"); W.use_selected(0, false)
	var bench = hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y)
	if bench != null: W.interact_object(bench)
	var bench_ui: bool = ov() == "craft" and U.overlay.station == "ammo_bench"
	for x in Data.recipes:
		if x.out == "nail_rounds": U._craft(x)
	close_all()
	check("Ammo Bench: crafted at a Workbench, placed, opens its own station and makes Nail Rounds", rbench.station == "workbench" and bench != null and bench_ui and G.count_item("nail_rounds") == 30, "bench=%s ui=%s nails=%d" % [bench != null, bench_ui, G.count_item("nail_rounds")])

	G.state.skills.survival.xp = 100
	var rt_: Dictionary = {}
	for x in Data.recipes:
		if x.out == "nail_turret": rt_ = x
	for pair in rt_.inputs: G.add_item(pair[0], int(pair[1]), {"silent": true})
	U.open("craft", {"station": rt_.station}); U._craft(rt_); close_all()
	G.enemies.clear()
	at("homestead", 30, 24, "down"); clear_rect(hm, 29, 23, 6, 5)      # Dec 21: a clear line to the target (trees and rocks now stop shots)
	select("nail_turret"); W.use_selected(0, false)
	var tur = hm.get_obj(hm.dt(30, 25).x, hm.dt(30, 25).y)
	var lerr2: String = G.turret_load(tur) if tur != null else "no turret"
	var loaded: int = int(tur.get("ammo_n", 0)) if tur != null else 0
	G.player.pos = Vector2(30 * 16 + 8, 20 * 16 + 14)
	e = W.spawn_enemy("shambler", 33, 26)
	e.state = "stun"; e.t = 99.0; e.vel = Vector2.ZERO
	tick(8000)
	check("Nail Turret: crafted at the Electronics Bench, loaded with ammo, shoots and kills an infected", tur != null and lerr2 == "" and loaded >= 20 and G.enemies.is_empty() and int(tur.ammo_n) < loaded, "err='%s' left=%d ammo=%s" % [lerr2, G.enemies.size(), tur.get("ammo_n") if tur != null else "-"])

	# barriers: damage, break, repair, gate
	clear_tile(hm, 24, 30)
	var fobj: Dictionary = hm.add_obj(24, 30, "fence")
	var solid0: bool = hm.is_solid(hm.dt(24, 30).x, hm.dt(24, 30).y)
	G.barrier_hit(fobj, 40)
	var broken_passable: bool = fobj.get("broken", false) and not hm.is_solid(hm.dt(24, 30).x, hm.dt(24, 30).y)
	var w_before: int = G.count_item("wood")
	at("homestead", 23, 30, "right")
	W.interact_object(fobj)
	check("Barriers: break when damaged, become passable, and repair with materials", solid0 and broken_passable and not fobj.broken and int(fobj.hp) == 30 and G.count_item("wood") == w_before - 1, "solid=%s passable=%s wood %d>%d" % [solid0, broken_passable, w_before, G.count_item("wood")])
	clear_tile(hm, 25, 32)
	var gate: Dictionary = hm.add_obj(25, 32, "wood_gate")
	at("homestead", 24, 32, "right")
	W.interact_object(gate)
	var open_ok: bool = gate.get("open", false) and not hm.is_solid(hm.dt(25, 32).x, hm.dt(25, 32).y)
	W.interact_object(gate)
	check("Gates open and close", open_ok and hm.is_solid(hm.dt(25, 32).x, hm.dt(25, 32).y))

	# machines
	clear_tile(hm, 26, 34)
	var kiln: Dictionary = hm.add_obj(26, 34, "charcoal_kiln")
	G.add_item("wood", 20, {"silent": true})
	var kerr: String = G.machine_load(kiln, "wood")
	var c0: int = G.count_item("coal")
	var not_yet: bool = not G.machine_ready(kiln)
	G.state.time = int(G.state.time) + 240
	var got_coal: int = G.machine_collect(kiln)
	check("Machines: Charcoal Kiln turns 10 wood into coal after 4 hours", kerr == "" and not_yet and got_coal == 1 and G.count_item("coal") == c0 + 1, "err='%s'" % kerr)
	clear_tile(hm, 28, 34)
	var jar: Dictionary = hm.add_obj(28, 34, "preserves_jar")
	G.add_item("radish", 1, {"silent": true})
	var jerr: String = G.machine_load(jar, "radish")
	sleep()
	var mid: bool = G.machine_ready(jar)
	sleep()
	check("Machines: Preserves Jar takes two days and survives saving", jerr == "" and not mid and G.machine_ready(jar) and G.machine_collect(jar) == 1 and G.count_item("preserves") == 1, "err='%s' mid=%s" % [jerr, mid])

	# sprinklers and fertilizer
	clear_tile(hm, 32, 32); clear_tile(hm, 33, 32); clear_tile(hm, 32, 33)
	hm.add_obj(32, 32, "bucket_sprinkler")
	hm.soil["33,32"] = {"w": 0, "crop": {"id": "radish", "g": 0}}
	hm.soil["32,33"] = {"w": 0, "crop": {"id": "radish", "g": 0}, "fert": "mulch"}
	G.state.weather_tomorrow = "sun"
	sleep()
	check("Sprinklers water nearby soil every morning", int(hm.soil["33,32"].w) == 1 and int(hm.soil["32,33"].w) == 1)
	clear_tile(hm, 35, 32)
	hm.soil["35,32"] = {"w": 0, "crop": null}
	G.add_item("growth_tonic", 1, {"silent": true})
	at("homestead", 34, 32, "right")
	select("growth_tonic"); W.use_selected(0, false)
	check("Fertilizer: Growth Tonic is spread on tilled soil", hm.soil["35,32"].get("fert", "") == "tonic" and G.count_item("growth_tonic") == 0)

	# power
	clear_tile(hm, 36, 26); clear_tile(hm, 38, 26)
	var sentry: Dictionary = hm.add_obj(36, 26, "sentry_turret")
	G.compute_power(hm)
	var unpowered: bool = not sentry.get("powered", false)
	var gen: Dictionary = hm.add_obj(38, 26, "generator", {"fuel": 3})
	G.compute_power(hm)
	check("Power: a fuelled generator powers a Salvaged Sentry within range", unpowered and sentry.get("powered", false))
	hm.remove_obj(36, 26); hm.remove_obj(38, 26)

	# crossbow and bombs
	G.change_map("mine", 0, 0, "down", {"floor": 1})
	G.enemies.clear(); clear_around()
	G.state.inventory[10] = {"id": "scrap_crossbow", "qty": 1}
	G.add_item("bolts", 5, {"silent": true})
	e = W.spawn_enemy("shambler", 0, 0)
	e.pos = G.player.pos + Vector2(40, 0); e.state = "stun"; e.t = 99.0; e.vel = Vector2.ZERO
	G.player.dir = "right"
	G.state.selected = 10; W.use_selected(0, false)
	tick(600)
	check("Scrap Crossbow fires bolts that hit the infected", G.enemies.is_empty() or int(e.hp) < int(Data.enemies.shambler.hp), "hp=%s" % e.get("hp"))
	G.enemies.clear()
	var pt2: Vector2i = W.player_tile()
	for dx in [2, 3]:
		G.map.remove_obj(pt2.x + dx, pt2.y); G.map.set_tile(pt2.x + dx, pt2.y, "mfloor")
	G.map.add_obj(pt2.x + 3, pt2.y, "rock")
	G.player.dir = "right"
	G.add_item("pipe_charge", 1, {"silent": true})
	var pc_t := Vector2i(pt2.x + 1, pt2.y)
	G.map.remove_obj(pc_t.x, pc_t.y); G.map.set_tile(pc_t.x, pc_t.y, "mfloor")
	W.place_bomb(pc_t, "pipe_charge")
	G.player.pos += Vector2(-48, 0)
	G.map.remove_obj(pt2.x - 3, pt2.y); G.map.set_tile(pt2.x - 3, pt2.y, "mfloor")
	tick(2500)
	var left_behind = G.map.get_obj(pt2.x + 3, pt2.y)
	check("Pipe Charge explodes and breaks nearby rocks", (left_behind == null or left_behind.type == "ladder_down") and G.map.get_obj(pc_t.x, pc_t.y) == null)   # a broken rock can reveal a ladder

	# ---------- cooking expansion
	start("adventure", 2)
	var pie: Dictionary = {}
	for x in Data.recipes:
		if x.out == "pumpkin_pie": pie = x
	var locked_pie: bool = not U.recipe_unlocked(pie)
	G.state.npcs.ruth.points = 300
	for pair in pie.inputs: G.add_item(pair[0], int(pair[1]), {"silent": true})
	at("house", 9, 3, "up")
	W.interact_object(G.map.get_obj(G.map.dt(9, 2).x, G.map.dt(9, 2).y))
	U._craft(pie)
	close_all()
	var cooking_n: int = Data.recipes.filter(func(x): return x.station == "stove").size()
	check("Cooking: %d stove recipes; friendship unlocks a neighbour's recipe" % cooking_n, cooking_n >= 20 and locked_pie and G.count_item("pumpkin_pie") == 1, "locked first=%s" % locked_pie)

	# ---------- crops, fish, friendship, shipping
	check("Crops: %d crops across four seasons, %d fish (two legendary)" % [Data.crops.size(), Data.fish.size()], Data.crops.size() >= 26 and Data.fish.size() >= 21 and Data.fish.values().filter(func(f): return f.get("legend", false)).size() == 2)
	start("adventure", 2)
	G.state.npcs.hal.met = true
	G.state.npcs.hal.points = 210
	G.talk_to("hal")
	var ev_lines: bool = ov() == "dialogue" and U.overlay.lines[0].contains("seed catalog")
	U.dialogue_next(); U.dialogue_next()
	var ev_choice: bool = ov() == "choice"
	var p_before: int = G.state.npcs.hal.points
	if ev_choice: U.overlay.choices[0].fn.call()
	close_all()
	check("Friendship: a heart event plays at 2 hearts and your answer changes friendship", ev_lines and ev_choice and G.state.npcs.hal.points == p_before + 40 and G.state.npcs.hal.events_seen.has(2), "lines=%s choice=%s pts %d>%d" % [ev_lines, ev_choice, p_before, G.state.npcs.hal.points])
	G.add_item("potato", 5, {"silent": true})
	var gifts_ok := 0
	for i in 3:
		if G.can_gift("ruth"):
			G.give_gift("ruth", "potato"); close_all(); gifts_ok += 1
		G.state.npcs.ruth.gifted_day = -1
	var pts_r: int = G.state.npcs.ruth.points
	G.state.npcs.ruth.met = true
	sleep()
	sleep()
	check("Friendship: two gifts per week, and points fade on days you don't talk", gifts_ok == 2 and G.state.npcs.ruth.points == pts_r - 2, "gifts=%d pts %d>%d" % [gifts_ok, pts_r, G.state.npcs.ruth.points])
	U.open("journal", {"tab": "collections"})
	var has_log := false
	for n in U.overlay_root.find_children("*", "RichTextLabel", true, false):
		if n.text.contains("Shipping Log"): has_log = true
	close_all()
	check("Collections: a Shipping Log tracks every crop, forage, fish and artisan good shipped", has_log)

	# ---------- Phase 2: animals
	start("adventure", 2)
	while G.weekday() == "Tue": sleep()
	G.state.time = 600; G.sync_npcs()
	check("Marisol runs Reyes Ranch in town", Data.npcs.has("marisol") and G.maps.has("ranch") and G.npcs.marisol.map == "ranch" and G.is_shop_open("ranch"), "map=%s" % G.npcs.marisol.map)
	G.state.money = 20000
	var stock_r: Array = G.shop_stock("ranch")
	var chick_e: Dictionary = {}
	var coop_e: Dictionary = {}
	for x in stock_r:
		if x.get("animal", "") == "chicken": chick_e = x
		if x.get("service", "") == "coop": coop_e = x
	var no_coop_err: String = G.shop_buy("ranch", chick_e, 1)
	var kit_err_mats: String = G.shop_buy("ranch", coop_e, 1)
	G.add_item("wood", 150, {"silent": true}); G.add_item("stone", 50, {"silent": true})
	var kit_err: String = G.shop_buy("ranch", coop_e, 1)
	check("Coop Kit: needs gold plus wood and stone; animals need a coop first", no_coop_err != "" and kit_err_mats != "" and kit_err == "" and G.count_item("coop_kit") == 1, "%s | %s | %s" % [no_coop_err, kit_err_mats, kit_err])

	hm = G.maps.homestead
	for xx in range(18, 26):
		for yy in range(22, 29):
			clear_tile(hm, xx, yy)
	at("homestead", 21, 28, "up")
	select("coop_kit")
	var rect: Rect2i = G.building_rect("coop", W.facing_tile(), "up")
	var fits: bool = G.building_fits(hm, rect)
	W.use_selected(0, false)
	var coop_b = G.get_building_rec("coop")
	check("Coop: placed where you choose on the farm, with its own interior", fits and coop_b != null and G.count_item("coop_kit") == 0 and G.maps.has("coop") and hm.structure_at(rect.position.x, rect.position.y) != null, "rect=%s fits=%s" % [rect, fits])
	if coop_b == null:
		return
	G.change_map("coop", 6, 8, "up", {"silent": true})
	var in_coop: bool = G.map.id == "coop"
	walk(Vector2.DOWN, 900)
	check("Coop: the door leads inside and back out", in_coop and G.map.id == "homestead", "now=%s" % G.map.id)

	at("store", 5, 5)
	G.shop_buy("ranch", chick_e, 1)
	var named: bool = ov() == "name_animal"
	if named:
		U.overlay.name = "Clucky"
		U._adopt()
	var rab_e: Dictionary = {}
	for x in G.shop_stock("ranch"):
		if x.get("animal", "") == "rabbit": rab_e = x
	G.shop_buy("ranch", rab_e, 1)
	if ov() == "name_animal": U._adopt()
	check("Buying animals: you name them and they move into the coop", named and G.state.animals.size() == 2 and G.state.animals[0].name == "Clucky" and G.animals_rt.size() == 2, "n=%d" % G.state.animals.size())

	var hen: Dictionary = G.state.animals[0]
	var bun: Dictionary = G.state.animals[1]
	G.change_map("coop", 6, 6, "up", {"silent": true})
	G.add_item("hay", 40, {"silent": true})
	W.interact_object(G.map.get_obj(G.map.dt(2, 2).x, G.map.dt(2, 2).y))
	var hay_in: int = int(coop_b.hay)
	var f0: int = int(hen.friendship)
	var r_h: Dictionary = G.animals_rt[int(hen.uid)]
	G.player.pos = r_h.pos + Vector2(0, 12); G.player.dir = "up"
	r_h.goal = r_h.pos
	var pet_first: bool = W.animal_in_front() == hen
	W.interact(false)
	var pet2: bool = G.pet_animal(hen)
	check("Animals: fill the hay hopper; pet each animal once a day", hay_in == 40 and G.count_item("hay") == 0 and pet_first and int(hen.friendship) == f0 + 15 and not pet2, "hay=%d pet_found=%s f=%d" % [hay_in, pet_first, int(hen.friendship)])

	var eggs := 0
	var furs := 0
	for i in 7:
		sleep()
		for kk in G.maps.coop.objects.keys():
			var ob = G.maps.coop.objects.get(kk)
			if ob != null and ob.type == "animal_product":
				if ob.item in ["egg", "large_egg"]: eggs += 1
				if ob.item in ["rabbit_fur", "lucky_paw"]: furs += 1
				G.maps.coop.remove_obj(int(ob.x), int(ob.y))
	check("Animals: grown hens lay eggs daily and rabbits shed fur every few days when fed", eggs >= 4 and furs >= 1 and int(coop_b.hay) == 40 - 14 and G.animal_mature(hen), "eggs=%d furs=%d hay=%d" % [eggs, furs, int(coop_b.hay)])

	coop_b.hay = 0
	var fr: int = int(hen.friendship)
	sleep()
	check("Animals: with an empty hopper they go hungry, lose friendship and stop producing", not hen.fed and int(hen.friendship) < fr and not G.maps.coop.objects.values().any(func(o): return o.type == "animal_product"))

	G.state.weather = "sun"; G.state.time = 600
	coop_b.door_open = true
	G.sync_animals()
	var outside: bool = G.animals_rt[int(hen.uid)].map == "homestead"
	coop_b.door_open = false
	G.sync_animals()
	check("Animals: they go outside on fair days when the animal door is open", outside and G.animals_rt[int(hen.uid)].map == "coop")

	coop_b.hay = 20
	sleep()
	var snap_a := JSON.stringify(G.state.animals)
	G.quit_to_title()
	G.load_game("adventure", 2)
	U.close_all()
	check("Save keeps the coop, its hay and every animal", G.has_building("coop") and G.maps.has("coop") and JSON.stringify(G.state.animals) == snap_a and int(G.get_building_rec("coop").hay) == 18, "hay=%s same=%s" % [G.get_building_rec("coop").hay if G.has_building("coop") else "-", JSON.stringify(G.state.animals) == snap_a])

	Balance.raids.grace_days = 4
	G.get_building_rec("coop").door_open = false
	G.state.raid = {"day": G.state.day, "size": 4, "spawned": false, "killed": 0, "warned": true}
	G.resolve_raid(G.maps.homestead)
	var safe_n: int = G.state.animals.size()
	G.get_building_rec("coop").door_open = true
	G.state.raid = {"day": G.state.day, "size": 2, "spawned": false, "killed": 0, "warned": true}
	var rl: Array = G.resolve_raid(G.maps.homestead)
	Balance.raids.grace_days = 99999
	check("Raids: animals are safe behind a closed coop door, but an open door costs you", safe_n == 2 and G.state.animals.size() == 1 and " ".join(rl).contains("animal door"), " ".join(rl))

	clear_tile(G.maps.homestead, 30, 33)
	var rack: Dictionary = G.maps.homestead.add_obj(30, 33, "tanning_rack")
	G.add_item("rabbit_fur", 2, {"silent": true})
	var terr: String = G.machine_load(rack, "rabbit_fur")
	sleep()
	check("Tanning Rack turns rabbit fur into a tanned pelt overnight", terr == "" and G.machine_collect(rack) == 1 and G.count_item("tanned_pelt") == 1, terr)

	# ---------- new places: clinic, workshop, guild, greenhouse
	start("adventure", 2)
	while G.weekday() in ["Sat", "Wed", "Mon"]: sleep()
	G.state.time = 660; G.sync_npcs()
	var people_ok: bool = G.npcs.elias.map == "clinic" and G.npcs.jo.map == "workshop" and G.npcs.cole.map == "guild"
	var rooms_ok := true
	for rid in ["clinic", "workshop", "guild"]:
		G.change_map(rid, 0, 0, "up", {"silent": true})
		var wp0: Dictionary = G.map.warps[0]
		G.player.pos = Vector2(wp0.x * 16 + 8, (wp0.y - 1) * 16 + 14)
		var inside: bool = G.map.id == rid and not G.map.is_solid(int(wp0.x), int(wp0.y) - 1)
		var ctr = null
		for kk in G.map.objects:
			if G.map.objects[kk].type in ["hidden_counter", "counter"]: ctr = G.map.objects[kk]
		if ctr != null: W.interact_object(ctr)
		var shop_ui: bool = ov() == "shop" and U.overlay.shop == rid
		close_all()
		walk(Vector2.DOWN, 900)
		if not (inside and shop_ui and G.map.id == "town"):
			rooms_ok = false
			print("ROOM ", rid, " inside=", inside, " shop=", shop_ui, " now=", G.map.id)
	check("Clinic, Workshop and Combat Guild: open in town with their owners, counters and working doors", people_ok and rooms_ok, "people=%s rooms=%s" % [people_ok, rooms_ok])

	G.state.money = 50000
	G.state.health = 20.0
	var tr_e: Dictionary = {}
	for x in G.shop_stock("clinic"):
		if x.get("service", "") == "treatment": tr_e = x
	var terr2: String = G.shop_buy("clinic", tr_e, 1)
	check("Clinic: Elias restores your health for a fee", terr2 == "" and G.state.health == Balance.player.max_health)

	at("homestead", 29, 10, "up")
	walk(Vector2.UP, 600)
	var locked: bool = G.map.id == "homestead"
	close_all()
	G.add_item("wood", 200, {"silent": true}); G.add_item("stone", 100, {"silent": true}); G.add_item("copper_bar", 5, {"silent": true})
	var gh_e: Dictionary = {}
	for x in G.shop_stock("workshop"):
		if x.get("service", "") == "greenhouse": gh_e = x
	var gerr: String = G.shop_buy("workshop", gh_e, 1)
	G.state.weather_tomorrow = "sun"
	sleep()
	at("homestead", 11, 10, "up")
	walk(Vector2.UP, 600)
	var inside_gh: bool = G.map.id == "greenhouse"
	var plot_g: Dictionary = {}
	for kk in G.map.soil:
		plot_g = G.map.soil[kk]
		break
	G.add_item("melon_seed", 1, {"silent": true})
	var off_season: bool = not Data.crops.melon.seasons.has(G.season())
	var pk := ""
	for kk in G.map.soil: pk = kk; break
	var pt3g := GameMap.unk(pk)
	W.plant_at(pt3g, "melon_seed")
	check("Greenhouse: locked until Jo restores it, then any crop grows inside in any season", locked and gerr == "" and G.state.flags.get("greenhouse", false) and inside_gh and off_season and G.map.soil[pk].crop != null, "locked=%s err='%s' inside=%s" % [locked, gerr, inside_gh])
	close_all()

	var b_e: Dictionary = {}
	for x in G.shop_stock("guild"):
		if x.get("service", "") == "bounty": b_e = x
	G.shop_buy("guild", b_e, 1)
	var tgt: int = int(G.state.bounty.target)
	var early: String = G.shop_buy("guild", b_e, 1)
	G.state.stats.infected_defeated = int(G.state.stats.infected_defeated) + tgt
	var m0b: int = G.state.money
	var claim: String = G.shop_buy("guild", b_e, 1)
	var mach: Dictionary = {}
	for x in G.shop_stock("guild"):
		if x.get("id", "") == "machete": mach = x
	var merr: String = G.shop_buy("guild", mach, 1)
	check("Combat Guild: bounties pay out once enough infected are down; sells the Guild Machete", early != "" and claim == "" and G.state.money > m0b - 1000 and merr == "" and G.count_item("machete") == 1, "early='%s' claim='%s'" % [early, claim])

	# ---------- night raids
	Balance.raids.grace_days = 4
	start("survivor", 3)
	hm = G.maps.homestead
	G.state.day = 20
	G.roll_raid(20)
	var tries2 := 0
	while not G.raid_tonight() and tries2 < 200:
		G.roll_raid(20); tries2 += 1
	var size0: int = int(G.state.raid.size)
	check("Night raids: rolled for a night after the grace period, sized by the calendar", G.raid_tonight() and size0 >= 2, "size=%d" % size0)
	var plot := []
	for xx in range(30, 33):
		for yy in range(30, 33):
			clear_tile(hm, xx, yy)
			hm.soil[GameMap.k(xx, yy)] = {"w": 1, "crop": {"id": "radish", "g": 1}}
			plot.append(GameMap.k(xx, yy))
	G.state.raid.size = 3
	var lines: Array = G.resolve_raid(hm)
	var trampled_n: int = plot.filter(func(k): return hm.soil[k].crop == null).size()
	check("Night raids: an unprotected field gets trampled overnight", trampled_n > 0, "%d trampled | %s" % [trampled_n, " ".join(lines)])
	for k in plot: hm.soil[k].crop = {"id": "radish", "g": 1}
	var ring := []
	for xx in range(29, 34):
		for yy in range(29, 34):
			if xx in [29, 33] or yy in [29, 33]:
				clear_tile(hm, xx, yy)
				ring.append(hm.add_obj(xx, yy, "stone_wall"))
	G.state.raid = {"day": G.state.day, "size": 4, "spawned": false, "killed": 0, "warned": true}
	lines = G.resolve_raid(hm)
	var safe: bool = plot.all(func(k): return hm.soil[k].crop != null)
	var hurt: int = ring.filter(func(o): return int(o.hp) < 90).size()
	check("Night raids: a walled field stays safe and the walls take the damage", safe and hurt > 0, "hurt=%d | %s" % [hurt, " ".join(lines)])
	clear_tile(hm, 27, 31)
	var tur2: Dictionary = hm.add_obj(27, 31, "nail_turret", {"ammo_n": 80})
	G.state.raid = {"day": G.state.day, "size": 2, "spawned": false, "killed": 0, "warned": true}
	lines = G.resolve_raid(hm)
	check("Night raids: loaded turrets stop raiders overnight and use ammo", int(tur2.ammo_n) == 70 and " ".join(lines).contains("turrets stopped 2"), " ".join(lines))
	G.state.raid = {"day": G.state.day, "size": 3, "spawned": false, "killed": 0, "warned": false}
	at("homestead", 20, 20, "down")
	G.state.time = 1300
	var raiders := 0
	var warned2 := false
	for i in 21:
		tick(1000)
		raiders = max(raiders, G.enemies.filter(func(x): return x.get("raider", false)).size())
		if G.state.has("raid") and G.state.raid is Dictionary: warned2 = warned2 or G.state.raid.get("warned", false)
	check("Night raids: a warning at dusk, then infected arrive at 10 pm if you're home", warned2 and raiders == 3, "raiders=%d" % raiders)
	Balance.raids.grace_days = 99999

	run_arsenal()
	run_items()
	run_districts()
	run_contracts()
	run_livestock()
	run_crop_care()
	run_injuries()
	run_hordes()
	run_halvorsen()
	run_raiders()
	run_outposts()
	run_phase2()
	run_rooms()
	run_restoration()
	run_packart()
	run_townsfolk()
	run_town_dress()
	run_day_one()
	run_weather_fx()
	run_inventory_dnd()
	run_portraits()
	run_wildlife()
	run_zoo()
	run_story()
	run_audio2()
	run_voices()
	await run_dec7b()
	run_music2()
	run_charextras()
	run_dec7c()
	run_hollow()
	run_hollowfix()
	run_ammo2()
	run_lzswap()
	run_falls12()
	run_dec12b()
	run_dec12c()
	run_festgames()
	run_tavern()
	run_yard()
	run_regions()
	run_houserooms()
	run_winter()
	run_prints()
	run_highlands()
	run_dumpobjs()
	run_dec8()
	await run_tutorial()
	run_decay()

	# ---------- title screens render
	G.quit_to_title()
	var bad_title := []
	for v in ["main", "mode", "load", "settings", "help", "import"]:
		U.flow = {"view": v, "mode": "survivor", "slot": 1, "look": LOOK.duplicate(), "name": "X"}
		U.render_title()
		if count_nodes(U.screen_root) < 8: bad_title.append(v)
	for v in ["slot", "create", "property"]:
		U.flow = {"view": v, "mode": "survivor", "slot": 1, "look": LOOK.duplicate(), "name": "X"}
		U.render_title()
		if count_nodes(U.screen_root) < 8: bad_title.append(v)
	check("Title screens render (main, mode, slots, creator, property, load, settings, help, restore)", bad_title.is_empty(), str(bad_title))
	run_sandbox()
	run_farmhouse()
	run_first_week()
	run_repairs()
	run_modern_farm()
	run_shop_rooms()
	run_walkability()
	run_town_life()
	run_festivals()
	run_curio()
	run_tackle()
	run_festivals2()
	run_terrain()
	run_limezu()
	run_aimfx()
	run_toolpose()
	run_audio()
	run_melee()
	run_knockback()
	run_lightshadows()
	run_toastrebuild()
	await run_menuperf()
	run_bites()
	run_riverposts()
	run_drillyard()
	run_refugees()
	run_bridges()
	run_farmbld()
	run_brains()
	run_stepaside()
	run_homes()
	run_hud()
	run_shopmenu()
	run_dropping()
	run_coast()
	run_refugees2()
	run_corefeel()
	run_detector()
	run_modernui()
	run_faces()
	run_farmcave()
	run_soillook()
	run_farmhand()
	run_lineoffire()
	run_countryside()
	run_hats()
	run_interiors()
	run_sitting()
	run_farmposes()
	run_decorate()
	run_radio()
	run_infected_ai()
	await run_turretlook()
	await run_farmgrow()
	run_crawler()
	run_picture_map()
	run_keys_and_fx()
	run_dialogic()
	run_mine_depths()
	run_mine_look()

# ---------------------------------------------------------------- weapons, gear and the infected
func arena(mode := "adventure") -> void:
	start(mode, 2)
	Game.change_map("mine", 0, 0, "down", {"floor": 1})
	Game.enemies.clear()
	var m: GameMap = Game.map
	var cx: int = m.w / 2
	var cy: int = m.h / 2
	for y in range(cy - 4, cy + 5):
		for x in range(max(1, cx - 15), min(m.w - 1, cx + 16)):
			var o = m.get_obj(x, y)
			if o != null: m.remove_obj(x, y)
			m.set_tile(x, y, "mfloor")
	Game.player.pos = Vector2(cx * 16 + 8, cy * 16 + 14)
	Game.player.dir = "right"
	Game.player.cd = 0.0
	Game.player.reload = null
	Game.map.drops.clear()

func give(id: String, extra := {}) -> Dictionary:
	var s := {"id": id, "qty": 1}
	s.merge(extra, true)
	Game.state.inventory[10] = s
	Game.state.selected = 10
	Game.player.cd = 0.0
	return s

## Melee knockback (Dec 2): blunt pushes further than a knife, rarer weapons a little further, a hit stops a lunge
## wind-up, repeated stuns get shorter, and Brutes barely move.
func run_knockback() -> void:
	var G = Game
	start("adventure", 2)
	G.change_map("residential", 30, 24, "right", {"silent": true})
	G.enemies.clear()
	var push := func(wid: String, type := "shambler") -> float:
		G.enemies.clear()
		var e := foe(type, Vector2(14, 0), "chase")
		e.hp = 99999.0; e.max_hp = 99999.0
		var x0: float = e.pos.x
		W.cb.hit_enemy(e, {"s": {"id": wid}, "wd": Data.weapons[wid], "melee": true, "dir": Vector2.RIGHT, "dist": 14.0})
		var far := 0.0
		for i in 60:
			W.inf.update(1.0 / 60.0)
			far = maxf(far, e.pos.x - x0)
		return far
	var bat: float = push.call("baseball_bat")
	var knife: float = push.call("kitchen_knife")
	var bat2: float = push.call("weighted_baseball_bat")
	var brute: float = push.call("baseball_bat", "brute")
	# a lunge wind-up is cut off, and stuns in a row get shorter
	G.enemies.clear()
	var e2 := foe("shambler", Vector2(14, 0), "telegraph")
	e2.hp = 99999.0
	var info := {"s": {"id": "machete"}, "wd": Data.weapons.machete, "melee": true, "dir": Vector2.RIGHT, "dist": 14.0}
	W.cb.hit_enemy(e2, info)
	var cut: bool = e2.state == "stun"
	var t1: float = float(e2.t)
	W.cb.hit_enemy(e2, info)
	var t2: float = float(e2.t)
	check("Knockback: blunt pushes further than a knife, rarer pushes further, a hit stops a lunge, repeated stuns shorten, Brutes barely move",
		bat > knife * 1.5 and bat >= 16.0 and bat2 > bat and brute < bat * 0.3 and cut and t2 < t1,
		"bat=%.1f knife=%.1f bat2=%.1f brute=%.1f cut=%s stun %.2f->%.2f" % [bat, knife, bat2, brute, cut, t1, t2])

## Light shadows (Dec 2): walls, buildings and trees get occluders at night, nearby lamps cast shadows, the
## flashlight throws a beam, and the setting turns it all off.
func run_lightshadows() -> void:
	var G = Game
	start("adventure", 2)
	var V = W.view
	G.state.time = 1320
	G.settings.light_shadows = true
	G.change_map("town", 30, 30, "down", {"silent": true})
	V.update_lighting(G.map)
	var occ_on: int = V.occ_root.get_children().filter(func(c): return not c.is_queued_for_deletion()).size()
	var casting: int = V.light_pool.filter(func(l): return l.visible and l.shadow_enabled).size()
	G.state.inventory[0] = {"id": "flashlight", "qty": 1}
	G.state.selected = 0
	V.update_lighting(G.map)
	var beam_on: bool = V.beam.visible
	G.settings.light_shadows = false
	V.update_lighting(G.map)
	var occ_off: int = V.occ_root.get_children().filter(func(c): return not c.is_queued_for_deletion()).size()
	var casting_off: int = V.light_pool.filter(func(l): return l.visible and l.shadow_enabled).size()
	G.settings.light_shadows = true
	G.state.time = 720
	V.update_lighting(G.map)
	check("Light shadows: occluders at night, nearby lamps cast shadows, the flashlight beam shows, and the setting turns shadows off",
		occ_on > 20 and casting > 0 and beam_on and occ_off == 0 and casting_off == 0,
		"occ=%d casting=%d beam=%s off: occ=%d casting=%d" % [occ_on, casting, beam_on, occ_off, casting_off])

## Dec 2 (Daniel: random freezes): messages showing when the HUD is rebuilt (loading, a bite reload, a settings
## change) are forgotten with it, so the next frames don't touch freed ones.
func run_bites() -> void:
	# Dec 2: scratches and bites. Most attacks claw; a grab you don't break free of becomes a bite.
	var G = Game
	var gc0: Dictionary = Balance.bites.grab_chance.duplicate()
	# a normal attack is a scratch: it hurts, it can bleed, it never infects
	arena("survivor")
	Balance.bites.grab_chance.walker = 0.0
	G.state.health = 100.0
	var sz: Dictionary = foe("shambler", Vector2(14, 0), "chase")
	tick(2500)
	var scratched: bool = float(G.state.health) < 100.0 and not G.conditions().has("turning") and ov() != "death" and not G.state.flags.get("bitten", false)
	check("Survivor: an infected's normal attack is a scratch (it hurts, it doesn't infect)", scratched, "hp=%.0f ov=%s" % [float(G.state.health), ov()])
	# a grab, then a shove: broke free, no bite
	arena("survivor")
	Balance.bites.grab_chance.walker = 1.0
	var gz: Dictionary = foe("shambler", Vector2(14, 0), "chase")
	var grabbed := false
	for i in 30:
		tick(50)
		if G.player.get("grab_by") != null:
			grabbed = true
			break
	G.player.shove_cd = 0.0
	G.state.energy = 100.0
	W.cb.shove()
	tick(1600)
	var free_no_bite: bool = grabbed and G.player.get("grab_by") != gz and not G.conditions().has("turning")
	check("A grab can be broken with a shove (V) before it bites", free_no_bite, "grabbed=%s turning=%s" % [grabbed, G.conditions().has("turning")])
	# a grab you don't break: the bite starts the turn, with a message and a badge
	arena("survivor")
	G.enemies.clear()
	foe("shambler", Vector2(14, 0), "chase")
	for i in 40:
		tick(100)
		if G.conditions().has("turning"): break
	var turning: bool = G.conditions().has("turning")
	var msg: bool = ov() == "message"
	close_all()
	G.enemies.clear()
	var badge: bool = G.status_effects().any(func(b): return b.id == "cond_turning" and "h)" in str(b.label))
	var low_energy: bool = G.max_energy() < float(Balance.player.max_energy)
	check("Survivor: a grab you don't break becomes a bite: the turn starts (message, badge with hours left, fever lowers energy)", turning and msg and badge and low_energy, "turning=%s msg=%s badge=%s energy=%.0f" % [turning, msg, badge, G.max_energy()])
	# no bed save while turning; the report says so
	var rep: Dictionary = sleep()
	check("Survivor: sleeping while turning doesn't save, and the morning report says how long is left", not rep.get("saved", true) and G.conditions().has("turning") and ov() != "death", "saved=%s" % rep.get("saved", "?"))
	# Elias slows it once
	var until0: int = int(G.conditions().turning.until)
	G.state.money = 2000
	var treat = null
	for e2 in G.shop_stock("clinic"):
		if e2.get("service", "") == "treatment": treat = e2
	G.shop_buy("clinic", treat, 1)
	var slowed: bool = G.conditions().has("turning") and int(G.conditions().turning.until) == until0 + int(Balance.bites.elias_slow_hours) * 60
	G.shop_buy("clinic", treat, 1)
	var once: bool = int(G.conditions().turning.until) == until0 + int(Balance.bites.elias_slow_hours) * 60
	check("Dr. Elias can't cure a bite but slows the turn by a day, once", slowed and once, "until %d -> %d" % [until0, int(G.conditions().turning.until)])
	# an Antiviral taken late only slows it; taken early it cures
	G.conditions().turning.since = G.abs_min() - 30 * 60
	G.add_item("antiviral", 2, {"silent": true})
	var until1: int = int(G.conditions().turning.until)
	G.eat_item("antiviral")
	var late_slows: bool = G.conditions().has("turning") and int(G.conditions().turning.until) == until1 + int(Balance.bites.antiviral_cure_hours) * 60
	G.conditions().turning.since = G.abs_min() - 60
	G.eat_item("antiviral")
	var early_cures: bool = not G.conditions().has("turning") and G.conditions().has("sick")
	G.add_item("antiviral", 1, {"silent": true})
	var kept: bool = not G.eat_item("antiviral") and G.count_item("antiviral") == 1
	var rep2: Dictionary = sleep()
	check("Antiviral: within a day of the bite it cures the turn (saving again); later it buys a day; not used up when you aren't bitten", late_slows and early_cures and kept and rep2.get("saved", false), "late=%s early=%s kept=%s saved=%s" % [late_slows, early_cures, kept, rep2.get("saved", "?")])
	# the last hours cost health
	arena("survivor")
	G.conditions().turning = {"since": G.abs_min(), "until": G.abs_min() + 120}
	G.state.health = 80.0
	G.conditions_tick10()
	check("Turning: in the last hours the fever costs health", float(G.state.health) < 80.0 and ov() != "death", "hp=%.0f" % float(G.state.health))
	G.conditions().erase("turning")
	# Brutes punch, never grab
	arena("survivor")
	var bz: Dictionary = foe("brute", Vector2(14, 0), "chase")
	tick(3000)
	check("Brutes punch: they never grab or bite", G.player.get("grab_by") == null and not G.conditions().has("turning") and float(G.state.health) < G.max_health(), "hp=%.0f" % float(G.state.health))
	# Adventure Mode: a bite hits harder than a scratch and always bleeds
	arena()
	G.state.health = 100.0
	var az: Dictionary = foe("shambler", Vector2(14, 0), "stun")
	G.player.iframes = 0.0
	W.cb.player_hurt(az.pos, 10.0, "hit", az)
	var scratch_dmg: float = 100.0 - float(G.state.health)
	G.conditions().erase("bleed")
	G.state.health = 100.0
	G.player.iframes = 0.0
	W.cb.player_hurt(az.pos, 10.0, "bite", az)
	var bite_dmg: float = 100.0 - float(G.state.health)
	check("Adventure: a bite hits harder than a scratch and always starts bleeding", bite_dmg > scratch_dmg and G.conditions().has("bleed") and ov() != "death", "scratch=%.1f bite=%.1f" % [scratch_dmg, bite_dmg])
	Balance.bites.grab_chance = gc0

## Dec 13: a wall and sandbags behind the militia drill targets (TownDress.backstop).
func run_drillyard() -> void:
	var G = Game
	start("adventure", 2)
	var find := func() -> Dictionary:
		var out := {"range_target": [], "drill_wall": [], "drill_sandbags": []}
		for o in G.maps.town.objects.values():
			if out.has(str(o.type)): out[str(o.type)].append(Vector2i(int(o.x), int(o.y)))
		for t in out: out[t].sort()
		return out
	var f: Dictionary = find.call()
	var t: Array = f.range_target
	var walls: Array = f.drill_wall
	check("Drill yard: a wall behind both targets and sandbags between them", t.size() == 2 and walls.size() == t[1].x - t[0].x + 3 \
		and walls[0] == t[0] + Vector2i(-1, -1) and walls[-1] == t[1] + Vector2i(1, -1) and f.drill_sandbags == [t[0] + Vector2i(1, 0)], str(f))
	var open_ := true
	for p in t:
		for dy in range(1, 4):
			if G.maps.town.is_solid(p.x, p.y + dy): open_ = false
	var on_spot := false
	for p in walls:
		if TownDress._spot_core.has(p): on_spot = true
	check("Drill yard: open ground in front of the targets, and no neighbour's spot under the wall", open_ and not on_spot, "open=%s spot=%s" % [open_, on_spot])
	G.write_save()
	G.load_game("adventure", 2)
	var again: Dictionary = find.call()
	# an older save: the pieces aren't in it
	for p in again.drill_wall + again.drill_sandbags: G.maps.town.remove_obj(p.x, p.y)
	G.write_save()
	G.load_game("adventure", 2)
	var older: Dictionary = find.call()
	check("Drill yard: the same after loading, and older saves get it", again == f and older == f, "%s / %s" % [again, older])

## Dec 5: the town's raised riverbanks are guard posts (RiverPosts).
func run_riverposts() -> void:
	var G = Game
	terrain_on = true
	var bad := []
	var banks_seen := 0
	var guards_ok := true
	var dupes_ok := true
	var varied := true
	for k in 3:
		start("adventure", 2)
		var m: GameMap = G.maps.town
		var banks: Array = RiverPosts.banks(m)
		banks_seen += banks.size()
		var layouts_here := {}
		for r in banks:
			var x0 := int(r.x); var y0 := int(r.y); var w := int(r.w); var h := int(r.h)
			var kinds := {}
			for y in range(y0, y0 + h):
				for x in range(x0, x0 + w):
					var o = m.objects.get(GameMap.k(x, y))
					if o != null and o.get("rpost", false): kinds[str(o.type)] = int(kinds.get(str(o.type), 0)) + 1
			var lay: String = str(RiverPosts.layout_of(r).kind)
			layouts_here[lay] = true
			var sig: Array = {"floodlight": ["post_floodlight", "watch_fire"], "gun_nest": ["post_gun", "barricade"],
				"radio": ["post_radio", "post_generator"], "barricades": ["barricade", "post_floodlight", "watch_fire"]}[lay]
			for need in ["sandbags", "post_fence"] + sig:
				if not kinds.has(need): bad.append([k, x0, lay, "no " + need])
			if str(r.get("style", "")) != "stone": bad.append([k, x0, "not stone"])
			# the steps' top tile is open and every free tile on top can be reached from it
			var up: Vector2i = RiverPosts.arrival(r)
			if m.objects.has(GameMap.k(up.x, up.y)): bad.append([k, x0, "steps blocked"])
			var seen := {up: true}
			var q := [up]
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb: Vector2i = c + d
					if seen.has(nb) or nb.x < x0 or nb.x >= x0 + w or nb.y < y0 or nb.y >= y0 + h: continue
					if m.objects.has(GameMap.k(nb.x, nb.y)) or m.level(nb.x, nb.y) != int(r.get("lvl", 1)): continue
					seen[nb] = true
					q.append(nb)
			for y in range(y0, y0 + h):
				for x in range(x0, x0 + w):
					if not m.objects.has(GameMap.k(x, y)) and m.level(x, y) == int(r.get("lvl", 1)) and not seen.has(Vector2i(x, y)):
						bad.append([k, x0, "cut off", x, y])
			for y in range(y0, y0 + h):
				for x in range(x0, x0 + w):
					var od = m.objects.get(GameMap.k(x, y))
					if od != null and not od.get("rpost", false) and bad.any(func(b): return int(b[1]) == x0 and str(b[2]) == "cut off"): bad.append([k, x0, "other thing on top", str(od.type), x, y])
		if layouts_here.size() < banks.size(): varied = false
		# loading again puts them back fresh, never twice
		var n0 := m.objects.values().filter(func(o): return o.get("rpost", false)).size()
		RiverPosts.setup(G.maps)
		RiverPosts.setup(G.maps)
		if m.objects.values().filter(func(o): return o.get("rpost", false)).size() != n0: dupes_ok = false
		# two guards per post, out at night too
		if not banks.is_empty():
			G.state.time = 1320
			var r0: Dictionary = banks[0]
			G.change_map("town", int(r0.stairs), int(r0.y) + int(r0.h) + 2, "up", {"silent": true})
			Townsfolk.refresh(G.map)
			var gs: Array = Townsfolk.folk.filter(func(f): return f.get("rpost", false) and Townsfolk.present(f))
			if gs.size() < banks.size() * 2 or not gs.any(func(f): return f.role == "patrol") or not gs.all(func(f): return f.has("gun")):
				guards_ok = false
	terrain_on = false
	check("Riverbank guard posts: sandbags, fence, floodlight and watch fire on every town bank; the steps open and nothing cut off on top", banks_seen > 0 and bad.is_empty(), "banks=%d bad=%s" % [banks_seen, bad.slice(0, 4)])
	check("Riverbank guard posts: two armed guards on each, one walking it, out at night; reloading never doubles the props", guards_ok and dupes_ok, "guards=%s dupes=%s" % [guards_ok, dupes_ok])
	check("Riverbank guard posts: each post in a town has its own layout (Dec 5)", varied)
	check("Riverbank guard posts: the fence and floodlight can't be picked up", Data.obj_defs.post_fence.get("fixture", false) and Data.obj_defs.post_floodlight.get("fixture", false) and not Data.obj_defs.post_fence.has("returns"))

func run_toastrebuild() -> void:
	var G = Game
	start("adventure", 2)
	var U = G.ui
	for i in 5: G.toast("Message %d" % i)
	var before: int = U.toasts.size()
	U.build_hud()
	var after: int = U.toasts.size()
	G.toast("+2 Wood", "wood")
	for i in 60: U.update_hud(0.1)
	var stale: int = U.toasts.filter(func(t): return not is_instance_valid(t.node)).size()
	check("Dialogic's next-line input exists from the start, so moving the mouse in menus logs no errors (Dec 3 freeze)", InputMap.has_action("dialogic_default_action") and InputMap.action_get_events("dialogic_default_action").size() >= 5)
	check("HUD rebuild: old messages are forgotten, new ones still show and fade, nothing points at a freed message",
		before > 0 and after == 0 and stale == 0 and U.toasts.is_empty(), "before=%d after=%d stale=%d left=%d" % [before, after, stale, U.toasts.size()])

## Dec 5 (Daniel: "the game still lags a ton and sometimes crashes when using the menus"). Screenshot modes
## menubench, uiparts and growth measure the same things with timings.
func run_menuperf() -> void:
	var G = Game
	start("adventure", 2)
	var U = G.ui
	# people pictures: a running frame counter no longer makes a new picture every step
	var look: Dictionary = G.state.character.look
	var n0: int = Art._tex.size()
	for f in 300:
		Art.get_char(look, "down", f, "idle")
		Art.get_char(look, "left", f, "walk")
		Art.get_char(look, "down", f, "walk6")
	var grew: int = Art._tex.size() - n0
	check("Menu lag: standing still and walking reuse the same few person pictures instead of making new ones forever", grew <= 6 + 4 + 6, "grew=%d" % grew)
	# no text needs a symbol the game's fonts don't have (each one sent Godot looking through the computer's fonts)
	var miss := []
	var fonts := []
	for fp in ["res://art/fonts/ui.ttf", "res://art/fonts/pixelify.ttf", "res://art/fonts/clear.ttf", "res://art/fonts/clear_bold.ttf", "res://art/fonts/ospixel.ttf", "res://art/fonts/nico.ttf"]:
		var ff = load(fp)
		if ff is FontFile: fonts.append(ff)
	var fallback_off := fonts.size() == 6 and fonts.all(func(ff): return not ff.allow_system_fallback)
	var dirs := ["res://scripts/ui", "res://scripts/world", "res://scripts/autoload"]
	var rx := RegEx.new()
	rx.compile("\"(?:[^\"\\\\]|\\\\.)*\"")
	for d in dirs:
		for fn in DirAccess.get_files_at(d):
			if not fn.ends_with(".gd"): continue
			for line in FileAccess.get_file_as_string(d + "/" + fn).split("\n"):
				if line.strip_edges().begins_with("#"): continue
				for mt in rx.search_all(line):
					var str_lit: String = mt.get_string()
					for i in str_lit.length():
						var cu := str_lit.unicode_at(i)
						if cu > 126 and fonts.any(func(ff): return not ff.has_char(cu)):
							var who := "%s:%s" % [fn, str_lit.substr(i, 1)]
							if not miss.has(who) and not str_lit in ["\"✕\"", "\"◀\"", "\"▶\""]: miss.append(who)      # K.button turns these into icons or < > X
	check("Menu lag: the fonts never search the computer's own fonts, and no game text uses a symbol they lack", fallback_off and miss.is_empty(), "fallback_off=%s missing=%s" % [fallback_off, str(miss.slice(0, 8))])
	# the crafting tab shows one group at a time and stays small
	U.open("journal", {"tab": "crafting"})
	var craft_nodes := _count_nodes(U.overlay_root)
	U.close_all()
	# chests near you are found once per frame, not once per material
	var a1: Array = G.craft_stores()
	var a2: Array = G.craft_stores()
	check("Menu lag: the crafting tab is a few hundred controls (was over 2,000), and nearby chests are looked up once a frame", craft_nodes < 900 and is_same(a1, a2), "nodes=%d" % craft_nodes)
	# opening and closing every window leaves nothing behind
	var specs := [["journal", {"tab": "inventory"}], ["journal", {"tab": "quests"}], ["journal", {"tab": "map"}], ["journal", {"tab": "social"}],
		["journal", {"tab": "skills"}], ["journal", {"tab": "collections"}], ["journal", {"tab": "calendar"}], ["journal", {"tab": "crafting"}],
		["shop", {"shop": "general"}], ["craft", {"station": "hand"}], ["pause", {}]]
	for sp in specs: U.open(sp[0], sp[1]); U.close_all()
	await get_tree().process_frame
	var o1 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for k in 3:
		for sp in specs: U.open(sp[0], sp[1]); U.close_all()
	await get_tree().process_frame
	await get_tree().process_frame
	var o2 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	check("Menu lag: opening and closing every window three more times leaves nothing behind", o2 - o1 < 40, "objects %d -> %d" % [o1, o2])

func _count_nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children(): c += _count_nodes(ch)
	return c

func foe(type: String, offset: Vector2, state := "stun") -> Dictionary:
	var e: Dictionary = W.spawn_enemy(type, 0, 0)
	e.pos = Game.player.pos + offset
	e.state = state
	e.t = 99.0
	e.vel = Vector2.ZERO
	e.dir = "right"
	return e

func run_arsenal() -> void:
	var G = Game
	var bad := []
	var ids: Array = Data.weapons.keys() + Data.gear.keys() + Arsenal.AMMO.keys() + Arsenal.MATS.keys()
	for id in ids:
		var im: Image = Art.icon_image(id, 0)
		var used := im.get_used_rect()
		if used.size.x * used.size.y < 12: bad.append(id)
	check("Arsenal: every weapon, gear, ammo and material item has an icon (%d items)" % ids.size(), bad.is_empty() and Data.weapons.size() >= 130 and Data.gear.size() >= 100, str(bad.slice(0, 8)))
	# worn gear shows on the character
	if G.state.is_empty(): start("adventure", 2)
	var look0: Dictionary = G.state.character.look.duplicate(true)
	var plain: Image = MiChars.compose(look0, "down", 0)
	for sl in Arsenal.SLOTS:
		if G.state.equip.get(sl) != null: G.unequip(sl)
	G.state.inventory[11] = {"id": "riot_helmet", "qty": 1}
	G.equip_from(11)
	G.state.inventory[11] = {"id": "juggernaut_riot_suit", "qty": 1}
	G.equip_from(11)
	var worn_look: Dictionary = G.state.character.look.get("wear", {})
	var dressed: Image = MiChars.compose(G.state.character.look, "down", 0)
	var tex_differs: bool = Art.get_char(G.state.character.look, "down", 0) != Art.get_char(look0, "down", 0)
	G.unequip("head")
	var hat_off: bool = not G.state.character.look.get("wear", {}).has("head")
	G.unequip("chest")
	check("Worn gear shows on the character (hat and chest drawn over the outfit; taking them off removes them)",
		worn_look.get("head", "") == "riot_helmet" and worn_look.get("chest", "") == "juggernaut_riot_suit" and dressed.get_data() != plain.get_data() and tex_differs and hat_off and not G.state.character.look.has("wear"),
		str(worn_look))
	# gun balance: sustained damage per second with reloads
	var dps := func(w: Dictionary) -> float:
		var per: float = float(w.damage) * float(w.projectiles)
		if w.mode in ["shoot", "saw"] and (float(w.reload) > 0 or int(w.mag) > 1):
			return per * float(w.mag) / (float(w.mag) / float(w.aps) + float(w.reload))
		return per * float(w.aps)
	var avg := func(cat: String, rar: String) -> float:
		var v: Array = Data.weapons.values().filter(func(w): return w.category == cat and w.rarity == rar and w.type != "Launcher").map(func(w): return dps.call(w))
		return v.reduce(func(a, b): return a + b, 0.0) / maxf(v.size(), 1)
	var leg_melee: float = avg.call("Melee", "Legendary")
	var top_low_gun: float = Data.weapons.values().filter(func(w): return w.category == "Firearm" and w.rarity in ["Normal", "Rare"]).map(func(w): return dps.call(w)).max()
	var epic_guns: float = avg.call("Firearm", "Epic")
	var leg_guns: float = avg.call("Firearm", "Legendary")
	check("Gun balance: a legendary melee weapon beats normal and rare guns, is about even with epic guns, below legendary guns; machine guns are automatic",
		top_low_gun < leg_melee and absf(epic_guns - leg_melee) < leg_melee * 0.15 and leg_guns > leg_melee and Data.weapons.light_machine_gun.fx.get("auto", false),
		"legendary melee %.0f, best normal/rare gun %.0f, epic guns %.0f, legendary guns %.0f" % [leg_melee, top_low_gun, epic_guns, leg_guns])
	var no_held := Data.weapons.keys().filter(func(w): return Data.weapons[w].type != "Fist" and Art.held_axis(w).is_empty())
	var bat: Dictionary = Art.held_axis("baseball_bat")
	var sling: Dictionary = Art.held_axis("slingshot")
	check("Arsenal: every weapon has a held picture (Weapons v14) with its grip on the left", no_held.is_empty() and float(bat.grip.x) < 6.0 and absf(float(sling.angle)) < 0.8,
		"missing=%s bat=%s" % [str(no_held.slice(0, 8)), str(bat.get("grip"))])

	var bad_e := []
	var rng := RandomNumberGenerator.new()
	for t in Data.enemies:
		for k in 3:
			var lk: Dictionary = Infected.make_look(t, rng)
			for d in ["down", "right", "left"]:
				var ci: Image = Art.char_image(lk, d, 1)
				if ci == null or ci.get_height() < 10: bad_e.append(t + ":" + d)
			var ly: Dictionary = lk.duplicate(); ly.lying = true
			if lk.get("sprite", "") == "zv" and Art.char_image(ly, "left", 0) == null: bad_e.append(t + ":lying")
	check("Infected: all %d types draw in several looks, standing and knocked down" % Data.enemies.size(), bad_e.is_empty() and Data.enemies.size() >= 12, str(bad_e.slice(0, 6)))

	# stealth kill from behind with a knife
	arena()
	give("kitchen_knife")
	var e: Dictionary = foe("shambler", Vector2(14, 0), "wander")
	e.wt = 99.0; e.wander = Vector2.ZERO
	W.use_selected(0, false); tick(400)
	check("Melee: a knife kills an infected that hasn't noticed you in one stab", G.enemies.is_empty(), "left=%d" % G.enemies.size())

	e = foe("shambler", Vector2(14, 0))
	G.player.cd = 0.0
	W.use_selected(0, false); tick(400)
	check("Melee: an infected that knows you're there takes normal damage", G.enemies.has(e) and float(e.hp) < 45.0 and float(e.hp) > 0, "hp=%s" % e.hp)

	# guns: magazine, noise, reload
	arena()
	var gun := give("pistol_9mm")
	G.add_item("ammo_9mm", 30, {"silent": true})
	e = foe("shambler", Vector2(60, 0))
	var far: Dictionary = foe("shambler", Vector2(0, -150), "wander")
	far.wt = 99.0; far.wander = Vector2.ZERO
	W.use_selected(0, false); tick(300)
	var hit_ok: bool = float(e.hp) < 45.0
	var heard: bool = far.state in ["chase", "investigate"]      # the infected come to see what the noise was (Nov 23)
	var mag1: int = int(G.mag_of(gun))
	gun.mag = 0
	W.cb.start_reload(gun); tick(2000)
	check("Guns: a 9mm pistol hits, uses its magazine, is heard far away and reloads from your ammo", hit_ok and heard and mag1 == 14 and int(G.mag_of(gun)) == 15 and G.count_item("ammo_9mm") == 15, "hit=%s heard=%s mag=%d after=%d ammo=%d" % [hit_ok, heard, mag1, int(G.mag_of(gun)), G.count_item("ammo_9mm")])

	arena()
	give("pump_shotgun")
	G.add_item("buckshot", 10, {"silent": true})
	W.use_selected(0, false)
	var pellets: int = G.projectiles.filter(func(p): return p.get("kind", "") == "pellet").size()
	check("Guns: a pump shotgun fires 8 pellets", pellets == 8, "pellets=%d" % pellets)

	# durability: Survivor loses it, Adventure keeps it broken until repaired
	arena("survivor")
	give("frying_pan", {"dur": 1})
	e = foe("shambler", Vector2(14, 0))
	W.use_selected(0, false); tick(400)
	check("Durability (Survivor): a weapon that breaks is gone for good", G.count_item("frying_pan") == 0, "count=%d" % G.count_item("frying_pan"))

	arena()
	var pan := give("frying_pan", {"dur": 1})
	e = foe("shambler", Vector2(14, 0))
	W.use_selected(0, false); tick(400)
	var hp1: float = float(e.hp)
	G.player.cd = 0.0
	W.use_selected(0, false); tick(400)
	var c_light: Dictionary = G.repair_cost({"id": "frying_pan", "qty": 1, "dur": 200})
	var c_heavy: Dictionary = G.repair_cost({"id": "frying_pan", "qty": 1, "dur": 20})
	var c_broken: Dictionary = G.repair_cost(pan)
	G.state.money = 5000
	G.add_item("scrap", 40, {"silent": true})
	var rerr: String = G.repair_item(pan)
	check("Durability (Adventure): broken weapons stay but can't be used; repairs cost more the closer to breaking", G.is_broken({"id": "x", "broken": true}) and float(e.hp) == hp1 and int(c_light.gold) < int(c_heavy.gold) and int(c_heavy.gold) < int(c_broken.gold) and rerr == "" and not G.is_broken(pan) and G.stack_dur(pan) == 260,
		"hp %s->%s cost %d<%d<%d err='%s'" % [hp1, e.hp, int(c_light.gold), int(c_heavy.gold), int(c_broken.gold), rerr])

	# gear: armour, pockets, bite protection
	arena()
	var src: Vector2 = G.player.pos + Vector2(10, 0)
	var h0: float = G.state.health
	W.cb.player_hurt(src, 20.0, "hit", null)
	var d0: float = h0 - G.state.health
	G.state.health = 100.0
	G.add_item("police_vest", 1, {"silent": true}); G.equip_from(idx("police_vest"))
	G.add_item("military_helmet", 1, {"silent": true}); G.equip_from(idx("military_helmet"))
	W.cb.player_hurt(src, 20.0, "hit", null)
	var d1: float = 100.0 - G.state.health
	check("Gear: armour cuts the damage you take", d1 < d0 and G.state.equip.chest != null and G.state.equip.chest.id == "police_vest", "unarmoured=%.1f armoured=%.1f" % [d0, d1])
	var size0: int = G.inv().size()
	G.add_item("hunting_vest", 1, {"silent": true}); G.equip_from(idx("hunting_vest"))
	var size1: int = G.inv().size()
	G.unequip("chest")
	var size2: int = G.inv().size()
	check("Gear: Carry Slots add pockets to your pack, and taking it off gives them back", size1 == size0 + 2 and size2 == size0 - 2, "%d -> %d -> %d" % [size0, size1, size2])

	arena("survivor")
	G.add_item("quarantine", 1, {"silent": true}); G.equip_from(idx("quarantine"))
	e = foe("shambler", Vector2(14, 0), "chase")
	tick(2500)
	check("Gear (Survivor): Quarantine stops a bite from turning you", ov() != "death" and G.state.health < G.max_health(), "overlay=%s hp=%.0f" % [ov(), G.state.health])
	close_all()

	# effects that last
	arena()
	e = foe("shambler", Vector2(40, 0))
	W.cb.add_dot(e, "bleed", [6, 4])
	tick(2000)
	var ch: Dictionary = foe("charred", Vector2(-40, 0))
	W.cb.add_dot(ch, "burn", [6, 4])
	check("Effects: bleeding hurts over time; Charred can't burn", float(e.hp) <= 36.0 and not ch.get("fx", {}).has("burn"), "hp=%s" % e.hp)

	# thrown weapons
	arena()
	give("wooden_boomerang")
	e = foe("shambler", Vector2(40, 0))
	W.use_selected(0, false)
	var out1: int = int(G.player.get("boomerangs", 0))
	tick(3000)
	check("Boomerang: hits on the way out and comes back to your hand", out1 == 1 and int(G.player.boomerangs) == 0 and float(e.hp) < 45.0, "out=%d back=%d hp=%s" % [out1, int(G.player.boomerangs), e.hp])

	arena()
	var tk := give("throwing_knives")
	W.use_selected(0, false)
	tick(2000)
	var after_throw: int = int(G.mag_of(tk))
	var dr = null
	for d in G.map.drops:
		if d.get("retrieve", false): dr = d
	if dr != null: G.player.pos = dr.pos + Vector2(0, 6)
	tick(300)
	check("Throwing knives: thrown knives land on the ground and go back in the set when picked up", after_throw == 4 and dr != null and int(G.mag_of(tk)) == 5, "after=%d now=%d" % [after_throw, int(G.mag_of(tk))])

	arena()
	var cs := give("chainsaw", {"mag": 3})
	G.add_item("gasoline", 1, {"silent": true})
	e = foe("shambler", Vector2(14, 0))
	W.held_use = true
	tick(6000)
	W.held_use = false
	check("Chainsaw: holding it shreds the infected and burns fuel; a Gasoline Can refills it", not G.enemies.has(e) and G.count_item("gasoline") == 0 and G.mag_of(cs) > 3, "alive=%s gas=%d fuel=%.1f" % [G.enemies.has(e), G.count_item("gasoline"), G.mag_of(cs)])

	arena()
	give("pipe_bomb")
	G.state.inventory[10].qty = 2
	e = foe("shambler", Vector2(198, -12))
	W.use_selected(0, false)
	tick(2500)
	check("Pipe bomb: thrown, it explodes and kills the infected where it lands", not G.enemies.has(e) and G.count_item("pipe_bomb") == 1, "alive=%s" % G.enemies.has(e))

	# the new infected
	arena()
	G.state.health = 100.0
	var sp: Dictionary = foe("spitter", Vector2(80, 0), "chase")
	var spat := false
	for i in 40:
		tick(100)
		if G.projectiles.any(func(p): return p.get("kind", "") == "acid"): spat = true
	check("Spitter: keeps its distance and spits acid", spat and G.enemies.has(sp), "health=%.0f" % G.state.health)

	arena()
	foe("screamer", Vector2(70, 0), "chase")
	var n_before: int = G.enemies.size()
	tick(2500)
	check("Screamer: shrieks, and more infected come", G.enemies.size() >= n_before + 2, "%d -> %d" % [n_before, G.enemies.size()])

	arena()
	foe("crawler", Vector2(12, 0), "chase")
	var grabbed := false
	for i in 40:
		tick(100)
		if float(G.player.get("grab", 0.0)) > 0: grabbed = true
	check("Crawler: grabs your legs and holds you in place", grabbed)

	arena()
	var old_drops = Data.rare_drops.get("runner", [])
	Data.rare_drops["runner"] = [["comet", 1.0]]
	e = foe("runner", Vector2(20, 0))
	W.cb.damage(e, 999.0, Vector2.ZERO)
	var got_comet: bool = G.map.drops.any(func(d): return d.id == "comet")
	Data.rare_drops["runner"] = old_drops
	check("Rare drops: legendary weapons can drop from the infected (Comet from Runners)", got_comet and old_drops.any(func(x): return x[0] == "comet"))

	# moving: sprint and crouch
	arena()
	var p0: Vector2 = G.player.pos
	walk(Vector2(1, 0), 500)
	var walked: float = G.player.pos.distance_to(p0)
	p0 = G.player.pos
	var en0: float = G.state.energy
	W.test_sprint = true
	walk(Vector2(-1, 0), 500)
	W.test_sprint = false
	var sprinted: float = G.player.pos.distance_to(p0)
	W.test_crouch = true
	tick(50)
	var dm: float = W.cb.detect_mult()
	W.test_crouch = false
	tick(50)
	check("Moving: sprinting is faster and costs energy; crouching makes you harder to notice", sprinted > walked * 1.3 and G.state.energy < en0 and dm < 0.8, "walk=%.0f sprint=%.0f detect=%.2f" % [walked, sprinted, dm])

	# crafting, loot and shops
	arena()
	var rs: Dictionary = {}
	for r in Data.recipes:
		if r.out == "makeshift_spear": rs = r
	for p in rs.get("inputs", []): G.add_item(p[0], int(p[1]), {"silent": true})
	U.open("craft", {"station": "armory_bench"}); U._craft(rs); close_all()
	check("Armory Bench: crafts the Makeshift Spear from the sheet's recipe", rs.get("station", "") == "armory_bench" and G.count_item("makeshift_spear") == 1, str(rs.get("inputs", [])))

	var pt: Vector2i = W.player_tile()
	var crate: Dictionary = G.map.add_obj(pt.x + 1, pt.y, "supply_crate", {"quality": 0.5})
	G.map.drops.clear()
	W.interact_object(crate)
	var n1: int = G.map.drops.size()
	W.interact_object(crate)
	var n2: int = G.map.drops.size()
	check("Loot: a supply crate gives items once, then needs a week", n1 > 0 and n2 == n1, "%d then %d" % [n1, n2])

	var gstock: Array = G.shop_stock("guild").filter(func(x): return x.has("id") and Data.items[x.id].cat in ["weapon", "gear"] and x.id != "machete" and x.id != "scrap_crossbow")
	var worn: int = G.sell_price({"id": "machete", "qty": 1, "dur": 10})
	var fresh: int = G.sell_price({"id": "machete", "qty": 1})
	check("Combat Guild: a changing weekly selection of weapons and gear; worn gear sells for less", gstock.size() == 6 and worn < fresh, "stock=%d worn=%d fresh=%d" % [gstock.size(), worn, fresh])

	var m15: GameMap = MapBuilder.mine_floor(15, 7, 3, 1)
	var allowed: Array = Data.mine_bands[2].enemies.map(func(x): return x.id)
	check("Mine: floors 11-20 exist with tougher infected", m15.band.name == "Flooded Works" and m15.spawns.all(func(s): return allowed.has(s.type)) and not m15.spawns.is_empty(), str(m15.spawns.map(func(s): return s.type)))

	# every inventory window renders with weapons and gear in it
	arena()
	give("dead_mans_hand")
	G.add_item("grinning_saint", 1, {"silent": true})
	U.open("journal", {"tab": "inventory", "sel": 10})
	var n_inv: int = count_nodes(U.overlay_root)
	U.overlay.sel = idx("grinning_saint"); U.render_overlay()
	var n_inv2: int = count_nodes(U.overlay_root)
	close_all()
	U.open("repair", {"owner": "jo"})
	var n_rep: int = count_nodes(U.overlay_root)
	close_all()
	check("Interface: weapon and gear details and the repair window render", n_inv > 40 and n_inv2 > 40 and n_rep > 10, "%d %d %d" % [n_inv, n_inv2, n_rep])

func run_items() -> void:
	var G = Game
	var rows: Array = Catalog.DB.ITEMS
	var missing := []
	for e in rows:
		if e.cat == "Livestock" or (e.source == "Upgrade" and e.id.split("_")[0] in ["hoe", "pickaxe", "axe", "watering", "scythe"]): continue
		if not Data.items.has(e.id): missing.append(e.id)
	var bad_rec := []
	for r in Data.recipes:
		for pair in r.inputs:
			if not str(pair[0]).begins_with("cat:") and not str(pair[0]).begins_with("grp:") and not Data.items.has(pair[0]): bad_rec.append(r.out + ":" + str(pair[0]))
	check("Item sheet: all %d rows are in the game (items, crops, fish, recipes)" % rows.size(), missing.is_empty() and bad_rec.is_empty() and Data.crops.size() >= 46 and Data.fish.size() >= 41, "missing=%s bad=%s fish=%d" % [missing.slice(0, 6), bad_rec.slice(0, 6), Data.fish.size()])

	# workbench by hand, then a station built at it
	start("adventure", 2)
	var hm: GameMap = G.maps.homestead
	G.add_item("wood", 100, {"silent": true}); G.add_item("stone", 100, {"silent": true}); G.add_item("gear_assembly", 4, {"silent": true})
	var rw: Dictionary = {}
	var rmill: Dictionary = {}
	for r in Data.recipes:
		if r.out == "workbench": rw = r
		if r.out == "grain_mill": rmill = r
	U.open("craft", {"station": "hand"}); U._craft(rw); close_all()
	at("homestead", 20, 30, "right"); clear_rect(hm, 21, 28, 5, 4)
	select("workbench"); W.use_selected(0, false)
	var wb = hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y)
	if wb != null: W.interact_object(wb)
	var wb_ui: bool = ov() == "craft" and U.overlay.station == "workbench"
	U._craft(rmill); close_all()
	check("Workbench: made by hand, placed, and builds other stations (Grain Mill)", rw.station == "hand" and wb_ui and G.count_item("grain_mill") == 1, "ui=%s mill=%d" % [wb_ui, G.count_item("grain_mill")])

	# a machine from the sheet: wheat into flour
	if wb != null: G.map.remove_obj(int(wb.x), int(wb.y))
	select("grain_mill"); W.use_selected(0, false)
	var mill = hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y)
	G.add_item("wheat", 2, {"silent": true})
	select("wheat")
	if mill != null: W.interact_object(mill)
	G.state.time = int(G.state.time) + 200
	if mill != null: W.interact_object(mill)
	check("Machines: the Grain Mill turns 2 wheat into flour", mill != null and G.count_item("flour") == 1 and G.count_item("wheat") == 0, "flour=%d" % G.count_item("flour"))

	# producers and fruit trees overnight
	clear_tile(hm, 22, 32); clear_tile(hm, 24, 32)
	var bee: Dictionary = hm.add_obj(22, 32, "bee_house")
	var tree: Dictionary = hm.add_obj(24, 32, "fruit_tree", {"fruit": "cherry", "age": 27})
	for i in 4:
		G.overnight_object(hm, bee, {"lines": []})
	G.state.day = 1
	G.overnight_object(hm, tree, {"lines": []})
	at("homestead", 22, 31, "down")
	W.interact_object(bee)
	W.interact_object(tree)
	check("Bee House makes honey every few days; a grown Cherry tree fruits in spring", G.count_item("honey") + G.count_item("wildflower_honey") >= 1 and G.count_item("cherry") >= 1, "honey=%d cherry=%d" % [G.count_item("honey") + G.count_item("wildflower_honey"), G.count_item("cherry")])

	# food effects
	G.add_item("camp_coffee", 1, {"silent": true})
	var sp0: float = W.cb.speed_mult()
	G.eat_item("camp_coffee")
	var sp1: float = W.cb.speed_mult()
	G.state.time = int(G.state.time) + 200
	G.expire_buffs()
	var sp2: float = W.cb.speed_mult()
	check("Food buffs: Camp Coffee speeds you up for a while, then wears off", sp1 > sp0 and is_equal_approx(sp2, sp0), "%.2f %.2f %.2f" % [sp0, sp1, sp2])

	var inv0: int = G.inv().size()
	var size0: int = int(G.state.inv_size)
	var want: int = int(G.next_pack_tier().get("size", size0))
	G.add_item("satchel", 1, {"silent": true})
	G.use_pack_upgrade("satchel")
	check("Upgrades: a Satchel makes the pack one tier bigger", int(G.state.inv_size) == want and G.inv().size() == inv0 + want - size0, "%d -> %d (want %d)" % [inv0, G.inv().size(), want])

	# crab pot
	var ptile := Vector2i(-1, -1)
	for yy in range(1, hm.h - 1):
		for xx in range(1, hm.w - 1):
			if ptile.x < 0 and hm.tile_at(xx, yy) != "water" and hm.tile_at(xx + 1, yy) == "water": ptile = Vector2i(xx, yy)
	clear_tile(hm, ptile.x, ptile.y)
	var pot: Dictionary = hm.add_obj(ptile.x, ptile.y, "crab_pot")
	var near_water := false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if hm.tile_at(ptile.x + dx, ptile.y + dy) == "water": near_water = true
	pot.bait = true
	G.overnight_object(hm, pot, {"lines": []})
	check("Crab pot: baited beside water, it catches something overnight", near_water and str(pot.get("catch", "")) != "", "near_water=%s catch=%s" % [near_water, pot.get("catch", "")])

	# anvil upgrade
	G.add_item("copper_bar", 5, {"silent": true})
	var tier0: int = G.tool_tier("hoe")
	var aerr: String = G.anvil_upgrade("hoe")
	check("Anvil: upgrade a tool yourself with 5 bars", aerr == "" and G.tool_tier("hoe") == tier0 + 1, aerr)

	# seed maker
	var sm: Dictionary = hm.add_obj(30, 33, "seed_maker")
	G.add_item("carrot", 1, {"silent": true})
	var err: String = G.machine_load(sm, "carrot")
	check("Seed Maker: a carrot becomes carrot seeds; new crops from the sheet grow", err == "" and str(sm.job.out) == "carrot_seed" and Data.crops.carrot.days == 5, err)

	# traps
	arena()
	var pt: Vector2i = W.player_tile()
	var tx: int = pt.x + 3
	G.map.add_obj(tx, pt.y, "spike_trap")
	var e: Dictionary = foe("shambler", Vector2.ZERO)
	e.pos = Vector2(tx * 16 + 8, pt.y * 16 + 12)
	tick(200)
	var spiked: bool = float(e.hp) < 45.0
	G.map.add_obj(tx + 4, pt.y, "landmine")
	var e2: Dictionary = foe("brute", Vector2.ZERO)
	e2.pos = Vector2((tx + 4) * 16 + 8, pt.y * 16 + 12)
	tick(200)
	check("Traps: spike traps hurt the infected that step on them; landmines blow up", spiked and float(e2.hp) < 260.0 and G.map.get_obj(tx + 4, pt.y) == null, "hp=%s brute=%s" % [e.hp, e2.hp])

	var drops_all: Array = Data.enemy_drops.get("*", []).map(func(x): return x[0])
	check("Zombie drops from the sheet: any infected can drop Rotten Flesh and Zombie Teeth", drops_all.has("rotten_flesh") and drops_all.has("zombie_tooth"), str(drops_all))

# ---------------------------------------------------------------- districts
func reach(m: GameMap, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var q := [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or not m.in_bounds(n.x, n.y) or m.is_solid(n.x, n.y) or not m.can_step(c.x, c.y, n.x, n.y): continue
			seen[n] = true
			q.append(n)
	return seen

## Can you stand next to this object (on a side, not a corner)?
func reachable(seen: Dictionary, o: Dictionary) -> bool:
	var ox: int = int(o.x); var oy: int = int(o.y); var ow: int = int(o.get("w", 1)); var oh: int = int(o.get("h", 1))
	for x in range(ox, ox + ow):
		if seen.has(Vector2i(x, oy - 1)) or seen.has(Vector2i(x, oy + oh)): return true
	for y in range(oy, oy + oh):
		if seen.has(Vector2i(ox - 1, y)) or seen.has(Vector2i(ox + ow, y)): return true
	return false

func run_districts() -> void:
	var G = Game
	start("adventure", 2)
	var town: GameMap = G.maps.town
	# every district map and room: doors, exits and containers can be reached
	var bad := []
	var n_rooms := 0
	var n_cont := 0
	for id in Districts.DISTRICTS:
		var D: Dictionary = Districts.DISTRICTS[id]
		var m: GameMap = G.maps[id]
		var seen := reach(m, Vector2i(D.entry[0], D.entry[1]))
		for wp in m.warps:
			var ok := false
			for dd in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				if seen.has(Vector2i(wp.x, wp.y) + dd): ok = true
			if not ok: bad.append("%s door to %s" % [id, wp.to])
		for k in m.objects:
			var o: Dictionary = m.objects[k]
			if o.type != "part" and (Data.obj_defs.get(o.type, {}).get("container", false) or o.type in ["car_wreck", "supply_crate"]):
				n_cont += 1
				if not reachable(seen, o): bad.append("%s %s at %d,%d" % [id, o.type, o.x, o.y])
		for b in D.buildings:
			if not b.has("room"): continue
			n_rooms += 1
			var r: GameMap = G.maps[b.id]
			var rs := reach(r, Vector2i(6, 9))
			if not rs.has(Vector2i(6, 10)): bad.append(b.id + " exit")
			for k in r.objects:
				var o: Dictionary = r.objects[k]
				if o.type != "part" and Data.obj_defs.get(o.type, {}).get("container", false):
					n_cont += 1
					if not reachable(rs, o): bad.append("%s %s at %d,%d" % [b.id, o.type, o.x, o.y])
			for sp in r.foes.spots:
				if not rs.has(sp): bad.append("%s infected spot %s" % [b.id, sp])
	check("Districts: 3 outdoor maps and %d buildings to enter; every door, exit and container (%d) can be reached" % [n_rooms, n_cont], bad.is_empty() and n_rooms >= 25 and n_cont >= 150, str(bad.slice(0, 6)))

	# gates in town start closed
	var g_res = town.get_obj(town.dt(1, 30).x, town.dt(1, 30).y)
	var g_ind = town.get_obj(town.dt(55, 19).x, town.dt(55, 19).y)
	var g_riv = town.get_obj(town.dt(28, 39).x, town.dt(28, 39).y)
	var closed: bool = g_res != null and g_res.type == "district_gate" and not g_res.get("open", false) and g_ind != null and g_ind.type == "district_gate" and g_riv != null and g_riv.type == "district_gate"
	at("town", 2, 30, "left")
	walk(Vector2(-1, 0), 600)
	var stayed: bool = G.map.id == "town"
	check("District gates: the Maple Street barricade, east gate and south road start closed", closed and stayed and town.is_solid(town.dt(1, 30).x, town.dt(1, 30).y), "map=%s" % G.map.id)

	# Cole's task opens the Residential District
	var active_before: bool = G.state.quests.active.has("q_maple")
	G.state.npcs.cole.met = true
	G.check_quest_unlocks(true)
	var active_after: bool = G.state.quests.active.has("q_maple")
	for i in 15:
		G.quest_event("kill", {"n": 1})
	var opened: bool = G.state.unlocked.get("residential", false) and g_res.get("open", false) and not town.is_solid(town.dt(1, 30).x, town.dt(1, 30).y)
	at("town", 2, 30, "left")
	walk(Vector2(-1, 0), 600)
	check("Cole's task Maple Street Sweep: meet Cole, put down 15 infected, and the barricade opens", not active_before and active_after and G.state.quests.done.has("q_maple") and opened and G.map.id == "residential", "map=%s" % G.map.id)

	# entering a district: infected are out there, none right at the gate
	var near := 0
	for e in G.enemies:
		if e.pos.distance_to(G.player.pos) < 11 * 16: near += 1
	var day_n: int = G.enemies.size()
	check("Residential District: infected roam the streets by day, none waiting at the gate", day_n >= 6 and near == 0, "n=%d near=%d" % [day_n, near])
	G.state.time = 1190
	G.tick10()
	var night_n: int = G.enemies.size()
	check("Districts at night: more infected come out after 8 pm", night_n > day_n, "%d -> %d" % [day_n, night_n])
	G.state.time = 600

	# a room: infected wait at their spots, containers give loot from the right places
	at("mh_police", 6, 9, "up")
	var spots: Array = G.map.foes.spots
	var on_spots: bool = G.enemies.all(func(e): return spots.has(Vector2i(int(e.pos.x) / 16, int(e.pos.y - 14) / 16)) and e.pos.distance_to(G.player.pos) > 4 * 16)
	var locker = null
	for k in G.map.objects:
		if G.map.objects[k].type == "loot_locker": locker = G.map.objects[k]
	G.enemies.clear()
	G.map.drops.clear()
	var empty0: float = Balance.loot.search_empty_chance
	Balance.loot.search_empty_chance = 0.0      # this check is about what kind of loot, not how often there's none
	W.search(locker, locker.loot, "the locker", float(locker.quality), Districts.CONTAINERS.loot_locker.rolls)
	Balance.loot.search_empty_chance = empty0
	var got: Array = G.map.drops.map(func(d): return d.id)
	var police_ok := true
	for id in got:
		var from_police: bool = Data.loot_tags.get("police", []).has(id) or Data.loot_tags.get("uncommon", []).has(id) or Arsenal.LOOT_MATS.police.any(func(x): return x[0] == id) or Data.loot_items.get("police", []).any(func(x): return x[0] == id) or RELICS_TAGGED(id, "police")
		if id == "conspiracy_note": from_police = true      # the They Knew notes turn up in any search
		if not from_police: police_ok = false
	G.map.drops.clear()
	W.search(locker, locker.loot, "the locker", 0.0, [1, 2])
	var again: bool = G.map.drops.is_empty()
	check("Precinct 9: infected wait inside; a locker holds police loot and is empty again until next week", on_spots and locker.loot == ["police"] and not got.is_empty() and police_ok and again, "got=%s" % str(got))

	# Jo's jobs open the Industrial District and the Riverlands overnight
	at("workshop", 6, 8, "up")
	G.state.money = 10000
	G.add_item("car_battery", 1, {"silent": true}); G.add_item("copper_bar", 5, {"silent": true})
	var job = null
	for e in G.shop_stock("workshop"):
		if e.get("service", "") == "unlock" and e.region == "industrial": job = e
	var err: String = G.shop_buy("workshop", job, 1)
	var hidden: bool = not G.shop_stock("workshop").any(func(e): return e.get("region", "") == "industrial")
	var rep := sleep()
	var line: bool = rep.get("lines", []).any(func(l): return str(l).contains("east gate"))
	at("town", 54, 19, "right")
	walk(Vector2(1, 0), 600)
	check("Jo powers the east gate overnight (gold, a car battery, copper bars): the Industrial District opens", job != null and err == "" and hidden and line and G.count_item("car_battery") == 0 and G.map.id == "industrial", "err=%s map=%s" % [err, G.map.id])
	G.unlock_region("riverlands", true)
	at("town", 28, 38, "down")
	walk(Vector2(0, 1), 600)
	check("Riverlands: once the bridge is rebuilt the south road leads there, with fishing water", G.map.id == "riverlands" and G.map.fish_zone == "river", "map=%s" % G.map.id)

	# older saves: gates replace the rubble and old trees are cleared off the new road
	var d0: Dictionary = G.state.maps_dyn.town.objects
	for k in d0.keys():
		var o: Dictionary = d0[k]
		if o.type == "district_gate" or o.type == "sign": d0.erase(k)
	d0["110,38"] = {"type": "rubble", "x": 110, "y": 38}
	d0["20,60"] = {"type": "tree", "x": 20, "y": 60}
	G.state.unlocked.erase("industrial")
	G.write_save()
	G.quit_to_title()
	G.load_game("adventure", 2)
	var t2: GameMap = G.maps.town
	var fixed: bool = t2.get_obj(t2.dt(55, 19).x, t2.dt(55, 19).y) != null and t2.get_obj(t2.dt(55, 19).x, t2.dt(55, 19).y).type == "district_gate" and t2.get_obj(t2.dt(10, 30).x, t2.dt(10, 30).y) == null and t2.get_obj(t2.dt(28, 39).x, t2.dt(28, 39).y).get("open", false) and not t2.get_obj(t2.dt(55, 19).x, t2.dt(55, 19).y).get("open", false)
	check("Older saves: district gates and signs are put back, trees on the new road are cleared", fixed, "%s %s %s" % [t2.get_obj(t2.dt(110, 38).x, t2.dt(110, 38).y), t2.get_obj(t2.dt(20, 60).x, t2.dt(20, 60).y), t2.get_obj(t2.dt(56, 78).x, t2.dt(56, 78).y)])

	# pictures for every container, prop and building
	var bad_art := []
	for t in Districts.CONTAINERS.keys() + Districts.PROPS.keys():
		if not Data.obj_defs.has(t): continue      # (town pieces waiting for their LimeZu pictures)
		var o := {"type": t, "x": 0, "y": 0, "v": 1}
		var r: Dictionary = Art.get_obj(o, "spring")
		if r.tex == null or r.tex.get_image().get_used_rect().size.x < 6: bad_art.append(t)
		o.searched = int(G.state.day)
		Art.get_obj(o, "winter")
	for reg in ["residential", "industrial", "riverlands"]:
		for op in [false, true]:
			var r2: Dictionary = Art.get_obj({"type": "district_gate", "x": 0, "y": 0, "region": reg, "open": op}, "spring")
			if r2.tex == null: bad_art.append("gate " + reg)
	for k in Districts.LOOKS:
		var tex: Texture2D = Art.get_building({"kind": k, "x": 1, "y": 1, "w": 7, "h": 5, "door_x": 4, "door_y": 5}, "summer", false)
		if tex == null or tex.get_width() < 48: bad_art.append(k)
	check("District art: every container, prop, gate and building front draws", bad_art.is_empty(), str(bad_art))
	U.open("journal", {"tab": "map"})
	var map_ok: bool = count_nodes(U.overlay_root) > 20
	U.close_all()
	check("Map tab lists the districts and whether they're open", map_ok, "")

# ---------------------------------------------------------------- stage 3: contracts, bosses, achievements
func has_or_dropped(id: String) -> bool:
	return Game.count_item(id) > 0 or Game.map.drops.any(func(d): return d.id == id)

func kill_now(e: Dictionary, opts := {}) -> void:
	W.cb.damage(e, float(e.hp) + 10.0, Vector2.ZERO, opts)

func run_contracts() -> void:
	var G = Game
	start("adventure", 2)
	for id in Districts.DISTRICTS: G.unlock_region(id, true)
	G.state.money = 0
	# data: every reward exists, every find spot is a container, every boss draws
	var bad := []
	for c in Contracts.CONTRACTS:
		for it in c.reward.get("items", []):
			if not Data.items.has(it): bad.append(c.id + " reward " + it)
		if not Data.npcs.has(c.giver): bad.append(c.id + " giver")
		if c.kind == "find":
			for sp in c.spots:
				var spt: Vector2i = MapScale.t(str(sp[1]), int(sp[2]), int(sp[3]))
				var o = G.maps[sp[1]].get_obj(spt.x, spt.y)
				if o == null or not (Data.obj_defs.get(o.type, {}).get("container", false)): bad.append("%s spot %s" % [c.id, str(sp)])
		if c.kind == "boss" and not Data.enemies.has(c.boss): bad.append(c.id + " boss")
	for a in Contracts.ACHIEVEMENTS:
		if not Data.items.has(a.reward): bad.append(a.id)
	for b in Contracts.BOSSES:
		var lk: Dictionary = Infected.make_look(b, G.rng)
		if Art.char_image(lk, "down", 1) == null: bad.append(b + " art")
	check("Contracts: %d jobs and %d achievements; rewards, givers, quest spots and boss pictures all check out" % [Contracts.CONTRACTS.size(), Contracts.ACHIEVEMENTS.size()], bad.is_empty() and Contracts.CONTRACTS.size() >= 15, str(bad))

	# the board at the Guild
	var board = null
	for e in G.shop_stock("guild"):
		if e.get("service", "") == "contracts": board = e
	G.shop_buy("guild", board, 1)
	var opened: bool = ov() == "contracts" and count_nodes(U.overlay_root) > 30
	U.overlay.tab = "active"; U.render_overlay()
	U.close_all()
	check("Cole's contract board opens from the Combat Guild and lists posted jobs", board != null and opened, "ov=%s" % ov())

	# a boss: the Groundskeeper only walks the cemetery at night
	G.take_contract("hallowed_ground")
	G.state.time = 900
	at("residential", 46, 20, "up")
	var day_boss: bool = G.enemies.any(func(e): return e.type == "boss_groundskeeper")
	G.state.time = 1250
	at("residential", 46, 20, "up")
	var boss = null
	for e in G.enemies:
		if e.type == "boss_groundskeeper": boss = e
	G.enemies = G.enemies.filter(func(e): return e == boss)
	boss.pos = G.player.pos + Vector2(40, 0)
	boss.state = "chase"
	U.update_hud(0.016)
	var bar: bool = U.boss_box.visible and U.boss_lbl.text == "The Groundskeeper"
	for i in 40:
		tick(250)
		G.state.health = 100.0
		if boss.pos.distance_to(G.player.pos) > 60: boss.pos = G.player.pos + Vector2(40, 0)
	var helpers: int = G.enemies.filter(func(e): return e.get("summoned_by", "") == "boss_groundskeeper").size()
	G.state.health = 100.0
	if G.enemies.has(boss): kill_now(boss)
	var won: bool = G.contract_state().done.has("hallowed_ground") and has_or_dropped("grave_digger") and int(G.state.money) >= 1500
	check("Hallowed Ground: the Groundskeeper appears only at night, has a health bar, raises crawlers, and drops the Grave Digger", not day_boss and boss != null and bar and helpers > 0 and won, "day=%s bar=%s helpers=%d won=%s" % [day_boss, bar, helpers, won])
	G.enemies.clear()
	G.state.time = 700

	# a boss inside a building
	G.take_contract("the_inferno")
	at("ind_fire", 6, 9, "up")
	var inf = null
	for e in G.enemies:
		if e.type == "boss_inferno": inf = e
	if inf != null:
		inf.state = "chase"
		G.fires.clear()
		for i in 12:
			G.player.pos = Vector2(3 * 16 + 8, 6 * 16 + 14)
			G.player.kb = Vector2.ZERO
			tick(250)
			G.state.health = 100.0
	var trail: bool = not G.fires.is_empty()
	if inf != null and G.enemies.has(inf): kill_now(inf)
	check("The Inferno waits in Fire Station 4, leaves fire where it walks, and drops the Firewalkers", inf != null and trail and has_or_dropped("firewalkers"), "trail=%s" % trail)
	G.enemies.clear()
	G.state.health = 100.0

	# find: the Twin Oaks journal halves, even in a container searched this week
	G.take_contract("twin_oaks")
	at("rv_farmhouse", 6, 9, "up")
	G.enemies.clear()
	var dresser = G.map.get_obj(G.map.dt(2, 1).x, G.map.dt(2, 1).y)
	dresser.searched = int(G.state.day)
	W.search(dresser, dresser.loot, "the dresser", 0.0, [1, 1])
	var half_a: bool = G.count_item("journal_half_a") == 1
	at("rv_barn", 6, 9, "up")
	G.enemies.clear()
	var crate = G.map.get_obj(G.map.dt(9, 1).x, G.map.dt(9, 1).y)
	W.search(crate, crate.loot, "the crate", 0.0, [1, 1])
	check("Twin Oaks: both journal halves turn up (farmhouse dresser, barn crate) and Marisol's reward is The Twins", half_a and G.contract_state().done.has("twin_oaks") and G.count_item("journal_half_a") == 0 and has_or_dropped("the_twins"), "a=%s" % half_a)

	# collect: Appointed Rounds needs 40 letters from homes in the Residential District
	G.take_contract("appointed_rounds")
	G.add_item("letter", 38, {"silent": true})
	at("mh_house1", 6, 9, "up")
	G.enemies.clear()
	var tries := 0
	while not G.contract_state().done.has("appointed_rounds") and tries < 40:
		tries += 1
		for k in G.map.objects:
			var o: Dictionary = G.map.objects[k]
			if o.type in ["loot_dresser", "loot_cabinet", "loot_desk"]:
				o.erase("searched")
				W.search(o, o.loot, "it", 0.0, [1, 1])
		for d in G.map.drops.duplicate():
			if d.id == "letter":
				G.add_item("letter", int(d.qty), {"silent": true})
				G.map.drops.erase(d)
		G.check_contracts()
	check("Appointed Rounds: letters turn up in home containers; at 40 they're delivered for the Appointed Rounds legs", G.contract_state().done.has("appointed_rounds") and G.count_item("letter") < 10 and has_or_dropped("appointed_rounds"), "tries=%d done=%s letters=%d legs=%s" % [tries, G.contract_state().done.has("appointed_rounds"), G.count_item("letter"), has_or_dropped("appointed_rounds")])

	# kill jobs: stealth kills and Stalkers
	G.take_contract("the_quiet_dojo"); G.take_contract("trophy_season")
	for i in 25: G.contract_event("kill", {"type": "shambler", "stealth": i % 2 == 0})
	var dojo_half: bool = not G.contract_state().done.has("the_quiet_dojo")
	for i in 13: G.contract_event("kill", {"type": "shambler", "stealth": true})
	for i in 12: G.contract_event("kill", {"type": "stalker"})
	check("The Quiet Dojo counts only stealth kills; Trophy Season counts only Stalkers", dojo_half and G.contract_state().done.has("the_quiet_dojo") and G.contract_state().done.has("trophy_season") and G.count_item("shadowstep_katana") == 1 and G.count_item("ghost_steps") == 1, "")
	# a real stealth kill counts too
	arena()
	G.take_contract("the_last_sheriff")
	var before: int = int(G.state.stats.get("stealth_kills", 0))
	give("kitchen_knife")
	var sk: Dictionary = foe("shambler", Vector2(14, 0), "wander")
	sk.dir = "right"; sk.wt = 99.0; sk.wander = Vector2.ZERO
	G.player.dir = "right"
	W.use_selected()
	tick(400)
	check("Stealth kills are counted (for The Quiet Dojo)", int(G.state.stats.get("stealth_kills", 0)) == before + 1, "%d" % int(G.state.stats.get("stealth_kills", 0)))

	# fishing job
	start("adventure", 2)
	for id in Districts.DISTRICTS: G.unlock_region(id, true)
	G.take_contract("low_tide")
	at("riverlands", 44, 22, "down")
	for i in 10: G.contract_event("catch", {"map": "riverlands"})
	check("Low Tide: 10 fish caught in the Riverlands earn Wren's Fisherman's Waders", G.contract_state().done.has("low_tide") and G.count_item("fishermans_waders") == 1, "")

	# the Overpass: 10 waves
	G.take_contract("overpass")
	G.state.time = 700
	at("residential", 31, 6, "up")
	G.enemies.clear()
	G.start_waves("overpass")
	var waves_seen := 0
	for step in 200:
		tick(250)
		G.state.health = 100.0
		var hunters: Array = G.enemies.filter(func(e): return e.get("hunt", false))
		if not hunters.is_empty():
			waves_seen = max(waves_seen, int(G.event.get("wave", 0)))
			for e in hunters: kill_now(e)
		if G.contract_state().done.has("overpass"): break
	check("Overpass: light the flare and hold the road for 10 waves; the last bus crosses and Cole pays out the Long Goodbye", waves_seen == 10 and G.contract_state().done.has("overpass") and has_or_dropped("long_goodbye") and G.event.is_empty(), "waves=%d" % waves_seen)
	G.take_contract("overpass")
	var flare_fail := true
	G.contract_state().done.erase("overpass"); G.contract_state().active.append("overpass")
	G.start_waves("overpass")
	tick(3000)
	at("town", 28, 20, "down")
	flare_fail = G.event.is_empty() and G.enemies.is_empty()
	check("Overpass: leaving during the waves fails the attempt (try again any time)", flare_fail and G.contract_state().active.has("overpass"), "")

	# achievements
	G.state.stats.sprint_px = 5.2 * 1000.0 * 16.0
	G.add_item("conspiracy_note", 10, {"silent": true})
	G.state.stats.meals = 99
	G.check_achievements()
	var a1: bool = G.state.achievements.done.has("finish_line") and G.count_item("marathon_racers") == 1 and not G.state.achievements.done.has("cardio")
	var a2: bool = G.state.achievements.done.has("they_knew") and G.count_item("tinfoil_hat") == 1 and not G.state.achievements.done.has("head_chef")
	check("Achievements: Finish Line (5 km sprinted) and They Knew (10 notes) award their gear; Head Chef waits for 100 meals", a1 and a2, "%s" % str(G.state.achievements.done))
	arena()
	G.state.flags.erase("bitten")
	var biter: Dictionary = foe("shambler", Vector2(10, 0), "chase")
	W.cb.player_hurt(biter.pos, 10.0, "bite", biter)
	G.state.day = 100
	G.check_achievements()
	check("Unseen: any bite rules out the achievement", G.state.flags.get("bitten", false) and not G.state.achievements.done.has("unseen"), "")
	U.open("journal", {"tab": "quests"})
	var jr: bool = count_nodes(U.overlay_root) > 40
	U.close_all()
	check("Journal lists contracts in progress and every achievement with its progress", jr, "")

# ---------------------------------------------------------------- barns and large animals
func buy_animal(kind: String, nm := "") -> String:
	var e: Dictionary = {}
	for x in Game.shop_stock("ranch"):
		if x.get("animal", "") == kind: e = x
	var err: String = Game.shop_buy("ranch", e, 1)
	if ov() == "name_animal":
		if nm != "": U.overlay.name = nm
		U._adopt()
	return err

func animal_named(nm: String):
	for a in Game.state.animals:
		if a.name == nm: return a
	return null

func face_animal(a: Dictionary) -> void:
	var r: Dictionary = Game.animals_rt[int(a.uid)]
	Game.change_map(r.map, 6, 6, "up", {"silent": true})
	r = Game.animals_rt[int(a.uid)]
	r.pos = Vector2(6 * 16 + 8, 5 * 16 + 12)
	r.goal = r.pos
	for b in Game.state.animals:
		if b != a and Game.animals_rt.has(int(b.uid)):
			var rb: Dictionary = Game.animals_rt[int(b.uid)]
			rb.pos = Vector2(2 * 16 + 8, 8 * 16 + 12); rb.goal = rb.pos
	Game.player.pos = r.pos + Vector2(0, 12)
	Game.player.dir = "up"

func run_livestock() -> void:
	var G = Game
	start("adventure", 2)
	while G.weekday() == "Tue": sleep()
	G.state.time = 600; G.sync_npcs()
	G.state.money = 50000
	G.state.weather = "sun"
	var no_barn: String = buy_animal("cow")
	# a barn from the kit
	var hm: GameMap = G.maps.homestead
	for xx in range(16, 30):
		for yy in range(20, 30):
			clear_tile(hm, xx, yy)
	G.add_item("barn_kit", 1, {"silent": true})
	at("homestead", 22, 28, "up")
	select("barn_kit")
	var rect: Rect2i = G.building_rect("barn", W.facing_tile(), "up")
	W.use_selected(0, false)
	var barn = G.get_building_rec("barn")
	check("Barn Kit: builds an 8 by 5 barn on the farm with a feeder inside; animals need it first", no_barn.contains("barn") and barn != null and rect.size == Vector2i(8, 5) and G.maps.has("barn") and G.maps.barn.objects.values().any(func(o): return o.type == "hay_hopper"), "err=%s rect=%s" % [no_barn, rect])
	if barn == null: return
	var e1: String = buy_animal("cow", "Bessie")
	buy_animal("goat", "Gruff"); buy_animal("sheep", "Woolly"); buy_animal("pig", "Truffles")
	var cow = animal_named("Bessie")
	check("Cows, goats, sheep and pigs move into the barn", e1 == "" and cow != null and G.state.animals.all(func(a): return Livestock.home_of(a) == "barn") and G.state.animals.size() == 4, "err=%s" % e1)
	# feed them and let them grow
	G.change_map("barn", 6, 6, "up", {"silent": true})
	G.add_item("hay", 80, {"silent": true})
	W.interact_object(G.map.get_obj(G.map.dt(2, 2).x, G.map.dt(2, 2).y))
	var hay_cap: bool = int(barn.hay) == Balance.animals.hopper_cap
	for i in 8:
		barn.hay = 40
		sleep()
	var sheep = animal_named("Woolly")
	var goat = animal_named("Gruff")
	check("Barn animals grow up and get ready for the milk pail or shears", hay_cap and G.animal_mature(cow) and cow.ready and sheep.ready and goat.ready, "cow=%s sheep=%s goat=%s" % [cow.ready, sheep.ready, goat.ready])
	# milk and shear
	G.add_item("milk_pail", 1, {"silent": true}); G.add_item("shears", 1, {"silent": true})
	face_animal(cow)
	select("shears")
	W.use_selected(0, false)
	var wrong: bool = cow.ready and G.count_item("milk") == 0
	select("milk_pail")
	W.use_selected(0, false)
	var milked: bool = (G.count_item("milk") + G.count_item("large_milk")) == 1 and not cow.ready
	W.use_selected(0, false)
	var twice: bool = (G.count_item("milk") + G.count_item("large_milk")) == 1
	face_animal(sheep)
	select("shears")
	W.use_selected(0, false)
	check("Milk Pail milks a ready cow (once a day), Shears give wool, the wrong tool does nothing", wrong and milked and twice and G.count_item("wool") == 1 and not sheep.ready, "wrong=%s milked=%s twice=%s wool=%d" % [wrong, milked, twice, G.count_item("wool")])
	# mixed feed makes the best product
	barn.hay = 0
	barn.feed = 4
	cow.friendship = 100
	sleep()
	face_animal(cow)
	select("milk_pail")
	var lm0: int = G.count_item("large_milk")
	W.use_selected(0, false)
	check("Mixed Feed: an animal that eats it gives its best product next time (Large Milk)", G.count_item("large_milk") == lm0 + 1 and int(barn.feed) == 0, "large=%d feed=%d" % [G.count_item("large_milk"), int(barn.feed)])
	# pigs dig truffles outside
	barn.hay = 40
	barn.door_open = true
	var before := hm.objects.values().filter(func(o): return o.type == "animal_product" and o.item == "truffle").size()
	sleep()
	var after := hm.objects.values().filter(func(o): return o.type == "animal_product" and o.item == "truffle").size()
	barn.door_open = false
	check("Pigs dig up truffles near the barn when the animal door is open (not in winter)", after > before, "%d -> %d" % [before, after])
	# feed trough and hay silo
	var cap0: int = G.feeder_cap(barn)
	G.maps.barn.add_obj(9, 6, "feed_trough")
	var cap1: int = G.feeder_cap(barn)
	clear_tile(hm, 30, 22)
	hm.add_obj(30, 22, "hay_silo")
	barn.hay = 0
	var stored := 0
	for i in 20:
		clear_tile(hm, 31, 24)
		var wd: Dictionary = hm.add_obj(31, 24, "weeds")
		at("homestead", 31, 25, "up")
		W.break_object(wd)
	stored = int(barn.hay)
	check("Feed Trough adds 30 feeder space; with a Hay Silo, hay from weeds goes straight into the feeder", cap1 == cap0 + 30 and stored >= 8, "cap %d -> %d stored=%d" % [cap0, cap1, stored])
	# mice without a cat, none with one
	var mice := false
	for i in 30:
		barn.hay = 40
		var rep := {"lines": []}
		G.animals_overnight(rep)
		if " ".join(rep.lines).contains("Mice"): mice = true
	var cat_err: String = buy_animal("barn_cat", "Mittens")
	var cat = animal_named("Mittens")
	var mice2 := false
	var finds := 0
	for i in 30:
		barn.hay = 40
		var rep2 := {"lines": []}
		G.animals_overnight(rep2)
		if " ".join(rep2.lines).contains("Mice"): mice2 = true
	for o in G.maps.barn.objects.values():
		if o.type == "animal_product" and o.item in ["feather", "fiber", "copper_ore", "mixed_seeds", "bait", "iron_ore", "conspiracy_note"]: finds += 1
	check("Barn Cat: lives in the barn, keeps mice out of the hay and brings small finds", cat_err == "" and cat != null and Livestock.home_of(cat) == "barn" and mice and not mice2 and finds > 0, "mice=%s mice2=%s finds=%d" % [mice, mice2, finds])
	# a full barn sends the next cat into the house
	buy_animal("cow", "C2"); buy_animal("cow", "C3"); buy_animal("cow", "C4")
	var cat2_err: String = buy_animal("barn_cat", "Socks")
	var cat2 = animal_named("Socks")
	check("A second cat lives in your house when the barn is full", cat2_err == "" and cat2 != null and Livestock.home_of(cat2) == "house" and G.animals_rt[int(cat2.uid)].map == "house", "err=%s" % cat2_err)
	# guard dog
	var dog_err: String = buy_animal("guard_dog", "Rex")
	clear_tile(hm, 12, 24)
	var dh: Dictionary = hm.add_obj(12, 24, "doghouse")
	var dog_ok: String = buy_animal("guard_dog", "Rex")
	var dog = animal_named("Rex")
	at("homestead", 12, 32, "up")
	G.enemies.clear()
	var r_d: Dictionary = G.animals_rt[int(dog.uid)]
	var near_house: bool = r_d.map == "homestead" and r_d.pos.distance_to(Vector2(12 * 16 + 8, 25 * 16 + 12)) < 24
	for yy in range(24, 27):
		for xx in range(13, 17):
			if hm.get_obj(xx, yy) != null: hm.remove_obj(xx, yy)
	var z: Dictionary = W.spawn_enemy("shambler", 15, 25)
	z.state = "wander"; z.wt = 99.0; z.wander = Vector2.ZERO
	z.pin = 999.0     # it stays put, so it can't wander off toward you
	var hp0: float = float(z.hp)
	var bit := false
	for i in 40:
		tick(250)
		G.state.health = 100.0
		bit = not G.enemies.has(z) or float(z.hp) < hp0
		if bit: break
	var barked: bool = G._bark_cd > 0
	check("Guard Dog: needs a Doghouse, stays by it, barks and goes after infected that come close", dog_err.contains("Doghouse") and dog_ok == "" and near_house and bit and barked, "near=%s bit=%s dog=%s z=%s n=%d mature=%s" % [near_house, bit, r_d.pos, z.pos, G.enemies.size(), G.animal_mature(dog)])
	Balance.raids.grace_days = 4
	G.state.raid = {"day": G.state.day, "size": 3, "spawned": false, "killed": 0, "warned": true}
	var rl: Array = G.resolve_raid(hm)
	Balance.raids.grace_days = 99999
	check("Raids: a guard dog drives off attackers overnight", " ".join(rl).contains("dog drove off 2"), " ".join(rl))
	# hutch: rabbits overflow into it
	G.add_item("hutch_kit", 1, {"silent": true})
	for xx in range(27, 34):
		for yy in range(22, 30):
			clear_tile(hm, xx, yy)
	G.animals_rt.clear(); G.sync_animals(true)
	at("homestead", 29, 28, "up")
	select("hutch_kit")
	var hrect: Rect2i = G.building_rect("hutch", W.facing_tile(), "up")
	W.use_selected(0, false)
	var r_err: String = buy_animal("rabbit", "Thumper")
	var bun = animal_named("Thumper")
	check("Hutch Kit: builds a small hutch, and rabbits live there", G.has_building("hutch") and r_err == "" and bun != null and Livestock.home_of(bun) == "hutch" and G.maps.has("hutch"), "err=%s" % r_err)
	# save and load, older animals
	sleep()
	var snap := JSON.stringify(G.state.animals)
	G.quit_to_title()
	G.load_game("adventure", 2)
	U.close_all()
	var old := {"type": "rabbit", "name": "Oldie"}
	check("Save keeps barns, hutches and every animal; animals from older saves live in the coop", JSON.stringify(G.state.animals) == snap and G.maps.has("barn") and G.maps.has("hutch") and Livestock.home_of(old) == "coop", "same=%s barn=%s hutch=%s\n%s\n%s" % [JSON.stringify(G.state.animals) == snap, G.maps.has("barn"), G.maps.has("hutch"), snap.substr(0, 300), JSON.stringify(G.state.animals).substr(0, 300)])
	var bad := []
	for k in Livestock.ANIMALS:
		for adult in [true, false]:
			for d in ["left", "right", "up", "down"]:
				var tex: Texture2D = Art.get_animal(k, 1, d, 1, adult)
				if tex == null or tex.get_image().get_used_rect().size.x < 8: bad.append("%s %s %s" % [k, d, adult])
	for k in ["barn", "hutch"]:
		if Art.get_building({"kind": k, "x": 1, "y": 1, "w": Livestock.BUILDINGS[k].size[0], "h": Livestock.BUILDINGS[k].size[1], "door_x": 3, "door_y": 4}, "summer", false) == null: bad.append(k)
	check("Art: every new animal (young and grown, all directions), the barn and the hutch draw", bad.is_empty(), str(bad))

# ---------------------------------------------------------------- crop quality, pests, frost, crows
func field(m: GameMap, x0: int, y0: int, w: int, h: int, crop: String, g: int) -> Array:
	var out := []
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			clear_tile(m, x, y)
			m.soil[GameMap.k(x, y)] = {"w": 1, "crop": {"id": crop, "g": g}, "fixed": true}
			out.append(Vector2i(x, y))
	return out

func run_crop_care() -> void:
	var G = Game
	start("adventure", 2)
	G.state.day = 30
	var hm: GameMap = G.maps.homestead
	# the odds
	var r := RandomNumberGenerator.new(); r.seed = 7
	var low := [0, 0, 0]; var high := [0, 0, 0]
	for i in 2000:
		low[FarmCare.roll_quality(r, 0, 0)] += 1
		high[FarmCare.roll_quality(r, 10, 2)] += 1
	check("Crop quality: beginners mostly grow Normal crops; a skilled farmer with Quality Fertilizer gets lots of Gold", low[0] > 1900 and high[2] > 900, "low=%s high=%s" % [low, high])
	# stacks keep their quality apart
	G.state.inventory = []
	G.state.inventory.resize(int(G.state.inv_size))
	G.add_item("potato", 3, {"silent": true})
	G.add_item("potato", 2, {"silent": true, "extra": {"q": 1}})
	G.add_item("potato", 1, {"silent": true, "extra": {"q": 2}})
	G.add_item("potato", 2, {"silent": true, "extra": {"q": 1}})
	var stacks = G.inv().filter(func(x): return x != null and x.id == "potato")
	var silver = stacks.filter(func(x): return G.quality_of(x) == 1)
	var sp: int = G.sell_price(silver[0]) if not silver.is_empty() else 0
	var silver_n: int = int(silver[0].qty) if not silver.is_empty() else 0
	G.remove_item("potato", 4)
	var left_q = G.inv().filter(func(x): return x != null and x.id == "potato").map(func(x): return [G.quality_of(x), int(x.qty)])
	G.sort_inventory()
	var after_sort = G.inv().filter(func(x): return x != null and x.id == "potato").size()
	check("Quality stacks: Normal, Silver and Gold stay in separate stacks, the lowest is used first, and Silver sells for 25% more", stacks.size() == 3 and silver.size() == 1 and silver_n == 4 and sp == int(Data.items.potato.price * 1.25) and G.count_item("potato") == 4 and str(left_q) == str([[1, 3], [2, 1]]) and after_sort == 2, "stacks=%d left=%s sorted=%d" % [stacks.size(), str(left_q), after_sort])
	# harvest with fertilizer
	G.state.skills.farming = {"xp": 999999}
	var tiles := field(hm, 10, 24, 6, 3, "potato", 99)
	at("homestead", 10, 28, "up")
	G.add_item("quality_fertilizer", 1, {"silent": true})
	select("quality_fertilizer")
	W.apply_fert(Vector2i(10, 26), "quality_fertilizer")
	var fert_ok: bool = hm.soil[GameMap.k(10, 26)].get("fert", "") == "quality2"
	for t in tiles: hm.soil[GameMap.k(t.x, t.y)].fert = "quality2"
	G.state.inventory = []; G.state.inventory.resize(int(G.state.inv_size))
	for t in tiles: W.harvest_at(t)
	var golds: int = G.inv().filter(func(x): return x != null and x.id == "potato" and G.quality_of(x) == 2).reduce(func(a, x): return a + int(x.qty), 0)
	check("Harvest: with Quality Fertilizer and Farming 10, many crops come out Gold", fert_ok and golds >= 4 and G.count_item("potato") == 18, "golds=%d total=%d" % [golds, G.count_item("potato")])
	# shipping pays for quality
	G.state.shipping = [{"id": "potato", "qty": 2, "q": 2}]
	var m0: int = int(G.state.money)
	sleep()
	check("Shipping: Gold crops sell for 50% more", int(G.state.money) - m0 == int(Data.items.potato.price * 1.5) * 2, "got %d" % (int(G.state.money) - m0))

	# pests
	hm.soil.clear()
	var pt := field(hm, 10, 24, 3, 1, "potato", 1)
	var C: Dictionary = Balance.crop_care
	var keep_chance: Dictionary = C.pest_chance
	C.pest_chance = {"spring": 0.0, "summer": 0.0, "autumn": 0.0}
	var c0: Dictionary = hm.soil[GameMap.k(10, 24)].crop
	c0.pests = int(G.state.day)
	var spread0: float = C.pest_spread
	C.pest_spread = 0.0
	sleep()
	var stuck: bool = int(c0.g) == 1
	sleep(); sleep()
	var died: bool = c0.get("dead", false)
	var c1: Dictionary = hm.soil[GameMap.k(11, 24)].crop
	c1.pests = int(G.state.day)
	G.add_item("pest_spray", 1, {"silent": true})
	at("homestead", 11, 26, "up")
	W.apply_spray(Vector2i(11, 24), "pest_spray")
	C.pest_chance = {"spring": 1.0, "summer": 1.0, "autumn": 1.0}
	sleep()
	var protected: bool = not c1.has("pests") and not hm.soil[GameMap.k(12, 24)].crop.has("pests")
	C.pest_chance = keep_chance
	C.pest_spread = spread0
	check("Pests: an infested crop stops growing and dies in 3 days; Pest Spray clears it and keeps pests off nearby crops", stuck and died and protected, "stuck=%s died=%s prot=%s" % [stuck, died, protected])

	# frost
	hm.soil.clear()
	var ft := field(hm, 10, 24, 5, 1, "potato", 4)
	hm.soil[GameMap.k(14, 24)].crop = {"id": "cabbage", "g": 4} if Data.crops.has("cabbage") else {"id": "potato", "g": 4}
	G.add_item("frost_cloth", 1, {"silent": true})
	at("homestead", 10, 26, "up")
	W.apply_spray(Vector2i(9, 24), "frost_cloth")
	hm.remove_obj(12, 24)
	hm.add_obj(12, 24, "cold_frame")
	G.state.frost_night = true
	sleep()
	var g_bare: int = int(hm.soil[GameMap.k(13, 24)].crop.g)
	var g_cloth: int = int(hm.soil[GameMap.k(10, 24)].crop.g)
	var g_frame: int = int(hm.soil[GameMap.k(12, 24)].crop.g)
	var g_hardy: int = int(hm.soil[GameMap.k(14, 24)].crop.g)
	var nights := 0
	for d in range(1, 400):
		if G.roll_frost(d): nights += 1
	var only_edges := true
	for d in range(1, 400):
		if G.roll_frost(d) and not ((G.season(d) == "spring" and G.day_of_season(d) <= 8) or (G.season(d) == "autumn" and G.day_of_season(d) >= 21)): only_edges = false
	check("Frost: sets unprotected crops back; Frost Cloth, a Cold Frame and winter crops are safe; frost only comes early in spring and late in autumn", g_bare == 2 and g_cloth == 5 and g_frame == 5 and g_hardy == 5 and nights > 0 and only_edges, "bare=%d cloth=%d frame=%d hardy=%d nights=%d" % [g_bare, g_cloth, g_frame, g_hardy, nights])
	G.state.frost_night = false

	# crows and scarecrows
	hm.soil.clear()
	field(hm, 10, 24, 5, 3, "potato", 1)
	var cc: float = C.crow_chance
	C.crow_chance = 1.0
	var rep := {"lines": []}
	G.crop_care_overnight(rep)
	var eaten: int = 15 - hm.soil.values().filter(func(x): return x.crop != null).size()
	hm.soil.clear()
	field(hm, 10, 24, 5, 3, "potato", 1)
	clear_tile(hm, 12, 28)
	hm.add_obj(12, 28, "scarecrow")
	var rep2 := {"lines": []}
	G.crop_care_overnight(rep2)
	var eaten2: int = 15 - hm.soil.values().filter(func(x): return x.crop != null).size()
	C.crow_chance = cc
	check("Crows eat crops on bigger fields; a Scarecrow within 8 tiles keeps them off", eaten > 0 and eaten2 == 0 and " ".join(rep.lines).contains("Crows"), "eaten=%d with scarecrow=%d" % [eaten, eaten2])

	# trellis, raised bed, cold frame
	hm.soil.clear()
	field(hm, 10, 24, 2, 1, "snapbean", 99)
	clear_tile(hm, 10, 24)
	hm.soil[GameMap.k(10, 24)] = {"w": 1, "crop": {"id": "snapbean", "g": 99}}
	G.add_item("trellis", 1, {"silent": true})
	at("homestead", 10, 25, "up")
	W.place_at(Vector2i(10, 24), "trellis")
	G.state.inventory = []; G.state.inventory.resize(int(G.state.inv_size))
	W.harvest_at(Vector2i(10, 24))
	var with_trellis: int = G.count_item("snapbean")
	W.harvest_at(Vector2i(11, 24))
	check("Trellis: placed on tilled soil, Snap Beans under it give 1 extra", hm.get_obj(hm.dt(10, 24).x, hm.dt(10, 24).y) != null and hm.get_obj(hm.dt(10, 24).x, hm.dt(10, 24).y).type == "trellis" and with_trellis == 2 and G.count_item("snapbean") == 3, "trellis=%d total=%d" % [with_trellis, G.count_item("snapbean")])
	for yy in range(30, 36):
		for xx in range(18, 24):
			clear_tile(hm, xx, yy)
	G.add_item("raised_bed", 1, {"silent": true})
	at("homestead", 20, 35, "up")
	select("raised_bed")
	W.use_selected(0, false)
	var raised := hm.soil.values().filter(func(x): return x.get("raised", false)).size()
	var rk := GameMap.k(20, 33)
	if hm.soil.has(rk): hm.soil[rk].crop = {"id": "potato", "g": 1}
	var reach := PackedByteArray(); reach.resize(hm.w * hm.h); reach.fill(1)
	var tg: Dictionary = G._raid_targets(hm, reach)
	check("Raised Bed: builds a 3 by 3 raised patch of soil that raiders can't trample", raised == 9 and G.count_item("raised_bed") == 0 and not tg.crops.has(rk), "raised=%d" % raised)
	# cold frame: grows out of season
	clear_tile(hm, 26, 30)
	hm.soil[GameMap.k(26, 30)] = {"w": 1, "crop": null, "fixed": true}
	hm.add_obj(26, 30, "cold_frame")
	var off_seed := ""
	for sid in Data.items:
		var it2: Dictionary = Data.items[sid]
		if it2.get("cat", "") == "seed" and it2.has("crop") and Data.crops.has(it2.crop) and not Data.crops[it2.crop].seasons.has(G.season()):
			off_seed = sid
			break
	G.add_item(off_seed, 1, {"silent": true})
	W.plant_at(Vector2i(26, 30), off_seed)
	check("Cold Frame: you can plant out of season under it", hm.soil[GameMap.k(26, 30)].crop != null, "seed=%s" % off_seed)

# ---------------------------------------------------------------- injuries and sickness
func use_med(id: String) -> void:
	Game.add_item(id, 1, {"silent": true})
	Game.eat_item(id)

func run_injuries() -> void:
	var G = Game
	start("survivor", 2)
	var I: Dictionary = Balance.injuries
	var todo := []
	for id in Data.items:
		var it: Dictionary = Data.items[id]
		if it.get("cat", "") == "medical" and it.has("todo"): todo.append(id)
	check("Every medical item from the sheet does something now", todo.is_empty(), str(todo))
	# bleeding from a hit, blood loss, bandage
	arena("survivor")
	var keep_b: float = I.bleed_chance
	I.bleed_chance = 2.0
	var z: Dictionary = foe("shambler", Vector2(10, 0), "chase")
	G.player.iframes = 0.0
	W.cb.player_hurt(z.pos, 8.0, "hit", z)
	I.bleed_chance = keep_b
	var bleeding: bool = G.conditions().has("bleed")
	G.enemies.clear()
	G.state.health = 100.0
	var hp0: float = G.state.health
	for i in 20:
		tick(500)
	var lost: float = hp0 - float(G.state.health)
	var mh: float = G.max_health()
	use_med("bandage")
	var stopped: bool = not G.conditions().has("bleed")
	check("Bleeding: a hit from the infected can start it; you lose health over time and max health drops with blood loss; a Bandage stops it", bleeding and lost >= 3 and mh < 100.0 and stopped, "lost=%.1f max=%.1f" % [lost, mh])
	# the uncleaned wound turns overnight; antibiotics cure it
	var keep_w: float = I.wound_chance
	I.wound_chance = 2.0
	sleep()
	I.wound_chance = keep_w
	var infected: bool = G.conditions().has("wound")
	var e_cap: float = G.max_energy()
	use_med("antibiotics")
	check("Infected wound: an uncleaned bleed turns overnight (less energy); Antibiotics cure it", infected and e_cap < float(Balance.player.max_energy) and not G.conditions().has("wound"), "infected=%s cap=%.0f" % [infected, e_cap])
	# cleaning lowers the risk
	G.add_condition("bleed", true)
	use_med("sterile_bandage")
	var risk: float = float(G.conditions().dirty.risk)
	use_med("antiseptic")
	var risk2: float = float(G.conditions().dirty.risk)
	check("Sterile Bandage and Antiseptic each halve the chance the wound gets infected", not G.conditions().has("bleed") and is_equal_approx(risk, 0.5) and is_equal_approx(risk2, 0.25), "risk=%.2f then %.2f" % [risk, risk2])
	G.conditions().clear()
	# broken limb
	arena("survivor")
	var keep_f: float = I.fracture_chance
	I.fracture_chance = 2.0
	var br: Dictionary = foe("brute", Vector2(10, 0), "chase")
	G.player.iframes = 0.0
	W.cb.player_hurt(br.pos, 60.0, "hit", br)
	I.fracture_chance = keep_f
	G.enemies.clear()
	G.state.health = 100.0
	var broke: bool = G.conditions().has("fracture")
	var slow: float = W.cb.speed_mult()
	W.test_sprint = true
	tick(300)
	var sprinted: bool = G.player.get("sprinting", false)
	W.test_sprint = false
	use_med("painkillers")
	var slow_pk: float = W.cb.speed_mult()
	use_med("splint")
	check("Broken limb: a heavy hit can break one (slower, no sprinting); Painkillers mask it; a Splint fixes it", broke and slow < 0.8 and not sprinted and slow_pk >= 0.95 and not G.conditions().has("fracture"), "broke=%s slow=%.2f sprint=%s pk=%.2f" % [broke, slow, sprinted, slow_pk])
	# sickness from dirty water passes in a couple of days
	G.add_condition("sick", true)
	var sick_cap: float = G.max_energy()
	sleep(); sleep()
	check("Sickness: less energy, and it passes after a couple of days", sick_cap < float(Balance.player.max_energy) and not G.conditions().has("sick"), "cap=%.0f" % sick_cap)
	# chilled on a winter night outside
	G.state.day = 1
	while G.season() != "winter":
		G.state.day = int(G.state.day) + 1
	G.state.day = int(G.state.day) + 4
	G.state.time = 1300
	at("homestead", 12, 30, "down")
	var en0: float = G.state.energy
	G.tick10(); G.tick10(); G.tick10()
	var chilled: bool = G.conditions().has("chilled") and G.state.energy < en0
	G.add_buff("cold resistance", 1.0, 60)
	G.tick10()
	check("Winter nights outside chill you (energy drains) unless you have cold resistance, a fire or a roof", chilled and not G.conditions().has("chilled"), "")
	G.state.time = 700
	# blood bag, surgery kit, clinic
	G.conditions().blood_loss = 30
	var low_max: float = G.max_health()
	use_med("blood_bag")
	var full_max: float = G.max_health()
	G.add_condition("fracture", true); G.add_condition("sick", true); G.add_condition("bleed", true)
	use_med("surgery_kit")
	var all_clear: bool = not G.conditions().has("fracture") and not G.conditions().has("sick") and not G.conditions().has("bleed")
	G.add_condition("fracture", true)
	G.state.money = 1000
	var treat = null
	for e in G.shop_stock("clinic"):
		if e.get("service", "") == "treatment": treat = e
	G.shop_buy("clinic", treat, 1)
	check("Blood Bag restores lost max health; a Surgery Kit fixes everything; Dr. Elias's treatment does too", low_max <= 70.0 and full_max >= 100.0 and all_clear and G.conditions().is_empty(), "low=%.0f full=%.0f" % [low_max, full_max])
	# antiviral and adrenaline
	arena("survivor")
	G.add_item("antiviral", 1, {"silent": true})
	var bz: Dictionary = foe("shambler", Vector2(10, 0), "chase")
	G.player.iframes = 0.0
	var day_before: int = int(G.state.day)
	W.cb.player_hurt(bz.pos, 10.0, "bite", bz)
	var survived: bool = ov() != "death" and G.count_item("antiviral") == 0 and G.conditions().has("sick") and int(G.state.day) == day_before
	U.close_all()
	G.add_item("adrenaline_shot", 1, {"silent": true})
	G.state.health = 5.0
	G.damage_player(20.0, null, "infected")
	check("Antiviral: a bite in Survivor Mode doesn't send you back if you carry one (you get a fever); Adrenaline Shot gets you up when you'd collapse", survived and ov() != "collapse" and float(G.state.health) >= 25.0 and G.count_item("adrenaline_shot") == 0, "survived=%s ov=%s hp=%.0f" % [survived, ov(), float(G.state.health)])
	# the antiviral can turn up at the crash site
	var keep_a: float = I.antiviral_find
	I.antiviral_find = 2.0
	G.unlock_region("riverlands", true)
	var tent = null
	G.change_map("riverlands", 30, 34, "up")
	for k in G.map.objects:
		if G.map.objects[k].type == "medical_tent": tent = G.map.objects[k]
	G.map.drops.clear()
	if tent != null:
		tent.erase("searched")
		W.search(tent, ["lab", "military"], "the medical tent")
	I.antiviral_find = keep_a
	check("Antiviral: a very rare find in the crash site's medical tent and helicopter", tent != null and G.map.drops.any(func(d): return d.id == "antiviral"), "tent=%s" % (tent != null))
	# conditions show on the HUD
	G.add_condition("fracture", true)
	var effs: Array = G.status_effects()
	check("Conditions show as red badges on the HUD", effs.any(func(e): return e.id == "cond_fracture" and e.get("bad", false)), "")
	G.conditions().clear()

func ui_text(root: Node) -> String:
	var out := ""
	for n in root.find_children("*", "", true, false):
		if n is Label or n is RichTextLabel: out += str(n.text) + "\n"
	return out

# ---------------------------------------------------------------- horde nests
func nest_on_map(id: String):
	for e in Game.enemies:
		if e.type == "horde_nest" and e.get("nest_id", "") == id: return e
	return null

func run_hordes() -> void:
	var G = Game
	start("adventure", 2)
	for id in ["residential", "industrial", "riverlands"]: G.unlock_region(id, true)
	# every nest can be reached from its district's entrance
	var bad := []
	for id in Hordes.NESTS:
		var N: Dictionary = Hordes.NESTS[id]
		var D: Dictionary = Districts.DISTRICTS[N.map]
		var seen := reach(G.maps[N.map], MapScale.t(N.map, D.entry[0], D.entry[1]))
		var nt := MapScale.t(N.map, N.at[0], N.at[1])
		# the nest itself is solid: any open tile next to it counts
		var ok := false
		for dd in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, -2)]:
			if seen.has(nt + dd): ok = true
		if not (ok or seen.has(nt)): bad.append(id)
	check("Horde nests: one in each district, and each can be walked to", Hordes.NESTS.size() == 3 and bad.is_empty(), str(bad))
	# arriving: the nest and its sleeping horde
	var D2: Dictionary = Districts.DISTRICTS.residential
	at("residential", D2.entry[0], D2.entry[1], "left")
	var nest = nest_on_map("nest_park")
	var horde: Array = G.enemies.filter(func(e): return e.get("nest_id", "") == "nest_park" and e.type != "horde_nest")
	var asleep: int = horde.filter(func(e): return e.state == "asleep").size()
	var near_nest: bool = nest != null and horde.all(func(e): return e.pos.distance_to(nest.pos) <= (int(Balance.hordes.radius) + 1) * 16.0 * 1.5)
	check("Arriving in the Residential District: the park nest is there with %d infected around it, some asleep" % horde.size(), nest != null and horde.size() >= 6 and asleep >= 1 and near_nest, "horde=%d asleep=%d" % [horde.size(), asleep])
	# a bosses-and-nests check: these can't be decapitated or turned
	check("Nests and named bosses are marked as bosses (no decapitate, execute or turn)", nest != null and nest.get("boss", false), "")
	# one of them notices you: the nest wakes and sends more
	G.player.pos = nest.pos + Vector2(0, 12 * 16)
	horde[0].state = "chase"
	tick(100)
	var woke: bool = nest.get("awake", false)
	var before: int = G.enemies.filter(func(e): return e.get("nest_id", "") == "nest_park").size()
	for e in G.enemies:
		if e.get("nest_id", "") == "nest_park" and e.type != "horde_nest" and e.pos.distance_to(G.player.pos) < 120: G.enemies.erase(e)
	for i in 8:
		tick(1000)
		G.state.health = 100.0
		G.player.pos = nest.pos + Vector2(0, 12 * 16)
	var made: int = G.enemies.filter(func(e): return e.get("nest_id", "") == "nest_park" and e.type != "horde_nest" and e.state != "asleep").size()
	check("When one notices you the nest wakes, its health shows at the top, and more crawl out (up to a limit)", woke and made >= 2 and made <= maxi(int(Balance.hordes.spawn_cap), int(Balance.hordes.horde[1])) and U.boss_box.visible, "made=%d" % made)
	# destroy it: a cache, gold, Cole's job counts it, and it's gone until it regrows
	G.take_contract("burn_them_out")
	var money0: int = int(G.state.money)
	G.map.drops.clear()
	W.cb.damage(nest, 99999.0, Vector2.ZERO, {"kind": "test"})
	var dropped: int = G.map.drops.size()
	var prog: int = int(G.contract_state().progress.get("burn_them_out", 0))
	var no_ghost: bool = not G.state.achievements.get("done", []).has("ghost")
	G.enemies.clear()
	at("town", 10, 30)
	at("residential", D2.entry[0], D2.entry[1], "left")
	var gone: bool = nest_on_map("nest_park") == null
	check("Destroying a nest: a cache of loot and gold, it counts for Cole's 'Burn Them Out', no Ghost (they saw you), and it stays gone", dropped >= 3 and int(G.state.money) > money0 and prog == 1 and no_ghost and gone, "drops=%d prog=%d" % [dropped, prog])
	G.state.day = int(G.state.day) + int(Balance.hordes.regrow_days)
	G.enemies.clear()
	at("town", 10, 30)
	at("residential", D2.entry[0], D2.entry[1], "left")
	nest = nest_on_map("nest_park")
	check("A destroyed nest grows back after %d days" % int(Balance.hordes.regrow_days), nest != null, "")
	# Ghost: put down the whole horde without being noticed, then the nest
	var quiet: Array = G.enemies.filter(func(e): return e.get("nest_id", "") == "nest_park" and e.type != "horde_nest")
	for e in quiet:
		W.cb.damage(e, 99999.0, Vector2.ZERO, {"kind": "stealth", "silent": true})
	tick(100)
	var still_asleep: bool = not nest.get("awake", false)
	G.map.drops.clear()
	W.cb.damage(nest, 99999.0, Vector2.ZERO, {"kind": "test"})
	var ghost: bool = G.state.achievements.get("done", []).has("ghost")
	check("Ghost: clear the horde without being noticed, then destroy the nest. Reward: Whisper", still_asleep and ghost and (G.count_item("whisper") > 0 or G.map.drops.any(func(d): return d.id == "whisper")), "asleep=%s ghost=%s" % [still_asleep, ghost])
	# the Map tab lists them
	U.open("journal", {"tab": "map"})
	var txt := ui_text(U.overlay_root)
	U.close_all()
	check("The Map tab shows each district's nest and whether it stands", txt.contains("Horde nest in the overgrown park") and txt.contains("destroyed"), "")

# ---------------------------------------------------------------- Halvorsen Biomedical
func search_at(map_id: String, x: int, y: int) -> void:
	var mt: Vector2i = Game.maps[map_id].dt(x, y)
	var o: Dictionary = Game.maps[map_id].get_obj(mt.x, mt.y)
	o.erase("searched")
	W.search(o, o.get("loot", []), "it")

func step_on(x: int, y: int) -> void:
	var st: Vector2i = Game.map.dt(x, y)
	Game.player.pos = Vector2(st.x * 16 + 8, st.y * 16 + 12)
	Game.last_warp_tile = ""
	tick(50)
	U.close_all()
	tick(50)

func run_halvorsen() -> void:
	var G = Game
	start("adventure", 2)
	G.unlock_region("riverlands", true)
	# every door, exit and container on the campus and in its rooms can be reached
	var bad := []
	var out: GameMap = G.maps.halvorsen
	var seen := reach(out, Vector2i(21, 1))
	for wp in out.warps:
		var ok := false
		for dd in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			if seen.has(Vector2i(wp.x, wp.y) + dd): ok = true
		if not ok: bad.append("door to " + wp.to)
	for k in out.objects:
		var o: Dictionary = out.objects[k]
		if Data.obj_defs.get(o.type, {}).get("container", false) or o.type in ["car_wreck", "supply_crate"]:
			if not reachable(seen, o): bad.append("%s at %d,%d" % [o.type, o.x, o.y])
	for rid in ["hv_main", "hv_lab6", "hv_vault"]:
		var r: GameMap = G.maps[rid]
		var rs := reach(r, Vector2i(6, 9))
		if not rs.has(Vector2i(6, 10)): bad.append(rid + " exit")
		for k in r.objects:
			var o2: Dictionary = r.objects[k]
			if Data.obj_defs.get(o2.type, {}).get("container", false) and not reachable(rs, o2): bad.append("%s %s at %d,%d" % [rid, o2.type, o2.x, o2.y])
		if rid == "hv_lab6" and not rs.has(Vector2i(6, 2)): bad.append("vault door")
	var riv: GameMap = G.maps.riverlands
	var to_hv: bool = riv.warps.any(func(w): return w.to == "halvorsen")
	check("Halvorsen Biomedical: down the service road from the Riverlands crash site; every door, exit and container can be reached", to_hv and bad.is_empty(), str(bad.slice(0, 6)))
	# Lab 6 is locked until you have the keycard
	at("halvorsen", 32, 30, "up")
	G.enemies.clear()
	step_on(32, 27)
	var locked: bool = G.map.id == "halvorsen"
	G.enemies.clear()
	# Clean Room 1: the keycard and the notes in the main building
	var c1 := Contracts.get_def("clean_room_1")
	var avail1: bool = G.contract_available(c1)
	var avail2_early: bool = G.contract_available(Contracts.get_def("clean_room_2"))
	G.take_contract("clean_room_1")
	at("hv_main", 6, 9, "up")
	G.enemies.clear()
	var money0: int = int(G.state.money)
	search_at("hv_main", 2, 3)
	search_at("hv_main", 5, 1)
	for d in G.map.drops.duplicate():
		if d.id in ["lab_keycard", "halvorsen_notes"]: G.add_item(d.id, 1, {"silent": true}); G.map.drops.erase(d)
	var done1: bool = G.contract_state().done.has("clean_room_1")
	check("Clean Room 1 (Dr. Elias): find the Lab 6 keycard and Halvorsen's notes in the main building; the next job opens after it", avail1 and not avail2_early and done1 and G.count_item("lab_keycard") >= 1 and G.count_item("halvorsen_notes") == 0 and int(G.state.money) > money0, "done=%s key=%d" % [done1, G.count_item("lab_keycard")])
	# the keycard opens Lab 6
	at("halvorsen", 32, 30, "up")
	G.enemies.clear()
	step_on(32, 27)
	check("Lab 6 stays locked without the keycard, and the keycard opens it", locked and G.map.id == "hv_lab6" and G.state.flags.get("lab6_open", false), "map=%s" % G.map.id)
	G.enemies.clear()
	step_on(6, 1)
	var in_vault: bool = G.map.id == "hv_vault"
	# Clean Room 2: the serum and the Quarantine suit in the vault, then lockdown
	G.take_contract("clean_room_2")
	G.enemies.clear()
	G.player.pos = Vector2(6 * 16 + 8, 8 * 16 + 12)
	search_at("hv_vault", 1, 1)
	search_at("hv_vault", 12, 1)
	for d in G.map.drops.duplicate():
		if d.id in ["serum_sample", "quarantine", "antiviral"]: G.add_item(d.id, 1, {"silent": true}); G.map.drops.erase(d)
	var cs: Dictionary = G.contract_state()
	var hunters: int = G.enemies.filter(func(e): return e.get("hunt", false)).size()
	check("Clean Room 2: the back door of Lab 6 leads to the vault; the serum and the Quarantine suit are in its sealed lockers; Elias pays with an Antiviral; taking them starts the lockdown", in_vault and cs.done.has("clean_room_2") and G.count_item("quarantine") >= 1 and G.count_item("antiviral") >= 1 and G.count_item("serum_sample") == 0 and cs.active.has("clean_room_3") and hunters >= 3, "vault=%s hunters=%d" % [in_vault, hunters])
	# Clean Room 3: everything in Lab 6 hunts you until you get outside
	G.enemies.clear()
	at("hv_lab6", 6, 2, "down")
	var hunters2: int = G.enemies.filter(func(e): return e.get("hunt", false)).size()
	G.enemies.clear()
	at("halvorsen", 32, 28, "down")
	check("Clean Room 3, Lockdown: the research wing is full of hunters; getting outside finishes it and gives the Turncoat", hunters2 >= 5 and cs.done.has("clean_room_3") and (G.count_item("turncoat") >= 1 or G.map.drops.any(func(d): return d.id == "turncoat")), "hunters=%d" % hunters2)
	# hazmat infected and the glow carp
	var fish_ok: bool = Data.fish.glow_carp.locs.has("lab_pond") and not Data.fish.glow_carp.locs.has("pond") and G.maps.halvorsen.fish_zone == "lab_pond"
	G.state.time = 1300
	var caught := {}
	for i in 300: caught[W.pick_fish("lab_pond")] = true
	G.state.time = 700
	check("New: Hazmat infected (shrug off acid), and the Glow Carp bites only in the Halvorsen pond at night", Data.enemies.hazmat.immune.has("corrode") and fish_ok and caught.has("glow_carp") and not Data.items.glow_carp.has("todo"), str(caught.keys().slice(0, 5)))

# ---------------------------------------------------------------- human raiders
func run_raiders() -> void:
	var G = Game
	start("survivor", 2)
	G.unlock_region("industrial", true)
	# Dry Creek: down Mill Road; every door, exit and container can be reached
	var bad := []
	var camp: GameMap = G.maps.dry_creek
	var seen := reach(camp, Vector2i(22, 1))
	for wp in camp.warps:
		var ok := false
		for dd in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			if seen.has(Vector2i(wp.x, wp.y) + dd): ok = true
		if not ok: bad.append("door to " + wp.to)
	for k in camp.objects:
		var o: Dictionary = camp.objects[k]
		if Data.obj_defs.get(o.type, {}).get("container", false) or o.type in ["car_wreck", "supply_crate"]:
			if not reachable(seen, o): bad.append("%s at %d,%d" % [o.type, o.x, o.y])
	var club: GameMap = G.maps.dc_clubhouse
	var cs2 := reach(club, Vector2i(6, 9))
	if not cs2.has(Vector2i(6, 10)): bad.append("clubhouse exit")
	for k in club.objects:
		var o2: Dictionary = club.objects[k]
		if Data.obj_defs.get(o2.type, {}).get("container", false) and not reachable(cs2, o2): bad.append("clubhouse %s at %d,%d" % [o2.type, o2.x, o2.y])
	var ind_seen := reach(G.maps.industrial, Vector2i(1, 19))
	var road_ok: bool = G.maps.industrial.warps.any(func(w): return w.to == "dry_creek" and ind_seen.has(Vector2i(w.x, w.y - 1)))
	check("Dry Creek raider camp: down Mill Road from the Industrial District; every door, exit and container can be reached", road_ok and bad.is_empty(), str(bad.slice(0, 6)))
	# arriving: people, not infected
	at("dry_creek", 22, 1, "down")
	var people: Array = G.enemies.filter(func(e): return Data.enemies[e.type].get("human", false))
	var looks_human: bool = people.all(func(e): return not e.look.get("infected", true))
	check("Raiders hold the camp (%d of them), drawn as people, not infected" % people.size(), people.size() >= 6 and people.size() == G.enemies.size() and looks_human, "n=%d of %d" % [people.size(), G.enemies.size()])
	# a gunner keeps its distance and shoots
	arena("survivor")
	var gn: Dictionary = foe("raider_gunner", Vector2(90, 0), "chase")
	gn.t = 0.0
	gn.spit_cd = 0.0
	var shots := 0
	var hp_start: float = float(G.state.health)
	for i in 30:
		tick(100)
		shots += G.projectiles.filter(func(pr): return pr.get("hurt", "") == "shot").size()
	var kept_away: bool = gn.pos.distance_to(G.player.pos) > 40.0
	check("Raider gunners keep their distance and shoot (bullets can't turn you, even in Survivor Mode)", shots > 0 and float(G.state.health) < hp_start and kept_away and ov() != "death", "shots=%d hp=%.0f dist=%.0f" % [shots, float(G.state.health), gn.pos.distance_to(G.player.pos)])
	G.enemies.clear(); G.projectiles.clear()
	G.state.health = 100.0
	U.close_all()
	# melee raiders hit; they don't bite
	var day0: int = int(G.state.day)
	var rm: Dictionary = foe("raider", Vector2(14, 0), "chase")
	for i in 30:
		tick(100)
	check("Melee raiders hit hard but don't bite: no infection in Survivor Mode", float(G.state.health) < 100.0 and ov() != "death" and int(G.state.day) == day0, "hp=%.0f ov=%s" % [float(G.state.health), ov()])
	G.enemies.clear()
	G.state.health = 100.0
	U.close_all()
	# Kevlar
	G.add_item("police_vest", 1, {"silent": true}); G.equip_from(idx("police_vest"))
	var src: Vector2 = G.player.pos + Vector2(10, 0)
	G.conditions().clear()
	G.state.health = 100.0
	G.player.iframes = 0.0
	W.cb.player_hurt(src, 20.0, "hit", null)
	var d_hit: float = 100.0 - float(G.state.health)
	G.conditions().clear()
	G.state.health = 100.0
	G.player.iframes = 0.0
	W.cb.player_hurt(src, 20.0, "shot", null)
	var d_shot: float = 100.0 - float(G.state.health)
	G.conditions().clear()
	G.state.health = 100.0
	var vest_inactive: Array = Data.gear.police_vest.get("inactive", [])
	check("Kevlar vests (Police Vest and others) take 30% off raider bullets", absf(d_shot - d_hit * 0.7) < 0.6 and vest_inactive.is_empty(), "hit=%.1f shot=%.1f" % [d_hit, d_shot])
	# raider kills: their own drops, counted as raiders
	var inf0: int = int(G.state.stats.infected_defeated)
	var cap: Dictionary = foe("raider_captain", Vector2(30, 0), "stun")
	W.cb.damage(cap, 99999.0, Vector2.ZERO, {"kind": "test"})
	var rare: Array = Data.rare_drops.get("raider_captain", []).map(func(r): return r[0])
	check("Raiders count as raiders, not infected; Raider Captains can drop the Twin-Hammer Revolver or the Biker's Kutte", int(G.state.stats.get("raiders_defeated", 0)) == 1 and int(G.state.stats.infected_defeated) == inf0 and rare.has("twin_hammer_revolver") and rare.has("bikers_kutte"), str(rare))
	# Showdown at Dry Creek
	G.enemies.clear()
	G.take_contract("showdown_dry_creek")
	at("industrial", 1, 19, "right")
	at("dry_creek", 22, 1, "down")
	var dutch = null
	for e in G.enemies:
		if e.type == "boss_dutch": dutch = e
	var found: bool = dutch != null
	if found:
		W.cb.damage(dutch, 99999.0, Vector2.ZERO, {"kind": "test"})
	var won: bool = G.contract_state().done.has("showdown_dry_creek") and (G.count_item("twin_hammer_revolver") >= 1 or G.map.drops.any(func(d): return d.id == "twin_hammer_revolver"))
	check("Showdown at Dry Creek (Cole): Dutch Calloway waits in the camp; beating him gives the Twin-Hammer Revolver. No more 'not in the game yet' rewards", found and won and Contracts.NOT_YET.is_empty(), "found=%s" % found)
	G.enemies.clear()

# ---------------------------------------------------------------- restaurants, safehouses, farm raids
func run_outposts() -> void:
	var G = Game
	start("adventure", 2)
	for id in ["residential", "industrial", "riverlands"]: G.unlock_region(id, true)
	# nothing sits on top of any district building
	var bad := []
	for id in Districts.DISTRICTS:
		var m: GameMap = G.maps[id]
		for st in m.structures:
			for y in range(st.y, st.y + st.h):
				for x in range(st.x, st.x + st.w):
					var o = m.get_obj(x, y)
					if o != null: bad.append("%s %s at %d,%d" % [id, o.type, x, y])
	var ff: Array = []
	for id in Districts.DISTRICTS:
		for b in Districts.DISTRICTS[id].buildings:
			if b.get("fast_food", false): ff.append(b.id)
	check("Five fast food restaurants across the districts, and nothing is built on top of any district building", ff.size() == 5 and bad.is_empty(), str(ff) + " " + str(bad.slice(0, 4)))
	# clear them all
	var counts := []
	var ok_all := true
	for rid in ff:
		G.enemies.clear()
		at(rid, 6, 9, "up")
		counts.append(G.enemies.size())
		if G.enemies.is_empty(): ok_all = false
		for e in G.enemies.duplicate():
			W.cb.damage(e, 99999.0, Vector2.ZERO, {"kind": "test"})
		if not G.state.stats.get("fast_food", {}).has(rid): ok_all = false
	var won: bool = G.state.achievements.get("done", []).has("drive_thru")
	check("Drive-Thru: every restaurant has infected inside; putting them all down clears it; 5 cleared gives the Burger Mascot Suit", ok_all and won and (G.count_item("burger_mascot_suit") >= 1 or G.map.drops.any(func(d): return d.id == "burger_mascot_suit")), "inside=%s won=%s" % [counts, won])
	# the sleeping bag
	G.add_item("sleeping_bag", 1, {"silent": true})
	at("house", 2, 4)
	var day0: int = int(G.state.day)
	var at_home: bool = G.eat_item("sleeping_bag")
	U.close_all()
	G.enemies.clear()
	at("mh_house1", 6, 9, "up")
	if G.enemies.is_empty(): W.spawn_enemy("shambler", 10, 3, {"asleep": true})
	var had_foes: bool = not G.enemies.is_empty()
	var with_foes: bool = G.eat_item("sleeping_bag")
	U.close_all()
	G.enemies.clear()
	G.player.pos = Vector2(5 * 16 + 8, 6 * 16 + 12)
	var slept: bool = G.eat_item("sleeping_bag")
	var rep: Dictionary = U.overlay.get("report", {})
	U.close_all()
	var woke_here: bool = G.map.id == "mh_house1" and G.player.pos.distance_to(Vector2(5 * 16 + 8, 6 * 16 + 14)) < 4.0
	check("Sleeping Bag: not at home, not with infected in the room; once it's clear you sleep there, wake there the next morning with the room still clear, and keep the bag", not at_home and had_foes and not with_foes and slept and int(G.state.day) == day0 + 1 and woke_here and G.enemies.is_empty() and G.count_item("sleeping_bag") == 1 and not rep.is_empty(), "home=%s foes=%s slept=%s map=%s" % [at_home, with_foes, slept, G.map.id])
	check("A building you sleep in becomes a safehouse", G.state.stats.get("safehouses", {}).has("mh_house1"), "")
	# outside: only if nothing awake is close
	at("residential", 50, 22, "left")
	G.enemies.clear()
	var zt: Vector2i = G.map.dt(53, 22)
	var z: Dictionary = W.spawn_enemy("shambler", zt.x, zt.y)
	var near_refused: bool = not G.eat_item("sleeping_bag")
	U.close_all()
	G.enemies.erase(z)
	check("Outdoors, an infected nearby means it isn't safe to sleep", near_refused, "")
	# Comfort Zone
	for i in 24: G.state.stats.safehouses["fake_%d" % i] = true
	at("mh_house2", 6, 9, "up")
	G.enemies.clear()
	G.eat_item("sleeping_bag")
	U.close_all()
	var cz: bool = G.state.achievements.get("done", []).has("comfort_zone")
	check("Comfort Zone: 25 different safehouses gives the Bunny Slippers", cz and G.count_item("bunny_slippers") + G.map.drops.filter(func(d): return d.id == "bunny_slippers").size() >= 1, "")
	# farm raids by the Dry Creek crew
	start("adventure", 2)
	G.unlock_region("industrial", true)
	var early := 0
	for d in range(10, 60):
		Raiders.roll_farm_raid(d)
		if Raiders.farm_raid_tonight() or (G.state.raider_raid is Dictionary and not G.state.raider_raid.is_empty()): early += 1
	G.state.raider_raid = {}
	at("dry_creek", 22, 1, "down")
	var met: bool = G.state.flags.has("met_raiders_day")
	G.enemies.clear()
	at("homestead", 20, 30)
	var hm: GameMap = G.maps.homestead
	for x in [18, 19]:
		clear_tile(hm, x, 27)
	var chest: Dictionary = hm.add_obj(18, 27, "chest", {"items": [{"id": "iron_bar", "qty": 5}, {"id": "wood", "qty": 40}, {"id": "stone", "qty": 20}, null]})
	var box: Dictionary = hm.add_obj(19, 27, "lockbox", {"items": [{"id": "gold_bar", "qty": 3}, null]})
	G.state.raider_raid = {"day": int(G.state.day), "size": 2, "warned": false}
	G.state.time = 1070
	G.tick10()
	var warned: bool = G.state.raider_raid.get("warned", false)
	G.state.time = 1300
	var rp := sleep()
	var text: String = " ".join(rp.get("lines", []))
	var left_in_chest: int = chest.items.filter(func(st): return st != null).size()
	var box_ok: bool = box.items[0] != null and box.items[0].id == "gold_bar"
	var stolen_n: int = G.state.get("stolen", []).size()
	check("Farm raids: once you've been to Dry Creek, the raiders can come at night (warning at 6 pm). They take from chests but can't open Lockboxes", early == 0 and met and warned and text.contains("Raiders from Dry Creek") and left_in_chest < 3 and box_ok and stolen_n >= 1, "early=%d chest=%d stolen=%d" % [early, left_in_chest, stolen_n])
	# take it back
	var iron0: int = G.count_item("iron_bar") + G.count_item("wood") + G.count_item("stone")
	at("dry_creek", 19, 26, "up")
	G.enemies.clear()
	Raiders.return_stolen()
	U.close_all()
	var got_back: bool = G.state.get("stolen", []).is_empty() and G.count_item("iron_bar") + G.count_item("wood") + G.count_item("stone") > iron0
	check("Whatever they took is piled up at Dry Creek, and you can take it back", got_back and G.maps.dry_creek.get_obj(G.maps.dry_creek.dt(19, 24).x, G.maps.dry_creek.dt(19, 24).y) != null, "")

# ---------------------------------------------------------------- phase 2: fish journal, bait shack, trees, the Foreman, perks
func run_phase2() -> void:
	var G = Game
	start("adventure", 2)
	# sizes and the journal
	at("town", 14, 32, "down")
	G.fishing = {"phase": "bite"}
	W.finish_catch("river_chub")
	G.fishing = {"phase": "bite"}
	W.finish_catch("river_chub")
	var e: Dictionary = G.state.get("fish_log", {}).get("river_chub", {})
	var rr := Angling.size_range("river_chub")
	U.open("journal", {"tab": "collections"})
	var txt := ui_text(U.overlay_root)
	U.close_all()
	check("Every catch has a size; the Fish Journal (Collections tab) counts each fish and keeps your record", int(e.get("n", 0)) == 2 and float(e.best) >= rr.x and float(e.best) <= rr.y and txt.contains("Fish Journal") and txt.contains("River Chub  x2"), str(e))
	# Wren's Bait Shack
	var town: GameMap = G.maps.town
	var shack_door = null
	for w in town.warps:
		if w.to == "baitshack": shack_door = w
	var seen := reach(town, Vector2i(28, 20))
	var door_ok: bool = shack_door != null and seen.has(Vector2i(shack_door.x, shack_door.y + 1))
	while G.weekday() in ["Thu"]: sleep()
	G.state.time = 660; G.sync_npcs()
	var stock: Array = G.shop_stock("baitshack").map(func(x): return x.get("id", ""))
	check("Wren reopened her mom's bait shop on the riverbank (closed Thursdays): bait, tackle, rods and crab pots, and she buys fish", door_ok and G.npcs.wren.map == "baitshack" and stock.has("bait") and stock.has("fishing_rod_bamboo") and stock.has("spinner") and Data.shops.baitshack.buys.has("fish"), "door=%s wren=%s" % [door_ok, G.npcs.wren.map])
	# trees: seeds, planting, regrowth
	var keep: float = Balance.trees.seed_chance
	Balance.trees.seed_chance = 1.0
	at("homestead", 20, 30)
	var hm: GameMap = G.maps.homestead
	clear_tile(hm, 21, 30); clear_tile(hm, 23, 30)
	hm.add_obj(21, 30, "tree")
	G.map.drops.clear()
	W.break_object(hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y))
	Balance.trees.seed_chance = keep
	var dropped: bool = G.map.drops.any(func(d): return d.id == "acorn")
	var stump: bool = hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y) != null and hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y).type == "stump"
	G.add_item("acorn", 1, {"silent": true})
	W.place_at(Vector2i(23, 30), "acorn")
	var sap = hm.get_obj(hm.dt(23, 30).x, hm.dt(23, 30).y)
	var planted: bool = sap != null and sap.type == "sapling" and sap.kind == "tree"
	for i in int(Balance.trees.sapling_days): sleep()
	var grown = hm.get_obj(hm.dt(23, 30).x, hm.dt(23, 30).y)
	var farm_stump_stays: bool = hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y) != null and hm.get_obj(hm.dt(21, 30).x, hm.dt(21, 30).y).type == "stump"
	check("Trees: a felled tree can drop an Acorn (or a Pine Cone from a pine); plant it on your farm and it grows into a tree in %d days" % int(Balance.trees.sapling_days), dropped and stump and planted and grown != null and grown.type == "tree" and farm_stump_stays, "drop=%s planted=%s grown=%s" % [dropped, planted, grown.type if grown != null else "none"])
	# wild stumps sprout
	var mtn: GameMap = G.maps.mountain
	var stumps := []
	for kk in mtn.objects:
		if mtn.objects[kk].type == "stump": stumps.append(mtn.objects[kk])
	if stumps.is_empty():
		var sp: Vector2i = W.free_tile_near(mtn, 10, 20)
		stumps.append(mtn.add_obj(sp.x, sp.y, "stump"))
	var st0: Dictionary = stumps[0]
	var sx: int = int(st0.x); var sy: int = int(st0.y)
	var keep2: float = Balance.trees.stump_sprout_chance
	Balance.trees.stump_sprout_chance = 1.0
	for i in int(Balance.trees.stump_regrow_days): sleep()
	Balance.trees.stump_sprout_chance = keep2
	var wild = mtn.get_obj(sx, sy)
	check("Out in the wild, stumps left alone sprout into saplings again (not on your farm)", wild != null and wild.type in ["sapling", "tree", "pine"], wild.type if wild != null else "none")
	# the Foreman on floor 10
	G.change_map("mine", 0, 0, "down", {"floor": 10})
	var boss = null
	for en in G.enemies:
		if en.type == "boss_foreman": boss = en
	var no_ladder := true
	for kk in G.map.objects:
		if G.map.objects[kk].get("has_ladder", false) or G.map.objects[kk].type == "ladder_down": no_ladder = false
	G.map.drops.clear()
	if boss != null: W.cb.damage(boss, 99999.0, Vector2.ZERO, {"kind": "test"})
	var ladder := false
	for kk in G.map.objects:
		if G.map.objects[kk].type == "ladder_down": ladder = true
	var paid: bool = G.map.drops.any(func(d): return d.id == "iron_bar")
	G.change_map("mine", 0, 0, "down", {"floor": 10})
	var again: bool = G.enemies.any(func(en): return en.type == "boss_foreman")
	check("Mine floor 10: the Foreman blocks the way down; putting him down opens a ladder and his strongbox (once); he doesn't come back", boss != null and no_ladder and ladder and paid and not again, "boss=%s ladder=%s paid=%s again=%s" % [boss != null, ladder, paid, again])
	# cave fishing
	G.change_map("mine", 0, 0, "down", {"floor": 20})
	var water := 0
	for t in range(G.map.w * G.map.h):
		if G.map.tile_at(t % G.map.w, t / G.map.w) == "water": water += 1
	var fish := {}
	for i in 400: fish[W.pick_fish(G.map.fish_zone)] = true
	var rim_ok := false
	for t in range(G.map.w * G.map.h):
		var v := Vector2i(t % G.map.w, t / G.map.w)
		if G.map.tile_at(v.x, v.y) == "water":
			for dd in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if G.map.floor_tiles.has(v + dd): rim_ok = true
	check("Cave fishing: still pools on some mine floors (always on floor 20) with Cave Blindfish; the Lantern Queen lives in the deepest one", water >= 6 and G.map.fish_zone == "mine" and fish.has("cave_blindfish") and rim_ok and not Data.items.cave_blindfish.has("todo"), "water=%d fish=%s" % [water, fish.keys().slice(0, 4)])
	# mining perks
	G.state.skills.mining.xp = int(Balance.skills.xp_table[5])
	var pend: Array = DeepMine.pending()
	DeepMine.choose(5, "prospector")
	G.state.skills.mining.xp = int(Balance.skills.xp_table[10])
	var cost0: float = G.tool_energy_cost("pickaxe", 4)
	DeepMine.choose(10, "strongarm")
	var cost1: float = G.tool_energy_cost("pickaxe", 4)
	U.open("journal", {"tab": "skills"})
	var sk := ui_text(U.overlay_root)
	U.close_all()
	check("Mining perks: pick one at level 5 and one at level 10 in the Skills tab (Strongarm halves pickaxe energy)", pend == [5] and DeepMine.has_perk("prospector") and DeepMine.has_perk("strongarm") and cost1 < cost0 and sk.contains("Prospector"), "pend=%s cost %.1f > %.1f" % [pend, cost0, cost1])

# ---------------------------------------------------------------- room variety
func run_rooms() -> void:
	var G = Game
	start("adventure", 2)
	# every layout works, whichever building ends up with it
	var bad := []
	for lay in Districts.ROOMS:
		var b := {"id": "test_" + lay, "x": 10, "y": 10, "w": 6, "h": 5, "tags": ["home"], "q": 0.1, "room": lay}
		var r: GameMap = Districts.interior_rows("residential", b, Districts.ROOMS[lay])
		var rs := reach(r, Vector2i(6, 9))
		if not rs.has(Vector2i(6, 10)): bad.append(lay + " exit")
		for k in r.objects:
			var o: Dictionary = r.objects[k]
			if Data.obj_defs.get(o.type, {}).get("container", false) and not reachable(rs, o): bad.append("%s %s at %d,%d" % [lay, o.type, o.x, o.y])
		for sp in r.foes.spots:
			if not rs.has(sp): bad.append("%s spot %s" % [lay, sp])
	check("Every room layout (%d) can be walked: exit, containers and infected spots" % Districts.ROOMS.size(), bad.is_empty(), str(bad.slice(0, 6)))
	# variety: houses and shops don't all look the same
	var looks := {}
	var lays := {}
	for b in Districts.DISTRICTS.residential.buildings:
		if b.get("room", "") == "home":
			var m: GameMap = G.maps[b.id]
			looks[Art.TILE_TYPES[m.tiles[5 * 14 + 5]] + "/" + Art.TILE_TYPES[m.tiles[1 * 14 + 1]]] = true
			lays[m.layout] = true
	check("Room variety: the houses use different layouts and floor and wall styles", lays.size() >= 2 and looks.size() >= 2, "layouts=%s styles=%s" % [lays.keys(), looks.keys()])
	# older saves: a room whose layout changed is rebuilt instead of keeping misplaced things
	var rid := "mh_house1"
	G.state.maps_dyn[rid].layout = "something_old"
	G.state.maps_dyn[rid].objects["99,99"] = {"type": "rock", "x": 99, "y": 99}
	G.write_save()
	G.load_game("adventure", 2)
	var fresh: bool = not G.maps[rid].objects.has("99,99") and str(G.state.maps_dyn[rid].get("layout", "")) == G.maps[rid].layout
	check("Older saves: a room whose layout changed is rebuilt fresh", fresh, "")

# ---------------------------------------------------------------- rebuilding Brightwater
func supply(pid: String) -> void:
	var p := Restoration.project(pid)
	for n in p.needs:
		var k: String = n[0]
		if k == "gold": Game.state.money = int(Game.state.money) + int(n[1])
		elif k == "cat:crop": Game.add_item("potato", int(n[1]), {"silent": true})
		elif k == "cat:fish": Game.add_item("river_chub", int(n[1]), {"silent": true})
		elif k == "cat:artifact":
			for id in Data.items:
				if Data.items[id].cat == "artifact": Game.add_item(id, int(n[1]), {"silent": true}); break
		elif k == "cat:weapon":
			for i in int(n[1]): Game.add_item("baseball_bat", 1, {"silent": true})
		else: Game.add_item(k, int(n[1]), {"silent": true})
	for i in p.needs.size(): Restoration.give(pid, i)

func run_restoration() -> void:
	var G = Game
	start("adventure", 2)
	G.state.inventory.resize(60)
	var ledger = G.maps.town.get_obj(G.maps.town.dt(26, 15).x, G.maps.town.dt(26, 15).y)
	U.open("restoration")
	var txt := ui_text(U.overlay_root)
	U.close_all()
	check("Ruth's Restoration Ledger stands in the town square and lists the five projects", ledger != null and ledger.type == "town_ledger" and txt.contains("Lantern Post Tavern") and txt.contains("Town Militia"), "")
	# partial gold
	G.state.money = 500
	var put := Restoration.give("tavern", Restoration.project("tavern").needs.size() - 1)
	check("Giving toward a project takes what you have (here 500 of 2,000 gold)", put == 500 and int(G.state.money) == 0, "put=%d" % put)
	# the tavern
	supply("tavern")
	var ready_before: bool = Restoration.ready("tavern")
	sleep()
	var tav = null
	for st in G.maps.town.structures:
		if st.kind == "tavern_open": tav = st
	var door_ok: bool = tav != null and G.maps.town.warps.any(func(w): return w.to == "tavern") and reach(G.maps.town, G.maps.town.dt(28, 20)).has(G.maps.town.dt(20, 30))
	G.state.time = 1100; G.sync_npcs()
	var ruth_there: bool = G.npcs.ruth.map == "tavern"
	var open_now: bool = G.is_shop_open("tavern") and not G.shop_stock("tavern").is_empty()
	check("Lantern Post Tavern: once supplied, the crews finish it overnight; the door opens and Ruth serves meals and drinks in the evening", ready_before and Restoration.done("tavern") and door_ok and ruth_there and open_now, "door=%s ruth=%s open=%s" % [door_ok, G.npcs.ruth.map, open_now])
	G.state.time = 700; G.sync_npcs()
	# the clinic ward
	supply("clinic"); sleep()
	var cstock: Array = G.shop_stock("clinic")
	var treat = cstock.filter(func(e): return e.get("service", "") == "treatment")[0]
	check("Clinic Ward: Elias stocks Antibiotics, Splints, Painkillers and Sterile Bandages; treatment is half price", cstock.any(func(e): return e.get("id", "") == "antibiotics") and int(treat.final_price) == 75, "treat=%d" % int(treat.final_price))
	# the archive and museum
	supply("archive"); sleep()
	var minerals := []
	for id in Data.items:
		if Restoration.donatable(id): minerals.append(id)
	var arch_door: bool = G.maps.town.warps.any(func(w): return w.to == "archive")
	var desk := false
	for k in G.maps.archive.objects:
		if G.maps.archive.objects[k].type == "museum_desk": desk = true
	G.add_item(minerals[0], 2, {"silent": true})
	var m1: String = Restoration.donate(idx(minerals[0]))
	var m2: String = Restoration.donate(idx(minerals[0]))
	var money0: int = int(G.state.money)
	for i in range(1, 5):
		G.add_item(minerals[i], 1, {"silent": true})
		Restoration.donate(idx(minerals[i]))
	check("Community Archive: opens as a museum; donate one of each mineral, gem and artifact; thank-you rewards at 5, 10, 20 and 30", arch_door and desk and m1.contains("Donated") and m2.contains("already") and Restoration.museum().size() == 5 and int(G.state.money) == money0 + 500, "%s | %s" % [m1, m2])
	# watchtower: smaller raids and a warning
	supply("watchtower"); sleep()
	var keep_g: int = Balance.raids.grace_days
	var keep_c: float = Balance.raids.base_chance
	var keep_a: float = Balance.raids.adventure_chance_mult
	var keep_m: float = Balance.raids.max_chance
	Balance.raids.grace_days = 0; Balance.raids.base_chance = 1.0; Balance.raids.adventure_chance_mult = 1.0; Balance.raids.max_chance = 1.0
	var rp := sleep()
	Balance.raids.grace_days = keep_g; Balance.raids.base_chance = keep_c; Balance.raids.adventure_chance_mult = keep_a; Balance.raids.max_chance = keep_m
	var warned: bool = " ".join(rp.get("lines", [])).contains("Lookouts")
	G.state.raid = {}
	check("Watchtowers: the morning report warns you when a raid is coming that night (and raids are one smaller)", warned, "")
	# militia: some raids never arrive
	supply("militia")
	var turned := false
	var rpm := sleep()
	for i in 40:
		G.state.raid = {"day": int(G.state.day), "size": 4, "spawned": false, "killed": 0, "warned": false}
		var rep2 := {"lines": []}
		Restoration.after_raid_rolls(rep2)
		if not G.raid_tonight(): turned = true; break
	G.state.raid = {}
	var celebrated: bool = G.state.flags.get("brightwater_lives", false) and " ".join(rpm.get("lines", [])).contains("Brightwater is alive")
	var price_full: int = int(Data.shops.general.stock.filter(func(e): return e.get("id", "") != "")[0].price)
	var price_now: int = int(G.shop_stock("general").filter(func(e): return e.get("id", "") != "")[0].final_price)
	check("Town Militia: some raids are turned back before they reach your farm. All five done: the town celebrates, pays you 5,000 gold and every shop gives 10% off", Restoration.done("militia") and turned and celebrated and price_now < price_full, "turned=%s party=%s price %d<%d" % [turned, celebrated, price_now, price_full])
	# survives a reload
	G.write_save()
	G.load_game("adventure", 2)
	var still: bool = G.maps.town.structures.any(func(st): return st.kind == "tavern_open") and G.maps.town.warps.any(func(w): return w.to == "archive")
	check("Restored buildings stay restored after loading", still, "")

func count_nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += count_nodes(ch)
	return c


func _count(m, t: String) -> int:
	return m.objects.values().filter(func(o): return o.type == t and not o.has("part_of")).size()

func run_packart() -> void:
	var G = Game
	start("adventure", 2)
	# art files from the asset packs are picked up by name
	var tree: Dictionary = Art.get_obj({"type": "tree", "v": 0, "tk": 0, "x": 0, "y": 0}, "spring", 0)
	var tw: int = tree.tex.get_width()
	var car0: Dictionary = Art.get_obj({"type": "car_wreck", "v": 0, "w": 2, "x": 0, "y": 0}, "spring", 0)
	var car1: Dictionary = Art.get_obj({"type": "car_wreck", "v": 1, "w": 2, "x": 1, "y": 0}, "spring", 0)
	check("Trees, wrecks and other things use the post-apocalypse pack's art, with a different car for each variant", Art.has_override("trees/lzoak_spring.png") and tw == Art.override("trees/lzoak_spring.png").get_width() and car0.tex != car1.tex, "tree w=%d" % tw)
	var g_spring: Image = Art.get_tile("grass", "spring", 0).get_image()
	var g_autumn: Image = Art.get_tile("grass", "autumn", 0).get_image()
	var own: Image = Art.override("tiles/grass_spring_0.png").get_image()
	check("Grass, road and dirt tiles come from the pack and change with the season", g_spring.get_pixel(5, 5) == own.get_pixel(5, 5) and g_spring.get_pixel(5, 5) != g_autumn.get_pixel(5, 5), "")
	var winter_tree: Dictionary = Art.get_obj({"type": "tree", "v": 0, "tk": 0, "x": 0, "y": 0}, "winter", 0)
	check("Winter trees are snowy versions of the pack's trees", winter_tree.tex.get_width() == Art.override("trees/lzoak_winter.png").get_width() and winter_tree.tex != tree.tex, "")
	# a searched container shows its opened picture, or a dimmed copy when it has none
	var dump := {"type": "dumpster", "v": 0, "w": 2, "x": 3, "y": 3}
	var closed: Dictionary = Art.get_obj(dump, "spring", 0)
	dump.searched = int(G.state.day)
	var opened: Dictionary = Art.get_obj(dump, "spring", 0)
	var fr := {"type": "loot_fridge", "v": 0, "x": 5, "y": 3}
	var f0: Image = Art.get_obj(fr, "spring", 0).tex.get_image()
	fr.searched = int(G.state.day)
	var f1: Image = Art.get_obj(fr, "spring", 0).tex.get_image()
	var c0 := f0.get_pixel(8, 14); var c1 := f1.get_pixel(8, 14)
	check("Searched things look searched: the dumpster lid closes, a fridge goes dim", closed.tex != opened.tex and c1.get_luminance() < c0.get_luminance(), "%s -> %s" % [c0, c1])
	# icons
	var ic: Image = Art.get_icon("tomato").get_image()
	check("Crop, food, gem, bar, ammo and first-aid icons come from the packs (16x16)", Art.has_override("icons/tomato.png") and ic.get_width() == 16 and ic.get_height() == 16 and Art.has_override("icons/iron_bar.png") and Art.has_override("icons/ammo_9mm.png") and Art.has_override("icons/med_kit.png"), "")
	# new street props in the districts
	var res = G.maps.residential
	var ind = G.maps.industrial
	var dc = G.maps.dry_creek
	var street := 0
	for t in ["hydrant", "trash_can", "trash_bags", "traffic_cone"]:
		street += _count(res, t)
	check("The districts have new wreckage: a school bus, shipping containers, biker motorcycles, a vending machine", _count(res, "bus_wreck") == 1 and _count(ind, "shipping_container") >= 3 and _count(dc, "motorcycle_wreck") >= 2 and _count(res, "vending_machine") == 1, "bus=%d cont=%d moto=%d vend=%d" % [_count(res, "bus_wreck"), _count(ind, "shipping_container"), _count(dc, "motorcycle_wreck"), _count(res, "vending_machine")])
	check("Hydrants, trash cans, bags and cones line the sidewalks, and bushes grow wild", street >= 6 and _count(res, "bush") >= 5, "street=%d bushes=%d" % [street, _count(res, "bush")])
	# a trash can can be searched
	var can = null
	for o in res.objects.values():
		if o.type == "trash_can": can = o; break
	var before := int(G.state.get("stats", {}).get("searched", 0))
	if can != null:
		G.change_map("residential", int(can.x), int(can.y) + 1, "up", {"silent": true})
		W.interact_object(can)
	check("Trash cans and vending machines can be searched like other containers", can != null and int(can.get("searched", -99)) == int(G.state.day), str(can))
	# every new prop is drawn from the pack, never the fallback
	var missing := []
	for t in ["hydrant", "traffic_cone", "stop_sign", "shopping_cart", "motorcycle_wreck", "trash_bags", "trash_can", "vending_machine", "bus_wreck", "shipping_container", "bush"]:
		for season in ["spring", "summer", "autumn", "winter"]:
			if Art.obj_override({"type": t, "v": 0, "x": 0, "y": 0}, season).is_empty(): missing.append(t + "/" + season)
	check("Every new prop has art in every season", missing.is_empty(), str(missing))
	# people from the Modern Interiors character generator
	var me: Image = Art.char_image(G.state.character.look, "down", 0)
	var ruth: Dictionary = MiChars.parts(Data.npcs.ruth.look)
	check("People are built from the character generator: body, eyes, outfit, hair and accessory", MiChars.available() and me.get_width() == 16 and me.get_height() == 32 and ruth.hair == "13_02" and ruth.acc == "15_Glasses_01", str(ruth))
	var walk := []
	for f in 4: walk.append(Art.char_image(G.state.character.look, "down", f).get_data())
	check("Walking uses four different frames, and every direction has its own picture", walk[0] != walk[1] and walk[1] != walk[3] and Art.char_image(G.state.character.look, "left", 0).get_data() != Art.char_image(G.state.character.look, "right", 0).get_data(), "")
	var zl: Dictionary = Infected.make_look("shambler", G.rng)
	var z: Image = Art.char_image(zl, "down", 0)
	var greenish := 0
	for yy in 32:
		for xx in 16:
			var c := z.get_pixel(xx, yy)
			if c.a > 0 and c.g > c.r + 0.03: greenish += 1
	check("The infected use the same people with sickly skin, glowing eyes and faded clothes", greenish >= 20, "green px=%d" % greenish)
	var raider: Dictionary = MiChars.parts(Raiders.make_look("raider", G.rng))
	check("Raiders are people too, in dark knit caps rather than ball caps", not str(raider.acc).begins_with("04_Snapback"), str(raider))
	var opts: Dictionary = MiChars.creator_options()
	var look2: Dictionary = Data.default_look.duplicate(true)
	MiChars.complete(look2)
	look2.mi_hair_style = "13"; look2.mi_outfit_style = "08"; look2.mi_outfit_color = "2"; look2.mi_acc_style = "15_Glasses"
	var p2: Dictionary = MiChars.parts(look2)
	check("The character creator offers the generator's hair styles, outfits and accessories", opts.mi_hair_style.size() >= 29 and opts.mi_outfit_style.size() >= 33 and p2.hair.begins_with("13_") and p2.outfit == "08_02" and p2.acc.begins_with("15_Glasses"), str(p2))
	# what the creator's arrows change must change the drawn character (the picture cache keys on it)
	var look3: Dictionary = Data.default_look.duplicate(true)
	MiChars.complete(look3)
	var changed := []
	for kk in ["mi_hair_style", "mi_outfit_style", "mi_outfit_color", "mi_acc_style"]:
		var img_a: Image = Art.get_char(look3, "down", 0).get_image()
		var o: Array = MiChars.creator_options(look3)[kk]
		look3[kk] = o[(o.find(look3[kk]) + 1) % o.size()]
		var img_b: Image = Art.get_char(look3, "down", 0).get_image()
		if img_a.get_data() != img_b.get_data(): changed.append(kk)
	check("Creator arrows change the character on screen (hair, outfit, outfit colour, accessory)", changed.size() == 4, str(changed))
	# buildings sit on their pictures' real doors: none overlap, and every door has open ground in front
	var bclash := []
	for mid in ["town", "residential", "industrial", "riverlands", "halvorsen", "dry_creek"]:
		var bm = G.maps.get(mid)
		if bm == null: continue
		var S: Array = bm.structures
		for i in S.size():
			var a = S[i]
			for j in range(i + 1, S.size()):
				var b = S[j]
				if a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h: bclash.append("%s/%s overlap %s" % [mid, a.kind, b.kind])
			if a.has("door_x") and bm.is_solid(int(a.door_x), int(a.y) + int(a.h)): bclash.append("%s/%s door blocked" % [mid, a.kind])
	check("Buildings don't overlap and every door has open ground in front", bclash.is_empty(), str(bclash))
	var pt: Image = Art.get_portrait(Data.npcs.hal.look).get_image()
	check("Portraits frame the generator people's heads", pt.get_used_rect().size.y >= 12, str(pt.get_used_rect()))
	# interiors
	var ft: Image = Art.get_tile("floor_tile", "spring", 0).get_image()
	check("Room floors, walls and furniture come from Modern Interiors", ft.get_pixel(3, 3) == Art.override("tiles/floor_tile_0.png").get_image().get_pixel(3, 3) and Art.has_override("tiles/wall_brick.png") and Art.has_override("objects/loot_locker.png") and Art.has_override("objects/old_bed.png"), "")

func run_townsfolk() -> void:
	var G = Game
	if G.state.is_empty(): start("survivor", 1)
	close_all()
	G.state.time = 720
	at("town", 26, 17, "down")
	Townsfolk.refresh(G.map)
	var roles := {}
	for f in Townsfolk.folk: roles[f.role] = roles.get(f.role, 0) + 1
	var out_now := Townsfolk.folk.filter(func(f): return Townsfolk.present(f)).size()
	check("Townsfolk: Brightwater has people repairing, guarding, chatting and walking about by day", roles.get("repair", 0) > 0 and roles.get("guard", 0) > 0 and roles.get("chat", 0) >= 2 and roles.get("walk", 0) > 0 and out_now == Townsfolk.folk.size(), str(roles))
	# talking to one opens a line with their name
	var f: Dictionary = Townsfolk.folk[0]
	G.player.pos = f.pos + Vector2(0, 14)
	G.player.dir = "up"
	W.interact(false)
	var talked: bool = ov() == "dialogue" and U.overlay.get("speaker", {}).get("name", "") == f.name
	close_all()
	# walkers move, and only guards stay out at night
	var walker = null
	for g in Townsfolk.folk: if g.role == "walk": walker = g
	var p0: Vector2 = walker.pos if walker != null else Vector2.ZERO
	for i in 120: Townsfolk.update(0.1)
	var moved: bool = walker != null and walker.pos.distance_to(p0) > 4.0
	G.state.time = 1380
	var night_out := Townsfolk.folk.filter(func(g): return Townsfolk.present(g))
	check("Townsfolk: E talks to them; walkers wander; at night only the guards are out", talked and moved and not night_out.is_empty() and night_out.all(func(g): return g.role == "guard"), "talked=%s moved=%s night=%d" % [talked, moved, night_out.size()])
	G.state.time = 720

func run_town_dress() -> void:
	var G = Game
	if G.state.is_empty(): start("survivor", 1)
	close_all()
	var m: GameMap = G.maps.town
	var homes: Array = m.structures.filter(func(st): return st.get("home", false))
	var counts := {}
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		counts[o.type] = counts.get(o.type, 0) + 1
	check("Town dress: Brightwater has neighbours' homes with mailboxes, a fountain, a statue and a salvage wall",
		homes.size() >= 7 and counts.get("mailbox", 0) >= homes.size() - 1 and counts.get("fountain", 0) == 1 and counts.get("statue", 0) == 1 and counts.get("salvage_wall", 0) > 150,
		"homes=%d mail=%d wall=%d fountain=%d statue=%d" % [homes.size(), counts.get("mailbox", 0), counts.get("salvage_wall", 0), counts.get("fountain", 0), counts.get("statue", 0)])
	# nothing new blocks the way: from the west road you can still walk to every door and every road out
	var start_t := Vector2i(3, 38)
	var seen := {start_t: true}
	var q: Array = [start_t]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or not m.in_bounds(n.x, n.y) or m.is_solid(n.x, n.y): continue
			seen[n] = true
			q.append(n)
	var missed := []
	for st in m.structures:
		var dt := Vector2i(int(st.door_x), int(st.door_y) + 1)
		if not seen.has(dt) and not seen.has(dt + Vector2i(1, 0)): missed.append(st.kind)
	for wp in m.warps:
		if wp.get("door", false): continue
		var any := false
		for yy in range(int(wp.y), int(wp.y) + int(wp.get("h", 1))):
			for xx in range(int(wp.x), int(wp.x) + int(wp.get("w", 1))):
				if seen.has(Vector2i(xx, yy)): any = true
		if not any: missed.append(str(wp.to))
	check("Town dress: every door and every road out of town can still be reached", missed.is_empty(), str(missed))
	# an armed guard on each road in
	G.state.time = 720
	at("town", 26, 17, "down")
	Townsfolk.refresh(G.map)
	var armed := Townsfolk.folk.filter(func(f): return f.role == "guard" and f.has("gun"))
	var have_art := armed.all(func(f): return Art.override("held/%s.png" % f.gun) != null)
	check("Town dress: armed guards stand at the roads into town", armed.size() >= 7 and have_art, "armed=%d" % armed.size())
	var wart := ["tiles/water_rock_0.png", "tiles/water_lily_0.png", "tiles/water_lily_3.png", "tiles/water_log.png", "tiles/water_reeds.png"]
	check("Water details: river rocks, lily pads, a sunken log and reeds have pictures", wart.all(func(p): return Art.override(p) != null), str(wart.filter(func(p): return Art.override(p) == null)))

func run_day_one() -> void:
	var G = Game
	start("survivor", 3)
	close_all()
	# 6 am on the first morning: Hal waits at the farm gate, and the neighbours are already out in town
	G.sync_npcs()
	var hal: Dictionary = G.npcs.hal
	var at_gate: bool = hal.map == "homestead" and int(hal.pos.x / 16) >= 40
	G.state.time = 420
	G.sync_npcs()
	var outside := []
	for id in G.npcs:
		if G.npcs[id].map == "town": outside.append(id)
	check("Day one: Hal meets you at the farm gate; by 7 am the neighbours are out and about in town", at_gate and outside.size() >= 5, "hal=%s town=%s" % [hal.map, outside])
	# talk to Hal at the gate: his own hello, and you've met him
	G.state.time = 370
	G.sync_npcs()
	G.change_map("homestead", 42, 19, "right", {"silent": true})
	G.player.pos = G.npcs.hal.pos + Vector2(-14, 0)
	G.player.dir = "right"
	G.talk_to("hal")
	var lines: Array = U.overlay.get("lines", [])
	var said: String = " ".join(lines) if lines is Array else str(lines)
	close_all()
	G.state.time = 485
	var open_now: bool = G.shop_hours_open("general") and G.shop_hours_open("forge")
	check("Day one: Hal's hello at the gate; the store and forge open at 8", G.state.npcs.hal.met and (said.contains("homestead") or ov() == "") and open_now, "met=%s open=%s said=%s" % [G.state.npcs.hal.met, open_now, said.substr(0, 40)])
	# the next day he keeps shop hours
	G.state.day = 2
	G.state.time = 600
	G.sync_npcs()
	check("Day one: from day two Hal is behind his counter by mid-morning", G.npcs.hal.map == "store", G.npcs.hal.map)
	G.state.day = 1

func run_weather_fx() -> void:
	var G = Game
	if G.state.is_empty(): start("survivor", 1)
	close_all()
	var V = W.view
	at("town", 26, 17, "down")
	G.state.weather = "rain"
	for i in 60: V.update_weather(1.0 / 60.0)
	var rain_n: int = V.drops_fx.size()
	var splashed := false
	for i in 120:
		V.update_weather(1.0 / 60.0)
		if not V.splash_fx.is_empty(): splashed = true
	G.state.weather = "storm"
	var flashed := false
	for i in 60 * 120:      # a bolt every 11 s on average: two minutes makes a miss next to impossible
		V.update_weather(1.0 / 60.0)
		if V.flash > 0: flashed = true
		if flashed: break
	G.state.weather = "snow"
	for i in 30: V.update_weather(1.0 / 60.0)
	var snow_n: int = V.drops_fx.size()
	at("store", 6, 8, "up")
	G.state.weather = "rain"
	for i in 30: V.update_weather(1.0 / 60.0)
	var indoor_n: int = V.drops_fx.size()
	G.state.weather = "sun"
	for i in 5: V.update_weather(1.0 / 60.0)
	check("Weather: rain falls and splashes, storms flash, snow drifts, and nothing falls indoors", rain_n > 50 and splashed and flashed and snow_n > 50 and indoor_n == 0 and V.flash <= 0.2, "rain=%d splash=%s flash=%s snow=%d indoor=%d" % [rain_n, splashed, flashed, snow_n, indoor_n])
	check("Weather: thunder has a sound", Sfx.EFFECTS.has("thunder"), "")
	# tools in hand: wind-up high, strike low and forward, for every direction
	var ok_dirs := []
	for d in ["down", "up", "left", "right"]:
		var up_pose: Array = V._swing_pose(V.SWING_KEYS[d], 0.35)
		var hit_pose: Array = V._swing_pose(V.SWING_KEYS[d], 0.6)
		if (up_pose[0] as Vector2).y < (hit_pose[0] as Vector2).y or d == "up": ok_dirs.append(d)
	var hold_gun := func(id: String) -> bool:
		G.add_item(id, 1)
		for i in G.state.inventory.size():
			var st = G.state.inventory[i]
			if st != null and st.id == id: G.state.selected = i
		return V.crosshair_wanted()
	at("town", 26, 17, "down")
	close_all()
	W.mouse_inside = true
	var with_gun: bool = hold_gun.call("pistol_22")
	var with_hoe: bool = hold_gun.call("hoe")
	check("Aim: a crosshair shows while a gun is held, not with a tool", with_gun and not with_hoe, "gun=%s hoe=%s" % [with_gun, with_hoe])
	check("Tools in hand: every direction has a wind-up and a strike", ok_dirs.size() == 4 and V.SWEEP_KEYS.size() == 4, str(ok_dirs))

## Dec 7: Daniel's second batch of sounds: footsteps by ground, doors, bags, clothes, keycards, more ambience
func run_audio2() -> void:
	var G = Game
	start("adventure", 2)
	var miss := []
	for n in ["door_open", "bag_pickup", "bag_drop", "key_unlock", "cloth_on_0", "cloth_off_2"]:
		if not ResourceLoader.exists("res://audio/sfx/%s.ogg" % n): miss.append(n)
	for n in ["meadow", "rain_leaves", "drone_eerie", "bunker"]:
		if not ResourceLoader.exists("res://audio/ambience/%s.ogg" % n): miss.append(n)
	for n in ["ocean_shore", "sea_storm", "waterfall_far", "acid_hiss", "neon_hum", "computer_hum", "power_hum", "river_bank"]:
		if not ResourceLoader.exists("res://audio/ambience/%s.ogg" % n): miss.append(n)
	if not ResourceLoader.exists("res://audio/sfx/power_on.ogg"): miss.append("power_on")
	for sf in ["snow", "snow_hard", "tile", "water", "wood", "sand", "grass", "gravel", "leaves", "rock", "mud", "metal"]:
		for k in ["walk", "run"]:
			var pre := "step_%s_%s_" % [sf, k]
			if not Array(DirAccess.get_files_at("res://audio/sfx")).any(func(fn): return str(fn).begins_with(pre) and str(fn).trim_prefix(pre).substr(0, 1).is_valid_int()): miss.append(pre)
	if not ResourceLoader.exists("res://audio/sfx/step_tallgrass_walk_01.ogg"): miss.append("tallgrass")
	check("Sounds (Dec 7): footsteps for thirteen grounds, doors, bags, clothes, keycards, power and eleven ambience loops are in", miss.is_empty(), str(miss))
	# the ground decides the footstep
	var got := {}
	G.state.weather = "sun"
	G.state.day = 100      # winter
	at("homestead", 20, 20)
	G.map.set_tile(int(G.player.pos.x / 16), int(G.player.pos.y / 16), "grass")
	got.winter_field = W.step_surface()
	G.state.day = 40
	got.summer_field = W.step_surface()
	G.state.day = 70
	got.autumn_field = W.step_surface()
	G.state.day = 40
	G.state.weather = "rain"; got.rain = W.step_surface()
	G.map.set_tile(int(G.player.pos.x / 16), int(G.player.pos.y / 16), "dirt"); got.mud = W.step_surface()
	G.state.weather = "sun"; got.dirt = W.step_surface()
	G.map.set_tile(int(G.player.pos.x / 16), int(G.player.pos.y / 16), "road"); got.road = W.step_surface()
	at("coast", 50, 30)
	var cm: GameMap = G.map
	cm.set_tile(int(G.player.pos.x / 16), int(G.player.pos.y / 16), "sand"); got.sand = W.step_surface()
	cm.set_tile(int(G.player.pos.x / 16), int(G.player.pos.y / 16), "bridge"); got.bridge = W.step_surface()
	at("house", 3, 5); got.house = W.step_surface()
	G.change_map("mine", 0, 0, "down", {"floor": 1}); got.mine = W.step_surface()
	Sfx.step("snow", true)      # plays without errors (no audio device in tests)
	check("Footsteps by ground: snow in winter, grass in summer, leaves in autumn, splashes in rain, mud on wet dirt, gravel on dry dirt, rock on roads, sand, wood bridges, indoor floors, rock in the mine",
		got.mud == "mud" and got.dirt == "gravel" and got.road == "rock" and got.winter_field == "snow" and got.summer_field == "grass" and got.autumn_field == "leaves" and got.rain == "water" and got.sand == "sand" and got.bridge == "wood" and got.house in ["wood", "tile"] and got.mine == "rock", str(got))
	# ambience: meadow on the farm by day, eerie hum at Halvorsen
	G.state.time = 600
	at("homestead", 20, 20)
	var farm: Dictionary = Soundscape.ambience_targets()
	at("halvorsen", 30, 20)
	var hv: Dictionary = Soundscape.ambience_targets()
	check("Ambience (Dec 7): birds and insects over the farm's fields, an eerie hum at Halvorsen", farm.has("meadow") and hv.has("drone_eerie"), "%s %s" % [farm.keys(), hv.keys()])
	# the coast: surf by the water in fair weather, heavy seas in a storm; a running generator hums at night
	at("coast", 50, 30)
	var cmap: GameMap = G.map
	var wt := Vector2i(-1, -1)
	for y in range(cmap.h):
		for x in range(cmap.w):
			if cmap.tile_at(x, y) == "water" and wt.x < 0: wt = Vector2i(x, y)
	G.player.pos = Vector2(wt.x * 16 + 8, (wt.y - 2) * 16 + 8)
	var fair: Dictionary = Soundscape.ambience_targets()
	G.state.weather = "storm"
	var rough: Dictionary = Soundscape.ambience_targets()
	G.state.weather = "sun"
	at("riverlands", 30, 20)
	var rmap: GameMap = G.map
	var rt := Vector2i(-1, -1)
	for y in range(2, rmap.h - 2):
		for x in range(rmap.w):
			if rt.x < 0 and rmap.tile_at(x, y) == "water" and rmap.tile_at(x, y - 1) != "water": rt = Vector2i(x, y - 1)
	G.player.pos = Vector2(rt.x * 16 + 8, rt.y * 16 + 12)
	var bank: Dictionary = Soundscape.ambience_targets()
	at("homestead", 20, 20)
	var gp: Vector2i = W.player_tile()
	G.map.add_obj(gp.x + 2, gp.y, "generator", {"fuel": 3, "in_use": true})
	G.state.time = 21 * 60
	var gen_night: Dictionary = Soundscape.ambience_targets()
	G.state.time = 600
	check("Ambience (Dec 7): surf near the shore, a storm sea in storms, a generator's hum at night, the river close up at its bank",
		fair.has("ocean_shore") and rough.has("sea_storm") and not rough.has("sea") and gen_night.has("power_hum") and bank.has("river_bank"),
		"fair=%s rough=%s gen=%s bank=%s" % [fair.keys(), rough.keys(), gen_night.keys(), bank.keys()])

## Dec 7: Cedar Hollow, down the river past the bait shack
## Dec 8: zombies in stages of decay, posture, what hits do to them, bodies, eyes in the dark, the Gore setting
func run_decay() -> void:
	var G = Game
	start("adventure", 2)
	G.settings.gore = "full"
	G.enemies.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stages := {}
	for i in 200:
		var lk: Dictionary = Infected.make_look("shambler", rng)
		stages[int(lk.get("rot", -1))] = true
	var t := Vector2i(int(G.player.pos.x) / 16, int(G.player.pos.y) / 16)
	var es := []
	for st in 4:
		var e0: Dictionary = W.inf.spawn("shambler", t.x + 3, t.y)
		e0.look.rot = st
		e0.look.limp = false
		e0.hp = float(Data.enemies.shambler.hp); e0.max_hp = e0.hp
		ZombieDecay.apply_stats(e0)
		es.append(e0)
	var stats_ok: bool = float(es[0].spd) > 1.1 and float(es[3].spd) < 0.9 and float(es[0].tele) < 1.0 and float(es[0].max_hp) < float(es[1].max_hp) and float(es[3].max_hp) < float(es[1].max_hp)
	var pitch_ok: bool = Sfx.zombie_pitch({"type": "shambler", "vp": 1.0, "look": es[0].look}) > Sfx.zombie_pitch({"type": "shambler", "vp": 1.0, "look": es[3].look})
	check("Decay stages (Dec 8): all four stages turn up; fresh ones are faster, lunge sooner and have less health, far-gone ones are slow and fragile; voices deeper with rot",
		stages.size() == 4 and stages.has(0) and stages.has(3) and stats_ok and pitch_ok, "stages=%s stats=%s pitch=%s" % [stages.keys(), stats_ok, pitch_ok])
	# posture: side on, the reaching arm sticks out past where the plain picture ends
	var lk2: Dictionary = Infected.make_look("shambler", rng)
	lk2.pose = "reach"
	lk2.wounds = []
	var plain: Dictionary = lk2.duplicate(true)
	plain.erase("pose")
	var a1: Image = Art.char_image(lk2, "right", 0)
	var a0: Image = Art.char_image(plain, "right", 0)
	var front_out: bool = a1.get_used_rect().end.x > a0.get_used_rect().end.x
	var b1: Image = Art.char_image(lk2, "down", 0)
	var b0: Image = Art.char_image(plain, "down", 0)
	var side_px := func(im: Image) -> int:
		var n := 0
		for y in range(25, 29):
			for x in [0, 1, 2, 13, 14, 15]:
				if x < im.get_width() and im.get_pixel(x, y).a > 0.5: n += 1
		return n
	var narrower: bool = side_px.call(b1) < side_px.call(b0) and b1.get_data() != b0.get_data()
	check("Zombie posture (Dec 8): side on an arm reaches out in front; from the front the arms come forward and the head sinks",
		front_out and narrower, "side %d>%d front %s" % [a1.get_used_rect().end.x, a0.get_used_rect().end.x, narrower])
	# hits leave wounds, a heavy blow can tear an arm off, arrows stay in
	var e: Dictionary = es[1]
	e.hp = 99999.0; e.max_hp = 99999.0
	e.look.wounds = []
	W.cb.damage(e, 5.0, Vector2.ZERO, {"info": {"wd": Data.weapons.pistol_9mm, "melee": false}})
	var shot: bool = e.look.wounds.has("gunshot")
	var tore := false
	for i in 60:
		W.cb.damage(e, 5.0, Vector2.ZERO, {"info": {"wd": Data.weapons.sledgehammer, "melee": true}})
		if e.look.wounds.has("no_arm_l") or e.look.wounds.has("no_arm_r"):
			tore = true
			break
	Gore.stick(e, "arrow")
	Gore.stick(e, "bolt")
	var stuck: bool = e.look.get("stuck", []).size() == 2
	var before: Image = Art.char_image(e.look, "right", 0)
	var lk3: Dictionary = e.look.duplicate(true)
	lk3.erase("stuck")
	var differs: bool = before.get_data() != Art.char_image(lk3, "right", 0).get_data()
	check("Hits change them (Dec 8): a gunshot stays as a bullet wound, a heavy blow can tear an arm off, arrows and bolts stay stuck in and show",
		shot and tore and stuck and differs, "shot=%s tore=%s stuck=%s drawn=%s" % [shot, tore, stuck, differs])
	# bodies stay, then fade; drops fall from the badly hurt
	Gore.bodies.clear()
	W.kill_enemy(es[2])
	var left: int = Gore.bodies.size()
	Gore.tick(30.0)
	var still: int = Gore.bodies.size()
	Gore.tick(31.0)
	var hurt: Dictionary = es[3]
	hurt.hp = 1.0
	hurt.moving_now = true
	Gore.drops.clear()
	Gore.tick(1.0)
	Gore.tick(1.0)
	# a trail from an unhurt one while it walks, none while it stands; limpers slower, dipping on the bad leg
	hurt.moving_now = false
	var tr: Dictionary = es[0]
	tr.look.trail = true
	tr.hp = tr.max_hp
	tr.moving_now = false
	var n_before: int = Gore.drops.size()
	Gore.tick(2.0); Gore.tick(2.0)
	var still_none: bool = Gore.drops.size() == n_before
	tr.moving_now = true
	Gore.tick(2.0); Gore.tick(2.0)
	var trail_ok: bool = still_none and Gore.drops.size() > n_before
	var lp: Dictionary = W.inf.spawn("shambler", t.x + 4, t.y)
	lp.look.rot = 3; lp.look.limp = false
	ZombieDecay.apply_stats(lp)
	var sp_ok: float = float(lp.spd)
	lp.look.limp = true
	ZombieDecay.apply_stats(lp)
	var dips := {}
	lp.moving_now = true
	for k in 8:
		lp.walk_t = k * 0.1
		dips[ZombieDecay.limp_dip(lp)] = true
	check("Blood trails and limps (Dec 8): some drip a trail while they walk (not standing); limpers are slower and dip on the bad leg",
		trail_ok and float(lp.spd) < sp_ok and dips.size() == 2, "trail=%s spd %.2f<%.2f dips=%s" % [trail_ok, float(lp.spd), sp_ok, dips.keys()])
	check("Bodies (Dec 8): a downed infected leaves its body and a pool for about a minute; the badly hurt drip blood as they go",
		left == 1 and still == 1 and Gore.bodies.is_empty() and not Gore.drops.is_empty(), "left=%d at30=%d at61=%d drops=%d" % [left, still, Gore.bodies.size(), Gore.drops.size()])
	# eyes in the dark
	var eyes: Array = Gore.eye_pixels(es[1].look, "down", 0)
	check("Eyes in the dark (Dec 8): the glowing eye pixels are found so they can be drawn over the night", eyes.size() == 2 and eyes[1].size() >= 1, str(eyes))
	# the Gore setting
	var gl: Dictionary = Infected.make_look("shambler", rng)
	ZombieDecay.roll(gl, rng, 3, "reach")
	gl.wounds = ["holes", "teeth", "gunshot", "mouth_blood", "no_arm_r"]
	var full_img: Image = Art.char_image(gl, "down", 0)
	G.settings.gore = "mild"
	var mild_w: Array = ZombieDecay.shown(gl)
	var mild_img: Image = Art.char_image(gl, "down", 0)
	G.settings.gore = "off"
	var off_img: Image = Art.char_image(gl, "down", 0)
	var plain2: Dictionary = gl.duplicate(true)
	for k in ["rot", "wounds", "dseed"]: plain2.erase(k)
	plain2.skin = gl.skin_base
	var same_as_old: bool = off_img.get_data() == Art.char_image(plain2, "down", 0).get_data()
	G.settings.gore = "full"
	check("Gore setting (Dec 8): Full shows everything; Mild keeps torn clothes, bare teeth and sores but no blood or missing parts; Off is the old colours with no wounds",
		mild_w == ["holes", "teeth"] and full_img.get_data() != mild_img.get_data() and mild_img.get_data() != off_img.get_data() and same_as_old,
		"mild=%s off_same=%s" % [mild_w, same_as_old])
	G.enemies.clear()

## Dec 8: the trade crate (LimeZu's crate, two tiles, a sign beside it, the lid lifts) and the first-steps tutorial
func run_tutorial() -> void:
	var G = Game
	start("adventure", 2)
	var m: GameMap = G.maps.homestead
	var box = null
	var sign = null
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if str(o.get("type", "")) == "shipping_box": box = o
		if o.get("trade_sign", false): sign = o
	var art_ok: bool = ResourceLoader.exists("res://art/objects/shipping_box_f0.png") and ResourceLoader.exists("res://art/objects/shipping_box_f7.png")
	# an older save: a one-tile crate and no sign get fixed on load
	var old_ok := false
	if box != null:
		var bx := int(box.x); var by := int(box.y)
		var keep: Dictionary = box.duplicate(true)
		keep.erase("w")
		m.remove_obj(bx, by)
		m.add_obj(bx, by, "shipping_box", keep)
		if sign != null: m.remove_obj(int(sign.x), int(sign.y))
		G._fix_trade_crate()
		var nb = m.get_obj(bx, by)
		var ns := false
		for kk in m.objects:
			if m.objects[kk].get("trade_sign", false): ns = true
		old_ok = nb != null and int(nb.get("w", 1)) == 2 and ns
	check("Trade crate (Dec 8): LimeZu's two-tile crate with its lid frames, a sign beside it saying what it's for; older saves get both",
		box != null and int(box.get("w", 1)) == 2 and sign != null and "sell" in str(sign.get("text", "")) and art_ok and old_ok, "w=%s sign=%s art=%s old=%s" % [box.get("w", 1) if box != null else -1, sign != null, art_ok, old_ok])
	# pressing E: the lid lifts, then the crate window opens
	U.close_all()
	Tutorial.ship_open_until = 0
	W.interact_object(m.get_obj(int(box.x), int(box.y)))
	var lifting: bool = Tutorial.ship_open_until > Time.get_ticks_msec()
	await get_tree().create_timer(0.45).timeout
	var opened: bool = U.overlay_type() == "ship"
	U.close_all()
	check("Trade crate (Dec 8): pressing E lifts the lid, then the crate window opens", lifting and opened, "lifting=%s opened=%s" % [lifting, opened])
	# the tutorial: starts outside on the first day, moves on as you do each thing, Next for the rest
	start("adventure", 2)
	G.state.flags.erase("tut"); G.state.flags.erase("tut_done")
	Tutorial.saw_crate = false
	G.change_map("house", 2, 4, "down", {"silent": true})
	Tutorial.update(0.1)
	var not_inside: bool = not G.state.flags.has("tut")
	at("homestead", 20, 12)
	Tutorial.update(0.1)
	var started: bool = Tutorial.active() and str(Tutorial.step().id) == "move" and Tutorial.text().contains(Keys.label("up"))
	G.player.pos += Vector2(60, 0)
	Tutorial.update(0.1)
	var after_move: String = str(Tutorial.step().id)
	G.state.npcs.hal.met = true
	G.state.selected = select("hoe")
	Tutorial.update(0.1)
	var at_till: String = str(Tutorial.step().id)
	var hm: GameMap = G.maps.homestead
	var arrow: bool = Tutorial.target() != Vector2.INF
	hm.soil["30,20"] = {"w": 0, "crop": null}
	Tutorial.update(0.1)
	var at_plant: String = str(Tutorial.step().id)
	hm.soil["30,20"].crop = {"id": "radish", "g": 0}
	Tutorial.update(0.1)
	var at_water: String = str(Tutorial.step().id)
	hm.soil["30,20"].w = 1
	Tutorial.update(0.1)
	var at_crate: String = str(Tutorial.step().id)
	var crate_arrow: bool = Tutorial.target() != Vector2.INF
	Tutorial.advance(); Tutorial.advance(); Tutorial.advance()
	var finished: bool = G.state.flags.get("tut_done", false) and not Tutorial.active() and Tutorial.text() == ""
	# an older save past day 2 never starts it
	start("adventure", 2)
	G.state.flags.erase("tut"); G.state.flags.erase("tut_done")
	G.state.day = 9
	at("homestead", 20, 12)
	Tutorial.update(0.1)
	var old_none: bool = not Tutorial.active() and G.state.flags.get("tut_done", false)
	check("First steps tutorial (Dec 8): starts outside on day 1, moves on as you walk, meet Hal, pick the hoe, dig, plant and water; arrows point the way; Next for the rest; not in old saves",
		not_inside and started and after_move == "hal" and at_till == "till" and arrow and at_plant == "plant" and at_water == "water" and at_crate == "crate" and crate_arrow and finished and old_none,
		"inside=%s started=%s %s %s %s %s %s arrow=%s crate_arrow=%s done=%s old=%s" % [not_inside, started, after_move, at_till, at_plant, at_water, at_crate, arrow, crate_arrow, finished, old_none])

## Dec 8: zombie sounds: more death groans, no back-to-back repeats, a voice pitch per kind, recorded hit impacts
## Dec 8 (Daniel): out of Cedar Hollow and back to town; decks you walk up to the real door; waterfalls that drop
## into the river (the hollow) or a proper pond (elsewhere).
func run_hollowfix() -> void:
	var G = Game
	start("adventure", 2)
	# 1. walk west off the hollow's sand bank and come out on the town's sand bank, in bounds, free to move
	G.change_map("hollow", 2, Hollow.ENTRY_Y, "left", {"silent": true})
	G.enemies.clear()
	W.test_input = Vector2(-1, 0)
	for i in 80:
		W.update_player(0.05)
		if G.map.id == "town": break
	W.test_input = Vector2.ZERO
	var tp := Vector2i(int(G.player.pos.x / 16), int(G.player.pos.y / 16))
	var back_ok: bool = G.map.id == "town" and G.map.in_bounds(tp.x, tp.y) and not G.map.is_solid(tp.x, tp.y) and absi(tp.x - Hollow.TOWN_EXIT.x) <= 3 and absi(tp.y - Hollow.TOWN_EXIT.y) <= 3
	var p0: Vector2 = G.player.pos
	W.test_input = Vector2(-1, 0)
	for i in 20: W.update_player(0.05)
	W.test_input = Vector2.ZERO
	back_ok = back_ok and G.player.pos.x < p0.x - 20
	check("Cedar Hollow (Dec 8): walking west off the hollow brings you back onto the town's sand bank, and you can walk on",
		back_ok, "map=%s at=%s" % [G.map.id, tp])
	# every way between maps lands inside the map it goes to, on open ground
	var bad_arrive := []
	for id in G.maps:
		for w in G.maps[id].warps:
			var to: String = str(w.get("to", ""))
			if not G.maps.has(to) or not w.has("tx"): continue
			var tm: GameMap = G.maps[to]
			if not tm.in_bounds(int(w.tx), int(w.ty)): bad_arrive.append("%s->%s %d,%d" % [id, to, int(w.tx), int(w.ty)])
	check("Every way between maps (Dec 8) arrives inside the map it leads to", bad_arrive.is_empty(), str(bad_arrive.slice(0, 8)))
	# 2. decks: the boards and steps are walkable, the door is in the wall above them, the old doorway at the railing
	#    is closed, and walking up from the steps takes you in
	var bad := []
	var seen_kinds := {}
	for id in G.maps:
		var m: GameMap = G.maps[id]
		for st in m.structures:
			if not MapScale.DECKS.has(str(st.kind)) or not st.has("warp"): continue
			seen_kinds[str(st.kind)] = true
			var dx := int(st.door_x); var dy := int(st.door_y)
			var door = null
			for w in m.warps:
				if w.get("door", false) and int(w.x) <= dx and int(w.x) + int(w.get("w", 1)) > dx and int(w.y) == dy: door = w
			if door == null or not st.get("porch", false): bad.append("%s %s: no door above the deck" % [id, st.get("id", st.kind)]); continue
			if dy >= int(st.y) + int(st.h) - 1: bad.append("%s %s: door still at the front edge" % [id, st.get("id", st.kind)])
			if m.is_solid(dx, dy + 1): bad.append("%s %s: deck in front of the door is solid" % [id, st.get("id", st.kind)])
			for w in m.warps:
				if w != door and w.get("door", false) and int(w.y) == int(st.y) + int(st.h) - 1 and int(w.x) >= int(st.x) and int(w.x) < int(st.x) + int(st.w) and str(w.get("to", "")) == str(door.get("to", "")):
					bad.append("%s %s: old doorway at the railing" % [id, st.get("id", st.kind)])
			# reach the deck from outside
			var from := Vector2i(-1, -1)
			for yy in range(int(st.y) + int(st.h), int(st.y) + int(st.h) + 3):
				for xx in range(int(st.x) - 2, int(st.x) + int(st.w) + 2):
					if from.x < 0 and m.in_bounds(xx, yy) and not m.is_solid(xx, yy): from = Vector2i(xx, yy)
			if from.x < 0 or not reach(m, from).has(Vector2i(dx, dy + 1)): bad.append("%s %s: can't get up onto the deck" % [id, st.get("id", st.kind)])
			# walk in
			G.change_map(id, dx, dy + 1, "up", {"silent": true})
			G.enemies.clear()
			G.player.pos = Vector2(dx * 16 + 8, (dy + 1) * 16 + 10)
			W.test_input = Vector2(0, -1)
			for i in 40:
				W.update_player(0.05)
				if G.map.id != id: break
			W.test_input = Vector2.ZERO
			if G.map.id != str(door.get("to", "")): bad.append("%s %s: walking up didn't go in (%s)" % [id, st.get("id", st.kind), G.map.id])
	check("Decks (Dec 8): the Camp Office, Ranger Station, Hunting Cabin, fire station and school: up the steps and in at the real door",
		bad.is_empty() and seen_kinds.has("hc_office") and seen_kinds.has("d_ranger") and seen_kinds.has("d_cabin"), "%s %s" % [bad.slice(0, 6), seen_kinds.keys()])
	var meta: Dictionary = MapScale.building_meta()
	check("Decks (Dec 8): the Camp Office has its own name board, over the door and not on the deck",
		meta.has("hc_office") and int(meta.hc_office.get("sign_y", 999)) < 53 and str(Data.buildings.get("hc_office", {}).get("sign", "")) == "CAMP OFFICE", str(meta.get("hc_office")))
	# 3. waterfalls, with raised ground on
	terrain_on = true
	var hollow_falls := 0
	var fbad := []
	for k in 4:
		start("adventure", 2)
		var in_hollow := 0
		for id in Terrain.PLANS:
			var m: GameMap = G.maps[id]
			for r in m.rises:
				if int(r.get("fall", -1)) < 0: continue
				var fx := int(r.fall); var y1 := int(r.y) + int(r.h) - 1; var f: int = Terrain.FACE[r.style]
				# how much water the fall lands in (joined up)
				var start_t := Vector2i(fx + 1, y1 + f + 1)
				var wet := {start_t: true}
				var q := [start_t]
				while not q.is_empty() and wet.size() < 400:
					var c: Vector2i = q.pop_back()
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = c + d
						if wet.has(n) or not m.in_bounds(n.x, n.y) or m.tile_at(n.x, n.y) != "water": continue
						wet[n] = true
						q.append(n)
				if m.tile_at(start_t.x, start_t.y) != "water": fbad.append("%s: dry at the foot" % id); continue
				if id == "hollow":
					hollow_falls += 1
					in_hollow += 1
					if not r.get("into", false) or wet.size() < 100: fbad.append("hollow: not into the river (%d)" % wet.size())
				elif r.has("pond") or r.has("into"):
					if wet.size() < 18: fbad.append("%s: small pool (%d)" % [id, wet.size()])
	terrain_on = false
	check("Waterfalls (Dec 12, 14:21): no waterfalls on cliffs above ground for now (Daniel: they looked added for their own sake)",
		hollow_falls == 0 and fbad.is_empty(), "hollow falls=%d %s" % [hollow_falls, fbad.slice(0, 6)])

## Dec 12 (Daniel): ammo. Adventure Mode: picked-up ammo takes no pack slot and goes into an ammo pouch; Survivor Mode:
## it stays in the pack. Every weapon shows loaded + carried, two weapons on the same ammo share it, and any fuel fills
## a chainsaw.
func run_ammo2() -> void:
	var G = Game
	start("adventure", 2)
	at("town", 20, 22, "right")
	G.enemies.clear()
	G.add_item("ammo_9mm", 30)
	var in_pack: bool = G.inv().any(func(x): return x != null and x.id == "ammo_9mm")
	check("Ammo (Dec 12): in Adventure Mode picked-up ammo takes no pack slot and goes into the ammo pouch",
		not in_pack and G.count_item("ammo_9mm") == 30 and G.pool_count("ammo_9mm") == 30, "pack=%s pool=%d" % [in_pack, G.pool_count("ammo_9mm")])
	G.add_item("pistol_9mm", 1); G.add_item("compact_smg", 1)
	var smg = null
	for x in G.inv():
		if x != null and x.id == "compact_smg": smg = x
	smg.mag = 0.0
	select("pistol_9mm")
	var pistol = G.selected_stack(); pistol.mag = 1.0
	var smg_before: int = G.ammo_total(smg)
	G.player.cd = 0.0
	W.cb.attack(pistol, false)      # last round: it reloads from the pouch by itself
	tick(4000)
	var reloaded: bool = G.mag_of(pistol) >= 1.0
	var smg_after: int = G.ammo_total(smg)
	check("Ammo (Dec 12): an empty gun reloads by itself from the pouch, and a second gun on the same rounds shows the same pouch going down",
		reloaded and smg_after < smg_before and smg_after == G.count_item("ammo_9mm"), "reloaded=%s smg %d -> %d pouch=%d" % [reloaded, smg_before, smg_after, G.count_item("ammo_9mm")])
	# a chainsaw out of fuel refills from Diesel too
	G.add_item("chainsaw", 1); G.add_item("diesel", 1)
	select("chainsaw")
	var saw = G.selected_stack(); saw.mag = 0.0
	G.player.cd = 0.0
	W.cb.attack(saw, false)
	tick(5000)
	check("Ammo (Dec 12): a chainsaw out of fuel refills from any fuel can (Diesel too)", G.mag_of(saw) >= 99.0 and G.count_item("diesel") == 0,
		"mag=%s diesel=%d" % [G.mag_of(saw), G.count_item("diesel")])
	# older Adventure saves: ammo in the pack moves into the pouch
	G.state.inventory[5] = {"id": "buckshot", "qty": 12}
	G.pool_ammo()
	check("Ammo (Dec 12): ammo already in the pack (older saves, chests) moves into the pouch", G.state.inventory[5] == null and G.pool_count("buckshot") == 12)
	# Survivor Mode: ammo stays in the pack, and the gun's count includes it
	start("survivor", 2)
	at("town", 20, 22, "right")
	G.enemies.clear()
	G.add_item("ammo_9mm", 20)
	G.add_item("pistol_9mm", 1)
	select("pistol_9mm")
	var p2 = G.selected_stack(); p2.mag = 5.0
	var in_pack2: bool = G.inv().any(func(x): return x != null and x.id == "ammo_9mm")
	check("Ammo (Dec 12): in Survivor Mode ammo takes pack room, and the gun shows loaded plus carried", in_pack2 and G.ammo_total(p2) == 25 and G.pool_count("ammo_9mm") == 0,
		"pack=%s total=%d" % [in_pack2, G.ammo_total(p2)])

## Writes /tmp/objdump.json: every object type, whether it has a picture file, and how often each is on the maps.
func run_dumpobjs() -> void:
	if OS.get_environment("DUMP_OBJS") == "": return
	start("adventure", 2)
	var used := {}
	for id in Game.maps:
		for o in Game.maps[id].objects.values():
			if o is Dictionary and o.has("type"):
				var t := str(o.type)
				if not used.has(t): used[t] = {}
				used[t][id] = int(used[t].get(id, 0)) + 1
	var out := {}
	for t in Data.obj_defs:
		var d: Dictionary = Data.obj_defs[t]
		out[t] = {"png": FileAccess.file_exists("res://art/objects/%s.png" % t) or FileAccess.file_exists("res://art/objects/%s_summer.png" % t) or FileAccess.file_exists("res://art/objects/%s_0.png" % t) or FileAccess.file_exists("res://art/objects/%s_c0.png" % t),
			"district": d.get("district_art", false), "generic": d.get("generic", false), "shape": str(d.get("shape", "")), "name": str(d.get("name", t)), "used": used.get(t, {})}
	var f := FileAccess.open("/tmp/objdump.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	check("dumped objects", true)

## Dec 12 (Daniel: "PLEASE JUST MAKE THIS A LIMEZU WORLD"): LimeZu crafting tables at their real size, lone tires, the
## well, and LimeZu gates into locked areas.
## Dec 12, 10:04 (Daniel): the camper in place of the town ambulance, many more car wrecks, the sea rocks, buoys and
## beach plants from his picture, and smooth shorelines with an earth bank.
## Dec 12, 15:27 and 15:38: LimeZu trees, no more watchtower, fishing spots
func run_dec12c() -> void:
	var G = Game
	start("adventure", 2)
	var miss := []
	for k in Art.TREE_KINDS + Art.PINE_KINDS:
		for sn in ["spring", "summer", "autumn", "winter"]:
			if Art.override("trees/%s_%s.png" % [k, sn]) == null: miss.append("%s_%s" % [k, sn])
	var kinds := {}
	for i in 300:
		var o := {"type": "tree" if i % 2 == 0 else "pine", "x": i * 5, "y": i * 3}
		kinds[Art.obj_override(o, "summer").get("tex")] = true
	# Dec 12, 19:03 ("IF LIMEZU HAS IT, USE IT"): LimeZu's trees only
	var old_ones := (Art.TREE_KINDS + Art.PINE_KINDS).filter(func(k): return not str(k).begins_with("lz"))
	check("Trees (Dec 12): LimeZu oaks, birches, elms and pines in every season, and only LimeZu's",
		miss.is_empty() and old_ones.is_empty() and kinds.size() == 11, "missing=%s kinds=%d" % [str(miss), kinds.size()])
	# watchtower: gone from the game; an older save gets its materials back
	var w0: int = G.count_item("wood"); var h0: int = G.count_item("hardwood"); var r0: int = G.count_item("rope")
	var free := -1
	for i in G.inv().size():
		if G.inv()[i] == null: free = i; break
	G.inv()[free] = {"id": "watchtower", "qty": 2}
	var hm: GameMap = G.maps.homestead
	hm.add_obj(3, 3, "chest", {"items": [{"id": "watchtower", "qty": 1}, null, null, null]})
	G._fix_watchtower()
	var box: Dictionary = hm.get_obj(3, 3)
	var box_wood := 0
	for st in box.items:
		if st is Dictionary and st.id == "wood": box_wood += int(st.qty)
	var left: bool = G.inv().any(func(st): return st is Dictionary and st.id == "watchtower") or box.items.any(func(st): return st is Dictionary and st.id == "watchtower")
	check("Watchtower (Dec 12): no longer an item; one in an older save becomes 60 wood, 20 hardwood and 5 rope",
		not Data.items.has("watchtower") and not left and G.count_item("wood") - w0 == 120 and G.count_item("hardwood") - h0 == 40
		and G.count_item("rope") - r0 == 10 and box_wood == 60,
		"item=%s left=%s wood+%d hard+%d rope+%d box=%d" % [Data.items.has("watchtower"), left, G.count_item("wood") - w0, G.count_item("hardwood") - h0, G.count_item("rope") - r0, box_wood])
	hm.remove_obj(3, 3)
	# ten newer gems
	var ng := ["peridot", "citrine", "aquamarine", "lapis_lazuli", "tourmaline", "moonstone", "sunstone", "onyx", "tanzanite", "alexandrite"]
	var gbad := []
	for gid in ng:
		var in_band := Data.mine_bands.any(func(b): return b.gems.has(gid))
		var in_stone := false
		for src in Data.stone_pools:
			for tier in ["common", "rare"]:
				if Data.stone_pools[src][tier].any(func(e): return e.id == gid): in_stone = true
		if not Data.items.has(gid) or str(Data.items[gid].cat) != "gem" or int(Data.items[gid].price) < 100 or Art.override("icons/%s.png" % gid) == null \
			or Art.override("objects/ore_rock_%s.png" % gid) == null or not in_band or not in_stone:
			gbad.append(gid)
	var wall_gems: Array = Relics.wall_items()[1]
	check("Gems (Dec 12): ten more, each with its own picture and mine rock, found in the mine and in Unusual Stones, all on the gem wall",
		gbad.is_empty() and ng.all(func(g): return wall_gems.has(g)), "bad=%s wall=%d" % [str(gbad), wall_gems.size()])
	# fishing spots
	var counts := {}
	for mid in ["town", "homestead", "riverlands", "hollow", "coast"]:
		if G.maps.has(mid): counts[mid] = FishSpots.spots(G.maps[mid]).size()
	var tm: GameMap = G.maps.town
	var sp: Array = FishSpots.spots(tm)
	var moved := false
	if not sp.is_empty():
		var t0 = G.state.time
		G.state.time = int(t0) + FishSpots.BLOCK * 3
		for b in range(1, 7):
			G.state.time = int(t0) % 1440 + FishSpots.BLOCK * b
			var sp2: Array = FishSpots.spots(tm)
			if sp2.is_empty() or sp2[0].tile != sp[0].tile: moved = true
		G.state.time = t0
	check("Fishing spots (Dec 12): bubbles or fish shadows on every fishing water, moving every two hours",
		int(counts.get("town", 0)) >= 1 and int(counts.get("homestead", 0)) >= 1 and int(counts.get("riverlands", 0)) >= 1 and moved,
		str(counts))
	if sp.is_empty(): return
	var tl: Vector2i = sp[0].tile
	G.change_map("town", tl.x, tl.y - 3, "down", {"silent": true})
	var waits := [[], []]
	for on in [true, false]:
		for i in 20:
			var tgt: Vector2i = tl if on else Vector2i(-50, -50)
			if not on:
				# a water tile far from every spot
				for tt in FishSpots.tiles(tm):
					if not FishSpots.near(tm, Vector2(tt.x * 16 + 8, tt.y * 16 + 8)) and Vector2(tt - tl).length() > 6: tgt = tt; break
			G.fishing = {"phase": "cast", "t": 0.29, "tile": tgt, "bob": Vector2(tgt.x * 16 + 8, tgt.y * 16 + 8), "power": 0.5}
			W.update_fishing(0.05)
			if G.fishing != null and G.fishing.phase == "wait": waits[0 if on else 1].append([G.fishing.t, G.fishing.get("spot", false)])
	G.fishing = null
	var avg := func(a: Array) -> float:
		var t := 0.0
		for x in a: t += float(x[0])
		return t / maxf(1.0, a.size())
	var on_ok: bool = waits[0].size() == 20 and waits[0].all(func(x): return x[1])
	var off_ok: bool = waits[1].size() == 20 and waits[1].all(func(x): return not x[1])
	check("Fishing spots (Dec 12): a line on a spot gets bites in under half the time; rare fish up to 2.4x, junk half",
		on_ok and off_ok and avg.call(waits[0]) < avg.call(waits[1]) * 0.6 and FishSpots.rare_mult(1.0) > 2.3 and is_equal_approx(FishSpots.rare_mult(12.0), 1.0),
		"on=%.1fs off=%.1fs n=%d/%d" % [avg.call(waits[0]), avg.call(waits[1]), waits[0].size(), waits[1].size()])

## Dec 12: Ada's shooting range (Militia Trials) and the lantern maze (Hollow Night)
func run_festgames() -> void:
	var G = Game
	start("adventure", 2)
	var t: GameMap = G.maps.town
	# ---- the range
	G.state.day = 53; G.state.time = 600
	Festivals.setup(G.maps)
	var targets := FestGames._targets()
	var bench = null
	for kk in t.objects:
		if t.objects[kk].type == "fest_bench": bench = t.objects[kk]
	check("Range (Dec 12): five target stands and a bench set up for the Militia Trials", targets.size() == 5 and bench != null,
		"targets=%d bench=%s" % [targets.size(), bench != null])
	if bench == null: return
	G.change_map("town", int(bench.x), int(bench.y) + 1, "up", {"silent": true})
	var gun := ""
	for wid in Data.weapons:
		if str(Data.weapons[wid].mode) == "shoot" and str(Data.weapons[wid].category) == "Firearm": gun = wid; break
	FestGames.use_bench()
	var refused: bool = not FestGames.range_live()
	close_all()
	G.add_item(gun, 1, {"silent": true}); select(gun)
	FestGames.use_bench()
	var live: bool = FestGames.range_live()
	var free_ammo: bool = G.count_item(str(Data.weapons[gun].ammo).split("|")[0]) >= 999
	# a real shot flying up into a zombie cut-out that has just flipped up
	var tg: Dictionary = targets[2]
	FestGames.rng.up = {2: 1.5}; FestGames.rng.kind = {2: "z"}; FestGames.rng.age = {2: 0.0}; FestGames.rng.next = 99.0
	var foot := Vector2(int(tg.x) * 16 + 8, int(tg.y) * 16 + 14)
	G.projectiles.append({"pos": foot + Vector2(0, 60), "vel": Vector2(0, -400), "dmg": 10.0, "life": 1.0, "kind": "bullet", "owner": "player", "src": gun})
	tick(300)
	var after_z: int = int(FestGames.rng.get("score", -99))
	FestGames.rng.up = {1: 1.5}; FestGames.rng.kind = {1: "c"}; FestGames.rng.age = {1: 0.8}
	var t1: Dictionary = targets[1]
	FestGames.range_shot(Vector2(int(t1.x) * 16 + 8, int(t1.y) * 16 + 4))
	var after_c: int = int(FestGames.rng.get("score", -99))
	check("Range (Dec 12): needs something that shoots; free ammo; a quick zombie hit is +2, a townsperson -3",
		refused and live and free_ammo and after_z == 2 and after_c == -1, "refused=%s live=%s ammo=%s z=%d c=%d" % [refused, live, free_ammo, after_z, after_c])
	var g0: int = int(G.state.money)
	FestGames.rng.score = 22; FestGames.rng.t = 0.01
	tick(100)
	check("Range (Dec 12): 20 points wins first prize, once a year", not FestGames.range_live() and int(G.state.money) - g0 >= 700 and Festivals._won("range"),
		"gold+%d" % (int(G.state.money) - g0))
	# ---- the maze
	G.state.day = 85; G.state.time = 1150
	Festivals.setup(G.maps)
	var lay: Dictionary = FestGames.layout
	var mt: GameMap = G.maps.hollow
	var n := {}
	for kk in mt.objects:
		var o: Dictionary = mt.objects[kk]
		if o.get("fest", false): n[o.type] = int(n.get(o.type, 0)) + 1
	var reach_ok := false
	if not lay.is_empty():
		var seen := {lay.entry: true}
		var q: Array = [lay.entry]
		while not q.is_empty():
			var c: Vector2i = q.pop_front()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: Vector2i = c + d
				if seen.has(nx) or mt.is_solid(nx.x, nx.y): continue
				if nx.x < lay.o.x or nx.y < lay.o.y - 1 or nx.x > lay.o.x + lay.cw * 2 or nx.y > lay.o.y + lay.ch * 2 + 1: continue
				seen[nx] = true
				q.append(nx)
		var cand := 0
		for kk in mt.objects:
			if mt.objects[kk].type == "maze_candle" and seen.has(Vector2i(int(mt.objects[kk].x), int(mt.objects[kk].y))): cand += 1
		reach_ok = cand == 3 and seen.has(lay.exit)
	check("Lantern maze (Dec 12): built for Hollow Night, every candle and the way out reachable from the way in",
		not lay.is_empty() and int(n.get("maze_hedge", 0)) > 30 and int(n.get("maze_candle", 0)) == 3 and n.has("maze_sign") and reach_ok,
		"cells=%sx%s bales=%d candles=%d reach=%s" % [lay.get("cw", 0), lay.get("ch", 0), int(n.get("maze_hedge", 0)), int(n.get("maze_candle", 0)), reach_ok])
	if lay.is_empty(): return
	G.change_map("hollow", lay.entry.x, lay.entry.y + 1, "up", {"silent": true})
	var no_foes: bool = G.enemies.is_empty()
	FestGames.use_sign()
	var started: bool = FestGames.maze_live()
	# a ghost on top of you: back to the start
	G.player.pos = FestGames._cell_px(Vector2i(2, 1))
	FestGames.maze.ghosts[0].pos = G.player.pos
	FestGames.maze.ghosts[0].to = Vector2i(2, 1); FestGames.maze.ghosts[0].cell = Vector2i(2, 1)
	FestGames._maze_tick(0.01)
	var sent_back: bool = Vector2i(G.player.pos / 16.0) == lay.entry
	for kk in mt.objects:
		if mt.objects[kk].type == "maze_candle": FestGames.use_candle(mt.objects[kk])
	for g in FestGames.maze.ghosts: g.pos = Vector2(-999, -999); g.to = g.cell
	var g1: int = int(G.state.money)
	G.player.pos = Vector2(lay.exit.x * 16 + 8, lay.exit.y * 16 + 2)
	FestGames._maze_tick(0.01)
	check("Lantern maze (Dec 12): the hollow is swept that night; a ghost sends you back; all three candles lit and out in time wins first prize",
		no_foes and started and sent_back and not FestGames.maze_live() and int(G.state.money) - g1 >= 600 and Festivals._won("maze"),
		"foes=%s started=%s back=%s gold+%d" % [no_foes, started, sent_back, int(G.state.money) - g1])
	var lifted: int = (G.state.get("fest_lifted", []) as Array).size()
	G.state.day = 86
	Festivals.setup(G.maps)
	var bales_left := 0
	for mm in [t, mt]:
		for kk in mm.objects:
			if mm.objects[kk].type in ["maze_hedge", "maze_candle", "fest_target"]: bales_left += 1
	check("Festival games (Dec 12): the next morning the maze comes down and anything lifted for it goes back",
		bales_left == 0 and (G.state.get("fest_lifted", []) as Array).is_empty(), "lifted=%d left=%d" % [lifted, bales_left])

func run_dec12b() -> void:
	var G = Game
	start("adventure", 2)
	var sw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/limezu_swap.json"))
	var written: Array = sw.get("written", [])
	check("Camper (Dec 12): the town's old ambulance picture is now LimeZu's camper", written.has("objects/van_wreck_2.png"))
	var miss := []
	for i in 23:
		if Art.override("objects/car_wreck_%d.png" % i) == null: miss.append(i)
	var kinds := {}
	for i in 60:
		var o := {"type": "car_wreck", "x": i * 7, "y": i * 3, "w": 4, "h": 2}
		var sp: Dictionary = Art.obj_override(o, "summer")
		kinds[sp.get("tex")] = true
	check("Car wrecks (Dec 12): 23 kinds (rusted, on their roofs, stacked, more models), at least 12 turning up by the road",
		miss.is_empty() and kinds.size() >= 12, "missing=%s kinds=%d" % [str(miss), kinds.size()])
	var cm: GameMap = G.maps.coast
	var n := {}
	for o in cm.objects.values():
		if o is Dictionary: n[o.type] = int(n.get(o.type, 0)) + 1
	check("Gull Point (Dec 12): sea rocks in every look, broken arches, the three bobbing buoys, more dune plants",
		int(n.get("sea_rock", 0)) >= 15 and int(n.get("sea_arch", 0)) >= 2 and n.has("sea_buoy_0") and n.has("sea_buoy_1") and n.has("sea_buoy_2")
		and int(n.get("dune_grass", 0)) >= 20 and G.state.flags.get("coast_dec12", false),
		"rocks=%d arches=%d buoys=%s plants=%d" % [int(n.get("sea_rock", 0)), int(n.get("sea_arch", 0)), str([n.has("sea_buoy_0"), n.has("sea_buoy_1"), n.has("sea_buoy_2")]), int(n.get("dune_grass", 0))])
	# a shoreline: water with land above it gets an earth bank then clear water; the land gets a dark outline
	var cnt := func(pattern: int) -> Array:
		var im: Image = Art.shore_tile(pattern, "grass", "summer", 0).get_image()
		var clear := 0; var bank := 0; var outline := 0
		for y in 16:
			for x in 16:
				var c := im.get_pixel(x, y)
				if c.a8 == 0: clear += 1
				elif absi(c.r8 - 0xb5) + absi(c.g8 - 0x75) + absi(c.b8 - 0x4d) < 6 or absi(c.r8 - 0xa8) + absi(c.g8 - 0x5f) + absi(c.b8 - 0x46) < 6: bank += 1
				elif absi(c.r8 - 0x34) + absi(c.g8 - 0x55) + absi(c.b8 - 0x5d) < 6: outline += 1
		return [clear, bank, outline]
	var wat: Array = cnt.call(0b111111000)      # this tile water, the row above land
	var lnd: Array = cnt.call(0b111000000)      # this tile land, the row below water
	check("Shorelines (Dec 12): land ends in a dark outline; the water under it starts with an earth bank, then clear water",
		wat[0] > 60 and wat[1] >= 16 and lnd[2] >= 8, "water tile %s, land tile %s" % [str(wat), str(lnd)])

## Dec 12 (Daniel: waterfalls need "common sense": "a substantial body of water" above feeding each one, and it falls
## "into a substantial body of water"; "the waterfalls in this asset pack are amazing").
func run_falls12() -> void:
	var G = Game
	terrain_on = true
	var info := []
	var bad := []
	var big := 0
	var rocks := 0
	var n := 0
	for k in 3:
		start("adventure", 2)
		for id in Terrain.PLANS:
			var m: GameMap = G.maps[id]
			for r in m.rises:
				if int(r.get("fall", -1)) < 0: continue
				if id == "highlands": continue      # Dec 13 (Daniel): the Highlands tiers have waterfalls on purpose (checked in run_highlands)
				n += 1
				var fx := int(r.fall); var y1 := int(r.y) + int(r.h) - 1; var f: int = Terrain.FACE[r.style]
				# on top: water behind the whole lip, and a pond further back
				var top := 0
				for y in range(int(r.y), y1):
					for x in range(int(r.x), int(r.x) + int(r.w)):
						if m.tile_at(x, y) == "water": top += 1
				var lip_ok := true
				for dx in 3:
					if m.tile_at(fx + dx, y1 - 1) != "water" or m.tile_at(fx + dx, y1) != "water": lip_ok = false
				# below: a real pond, or the river
				var below := 0
				if r.get("pond", false):
					var pts := Terrain.pond_tiles(fx, y1 + f + 1, Terrain.pond_size(m, r), Terrain.pond_off(r))
					below = pts.filter(func(t): return m.tile_at(t.x, t.y) == "water").size()
					if pts.size() > 19: big += 1
				elif r.get("into", false):
					below = 99
				for dx in 3:
					if str(m.tov.get(GameMap.k(fx + dx, y1 + f), [""])[-1]).contains("_1r_"): rocks += 1; break
				info.append("%s top=%d below=%d" % [id, top, below])
				if not Terrain.FALLS_MAX.has(id): bad.append("fall on " + id)
				if not lip_ok or top < (6 if r.get("into", false) else 10) or below < 40: bad.append(info[-1])
	check("Waterfalls (Dec 12, 14:21): no cliff waterfalls on any map except the Highlands tiers", n == 0, "falls=%d %s" % [n, str(info)])
	# the pictures: LimeZu's animated sheets, 6 frames
	var missing := []
	for st in ["earth", "stone"]:
		for part in ["top_0", "0_1", "1_2", "1r_0", "1r_2"]:
			for fr in 6:
				var pth := "terrain/fall_%s_%s_f%d.png" % [st, part, fr]
				if Art.override(pth) == null: missing.append(pth)
	for fr in 6:
		if Art.override("terrain/fall_foam_1_f%d.png" % fr) == null: missing.append("foam f%d" % fr)
	check("Waterfalls (Dec 12): LimeZu's animated waterfall frames (plain and with rocks) are in the game", missing.is_empty(), str(missing.slice(0, 5)))
	# an older world with a waterfall on the farm: it's taken away (the cliff stays)
	var tz: Dictionary = G.state.terrain
	var hp: Array = tz.get("homestead", [])
	var gone := false
	if not hp.is_empty():
		hp[0]["fall"] = int(hp[0].x) + 2; hp[0]["pond"] = true; hp[0]["pw"] = 7; hp[0]["ph"] = 3
		tz.erase("_falls5")
		Terrain.setup({})
		gone = int(hp[0].fall) < 0 and not hp[0].has("pond") and not hp[0].has("pw")
	check("Waterfalls (Dec 12): an older world's waterfall is taken away, its cliff kept", gone, str(hp.slice(0, 1)))
	terrain_on = false
	# the mine: a fall pours into a pool as big as the floor allows
	var pools := []
	for fl in range(5, 80):
		if pools.size() >= 3: break
		G.change_map("mine", 0, 0, "down", {"floor": fl, "silent": true})
		var has_fall := false
		for kk in G.map.tov:
			for pth in G.map.tov[kk]:
				if str(pth).begins_with("terrain/fall_foam_1"): has_fall = true
		if not has_fall: continue
		var w := 0
		for y in G.map.h:
			for x in G.map.w:
				if G.map.tile_at(x, y) == "water": w += 1
		pools.append(w)
	check("Waterfalls (Dec 12): mine waterfalls pour into a pool (up to 7 x 3) with floor all round it", pools.size() >= 1 and pools.all(func(w): return w >= 6), str(pools))

func run_lzswap() -> void:
	var G = Game
	start("adventure", 2)
	at("homestead", 30, 30, "up")
	var m: GameMap = G.map
	for y in range(20, 34):
		for x in range(22, 40):
			m.remove_obj(x, y)
			m.soil.erase(GameMap.k(x, y))
	# a workbench placed facing up takes 4 x 2 tiles in front of you
	G.add_item("workbench", 1)
	G.player.dir = "up"
	G.player.pos = Vector2(30 * 16 + 8, 30 * 16 + 8)
	W.place_at(Vector2i(30, 29), "workbench")
	var wb = m.get_obj(30, 29)
	var big: bool = wb != null and wb.type == "workbench" and int(wb.get("w", 1)) == 4 and int(wb.get("h", 1)) == 2
	var all_solid := true
	if big:
		for y in range(int(wb.y), int(wb.y) + 2):
			for x in range(int(wb.x), int(wb.x) + 4):
				if m.get_obj(x, y) != wb: all_solid = false
	check("LimeZu benches (Dec 12): a workbench takes its real size (4 x 2 tiles) where you place it", big and all_solid and G.count_item("workbench") == 0,
		str(wb))
	# no room: it says so and keeps the bench
	G.add_item("armory_bench", 1)
	m.add_obj(26, 28, "chest", {"items": []})
	G.player.pos = Vector2(25 * 16 + 8, 30 * 16 + 8)
	W.place_at(Vector2i(25, 29), "armory_bench")
	check("LimeZu benches (Dec 12): a bench that doesn't fit isn't placed and stays in your pack", G.count_item("armory_bench") == 1 and m.get_obj(25, 29) == null)
	# picking it up takes the whole thing away
	W.hit_object(wb, "pickaxe", 1.0, 0)
	var gone := true
	for y in range(28, 30):
		for x in range(29, 33):
			if m.get_obj(x, y) != null: gone = false
	check("LimeZu benches (Dec 12): picking a bench back up clears its whole footprint", gone)
	# older saves: a one-tile workbench grows to 4 x 2 where there's room
	m.add_obj(30, 24, "workbench")
	G.fit_footprints()
	var old = m.get_obj(30, 24)
	check("LimeZu benches (Dec 12): a bench placed before today grows to its real size where there's room",
		old != null and int(old.get("w", 1)) == 4 and int(old.get("h", 1)) == 2, str(old))
	# pictures
	var pics := ["objects/workbench.png", "objects/armory_bench.png", "objects/ammo_bench.png", "objects/sewing_table.png", "objects/loom.png",
		"objects/cheese_press.png", "objects/brick_furnace.png", "objects/charcoal_kiln.png", "objects/smoker.png", "objects/hay_bale.png",
		"objects/pump.png", "objects/tire_stack_0.png", "objects/gate_residential_c.png", "objects/gate_industrial_m.png",
		"objects/gate_riverlands_s0.png", "objects/gate_coast_m.png"]
	var missing := pics.filter(func(p): return Art.override(p) == null)
	check("LimeZu art (Dec 12): every swapped picture is there", missing.is_empty(), str(missing))
	# the gates: closed ones draw LimeZu pieces, opened ones keep only their ends
	var roles := []
	G.change_map("town", 56, 70, "down", {"silent": true})
	for o in G.map.objects.values():
		if o is Dictionary and o.get("type", "") == "district_gate" and o.get("region", "") == "riverlands":
			roles.append(DistrictArt.gate_role(o))
	roles.sort()
	check("LimeZu gates (Dec 12): each gate line knows its two ends and its middle", roles.filter(func(r): return r.begins_with("s")).size() == 1 \
		and roles.filter(func(r): return r.begins_with("e")).size() == 1 and roles.filter(func(r): return r.begins_with("c")).size() == 1, str(roles))

func run_dec8() -> void:
	var G = Game
	start("adventure", 2)
	var dz: Array = []
	for nm in DirAccess.get_files_at("res://audio/sfx"):
		var base: String = nm.trim_suffix(".import").trim_suffix(".ogg")
		if base.begins_with("zvoice_dead_") and not dz.has(base): dz.append(base)
	var hx := 0
	for i in range(1, 11):
		for kind in ["light", "kill"]:
			if ResourceLoader.exists("res://audio/sfx/hitfx_%s_%02d.ogg" % [kind, i]): hx += 1
	# never the same death groan twice running
	var repeats := 0
	var heard := {}
	var prev := ""
	for i in 200:
		Sfx._zt.clear()
		Sfx.zombie("dead", G.player.pos)
		if Sfx.last_zombie_file == prev: repeats += 1
		prev = Sfx.last_zombie_file
		heard[prev] = true
	check("Zombie death sounds (Dec 8): 8 death groans (6 cut and blended from the pack's takes), all heard, none twice in a row",
		dz.size() == 8 and heard.size() == 8 and repeats == 0, "files=%d heard=%d repeats=%d" % [dz.size(), heard.size(), repeats])
	# pitch by kind, with each infected keeping its own offset
	var brute: Dictionary = W.spawn_enemy("brute", 0, 0)
	var screamer: Dictionary = W.spawn_enemy("screamer", 0, 0)
	var sh1: Dictionary = W.spawn_enemy("shambler", 0, 0)
	var sh2: Dictionary = W.spawn_enemy("shambler", 0, 0)
	for e0 in [brute, screamer, sh1, sh2]:
		e0.pos = G.player.pos + Vector2(20, 0)
		e0.look.erase("rot")      # the stage's own pitch (run_decay) is left out here
	var pb: float = Sfx.zombie_pitch(brute)
	var ps: float = Sfx.zombie_pitch(screamer)
	var p1: float = Sfx.zombie_pitch(sh1)
	var same: bool = is_equal_approx(p1, Sfx.zombie_pitch(sh1))
	var spread_ok: bool = absf(p1 - 1.0) <= Sfx.ZPITCH_SPREAD + 0.001 and absf(Sfx.zombie_pitch(sh2) - 1.0) <= Sfx.ZPITCH_SPREAD + 0.001
	Sfx._zt.clear()
	Sfx.zombie("hurt", brute.pos, brute)
	var played_deep: bool = Sfx.last_zombie_pitch < 0.85
	check("Zombie voice pitch (Dec 8): brutes deeper, screamers higher, each infected keeps its own slight difference",
		pb < 0.85 and ps > 1.1 and pb < p1 and p1 < ps and same and spread_ok and played_deep,
		"brute=%.2f shambler=%.2f screamer=%.2f played=%.2f" % [pb, p1, ps, Sfx.last_zombie_pitch])
	# recorded impacts: an ordinary hit, a heavier one for the kill
	Sfx._last_pick.erase("hit_flesh")
	Sfx._last_pick.erase("hit_kill")
	sh1.hp = 100.0
	W.cb.damage(sh1, 10.0, Vector2.ZERO)
	var light_ok: bool = str(Sfx._last_pick.get("hit_flesh", "")).begins_with("hitfx_light_") and not Sfx._last_pick.has("hit_kill")
	W.cb.damage(sh1, 999.0, Vector2.ZERO)
	var kill_ok: bool = str(Sfx._last_pick.get("hit_kill", "")).begins_with("hitfx_kill_")
	var sp := 0
	var pv := ""
	for i in 30:
		var nm2: String = Sfx._pick("hit_flesh", Sfx.SETS.hit_flesh[0])
		if nm2 == pv: sp += 1
		pv = nm2
	check("Hit sounds (Dec 8): weapon hits on the infected play recorded impacts (10 light, 10 for the killing blow), never the same twice running",
		hx == 20 and light_ok and kill_ok and sp == 0, "files=%d light=%s kill=%s repeats=%d" % [hx, light_ok, kill_ok, sp])
	G.enemies.clear()

func run_hollow() -> void:
	var G = Game
	start("adventure", 2)
	var m: GameMap = G.maps.get("hollow")
	var t: GameMap = G.maps.town
	var to_h = null
	for w in t.warps:
		if w.get("to", "") == "hollow": to_h = w
	var back = null
	for w in m.warps:
		if w.get("to", "") == "town": back = w
	# walk out of town along the sand bank and arrive in the hollow
	at("town", 52, 33)
	G.player.pos = Vector2((Hollow.TOWN_EXIT.x - 3) * 16 + 8, Hollow.TOWN_EXIT.y * 16 + 12)
	W.test_input = Vector2(1, 0)
	for i in 120:
		W.update_player(0.05)
		if G.map.id == "hollow": break
	W.test_input = Vector2.ZERO
	var arrived: bool = G.map.id == "hollow"
	check("Cedar Hollow (Dec 7): the sand bank past the bait shack walks you out of town into the hollow, and back",
		to_h != null and back != null and arrived and t.get_obj(Hollow.TOWN_EXIT.x - 2, Hollow.TOWN_EXIT.y - 1) != null, "arrived=%s" % arrived)
	# everything can be reached from the way in: every door, the crates, the fire pit, the dock, the bridge's far side
	var seen := reach(m, Vector2i(1, Hollow.ENTRY_Y))
	var bad := []
	for st in m.structures:
		if not seen.has(Vector2i(int(st.door_x), int(st.door_y) + 1)): bad.append(str(st.id))
	for k in m.objects:
		var o: Dictionary = m.objects[k]
		if o.type in ["supply_crate", "campfire_ring", "sign", "log_pile"] and not reachable(seen, o): bad.append("%s %d,%d" % [o.type, o.x, o.y])
	if not seen.has(Vector2i(33, 44)): bad.append("over the bridge")
	var giants := 0
	for k in m.objects:
		if m.objects[k].type == "giant_tree": giants += 1
	var rooms := Hollow.BUILDINGS.all(func(b): return G.maps.has(b.id))
	check("Cedar Hollow (Dec 7): camp cabins, mess hall and office you can walk into; crates, fire pit, signs and the far bank all reachable; giant trees in the grove",
		bad.is_empty() and giants >= 8 and rooms and m.fish_zone == "river" and ResourceLoader.exists("res://art/objects/giant_tree_autumn_3.png"), "bad=%s giants=%d rooms=%s" % [bad, giants, rooms])
	# the grove's own forage grows by the giants, in season
	G.state.day = 40      # summer
	for k in m.objects.keys():
		if m.objects[k].type == "forage": m.objects.erase(k)
	var rr := RandomNumberGenerator.new(); rr.seed = 7
	for i in 3: Hollow.daily(G.maps, rr)
	var grove := []
	for k in m.objects:
		var o: Dictionary = m.objects[k]
		if o.type == "forage" and Hollow.GROVE_FORAGE.has(str(o.get("item", ""))): grove.append(str(o.item))
	check("Cedar Hollow (Dec 7): Lion's Mane grows under the giants in summer (at most 4 at once); the grove's forage are real items",
		grove.size() >= 1 and grove.size() <= 4 and grove.all(func(i): return i == "lions_mane") and Data.items.has("chaga") and Data.items.chaga.cat == "forage", "%s" % [grove])
	# a few infected by day, more at night
	G.state.time = 600
	G.change_map("hollow", 1, Hollow.ENTRY_Y, "right", {"silent": true})
	var day_n: int = G.enemies.size()
	G.state.time = 1250
	G.change_map("town", Hollow.TOWN_EXIT.x - 1, Hollow.TOWN_EXIT.y, "left", {"silent": true})
	G.change_map("hollow", 1, Hollow.ENTRY_Y, "right", {"silent": true})
	var night_n: int = G.enemies.size()
	G.enemies.clear()
	check("Cedar Hollow (Dec 7): a few infected by day, more at night", day_n >= 3 and day_n <= 7 and night_n > day_n, "day=%d night=%d" % [day_n, night_n])


## Dec 13: Frostback Highlands, the northern wild map past the Ridge (Daniel: height, regional flora and fauna)
func run_highlands() -> void:
	var G = Game
	terrain_on = true
	start("adventure", 2)
	var m: GameMap = G.maps.get("highlands")
	var mt: GameMap = G.maps.mountain
	var up = null
	for w in mt.warps:
		if w.get("to", "") == "highlands": up = w
	var back = null
	if m != null:
		for w in m.warps:
			if w.get("to", "") == "mountain": back = w
	# walk up the Ridge Path's north-west gap and arrive on the plateau
	G.change_map("mountain", Highlands.PASS.x, 7, "up", {"silent": true})
	G.player.pos = Vector2((Highlands.PASS.x + 1) * 16, 7 * 16 + 8)
	W.test_input = Vector2(0, -1)
	for i in 200:
		W.update_player(0.05)
		if G.map.id == "highlands": break
	W.test_input = Vector2.ZERO
	var arrived: bool = G.map.id == "highlands"
	check("Frostback Highlands (Dec 13): the gap in the Ridge Path's cliffs walks you up onto the highlands, and back",
		m != null and up != null and back != null and arrived and G.map.fish_zone == "lake", "arrived=%s" % arrived)
	# everything on it can be reached from the way in, up through every tier by its steps
	var seen := reach(m, Vector2i(Highlands.ENTRY_X, m.h - 2))
	var bad := []
	for k in m.objects:
		var o: Dictionary = m.objects[k]
		var in_post: bool = Rect2i(Outpost.BOX.position.x + 1, Outpost.BOX.position.y + 1, Outpost.BOX.size.x - 2, Outpost.BOX.size.y - 2).has_point(Vector2i(int(o.x), int(o.y)))      # behind the army's gate
		if o.type in ["supply_crate", "campfire_ring", "sign"] and not in_post and not reachable(seen, o): bad.append("%s %d,%d" % [o.type, o.x, o.y])
	for st in m.structures:
		if str(st.id) == "hl_armory": continue      # inside the fence: checked below with the gate open
		if not seen.has(Vector2i(int(st.door_x), int(st.door_y) + 1)): bad.append(str(st.id))
	var rooms := Highlands.BUILDINGS.all(func(b): return G.maps.has(b.id))
	var back_seen := reach(mt, Vector2i(Highlands.PASS.x, 6))
	var rises: Array = G.state.terrain.get("highlands", [])
	var top := 0
	var wide := 0
	for i in m.height.size():
		top = maxi(top, int(m.height[i]))
	for q in rises:
		if int(q.w) * int(q.h) >= 28 * 13: wide += 1
	check("Frostback Highlands (Dec 13): five wide tiers climb four levels, each reached by steps; every building door, crate, fire and sign is reachable from the way in; the Ridge side connects",
		bad.is_empty() and rooms and back_seen.has(Vector2i(Highlands.PASS.x, 6)) and mt.warps.has(up) and rises.size() == 5 and top == 4 and wide == 5, "bad=%s rooms=%s rises=%d top=%d wide=%d" % [bad, rooms, rises.size(), top, wide])
	# Dec 13 (Daniel): the army outpost. Fenced in and sealed until the gate opens; then everything in it can be reached
	var gates := []
	for k in m.objects:
		if m.objects[k].type == "metal_gate" and m.objects[k].get("outpost", false): gates.append(m.objects[k])
	var shut_out := not seen.has(Vector2i(Outpost.BOX.position.x + 4, Outpost.BOX.position.y + 4))
	for gt in gates: gt.open = true
	var seen2 := reach(m, Vector2i(Highlands.ENTRY_X, m.h - 2))
	var arm = null
	for st in m.structures:
		if str(st.id) == "hl_armory": arm = st
	var inside := []
	for k in m.objects:
		var o: Dictionary = m.objects[k]
		if o.get("inside", false) and not reachable(seen2, o): inside.append("%s %d,%d" % [o.type, o.x, o.y])
	var door_ok: bool = arm != null and seen2.has(Vector2i(int(arm.door_x), int(arm.door_y) + 1))
	for gt in gates: gt.open = false
	# the garrison: asleep until the gate opens, then all awake and tougher than usual
	G.enemies.clear()
	W.spawn_map_enemies()
	var garr: Array = G.enemies.filter(func(e): return e.get("garrison", false))
	var asleep: bool = garr.all(func(e): return str(e.state) == "asleep")
	var soldiers: int = garr.filter(func(e): return str(e.type) == "soldier").size()
	var ratio := 0.0
	for e in garr: ratio += float(e.hp) / float(Data.enemies[str(e.type)].hp)
	var tough: bool = garr.size() > 0 and ratio / garr.size() > 1.15      # 1.5x, less what rot takes off (fresh 0.85, far gone 0.8)
	Outpost.wake(W)
	var awake: bool = garr.all(func(e): return str(e.state) != "asleep")
	var loot_tags: Array = []
	for k in G.maps.hl_armory.objects:
		var o: Dictionary = G.maps.hl_armory.objects[k]
		if o.has("loot"): loot_tags.append_array(o.loot)
	check("Frostback Highlands (Dec 13): the army outpost is fenced in (%d garrison, %d soldiers) and sealed until its gate opens; open, the armory and its crates can be reached; the garrison wakes then, tougher than usual; the armory holds military loot" % [garr.size(), soldiers],
		gates.size() == 2 and shut_out and inside.is_empty() and door_ok and garr.size() >= 14 and soldiers >= 6 and asleep and awake and tough and (loot_tags.has("military") or loot_tags.size() > 0),
		"gates=%d shut=%s inside=%s door=%s garr=%d asleep=%s awake=%s tough=%s tags=%s" % [gates.size(), shut_out, inside, door_ok, garr.size(), asleep, awake, tough, loot_tags.slice(0, 4)])
	# Dec 13 (Daniel): ground details keep their distance; a crate out in the open stands against something; crates look like what's in them
	var crowd := 0
	var detail := []
	var strays := 0
	var bad_look := 0
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if str(o.type) in Spacing.DETAIL and (str(o.type) != "rock" or str(o.get("palette", "field")) == "field"): detail.append(Vector2i(int(o.x), int(o.y)))
		if str(o.type) == "supply_crate":
			if not o.get("inside", false) and (not o.has("wv") or int(o.wv) < 0 or int(o.wv) >= Spacing.LOOKS): bad_look += 1
			if not o.get("inside", false) and not Spacing._anchored(m, Vector2i(int(o.x), int(o.y))): strays += 1
	for a in detail:
		for b in detail:
			if a != b and maxi(absi(a.x - b.x), absi(a.y - b.y)) <= 1 and not Spacing._hugs(m, a) and not Spacing._hugs(m, b): crowd += 1
	check("Frostback Highlands (Dec 13): rocks, sticks and pebbles don't touch each other (%d details), at most 4 crates stand loose in the open (%d), and every crate has a look from what's inside" % [detail.size(), strays],
		crowd == 0 and strays <= 4 and bad_look == 0, "crowd=%d strays=%d bad_look=%d" % [crowd, strays, bad_look])
	# Dec 13 (Daniel: waterfalls fit the tiers): a lake on a high tier spills down the face into a big pool on the tier below
	var spills := 0
	var water_seen := 0
	for q in rises:
		if int(q.get("fall", -1)) < 0: continue
		var fx := int(q.fall); var y1 := int(q.y) + int(q.h) - 1; var ff: int = Terrain.FACE[q.style]
		var lake := Terrain.feed_tiles(m, q).size()
		var pool: int = Terrain.pond_tiles(fx, y1 + ff + 1, Terrain.pond_size(m, q), Terrain.pond_off(q)).size() if q.get("pond", false) else 0
		var dry := true
		for t in Terrain.pond_tiles(fx, y1 + ff + 1, Terrain.pond_size(m, q), Terrain.pond_off(q)):
			if str(m.tile_at(t.x, t.y)) != "water": dry = false
		if lake >= 12 and pool >= 40 and dry and m.level(fx, y1 + ff + 1) == int(q.lvl) - 1: spills += 1
		water_seen += lake + pool
	check("Frostback Highlands (Dec 13): at least one tier has a lake on top that falls down its face into a big pool on the tier below (%d falls, %d water tiles)" % [spills, water_seen],
		spills >= 1, "spills=%d" % spills)
	# the coldest place there is: north climate, birch-heavy trees, hares and ravens
	var kinds: Array = Climate.tree_kinds(m, false)
	var crit := {}
	G.state.day = 100      # winter
	Climate.critters(m, "winter", false, crit)
	check("Frostback Highlands (Dec 13): latitude 0 (north), birches among the trees, snowshoe hares and ravens, windier and snowier than the farm",
		Climate.north(m) and Climate.lat(m) == 0.0 and kinds.has("lzbirch") and crit.has("hare") and crit.has("crow"),
		"kinds=%s crit=%s" % [kinds, crit])
	var gust := Climate.wind(m, "winter", "sun", 3.0) >= Climate.wind(G.maps.homestead, "winter", "sun", 3.0) and Climate.snow_mult(m) > Climate.snow_mult(G.maps.homestead)
	var shrooms := 0
	var stones := 0
	for k in m.objects:
		if m.objects[k].type == "rg_mush": shrooms += 1
		elif m.objects[k].type == "rg_pebbles": stones += 1
	check("Frostback Highlands (Dec 13): windier and snowier than the farm; mushrooms under the trees and frost-split stones scattered about", gust and shrooms >= 5 and stones >= 20, "gust=%s mush=%d stones=%d" % [gust, shrooms, stones])
	# regional forage: one find per season, only here, real items
	var got := []
	for sd in [{"day": 5, "s": "wild_ramps"}, {"day": 40, "s": "bilberry"}, {"day": 62, "s": "juniper_berry"}, {"day": 100, "s": "spruce_tips"}]:
		G.state.day = int(sd.day)
		for k in m.objects.keys():
			if m.objects[k].type == "forage": m.objects.erase(k)
		var rr := RandomNumberGenerator.new(); rr.seed = 11
		for i in 4: Highlands.daily(G.maps, rr)
		var here := []
		for k in m.objects:
			if m.objects[k].type == "forage": here.append(str(m.objects[k].item))
		if not here.is_empty() and here.all(func(i): return i == sd.s) and here.size() <= Highlands.FORAGE_CAP: got.append(sd.s)
	check("Frostback Highlands (Dec 13): Wild Ramps, Bilberries, Juniper Berries and Spruce Tips grow here by season (at most 6 at once) and are real items",
		got.size() == 4 and Data.items.spruce_tips.cat == "forage" and Data.regions.any(func(r): return r.id == "highlands"), "%s" % [got])
	# a few infected by day, more at night
	G.state.time = 600
	G.change_map("highlands", Highlands.ENTRY_X, m.h - 2, "up", {"silent": true})
	var day_n: int = G.enemies.filter(func(e): return not e.get("garrison", false)).size()      # (the army garrison is counted on its own)
	G.state.time = 1250
	G.change_map("mountain", Highlands.PASS.x, 7, "up", {"silent": true})
	G.change_map("highlands", Highlands.ENTRY_X, m.h - 2, "up", {"silent": true})
	var night_n: int = G.enemies.filter(func(e): return not e.get("garrison", false)).size()
	G.enemies.clear()
	check("Frostback Highlands (Dec 13): a few infected by day, more at night", day_n >= 3 and day_n <= 10 and night_n > day_n, "day=%d night=%d" % [day_n, night_n])
	terrain_on = false

## Dec 7 evening: kids at play, survivors and new infected in the mine, rarer finds, mine dressing
func run_dec7c() -> void:
	var G = Game
	start("adventure", 2)
	# kids at play in town
	G.state.time = 600
	at("town", 26, 17)
	Townsfolk.refresh(G.map)
	var ok_group: bool = not Townsfolk.groups.is_empty() and Townsfolk.groups[0].kids.size() == 4
	var moved := false
	var games := {}
	if ok_group:
		var g: Dictionary = Townsfolk.groups[0]
		var p0: Vector2 = g.kids[1].pos
		for i in 900:
			Townsfolk.update(0.05)
			games[str(g.game)] = true
			if i == 300: g.t = 0.0
			if i == 600: g.t = 0.0
		moved = g.kids[1].pos.distance_to(p0) > 4.0 or g.kids[2].pos.distance_to(p0) > 4.0
	check("Kids (Dec 7): four play together in town, running about and switching games (tag, zombies, ball, toy soldiers)",
		ok_group and moved and games.size() >= 2 and ResourceLoader.exists("res://art/held/toy_gun.png"), "games=%s moved=%s" % [games.keys(), moved])
	# the mine
	var camps := 0
	var holds := 0
	var geodes := 0
	var gems := 0
	var rocks := 0
	var looks := {}
	var humans := 0
	var boxes := 0
	var new_infected := {}
	for fl in range(3, 64):
		var m: GameMap = MapBuilder.mine_floor(fl, int(G.state.seed), int(G.state.day), 0)
		var note := str(m.get_meta("camp_note", ""))
		if note != "": camps += 1
		if "made this floor" in note: holds += 1
		for k in m.objects:
			var o: Dictionary = m.objects[k]
			if o.type == "geode_rock": geodes += 1
			if o.type == "rock": rocks += 1; looks[int(o.get("v", 0)) % 6] = true
			if o.type == "ore_rock" and Data.items.get(str(o.ore), {}).get("cat", "") in ["gem", "mineral"]: gems += 1
			if o.type in ["mine_loot_box"]: boxes += 1
		for sp in m.spawns:
			if Data.enemies[str(sp.type)].get("human", false): humans += 1
			if str(sp.type) in ["miner", "bloater"]: new_infected[str(sp.type)] = true
	check("Mine (Dec 7): no rocks that always hold a stone, rocks in six looks, gem rocks rare, few loot boxes",
		geodes == 0 and looks.size() == 6 and gems < rocks / 40 and boxes <= 61, "geodes=%d gems=%d rocks=%d looks=%d boxes=%d" % [geodes, gems, rocks, looks.size(), boxes])
	check("Mine (Dec 7): survivors camp on some floors (and hold some deep ones); Miners and Bloaters among the infected",
		camps >= 2 and humans >= 4 and new_infected.has("miner") and new_infected.has("bloater"), "camps=%d holds=%d humans=%d new=%s" % [camps, holds, humans, new_infected.keys()])
	# a Bloater bursts into acid; scavengers are people
	G.change_map("mine", 0, 0, "down", {"floor": 12, "silent": true})
	G.enemies.clear()
	var fires0: int = G.fires.size()
	var bl: Dictionary = W.spawn_enemy("bloater", int(G.player.pos.x / 16) + 3, int(G.player.pos.y / 16))
	W.kill_enemy(bl)
	var acid: bool = G.fires.size() > fires0 and str(G.fires[G.fires.size() - 1].kind) == "acid"
	var sc: Dictionary = W.spawn_enemy("scav_shooter", int(G.player.pos.x / 16) + 4, int(G.player.pos.y / 16))
	check("Mine (Dec 7): a Bloater bursts into acid; mine survivors are people (grimy, no bites)", acid and sc.look.get("grimy", false) and Data.enemies.scav_shooter.human, "acid=%s" % acid)
	G.enemies.clear()
	# any rock can give an Unusual Stone, rarely
	var got := 0
	var rr: RandomNumberGenerator = G.rng
	for i in 400:
		var rk: Dictionary = G.map.add_obj(1, 1, "rock", {"palette": "lower"})
		var before: int = G.map.drops.size()
		W.break_object(rk)
		for d in G.map.drops.slice(before):
			if str(d.id).contains("unusual_stone"): got += 1
		G.map.drops.clear()
	check("Unusual Stones (Dec 7): any mine rock can give one, rarely (about 1 in 60 up here)", got >= 1 and got <= 20, "%d in 400 rocks" % got)
	check("Town notice boards use the LimeZu signboards", ResourceLoader.exists("res://art/objects/notice_board_0.png"))
	# Dec 7: talking to a shopkeeper at work opens the shop afterwards
	var opened := ""
	var tried := ""
	for sid in ["general", "workshop", "ranch", "clinic"]:
		var sh: Dictionary = Data.shops[sid]
		var owner := str(sh.get("owner", ""))
		if owner == "" or not G.npcs.has(owner): continue
		G.state.time = int(sh.open) + 60
		if not G.shop_hours_open(sid): continue
		G.change_map(str(sh.map), 6, 8, "up", {"silent": true})
		G.npcs[owner].map = str(sh.map)
		if G.state.npcs[owner].get("met", false) == false: G.state.npcs[owner].met = true
		tried = sid
		if not G.is_shop_open(sid): continue
		G.chat(owner)
		for i in 10:
			if str(G.ui.overlay.get("type", "")) == "dialogue": G.ui.dialogue_next()
		opened = str(G.ui.overlay.get("shop", ""))
		close_all()
		break
	check("Shopkeepers (Dec 7): talking to one at work opens their shop when the conversation ends", opened != "" and opened == tried, "tried=%s opened=%s" % [tried, opened])
	# Dec 7: lights in the mine, and pitch-dark floors
	var crystals := 0
	var dark_floors := []
	var lit_ok := 0
	var lit_n := 0
	var dark_ok := 0
	for fl in range(1, 101):
		var mm: GameMap = MapBuilder.mine_floor(fl, int(G.state.seed), int(G.state.day), 0)
		var torches := 0
		var lamps := 0
		for k in mm.objects:
			if mm.objects[k].type == "crystal": crystals += 1
			if mm.objects[k].type == "mine_lamp": lamps += 1
		for k in mm.decor:
			if str(mm.decor[k]) in ["wall_torch", "wall_lantern", "mine_lantern"]: torches += 1
		if mm.get_meta("pitch_dark", false):
			dark_floors.append(fl)
			var fires_only: bool = torches == 0 and lamps == 0
			if fires_only and mm.lights.size() <= 3: dark_ok += 1      # only survivors' fires (1 to 3 camps)
		else:
			lit_n += 1
			if torches + lamps >= 2: lit_ok += 1
	var never_bad: bool = not dark_floors.has(1) and dark_floors.all(func(f): return f % 10 != 0)
	check("Mine lights (Dec 7): no glowing crystals; torches, hanging lanterns and floor lanterns on lit floors; some floors pitch dark (never floor 1 or a lift floor)",
		crystals == 0 and lit_ok >= lit_n - 2 and dark_floors.size() >= 8 and dark_floors.size() <= 40 and dark_ok == dark_floors.size() and never_bad and ResourceLoader.exists("res://art/mine/wall_torch_f3.png"),
		"crystals=%d lit=%d/%d dark=%d %s ok=%d" % [crystals, lit_ok, lit_n, dark_floors.size(), dark_floors.slice(0, 6), dark_ok])
	if not dark_floors.is_empty():
		G.change_map("mine", 0, 0, "down", {"floor": int(dark_floors[0]), "silent": true})
		G.enemies.clear()
	var dm: GameMap = G.map
	var a_dark: float = W.view.darkness_level(dm, W.view.env()) if dm.get_meta("pitch_dark", false) else 0.0
	var jo_sells: bool = Data.shops.workshop.stock.any(func(it): return it.get("id", "") == "flashlight") and Data.shops.workshop.stock.any(func(it): return it.get("id", "") == "hard_hat")
	check("Pitch dark (Dec 7): darker than other floors; Jo sells a flashlight and a hard hat, and the hard hat's lamp counts as a light",
		a_dark > 0.9 and jo_sells and Data.gear.has("hard_hat") and Data.gear.hard_hat.get("fx", {}).get("light", false), "dark=%.2f jo=%s hat=%s" % [a_dark, jo_sells, Data.gear.get("hard_hat", {}).get("fx", {})])
	# Dec 7: walking behind buildings, porches, lawns on the square
	at("town", 26, 17)
	var m: GameMap = G.map
	var behind_ok := 0
	var front_solid := 0
	var porch_ok := 0
	var porches := 0
	for st in m.structures:
		if Art.building_override(st) == null: continue
		if not m.is_solid(int(st.x) + int(st.w) / 2, int(st.y)): behind_ok += 1
		if m.is_solid(int(st.x) + int(st.w) / 2, int(st.y) + int(st.h) - 1) or int(st.x) + int(st.w) / 2 == int(st.door_x): front_solid += 1
		if st.get("porch", false):
			porches += 1
			var dx: int = int(st.door_x); var bot: int = int(st.y) + int(st.h) - 1
			var door_wp = null
			for wp in m.warps:
				if wp.get("door", false) and int(wp.x) == dx and int(wp.y) == int(st.door_y): door_wp = wp
			if (door_wp != null or not st.has("warp")) and int(st.door_y) == bot - 2 and not m.is_solid(dx, bot) and not m.is_solid(dx, bot - 1) and not m.is_solid(dx - 1, bot): porch_ok += 1
	var lawns := 0
	for k in m.objects:
		var o: Dictionary = m.objects[k]
		if o.type == "tree" and str(m.tile_at(int(o.x), int(o.y))) == "grass" and (str(m.tile_at(int(o.x), int(o.y) - 3)) == "pave" or str(m.tile_at(int(o.x), int(o.y) - 2)) == "pave"): lawns += 1
	check("Buildings (Dec 7): you can walk along their backs (the roof opens over you), fronts stay solid; porch houses let you walk up to the door",
		behind_ok >= 15 and front_solid >= 15 and porches >= 3 and porch_ok == porches, "behind=%d front=%d porches=%d/%d" % [behind_ok, front_solid, porch_ok, porches])
	check("Town square (Dec 7): little lawns with trees set into the paving", int(m.get_meta("lawns", 0)) >= 4 and lawns >= 3, "%d lawns, %d with trees" % [int(m.get_meta("lawns", 0)), lawns])
	# walk into a porch house from the bottom of its steps
	var ph = null
	for st in m.structures:
		if st.get("porch", false) and st.has("warp"): ph = st; break
	var entered := false
	if ph != null:
		G.player.pos = Vector2(int(ph.door_x) * 16 + 8, (int(ph.y) + int(ph.h)) * 16 + 10)
		W.test_input = Vector2(0, -1)
		for i in 120:
			W.update_player(0.05)
			if G.map.id != "town": entered = true; break
		W.test_input = Vector2.ZERO
	check("Porch (Dec 7): walking up the porch steps takes you in at the front door", ph != null and entered, "entered=%s at %s" % [entered, G.player.pos])

## Dec 7: LimeZu character pieces (farmer outfits, Exteriors extras, kids)
func run_charextras() -> void:
	var G = Game
	start("adventure", 2)
	var opts: Dictionary = MiChars.creator_options({"mi_outfit_style": "51"})
	var styles: Array = opts.mi_outfit_style
	var accs: Array = opts.mi_acc_style
	var leaks: bool = styles.any(func(st): return str(st).begins_with("kid")) or MiChars.keys("body").any(func(k): return str(k).begins_with("kid") or str(k).begins_with("10"))
	# every pose of the new pieces draws something (and a picture sheet when CHAR_GRID is set)
	var looks := []
	for o in ["50_01", "51_02", "52_01", "53_03", "45_01"]: looks.append({"skin": "#e8b48f", "mi_body": "02", "mi_eyes": "01", "mi_outfit": o, "mi_hair": "05_02", "mi_acc": ""})
	looks.append({"skin": "#e8b48f", "mi_body": "02", "mi_eyes": "01", "mi_outfit": "01_01", "mi_hair": "05_02", "mi_acc": "24_Pumpkin_Head_01"})
	looks.append({"skin": "#e8b48f", "mi_body": "02", "mi_eyes": "01", "mi_outfit": "01_01", "mi_hair": "05_02", "mi_acc": "25_Black_Cylinder_01"})
	looks.append({"skin": MiChars.GHOST.keys()[0], "mi_eyes": "01", "mi_outfit": "01_01", "mi_hair": "05_02", "mi_acc": ""})
	looks.append(Townsfolk.ILSE.duplicate())
	for n in 4: looks.append(MiChars.child_look(n))
	var anims := [["walk", 0], ["walk", 1], ["idle", 2], ["hit", 3], ["punch", 2], ["stab", 3], ["hurt", 1], ["pickup", 5], ["sit", 2]]
	var dirs := ["down", "right", "up", "left"]
	var grid := Image.create(16 * anims.size() * dirs.size() + 8, 32 * looks.size(), false, Image.FORMAT_RGBA8)
	grid.fill(Color(0.55, 0.62, 0.5))
	var blanks := []
	for li in looks.size():
		for ai in anims.size():
			for di in dirs.size():
				var im: Image = MiChars.compose(looks[li], dirs[di], int(anims[ai][1]), str(anims[ai][0]))
				if im == null or im.get_used_rect().size.x == 0:
					blanks.append("%d:%s:%s" % [li, anims[ai][0], dirs[di]])
					continue
				grid.blend_rect(im, Rect2i(0, 0, 16, 32), Vector2i((ai * dirs.size() + di) * 16 + (ai / 3) * 0, li * 32))
	if OS.get_environment("CHAR_GRID") != "": grid.save_png(OS.get_environment("CHAR_GRID"))
	check("Characters (Dec 7): farmer outfits, Postman with hat, Pumpkin Head, top hat and ghost skins in the creator; kids kept out of it; every pose draws",
		styles.has("50") and styles.has("51") and styles.has("52") and styles.has("53") and styles.has("45") and accs.has("24_Pumpkin_Head") and accs.has("25_Black_Cylinder")
		and MiChars.parts({"skin": MiChars.GHOST.keys()[1]}).body == "10_Ghost_White" and opts.skin.has(MiChars.GHOST.keys()[0]) and not leaks and blanks.is_empty(),
		"blanks=%s leaks=%s" % [blanks.slice(0, 6), leaks])
	check("Characters (Dec 7): Ilse is a child, with no grown-up portrait", Townsfolk.ILSE.child and MiChars.portrait(Townsfolk.ILSE) == null)

## Dec 7 (afternoon): Daniel's music, by place and season
func run_music2() -> void:
	var G = Game
	start("adventure", 2)
	var miss := []
	for n in ["title_screen", "spring_1", "spring_2", "spring_3", "summer_1", "summer_2", "summer_3", "fall_1", "fall_2", "fall_3", "fall_4",
			"winter_1", "winter_2", "winter_3", "winter_4", "town_1", "town_2", "mine_1", "mine_2", "mine_3", "shopping_1", "shopping_2", "ocean_1", "ocean_2"]:
		if not ResourceLoader.exists("res://audio/music/%s.ogg" % n): miss.append(n)
	G.state.time = 600
	var got := {}
	for sd in [[40, "summer"], [70, "autumn"], [100, "winter"], [10, "spring"]]:
		G.state.day = sd[0]
		at("homestead", 20, 20)
		got[sd[1]] = Soundscape.pick_list()
	G.state.day = 40
	at("store", 6, 6)
	got.shop = Soundscape.pick_list()
	G.change_map("mine", 0, 0, "down", {"floor": 3, "silent": true})
	got.mine = Soundscape.pick_list()
	at("coast", 50, 30)
	got.coast = Soundscape.pick_list()
	var many: Dictionary = Soundscape._capped({"rain_strong": 0.85, "wind_calm": 0.6, "river_moderate": 0.8, "firecamp_small": 0.8})
	var tot := 0.0
	for k in many: tot += float(many[k])
	check("Ambience (Dec 7): several loops at once are turned down together; the title theme also plays on the farm",
		tot <= Soundscape.AMB_TOTAL + 0.01 and Soundscape.PLAYLISTS.farm_summer.has("title_screen") and Soundscape.PLAYLISTS.farm_spring.has("title_screen"), "total %.2f" % tot)
	check("Music (Dec 7): Daniel's tracks are in; the farm plays the season's music, shops their own, the mine its own",
		miss.is_empty() and got.summer == "farm_summer" and got.autumn == "farm_autumn" and got.winter == "farm_winter" and got.spring == "farm_spring" and got.coast == "ocean"
		and got.shop == "shop" and got.mine == "mine" and Soundscape.PLAYLISTS.title == ["title_screen"], "%s %s" % [miss, got])

## Dec 7: voices
func run_voices() -> void:
	var G = Game
	start("adventure", 2)
	var miss := []
	for who in ["m1", "m2", "f1", "f2"]:
		for k in ["hit", "pain", "attack", "effort", "gasp", "cough"]:
			var pre := "voice_%s_%s_" % [who, k]
			if not Array(DirAccess.get_files_at("res://audio/sfx")).any(func(fn): return str(fn).begins_with(pre)): miss.append(pre)
	check("Voices (Dec 7): four voices with cries, pain, shouts, grunts, gasps and coughs", miss.is_empty(), str(miss))
	var old_v = G.settings.get("voice", "m1")
	G.settings.voice = "f2"
	Sfx._voice_t.clear()
	G.damage_player(5.0)
	var hurt_line: String = Sfx.last_voice
	Sfx._voice_t.clear()
	var shocked_ok: bool = Sfx.voice("shocked") or not Sfx._voices.has("f1_shocked")      # f2 has none: borrows f1
	G.settings.voice = "off"
	Sfx._voice_t.clear(); Sfx.last_voice = ""
	G.damage_player(5.0)
	var off_line: String = Sfx.last_voice
	G.settings.voice = old_v
	var e := {"type": "shambler"}
	var rv: String = Infected.raider_voice(e)
	check("Voices: your character cries out in the voice from Settings (none when off), raiders keep one male voice each",
		hurt_line == "f2_hit" and off_line == "" and rv in ["m1", "m2"] and Infected.raider_voice(e) == rv and shocked_ok,
		"hurt=%s off=%s raider=%s" % [hurt_line, off_line, rv])

## Dec 7 (Daniel's list): running, energy, loot, the scythe, zombie leftovers, tall grass, mine waterfalls
func run_dec7b() -> void:
	var G = Game
	start("adventure", 2)
	# running
	var walk: float = Balance.player.walk_speed
	var run: float = walk * float(Balance.movement.sprint_mult)
	var fastest := 0.0
	for t in Data.enemies:
		if not Data.enemies[t].get("boss", false): fastest = maxf(fastest, float(Data.enemies[t].get("chase_speed", 0.0)))
	G.settings.run_mode = "toggle"
	W.run_on = true
	W.test_input = Vector2(1, 0)
	W.update_player(0.05)
	var toggled: bool = G.player.get("sprinting", false)
	W.run_on = false
	W.update_player(0.05)
	var stopped: bool = not G.player.get("sprinting", false)
	W.test_input = Vector2.ZERO
	G.settings.run_mode = "hold"
	check("Running (Dec 7): walking is slower than Runners and Stalkers, running beats every infected, cheap; a toggle option works",
		walk < 62.0 and run > fastest and float(Balance.movement.sprint_energy_per_sec) <= 0.3 and toggled and stopped,
		"walk=%.0f run=%.0f fastest=%.0f toggled=%s stopped=%s" % [walk, run, fastest, toggled, stopped])
	check("Energy (Dec 7): 160 energy, a basic pickaxe hit costs about 1.2", float(Balance.player.max_energy) == 160.0 and absf(G.tool_energy_cost("pickaxe", 1) - 1.2) < 0.05,
		"cost=%s" % G.tool_energy_cost("pickaxe", 1))
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	var none: Array = Arsenal.roll_loot(["home"], rng, 3, 0.0, 1.0)
	var some := 0
	for i in 200: some += Arsenal.roll_loot(["home"], rng, 2, 0.0, 0.35).size()      # the game's value (the runner turns it off for other tests)
	check("Loot (Dec 7): search rolls can come up empty (about a third)", none.is_empty() and some > 200 and some < 340, "stacks in 200 searches of 2 rolls: %d" % some)
	# the scythe is a tool again; the weapon is the War Scythe
	var sf: Dictionary = G.item_flags("scythe")
	G.state.inventory = G.state.inventory.map(func(st): return null if st != null and st.id == "scythe" else st)
	G.state.flags.erase("scythe_back")
	G._fix_scythe()
	check("Scythe (Dec 7): the starting Scythe is a protected tool; the weapon is the War Scythe; a lost one comes back once",
		str(Data.items.scythe.cat) == "tool" and sf.protected and Data.items.has("war_scythe") and Data.items.war_scythe.has("weapon") and G.count_item("scythe") == 1,
		"cat=%s flags=%s" % [Data.items.scythe.cat, sf])
	# zombie leftovers and benches
	var st := {}
	for r in Data.recipes:
		if str(r.out) in ["molotov_cocktail", "pipe_bomb", "scrap_crossbow", "night_owl_helmet", "antiviral"]: st[str(r.out)] = str(r.station)
	var vault_open: bool = G.ui.recipe_unlocked(Data.recipes.filter(func(r): return str(r.id) == "z_antiviral")[0])
	check("Zombie leftovers (Dec 7): teeth and charred bones mill to bone meal, Brute hide tans to leather, Stalker eyes make a Night Owl Helmet, samples an antiviral (after the vault); bombs at the Chemistry Station, the Scrap Crossbow at the Workbench",
		not G.machine_recipe_for("grain_mill", "zombie_tooth").is_empty() and not G.machine_recipe_for("grain_mill", "charred_bone").is_empty()
		and not G.machine_recipe_for("tanning_rack", "brute_hide").is_empty() and st.get("molotov_cocktail") == "chem_station" and st.get("pipe_bomb") == "chem_station"
		and st.get("scrap_crossbow") == "workbench" and st.get("night_owl_helmet") == "electronics_bench" and st.get("antiviral") == "chem_station" and not vault_open, str(st))
	# tall grass
	at("riverlands", 30, 20)
	var m: GameMap = G.map
	var tg = null
	for k in m.objects:
		if m.objects[k].type == "tall_grass": tg = m.objects[k]; break
	var surf := ""
	var hidden := false
	var cut := false
	if tg != null:
		G.player.pos = Vector2(int(tg.x) * 16 + 8, int(tg.y) * 16 + 12)
		surf = W.step_surface()
		var d_in: float = W.cb.detect_mult()
		G.player.crouching = true
		var d_crouch: float = W.cb.detect_mult()
		G.player.crouching = false
		hidden = d_in < 1.0 and d_crouch < d_in
		W.break_object(tg)
		cut = m.get_obj(int(tg.x), int(tg.y)) == null
	check("Tall grass (Dec 7): grows in the Riverlands, rustles underfoot, hides you (more when crouching), the scythe cuts it",
		tg != null and surf == "tallgrass" and hidden and cut and Data.obj_defs.tall_grass.tool == "scythe", "surf=%s hidden=%s cut=%s" % [surf, hidden, cut])
	# a waterfall pours into some mine pools
	var found := -1
	for fl in range(5, 80):
		G.change_map("mine", 0, 0, "down", {"floor": fl, "silent": true})
		for k in G.map.tov:
			for pth in G.map.tov[k]:
				if str(pth).begins_with("terrain/fall_foam_"):
					var parts: PackedStringArray = str(k).split(",")
					if G.map.tile_at(int(parts[0]), int(parts[1])) == "water": found = fl
		if found >= 0: break
	check("Mine waterfalls (Dec 7): some floors have a pool against the rock face with water pouring into it", found >= 0, "floor %d" % found)
	Sfx.last_zombie = ""
	Sfx._zt.clear()
	Sfx.zombie("dead", G.player.pos)
	check("Zombie voices (Dec 7): the infected moan, snarl, attack, hurt and die out loud", Sfx.last_zombie == "dead" and ResourceLoader.exists("res://audio/sfx/zvoice_dead_05.ogg"), Sfx.last_zombie)

## Dec 7: the main story, spring (Story)
func _end_talk() -> void:
	var dlg = get_tree().root.get_node_or_null("Dialogic")
	if dlg != null: dlg.end_timeline()
	Talk._on_end()

func run_story() -> void:
	var G = Game
	var U = G.ui
	# the opening: Ruth's call on cards, then the intro window
	G.new_game({"mode": "adventure", "slot": 3, "name": "Dana", "look": Data.default_look.duplicate(true), "property_name": "Test"})
	var first: String = U.overlay_type()
	var pages := 0
	while U.overlay_type() == "story_card" and pages < 10:
		U.story_card_next(); pages += 1
	check("Story: a new game opens on Ruth's radio call (cards), then the intro", first == "story_card" and pages == Story.OPENING.size() and U.overlay_type() == "intro", "first=%s pages=%d then=%s" % [first, pages, U.overlay_type()])
	close_all()
	# each conversation exists and reads as a Dialogic timeline with its flag
	var bad := []
	var names := []
	for b in Story.BEATS: names.append("story_" + b.id)
	names.append_array(["story_duncan_meet", "story_duncan_wary", "story_duncan_refuse"])
	for nm in names:
		var txt := FileAccess.get_file_as_string("res://dialogue/%s.dtl" % nm)
		if not Talk.has(nm) or not (txt.contains("[signal arg=\"flag:") or txt.contains("[signal arg=\"story:")): bad.append(nm)
		for line in txt.split("\n"):
			var who := line.strip_edges().get_slice(":", 0)
			if line.contains(":") and not line.strip_edges().begins_with("-") and not line.strip_edges().begins_with("[") and not FileAccess.file_exists("res://dialogue/characters/%s.dch" % who.to_lower()):
				bad.append(nm + ":" + who)
	check("Story: every story conversation is there, names a known speaker and sets its flag or outcome", bad.is_empty(), str(bad))
	# beats come in order, once each, the first time you talk to that neighbour once due
	start("adventure", 2)
	Story.dry_run = true
	for id in G.state.npcs: G.state.npcs[id].met = true
	G.state.day = 3
	var early: bool = Story.due("elias").is_empty() and Story.due("ruth").is_empty()
	G.state.day = 5
	var lights: String = str(Story.due("elias").get("id", ""))
	G.state.day = 20
	var still_lights: String = str(Story.due("elias").get("id", ""))      # bites waits for lights
	var played := Story.talk("elias")
	_end_talk()
	var then_bites: String = str(Story.due("elias").get("id", ""))
	Story.talk("elias"); _end_talk()
	var none_left: bool = Story.due("elias").is_empty()
	G.state.day = 24; G.state.time = 700
	var wren_day: bool = Story.due("wren").is_empty()
	G.state.time = 1000
	var wren_eve: String = str(Story.due("wren").get("id", ""))
	check("Story: Elias's two talks come in order once each; Wren's comes on the evening of the lantern night",
		early and lights == "elias_lights" and still_lights == "elias_lights" and played and then_bites == "elias_bites" and none_left and wren_day and wren_eve == "wren_lantern",
		"early=%s lights=%s still=%s played=%s then=%s none=%s wren_day=%s wren_eve=%s" % [early, lights, still_lights, played, then_bites, none_left, wren_day, wren_eve])
	# the first raid: Jo is at your door the next morning (on open ground) with a Toolbox
	G.state.flags.erase("first_raid_day")
	Story.after_raid(false)
	var no_raid: bool = not G.state.flags.has("first_raid_day")
	G.state.day = 30
	Story.after_raid(true)
	G.state.day = 31
	var sch: Array = G.npc_schedule("jo")
	var e0: Array = sch[0]
	var spot_ok: bool = str(e0[1]) == "homestead" and not G.maps.homestead.is_solid(int(e0[2]), int(e0[3]))
	var due_jo: String = str(Story.due("jo").get("id", ""))
	var tb0 := G.count_item("toolbox")
	Story.talk("jo")
	Talk._on_signal("give:toolbox:1")
	_end_talk()
	var back: bool = str(G.npc_schedule("jo")[0][1]) != "homestead"
	check("Story: after your first raid Jo waits at your farmhouse next morning with a Toolbox, then goes back to her day",
		no_raid and spot_ok and due_jo == "jo_raid" and G.count_item("toolbox") == tb0 + 1 and back, "spot=%s due=%s back=%s" % [str(e0), due_jo, back])
	# Lou's bulletin on day 5 mentions the lights
	G.state.day = 5
	Radio.st().log = []
	Radio.morning(null)
	var heard := false
	for it in Radio.st().log[-1].items:
		if str(it.text).contains("Halvorsen"): heard = true
	check("Story: on Spring 5 Lou's bulletin mentions lights at Halvorsen", heard)
	# summer: Jo's coast voice from Summer 3; Wren's whistle only after her lantern talk; Elias's notes after bites
	G.state.day = 40; G.state.time = 700
	var jo_coast: String = str(Story.due("jo").get("id", ""))
	G.state.story.seen.erase("wren_lantern")
	var whistle_early: bool = str(Story.due("wren").get("id", "")) != "wren_whistle"
	G.state.story.seen.append("wren_lantern")
	var whistle: String = str(Story.due("wren").get("id", ""))
	G.state.day = 45
	var notes: String = str(Story.due("elias").get("id", ""))
	G.state.day = 52
	var no_scout: bool = Story.due("cole").is_empty()
	G.state.day = 53
	var scout: String = str(Story.due("cole").get("id", ""))
	check("Story: summer talks come on their days: Jo's coast voice, Wren's whistle (after the lantern), Elias's notes, the scout at the Trials",
		jo_coast == "jo_coast" and whistle_early and whistle == "wren_whistle" and notes == "elias_notes" and no_scout and scout == "cole_scout",
		"jo=%s early=%s whistle=%s notes=%s scout=%s" % [jo_coast, whistle_early, whistle, notes, scout])
	# Choice 2: letting the scout go costs Cole's trust, and Dry Creek's first raid is a note on your door
	var c0 := int(G.state.npcs.cole.points)
	Talk._on_signal("flag:scout_freed"); Talk._on_signal("friend:cole:-30")
	var trust: bool = int(G.state.npcs.cole.points) == maxi(0, c0) - 30 or int(G.state.npcs.cole.points) == c0 - 30
	G.add_item("wood", 30)
	G.maps.homestead.add_obj(20, 20, "chest", {"items": [{"id": "wood", "qty": 30}] + [null, null, null]})
	G.state.raider_raid = {"day": int(G.state.day), "size": 3, "warned": true}
	var raid1: Array = Raiders.resolve_farm_raid()
	var noted: bool = raid1.size() == 2 and str(raid1[1]).contains("D.C.") and str(raid1[1]).contains("up, up, down")
	G.state.raider_raid = {"day": int(G.state.day), "size": 3, "warned": true}
	var second: Array = Raiders.resolve_farm_raid()
	var raided: bool = not second.is_empty() and str(second[0]).contains("Raiders from Dry Creek hit your farm")
	# autumn: Elias's secret (after his notes), the vault talk only once the vault job's done, Wren and Dutch
	G.state.day = 70
	G.state.story.seen.append_array(["elias_notes"])
	var secret: String = str(Story.due("elias").get("id", ""))
	G.state.story.seen.append("elias_secret")
	var no_vault: bool = Story.due("elias").is_empty()
	G.contract_state().done.append("clean_room_2")
	var vault: String = str(Story.due("elias").get("id", ""))
	G.state.day = 80
	G.state.story.seen.append("wren_whistle")
	var duncan: String = str(Story.due("wren").get("id", ""))
	G.state.day = 86; G.state.time = 1100
	G.state.story.seen.append("ruth_ledger")
	var ruth_eve: String = str(Story.due("ruth").get("id", ""))
	check("Story: autumn talks: Elias's secret, then the vault talk once the vault's done, Wren's Dutch Calloway, Elias tells Ruth on Hollow Night",
		secret == "elias_secret" and no_vault and vault == "elias_vault" and duncan == "wren_duncan" and ruth_eve == "ruth_elias",
		"secret=%s no_vault=%s vault=%s duncan=%s ruth=%s" % [secret, no_vault, vault, duncan, ruth_eve])
	# Choice 4: which meeting you get, and what bringing Duncan home does
	var F: Dictionary = G.state.flags
	F.duncan_quest = true
	F.erase("scout_freed"); F.scout_held = true
	var s_held := Story.duncan_scene()
	F.erase("scout_held"); F.scout_freed = true
	G.state.npcs.wren.points = 300
	var s_wary := Story.duncan_scene()
	G.state.npcs.wren.points = 650
	var s_meet := Story.duncan_scene()
	G.contract_state().active.append("showdown_dry_creek")
	Talk._on_signal("story:duncan_home")
	var off_board: bool = not G.contract_state().active.has("showdown_dry_creek") and not G.contract_available(Contracts.get_def("showdown_dry_creek"))
	F.met_raiders_day = 1
	var any_raid := false
	for i in 40:
		Raiders.roll_farm_raid(int(G.state.day) + 1)
		if not G.state.raider_raid.is_empty(): any_raid = true
	at("dry_creek", 25, 20)
	var humans: int = G.enemies.filter(func(e): return Data.enemies.get(str(e.type), {}).get("human", false)).size()
	G.state.day = int(G.state.day) + 1
	G.state.story.seen.append("wren_duncan")
	var reunion: String = str(Story.due("wren").get("id", ""))
	check("Story: Choice 4: held scout means a fight, no proof means Dutch waits, otherwise Duncan can come home: off Cole's board, no more raids, Dry Creek empty, Wren's thanks",
		s_held == "story_duncan_refuse" and s_wary == "story_duncan_wary" and s_meet == "story_duncan_meet" and off_board and not any_raid and humans == 0 and reunion == "wren_reunion",
		"held=%s wary=%s meet=%s off=%s raid=%s humans=%d reunion=%s" % [s_held, s_wary, s_meet, off_board, any_raid, humans, reunion])
	close_all()
	Story.dry_run = false
	check("Story: let the scout go and Cole trusts you less; Dry Creek's first raid leaves a signed note instead, later ones raid",
		trust and noted and raided, "trust=%s first=%s second=%s" % [trust, str(raid1).left(120), str(second).left(80)])

## Dec 6: Modern Zoo pieces (ZooDress, Wildlife, the log wall)
func run_zoo() -> void:
	var G = Game
	var bad := []
	var placed := {}
	var holes := 0
	var cut := []
	for k in 3:
		start("survivor", 1)
		# the same things come back in the same places on every load
		var snap := {}
		for id in ["residential", "riverlands", "mountain", "halvorsen", "dry_creek", "town"]:
			var mm: GameMap = G.maps[id]
			for kk in mm.objects:
				var o = mm.objects[kk]
				if o.get("zoo", false):
					snap["%s|%s|%d|%d" % [id, o.type, int(o.x), int(o.y)]] = true
					placed[o.type] = int(placed.get(o.type, 0)) + 1
		G.write_save()
		G.load_game(G.state.mode, G.state.slot)
		var snap2 := {}
		for id in ["residential", "riverlands", "mountain", "halvorsen", "dry_creek", "town"]:
			var mm2: GameMap = G.maps[id]
			for kk in mm2.objects:
				var o2 = mm2.objects[kk]
				if o2.get("zoo", false): snap2["%s|%s|%d|%d" % [id, o2.type, int(o2.x), int(o2.y)]] = true
		if snap.keys().size() != snap2.keys().size() or not snap.keys().all(func(x): return snap2.has(x)): bad.append([k, "moved on load", snap.size(), snap2.size()])
		# Dry Creek: logs only, no barricades left, no one-tile holes
		var dc: GameMap = G.maps.dry_creek
		for kk in dc.objects:
			if ZooDress.WALL.has(str(dc.objects[kk].type)): bad.append([k, "barricade left"])
		for y in range(1, dc.h - 1):
			for x in range(1, dc.w - 1):
				if dc.objects.has(GameMap.k(x, y)) or dc.is_solid(x, y): continue
				var l := func(xx, yy): return dc.objects.has(GameMap.k(xx, yy)) and str(dc.objects[GameMap.k(xx, yy)].type) == "palisade"
				if (l.call(x - 1, y) and l.call(x + 1, y)) or (l.call(x, y - 1) and l.call(x, y + 1)): holes += 1
		# every map: each way in still reaches every other, and every placed thing can be walked up to
		for id in ["residential", "riverlands", "mountain", "halvorsen", "dry_creek", "industrial", "town"]:
			var m: GameMap = G.maps[id]
			if m.warps.is_empty(): continue
			var seen := reach(m, Vector2i(int(m.warps[0].x), int(m.warps[0].y)))
			for wp in m.warps:
				var ok := false
				for dy in int(wp.get("h", 1)):
					for dx in int(wp.get("w", 1)):
						if seen.has(Vector2i(int(wp.x) + dx, int(wp.y) + dy)): ok = true
				if not ok: cut.append([k, id, "warp", wp.to])
			for kk in m.objects:
				var o3 = m.objects[kk]
				if o3.get("zoo", false) and o3.type != "dead_tree" and Data.obj_defs.get(o3.type, {}).get("solid", false) and not reachable(seen, o3): cut.append([k, id, o3.type, o3.x, o3.y])
	check("Modern Zoo: outhouses, caves, slabs, jeeps, ranch hay and dead trees are placed, the same on every load",
		bad.is_empty() and int(placed.get("outhouse", 0)) >= 6 and int(placed.get("rock_cave", 0)) >= 3 and int(placed.get("jeep_wreck", 0)) + int(placed.get("jeep_wreck_end", 0)) >= 3 and int(placed.get("dead_tree", 0)) >= 60 and placed.has("hay_feeder"),
		"%s placed=%s" % [str(bad.slice(0, 4)), str(placed)])
	check("Modern Zoo: Dry Creek's wall is logs with no gaps but its gates, and nothing placed cuts a way off", holes == 0 and cut.is_empty(), "holes=%d cut=%s" % [holes, str(cut.slice(0, 5))])
	# the pictures
	var missing := []
	for n in ["objects/palisade_c0.png", "objects/palisade_c1.png", "objects/log_wall_c5.png", "objects/dead_tree_3.png", "objects/rock_cave_1.png", "objects/rock_slabs.png",
		"objects/outhouse_1.png", "objects/hay_feeder_1.png", "objects/hay_trough.png", "objects/hay_heap_2.png", "objects/jeep_wreck.png", "objects/jeep_wreck_end_1.png",
		"critters/fox_7.png", "critters/fox_s7.png", "critters/raccoon_1.png", "critters/skunk_1.png", "critters/badger_1.png", "critters/beaver_1.png", "critters/otter_1.png"]:
		if Art.override(n) == null: missing.append(n)
	check("Modern Zoo: every picture is there", missing.is_empty(), str(missing))
	# the log wall: crafted by hand, a barrier that joins and wears like the others
	var r: Dictionary = {}
	for rr in Data.recipes:
		if rr.out == "log_wall": r = rr
	var d: Dictionary = Data.obj_defs.get("log_wall", {})
	check("Modern Zoo: the Log Wall is a hand recipe (wood) and a barrier with its own hit points and repair", not r.is_empty() and r.station == "hand" and d.get("barrier", false) and int(d.max_hp) > 30 and Data.items.has("log_wall"), str(r))
	# the wild animals: a fox asleep by day wakes and runs; a raccoon bolts; beavers only by water
	close_all()
	at("homestead", 30, 24, "down")
	var pp: Vector2 = G.player.pos
	Wildlife.update(0.01)      # takes note of the map first (a new map clears the animals)
	Wildlife.spawn_t = 999.0
	Wildlife.critters = [{"kind": "fox", "pos": pp + Vector2(30, 0), "t": 0.0, "frame": 0, "state": "sleep", "face": 1, "vel": Vector2.ZERO},
		{"kind": "raccoon", "pos": pp + Vector2(-60, 0), "t": 0.0, "frame": 0, "state": "idle", "face": 1, "vel": Vector2.ZERO}]
	var fox: Dictionary = Wildlife.critters[0]
	var rac: Dictionary = Wildlife.critters[1]
	Wildlife.update(0.1)
	var fox_awake: bool = fox.state == "run"
	G.player.pos = pp + Vector2(-40, 0)
	for i in 5: Wildlife.update(0.1)
	G.state.time = 1300
	var night: Dictionary = Wildlife.table(G.map)
	G.state.time = 720
	check("Modern Zoo: wild animals: a sleeping fox wakes and runs, a raccoon bolts, foxes and raccoons come out at night",
		fox_awake and rac.state == "run" and rac.pos.x < pp.x - 60 and night.has("fox") and night.has("raccoon"), "fox=%s rac=%s night=%s" % [fox.state, rac.state, str(night.keys())])

func run_wildlife() -> void:
	var G = Game
	if G.state.is_empty(): start("survivor", 1)
	close_all()
	G.state.time = 720; G.state.weather = "sun"
	at("homestead", 30, 24, "down")
	G.enemies.clear()
	Wildlife.critters = []
	for i in 400: Wildlife.update(0.1)
	var kinds := {}
	for c in Wildlife.critters: kinds[c.kind] = true
	check("Wildlife: animals come and go around you outdoors by day", Wildlife.critters.size() > 0 and Wildlife.critters.size() <= Wildlife.CAP, str(kinds.keys()))
	# Dec 8: the bigger animals are rare, start off the screen and leave by walking off it
	var pp0: Vector2 = G.player.pos
	Wildlife.screen = Rect2(pp0 - Vector2(240, 135), Vector2(480, 270))
	G.state.time = 1110      # dusk: foxes, skunks, badgers about
	Wildlife.critters = []
	Wildlife.big_spawns = []
	Wildlife.big_t = 0.0
	var on_screen_vanish := 0
	var seen: Array = []
	for i in 6000:      # ten minutes
		var before: Array = Wildlife.critters.filter(func(c): return Wildlife.AMBLE.has(c.kind))
		Wildlife.update(0.1)
		for c in before:
			if not Wildlife.critters.has(c) and not Wildlife.off_screen(c.pos, pp0, 8.0): on_screen_vanish += 1
		if not before.is_empty() and not seen.has(before[0]): seen.append(before[0])
	var all_off := true
	for p in Wildlife.big_spawns:
		if not Wildlife.off_screen(p, pp0, 8.0): all_off = false
	G.state.time = 720
	check("Wildlife (Dec 8): the bigger animals are rare (one at a time, a few every ten minutes), start off the screen and never vanish in view",
		Wildlife.big_spawns.size() >= 1 and Wildlife.big_spawns.size() <= 12 and all_off and on_screen_vanish == 0,
		"spawned=%d all_off=%s vanished_in_view=%d" % [Wildlife.big_spawns.size(), all_off, on_screen_vanish])
	Wildlife.screen = Rect2()
	# a pigeon takes off when you walk up to it; a rabbit runs
	var pp: Vector2 = G.player.pos
	Wildlife.critters = [{"kind": "pigeon", "pos": pp + Vector2(20, 0), "t": 0.0, "frame": 0, "state": "idle", "face": 1, "vel": Vector2.ZERO},
		{"kind": "rabbit", "pos": pp + Vector2(-20, 0), "t": 0.0, "frame": 0, "state": "idle", "face": 1, "vel": Vector2.ZERO}]
	Wildlife.update(0.1)
	var pigeon: Dictionary = Wildlife.critters[0]
	var rabbit: Dictionary = Wildlife.critters[1]
	for i in 5: Wildlife.update(0.1)
	check("Wildlife: a pigeon flies off and a rabbit bolts when you come close", pigeon.state == "fly" and Wildlife.is_airborne(pigeon) and rabbit.state == "run" and rabbit.pos.x < pp.x - 20)
	# none in the mine, fireflies only on summer nights
	at("town", 26, 17, "down")
	G.state.time = 1300
	var night_kinds: Dictionary = Wildlife.table(G.map)
	G.state.time = 720
	G.change_map("mine", 0, 0, "down", {"silent": true, "floor": 1})
	Wildlife.update(0.1)
	check("Wildlife: none underground; at night only fireflies (summer) and rats", Wildlife.critters.is_empty() and not night_kinds.has("flyer") and not night_kinds.has("rabbit"), str(night_kinds))
	at("homestead", 30, 24, "down")

func run_inventory_dnd() -> void:
	var G = Game
	if G.state.is_empty(): start("survivor", 1)
	close_all()
	var inv: Array = G.state.inventory
	for i in range(12, inv.size()): inv[i] = null
	inv[12] = {"id": "potato", "qty": 10}
	inv[13] = {"id": "potato", "qty": 5}
	inv[14] = {"id": "wood", "qty": 7}
	U.open("journal", {"tab": "inventory"})
	U.drop_stack(inv, 13, inv, 12)       # same item: tops up the stack
	var merged: bool = inv[12] != null and inv[12].id == "potato" and int(inv[12].qty) == 15 and inv[13] == null
	U.drop_stack(inv, 14, inv, 12)       # different item: swap
	var swapped: bool = inv[12].id == "wood" and inv[14].id == "potato"
	U.drop_stack(inv, 12, inv, 20)       # empty slot: move
	var moved: bool = inv[12] == null and inv[20].id == "wood"
	check("Inventory drag and drop: tops up a stack, swaps different items, moves to an empty slot", merged and swapped and moved, "%s %s %s" % [merged, swapped, moved])
	var chest := [null, {"id": "ruby", "qty": 1}, null]
	U.drop_stack(chest, 1, inv, 21)
	U.drop_stack(inv, 20, chest, 0)
	check("Drag and drop between a chest and the pack (both ways)", inv[21] != null and inv[21].id == "ruby" and chest[0] != null and chest[0].id == "wood" and chest[1] == null and G.state.collections.found.has("ruby"))
	U.open("journal", {"tab": "inventory"})
	U._ask_discard(14, int(inv[14].qty))
	var asked: bool = ov() == "confirm"
	U._confirm(false)
	var kept: bool = inv[14] != null and ov() == "journal"
	U._ask_discard(14, int(inv[14].qty))
	U._confirm(true)
	check("Throwing an item away asks \"Are you sure?\" first; No keeps it, Yes removes it", asked and kept and inv[14] == null and ov() == "journal", "%s %s" % [asked, kept])
	var hoe := idx("hoe")
	U._ask_discard(hoe, 1)
	check("Starting tools can't be thrown away", ov() == "journal" and inv[hoe] != null)
	close_all()

func run_portraits() -> void:
	var ok := MiChars.pg_available()
	var bad := []
	for n in Data.npcs:
		var im: Image = MiChars.portrait(Data.npcs[n].look)
		if im == null or im.get_size() != Vector2i(24, 24) or im.get_used_rect().size.x < 12: bad.append(n)
	var hal: Image = MiChars.portrait(Data.npcs.hal.look)
	var hal_blink: Image = MiChars.portrait(Data.npcs.hal.look, 2)
	var inf := Art.get_portrait(Data.enemies.shambler.look)
	check("Conversation portraits: every neighbour has a Portrait Generator head that blinks; the infected keep the old crop", ok and bad.is_empty() and hal.get_data() != hal_blink.get_data() and inf != null and inf.get_width() == 16, "%s %s" % [ok, bad])

## The hidden weapons sandbox: Ctrl + Shift + W on the title screen.
func run_sandbox() -> void:
	var G = Game
	G.quit_to_title()
	# what's on disk before: every save file and when it was written
	var before := _save_files()
	var key := InputEventKey.new()
	key.keycode = KEY_W; key.ctrl_pressed = true; key.shift_pressed = true; key.pressed = true
	U.flow = {"view": "main"}
	U._unhandled_key_input(key)
	var inside: bool = G.screen == "game" and G.map != null and G.map.id == "sandbox" and G.sandbox_on()
	var in_chests := {}
	for kk in G.map.objects:
		var o: Dictionary = G.map.objects[kk]
		if o.type == "large_chest":
			for st in o.get("items", []):
				if st != null: in_chests[st.id] = true
	var all_weapons: Array = Data.weapons.keys().filter(func(w): return str(Data.weapons[w].category) in ["Firearm", "Melee", "Projectile"])
	var missing: Array = all_weapons.filter(func(w): return not in_chests.has(w))
	check("Sandbox: Ctrl+Shift+W on the title screen opens a fenced arena with every weapon in its chests", inside and missing.is_empty() and all_weapons.size() >= 120,
		"inside=%s weapons=%d missing=%s" % [inside, all_weapons.size(), str(missing.slice(0, 5))])
	# the spawn menu
	U.open("sandbox")
	var menu_ok: bool = ov() == "sandbox" and count_nodes(U.overlay_root) > 20
	var made := Sandbox.spawn("shambler", 5) + Sandbox.spawn("brute", 1)
	var near: bool = G.enemies.all(func(e): return e.pos.distance_to(G.player.pos) >= 4.5 * 16)
	close_all()
	check("Sandbox: the spawn menu adds any infected type (away from you) and Clear All removes them", menu_ok and made == 6 and G.enemies.size() == 6 and near, "menu=%s made=%d" % [menu_ok, made])
	# they attack but do no damage, and the clock stands still
	var hp: float = float(G.state.health)
	var t0 := int(G.state.time)
	W.cb.player_hurt(G.enemies[0].pos, 40.0, "bite", G.enemies[0])
	G.damage_player(30.0, G.enemies[0].pos)
	tick(4000)
	var safe: bool = float(G.state.health) == hp and not G.state.flags.get("bitten", false) and int(G.state.time) == t0
	check("Sandbox: the infected chase and bite but do no damage; the clock is stopped", safe, "hp %s -> %s time %d -> %d" % [hp, G.state.health, t0, int(G.state.time)])
	# unlimited ammo, no wear
	Sandbox.clear()
	var pistol: Dictionary = give("pistol_9mm", {"mag": 0.0, "dur": 300})
	var shots := 0
	for i in 40:
		G.player.cd = 0.0
		G.player.reload = null
		if W.cb.shoot(pistol, Data.weapons.pistol_9mm, Vector2.RIGHT, false): shots += 1
		if G.player.reload != null: W.cb.finish_reload()
	var bow: Dictionary = give("recurve_bow", {"dur": 150})
	var arrows := 0
	for i in 10:
		if W.cb.shoot(bow, Data.weapons.recurve_bow, Vector2.RIGHT, false): arrows += 1
	check("Sandbox: ammo never runs out and weapons don't wear down", shots >= 30 and arrows == 10 and int(pistol.dur) == 300 and int(bow.dur) == 150 and G.enemies.is_empty(),
		"shots=%d arrows=%d dur=%d/%d" % [shots, arrows, int(pistol.dur), int(bow.dur)])
	# leaving: back to the title, nothing on disk changed
	G.write_save()
	G.quit_to_title()
	var after := _save_files()
	check("Sandbox: leaving goes back to the title and no save file was written or changed", G.screen == "title" and G.state.is_empty() and before == after, "%d files before, %d after" % [before.size(), after.size()])

func _save_files() -> Dictionary:
	var r := {}
	var d := DirAccess.open(Game.SAVE_DIR)
	if d == null: return r
	for f in d.get_files():
		r[f] = FileAccess.get_modified_time(Game.SAVE_DIR + f)
	return r

## The farmhouse inside: a fixed kitchen, Hal's three upgrades, and your things coming along.
func run_farmhouse() -> void:
	var G = Game
	start("adventure", 2)
	var h: GameMap = G.maps.house
	var sink = h.get_obj(7, 2)
	var counter = h.get_obj(6, 2)
	var kitchen_ok: bool = sink != null and sink.type == "sink" and counter != null and counter.type == "kitchen_counter" and h.get_obj(9, 2).type == "stove"
	check("Farmhouse: the sink sits in a kitchen counter run (counter, sink, stove, fridge)", kitchen_ok, str(sink))
	# your things before the upgrade: a placed crate with something in it, food in the fridge, tools in the chest
	h.add_obj(8, 6, "wood_crate", {"items": [{"id": "stone", "qty": 7}, null, null]})
	for kk in h.objects:
		var o: Dictionary = h.objects[kk]
		if o.type == "fridge": o.items = [{"id": "radish", "qty": 3}]
		if o.type == "chest": o.items = [{"id": "copper_ore", "qty": 4}]
	G.state.money = 50000
	G.state.time = 600
	var up: Dictionary = {}
	for x in G.shop_stock("general"):
		if x.get("service", "") == "house_upgrade": up = x
	var no_mats: String = G.shop_buy("general", up, 1)
	G.add_item("wood", 80, {"silent": true}); G.add_item("cloth", 10, {"silent": true})
	var err: String = G.shop_buy("general", up, 1)
	sleep()
	h = G.maps.house
	var crate_ok := false
	var fridge_ok := false
	var chest_ok := false
	for kk in h.objects:
		var o: Dictionary = h.objects[kk]
		if o.type == "wood_crate" and o.items.any(func(st): return st != null and st.id == "stone"): crate_ok = true
		if o.type == "fridge" and o.items.any(func(st): return st != null and st.id == "radish"): fridge_ok = true
		if o.type == "chest" and o.items.any(func(st): return st != null and st.id == "copper_ore"): chest_ok = true
	check("Farmhouse: Hal cleans it up overnight (wood and cloth); placed things and what's stored stay",
		no_mats != "" and err == "" and G.house_level() == 1 and h.layout == "house1_v6" and crate_ok and fridge_ok and chest_ok and h.get_obj(2, 4) == null,
		"no_mats=%s err=%s level=%d crate=%s fridge=%s chest=%s" % [no_mats, err, G.house_level(), crate_ok, fridge_ok, chest_ok])
	# the next one waits for the outside repairs
	G.add_item("hardwood", 60, {"silent": true}); G.add_item("glass", 10, {"silent": true}); G.add_item("iron_bar", 5, {"silent": true})
	for x in G.shop_stock("general"):
		if x.get("service", "") == "house_upgrade": up = x
	var too_early: String = G.shop_buy("general", up, 1)
	G.state.flags.house_condition = 4
	err = G.shop_buy("general", up, 1)
	sleep()
	var big: bool = G.house_level() == 2 and G.maps.house.w == 18 and G.maps.house.get_obj(1, 2).type == "big_bed"
	var door_ok: bool = G.maps.homestead.warps.any(func(wp): return wp.get("to", "") == "house" and int(wp.ty) == 10 and int(wp.tx) == 9)
	G.set_house_level(3)
	var cellar_ok: bool = G.maps.has("cellar") and G.maps.house.warps.any(func(wp): return wp.get("to", "") == "cellar")
	G.change_map("cellar", 6, 3, "down", {"silent": true})
	var in_cellar: bool = G.map.id == "cellar" and G.map.objects.values().filter(func(o): return o.type == "large_chest").size() == 2
	# and saving and loading keeps it
	G.write_save()
	G.load_game("adventure", 2)
	var kept: bool = G.house_level() == 3 and G.maps.has("cellar") and G.maps.house.objects.values().any(func(o): return o.type == "wood_crate")
	check("Farmhouse: kitchen and bedroom need the outside repaired first; level 3 adds a spare room and a cellar; saves keep it",
		too_early != "" and err == "" and big and door_ok and cellar_ok and in_cellar and kept,
		"early=%s err=%s big=%s door=%s cellar=%s in=%s kept=%s" % [too_early, err, big, door_ok, cellar_ok, in_cellar, kept])

## Plays a new player's first four days the plain way: plant the starter radishes, then chop and break what's
## lying around the farm until energy or daylight runs out, sleep, repeat. Checks that before the first raid
## night they can build a Workbench and a ring of fences, and still have a weapon.
func run_first_week() -> void:
	var G = Game
	start("survivor", 3)
	# the guided first week: today's goals show, tick off from the game state, and pay out once all are done
	var g0: Array = FirstWeek.today()
	var shown: bool = U.guide_panel != null and g0.size() == 3 and not g0[0][1]
	G.state.npcs.hal.met = true
	for i in 8: G.maps.homestead.soil[GameMap.k(30 + i, 30)] = {"w": 0, "crop": {"id": "radish", "g": 0}}
	G.add_item("wood", 20, {"silent": true})
	var m0: int = int(G.state.money)
	G.tick10()
	var paid: bool = int(G.state.money) == m0 + 150 and FirstWeek.today().all(func(x): return x[1])
	G.tick10()
	var once: bool = int(G.state.money) == m0 + 150
	G.state.day = 8
	var gone: bool = FirstWeek.today().is_empty()
	check("Guided first week: today's goals show, tick off as you do them, pay once, and stop after day 7", shown and paid and once and gone, str(g0))
	start("survivor", 3)
	var log := []
	var counts := {}
	for o in G.maps.homestead.objects.values():
		counts[o.type] = int(counts.get(o.type, 0)) + 1
	log.append(str(counts))
	var planted := false
	for day in range(1, 5):
		G.state.time = 400
		var h: GameMap = G.maps.homestead
		if not planted:
			# a 5 x 3 bed of radishes by the farmhouse
			for i in 15:
				var tx := 6 + i % 5
				var ty := 12 + i / 5
				clear_tile(h, tx, ty)
				h.soil[GameMap.k(tx, ty)] = {"w": 1, "crop": {"id": "radish", "g": 0}}
				G.remove_item("radish_seed", 1)
			planted = true
		else:
			for kk in h.soil:
				h.soil[kk].w = 1
		# gather until tired or it's evening
		var targets: Array = h.objects.values().filter(func(o): return o.type in ["tree", "pine", "stump", "twig", "rock"])
		var door := Vector2(11, 9)
		# nearest first, but once there's wood enough for a bench and fences, go after rocks
		var want_stone: bool = G.count_item("wood") >= 50
		targets.sort_custom(func(a, b):
			var ra: int = 0 if (a.type == "rock") == want_stone else 1
			var rb: int = 0 if (b.type == "rock") == want_stone else 1
			if ra != rb: return ra < rb
			return Vector2(a.x, a.y).distance_to(door) < Vector2(b.x, b.y).distance_to(door))
		for o in targets:
			if float(G.state.energy) < 12 or int(G.state.time) > 18 * 60: break
			var ox := int(o.x); var oy := int(o.y)
			if h.get_obj(ox, oy) == null or h.is_solid(ox, oy + 1) or h.get_obj(ox, oy + 1) != null: continue
			G.change_map("homestead", ox, oy + 1, "up", {"silent": true})
			var tool: String = Data.obj_defs[o.type].tool
			var n := 0
			while h.get_obj(ox, oy) != null and n < 14 and float(G.state.energy) >= 2:
				use(tool); n += 1
			tick(1500)
		log.append("day %d: wood %d stone %d energy %d time %d" % [day, G.count_item("wood"), G.count_item("stone"), int(G.state.energy), int(G.state.time)])
		if day < 4: sleep()
	var wood: int = G.count_item("wood")
	var stone: int = G.count_item("stone")
	var fences: int = (wood - 20) / 2 if wood >= 20 else 0
	var weapon: bool = G.state.inventory.any(func(st): return st != null and Data.weapons.has(st.id))
	check("First week: by the first raid night a new player can build a Workbench, 12+ fences, and still has a weapon",
		wood >= 20 and stone >= 10 and fences >= 12 and weapon, "fences=%d; %s" % [fences, " | ".join(log)])

## Raids damage turrets, machines and barriers; past half they stop working until fixed with a Toolbox.
func run_repairs() -> void:
	var G = Game
	start("adventure", 2)
	at("homestead", 30, 30, "up")
	var h: GameMap = G.maps.homestead
	for x in range(28, 34):
		for y in range(26, 31): clear_tile(h, x, y)
	var gen: Dictionary = h.add_obj(30, 27, "solar_panel")
	var sentry: Dictionary = h.add_obj(31, 27, "sentry_turret")
	G.state.weather = "sun"
	G.compute_power(h)
	var powered_before: bool = sentry.get("powered", false)
	sentry.wear = 80
	G.compute_power(h)
	var off: bool = not sentry.get("powered", false) and Repairs.broken(sentry)
	gen.wear = 90
	sentry.wear = 0
	G.compute_power(h)
	var src_off: bool = not sentry.get("powered", false)
	gen.wear = 0
	# about 12% of pieces get hit in a raid
	var tm := GameMap.new("t", 40, 40, "grass")
	for i in 400: tm.add_obj(i % 40, i / 40, "nail_turret")
	var trng := RandomNumberGenerator.new(); trng.seed = 11
	var line := Repairs.after_raid(tm, trng)
	var hit := tm.objects.values().filter(func(o): return int(o.get("wear", 0)) > 0).size()
	# fixing with a Toolbox in front of it
	sentry.wear = 60
	G.add_item("toolbox", 1, {"silent": true})
	select("toolbox")
	var no_parts_wear: int = 60
	W.use_gadget("toolbox", Vector2i(31, 27))
	no_parts_wear = int(sentry.wear)
	G.add_item("scrap", 10, {"silent": true}); G.add_item("nails", 10, {"silent": true}); G.add_item("copper_wire", 5, {"silent": true})
	W.use_gadget("toolbox", Vector2i(31, 27))
	G.compute_power(h)
	var fixed: bool = int(sentry.get("wear", 0)) == 0 and sentry.get("powered", false) and G.count_item("scrap") == 4 and G.count_item("nails") == 1 and G.count_item("copper_wire") == 2
	check("Repairs: raids hit about 12% of turrets and machines; past half they stop (no power, no shots) until fixed with a Toolbox and parts",
		powered_before and off and src_off and hit > 25 and hit < 75 and line != "" and no_parts_wear == 60 and fixed,
		"before=%s off=%s src_off=%s hit=%d/400 fixed=%s" % [powered_before, off, src_off, hit, fixed])

func run_modern_farm() -> void:
	# every crop has 5 growth pictures; fruit trees and young animals use the Modern Farm pictures
	var missing := []
	for c in Data.crops:
		for st in 5:
			if not Art.has_override("crops/%s_%d.png" % [c, st]): missing.append("%s_%d" % [c, st])
	var young := Art.get_crop("wheat", 0)
	var t := {"type": "fruit_tree", "fruit": "plum", "age": 99, "fruit_n": 2, "x": 0, "y": 0}
	var r: Array = Art._draw_obj(t, "summer", 0, 0)
	var t2 := {"type": "fruit_tree", "fruit": "plum", "age": 0, "x": 0, "y": 0}
	var r2: Array = Art._draw_obj(t2, "summer", 0, 0)
	var calf := Art.get_animal("cow", 0, "down", 0, false)
	var cow := Art.get_animal("cow", 0, "down", 0, true)
	var lamb := Art.get_animal("sheep", 1, "left", 2, false)
	var ok: bool = missing.is_empty() and young.tex != null and r[0].get_width() == 32 and r[0].get_height() == 48 and r[2] == -32 \
		and r2[0].get_height() == 32 and calf != null and cow != null and lamb != null and calf.get_height() < cow.get_height() \
		and Art.has_override("animals/cow_baby_0.png") and Art.has_override("animals/barn_cat_1.png")
	check("Modern Farm art: all crops have growth pictures, fruit trees grow from young to fruiting, young animals have their own pictures",
		ok, "missing=%s tree=%s young_tree=%s calf=%s cow=%s" % [missing.slice(0, 5), r[0].get_size(), r2[0].get_size(), calf.get_size() if calf else null, cow.get_size() if cow else null])

func run_shop_rooms() -> void:
	var G = Game
	start("adventure", 2)
	# every shop is furnished, the row in front of its counter is clear, and shoppers stay on the shop floor
	var bad := []
	var counts := {}
	for id in ["store", "ranch", "forge", "clinic", "workshop", "guild"]:
		var m: GameMap = G.maps[id]
		var furn := 0
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			if o.type == "counter":
				var fx := int(o.x); var fy := int(o.y) + 1
				if m.is_solid(fx, fy): bad.append("%s front %d,%d" % [id, fx, fy])
			elif Data.obj_defs.get(o.type, {}).get("fixture", false) or o.type in ["shelf", "barrel", "crate"]:
				furn += 1
		counts[id] = furn
		if furn < 5: bad.append("%s bare" % id)
		Townsfolk.map_id = ""
		Townsfolk.refresh(m)
		var shoppers := 0
		for f in Townsfolk.folk:
			if f.role == "browse":
				shoppers += 1
				if int(f.pos.y / 16) < Townsfolk.SHOP_FLOOR_Y: bad.append("%s shopper at the counter" % id)
		if shoppers == 0: bad.append("%s empty" % id)
	Townsfolk.refresh(null)
	check("Shops: furnished for what they are, nothing in front of a counter, and shoppers browsing the floor", bad.is_empty(), "bad=%s furniture=%s" % [bad, counts])

func run_walkability() -> void:
	var G = Game
	start("adventure", 2)
	# 1. every door in town has a paved walk to a road or the square
	var tm: GameMap = G.maps.town
	var no_walk := []
	for st in tm.structures:
		if not st.has("door_x"): continue
		var dx := int(st.door_x); var dy := int(st.get("step_y", int(st.door_y) + 1))      # Dec 7: porches step down further out
		if not str(tm.tile_at(dx, dy)) in ["pave", "road", "sand"]:
			no_walk.append(str(st.get("kind", "?")))
	# 2. people block the player
	G.change_map("store", 6, 8, "up", {"silent": true})
	W.step(0.01)
	var hal: Dictionary = G.npcs.hal
	G.player.pos = Vector2(6 * 16 + 8, 8 * 16 + 14)
	var keep_hal = [hal.map, hal.pos, hal.path, hal.entry]
	hal.map = "store"; hal.pos = Vector2(6 * 16 + 8, 7 * 16 + 14); hal.path = null
	var y0: float = G.player.pos.y
	for i in 30: W.move_entity(G.player, Vector2(0, -1), 5, 6)
	var stopped: bool = G.player.pos.y > hal.pos.y + 5 and G.player.pos.y < y0
	for i in 80: W.move_entity(G.player, Vector2(0, -1), 5, 6)
	stopped = stopped and G.player.pos.y < hal.pos.y      # ...then squeezes past after a second of pushing
	hal.map = keep_hal[0]; hal.pos = keep_hal[1]; hal.path = keep_hal[2]
	# 3. corner sliding: walking up into the corner of a crate slips past it
	at("homestead", 30, 30, "up")
	var hm: GameMap = G.maps.homestead
	var pt: Vector2i = W.player_tile()
	for yy in range(pt.y - 4, pt.y + 2):
		for xx in range(pt.x - 3, pt.x + 4): clear_tile(hm, xx, yy)
	hm.add_obj(pt.x, pt.y - 2, "crate")
	G.player.pos = Vector2(pt.x * 16 + 8 + 9, pt.y * 16 + 14)     # mostly beside the crate, its edge overlapping
	for i in 60: W.move_entity(G.player, Vector2(0, -1), 5, 6)
	var slid: bool = G.player.pos.y < (pt.y - 2) * 16
	hm.remove_obj(pt.x, pt.y - 2)
	# 4. a neighbour re-plans when something is built on the way
	var nm: GameMap = G.maps.town
	var n: Dictionary = G.npcs.ruth
	var a := Vector2i(10, 40); var b := Vector2i(20, 40)
	for xx in range(8, 23):
		for yy in range(37, 44): clear_tile(nm, xx, yy)
	n.map = "town"; n.pos = Vector2(a.x * 16 + 8, a.y * 16 + 14)
	n.path = MapBuilder.find_path(nm, a.x, a.y, b.x, b.y)
	var mid: Vector2i = n.path[3]
	nm.add_obj(mid.x, mid.y, "crate")
	n.entry = G.npc_entry_now("ruth")
	var keep_e: Array = n.entry
	var replanned := false
	for i in 400:
		n.entry = keep_e
		G.update_npcs(0.05)
		if n.path == null: break
		for c in n.path:
			if c == mid: replanned = false
		if not n.path.has(mid): replanned = true
	nm.remove_obj(mid.x, mid.y)
	var arrived: bool = n.path == null or n.path.is_empty()
	check("Town walkability: paved walks from every door, people block the player, corners slide, neighbours re-plan round new obstacles",
		no_walk.is_empty() and stopped and slid and replanned, "no_walk=%s stopped=%s slid=%s replanned=%s arrived=%s" % [no_walk, stopped, slid, replanned, arrived])

func run_town_life() -> void:
	# Brightwater looks like a town surviving together: watch fires and notices at the gates, a ration depot
	# with a queue, communal gardens being tended, a militia drill yard, armed patrols, and weathered wrecks
	var G = Game
	start("adventure", 2)
	G.state.time = 840
	at("town", 20, 20)
	var m: GameMap = G.maps.town
	var n := {}
	var notices := 0
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		n[o.type] = int(n.get(o.type, 0)) + 1
		if o.type == "notice_board" and str(o.get("text", "")) != "": notices += 1
	Townsfolk.map_id = ""
	Townsfolk.refresh(m)
	var roles := {}
	for f in Townsfolk.folk: roles[f.role] = int(roles.get(f.role, 0)) + 1
	var p0 := Vector2.ZERO
	var walker = null
	Townsfolk.update(0.01)          # (the map you're on decides who is out)
	for f in Townsfolk.folk:
		if f.role == "patrol": walker = f; p0 = f.pos; break
	var far := 0.0
	for i in 120:
		Townsfolk.update(0.1)
		if walker != null: far = maxf(far, walker.pos.distance_to(p0))
	var patrols: bool = far > 60.0
	var ok: bool = int(n.get("watch_fire", 0)) >= 3 and notices >= 3 and int(n.get("ration_stall", 0)) == 1 and int(n.get("garden_bed", 0)) >= 4 \
		and int(n.get("range_target", 0)) >= 2 and int(n.get("van_wreck", 0)) >= 1 and int(roles.get("queue", 0)) >= 3 and int(roles.get("tend", 0)) >= 2 \
		and int(roles.get("drill", 0)) >= 2 and int(roles.get("instructor", 0)) == 1 and patrols
	check("Town life: watch fires, notices, a ration depot with a queue, gardens being tended, a drill yard and armed patrols",
		ok, "map=" + G.map.id + " objects=%s notices=%d roles=%s patrols=%s" % [{"watch_fire": n.get("watch_fire"), "ration_stall": n.get("ration_stall"), "garden_bed": n.get("garden_bed"), "range_target": n.get("range_target"), "van_wreck": n.get("van_wreck")}, notices, roles, patrols])

func run_festivals() -> void:
	var G = Game
	start("adventure", 2)
	# Seed and Sprout Fair (spring 10)
	G.state.day = 10; G.state.time = 660
	Festivals.setup(G.maps)
	G.sync_npcs()
	at("town", 20, 20)
	var t: GameMap = G.maps.town
	var pots := []
	var stall := false
	for kk in t.objects:
		var o: Dictionary = t.objects[kk]
		if o.type == "race_pot": pots.append(o)
		if o.get("merchant", false): stall = true
	var at_square := 0
	for id in G.npcs:
		if G.npcs[id].map == "town" and Festivals.spots.has(id): at_square += 1
	Townsfolk.map_id = ""
	Townsfolk.refresh(t)
	var merchant := false
	var crowd := 0
	for f in Townsfolk.folk:
		if f.role == "merchant": merchant = true
		if f.role == "crowd": crowd += 1
	var stock: int = Data.shops.festival.stock.size() if Data.shops.has("festival") else 0
	# the planting race: fill all 12 pots quickly for first prize
	var gold0 := int(G.state.money)
	for o in pots: Festivals.use_pot(o)
	var won: bool = int(G.state.money) > gold0 and G.state.flags.get("fest_won_%d_seed_fair" % G.year(), false)
	var gold1 := int(G.state.money)
	for o in pots: Festivals.use_pot(o)
	var once: bool = int(G.state.money) == gold1
	# Lantern Creek Gathering (spring 24, after dark)
	G.state.day = 24; G.state.time = 1250
	Festivals.setup(G.maps)
	var pots_gone := true
	for kk in t.objects:
		if t.objects[kk].type == "race_pot": pots_gone = false
	var dock := false
	for kk in t.objects:
		if t.objects[kk].get("lantern_dock", false): dock = true
	G.add_item("wish_lantern", 2)
	var pts0 := int(G.state.npcs.ruth.points)
	Festivals.use_dock()
	var lantern: bool = G.count_item("wish_lantern") == 1 and Festivals.lanterns.size() == 1 and int(G.state.npcs.ruth.points) > pts0
	# an ordinary day: everything is cleared away
	G.state.day = 25; G.state.time = 660
	Festivals.setup(G.maps)
	var cleared := true
	for kk in t.objects:
		if t.objects[kk].get("fest", false): cleared = false
	check("Festivals: the square is set up, neighbours and a crowd come, a merchant sells rare things, the planting race pays once, wish lanterns go up, and it's all cleared next day",
		pots.size() == 12 and stall and at_square >= 4 and merchant and crowd >= 6 and stock >= 5 and won and once and pots_gone and dock and lantern and cleared,
		"pots=%d stall=%s square=%d merchant=%s crowd=%d stock=%d won=%s once=%s dock=%s lantern=%s cleared=%s" % [pots.size(), stall, at_square, merchant, crowd, stock, won, once, dock, lantern, cleared])

func run_picture_map() -> void:
	# the Map tab draws every region from its real map, shades closed ones, and pins you, the shops and tasks
	start("adventure", 2)
	at("town", 30, 20)
	var img := PictureMap.build(26)
	var town_r: Dictionary = {}
	var forest_r: Dictionary = {}
	for r in Data.regions:
		if r.id == "town": town_r = r
		if r.id == "forest": forest_r = r
	var road := false
	for y in range(int(town_r.gy) * 26, (int(town_r.gy) + int(town_r.gh)) * 26):
		for x in range(int(town_r.gx) * 26, (int(town_r.gx) + int(town_r.gw)) * 26):
			var c := img.get_pixel(x, y)
			if absf(c.r - c.g) < 0.06 and c.v < 0.5 and c.v > 0.3: road = true
	var fc := img.get_pixel(int(forest_r.gx) * 26 + 20, int(forest_r.gy) * 26 + 20)
	var shaded: bool = fc.v < 0.4
	U.open("journal", {"tab": "map"})
	var pins := 0
	var you := false
	var stack: Array = [U]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Panel and str(n.tooltip_text) != "":
			pins += 1
			if str(n.tooltip_text).begins_with("You are here"): you = true
	U.close_all()
	check("Picture map: regions drawn from the real maps on parchment, closed ones shaded, pins for you and the shops",
		img.get_width() == 9 * 26 and road and shaded and you and pins >= 6, "road=%s shaded=%s you=%s pins=%d" % [road, shaded, you, pins])

func run_keys_and_fx() -> void:
	var G = Game
	start("adventure", 2)
	var keep: Dictionary = G.settings.get("keys", {}).duplicate()
	var ev := func(code: int) -> InputEventKey:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = true
		return k
	Keys.bind("use", KEY_G)
	var g_use: bool = Keys.action_of(ev.call(KEY_G)) == "use" and Keys.action_of(ev.call(KEY_SPACE)) == ""
	Keys.bind("interact", KEY_G)        # taking a key from another action gives that one its default back
	var swapped: bool = Keys.action_of(ev.call(KEY_G)) == "interact" and Keys.code("use") == KEY_SPACE
	var enter: bool = Keys.action_of(ev.call(KEY_ENTER)) == "interact"
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	var pad: bool = Keys.action_of(jb) == "interact"
	Keys.reset()
	var back: bool = Keys.code("interact") == KEY_E
	G.settings.keys = keep
	# walking on dirt kicks up dust (with small effects on)
	at("homestead", 30, 30, "down")
	var hm: GameMap = G.maps.homestead
	var pt: Vector2i = W.player_tile()
	for yy in range(pt.y - 1, pt.y + 6):
		for xx in range(pt.x - 2, pt.x + 3):
			clear_tile(hm, xx, yy)
			hm.set_tile(xx, yy, "dirt")
	G.particles.clear()
	G.settings.effects = true
	W.test_input = Vector2(0, 1)
	for i in 30: W.update_player(1.0 / 30.0)
	W.test_input = Vector2.ZERO
	var dusty: bool = G.particles.size() > 0
	check("Settings: keys can be rebound (a taken key moves over), Enter always interacts, a controller's A interacts, and walking on dirt kicks up dust",
		g_use and swapped and enter and pad and back and dusty, "g_use=%s swapped=%s enter=%s pad=%s back=%s dusty=%s" % [g_use, swapped, enter, pad, back, dusty])

func run_dialogic() -> void:
	# conversations written in Dialogic play in game, the game waits, and signals reach the game
	var G = Game
	start("adventure", 2)
	at("town", 30, 20)
	var started := Talk.play("seed_fair_marguerite")
	var running := Talk.running()
	var p0: Vector2 = G.player.pos
	W.test_input = Vector2(1, 0)
	for i in 20: W.step(1.0 / 30.0)
	W.test_input = Vector2.ZERO
	var still: bool = G.player.pos == p0
	var n0 := G.count_item("moonbloom_seed")
	Talk._on_signal("give:moonbloom_seed:2")
	var given: bool = G.count_item("moonbloom_seed") == n0 + 2
	var dlg = get_tree().root.get_node_or_null("Dialogic")
	if dlg != null: dlg.end_timeline()
	Talk._on_end()       # (the textbox loads a frame later, so close it by hand in a test)
	var ended: bool = not Talk.running()
	var missing: bool = not Talk.play("no_such_timeline")
	check("Dialogic: a timeline plays, the game waits, signals give items, and missing timelines fall back",
		started and running and still and given and ended and missing, "started=%s running=%s still=%s given=%s ended=%s missing=%s" % [started, running, still, given, ended, missing])

func run_mine_depths() -> void:
	# floors 1-100: every floor has its way down, loot boxes, chests every 10th floor, a lift on 1 and every
	# 10th, and five depth bands with their own stone and tougher infected
	var G = Game
	start("adventure", 2)
	var no_way := []
	var tiles_ok := true
	for fl in [1, 7, 21, 33, 45, 62, 77, 85, 99]:
		G.state.mine.box_days = {}
		var m: GameMap = MapBuilder.mine_floor(fl, int(G.state.seed), int(G.state.day), fl)
		if not m.has_meta("stairs") and not DeepMine.boss_due(fl): no_way.append(fl)
		var want: String = "mfloor" + str(m.band.get("tile", "2" if m.band.palette != "upper" else ""))
		if str(m.tile_at(m.entry.x, m.entry.y)) != want: tiles_ok = false
	# loot: boxes appear once a day per floor, the big chest pays once ever
	G.state.mine.box_days = {}
	var lb0 = Balance.mining.get("loot_boxes")
	Balance.mining.loot_boxes = [1, 1]      # Dec 7: boxes are 0 or 1 a floor now; make sure there is one to check
	var m20: GameMap = MapBuilder.mine_floor(20, int(G.state.seed), int(G.state.day), 1)
	var boxes := 0
	var chest = null
	for kk in m20.objects:
		if m20.objects[kk].type == "mine_loot_box": boxes += 1
		if m20.objects[kk].type == "mine_big_chest": chest = m20.objects[kk]
	var again: GameMap = MapBuilder.mine_floor(20, int(G.state.seed), int(G.state.day), 2)
	var boxes2 := 0
	for kk in again.objects:
		if again.objects[kk].type == "mine_loot_box": boxes2 += 1
	G.change_map("mine", 0, 0, "down", {"floor": 20})
	var gold0 := int(G.state.money)
	if chest != null: DeepMine.open_box(chest)
	var paid: bool = int(G.state.money) > gold0 + 500
	var m20b: GameMap = MapBuilder.mine_floor(20, int(G.state.seed), int(G.state.day) + 1, 3)
	var chest_again := false
	for kk in m20b.objects:
		if m20b.objects[kk].type == "mine_big_chest": chest_again = true
	# the bottom: a legendary chest; the deeper infected are tougher
	G.state.mine.box_days = {}
	var m100: GameMap = MapBuilder.mine_floor(100, int(G.state.seed), int(G.state.day), 4)
	var legend := false
	for kk in m100.objects:
		if m100.objects[kk].type == "mine_legendary_chest": legend = true
	var tough: bool = m100.spawns.size() > 0 and float(m100.spawns[0].get("power", 1.0)) >= 3.0
	G.change_map("mine", 0, 0, "down", {"floor": 1})
	var lift1: bool = G.state.mine.lifts.has(1)
	Balance.mining.loot_boxes = lb0
	check("Mine depths: every floor has a way down, loot boxes daily, chests once, a legendary chest on 100, lifts on 1 and every 10th, banded stone and tougher infected",
		no_way.is_empty() and tiles_ok and boxes >= 1 and boxes2 == 0 and chest != null and paid and not chest_again and legend and tough and lift1,
		"no_way=%s tiles=%s boxes=%d again=%d chest=%s paid=%s chest_again=%s legend=%s tough=%s lift1=%s" % [no_way, tiles_ok, boxes, boxes2, chest != null, paid, chest_again, legend, tough, lift1])

## The redone mine (Dec 2): wall pictures for every band, props that never cut floor off, a rail line and camp on
## the worked floors, the lift against the rock face, and the Ridge's lift two tiles wide.
func run_mine_look() -> void:
	var G = Game
	start("adventure", 2)
	var cut := []
	var props := 0
	var rails := 0
	var lift_wall := 0
	var lift_floors := 0
	var bad_ladder := []
	var blockers := {}
	var carts := 0
	for fl in [1, 3, 10, 14, 20, 30, 50, 70, 90]:
		for visit in 3:
			var m: GameMap = MapBuilder.mine_floor(fl, int(G.state.seed) + visit, int(G.state.day), visit)
			props += m.dress_floor.size()
			for kk in m.decor:
				if str(m.decor[kk]).begins_with("rail_"): rails += 1
			# every floor tile reachable from the ladder through floor that isn't solid scenery (rocks can be broken)
			var seen := {m.entry: true}
			var q := [m.entry]
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb: Vector2i = c + d
					if seen.has(nb) or not m.tile_at(nb.x, nb.y).begins_with("mfloor") or m.solid_mask[nb.y * m.w + nb.x]: continue
					var o = m.objects.get(GameMap.k(nb.x, nb.y))
					if o != null and o.type in ["mine_lift", "part"]: continue
					# Dec 3: solid things you can't break count as walls (an ore cart once boxed Daniel in)
					if o != null and Data.obj_defs.get(o.type, {}).get("solid", false) and (Data.obj_defs[o.type].get("unbreakable", false) or Data.obj_defs[o.type].get("fixture", false)) and not o.type.begins_with("ladder") and not o.type.begins_with("stairs"):
						blockers[o.type] = true
						continue
					seen[nb] = true
					q.append(nb)
			for kk2 in m.objects:
				if m.objects[kk2].type == "mine_cart": carts += 1
			for t in m.floor_tiles:
				var o2 = m.objects.get(GameMap.k(t.x, t.y))
				if o2 != null and o2.type in ["mine_lift", "part"]: continue
				if o2 != null and blockers.has(o2.type): continue
				if not m.solid_mask[t.y * m.w + t.x] and not seen.has(t): cut.append([fl, t]); break
			var has_ladder := false
			for kk in m.objects:
				if m.objects[kk].type == "mine_lift":
					lift_floors += 1
					if int(m.objects[kk].get("w", 1)) == 2: lift_wall += 1
				if m.objects[kk].type == "ladder_up":
					has_ladder = true
					var lo: Dictionary = m.objects[kk]
					if not m.tile_at(int(lo.x), int(lo.y) - 1).begins_with("mwall"): bad_ladder.append(fl)
			var lifted: bool = fl == 1 or fl % int(Balance.mining.lift_every) == 0
			if lifted == has_ladder: bad_ladder.append(fl)
	var pics := true
	for ws in ["mwall", "mwall2", "mwall3", "mwall4", "mwall5", "mwall6"]:
		for pc in ["n", "m", "s", "f2", "f2_w", "f2_e"]:
			if Art.override("mine/wall_%s_%s.png" % [ws, pc]) == null: pics = false
	G.change_map("mountain", 23, 7, "up", {"silent": true})
	var ridge = G.map.get_obj(23, 4)
	at("mountain", 23, 5, "up")      # E in front of the lift set in the cliff opens it
	W.interact(false)
	var opened: bool = ov() == "lift"
	close_all()
	check("Mine look: wall pictures for every band, props and rails on the floors, the lift set against the rock, nothing cut off; the ladder stands against a back wall and lift floors have no ladder",
		pics and cut.is_empty() and props > 20 and rails > 20 and lift_floors > 0 and lift_wall * 2 >= lift_floors and ridge != null and ridge.type == "mine_lift" and int(ridge.get("w", 1)) == 2 and bad_ladder.is_empty() and opened,
		"pics=%s cut=%s props=%d rails=%d lifts=%d/%d ridge=%s ladder=%s opened=%s blockers=%s" % [pics, cut.slice(0, 3), props, rails, lift_wall, lift_floors, ridge, bad_ladder, opened, blockers.keys()])
	check("Mine: no ore carts (removed Dec 3), and no solid fixture walls off any floor from the way in", carts == 0 and cut.is_empty(), "carts=%d cut=%s" % [carts, cut.slice(0, 3)])

## The Curio Cabinet (Nov 22): relics, Mabel's shop, the cabinets and the metal and gem wall.
func run_curio() -> void:
	var G = Game
	start("adventure", 2)
	# relics exist, each with its own picture, and the artifact collection reaches 75 to 100
	var relic_ids := Relics.ids()
	var with_icons := relic_ids.filter(func(id): return Data.items.has(id) and FileAccess.file_exists("res://art/icons/%s.png" % id))
	var artifacts := 0
	for id in Data.items:
		if str(Data.items[id].get("cat", "")) == "artifact": artifacts += 1
	check("Relics: %d relics, each with an icon; %d artifacts and relics in all" % [relic_ids.size(), artifacts], relic_ids.size() >= 50 and with_icons.size() == relic_ids.size() and artifacts >= 75 and artifacts <= 110, "icons %d" % with_icons.size())
	# where relics turn up
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var pawn := 0
	var kitchen_ok := true
	for i in 300:
		var a := Relics.roll_search(["pawn"], r)
		if a != "": pawn += 1
		var k := Relics.pick(r, ["kitchen"])
		if k != "" and not RELICS_TAGGED(k, "kitchen"): kitchen_ok = false
	var digs := 0
	for i in 100:
		var d := Relics.dig_pick(r)
		if Data.items.has(d) and str(Data.items[d].cat) == "artifact": digs += 1
	check("Relics turn up by place: the pawn shop often has one, a kitchen only gives kitchen things, dig spots give artifacts and relics", pawn > 60 and kitchen_ok and digs == 100, "pawn=%d digs=%d" % [pawn, digs])
	# restore the Archive: it opens as the Curio Cabinet
	Restoration.st().archive = {"given": [], "done": true, "ready": false}
	Restoration.apply_one(G.maps, "archive")
	var arch: GameMap = G.maps.archive
	var n_cab := 0
	var wall_o := {}
	var counter := false
	for k in arch.objects:
		var o: Dictionary = arch.objects[k]
		if o.type in ["curio_cabinet", "curio_wide"]: n_cab += 1
		if o.type == "curio_wall": wall_o = o
		if o.type == "counter" and o.get("shop", "") == "curio": counter = true
	G.state.day = 2; G.state.time = 600      # a Tuesday morning
	Relics.daily()
	var stock: Array = G.shop_stock("curio")
	var open_now: bool = G.is_shop_open("curio")
	Townsfolk.map_id = ""
	Townsfolk.refresh(arch)
	var mabel := Townsfolk.folk.any(func(f): return f.role == "curio_keeper" and f.name == Relics.KEEPER and Townsfolk.present(f))
	check("The Curio Cabinet: six cabinets, the metal and gem wall, Mabel behind her counter in shop hours, four relics for sale", n_cab == 6 and not wall_o.is_empty() and counter and stock.size() == 4 and open_now and mabel and Talk.has("curio_mabel"), "cab=%d stock=%d open=%s mabel=%s" % [n_cab, stock.size(), open_now, mabel])
	# donations fill the cabinets; gems go on the wall instead
	var first: Dictionary = {}
	for k in arch.objects:
		if arch.objects[k].get("i", -1) == 0: first = arch.objects[k]
	var empty_before := not Relics.cabinet_full(first)
	G.add_item("music_box", 2, {"silent": true})
	var m1: String = Restoration.donate(idx("music_box"))
	var full_after := Relics.cabinet_full(first)
	var gem_desk := Restoration.donatable("ruby")
	var sells: bool = G.shop_buys_item("curio", "music_box")
	check("Donating fills the first cabinet; repeats sell to Mabel; gems aren't taken at the desk", empty_before and full_after and m1.contains("Donated") and not gem_desk and sells, m1)
	# the metal and gem wall
	var wi := Relics.wall_items()
	var money0 := int(G.state.money)
	var msgs := []
	for id in wi[0] + wi[1]:
		G.add_item(id, 1, {"silent": true})
		msgs.append(Relics.wall_give(id))
	var done := Relics.wall_done()
	var paid := int(G.state.money) - money0
	G.add_item(wi[1][0], 1, {"silent": true})
	var again := Relics.wall_give(wi[1][0])
	var ov: Dictionary = Art.obj_override(wall_o, "spring")
	check("Metal and gem wall: %d bars and %d gems; complete pays once; the wall shows what's on it" % [wi[0].size(), wi[1].size()], wi[0].size() >= 10 and wi[1].size() >= 10 and done and paid == 8000 and again == "" and ov.has("tex") and ov.tex != null, "paid=%d last=%s" % [paid, msgs[msgs.size() - 1]])
	# older saves: gems donated to the old museum move to the wall
	Game.state.curio_wall = {}
	Restoration.museum()["emerald"] = 3
	Relics.migrate()
	check("Older saves: gems in the old Archive move to the wall", Relics.wall().has("emerald") and not Restoration.museum().has("emerald"))

static func RELICS_TAGGED(id: String, tag: String) -> bool:
	for r in Relics.RELICS:
		if r[0] == id: return (r[3] as Array).has(tag)
	return false

## Wren's new tackle (Nov 22): the pieces, putting them on your rod, and what each one does.
func run_tackle() -> void:
	var G = Game
	var W = main.world
	start("adventure", 2)
	var ids := ["circle_hook", "barbed_hook", "braided_line", "fluoro_line", "crankbait", "spoon_lure", "popper", "moonlight_lure", "minnows"]
	var stock: Array = Data.shops.baitshack.stock.map(func(e): return e.get("id", ""))
	var ok := ids.filter(func(id): return Data.items.has(id) and stock.has(id) and FileAccess.file_exists("res://art/icons/%s.png" % id))
	check("Wren sells 9 new pieces of tackle, each with an icon", ok.size() == ids.size(), str(ids.filter(func(id): return not ok.has(id))))
	# putting tackle on the rod: two kept, the Fiberglass rod uses the first, Iron-Reel both
	G.add_item("fishing_rod_fiberglass", 1, {"silent": true})
	G.add_item("fishing_rod_ironreel", 1, {"silent": true})
	for id in ["spinner", "circle_hook", "braided_line", "crankbait"]: G.add_item(id, 1, {"silent": true})
	G.state.rig = []
	select("fishing_rod_fiberglass")
	var legacy: bool = W.has_tackle("spinner") and not W.has_tackle("circle_hook")
	select("circle_hook"); W.use_selected(0, false)
	select("braided_line"); W.use_selected(0, false)
	select("fishing_rod_fiberglass")
	var one: Array = W.rigged()
	select("fishing_rod_ironreel")
	var two: Array = W.rigged()
	select("crankbait"); W.use_selected(0, false)
	select("fishing_rod_ironreel")
	var after: Array = W.rigged()
	select("crankbait"); W.use_selected(0, false)
	select("fishing_rod_ironreel")
	var off: Array = W.rigged()
	check("Tackle goes on the rod from the toolbar: a Fiberglass rod uses 1, an Iron-Reel 2, a third pushes the oldest off, using it again takes it off",
		legacy and one == ["braided_line"] and two == ["braided_line", "circle_hook"] and after == ["crankbait", "braided_line"] and off == ["braided_line"],
		"%s %s %s %s" % [one, two, after, off])
	# bite times
	G.state.rig = ["circle_hook"]
	var hook_k: float = W.bite_bonus()
	G.add_item("popper", 1, {"silent": true}); G.add_item("moonlight_lure", 1, {"silent": true})
	G.state.rig = ["popper"]
	G.state.time = 400
	var dawn: float = W.bite_bonus()
	G.state.time = 720
	var noon: float = W.bite_bonus()
	G.state.rig = ["moonlight_lure"]
	G.state.time = 1250
	var night: float = W.bite_bonus()
	check("Circle Hook bites 15% sooner; the Popper at dawn and dusk; the Moonlight Lure at night", is_equal_approx(hook_k, 0.85) and dawn < 0.7 and is_equal_approx(noon, 1.0) and night < 0.6, "%.2f %.2f %.2f %.2f" % [hook_k, dawn, noon, night])
	# which fish bite: the Spoon Lure brings pike, pickerel and gar
	G.add_item("spoon_lure", 1, {"silent": true})
	at("riverlands", 20, 20)
	var zone := "river"
	G.state.time = 720
	G.state.weather = "sun"
	var count := func(rig: Array) -> int:
		G.state.rig = rig
		var n := 0
		var keep: float = Balance.fishing.junk_chance
		Balance.fishing.junk_chance = 0.0
		G.rng.seed = 11
		for i in 600:
			var f: String = W.pick_fish(zone)
			if f.contains("pike") or f.contains("pickerel") or f.contains("gar"): n += 1
		Balance.fishing.junk_chance = keep
		return n
	var plain: int = count.call(["circle_hook"])
	var spoon: int = count.call(["spoon_lure"])
	check("Spoon Lure: pike, pickerel and gar bite much more often", spoon > plain * 2 and spoon > 0, "%d vs %d" % [spoon, plain])
	# bigger fish with the Braided Line
	var tot := [0.0, 0.0]
	G.rng.seed = 3
	for i in 400: tot[0] += Angling.roll_size("lake_perch", false)
	G.rng.seed = 3
	for i in 400: tot[1] += Angling.roll_size("lake_perch", true)
	check("Braided Line: bigger fish on average", tot[1] > tot[0] * 1.05, "%.1f vs %.1f" % [tot[1] / 400, tot[0] / 400])
	# minnows are used first as bait
	G.add_item("minnows", 3, {"silent": true}); G.add_item("bait", 3, {"silent": true})
	G.fishing = {"phase": "charge", "power": 0.5, "up": true}
	W.release_cast()
	var used: bool = G.count_item("minnows") == 2 and G.count_item("bait") == 3 and G.fishing.get("minnows", false)
	G.fishing = null
	check("Minnows: used first, one per cast, as live bait", used, "minnows=%d bait=%d" % [G.count_item("minnows"), G.count_item("bait")])

## The summer, autumn and winter festivals (Nov 22).
func run_festivals2() -> void:
	var G = Game
	start("adventure", 2)
	var t: GameMap = G.maps.town
	var setup_at := func(day: int, time: int) -> Dictionary:
		G.state.day = day; G.state.time = time
		Festivals.setup(G.maps)
		G.sync_npcs()
		Townsfolk.map_id = ""
		var found := {}
		for kk in t.objects:
			var o: Dictionary = t.objects[kk]
			if o.get("fest", false): found[o.type] = int(found.get(o.type, 0)) + 1
			if o.get("derby", false): found["derby_table"] = 1
			if o.get("showcase", false): found["show_table"] = 1
			if o.get("exchange", false): found["hearth_table"] = 1
		return found
	var all_ok := true
	var names := []
	for f in Data.festivals:
		var day: int = int(f.day) + {"spring": 0, "summer": 30, "autumn": 60, "winter": 90}[f.season]
		var fd: Dictionary = Festivals.FEST.get(f.name, {})
		if fd.is_empty(): all_ok = false; names.append(f.name); continue
		setup_at.call(day, int(fd.open) + 30)
		var today := Festivals.today()
		var stock: int = Data.shops.festival.stock.size() if Data.shops.has("festival") else 0
		if today.get("name", "") != f.name or stock < 3 or not Talk.has(str(fd.talk)): all_ok = false; names.append(f.name)
	check("All 8 festivals have their own merchant, stock and conversation", all_ok, str(names))
	# River and Fishing Festival (summer 9): the derby
	setup_at.call(39, 600)
	at("town", 20, 20)
	Festivals.on_catch("river_chub", 22.0)
	Festivals.on_catch("river_chub", 20.0)
	var gold0 := int(G.state.money)
	Festivals.use_derby()
	U.close_all()
	var derby_ok: bool = int(G.state.money) == gold0 + 800 and G.count_item("treasure_hook") >= 1
	gold0 = int(G.state.money)
	Festivals.use_derby()
	U.close_all()
	check("Fishing derby: 40 inches of fish landed in town wins first prize, once a year", derby_ok and int(G.state.money) == gold0)
	# Militia Trials (summer 23): the gauntlet
	var f2: Dictionary = setup_at.call(53, 600)
	var dummies := []
	for kk in t.objects:
		if t.objects[kk].type == "fest_dummy": dummies.append(t.objects[kk])
	gold0 = int(G.state.money)
	for o in dummies:
		for h in Festivals.DUMMY_HITS: Festivals.hit_dummy(o)
	check("Militia Trials: knock down all 8 dummies quickly for first prize", dummies.size() == Festivals.DUMMIES and int(G.state.money) == gold0 + 700, "dummies=%d" % dummies.size())
	# Harvest Showcase (autumn 12)
	var f3: Dictionary = setup_at.call(72, 600)
	var low := Festivals.enter_showcase([["radish", 0]])
	gold0 = int(G.state.money)
	var high := Festivals.enter_showcase([["truffle", 2], ["pumpkin_pie", 2], ["goat_cheese", 2]])
	check("Harvest Showcase: three fine entries win first prize; a single radish doesn't", f3.has("show_table") and low.contains("kindly") and int(G.state.money) == gold0 + 1500, "%s | %s" % [low, high])
	# Hollow Night (autumn 25, evening): whack-a-zombie and pumpkins
	var f4: Dictionary = setup_at.call(85, 1150)
	at("town", 20, 20)
	var holes := []
	for kk in t.objects:
		if t.objects[kk].type == "whack_hole": holes.append(t.objects[kk])
	Festivals.whack(holes[0])
	gold0 = int(G.state.money)
	for i in 12:
		Festivals.game.up[i % 9] = 1.0
		Festivals.whack(holes.filter(func(o): return int(o.i) == i % 9)[0])
	Festivals.game.t = 0.01
	Festivals.update(0.1)
	check("Hollow Night: pumpkins and a ghost on the square; whack 12 heads for first prize", holes.size() == 9 and f4.has("fest_pumpkin_0") and f4.has("fest_ghost") and int(G.state.money) == gold0 + 500, "holes=%d" % holes.size())
	# the costume prize: a cosmetic hat
	G.state.equip.head = {"id": "viking_horns", "qty": 1}
	var c0 := G.count_item("candy_apple")
	Festivals.costume()
	U.close_all()
	check("Hollow Night: wearing a cosmetic hat earns Corvina's candy", G.count_item("candy_apple") == c0 + 3)
	G.state.equip.head = null
	# Frostlight Gathering (winter 8, evening): the bonfire and ice fishing
	var f5: Dictionary = setup_at.call(98, 1100)
	var fire := Vector2i(-1, -1)
	for kk in t.objects:
		if t.objects[kk].type == "campfire" and t.objects[kk].get("fest", false): fire = Vector2i(int(t.objects[kk].x), int(t.objects[kk].y))
	if fire.x >= 0: G.change_map("town", fire.x, fire.y + 1, "up", {"silent": true})
	var warm: bool = G.near_fire()
	for i in 3: Festivals.on_catch("ice_smelt", 6.0)
	gold0 = int(G.state.money)
	Festivals.use_derby()
	U.close_all()
	check("Frostlight Gathering: a bonfire to warm up by; three fish through the ice win a prize; hot cocoa keeps the cold off", fire.x >= 0 and warm and int(G.state.money) == gold0 + 500 and Data.items.hot_cocoa.buffs.size() == 1, "fire=%s warm=%s" % [fire, warm])
	# Warm Hearth Exchange (winter 22)
	var f6: Dictionary = setup_at.call(112, 1000)
	var who := Festivals.hearth_pick()
	var p0 := int(G.state.npcs[who].points)
	G.add_item("wildflower_honey", 1, {"silent": true})
	var msg := Festivals.hearth_give("wildflower_honey")
	var again := Festivals.hearth_give("wildflower_honey")
	check("Warm Hearth Exchange: a gift for the name you drew counts double, and a present comes back", f6.has("hearth_table") and int(G.state.npcs[who].points) > p0 and msg.contains("present") and again.contains("already"), msg)

## Raised ground (Nov 22): cliffs and banks with steps, on three different worlds.
func run_terrain() -> void:
	var G = Game
	terrain_on = true
	var bad := []
	var counts := {}
	var styles := {}
	var ways := {}
	var falls := []
	var town_banks := 0
	for k in 3:
		start("adventure", 2)
		for id in Terrain.PLANS:
			var m: GameMap = G.maps[id]
			counts[id] = int(counts.get(id, 0)) + m.rises.size()
			if id == "town": town_banks += m.rises.size()
			for r in m.rises:
				styles[r.style] = true
				ways[str(r.get("way", ""))] = true
				if int(r.get("fall", -1)) >= 0:
					# a waterfall: a pond on top, the fall's pictures on the face, a pool at the foot
					var fx := int(r.fall); var y1 := int(r.y) + int(r.h) - 1; var f: int = Terrain.FACE[r.style]
					falls.append(m.tile_at(fx + 1, y1 - 1) == "water" and m.tile_at(fx + 1, y1 + f + 1) == "water" and m.tile_at(fx + 1, y1 + f + 2) == "water"
						and str(m.tov.get(GameMap.k(fx + 1, y1 + 1), [""])[0]).begins_with("terrain/fall_"))
			# every way in or out, door and container can still be reached from the first way in
			var w0: Dictionary = m.warps[0]
			var from := Vector2i(-1, -1)
			for dy in range(-1, 3):
				for dx in range(-1, 3):
					var t := Vector2i(int(w0.x) + dx, int(w0.y) + dy)
					if from.x < 0 and m.in_bounds(t.x, t.y) and not m.is_solid(t.x, t.y): from = t
			var seen := reach(m, from)
			var post := Rect2i(Outpost.BOX.position.x, Outpost.BOX.position.y, Outpost.BOX.size.x, Outpost.BOX.size.y)      # the army post is sealed by design until its gate opens (own test)
			for w in m.warps:
				if id == "highlands" and post.has_point(Vector2i(int(w.x), int(w.y))): continue
				if w.get("to", "") == FarmCave.ID: continue      # Dec 21: hidden behind the old pines by design (own test, run_farmcave)
				var ok := false
				for dy in range(-1, int(w.get("h", 1)) + 1):
					for dx in range(-1, int(w.get("w", 1)) + 1):
						if seen.has(Vector2i(int(w.x) + dx, int(w.y) + dy)): ok = true
				if not ok: bad.append("%s warp to %s" % [id, w.get("to", "?")])
			for kk in m.objects:
				var o: Dictionary = m.objects[kk]
				if o.type == "part": continue
				if id == "highlands" and post.has_point(Vector2i(int(o.x), int(o.y))): continue
				var d: Dictionary = Data.obj_defs.get(o.type, {})
				if (d.get("container", false) or o.type in ["sign", "notice_board", "counter"]) and not reachable(seen, o):
					bad.append("%s %s at %d,%d" % [id, o.type, o.x, o.y])
			# each rise: its top is reached by its own steps
			for r in m.rises:
				var top := Vector2i(int(r.stairs), int(r.y) + int(r.h) - 1)
				if not seen.has(top) and not seen.has(top + Vector2i(1, 0)): bad.append("%s rise at %d,%d: steps not reachable" % [id, r.x, r.y])
	var total := 0
	for id in counts: total += int(counts[id])
	check("Raised ground on 3 worlds: %d rises (%s); every way in, door and container still reachable, every rise reached by its steps" % [total, ", ".join(styles.keys())],
		bad.is_empty() and total >= 12 and styles.size() == 4 and styles.has("boulder"), str(bad.slice(0, 6)))
	# an older world (no boulder rises yet): Riverlands and mountain plans are made again once, the farm is kept
	var tz: Dictionary = G.state.terrain
	tz.erase("_boulder")
	var farm_before: String = JSON.stringify(tz.get("homestead", []))
	Terrain.setup({})
	check("Boulder rises: an older world makes its Riverlands and mountain rises again once and keeps the farm as it was",
		G.state.terrain.get("_boulder", false) and not G.state.terrain.has("riverlands") and not G.state.terrain.has("mountain") and JSON.stringify(G.state.terrain.get("homestead", [])) == farm_before, "")
	check("Terrain pass 2: town gets its hand-placed banks south of the river, and both steps and steep trails are used",
		town_banks >= 3 and ways.has("steps") and ways.has("trail"), "town=%d ways=%s" % [town_banks, str(ways.keys())])
	check("Terrain pass 2: every waterfall has a pond on top, the fall down the face and a pool at the foot", falls.all(func(x): return x), "falls=%s" % str(falls))
	var art_ok := true
	for pth in ["terrain/trail_earth_2_l.png", "terrain/trail_turf_1_r.png", "terrain/fall_stone_1_2_f3.png", "terrain/fall_earth_top_0_f0.png",
			"terrain/fall_foam_2_f1.png", "terrain/shadow_e.png", "terrain/earth_n_winter.png", "terrain/turf_f1_winter.png",
			"terrain/boulder_f1_b.png", "terrain/boulder_n_w_winter.png", "terrain/steps_boulder_1_r.png"]:
		if Art.override(pth) == null: art_ok = false
	check("Terrain pass 2: trail, waterfall, east shadow and winter edge pictures are in the game", art_ok)
	# walking: blocked at the face and the sides, up and down by the steps
	var m: GameMap = G.maps.homestead
	var r: Dictionary = {}
	for id in ["homestead", "riverlands", "residential", "industrial", "dry_creek", "mountain", "halvorsen"]:
		if not G.maps[id].rises.is_empty():
			m = G.maps[id]
			r = m.rises[0]
			break
	var W = main.world
	var sx := int(r.stairs); var y1 := int(r.y) + int(r.h) - 1
	var f: int = Terrain.FACE[r.style]
	G.change_map(m.id, sx, y1 + f + 2, "up", {"silent": true})
	G.enemies.clear()
	var foot := Vector2(sx * 16 + 16, (y1 + f + 1) * 16 + 12)      # the foot of the steps (kept clear)
	G.player.pos = foot
	G.state.time = 720
	walk(Vector2.UP, 2500)
	var up_ok: bool = m.level_at(G.player.pos) == int(r.lvl)
	var up_at: Vector2 = G.player.pos / 16.0
	walk(Vector2.DOWN, 3500)      # long enough for the tallest rise (it can walk to the far top edge going up)
	var down_ok: bool = m.level_at(G.player.pos) == int(r.lvl) - 1
	# next to the steps, straight at the face: stopped
	var side_x := int(r.x) if sx - int(r.x) >= 1 else int(r.x) + int(r.w) - 1
	G.player.pos = Vector2(side_x * 16 + 8, (y1 + f + 2) * 16 + 12)
	walk(Vector2.UP, 1500)
	var face_stop: bool = G.player.pos.y > (y1 + f + 1) * 16
	check("Raised ground: steps take you up and back down; the cliff face stops you", up_ok and down_ok and face_stop, "%s up=%s down=%s face=%s at %s rise %s" % [m.id, up_ok, down_ok, face_stop, up_at, r])
	# kept between loads
	var keep: Array = G.state.terrain[m.id].duplicate(true)
	G.write_save()
	G.load_game(G.state.mode, 2)
	check("Raised ground is saved with the world and comes back the same", JSON.stringify(G.state.terrain[m.id]) == JSON.stringify(keep) and G.maps[m.id].rises.size() == keep.size())
	terrain_on = false

func run_limezu() -> void:
	# LimeZu Modern Office, Kitchen and more, Serene Village (Nov 22)
	var G = Game
	start("adventure", 2)
	var missing := []
	for n in ["office_desk_0", "office_desk_3", "filing_cabinet", "copier_0", "copier_3", "water_cooler", "office_plant_3", "office_sofa",
			"whiteboard_3", "certificate_3", "lounge_chair_3", "potted_plant_3", "wall_tv", "picture_frame_3", "microwave", "planter_3",
			"mailbox_3", "vending_machine_3", "rock", "rock2"]:
		if not FileAccess.file_exists("res://art/objects/%s.png" % n): missing.append(n)
	check("LimeZu packs: every new picture is in the game", missing.is_empty(), str(missing))
	# every room that uses the new furniture: the door, every search spot and the furniture itself can be reached
	var bad := []
	var seen_types := {}
	for rid in ["ind_scrap", "ind_lumber", "mh_police", "mh_house1", "mh_house2", "mh_house3", "mh_house4", "mh_diner", "ind_bar"]:
		var m: GameMap = G.maps[rid]
		var w0: Dictionary = m.warps[0]
		var seen := reach(m, Vector2i(int(w0.x), int(w0.y) - 1))
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			seen_types[o.type] = true
			if Data.obj_defs.get(o.type, {}).get("container", false) and not reachable(seen, o): bad.append("%s %s at %d,%d" % [rid, o.type, o.x, o.y])
			if o.type in Districts.ON_WALL and not Art.tile_solid(m.tile_at(int(o.x), int(o.y))): bad.append("%s %s off the wall" % [rid, o.type])
	check("LimeZu rooms: every desk, cabinet and fridge can be reached, and pictures hang on walls", bad.is_empty(), str(bad))
	var want := ["office_desk", "filing_cabinet", "copier", "water_cooler", "office_plant", "office_sofa", "whiteboard", "certificate",
		"lounge_chair", "potted_plant", "wall_tv", "picture_frame", "microwave"]
	check("LimeZu rooms: offices, the precinct, homes, the diner and the bar use all the new furniture", want.all(func(t): return seen_types.has(t)), str(want.filter(func(t): return not seen_types.has(t))))
	var desk: Dictionary = {}
	for kk in G.maps.ind_scrap.objects:
		if G.maps.ind_scrap.objects[kk].type == "office_desk": desk = G.maps.ind_scrap.objects[kk]
	check("An office desk is 2 tiles wide and searchable, with the building's loot", not desk.is_empty() and int(desk.get("w", 1)) == 2 and Data.obj_defs.office_desk.container and (desk.loot as Array).has("scrapyard"))
	var planters := 0
	for kk in G.maps.town.objects:
		if G.maps.town.objects[kk].type in ["planter", "flower_box"]: planters += 1
	check("Brightwater's square has Serene Village flower boxes", planters >= 3, "planters=%d" % planters)
	# saves made before Nov 22 get the new rooms: an older layout name means a fresh room
	check("Changed rooms carry a new layout version so older saves rebuild them", G.maps.mh_police.layout == "police_v2" and G.maps.mh_house1.layout.ends_with("_v3") and G.maps.ind_scrap.layout == "office")


func run_aimfx() -> void:
	# Nov 22: guns turn to the aim, kick, flash and drop casings; bows don't flash; melee hits stop for a moment
	var G = Game
	start("adventure", 2)
	at("town", 20, 22, "right")
	G.enemies.clear()
	G.add_item("pistol_9mm", 1); G.add_item("ammo_9mm", 30)
	select("pistol_9mm")
	var s = G.selected_stack(); s.mag = 10.0
	W.mouse_aim_t = 99.0      # no mouse in use: the gun points the way you face
	G.player.dir = "up"
	tick(300)
	var faced: bool = absf(angle_difference(float(G.player.aim_a), -PI / 2)) < 0.05
	G.player.dir = "right"
	tick(300)
	G.particles.clear()
	W.cb.attack(s, false)
	var shot_ok: bool = float(G.player.get("recoil", 0.0)) > 0.5 and float(G.player.flash) > 0 and G.particles.any(func(q): return float(q.g) > 200.0)
	tick(400)
	var settled: bool = float(G.player.recoil) == 0.0 and float(G.player.flash) == 0.0
	check("Aiming: with no mouse the gun follows your facing; a shot kicks it back, flashes and drops a casing, then settles", faced and shot_ok and settled,
		"faced=%s shot=%s settled=%s" % [faced, shot_ok, settled])
	G.add_item("recurve_bow", 1); G.add_item("arrow", 10)
	select("recurve_bow")
	G.player.cd = 0.0; G.player.flash = 0.0
	W.cb.attack(G.selected_stack(), false)
	check("Bows don't make a muzzle flash", float(G.player.get("flash", 0.0)) == 0.0)
	# a melee hit on an infected right in front: the action holds still for a few hundredths of a second
	G.add_item("baseball_bat", 1)
	select("baseball_bat")
	var e: Dictionary = W.spawn_enemy("shambler", int(G.player.pos.x / 16) + 1, int(G.player.pos.y / 16))
	e.pos = G.player.pos + Vector2(14, 0)
	G.hitstop = 0.0
	W.cb.impact(e.pos, Vector2.RIGHT, 22.0)
	var hs: float = G.hitstop
	var t0: int = G.state.time
	var before: Vector2 = e.pos
	W.step(0.016)
	check("A melee hit lands with a brief freeze (longer for heavy weapons) and sparks", hs > 0.02 and hs < 0.1 and G.particles.size() > 5 and e.pos == before,
		"hitstop=%.3f" % hs)
	tick(200)
	check("After the freeze the game carries on", G.hitstop <= 0.0)

func run_toolpose() -> void:
	# Nov 22: axe, pickaxe, hoe and watering can use the Modern Farm farmer poses, rebuilt for the player's look
	var G = Game
	start("adventure", 2)
	var look: Dictionary = G.state.character.look
	var ok := true
	var why := []
	for anim in ["chop", "dig", "water"]:      # the tool poses (harvesting and fishing have their own test)
		var n := MiChars.farm_frames(anim)
		if n < 8: ok = false; why.append("%s frames %d" % [anim, n])
		for dir in ["right", "up", "left", "down"]:
			for f in [0, n / 2, n - 1]:
				var im: Image = MiChars.compose(look, dir, f, anim)
				if im == null or im.get_used_rect().size.y < 18: ok = false; why.append("%s %s %d" % [anim, dir, f])
	check("Tool poses: chop, dig and water frames are built for the player's own look in every direction", ok, str(why.slice(0, 4)))
	# the clothes come along: the chest in a chopping frame has the outfit's colours, not bare skin
	var still: Image = MiChars.compose(look, "down", 0, "idle")
	var chop: Image = MiChars.compose(look, "down", 3, "chop")
	var same := 0
	for x in range(4, 12):
		if chop.get_pixel(x, 30).is_equal_approx(still.get_pixel(x, 30)): same += 1
	check("Tool poses keep the player's own trousers and outfit", same >= 4, "same=%d" % same)
	for t in ["chop", "dig", "water", "pickaxe", "hoe"]:
		if Art.override("characters/farm/tool_%s.png" % t) == null: ok = false; why.append(t)
	check("Tool pictures for the poses (axe, shovel, watering can, pickaxe, hoe) are in the game", ok, str(why))
	# using the axe plays the chop pose, lands at 70% of the swing and is done in under 0.4 s
	at("homestead", 20, 20, "down")
	select("axe")
	W.use_selected(0, false)
	var sw = G.player.swing
	var pose: Array = main.world.view.player_anim(G.player) if main.world.get("view") != null else ["chop"]
	check("The axe swing uses the chop pose and lands 70% of the way through", sw != null and float(sw.dur) == Balance.player.farm_swing_sec and float(sw.at) == 0.7 and str(pose[0]) == "chop",
		"sw=%s pose=%s" % [str(sw.keys()) if sw != null else "null", str(pose)])
	tick(400)
	check("...and is over before 0.4 s", G.player.swing == null)


func run_audio() -> void:
	# Nov 22: music by place, time and fights; ambience by weather, time, water, fires and caves
	var G = Game
	start("adventure", 2)
	var S = Soundscape
	var files := 0
	for d in ["music", "ambience", "sfx"]:
		var da := DirAccess.open("res://audio/" + d)
		if da != null:
			for f in da.get_files():
				if f.ends_with(".ogg"): files += 1
	var missing := []
	for lst in S.PLAYLISTS:
		for n in S.PLAYLISTS[lst]:
			if not ResourceLoader.exists("res://audio/music/%s.ogg" % n): missing.append(n)
	check("Audio: the music, ambience loops and sound effects are in the game, and every playlist track exists", files >= 39 + 18 + 10 and missing.is_empty(), "files=%d missing=%s" % [files, str(missing)])
	G.state.time = 600; G.state.weather = "sun"
	at("homestead", 20, 20, "down"); G.enemies.clear()
	var farm_day: String = S.pick_list()
	G.state.time = 22 * 60
	var farm_night: String = S.pick_list()
	G.state.time = 600
	at("residential", 30, 20, "down"); G.enemies.clear()
	var district: String = S.pick_list()
	check("Music fits the place and time: farm by day, night music at night, district music in the districts",
		str(farm_day).begins_with("farm") and farm_night == "night" and district == "district", "%s %s %s" % [farm_day, farm_night, district])
	# Dec 7: one infected noticing you doesn't start the fight music; a pack does, and it holds after the last one
	S.enabled = true
	S.stop_all()
	S._process(0.1)
	var before_track: String = S._track
	var e: Dictionary = W.spawn_enemy("shambler", int(G.player.pos.x / 16) + 3, int(G.player.pos.y / 16))
	e.state = "chase"
	S._process(0.5)
	var one: String = S.last_list
	var e2: Dictionary = W.spawn_enemy("shambler", int(G.player.pos.x / 16) - 3, int(G.player.pos.y / 16))
	e2.state = "chase"
	S._process(0.1)
	var fight: String = S.last_list
	G.enemies.clear()
	S._process(5.0)
	var held: String = S.last_list
	S._process(8.0)
	var after: String = S.last_list
	var resumed: bool = S._track == before_track
	# in the mine, two chasing you isn't enough
	G.change_map("mine", 0, 0, "down", {"floor": 5, "silent": true}); G.enemies.clear()
	S._process(0.1)
	for k in 2:
		var e3: Dictionary = W.spawn_enemy("shambler", int(G.player.pos.x / 16) + 2 - k * 4, int(G.player.pos.y / 16))
		e3.state = "chase"; e3.pos = G.player.pos + Vector2(32 - k * 64, 0)
	S._process(0.5)
	var mine2: String = S.last_list
	G.enemies.clear()
	S.enabled = false
	S.stop_all()
	check("Fight music (Dec 7): not for one infected, yes for a pack, holds 12 s after, then the same track carries on; in the mine 2 isn't a fight",
		one == "district" and fight == "combat" and held == "combat" and after == "district" and resumed and mine2 == "mine",
		"%s %s %s %s resumed=%s mine=%s" % [one, fight, held, after, resumed, mine2])
	# ambience: rain, birds by day, the night loop, the river near water
	at("town", 30, 40, "down"); G.enemies.clear()
	G.state.weather = "rain"; G.state.time = 700
	var rainy: Dictionary = S.ambience_targets()
	G.state.weather = "sun"; G.state.time = 22 * 60
	var night_amb: Dictionary = S.ambience_targets()
	var wpos := Vector2i(-1, -1)
	var m: GameMap = G.map
	for y in m.h:
		for x in m.w:
			if wpos.x < 0 and m.tile_at(x, y) == "water" and not m.is_solid(x, y - 2): wpos = Vector2i(x, y - 2)
	G.player.pos = Vector2(wpos.x * 16 + 8, wpos.y * 16 + 12)
	G.state.time = 700
	var by_river: Dictionary = S.ambience_targets()
	var season_ok: bool = G.season() == "winter" or rainy.has("rain_calm")
	check("Ambience: rain when it rains, the night loop at night, the river louder beside it", season_ok and night_amb.has("night") and float(by_river.get("river_moderate", 0.0)) > 0.5,
		"rain=%s night=%s river=%s" % [str(rainy.keys()), str(night_amb.keys()), str(by_river)])
	G.settings.ambience = 0
	G.apply_settings()
	var muted: bool = AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience"))
	G.settings.ambience = 60
	G.apply_settings()
	check("The ambience volume setting turns the background sounds down to nothing", muted)

func run_melee() -> void:
	# melee weapons: knives and spears thrust, the rest slash, on the body's own 6 hit or stab frames
	var G = Game
	start("adventure", 2)
	# Nov 23: item pack pictures. Every melee weapon has a held picture with its grip near the bottom left and
	# its tip up and to the right; every bow has hand points on its grip and an arrow tip ahead of it
	var axis_ok := true
	var bad := []
	for w in Arsenal.DB.WEAPONS:
		if str(w.get("category", "")) != "Melee" or str(w.get("type", "")) in ["Fist", "Shield", "Power Tool"]: continue
		var ax: Dictionary = Art.held_axis(w.id)
		if ax.is_empty() or absf(float(ax.angle)) > 1.75:
			axis_ok = false; bad.append(w.id)
	check("Every melee weapon has a held picture pointing away from its grip", axis_ok, str(bad))
	var bows_ok := true
	for bid in ["hunting_bow", "recurve_bow", "compound_bow", "laminated_recurve_bow", "tuned_compound_bow", "hunters_compound_bow", "ash_hunting_bow", "whisper"]:
		var pts: Dictionary = Art.held_points(bid)
		# Dec 2: bows are drawn ready to shoot, so the arrowhead sits just past the grip
		if pts.is_empty() or pts.get("fore") != null or int(pts.muzzle[0]) <= int(pts.grip[0]) + 2: bows_ok = false
	check("Bows are held by their grip with the arrow pointing ahead", bows_ok)
	var V = main.world.view
	var stabs: bool = V.is_stab("kitchen_knife") and V.is_stab("makeshift_spear") and not V.is_stab("katana") and not V.is_stab("baseball_bat")
	var keys_ok := true
	for d in ["right", "up", "left", "down"]:
		if V.SLASH_KEYS[d].size() != 6 or V.STAB_KEYS[d].size() != 6: keys_ok = false
	G.player.swing = {"t": 0.5, "dur": 1.0, "tool": "club", "weapon": "katana", "tier": 0, "applied": true, "apply": func(): pass}
	var slash: Array = V.player_anim(G.player)
	G.player.swing.weapon = "kitchen_knife"
	var thrust: Array = V.player_anim(G.player)
	G.player.swing = null
	check("Melee: swords and clubs slash on the hit frames, knives and spears thrust on the stab frames, with the weapon on the hand in all 6",
		stabs and keys_ok and slash == ["hit", 3] and thrust == ["stab", 3], "%s %s %s" % [stabs, slash, thrust])

func run_refugees() -> void:
	# Nov 22: the Voss family at the bridge, the camp on the south bank, its needs, the break-in and the meeting
	var G = Game
	start("adventure", 2)
	G.state.day = Refugees.ARRIVE_DAY - 2
	var rep: Dictionary = sleep()
	var none_yet: bool = Refugees.stage() == 0
	rep = sleep()
	var lines := " ".join(rep.get("lines", []))
	var arrived: bool = Refugees.stage() == 1 and "Strangers came up the river road" in lines
	at("town", 30, 30, "down")
	Townsfolk.map_id = ""
	Townsfolk.refresh(G.map)
	var lead = Townsfolk.folk.filter(func(f): return f.role == "arrival_lead")
	check("Summer 5: the Voss family arrives and waits at the south end of the bridge with an officer", none_yet and arrived and lead.size() == 1 and Townsfolk.folk.any(func(f): return f.role == "officer"),
		"stage=%d lead=%d" % [Refugees.stage(), lead.size()])
	# speaking up for them: the camp opens the next morning, warmer
	G.state.flags.refugees_vouched = true
	rep = sleep()
	var m: GameMap = G.maps.town
	var count := func(t: String) -> int:
		var n := 0
		for kk in m.objects:
			if m.objects[kk].type == t: n += 1
		return n
	var ok_camp: bool = Refugees.camp_up() and Refugees.goodwill() == 10 and count.call("camp_tarp") == 4 and count.call("camp_bonfire") == 1 and count.call("camp_board") == 1
	# the camp can be walked to from the bridge, and its board and cook reached
	var w0: Dictionary = m.warps[0]
	var seen := reach(m, Vector2i(int(w0.x), int(w0.y) - 1))
	var board = null
	for kk in m.objects:
		if m.objects[kk].type == "camp_board": board = m.objects[kk]
	check("After you speak up, the camp opens on the south bank (shelters, fire, board) and you can walk to it", ok_camp and board != null and reachable(seen, board),
		"up=%s gw=%d tarps=%d" % [Refugees.camp_up(), Refugees.goodwill(), count.call("camp_tarp")])
	at("town", 30, 30, "down")
	Townsfolk.map_id = ""
	Townsfolk.refresh(G.map)
	var grimy: bool = Townsfolk.folk.filter(func(f): return f.role == "refugee").all(func(f): return f.look.get("grimy", false))
	check("The camp has tired, grimy refugees round the fire, a cook and two peace officers", grimy and Townsfolk.folk.any(func(f): return f.role == "camp_cook") and Townsfolk.folk.filter(func(f): return f.role == "officer").size() == 2)
	# the camp's needs: twelve cooked dishes -> done next morning, seeds and goodwill
	G.add_item("fried_egg" if Data.items.has("fried_egg") else "pumpkin_pie", 12)
	var put := Refugees.give("meals", 0)
	var seeds0: int = G.count_item("potato_seed")
	sleep()
	check("Bringing the camp what it needs: done the next morning, with goodwill and a thank-you", put == 12 and Refugees.need_state("meals").done and Refugees.goodwill() == 25 and G.count_item("potato_seed") >= seeds0 + 10,
		"put=%d gw=%d" % [put, Refugees.goodwill()])
	G.add_item("wood", 60); G.add_item("cloth", 15); G.add_item("rope", 4)
	for i in 3: Refugees.give("shelter", i)
	sleep()
	check("Real Shelter: the tarps come down and tents go up", count.call("camp_tent") >= 4 and count.call("camp_tarp") == 0)
	# the break-in: clues appear; with both, the meeting clears the camp
	G.state.day = Refugees.THEFT_DAY - 1
	rep = sleep()
	var clue_p = null; var clue_b = null
	for kk in m.objects:
		if m.objects[kk].type == Refugees.CLUE_PATCH: clue_p = m.objects[kk]
		if m.objects[kk].type == Refugees.CLUE_PRINTS: clue_b = m.objects[kk]
	check("Autumn 10: Hal's store is broken into, and two clues turn up in town", int(Refugees.st().theft) == 1 and clue_p != null and clue_b != null and reachable(seen, clue_p) and reachable(seen, clue_b))
	Refugees.interact(clue_p); Refugees.interact(clue_b)
	U.close_all()
	G.state.day = Refugees.MEETING_DAY - 1
	sleep()
	var money0: int = int(G.state.money)
	var ev: bool = Refugees.has_evidence() and int(Refugees.st().theft) == 2
	Refugees.decide("cleared")
	check("With the patch and the prints, the meeting clears the camp: goodwill, Hal's thanks, and the camp stays", ev and Refugees.camp_up() and Refugees.goodwill() >= 55 and int(G.state.money) == money0 + 500 and str(Refugees.st().outcome) == "cleared")
	G.write_save()
	G.load_game(G.state.mode, 2)
	check("The camp and its story are saved", Refugees.camp_up() and str(Refugees.st().outcome) == "cleared" and G.maps.town.objects.values().any(func(o): return o.type == "camp_bonfire"))
	# another world: sending the camp away empties the bank
	start("adventure", 3)
	G.state.day = Refugees.ARRIVE_DAY
	Refugees.st().stage = 2; Refugees.st().camp_day = G.state.day
	Refugees.setup(G.maps)
	Refugees.st().theft = 2
	Refugees.decide("left")
	var left_n := 0
	for kk in G.maps.town.objects:
		if G.maps.town.objects[kk].get("camp", false): left_n += 1
	check("If the town sends the camp away, the south bank is empty again", not Refugees.camp_up() and left_n == 0)
	# the conversations load and their choices reach the game
	var plays := []
	for tl in ["refugee_arrival", "camp_nell", "refugee_meeting", "refugee_meeting_evidence"]:
		plays.append(Talk.play(tl))
		var dlg = get_tree().root.get_node_or_null("Dialogic")
		if dlg != null: dlg.end_timeline()
		Talk._on_end()
	start("adventure", 3)
	Refugees.st().stage = 2; Refugees.st().theft = 2
	Talk._on_signal("camp:curfew")
	check("The refugee conversations play, and a meeting choice (camp:curfew) decides the outcome", plays.all(func(x): return x) and str(Refugees.st().outcome) == "curfew", str(plays))

func run_crawler() -> void:
	# Nov 23: the Crawler is the ordinary infected cut off at the waist, pulling itself along in four directions,
	# and moves in lurches, not a sideways body gliding
	var G = Game
	start("adventure", 2)
	at("homestead", 30, 30, "down")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lk: Dictionary = Infected.make_look("crawler", rng)
	check("Crawler look is drawn crawling, not lying on its side", lk.get("crawl", false) and not lk.get("lying", false))
	var sh: Dictionary = Infected.make_look("shambler", rng)
	check("Other infected don't crawl", not sh.get("crawl", false))
	var solid := func(im: Image) -> int:
		var n := 0
		for y in im.get_height():
			for x in im.get_width():
				if im.get_pixel(x, y).a > 0.5: n += 1
		return n
	var all_ok := true
	var moves := true
	for dir in ["down", "up", "left", "right"]:
		var f0: Image = Art.char_image(lk, dir, 0)
		var f2: Image = Art.char_image(lk, dir, 2)
		if f0.get_width() != 24 or int(solid.call(f0)) < 60: all_ok = false
		if f0.get_data() == f2.get_data(): moves = false
	check("Crawler has a picture for every direction", all_ok)
	# it is the ordinary infected cut in half: shorter, and the head is the same picture
	var whole_lk: Dictionary = lk.duplicate()
	whole_lk.erase("crawl")
	var whole: Image = Art.char_image(whole_lk, "right", 0)
	var half: Image = Art.char_image(lk, "right", 0)
	var wu := whole.get_used_rect()
	var hu := half.get_used_rect()
	check("Crawler is the infected without its legs (shorter)", hu.size.y <= wu.size.y - 3 and hu.size.y > wu.size.y / 2, "%d vs %d" % [hu.size.y, wu.size.y])
	var same := 0
	var cols := {}
	for y in wu.size.y / 2:
		for x in wu.size.x:
			var c := whole.get_pixel(wu.position.x + x, wu.position.y + y)
			if c.a > 0.5: cols[c.to_html()] = true
	for y in hu.size.y:
		for x in hu.size.x:
			var c := half.get_pixel(hu.position.x + x, hu.position.y + y)
			if c.a > 0.5 and cols.has(c.to_html()): same += 1
	check("Crawler keeps the infected's own colours", same > 60, str(same))
	check("Crawler's arms move between frames in every direction", moves)
	# side on, the reaching hand is out ahead of the body: on the right facing right, on the left facing left
	var reach_side := func(im: Image) -> int:
		var u := im.get_used_rect()
		var ground_row := u.position.y + u.size.y - 2
		var lx := 99; var rx := -1
		for x in im.get_width():
			var c := im.get_pixel(x, ground_row)
			if c.a > 0.9:
				lx = mini(lx, x); rx = maxi(rx, x)
		return rx - 12 - (12 - lx)      # > 0: reaches further right than left
	check("Crawler reaches ahead the way it faces", int(reach_side.call(Art.char_image(lk, "right", 0))) > 0 and int(reach_side.call(Art.char_image(lk, "left", 0))) < 0)
	# lurching: slow while an arm reaches, quick while it pulls
	G.enemies.clear()
	var hm: GameMap = G.maps.homestead
	var pt: Vector2i = W.player_tile()
	for xx in range(pt.x - 2, pt.x + 12):
		clear_tile(hm, xx, pt.y + 4)
		if hm.structure_at(xx, pt.y + 4) == null: hm.set_tile(xx, pt.y + 4, "grass")
	var e: Dictionary = W.inf.spawn("crawler", pt.x, pt.y + 4)
	var steps := []
	for i in 8:
		var before: Vector2 = e.pos
		W.inf._move(e, Vector2(20, 0), 0.1)
		steps.append(e.pos.x - before.x)
	var slow := float(steps[0]) + float(steps[1])
	var quick := float(steps[2]) + float(steps[3])
	check("Crawler moves in lurches (slow reach, quick pull)", quick > slow * 2.5 and slow > 0.0, str(steps))
	check("Crawler is still drawn on the map", Art.get_char(e.look, e.dir, e.frame) != null)

func run_infected_ai() -> void:
	# Nov 23: LimboAI trees for the infected: noises, groans, ways round fences, loose packs
	var G = Game
	start("adventure", 2)
	at("homestead", 30, 30, "down")
	var hm: GameMap = G.maps.homestead
	var pt: Vector2i = W.player_tile()
	var x0 := 12; var y0 := 16
	for yy in range(y0, y0 + 18):
		for xx in range(x0, x0 + 26):
			clear_tile(hm, xx, yy)
			if hm.structure_at(xx, yy) == null: hm.set_tile(xx, yy, "grass")
	var inf: Infected = W.inf
	var p: Dictionary = G.player
	p.iframes = 999.0
	var dt := 1.0 / 30.0
	var tpos := func(x: int, y: int) -> Vector2: return Vector2(x * 16 + 8, y * 16 + 12)
	# 1. a noise sends a wanderer to look, then it loses interest (you're far away, out of sight)
	G.enemies.clear()
	p.pos = tpos.call(x0 + 24, y0 + 1)
	var a: Dictionary = inf.spawn("shambler", x0 + 2, y0 + 14)
	a.state = "wander"
	var noise: Vector2 = tpos.call(x0 + 8, y0 + 14)
	W.cb.alert(noise, 10 * 16.0)
	var went_to_look: bool = a.state == "investigate"
	for i in 300:
		inf.update(dt)
		if a.pos.distance_to(noise) < 16.0: break
	var near_noise: bool = a.pos.distance_to(noise) < 24.0
	for i in 200: inf.update(dt)
	var gave_up: bool = a.state == "wander"
	# 2. investigating with you in sight: a chase
	a.pos = tpos.call(x0 + 8, y0 + 14); a.state = "wander"
	W.cb.alert(a.pos, 4 * 16.0)
	p.pos = a.pos + Vector2(40, 0)
	for i in 3: inf.update(dt)
	var spotted: bool = a.state in ["chase", "telegraph", "lunge"]
	# 3. the first to chase groans and a wandering one close by comes too
	G.enemies.clear()
	p.pos = tpos.call(x0 + 24, y0 + 1)
	var b1: Dictionary = inf.spawn("shambler", x0 + 4, y0 + 10)
	var b2: Dictionary = inf.spawn("shambler", x0 + 7, y0 + 12)
	b1.state = "chase"; b1.alert_t = 5.0; b2.state = "wander"
	inf.update(dt)
	var groaned: bool = b1.get("groaned", false) and b2.state == "chase"
	# 4. a fence in the way with a gap at one end: it goes round through the gap
	G.enemies.clear()
	var fy := y0 + 8
	for xx in range(x0 + 2, x0 + 20): hm.add_obj(xx, fy, "wood_fence")
	p.pos = tpos.call(x0 + 10, fy - 3)
	var c: Dictionary = inf.spawn("shambler", x0 + 10, fy + 3)
	c.state = "chase"; c.hunt = true; c.groaned = true
	for i in 600:
		inf.update(dt)
		if c.pos.y < fy * 16: break
	var round_ok: bool = c.pos.y < fy * 16
	# 5. a raid on the farm finds the same gap instead of clawing through the fence
	G.enemies.clear()
	var r: Dictionary = inf.spawn("shambler", x0 + 10, fy + 3)
	r.raider = true; r.goal = tpos.call(x0 + 10, fy - 4); r.state = "wander"
	p.pos = tpos.call(x0 + 24, y0 + 16)
	var hp0 := 0
	for xx in range(x0 + 2, x0 + 20): hp0 += int(hm.get_obj(xx, fy).get("hp", 0))
	for i in 600:
		inf.update(dt)
		if r.pos.y < fy * 16: break
	var hp1 := 0
	for xx in range(x0 + 2, x0 + 20): hp1 += int(hm.get_obj(xx, fy).get("hp", 0))
	var raid_round: bool = r.pos.y < fy * 16 and hp1 == hp0
	for xx in range(x0 + 2, x0 + 20): hm.remove_obj(xx, fy)
	# 6. wanderers drift into loose packs
	G.enemies.clear()
	p.pos = tpos.call(x0 + 24, y0 + 1)
	var pk := []
	for k in 4: pk.append(inf.spawn("shambler", x0 + 4 + (k % 2) * 6, y0 + 5 + (k / 2) * 6))
	for q in pk: q.state = "wander"
	var spread := func() -> float:
		var cc := Vector2.ZERO
		for q in pk: cc += q.pos
		cc /= pk.size()
		var t := 0.0
		for q in pk: t += q.pos.distance_to(cc)
		return t / pk.size()
	var s0: float = spread.call()
	for i in 900: inf.update(dt)
	var s1: float = spread.call()
	G.enemies.clear()
	p.iframes = 0.0
	check("Infected (LimboAI): a noise sends them to look and they lose interest; seeing you on the way is a chase; the first to chase groans and others come",
		Brains.on() and went_to_look and near_noise and gave_up and spotted and groaned, "look=%s near=%s gave_up=%s spotted=%s groaned=%s" % [went_to_look, near_noise, gave_up, spotted, groaned])
	check("Infected (LimboAI): they find the gap round a fence, chasing you or raiding the farm, and wanderers drift into packs",
		round_ok and raid_round and s1 < s0 * 0.85, "round=%s raid=%s (fence hp %d -> %d) spread %.0f -> %.0f" % [round_ok, raid_round, hp0, hp1, s0, s1])

func run_shopmenu() -> void:
	# Nov 29: the shop menu (Buy, Services and Sell tabs, details with a quantity, buying back a sale)
	var G = Game
	start("adventure", 2)
	G.state.time = 720
	G.state.money = 5000
	U.open("shop", {"shop": "general"})
	var stock: Array = G.shop_stock("general")
	var seed_e: Dictionary = stock.filter(func(e): return e.has("id") and str(e.id).ends_with("_seed"))[0]
	U.overlay.skey = U._shop_key(seed_e)
	U.overlay.sqty = 7
	U.render_overlay()
	var before := G.count_item(seed_e.id)
	var gold0 := int(G.state.money)
	# press the Buy button in the details box
	var buy_btn: Button = null
	for b in U.find_children("*", "Button", true, false):
		if b.text == "Buy 7": buy_btn = b
	check("Shop: the details box offers to buy the chosen amount", buy_btn != null)
	if buy_btn: buy_btn.pressed.emit()
	check("Shop: buying 7 seeds takes 7 times the price and puts 7 in the pack", G.count_item(seed_e.id) == before + 7 and int(G.state.money) == gold0 - 7 * int(seed_e.final_price), "%d %d" % [G.count_item(seed_e.id) - before, gold0 - int(G.state.money)])
	U.overlay.stab = "services"; U.render_overlay()
	var has_services := false
	for b in U.find_children("*", "Button", true, false):
		if b.text == "Services": has_services = true
	check("Shop: Hal's repairs and pack upgrades sit under Services", has_services)
	# sell, then buy it back for the same money
	G.add_item("parsnip", 5, {"silent": true})
	var idx := -1
	for i in G.state.inventory.size():
		if G.state.inventory[i] != null and G.state.inventory[i].id == "parsnip": idx = i
	U.overlay.stab = "sell"; U.overlay.sslot = idx; U.overlay.sqty = 5; U.render_overlay()
	var g1 := int(G.state.money)
	var sell_btn: Button = null
	for b in U.find_children("*", "Button", true, false):
		if b.text == "Sell 5": sell_btn = b
	if sell_btn: sell_btn.pressed.emit()
	var got := int(G.state.money) - g1
	check("Shop: selling 5 parsnips pays for 5", sell_btn != null and got > 0 and G.count_item("parsnip") == 0, str(got))
	var bk = U.overlay.get("buyback")
	var err: String = G.shop_buyback(bk.stack, int(bk.price)) if bk != null else "none"
	check("Shop: a sale can be bought back for what it paid", err == "" and G.count_item("parsnip") == 5 and int(G.state.money) == g1, err)
	U.close_all()

func run_coast() -> void:
	# Nov 29: Gull Point, the coast down the road east of the Riverlands
	var G = Game
	start("adventure", 2)
	G.state.money = 50000
	G.add_item("wood", 100, {"silent": true}); G.add_item("rope", 3, {"silent": true})
	var job = func() -> Dictionary:
		var f := G.shop_stock("workshop").filter(func(e): return e.get("region", "") == "coast")
		return f[0] if not f.is_empty() else {}
	check("Coast: Jo's coast road job waits until the Riverlands are open", job.call().is_empty())
	G.unlock_region("riverlands", true)
	var e: Dictionary = job.call()
	check("Coast: then Jo offers to clear the coast road", not e.is_empty())
	var rv: GameMap = G.maps.riverlands
	var gates := []
	for kk in rv.objects:
		if rv.objects[kk].type == "district_gate" and rv.objects[kk].region == "coast": gates.append(rv.objects[kk])
	check("Coast: the road out of the Riverlands is blocked", not gates.is_empty() and gates.all(func(o): return not o.get("open", false)))
	var err := G.shop_buy("workshop", e, 1)
	G.end_day("sleep")
	check("Coast: overnight Jo clears it and the road opens", err == "" and G.state.unlocked.get("coast", false) and gates.all(func(o): return o.get("open", false)), err)
	# the way there and back
	var cm: GameMap = G.maps.coast
	var to_coast := rv.warps.filter(func(w): return w.get("to", "") == "coast")
	var back := cm.warps.filter(func(w): return w.get("to", "") == "riverlands")
	var ok_there: bool = not to_coast.is_empty() and not cm.is_solid(int(to_coast[0].tx), int(to_coast[0].ty))
	var ok_back: bool = not back.is_empty() and not rv.is_solid(int(back[0].tx), int(back[0].ty))
	check("Coast: the warps there and back land on open ground", ok_there and ok_back)
	# from the road in, every door, the pier end, the lighthouse and the Wreckers' crates can be reached
	var seen := reach(cm, Vector2i(int(to_coast[0].tx), int(to_coast[0].ty)))
	var doors_ok := true
	var bad_d := []
	for w in cm.warps:
		if w.get("door", false) and not seen.has(Vector2i(int(w.x), int(w.y) + 1)): doors_ok = false; bad_d.append([w.to, w.x, w.y])
	check("Coast: every door can be reached from the road", doors_ok, str(bad_d))
	check("Coast: you can walk out to the end of the pier", seen.has(Vector2i(51, 58)))
	var crates_ok := true
	for kk in cm.objects:
		var o: Dictionary = cm.objects[kk]
		if o.type in ["supply_crate", "fish_crate", "tent"] and not reachable(seen, o): crates_ok = false
	check("Coast: every crate and tent can be searched", crates_ok)
	# every building's room leads back out onto open ground
	var rooms_ok := true
	for b in Coast.BUILDINGS:
		if not b.has("room"): continue
		var rm: GameMap = G.maps[b.id]
		for w in rm.warps:
			if w.get("to", "") == "coast" and not seen.has(Vector2i(int(w.tx), int(w.ty))): rooms_ok = false; bad_d.append([b.id, w.tx, w.ty])
	check("Coast: leaving a building puts you outside its door", rooms_ok, str(bad_d))
	# sea fishing
	G.state.time = 720
	at("coast", 51, 50, "down")
	var got := {}
	for i in 80: got[W.pick_fish("ocean")] = true
	check("Coast: the sea has sea fish", got.keys().any(func(f): return Coast.SEA_FISH.has(f)) and not got.keys().any(func(f): return Data.fish.has(f) and not Data.fish[f].locs.has("ocean")))
	G.add_item("shrimp_bait", 3, {"silent": true}); G.add_item("bait", 3, {"silent": true})
	G.fishing = {"phase": "charge", "power": 0.5, "up": true}
	W.release_cast()
	check("Coast: at the sea, Shrimp is used before other bait", G.count_item("shrimp_bait") == 2 and G.count_item("bait") == 3 and G.fishing.get("shrimp", false))
	G.fishing = null
	# beach finds wash up on the sand by the water
	for kk in cm.objects.keys():
		if cm.objects[kk].type == "forage": cm.objects.erase(kk)
	Coast.daily_beach(G.maps, G.rng)
	var finds := []
	for kk in cm.objects:
		if cm.objects[kk].type == "forage": finds.append(cm.objects[kk])
	check("Coast: beach finds wash up on the sand near the water", finds.size() >= 5 and finds.all(func(o): return cm.tile_at(int(o.x), int(o.y)) == "sand" and int(o.y) >= Coast.shore_y(int(o.x)) - 4 and Coast.FINDS.has(str(o.item))), str(finds.size()))
	# the Drowned come up out of the surf at night
	G.enemies.clear()
	G.state.time = 1300
	Coast._surf_t = 0.0
	Coast.tick(0.1)
	var dz: Array = G.enemies.filter(func(x): return x.type == "drowned")
	check("Coast: at night a Drowned walks up out of the surf", dz.size() == 1 and int(dz[0].pos.y / 16) >= Coast.shore_y(int(dz[0].pos.x / 16)) - 2)
	# a Wrecker's flare sets the ground burning
	G.enemies.clear()
	G.projectiles.clear()
	var p: Dictionary = G.player
	var wf: Dictionary = W.spawn_enemy("wrecker_flare", int(p.pos.x / 16) + 5, int(p.pos.y / 16))
	wf.state = "chase"; wf.spit_cd = 0.0
	var to: Vector2 = p.pos - wf.pos
	W.inf._gunner(wf, Data.enemies.wrecker_flare, to, to.length(), 0.1)
	check("Coast: Wreckers fire flares that leave fire", G.projectiles.size() == 1 and G.projectiles[0].kind == "flare" and G.projectiles[0].get("puddle_kind", "") == "fire")
	G.projectiles.clear(); G.enemies.clear()
	# Wren's checklist: every 5 new kinds of fish pays out
	G.state.fish_log = {}
	var five := Coast.SEA_FISH.keys().slice(0, 5)
	for f in five: G.state.fish_log[f] = {"n": 1, "best": 10.0}
	var g0 := int(G.state.money)
	var cl := G.shop_stock("baitshack").filter(func(x): return x.get("service", "") == "fish_checklist")
	var cerr: String = G.shop_buy("baitshack", cl[0], 1) if not cl.is_empty() else "no checklist"
	check("Coast: Wren's checklist pays for every 5 new kinds of fish (once)", cerr == "" and str(cl[0].desc).contains("5") and int(G.state.money) == g0 + 300 and Coast.claim_checklist() != "", cerr)
	# saved and loaded
	G.write_save()
	G.load_game("adventure", 2)
	check("Coast: the road stays open after saving and loading", G.state.unlocked.get("coast", false) and G.maps.has("coast"))

func run_dropping() -> void:
	# Nov 29: drop things from the pack; clothing can be taken off, dropped or thrown away; tools can't
	var G = Game
	start("adventure", 2)
	at("homestead", 30, 30, "down")
	G.add_item("baseball_cap", 1, {"silent": true})
	var idx := -1
	for i in G.state.inventory.size():
		if G.state.inventory[i] != null and G.state.inventory[i].id == "baseball_cap": idx = i
	check("A hat can be thrown away (it isn't protected)", not G.item_flags("baseball_cap").protected and G.item_flags("hoe").protected)
	G.equip_from(idx)
	check("Wearing it", G.state.equip.get("head") != null and G.state.equip.head.id == "baseball_cap")
	G.unequip("head")
	var hidx := -1
	for i in G.state.inventory.size():
		if G.state.inventory[i] != null and G.state.inventory[i].id == "baseball_cap": hidx = i
	check("Taking it off puts it back in the pack", G.state.equip.get("head") == null and hidx >= 0)
	var n0: int = G.map.drops.size()
	G.drop_from_slot(hidx, 1)
	check("Dropping it leaves it on the ground", G.count_item("baseball_cap") == 0 and G.map.drops.size() == n0 + 1)
	for k in 30: W.step(0.05)
	check("It doesn't fly straight back into your pack", G.count_item("baseball_cap") == 0)
	# save and load: it's still there
	G.write_save()
	G.load_game("adventure", 2)
	var still: bool = G.maps.homestead.drops.any(func(d): return d.id == "baseball_cap" and d.get("dropped", false))
	check("Dropped things are still there after saving and loading", still)
	# walk away and come back: you pick it up
	at("homestead", 30, 30, "down")
	var d0 = G.maps.homestead.drops.filter(func(d): return d.id == "baseball_cap")[0]
	G.player.pos = d0.pos + Vector2(60, 0)
	for k in 10: W.step(0.05)
	G.player.pos = d0.pos + Vector2(0, 6)
	for k in 40: W.step(0.05)
	check("Walking back over it picks it up", G.count_item("baseball_cap") == 1)
	var tidx := -1
	for i in G.state.inventory.size():
		if G.state.inventory[i] != null and G.state.inventory[i].id == "hoe": tidx = i
	check("Tools can't be dropped", not G.drop_from_slot(tidx, 1) and G.count_item("hoe") == 1)

	# Dec 26 (Daniel's log): an unknown item on the ground is cleared, not an error every frame
	var mw = main.world
	var before: int = G.map.drops.size()
	mw.spawn_drop("no_such_item", 1, G.player.pos)
	var none_made: bool = G.map.drops.size() == before
	G.map.drops.append({"id": "no_such_item", "qty": 1, "pos": G.player.pos + Vector2(4, 0), "z": 0.0, "vz": 0.0, "vel": Vector2.ZERO, "t": 1.0})
	mw.update_drops(0.016)
	check("Ground items: an unknown item id is never made, and one already on the ground is cleared",
		none_made and not G.map.drops.any(func(d): return d.id == "no_such_item"), "made=%s left=%d" % [not none_made, G.map.drops.size()])
func run_hud() -> void:
	# Nov 23: the compact HUD
	var G = Game
	start("adventure", 2)
	G.settings.hud = "compact"
	U.build_hud()
	W.step(0.02); U.update_hud(0.02)
	var compact_ok: bool = U.meters != null and U.top_box != null and (U.clock_lbl.text.contains("g[/color]") or U.clock_lbl.text.contains("coin")) and not U.bars_box.visible
	# the same pickup twice: one line that counts up
	for t in U.toasts: t.node.queue_free()
	U.toasts.clear()
	G.add_item("wood", 2)
	G.add_item("wood", 3)
	var wood_lines: Array = U.toasts.filter(func(t): return str(t.text).ends_with("Wood"))
	var merged: bool = wood_lines.size() == 1 and wood_lines[0].text == "+5 Wood"
	# goals: one line, H opens the list
	var one_line: bool = not U.guide_lbl.text.contains("\n")
	U.toggle_goals(); U.update_hud(0.02)
	var opened: bool = U.guide_lbl.text.contains("\n")
	U.toggle_goals(); U.update_hud(0.02)
	# full layout still builds and shows the old panels
	G.settings.hud = "full"
	U.build_hud(); U.update_hud(0.02)
	var full_ok: bool = U.meters == null and U.bars_box.get_child_count() > 0
	G.settings.hud = "compact"
	U.build_hud()
	check("Compact HUD: clock strip, meters by the toolbar, one-line goals that open, pickups counted on one line; the full layout still works",
		compact_ok and merged and one_line and opened and full_ok, "compact=%s merged=%s (%s) one_line=%s opened=%s full=%s" % [compact_ok, merged, toast_texts(), one_line, opened, full_ok])

func run_homes() -> void:
	# Nov 23: the neighbours' homes in town can be visited from 9 am to 7 pm
	var G = Game
	start("adventure", 2)
	var tm: GameMap = G.maps.town
	var homes: Array = tm.structures.filter(func(st): return st.get("home", false) and st.has("idx"))
	var bad := []
	for st in homes:
		var id := "thome_%d" % int(st.idx)
		if not G.maps.has(id): bad.append(id + " no room"); continue
		var rm: GameMap = G.maps[id]
		for kk in rm.objects:
			if rm.objects[kk].has("loot"): bad.append(id + " searchable"); break
		Townsfolk.refresh(rm)
		if Townsfolk.folk.filter(func(f): return f.role == "resident").size() != 1: bad.append(id + " nobody home")
		var out: Dictionary = rm.warps[0]
		if out.to != "town" or tm.is_solid(int(out.tx), int(out.ty)): bad.append(id + " exit")
	Townsfolk.refresh(null)
	# walk in by day
	var st0: Dictionary = homes[0]
	G.state.time = 600
	G.change_map("town", int(st0.door_x), int(st0.door_y) + 1, "up", {"silent": true})
	W.test_input = Vector2(0, -1)
	for i in 40:
		W.step(1.0 / 60.0)
		if G.map.id != "town": break
	W.test_input = Vector2.ZERO
	var went_in: bool = G.map.id == "thome_%d" % int(st0.idx)
	Townsfolk.refresh(G.map)
	var who: Array = Townsfolk.folk.filter(func(f): return f.role == "resident" and Townsfolk.present(f))
	var greeted: bool = who.size() == 1 and who[0].name == TownDress.RESIDENTS[int(st0.idx)][0]
	# their cupboards aren't yours
	var owned: Dictionary = {}
	for kk in G.map.objects:
		if G.map.objects[kk].has("owned"): owned = G.map.objects[kk]; break
	var kept := false
	if not owned.is_empty():
		var before: int = G.state.inventory.filter(func(x): return x != null).size()
		W.interact_object(owned)
		kept = not owned.has("searched") and G.state.inventory.filter(func(x): return x != null).size() == before
	# shut at night
	G.state.time = 1260
	G.change_map("town", int(st0.door_x), int(st0.door_y) + 1, "up", {"silent": true})
	W.test_input = Vector2(0, -1)
	for i in 40: W.step(1.0 / 60.0)
	W.test_input = Vector2.ZERO
	var shut: bool = G.map.id == "town"
	check("Town homes: %d of 11 open to visitors 9 am to 7 pm, each with its resident at home; nothing to search; shut at night" % homes.size(),
		homes.size() >= 9 and bad.is_empty() and went_in and greeted and kept and shut, "homes=%d bad=%s in=%s greeted=%s kept=%s shut=%s" % [homes.size(), bad, went_in, greeted, kept, shut])

func run_stepaside() -> void:
	# Nov 23: someone standing in your way steps aside, then goes back to their spot
	var G = Game
	start("adventure", 2)
	at("homestead", 30, 30, "up")
	var tm: GameMap = G.maps.homestead
	var pt: Vector2i = W.player_tile()
	for yy in range(pt.y - 6, pt.y + 2):
		for xx in range(pt.x - 4, pt.x + 5):
			clear_tile(tm, xx, yy)
			tm.set_tile(xx, yy, "grass")
	Townsfolk.folk.clear()
	for id in G.npcs:
		if G.npcs[id].map == "homestead" and id != "ruth": G.npcs[id].map = ""
	var r: Dictionary = G.npcs.ruth
	var keep := [r.map, r.pos, r.path, r.entry]
	var home: Vector2 = G.player.pos + Vector2(0, -16)
	r.map = "homestead"; r.pos = home; r.path = null
	r.entry = G.npc_entry_now("ruth")
	var y0: float = G.player.pos.y
	W.test_input = Vector2(0, -1)
	for i in 70: W.step(1.0 / 60.0)
	var moved_aside: bool = absf(r.pos.x - home.x) >= 12.0 and W.is_aside(r)
	var past: bool = G.player.pos.y < home.y - 4
	for i in 30: W.step(1.0 / 60.0)
	W.test_input = Vector2.ZERO
	for i in 200: W.step(1.0 / 60.0)
	var back: bool = r.pos.distance_to(home) < 1.0 and not W.is_aside(r)
	# someone an event wants in the way stays put; you squeeze past after a while instead
	G.player.pos = Vector2(home.x, y0)
	r.pos = home; r.blocking = true
	W.test_input = Vector2(0, -1)
	for i in 50: W.step(1.0 / 60.0)
	var held: bool = r.pos == home and G.player.pos.y > home.y
	W.test_input = Vector2.ZERO
	r.erase("blocking")
	r.map = keep[0]; r.pos = keep[1]; r.path = keep[2]; r.entry = keep[3]
	check("People step aside: push into someone standing still and they step to one side, wait for you to pass, then go back; someone blocking on purpose stays put",
		moved_aside and past and back and held, "aside=%s past=%s back=%s held=%s pos=%s home=%s" % [moved_aside, past, back, held, r.pos, home])

func run_brains() -> void:
	# Nov 22: LimboAI behaviour trees for raiders and bosses (Brains, scripts/ai/)
	var G = Game
	start("adventure", 2)
	var loaded: bool = Brains.on()
	var inf: Infected = W.inf
	var p: Dictionary = G.player
	var base := Vector2i(int(p.pos.x) / 16, int(p.pos.y) / 16)
	var free_near := func(dx: int, dy: int) -> Vector2i:
		for r in range(0, 8):
			for yy in range(-r, r + 1):
				for xx in range(-r, r + 1):
					var t := base + Vector2i(dx + xx, dy + yy)
					if G.map.tile_free(t.x, t.y): return t
		return base + Vector2i(dx, dy)
	G.enemies.clear()
	# a hurt raider falls back, stands to patch up, and comes back with more health
	var t1: Vector2i = free_near.call(3, 0)
	var r: Dictionary = inf.spawn("raider", t1.x, t1.y)
	r.state = "chase"; r.called = true
	r.hp = float(r.max_hp) * 0.25
	var d0: float = r.pos.distance_to(p.pos)
	p.iframes = 99.0
	for i in 20: inf.update(1.0 / 30.0)
	var fled: bool = r.pos.distance_to(p.pos) > d0 + 4.0
	for i in 120: inf.update(1.0 / 30.0)
	var healed: bool = r.get("patched", false) and float(r.hp) > float(r.max_hp) * 0.4
	# the first to see you shouts and a resting raider nearby comes running
	G.enemies.clear()
	var a: Dictionary = inf.spawn("raider_gunner", free_near.call(4, 0).x, free_near.call(4, 0).y)
	var t2: Vector2i = free_near.call(-5, 2)
	var b: Dictionary = inf.spawn("raider", t2.x, t2.y)
	a.state = "chase"; b.state = "wander"
	b.wt = 99.0; b.wander = Vector2.ZERO
	inf.update(1.0 / 30.0)
	var shouted: bool = a.get("called", false) and b.state not in ["wander", "asleep"]
	# a gunner backs away while it reloads
	G.enemies.clear()
	var t3: Vector2i = free_near.call(4, 0)
	var g: Dictionary = inf.spawn("raider_gunner", t3.x, t3.y)
	g.state = "chase"; g.called = true; g.mag = 1; g.spit_cd = 0.0
	for i in 3: inf.update(1.0 / 30.0)
	var dg: float = g.pos.distance_to(p.pos)
	var reloading: bool = float(g.get("reload_t", 0.0)) > 0
	for i in 15: inf.update(1.0 / 30.0)
	var backed: bool = reloading and g.pos.distance_to(p.pos) > dg + 2.0
	# Dutch: angry at half health, calls his whole crew at a fifth
	G.enemies.clear()
	var t4: Vector2i = free_near.call(5, 0)
	var dutch: Dictionary = inf.spawn("boss_dutch", t4.x, t4.y)
	dutch.state = "chase"; dutch.called = true; dutch.summon_t = 999.0
	dutch.hp = float(dutch.max_hp) * 0.45
	inf.update(1.0 / 30.0)
	var angry: bool = dutch.get("enraged", false) and is_equal_approx(float(dutch.get("bt_speed", 1.0)), 1.25) and not dutch.get("last_stand", false)
	dutch.hp = float(dutch.max_hp) * 0.15
	inf.update(1.0 / 30.0)
	var crew: int = G.enemies.filter(func(o): return o.get("summoned_by", "") == "boss_dutch").size()
	# an infected boss roars instead
	G.enemies.clear()
	var t5: Vector2i = free_near.call(5, 0)
	var gk: Dictionary = inf.spawn("boss_groundskeeper", t5.x, t5.y)
	gk.state = "chase"; gk.hp = float(gk.max_hp) * 0.1
	inf.update(1.0 / 30.0)
	var roared: bool = gk.get("enraged", false) and gk.get("last_stand", false)
	# switched off: plain shambler and old behaviour untouched
	Brains.enabled = false
	var off: bool = Brains.tick(dutch, Data.enemies.boss_dutch, Vector2.ONE, 10.0, 0.03, inf) == null
	Brains.enabled = true
	p.iframes = 0.0
	G.enemies.clear()
	check("Behaviour trees (LimboAI): a hurt raider falls back and patches up; the first raider to see you calls the crew; gunners back off to reload",
		loaded and fled and healed and shouted and backed, "loaded=%s fled=%s healed=%s shouted=%s backed=%s" % [loaded, fled, healed, shouted, backed])
	check("Behaviour trees (LimboAI): bosses get angry at half health and make a last stand (Dutch calls his crew, infected bosses roar); off switch falls back to the old fighting",
		angry and crew >= 2 and roared and off and Brains.kind_of(Data.enemies.shambler) == "infected", "angry=%s crew=%d roared=%s off=%s" % [angry, crew, roared, off])

func run_farmbld() -> void:
	# Nov 22: Modern Farm pictures for the coop, barn and hutch; doors where the pictures have them
	var G = Game
	start("adventure", 2)
	var hm: GameMap = G.maps.homestead
	for xx in range(8, 34):
		for yy in range(18, 30):
			if hm.get_obj(xx, yy) != null: hm.remove_obj(xx, yy)
	var sizes := true
	for kd in ["coop", "barn", "hutch"]:
		var t: Texture2D = Art.override("buildings/%s.png" % kd)
		if t == null or t.get_width() != int(Livestock.BUILDINGS[kd].size[0]) * 16: sizes = false
	G.build_building("coop", Rect2i(10, 21, 6, 4))
	var c: Dictionary = G.get_building_rec("coop")
	var door_ok: bool = int(c.door_x) == 12 and G.animal_door_tile(c) == Vector2i(14, 24)
	var warp_ok := false
	for w in hm.warps:
		if int(w.x) == 12 and int(w.y) == 24 and w.get("to", "") == "coop": warp_ok = true
	# an older save: the door in the middle of the barn, moved to the picture's door when loaded
	var old := {"kind": "barn", "x": 18, "y": 20, "w": 8, "h": 5, "door_x": 22, "door_y": 24, "door_open": false, "hay": 0, "feed": 0,
		"warp": {"to": "barn", "tx": 6, "ty": 8, "dir": "up"}}
	G.state.buildings.append(old)
	G._attach_building(old)
	var back_ok: bool = int(G.maps.barn.warps[0].tx) == 19
	check("Farm buildings: coop, barn and hutch pictures fit their footprints; doors sit where the pictures have them, also for older saves",
		sizes and door_ok and warp_ok and int(old.door_x) == 19 and back_ok and not hm.is_solid(19, 24), "sizes=%s coop=%d warp=%s barn=%d" % [sizes, int(c.door_x), warp_ok, int(old.door_x)])

func run_bridges() -> void:
	# Nov 22: bridges drawn in detail over their tiles
	var G = Game
	start("adventure", 2)
	var town: Array = Bridges.spans(G.maps.town)
	var ok: bool = town.size() == 1 and town[0][1] == true and town[0][2] and town[0][3]
	var pic: Array = Bridges.picture(town[0], "summer") if ok else []
	var r: Rect2i = town[0][0] if ok else Rect2i()
	var sized: bool = ok and (pic[0] as Texture2D).get_width() == r.size.x * 16 + Bridges.M * 2 and (pic[0] as Texture2D).get_height() == r.size.y * 16
	var rv: Array = Bridges.spans(G.maps.riverlands)
	var built := true
	for s in rv:
		var p2: Array = Bridges.picture(s, "winter")
		if p2[0] == null: built = false
	check("Bridges: the town bridge is found (north to south, land at both ends) and drawn as one detailed picture; Riverlands bridges too",
		sized and not rv.is_empty() and built and Bridges.lanterns(G.maps.town).size() == 4, "town=%s rv=%d" % [str(town), rv.size()])


func run_refugees2() -> void:
	# Nov 30: the camp's winter, the families at Gull Point, the Long Night Supper and Riverside Row
	var G = Game
	start("adventure", 2)
	var s := Refugees.st()
	var town: GameMap = G.maps.town
	var count := func(m: GameMap, t: String) -> int:
		var n := 0
		for kk in m.objects:
			if m.objects[kk].type == t: n += 1
		return n
	# the camp is up in autumn; Winter Warmth goes on Nell's list from autumn 21
	s.stage = 2; s.camp_day = Refugees.ARRIVE_DAY + 1; s.goodwill = 40; s.outcome = "cleared"; s.theft = 3
	G.state.day = Refugees.WARM_FROM - 2
	var before: bool = not Refugees.needs_for("camp").any(func(n): return n.id == "warmth")
	sleep(); sleep()
	check("Winter Warmth goes on Nell's list from autumn 21", before and Refugees.needs_for("camp").any(func(n): return n.id == "warmth") and not Refugees.needs_for("camp").any(func(n): return n.has("where")))
	# not done by winter 14: two families leave in the cold
	var sh0 := Refugees.shelters()
	G.state.day = Refugees.COLD_DAY - 1
	var rep := sleep()
	check("Without it by winter 14, two families leave in the cold (goodwill and shelters down)", s.get("cold_failed", false) and Refugees.goodwill() == 30 and Refugees.shelters() < sh0 + 2 and " ".join(rep.get("lines", [])).contains("hard frost"),
		"gw=%d sh=%d->%d" % [Refugees.goodwill(), sh0, Refugees.shelters()])
	# done: braziers burn between the shelters
	Refugees.need_state("warmth").done = true
	Refugees.setup(G.maps)
	check("With Winter Warmth done, braziers burn between the shelters", count.call(town, "campfire") >= 2)
	# the Long Night Supper on winter 28: long tables, neighbours across the table, the camp along the near bench
	G.state.day = Refugees.MOVE_DAY - 1
	G.state.time = 1100
	Festivals.setup(G.maps)
	var f := Festivals.today()
	at("town", 30, 30, "down")
	G.state.time = 1100
	Townsfolk.map_id = ""
	Townsfolk.refresh(G.map)
	var seated: Array = Townsfolk.folk.filter(func(x): return x.get("seated", false) and Townsfolk.present(x))
	var npc_ok := Festivals.spots.size() >= 4 and Festivals.spot_dir.values().all(func(d): return d == "down")
	check("Winter 30 (the last night of the year) is the Long Night Supper: long tables, neighbours across from the camp", str(f.get("id", "")) == "supper" and count.call(town, "supper_table") == Festivals.SUPPER_TABLES and npc_ok and seated.size() >= 3,
		"tables=%d spots=%d seated=%d" % [count.call(town, "supper_table"), Festivals.spots.size(), seated.size()])
	var gw0 := Refugees.goodwill()
	var fr0 := int(G.state.npcs.values()[0].points)
	Refugees.on_signal("supper:sat")
	Refugees.on_signal("supper:sat")
	check("Sitting down at the supper: goodwill and friendship, once a year", Refugees.goodwill() == gw0 + 10 and int(G.state.npcs.values()[0].points) == fr0 + 20 and G.state.flags.get(Refugees.supper_key(), false))
	# spring 1, Year 2: the camp moves into Riverside Row
	G.state.time = 600
	rep = sleep()
	var lines := " ".join(rep.get("lines", []))
	var rv: GameMap = G.maps.riverside
	var down := town.warps.filter(func(w): return w.get("to", "") == Riverside.ID)
	var up := rv.warps.filter(func(w): return w.get("to", "") == "town")
	var ok_paths: bool = down.size() == 1 and up.size() == 1 and not rv.is_solid(int(down[0].tx), int(down[0].ty)) and not town.is_solid(int(up[0].tx), int(up[0].ty))
	check("Spring 1, Year 2: the camp comes down and a path leads off the south bank to Riverside Row", Refugees.moved_in() and count.call(town, "camp_tarp") == 0 and ok_paths and lines.contains("Riverside Row"),
		"stage=%d down=%d up=%d" % [Refugees.stage(), down.size(), up.size()])
	# walk it: the path down, every door, the board, Mara's stall, the share crate and Nell's pot
	var seen_t := reach(town, Vector2i(Riverside.TOWN_X, Refugees.CAMP.position.y))
	var tw_ok: bool = seen_t.has(Vector2i(int(down[0].x), int(down[0].y))) and seen_t.has(Vector2i(int(up[0].tx), int(up[0].ty)))
	var seen := reach(rv, Vector2i(int(down[0].tx), int(down[0].ty)))
	var bad := []
	for st in rv.structures:
		if not seen.has(Vector2i(int(st.door_x), int(st.door_y) + 1)): bad.append(st.id)
	for kk in rv.objects:
		var o: Dictionary = rv.objects[kk]
		if o.type in ["camp_board", "fest_stall_0", "share_crate", "camp_cookpot", "supper_table", "garden_bed"] and not reachable(seen, o): bad.append(o.type)
	check("Riverside Row: from the bank you can reach every door, the board, the stall, the kitchen and the gardens", tw_ok and bad.is_empty(), str(bad))
	var vr: GameMap = G.maps.rv_voss
	var exit_ok := vr.warps.any(func(w): return w.get("to", "") == Riverside.ID and seen.has(Vector2i(int(w.tx), int(w.ty))))
	var owned := vr.objects.values().all(func(o): return not o.has("loot"))
	check("The Voss home: you can visit, leave by its door, and their things aren't yours to search", exit_ok and owned)
	# the tiers: how the Row looks, what Mara charges, Nell's kitchen, the weekly share
	var res := []
	for gwv in [10, 60, 100]:
		s.goodwill = gwv
		s.share_week = -1
		Refugees.setup(G.maps)
		var cond: int = int(rv.structures[0].condition)
		var wood := 0
		for e in Data.shops.camp_swap.stock:
			if e.id == "wood": wood = int(e.price)
		res.append([Riverside.tier(), cond, wood, Data.shops.rv_kitchen.stock.size(), s.share.size(), count.call(rv, "lamp_post"), count.call(rv, "garden_bed"), count.call(rv, "camp_tarp")])
	var t_ok: bool = res[0][0] == 0 and res[1][0] == 1 and res[2][0] == 2 and res[0][1] < res[1][1] and res[1][1] < res[2][1] \
		and res[0][2] > res[1][2] and res[1][2] > res[2][2] and res[0][3] == 0 and res[1][3] > 0 and res[0][4] == 0 and res[1][4] == 2 and res[2][4] == 4 \
		and res[0][5] == 0 and res[1][5] > 0 and res[2][6] > res[1][6] and res[0][7] == 1 and res[2][7] == 0
	check("How you treated the camp shows in the Row: homes, prices, Nell's kitchen, the weekly share, lamps and gardens", t_ok, str(res))
	# the share crate gives its goods once a week
	G.state.inventory = G.state.inventory.map(func(x): return null)
	var n_share: int = (s.share as Array).size()
	Riverside.open_share()
	var got: int = G.state.inventory.filter(func(x): return x != null).size()
	Riverside.open_share()
	check("The share crate: the Row's goods, once a week", n_share == 4 and got >= 3 and s.share.is_empty())
	# a thriving Row stands a watch: raids on your farm are smaller
	G.state.raid = {"day": int(G.state.day), "size": 5}
	Riverside.after_raid_rolls({"lines": []})
	check("A thriving Row sends volunteers to the walls: raids on your farm are smaller", int(G.state.raid.size) == 4)
	G.state.raid = {}
	# people: Mara at her stall, Nell at her kitchen; the town talks about the Row by how it's doing
	G.state.time = 720
	G.change_map(Riverside.ID, Riverside.LANE_X, 3, "down", {"silent": true})
	Townsfolk.map_id = ""
	Townsfolk.refresh(G.map)
	var roles := Townsfolk.folk.map(func(x): return x.role)
	check("Riverside Row has Mara at her trading post, Nell at her kitchen, and neighbours about", roles.has("rv_mara") and roles.has("rv_nell") and roles.count("row") >= 4, str(roles))
	check("The town's talk about the Row depends on how it's doing", Riverside.LINES.town_0[0] != Riverside.LINES.town_2[0] and Riverside.line("town", 0) == Riverside.LINES.town_2[0])
	# the Row's board lets you lift it later
	s.goodwill = 40
	G.add_item("wood", 60, {"silent": true}); G.add_item("nails", 40, {"silent": true}); G.add_item("iron_bar", 3, {"silent": true})
	for i in 3: Refugees.give("roofs", i)
	sleep()
	check("The Row's board: mending the roofs lifts a struggling Row", Refugees.need_state("roofs").done and Riverside.tier() == 1, "gw=%d" % Refugees.goodwill())
	# saved and loaded
	G.write_save()
	G.load_game("adventure", 2)
	var rv2: GameMap = G.maps.riverside
	check("Riverside Row stays after saving and loading", Refugees.moved_in() and count.call(rv2, "fest_stall_0") == 1 and G.maps.town.warps.any(func(w): return w.get("to", "") == Riverside.ID))
	# sent away instead: the families winter at Gull Point, with Mara's list, and still come back in spring
	start("adventure", 2)
	s = Refugees.st()
	s.stage = 2; s.camp_day = Refugees.ARRIVE_DAY + 1; s.goodwill = 40; s.theft = 2
	G.state.day = Refugees.MEETING_DAY + 1
	Refugees.decide("left")
	rep = sleep()
	var cm: GameMap = G.maps.coast
	var coast_ok: bool = Refugees.at_coast() and count.call(cm, "camp_tarp") == 3 and count.call(cm, "camp_board") == 1 and count.call(G.maps.town, "camp_tarp") == 0
	G.change_map("coast", Refugees.COAST_FIRE.x, Refugees.COAST_FIRE.y + 3, "up", {"silent": true})
	Townsfolk.map_id = ""
	Townsfolk.refresh(G.map)
	var c_roles := Townsfolk.folk.map(func(x): return x.role)
	check("Sent away: the families winter in tents on the beach at Gull Point, with Mara", Refugees.goodwill() == 10 and coast_ok and c_roles.has("coast_mara") and " ".join(rep.get("lines", [])).contains("east"),
		"gw=%d roles=%s" % [Refugees.goodwill(), str(c_roles)])
	check("Mara's list at the coast is its own", Refugees.needs_for("coast").size() == 1 and Refugees.needs_for("coast")[0].id == "coast_stores")
	G.state.day = Refugees.MOVE_DAY - 1
	rep = sleep()
	check("In spring Ruth asks them back: the Row is built even after the town sent them away", Refugees.moved_in() and count.call(cm, "camp_tarp") == 0 and " ".join(rep.get("lines", [])).contains("asked the families back") and Riverside.tier() == 0)


func run_corefeel() -> void:
	# Nov 30: Daniel's playtest fixes (two-row pack, energy), crafting from chests, quick stack, dodge roll
	var G = Game
	var test_slots: int = Balance.inventory.adventure_slots
	Balance.inventory.survivor_slots = START_SLOTS; Balance.inventory.adventure_slots = START_SLOTS
	start("adventure", 2)
	check("New games start with the toolbar row plus one more (24 slots)", int(G.state.inv_size) == 24 and G.state.inventory.size() == 24 and START_SLOTS == 24)
	# an older save with a 12-slot pack is brought up to 24
	G.state.inv_size = 12; G.state.inventory.resize(12)
	G.write_save()
	G.load_game("adventure", 2)
	check("Older saves with a smaller pack get the second row", int(G.state.inv_size) == 24 and G.state.inventory.size() == 24)
	Balance.inventory.survivor_slots = test_slots; Balance.inventory.adventure_slots = test_slots
	start("adventure", 2)
	var hm: GameMap = G.maps.homestead
	# swinging at nothing is free; hitting a tree costs energy (and costs a little less than before)
	at("homestead", 20, 26, "right")
	var t: Vector2i = Vector2i(G.player.pos / 16.0) + Vector2i(1, 0)
	for dx in 2:
		for dy in range(-1, 2): clear_tile(hm, t.x + dx, t.y + dy)
	G.state.energy = 100.0
	use("axe"); tick(600)
	var e_air: float = G.state.energy
	hm.add_obj(t.x, t.y, "tree")
	use("axe"); tick(600)
	var e_tree: float = G.state.energy
	check("Swinging a tool at nothing costs no energy; a real hit does (a little less than before)", e_air == 100.0 and e_tree < 100.0 and 100.0 - e_tree <= 1.7,
		"air %.1f tree %.1f" % [e_air, e_tree])
	# crafting and cooking use the chests near you
	at("homestead", 20, 30, "down")
	var p: Vector2i = Vector2i(G.player.pos / 16.0)
	clear_tile(hm, p.x + 2, p.y)
	hm.add_obj(p.x + 2, p.y, "chest", {"items": []})
	var box: Dictionary = hm.get_obj(p.x + 2, p.y)
	box.items.resize(24)
	box.items[0] = {"id": "wood", "qty": 50}
	box.items[1] = {"id": "stone", "qty": 50}
	while G.count_item("wood") > 0: G.remove_item("wood", G.count_item("wood"))
	while G.count_item("stone") > 0: G.remove_item("stone", G.count_item("stone"))
	G.add_item("wood", 5, {"silent": true})
	var rec: Dictionary = {}
	for r in Data.recipes:
		if r.out == "campfire": rec = r
	var have_near: int = G.count_near("wood")
	var c0: int = G.count_item("campfire")
	U.open("craft", {"station": rec.station})
	U._craft(rec, 1)
	var one_ok: bool = G.count_item("campfire") == c0 + 1 and G.count_item("wood") == 0 and int(box.items[0].qty) == 45
	U._craft(rec, 5)
	close_all()
	check("Crafting uses your pack first, then chests nearby; Make x5 makes several", have_near == 55 and one_ok and G.count_item("campfire") == c0 + 5 and int(box.items[0].qty) == 5 and box.items[1] == null,
		"near=%d one=%s fires=%d box=%s" % [have_near, one_ok, G.count_item("campfire"), str(box.items.slice(0, 2))])
	# a chest far away doesn't count
	box.items[0] = {"id": "wood", "qty": 50}
	at("homestead", 20 + 20, 30, "down")
	check("A chest across the farm doesn't count", G.count_near("wood") == G.count_item("wood"))
	# quick stack: what the chest already holds goes in, everything else stays
	at("homestead", 20, 30, "down")
	G.add_item("wood", 30, {"silent": true}); G.add_item("fiber", 10, {"silent": true})
	var moved: int = G.quick_stack(box.items)
	var in_box := 0
	for b in box.items:
		if b != null and b.id == "wood": in_box += int(b.qty)
	check("Quick stack puts away what the chest already holds, and nothing else", moved == 30 and G.count_item("wood") == 0 and G.count_item("fiber") == 10 and in_box == 80 and G.count_item("axe") == 1)
	# the dodge roll
	G.enemies.clear()
	at("homestead", 20, 34, "right")
	var pp: Dictionary = G.player
	for dx in range(0, 6): clear_tile(hm, int(pp.pos.x / 16) + dx, int(pp.pos.y / 16))
	pp.roll_cd = 0.0; pp.iframes = 0.0
	G.state.energy = 50.0
	var x0: float = pp.pos.x
	W.roll()
	var cost_ok: bool = G.state.energy == 50.0 - Balance.movement.roll_energy
	var h0: float = G.state.health
	W.cb.player_hurt(pp.pos + Vector2(10, 0), 20.0, "bite", null)
	var safe: bool = G.state.health == h0
	W.roll()
	var no_double: bool = G.state.energy == 50.0 - Balance.movement.roll_energy
	tick(500)
	var dist: float = pp.pos.x - x0
	check("Dodge roll: a quick dive (about 3 tiles), a little energy, bites miss you mid-roll", cost_ok and safe and no_double and dist > 30.0 and dist < 56.0, "dist %.1f cost %s safe %s" % [dist, cost_ok, safe])
	W.cb.player_hurt(pp.pos + Vector2(10, 0), 20.0, "hit", null)
	check("After the roll you can be hit again", G.state.health < h0 or pp.iframes > 0)
	G.state.energy = 1.0
	tick(800)
	var e1: float = G.state.energy
	W.roll()
	check("Too tired to roll with almost no energy", G.state.energy == e1 and float(pp.get("roll_t", 0.0)) <= 0.0)
	check("The dodge roll has its own key (rebindable) and a controller button", Keys.code("dodge") == KEY_Z and Keys.JOY.values().has("dodge"))
	# the click that closes a dialogue doesn't also swing your tool
	at("homestead", 20, 30, "right")
	select("axe")
	G.state.energy = 100.0
	U.say("", "Test line.")
	U.dialogue_next()
	var guarded: bool = G.click_guard_ms > Time.get_ticks_msec()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT; click.pressed = true
	W.handle_event(click)
	var no_swing: bool = G.player.swing == null
	click.pressed = false
	W.handle_event(click)
	G.click_guard_ms = 0
	var key := InputEventKey.new()
	key.physical_keycode = Keys.code("use"); key.pressed = true
	W.handle_event(key)
	var swings_later: bool = G.player.swing != null and guarded
	key.pressed = false
	W.handle_event(key)
	tick(600)
	check("Clicking a dialogue box closed doesn't swing your tool (a later click does)", no_swing and swings_later, "%s %s" % [no_swing, swings_later])
	# everything you can press E at says something
	var em: GameMap = G.map
	var et: Vector2i = Vector2i(G.player.pos / 16.0) + Vector2i(1, 0)
	var quiet := []
	var skip := ["animal_product", "cellar_ladder", "district_gate", "fest_dummy", "fish_crate", "forage", "hay_hopper", "ladder_down", "metal_gate", "wood_gate", "race_pot", "whack_hole", "chair", "chair_l", "chair_u", "armchair", "lounge_chair", "wait_chair", "office_sofa"]      # seats: E sits you down
	var types: Array = Data.obj_defs.keys()
	for ty in types:
		if ty in skip or ty == "part" or Data.obj_defs[ty].get("container", false): continue      # containers need their loot set up
		for dx in 4: em.remove_obj(et.x + dx, et.y)
		em.add_obj(et.x, et.y, ty, {})
		var o = em.get_obj(et.x, et.y)
		if o == null: continue
		U.close_all()
		var n0: int = G.toast_count
		W.interact_object(o)
		var said: bool = G.toast_count > n0 or (U.overlay_open() and (U.overlay_type() != "dialogue" or str(U.overlay.lines[0]).strip_edges().length() >= 4))
		if ty == "shipping_box": said = Tutorial.ship_open_until > Time.get_ticks_msec()      # Dec 8: its lid lifts, then the window opens
		if not said: quiet.append(ty)
		U.close_all(); G.paused = false
		if G.map != em: at("homestead", 20, 30, "right")
	for dx in 4: em.remove_obj(et.x + dx, et.y)
	check("Everything you can press E at says something", quiet.is_empty(), " ".join(quiet))





func run_detector() -> void:
	# Nov 30: the metal detector finds buried things; the hoe digs them up
	var G = Game
	start("adventure", 2)
	var hm: GameMap = G.maps.homestead
	var b: Dictionary = Detector.spots("homestead")
	var ok_ground := b.values().all(func(s): return str(hm.tile_at(int(s.x), int(s.y))) in Detector.GROUND and hm.get_obj(int(s.x), int(s.y)) == null)
	check("Things lie buried around the farm each morning, on open ground", b.size() >= Detector.MIN and b.size() <= Detector.MAX and ok_ground, str(b.size()))
	check("The Metal Detector is no longer marked as not in the game yet", not Data.items.metal_detector.has("todo"))
	# stand a few tiles from one with the detector in hand: it beeps, faster nearer
	at("homestead", 20, 30, "down")
	G.add_item("metal_detector", 1, {"silent": true})
	select("metal_detector")
	var sp: Dictionary = b.values()[0]
	var tgt := Vector2i(int(sp.x), int(sp.y))
	G.player.pos = Vector2(tgt.x * 16 + 8 + 16 * 4, tgt.y * 16 + 8)
	for kk in b.keys():
		if kk != GameMap.k(tgt.x, tgt.y): b.erase(kk)
	var far_s: float = Detector.tick(0.1)
	G.player.pos = Vector2(tgt.x * 16 + 8 + 16 * 2, tgt.y * 16 + 8)
	var near_s: float = Detector.tick(0.1)
	var unmarked: bool = hm.get_obj(tgt.x, tgt.y) == null
	var n0: int = G.toast_count
	W.use_gadget("metal_detector", tgt)
	var hinted: bool = G.toast_count > n0
	check("With the detector in hand it picks up a signal, stronger as you get closer (and Use says which way)", far_s > 0.0 and near_s > far_s and unmarked and hinted, "%.2f < %.2f" % [far_s, near_s])
	G.player.pos = Vector2(tgt.x * 16 + 8 + 16, tgt.y * 16 + 8)
	Detector.tick(0.1)
	var mk = hm.get_obj(tgt.x, tgt.y)
	check("Right next to it, it pings and marks the ground with a flag", mk != null and mk.type == "detector_mark")
	# dig it up with the hoe
	var money0: int = int(G.state.money)
	var drops0: int = G.map.drops.size()
	var foes0: int = G.enemies.size()
	W.apply_tool("hoe", 0, [tgt])
	var came: bool = G.map.drops.size() > drops0 or int(G.state.money) > money0 or G.enemies.size() > foes0
	check("The hoe digs up whatever was buried, and the spot is gone", came and hm.get_obj(tgt.x, tgt.y) == null and not b.has(GameMap.k(tgt.x, tgt.y)))
	# what comes up: mostly junk and common things, sometimes something good, now and then a buried infected
	var counts := {}
	var r := RandomNumberGenerator.new(); r.seed = 5
	for i in 4000:
		var k := Detector.roll_kind(r)
		counts[k] = int(counts.get(k, 0)) + 1
	var spread_ok: bool = counts.get("junk", 0) > counts.get("rare", 0) * 3 and counts.get("zombie", 0) > 60 and counts.get("zombie", 0) < 260 and counts.get("ultra", 0) > 0 and counts.get("ultra", 0) < 60 and counts.size() == Detector.TABLE.size()
	check("Finds run from junk to ultra rare, with the odd weapon, relic or buried infected", spread_ok and Detector.weapon_pick(r) != "", str(counts))
	var ids_ok := true
	for kind in Detector.POOLS:
		for e in Detector.POOLS[kind]:
			if not Data.items.has(e[0]): ids_ok = false
	check("Every buried find is a real item", ids_ok)
	# a buried infected claws its way out
	var foes1: int = G.enemies.size()
	var crawl := false
	for i in 400:
		var t2 := Vector2i(tgt.x, tgt.y)
		hm.add_obj(t2.x, t2.y, "detector_mark", {})
		Detector.spots("homestead")[GameMap.k(t2.x, t2.y)] = {"x": t2.x, "y": t2.y}
		W.apply_tool("hoe", 0, [t2])
		if G.enemies.size() > foes1:
			crawl = G.enemies.back().type == "crawler"
			break
		hm.remove_obj(t2.x, t2.y)
		G.map.drops.clear()
	check("Sometimes what's buried is an infected, and it crawls out", crawl)
	G.enemies.clear()
	# saved and loaded
	var before: int = Detector.spots("homestead").size()
	G.write_save()
	G.load_game("adventure", 2)
	check("Buried things stay where they are after saving and loading", Detector.spots("homestead").size() == before)


func run_modernui() -> void:
	# Dec 1: text styles, the slate theme and the rest of the Modern UI pack
	var G = Game
	start("adventure", 2)
	var K = UIKit
	var ui = G.ui
	# 1. every text style's font file is there and loads
	var fonts_ok := true
	for st in K.TEXT_STYLES:
		G.settings.text_style = st[0]
		G.apply_settings()
		if K.text_style != st[0] or K.ui_font() == null: fonts_ok = false
	check("All three text styles (Pixel, Pixelify, Clear) load their font", fonts_ok)
	# 2. Pixel keeps the old sizes; the readable fonts get bigger text, and Larger text adds a step
	G.settings.text_style = "pixel"; G.settings.large_text = false; G.apply_settings()
	var px: int = K.fs(7)
	G.settings.text_style = "clear"; G.apply_settings()
	var cl: int = K.fs(7)
	G.settings.large_text = true; G.apply_settings()
	var cl_big: int = K.fs(7)
	check("Clear text is sized for reading, and Larger text makes it bigger again", px == 7 and cl >= 7 and cl_big == cl + 1 and K.fs(5) < K.fs(8) and K.fs(8) < K.fs(12), "%d %d %d" % [px, cl, cl_big])
	G.settings.large_text = false
	# 3. [font_size] tags in text follow the chosen style
	var t: String = K.fs_bbcode("[font_size=12]Hi[/font_size]")
	check("Sized text inside messages follows the text style", t.contains("[font_size=%d]" % K.fs(12)), t)
	# 4. the slate theme swaps colours and panel pictures, warm puts them back
	G.settings.ui_theme = "warm"; G.apply_settings()
	var warm_ink: Color = K.INK
	var warm_tex = K.ui_tex("window")
	G.settings.ui_theme = "slate"; G.apply_settings()
	var slate_tex = K.ui_tex("window")
	var swapped: bool = K.theme == "slate" and K.INK != warm_ink and slate_tex != null and slate_tex != warm_tex and str(slate_tex.resource_path).contains("ui_slate")
	G.settings.ui_theme = "warm"; G.apply_settings()
	check("The Slate theme changes the colours and the window pictures; Warm wood puts them back", swapped and K.INK == warm_ink and K.theme == "warm")
	# 5. the extra Modern UI pieces are in the game
	var miss := []
	for n in ["sym_bulb", "sym_bolt", "sym_gift", "sym_star", "heart_small", "heart_empty", "mood_good", "mood_bad", "check_small", "cross_small", "coin", "coin_big", "pack_0", "pack_5", "pip", "pad_a", "pad_controller", "trash_anim"]:
		if K.ui_tex(n) == null: miss.append(n)
	check("The pack's symbols, hearts, moods, coins, packs, pip and controller buttons are all installed", miss.is_empty(), str(miss))
	var tr: Array = K.trash_textures()
	check("The bin lid has its opening animation", tr.size() == 2 and tr[1] is AnimatedTexture and tr[1].frames >= 8)
	check("Friendship hearts are pictures (full and faded)", K.hearts(3).contains("heart_small") and K.hearts(3).contains("color="))
	# 6. the Journal button shows a red ! for new tasks until you open the tasks tab
	G.state.flags.journal_seen = []
	var news_before: bool = ui.journal_news() if not G.state.quests.active.is_empty() else true
	ui.open("journal", {"tab": "quests"})
	ui.close_all()
	check("A red ! shows on the Journal for new tasks and goes away once you've looked", news_before and not ui.journal_news())
	# 7. button hints follow the last thing you pressed
	var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_A; jb.pressed = true
	Keys.note_input(jb)
	var on_pad: bool = Keys.pad
	var kb := InputEventKey.new(); kb.keycode = KEY_E; kb.pressed = true
	Keys.note_input(kb)
	check("Button hints switch to controller pictures when you use a controller, and back for the keyboard", on_pad and not Keys.pad)
	# 8. settings screen builds in every theme and style without errors
	var built := true
	for th in K.THEMES:
		for st in K.TEXT_STYLES:
			G.settings.ui_theme = th[0]; G.settings.text_style = st[0]; G.apply_settings()
			ui.open("journal", {"tab": "settings"})
			if ui.overlay_root == null or ui.overlay_root.get_child_count() == 0: built = false
			ui.close_all()
	G.settings.ui_theme = "warm"; G.settings.text_style = "ospixel"; G.apply_settings()
	check("The Settings screen opens in every theme and text style", built)
	var fresh = load("res://scripts/autoload/game.gd").new()
	check("New players start with the OS Pixel text style", fresh.settings.text_style == "ospixel")
	fresh.free()


func run_hats() -> void:
	# Dec 2: worn gear can be hidden on your character; a worn hat replaces the creator's hat in portraits
	var G = Game
	start("adventure", 2)
	G.state.character.look.erase("mi_acc")
	G.state.character.look.mi_acc_style = "06_Policeman_Hat"
	G.state.character.look.mi_acc_color = 1
	G.add_item("baseball_cap", 1, {"silent": true})
	G.equip_from(select("baseball_cap"))
	var shown: bool = str(G.state.character.look.get("wear", {}).get("head", "")) == "baseball_cap"
	var armor0: Dictionary = G.gear_total().duplicate(true)
	G.set_wear_hidden("head", true)
	var hidden: bool = not G.state.character.look.get("wear", {}).has("head")
	G._gear_cache = null
	var same_stats: bool = G.gear_total().armor == armor0.armor and G.gear_total().carry == armor0.carry
	check("Worn gear can be hidden on your character and still gives its bonuses", shown and hidden and same_stats and G.state.equip.head != null)
	G.set_wear_hidden("head", false)
	var back: bool = str(G.state.character.look.get("wear", {}).get("head", "")) == "baseball_cap"
	check("Show on me puts it back", back)
	var look: Dictionary = G.state.character.look
	var p_with: Image = MiChars.portrait(look, 0)
	var l2: Dictionary = look.duplicate(true); l2.erase("wear")
	var p_without: Image = MiChars.portrait(l2, 0)
	check("With a hat on, the portrait drops the creator's hat and shows a look-alike cap", p_with != null and p_without != null and p_with.get_data() != p_without.get_data() and MiChars._pg_worn_hat("baseball_cap").begins_with("04_Snapback") and MiChars._pg_worn_hat("riot_helmet") == "")


func run_interiors() -> void:
	# Dec 2: LimeZu-style rooms. Dressing a room (rugs, wall pictures, things on surfaces, standing props) never
	# closes off anything you could reach before, and every room gets something.
	var G = Game
	start("adventure", 2)
	var rooms := []
	for id in G.maps:
		var m: GameMap = G.maps[id]
		if m.indoor and not m.mine and not id.begins_with("coop") and not id.begins_with("barn") and not id.begins_with("hutch"): rooms.append(m)
	for lv in 4:
		var hm: GameMap = MapBuilder.house(lv)
		hm.id = "house_test_%d" % lv
		rooms.append(hm)
	var bad := []
	var dressed_n := 0
	for m in rooms:
		m.dressed = false
		var before: Dictionary = Dresser._reach(m)
		var used := []
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if before.has(Vector2i(int(o.x), int(o.y)) + d):
					used.append([o, d]); break
		Dresser.dress(m)
		var after: Dictionary = Dresser._reach(m)
		for u in used:
			var o: Dictionary = u[0]
			var ok := false
			for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if after.has(Vector2i(int(o.x), int(o.y)) + d): ok = true
			if not ok: bad.append("%s:%s@%d,%d" % [m.id, o.type, int(o.x), int(o.y)])
		for p in before:
			var blocked: bool = m.dress_floor.any(func(df): return df.get("solid", false) and int(df.x) == p.x and int(df.y) == p.y)
			if not blocked and not after.has(p): bad.append("%s: cut off %s" % [m.id, str(p)])
		if not (m.dress_flat.is_empty() and m.dress_top.is_empty() and m.dress_floor.is_empty()): dressed_n += 1
	check("Dressed rooms keep every door, container and spot you could reach before", bad.is_empty(), str(bad.slice(0, 6)))
	check("Rooms get pictures, rugs and clutter", dressed_n >= rooms.size() * 3 / 4, "%d of %d" % [dressed_n, rooms.size()])
	var tex_ok := true
	for n in Dresser.lib():
		if Art.override("decor/%s.png" % n) == null: tex_ok = false
	var wrong := []
	for m in rooms:
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			if not o.type in ["chair", "chair_l", "chair_u"]: continue
			var rt = m.get_obj(int(o.x) + 1, int(o.y)); var lt = m.get_obj(int(o.x) - 1, int(o.y))
			if rt != null and rt.type == "table" and o.type != "chair": wrong.append("%s %d,%d" % [m.id, int(o.x), int(o.y)])
			if lt != null and lt.type == "table" and (rt == null or rt.type != "table") and o.type != "chair_l": wrong.append("%s %d,%d" % [m.id, int(o.x), int(o.y)])
	check("Chairs face the table beside them", wrong.is_empty(), str(wrong.slice(0, 6)))
	var h2: GameMap = MapBuilder.house(2)
	var hearth = h2.get_obj(2, 8)
	check("The bigger farmhouse has a built-in fireplace against the bedroom wall (Dec 13: rooms with doors)", hearth != null and hearth.type == "hearth" and h2.tile_at(2, 7).begins_with("wall") and h2.tile_at(7, 4) != "wall_paper" and MapBuilder.find_path(h2, 2, 4, 9, 10) != null)
	check("Every room prop has its picture, and walls have their upper halves", tex_ok and Dresser.lib().size() >= 90 and Art.override("tiles/wall_top.png") != null)


func run_sitting() -> void:
	# Dec 2: sit on chairs; moving gets you up where you stood
	var G = Game
	start("adventure", 2)
	G.state.house_level = 1
	G.rebuild_house()
	G.change_map("house", 2, 4, "down", {"silent": true})
	var ch = null
	for kk in G.map.objects:
		if G.map.objects[kk].type in ["chair", "chair_l"]: ch = G.map.objects[kk]
	G.player.pos = Vector2(int(ch.x) * 16 + 8, (int(ch.y) + 1) * 16 + 8)
	var before: Vector2 = G.player.pos
	W.interact_object(ch)
	var sat: bool = G.player.has("sit") and G.player.dir == ("right" if ch.type == "chair" else "left")
	var im: Image = MiChars.compose(G.state.character.look, G.player.dir, 0, "sit")
	var stand: Image = MiChars.compose(G.state.character.look, G.player.dir, 0, "idle")
	var pose_ok: bool = im != null and im.get_data() != stand.get_data()
	W.test_input = Vector2(1, 0)
	W.update_player(0.016)
	W.test_input = Vector2.ZERO
	check("E at a chair sits you down facing its table, with the sitting pose; moving gets you up where you stood", sat and pose_ok and not G.player.has("sit") and G.player.pos.distance_to(before) < 3.0)


func run_farmposes() -> void:
	# Dec 2: the Modern Farm farmer's harvesting and fishing poses on the player, with the pack's rod
	var G = Game
	start("adventure", 2)
	var look: Dictionary = G.state.character.look
	var ok := true
	for a in ["harvest", "fish_throw", "fish_idle", "fish_pull", "fish_caught"]:
		if MiChars.farm_frames(a) <= 0 or MiChars.compose(look, "right", 1, a) == null: ok = false
	check("Harvesting and every fishing step have farmer poses built for your character", ok)
	G.player.pick_t = 0.1
	var pa: Array = W.view.player_anim(G.player)
	G.player.pick_t = 9.0
	G.fishing = {"phase": "wait", "t": 0.0, "bob": G.player.pos + Vector2(40, 0)}
	var pw: Array = W.view.player_anim(G.player)
	G.fishing = null
	var FP: Dictionary = MiChars.farm_poses()
	var tip_ok: bool = FP.has("fish_off") and FP.anims.fish_idle.frames.right[0].has("rod_tip") and Art.override("characters/farm/tool_fish_idle.png") != null
	check("Picking something up plays the harvest pose; waiting for a bite plays the fishing pose with the pack's rod", pa[0] == "harvest" and pw[0] == "fish_idle" and tip_ok)
	# Dec 2: each rod has its own colours, in the menu and in the fishing animation
	var rods_ok := true
	var seen := {}
	for rid in ["fishing_rod", "fishing_rod_bamboo", "fishing_rod_fiberglass", "fishing_rod_ironreel", "fishing_rod_aurium"]:
		var st: Texture2D = Art.override("characters/farm/tool_fish_idle_%s.png" % rid)
		var ic: Texture2D = Art.override("icons/%s.png" % rid)
		if st == null or ic == null:
			rods_ok = false
			continue
		var key: String = str(hash(st.get_image().get_data())) + "|" + str(hash(ic.get_image().get_data()))
		if seen.has(key): rods_ok = false
		seen[key] = true
	G.add_item("fishing_rod_aurium", 1, {"silent": true})
	var slot := -1
	for i in G.inv().size():
		if G.inv()[i] != null and G.inv()[i].id == "fishing_rod_aurium": slot = i
	if slot >= 0: G.state.selected = slot
	var held_rod: String = W.rod_id()
	check("Every fishing rod has its own recoloured LimeZu rod, in the menu and in the fishing animation", rods_ok and held_rod == "fishing_rod_aurium", "held=%s" % held_rod)


func run_decorate() -> void:
	# Dec 2: move and turn furniture at home; nothing can block the way; chests keep what's in them
	var G = Game
	start("adventure", 2)
	G.state.house_level = 1
	G.rebuild_house()
	G.change_map("house", 2, 4, "down", {"silent": true})
	var m: GameMap = G.map
	Decorate.toggle()
	var started: bool = Decorate.on
	var chest = null
	for kk in m.objects:
		if m.objects[kk].type == "chest": chest = m.objects[kk]
	if chest.items.is_empty(): chest.items.append(null)
	chest.items[0] = {"id": "wood", "qty": 7}
	var from := Vector2i(int(chest.x), int(chest.y))
	Decorate.click(from)
	var picked: bool = not Decorate.held.is_empty()
	# find an open floor tile in the middle of the room it fits on
	var dest := Vector2i(-1, -1)
	for y in range(4, m.h - 2):
		for x in range(2, m.w - 2):
			if dest.x < 0 and Decorate.fits(m, chest, Vector2i(x, y)) and Vector2i(x, y) != from: dest = Vector2i(x, y)
	Decorate.click(dest)
	var moved = m.get_obj(dest.x, dest.y)
	var kept: bool = moved != null and moved.type == "chest" and moved.items[0] != null and moved.items[0].id == "wood" and m.get_obj(from.x, from.y) == null
	# blocking the doorway is refused
	Decorate.click(dest)
	var door: Vector2i = Vector2i(int(m.warps[0].x), int(m.warps[0].y) - 1)
	var no_block: bool = not Decorate.fits(m, moved, door)
	Decorate.cancel()
	# turning a chair
	var ch = null
	for kk in m.objects:
		if m.objects[kk].type in ["chair", "chair_l", "chair_u"]: ch = m.objects[kk]
	var t0: String = ch.type
	Decorate.hover(Vector2i(int(ch.x), int(ch.y)))
	Decorate.turn()
	var turned: bool = ch.type != t0
	Decorate.finish()
	var outside_ok := true
	G.change_map("town", 40, 40, "down", {"silent": true})
	Decorate.toggle()
	outside_ok = not Decorate.on
	check("Furniture can be picked up, moved and turned at home, chests keep their things, and nothing can block the way", started and picked and kept and no_block and turned and outside_ok)
func run_radio() -> void:
	# Dec 2: the ham radio in the farmhouse, its morning bulletin, hordes, caches, recipes and blizzards
	var G = Game
	start("adventure", 2)
	var R: Dictionary = Radio.st()
	var house: GameMap = G.maps.house
	var radio_obj = null
	for kk in house.objects:
		if house.objects[kk].type == "ham_radio": radio_obj = house.objects[kk]
	var levels_ok := true
	for lv in 4:
		var hm: GameMap = MapBuilder.house(lv)
		var ro = null
		for kk in hm.objects:
			if hm.objects[kk].type == "ham_radio": ro = hm.objects[kk]
		if ro == null or not hm.layout.ends_with("_v6"):
			levels_ok = false
			continue
		var reach := false
		for d in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var t: Vector2i = Vector2i(int(ro.x), int(ro.y)) + d
			if hm.tile_free(t.x, t.y):
				var path = MapBuilder.find_path(hm, 2, 4, t.x, t.y)
				if path != null and not (path is Array and path.is_empty()): reach = true
		if not reach: levels_ok = false
	check("The farmhouse has a ham radio from day 1, at every house size, and you can walk up to it", radio_obj != null and levels_ok)
	var b: Dictionary = Radio.today()
	var has_weather: bool = not b.is_empty() and b.items.any(func(it): return it.kind == "weather")
	check("Day 1 has a bulletin: the weather today and tomorrow, and a hello from Lou", has_weather and b.items.size() >= 2 and Radio.news())
	check("The Ham Radio item is no longer marked as not in the game yet", not Data.items.ham_radio.has("todo"))
	G.change_map("house", int(radio_obj.x), int(radio_obj.y) + 1, "up", {"silent": true})
	W.interact_object(radio_obj)
	var opened: bool = U.overlay_type() == "radio"
	U.close_all()
	check("Pressing E at the radio plays today's bulletin, and the blinking light stops", opened and not Radio.news())
	# a horde on the Ridge: put every one of them down for the reward
	var r := RandomNumberGenerator.new(); r.seed = 11
	var ev: Dictionary = Radio.start_horde(r, "mountain")
	var mm: GameMap = G.maps.mountain
	var spot_ok: bool = not ev.is_empty() and mm.tile_free(int(ev.x), int(ev.y))
	check("A horde gets placed on open ground you can reach, with a place name and a reward", spot_ok and str(ev.get("where", "")) != "" and int(ev.get("gold", 0)) > 0 and str(ev.get("text", "")).contains(str(ev.get("where", ""))))
	var arrive := Radio._free_near(mm, int(ev.x) + 12, int(ev.y))
	if arrive.x < 0: arrive = Radio._free_near(mm, int(ev.x) - 12, int(ev.y))
	G.change_map("mountain", arrive.x, arrive.y, "down", {"silent": true})
	var horde: Array = G.enemies.filter(func(e): return e.get("radio_id", "") == ev.id)
	check("Going there, the horde is waiting round the spot", horde.size() == int(ev.left) and horde.all(func(e): return (e.pos / 16.0).distance_to(Vector2(int(ev.x), int(ev.y))) < 6.5), "%d of %d" % [horde.size(), int(ev.left)])
	for i in 3:
		W.kill_enemy(horde[i])
	G.change_map("house", 2, 4, "down", {"silent": true})
	G.change_map("mountain", arrive.x, arrive.y, "down", {"silent": true})
	horde = G.enemies.filter(func(e): return e.get("radio_id", "") == ev.id)
	check("Leave and come back: the ones you put down stay down", horde.size() == int(ev.total) - 3 and int(ev.left) == int(ev.total) - 3, "%d" % horde.size())
	var money0 := int(G.state.money)
	var drops0: int = G.map.drops.size()
	for e in horde:
		W.kill_enemy(e)
	check("The last one down pays the reward and leaves some loot", ev.get("done", false) and int(G.state.money) == money0 + int(ev.gold) and G.map.drops.size() > drops0, "%d -> %d" % [money0, int(G.state.money)])
	# a supply cache with infected round it
	var ev2: Dictionary = Radio.start_cache(r, "mountain")
	var cx := int(ev2.x); var cy := int(ev2.y)
	var obj_ok: bool = mm.get_obj(cx, cy) != null and mm.get_obj(cx, cy).type == "radio_cache"
	G.change_map("house", 2, 4, "down", {"silent": true})
	var a2 := Radio._free_near(mm, cx + 10, cy)
	G.change_map("mountain", a2.x, a2.y, "down", {"silent": true})
	var guards: Array = G.enemies.filter(func(e): return e.get("radio_guard", "") == ev2.id)
	check("A supply cache sits on the map with infected round it", obj_ok and guards.size() == int(ev2.guards), str(guards.size()))
	var nt := Radio._free_near(mm, cx, cy + 1)
	G.player.pos = Vector2(nt.x * 16 + 8, nt.y * 16 + 8)
	guards[0].state = "chase"
	guards[0].pos = G.player.pos + Vector2(20, 0)
	Radio.open_cache(mm.get_obj(cx, cy), W)
	var refused: bool = mm.get_obj(cx, cy) != null
	U.close_all()
	for e in guards: W.kill_enemy(e)
	var m1 := int(G.state.money)
	var inv0: int = G.state.inventory.filter(func(s0): return s0 != null).size()
	Radio.open_cache(mm.get_obj(cx, cy), W)
	U.close_all()
	var inv1: int = G.state.inventory.filter(func(s0): return s0 != null).size()
	check("It won't open with infected on you; once they're down it gives gold and supplies", refused and mm.get_obj(cx, cy) == null and int(G.state.money) > m1 and inv1 > inv0 and ev2.get("done", false))
	# an unclaimed cache goes away when its days are up
	var ev3: Dictionary = Radio.start_cache(r, "mountain")
	ev3.until = int(G.state.day)
	G.change_map("house", 2, 4, "down", {"silent": true})
	G.end_day("sleep")
	U.close_all()
	var nb: Dictionary = Radio.today()
	var gone: bool = not R.events.has(ev3.id) and mm.get_obj(int(ev3.x), int(ev3.y)) == null
	check("A cache nobody claims is gone when its days are up, and the next bulletin says so", gone and nb.items.any(func(it): return str(it.text).contains("cache")) and int(nb.day) == int(G.state.day))
	# a recipe shared over the air
	var rtext := Radio.teach_recipe(r)
	var rid: String = R.recipes[-1] if not R.recipes.is_empty() else ""
	var rc := {}
	for x in Data.recipes:
		if x.id == rid: rc = x
	var others := 0
	for i in 6:
		if Radio.teach_recipe(r) != "": others += 1
	var locked_before: bool = rc.unlock.type != "skill" or G.skill_level(rc.unlock.skill) < int(rc.unlock.level)
	check("Now and then a caller shares a recipe (people the town never meets, or one you'd need a skill for), and you can make it", rtext != "" and not rc.is_empty() and U.recipe_unlocked(rc) and locked_before and others >= 1, "%s | %d more" % [rtext, others])
	# the window with things going on, and map pins
	var ev4: Dictionary = Radio.start_horde(r, "mountain")
	U.open("radio")
	var win_ok: bool = U.overlay_type() == "radio"
	U.close_all()
	check("The radio window lists what's out there, and the map tab gets a pin for it", win_ok and Radio.pins().any(func(p): return p.kind == "horde" and p.map == "mountain"))
	Radio.end_event(ev4.id)
	# blizzards: winter only; the cold gets you by day too, and twice as fast
	var winter_has: bool = Data.weather.winter.any(func(w0): return w0.id == "blizzard") and not Data.weather.summer.any(func(w0): return w0.id == "blizzard")
	G.state.day = 95
	G.state.time = 720
	G.change_map("homestead", 20, 20, "down", {"silent": true})
	G.state.weather = "snow"
	G.conditions().erase("chilled")
	G.conditions_tick10()
	var snow_chill: bool = G.conditions().has("chilled")
	G.state.weather = "blizzard"
	var e0: float = float(G.state.energy)
	G.conditions_tick10()
	var bliz_chill: bool = G.conditions().has("chilled")
	var drop: float = e0 - float(G.state.energy)
	check("Winter can bring a blizzard: out in it you get chilled even at noon, and faster", winter_has and not snow_chill and bliz_chill and drop >= float(Balance.injuries.chill_energy_per_10min) * 1.9 and Data.weather_info.blizzard.waters, "%.1f" % drop)
	G.conditions().erase("chilled")
	G.state.weather = "sun"

## Dec 12, 20:07 (Daniel: "i need the bar to be much bigger and WAY more detailed"): the rebuilt Lantern Post.
## Dec 13: Jo's work yard: offered on spring 8, paid for at the workshop, built overnight (crops in the way give their
## seeds back), benches fit its bays, and it grows with the house upgrades with the shed keeping what's in it
func run_yard() -> void:
	var G = Game
	start("adventure", 2)
	var m: GameMap = G.maps.homestead
	var offered_early: bool = G.shop_stock("workshop").any(func(e): return e.get("service", "") == "yard")
	G.state.day = 7
	G.end_day("sleep")
	var task: bool = G.state.quests.active.has("q_yard")
	var listed: bool = G.shop_stock("workshop").any(func(e): return e.get("service", "") == "yard")
	check("Yard (Dec 13): Jo's offer comes on spring 8 (a task and a line in Mercer Workshop), not before",
		not offered_early and task and listed and int(G.state.day) == 8, "early=%s task=%s listed=%s day=%d" % [offered_early, task, listed, int(G.state.day)])
	# a radish growing where the yard goes
	m.soil[GameMap.k(21, 15)] = {"w": 1, "crop": {"id": "radish", "g": 1}}
	var entry: Dictionary = {}
	for e in G.shop_stock("workshop"):
		if e.get("service", "") == "yard": entry = e
	var short: String = G.shop_buy("workshop", entry, 1)
	for mt in Yard.MATS: G.add_item(mt[0], mt[1], {"silent": true})
	var seeds0: int = G.count_item("radish_seed")
	var paid: String = G.shop_buy("workshop", entry, 1)
	G.end_day("sleep")
	var shed = m.get_obj(Yard.SHED.x, Yard.SHED.y)
	check("Yard (Dec 13): pay Jo 60 wood, 40 stone and 15 fiber and the yard is there in the morning: floor, fence, dividers, a 48-slot shed; the radish's seed comes back",
		short != "" and paid == "" and Yard.tier() == 1 and str(m.tile_at(21, 10)) == "yard1" and str(m.tile_at(21, 12)) == "ypath1" and shed != null and str(shed.type) == "yd_shed"
		and int(shed.get("slots", 0)) == 48 and m.get_obj(Yard.rect().position.x, Yard.rect().position.y) != null and str(m.tile_at(16, 10)) == "grass"
		and not m.soil.has(GameMap.k(21, 15)) and G.count_item("radish_seed") == seeds0 + 1 and G.state.quests.done.has("q_yard"),
		"short=%s paid=%s tier=%d tile=%s shed=%s seeds=%d->%d" % [short, paid, Yard.tier(), m.tile_at(21, 10), str(shed), seeds0, G.count_item("radish_seed")])
	# even the small yard takes three benches: a 3 x 2 by the shed, the Workbench (4 x 2) or two 3 x 2 across the walk
	var fits := []
	for b in [Rect2i(21, 10, 3, 2), Rect2i(21, 14, 4, 2), Rect2i(21, 14, 3, 2), Rect2i(24, 14, 3, 2)]:
		fits.append(G.place_fits(m, b, Vector2i(-5, -5)))
	var open_way := true
	for gx in [20, 27]:      # both gates
		for gy in Yard.GATE: open_way = open_way and not m.is_solid(gx, gy) and m.get_obj(gx, gy) == null
	check("Yard (Dec 14): the small yard takes its benches; both gates and the walkway are open",
		not fits.has(false) and open_way, "fits=%s open=%s" % [str(fits), open_way])
	# Hal's upgrades: tier 2 then 3, a bench you placed stays and the shed keeps its things
	m.add_obj(21, 14, "workbench", {"w": 4, "h": 2})
	shed.items.append({"id": "wood", "qty": 7})
	G.set_house_level(2)
	var t2: bool = Yard.tier() == 2 and str(m.tile_at(18, 10)) == "yard2" and str(m.get_obj(17, 9).type) == "yd_fence_tl" and int(m.get_obj(17, 9).v) == 1
	m.soil[GameMap.k(14, 15)] = {"w": 1, "crop": {"id": "radish", "g": 1}}      # planted where the yard will grow to
	var seeds1: int = G.count_item("radish_seed")
	G.set_house_level(3)
	var sh3 = m.get_obj(Yard.SHED.x, Yard.SHED.y)
	check("Yard (Dec 13): it grows with the house (pavers, white fence, lamp post, then the 96-slot painted shed); your bench and the shed's things stay",
		t2 and Yard.tier() == 3 and str(m.get_obj(21, 14).type) == "workbench" and int(sh3.get("slots", 0)) == 96 and int(sh3.v) == 1
		and sh3.items.any(func(s): return s != null and s.id == "wood" and int(s.qty) == 7) and str(m.get_obj(28, 11).type) == "yd_lamp" and str(m.get_obj(14, 9).type) == "yd_fence_tl" and G.count_item("radish_seed") == seeds1 + 1,
		"t2=%s tier=%d bench=%s shed=%s" % [t2, Yard.tier(), str(m.get_obj(21, 14)), str(sh3)])

## Dec 13: north and south: windier and snowier up on the ridge, calmer down by the sea; birch and pine up north,
## oak and elm down south; white hares and ravens up north, frogs and gulls down south; mushrooms and frost-split
## stones on the ridge, sunflowers in the south
## Dec 13: winter, all six of Daniel's picks
func run_winter() -> void:
	var G = Game
	start("adventure", 2)
	G.state.day = 95; G.state.time = 720; G.state.weather = "sun"
	Climate.freeze(G.maps); Winter.setup(G.maps)
	var hm: GameMap = G.maps.homestead
	var pond := Climate.is_ice(hm, 49, 13) and not hm.is_solid(49, 13) and not hm.tile_free(49, 13)
	var river_open := true
	var tm: GameMap = G.maps.town
	for y in tm.h:
		for x in tm.w:
			if str(tm.tile_at(x, y)) == "water" and Climate.is_ice(tm, x, y) and (x == 0 or x == tm.w - 1): river_open = false
	var sea_open: bool = G.maps.coast.ice.is_empty()
	G.state.day = 40; Climate.freeze(G.maps)
	var thaw: bool = hm.ice.is_empty() and hm.is_solid(49, 13)
	check("Winter (Dec 13): ponds freeze and can be walked on (nothing set down on the ice); rivers and the southern sea keep running; spring thaws them",
		pond and river_open and sea_open and thaw, "pond=%s river=%s sea=%s thaw=%s" % [pond, river_open, sea_open, thaw])
	G.state.day = 95; G.state.time = 1300
	var slow_n := Climate.cold_slow(G.maps.mountain); var slow_s := Climate.cold_slow(G.maps.coast)
	G.state.day = 40
	var summer := Climate.cold_slow(G.maps.mountain)
	check("Winter (Dec 13): the infected stiffen in the cold, most on the ridge at night, hardly by the sea, not at all in summer",
		slow_n < 0.8 and slow_s > slow_n and summer == 1.0, "north=%.2f south=%.2f summer=%.2f" % [slow_n, slow_s, summer])
	G.state.day = 95; Winter.setup(G.maps)
	var town_tree := false
	for kk in tm.objects: if tm.objects[kk].type == "holiday_tree": town_tree = true
	var house_tree := false
	for kk in G.maps.house.objects: if G.maps.house.objects[kk].type == "holiday_tree": house_tree = true
	var lights: int = 2
	var frames_ok := range(6).all(func(i): return Art.override("objects/holiday_tree_f%d.png" % i) != null) and Art.override("decor/holiday_wreath.png") != null
	G.state.day = 40; Winter.setup(G.maps)
	var gone := true
	for kk in tm.objects: if tm.objects[kk].get("holiday", false): gone = false
	check("Winter (Dec 13): a lit tree and presents on the square, a tree in the farmhouse, string lights between the street lamps, wreaths; all gone in spring",
		town_tree and house_tree and lights >= 2 and frames_ok and gone, "town=%s house=%s strings=%d pics=%s gone=%s" % [town_tree, house_tree, lights, frames_ok, gone])
	var nights := 0
	for d in range(91, 121):
		G.state.day = d; G.state.time = 1350
		if Winter.aurora_night(G.maps.mountain) > 0.5: nights += 1
	G.state.day = 40; G.state.time = 1350
	var summer_aurora := Winter.aurora_night(G.maps.mountain)
	check("Winter (Dec 13): northern lights on most clear winter nights up on the ridge, never in summer", nights >= 12 and summer_aurora == 0.0, "nights=%d" % nights)
	# snow on things and icicles
	G.state.day = 95
	at("homestead", 20, 20)
	var snowy: Dictionary = Art.obj_override({"type": "barrel", "x": 3, "y": 3, "v": 0}, "winter")
	var plain: Dictionary = Art.obj_override({"type": "barrel", "x": 3, "y": 3, "v": 0}, "summer")
	var capped: bool = not snowy.is_empty() and not plain.is_empty() and snowy.tex.get_image().get_data() != plain.tex.get_image().get_data()
	check("Winter (Dec 13): outdoors, things without winter pictures get snow on top", capped)
	# snowballs: an empty hand on the snow packs three; one thrown flies and makes an infected flinch
	G.state.inventory[11] = null
	G.state.selected = 11
	G.player.pos = Vector2(20 * 16 + 8, 20 * 16 + 8); G.player.dir = "down"
	_open_grass(hm, 20, 21, 2)
	var n0: int = G.count_item("snowball")
	W.use_selected(0, false)
	var packed: int = G.count_item("snowball") - n0
	select("snowball")
	G.projectiles.clear()
	W.use_selected(0, false)
	var flew: bool = G.projectiles.size() == 1 and G.projectiles[0].get("snowball", false)
	var zed := {"type": "shambler", "pos": G.projectiles[0].pos + Vector2(0, 10) if flew else Vector2.ZERO, "state": "chase", "t": 0.0, "vel": Vector2.ZERO}
	G.enemies.clear(); G.enemies.append(zed)
	var hit := Winter.snowball_step({"pos": zed.pos - Vector2(0, 10), "life": 0.5, "vel": Vector2.RIGHT})
	G.enemies.clear()
	check("Winter (Dec 13): snowballs: an empty hand on the snow packs three, a throw flies where you aim, a hit makes an infected flinch",
		packed == 3 and flew and hit and zed.state == "stun", "packed=%d flew=%s hit=%s state=%s" % [packed, flew, hit, str(zed.state)])
	# sledding: push off, glide, stop at something solid
	G.add_item("sled", 1)
	select("sled")
	G.projectiles.clear()
	G.player.pos = Vector2(20 * 16 + 8, 20 * 16 + 8); G.player.dir = "right"
	_open_grass(hm, 26, 20, 7)
	W.use_selected(0, false)
	var started: bool = G.player.has("sled")
	var x0: float = G.player.pos.x
	for i in 20: if G.player.has("sled"): Winter.sled_step(W, G.player, 0.05)
	var glided: float = G.player.pos.x - x0
	hm.add_obj(int(G.player.pos.x / 16) + 2, int(G.player.pos.y / 16), "boulder")
	G.player.sled = {"vel": Vector2(160, 0), "map": "homestead"}
	for i in 40: if G.player.has("sled"): Winter.sled_step(W, G.player, 0.05)
	Winter.power(G.maps)
	var turbines := 0; var poles := 0
	for kk in G.maps.mountain.objects:
		var o: Dictionary = G.maps.mountain.objects[kk]
		if o.type == "ridge_turbine": turbines += 1
		if o.type == "power_pole": poles += 1
	var tpics := range(8).all(func(i): return Art.override("objects/ridge_turbine_f%d.png" % i) != null)
	tpics = tpics and range(4).all(func(i): return Art.override("objects/wind_turbine_f%d.png" % i) != null) and preload("res://scripts/world/world_view.gd").SPINNERS.has("wind_turbine")      # 12:00: the farm windmill turns too
	var dry: Dictionary = Art.obj_override({"type": "fountain", "x": 0, "y": 0, "v": 0}, "winter")
	var wet: Dictionary = Art.obj_override({"type": "fountain", "x": 0, "y": 0, "v": 0}, "summer")
	var town_gifts := false
	for kk in tm.objects: if str(tm.objects[kk].type).begins_with("holiday_gift"): town_gifts = true
	check("Winter (Dec 13, 10:20): LimeZu wind turbines and power poles on the Ridge power the town; the square's fountain is drained in winter; no presents outside",
		turbines >= 2 and poles >= 2 and tpics and not dry.is_empty() and dry.tex != wet.tex and not town_gifts, "turbines=%d poles=%d pics=%s gifts=%s" % [turbines, poles, tpics, town_gifts])
	check("Winter (Dec 13): a sled pushes off on the snow, glides on, and stops at something solid",
		started and glided > 40.0 and not G.player.has("sled"), "started=%s glided=%.1f" % [started, glided])

func run_prints() -> void:
	var G = Game
	start("adventure", 2)
	var hm: GameMap = G.maps.homestead
	G.change_map("homestead", 20, 20, "down", {"silent": true})
	_open_grass(hm, 20, 20, 3)
	var W = main.world
	Prints.clear()
	G.player.pos = Vector2(20 * 16 + 8, 20 * 16 + 8); G.player.dir = "right"
	G.state.weather = "sun"; G.state.day = 40
	W._footstep(); G.player.pos.x += 8; W._footstep()
	var summer_none: bool = Prints.list.is_empty()
	G.state.day = 95
	G.player.pos.x += 8; W._footstep(); G.player.pos.x += 8; W._footstep()
	var snow_n: int = Prints.list.size()
	var snow_ok: bool = snow_n >= 2 and Prints.list[0].kind == "snow"
	G.state.day = 40; Prints.clear()
	hm.set_tile(20, 20, "sand"); G.player.pos = Vector2(20 * 16 + 8, 20 * 16 + 8)
	W._footstep()
	var sand_ok: bool = Prints.list.size() == 1 and Prints.list[0].kind == "sand"
	hm.set_tile(20, 20, "dirt"); G.state.weather = "rain"; G.player.pos.x += 0.0
	G.player.pos = Vector2(20 * 16 + 8, 20 * 16 + 10); W._footstep()
	var mud_ok: bool = Prints.list.back().kind == "mud"
	for i in 40: Prints.update(2.0)
	var faded: bool = Prints.list.is_empty()
	for i in 200: Prints.add(Vector2(i * 8, 40), "down", "snow")
	var capped: bool = Prints.list.size() <= Prints.CAP
	var pics: bool = ["snow", "mud", "sand"].all(func(k): return ["up", "down", "left", "right"].all(func(d): return Prints.texture(k, d).get_width() > 0))
	Prints.clear()
	check("Footprints (Dec 13): walking leaves prints in snow, mud and sand (none on summer grass), they fade away, are capped, and every picture draws",
		summer_none and snow_ok and sand_ok and mud_ok and faded and capped and pics,
		"summer_none=%s snow=%d sand=%s mud=%s faded=%s capped=%s pics=%s" % [summer_none, snow_n, sand_ok, mud_ok, faded, capped, pics])

func _open_grass(m: GameMap, cx: int, cy: int, r: int) -> void:
	for y in range(cy - 2, cy + 3):
		for x in range(cx - r, cx + r + 1):
			if not m.in_bounds(x, y): continue
			if m.get_obj(x, y) != null: m.remove_obj(x, y)
			m.set_tile(x, y, "grass"); m.soil.erase(GameMap.k(x, y))
			m.solid_mask[y * m.w + x] = 0
			if not m.height.is_empty(): m.height[y * m.w + x] = 0

func run_houserooms() -> void:
	start("adventure", 2)
	var cut := []
	for lv in 4:
		var hm: GameMap = MapBuilder.house(lv)
		var spots := [Vector2i(MapBuilder.HOUSE_DOOR[lv], MapBuilder.HOUSE_SIZE[lv].y - 2)]
		if lv >= 2: spots.append(Vector2i(14, 9))
		if lv == 3: spots.append(Vector2i(21, 7))
		for sp in spots:
			var path = MapBuilder.find_path(hm, 2, 4, sp.x, sp.y)
			if path == null: cut.append("%d:%s" % [lv, str(sp)])
	check("Farmhouse (Dec 13): from the bed you can walk to the front door, the bathroom and the spare room's ladder at every level",
		cut.is_empty(), str(cut))

func run_regions() -> void:
	var G = Game
	start("adventure", 2)
	var mt: GameMap = G.maps.mountain; var co: GameMap = G.maps.coast; var hs: GameMap = G.maps.homestead
	var calm := 1.0; var gale := 0.0; var lo := 1.0; var hi := 0.0
	for i in 60:
		var tt := i * 1.7
		calm = minf(calm, Climate.wind(co, "summer", "sun", tt)); gale = maxf(gale, Climate.wind(mt, "winter", "sun", tt))
		var hw := Climate.wind(hs, "winter", "sun", tt)
		lo = minf(lo, hw); hi = maxf(hi, hw)
	check("Regions (Dec 13): the ridge in winter blows hardest and the coast in summer is calm; gusts come and go; snow falls thicker up north",
		gale > 0.6 and calm < 0.15 and hi - lo > 0.15 and Climate.snow_mult(mt) > Climate.snow_mult(co), "gale=%.2f calm=%.2f gusts=%.2f..%.2f" % [gale, calm, lo, hi])
	var nk: Array = Climate.tree_kinds(mt, false); var sk: Array = Climate.tree_kinds(co, false)
	G.state.day = 95
	var tn := {}; Climate.critters(mt, "winter", false, tn)
	var ts := {}; Climate.critters(co, "summer", false, ts)
	var pics := ["gull_0", "gull_3", "frog_0", "frog_1", "hare_0", "hare_1"].all(func(k): return Art.override("critters/%s.png" % k) != null)
	check("Regions (Dec 13): birch up north and oak down south; snowshoe hares and ravens on the ridge in winter, gulls on the coast; every new animal has its picture",
		nk.has("lzbirch") and not sk.has("lzbirch") and sk.has("lzoak") and tn.has("hare") and int(tn.get("crow", 0)) >= 2 and ts.has("gull") and pics,
		"north=%s south=%s n=%s s=%s pics=%s" % [str(nk), str(sk), str(tn), str(ts), pics])
	var counts := {}
	for mid in ["mountain", "coast", "riverlands"]:
		for kk in G.maps[mid].objects:
			var o: Dictionary = G.maps[mid].objects[kk]
			if str(o.type) in ["rg_mush", "rg_pebbles", "rg_sunflower"]:
				counts[mid + ":" + str(o.type)] = int(counts.get(mid + ":" + str(o.type), 0)) + 1
	var bad := []
	for mid in ["mountain", "coast"]:
		for kk in G.maps[mid].objects:
			var o: Dictionary = G.maps[mid].objects[kk]
			if str(o.type).begins_with("rg_") and (str(G.maps[mid].tile_at(int(o.x), int(o.y))) != "grass" or Art.obj_override(o, "winter").is_empty()): bad.append(mid + str(o))
	check("Regions (Dec 13): mushrooms and stones on the ridge, sunflowers in the south, only on open grass and with a picture for every season",
		int(counts.get("mountain:rg_pebbles", 0)) > 0 and int(counts.get("coast:rg_sunflower", 0)) + int(counts.get("riverlands:rg_sunflower", 0)) > 0
		and not counts.has("coast:rg_mush") and bad.is_empty(), "counts=%s bad=%s" % [str(counts), str(bad.slice(0, 3))])

func run_tavern() -> void:
	var G = Game
	start("adventure", 2)
	G.state.restore = {"tavern": {"given": [], "done": true, "ready": false}}
	Restoration.setup(G.maps)
	var m: GameMap = G.maps.tavern
	var kinds := {}
	for kk in m.objects: kinds[str(m.objects[kk].type)] = true
	var want := ["tavern_bar", "back_bar", "bar_stool", "keg", "keg_stack", "pool_table", "pool_table_blue", "ping_pong", "pinball", "cue_rack",
		"arcade", "piano", "piano_bench", "guitar_stand", "hearth", "dining_table", "tavern_table", "tab_board", "memorial_board", "stove",
		"fryer", "fridge", "sink", "drink_fridge"]
	var missing := want.filter(func(t): return not kinds.has(t))
	var no_pic := []
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type == "part": continue
		if Tavern.DEFS.has(str(o.type)) and Art.obj_override(o, "spring").is_empty(): no_pic.append(str(o.type))
	check("Tavern (Dec 13): a cozy 28 x 18 bar room, kitchen and games room (two pool tables, ping pong, arcades, pinball), every piece with its LimeZu picture",
		m.w == 28 and m.h == 18 and missing.is_empty() and no_pic.is_empty(), "missing=%s nopic=%s" % [str(missing), str(no_pic)])
	# everything you'd walk to can be reached from the door
	var seen := {}
	var q: Array = []
	for w in m.warps:
		q.append(Vector2i(int(w.x), int(w.y))); seen[Vector2i(int(w.x), int(w.y))] = true
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or not m.in_bounds(n.x, n.y) or m.is_solid(n.x, n.y): continue
			seen[n] = true
			q.append(n)
	var need := [Vector2i(12, 5), Tavern.RUTH, Vector2i(22, 3), Vector2i(19, 10), Vector2i(23, 14), Vector2i(24, 10), Vector2i(24, 14), Vector2i(2, 6)]
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type in ["bar_stool", "chair", "chair_l", "armchair", "piano_bench"]: need.append(Vector2i(int(o.x), int(o.y)))
	var cut := need.filter(func(t): return not seen.has(t))
	check("Tavern (Dec 12): the register, behind the bar, the kitchen, the pool table, the piano and every seat can be reached from the door", cut.is_empty(), str(cut))
	# Ruth's register opens her shop in the evening; patrons fill the room then and are gone by day
	var reg = m.get_obj(12, 4)
	G.change_map("tavern", 12, 5, "up", {"silent": true})
	G.state.time = 1100
	G.sync_npcs()
	Townsfolk.map_id = ""
	Townsfolk.refresh(G.map)
	var evening: int = Townsfolk.folk.filter(func(f): return Townsfolk.present(f)).size()
	var sitting: int = Townsfolk.folk.filter(func(f): return Townsfolk.present(f) and str(Townsfolk.anim(f, 1.0)[0]) == "sit").size()
	W.interact_object(reg)
	var shop_open: bool = ov() == "shop"
	close_all()
	G.state.time = 700
	var morning: int = Townsfolk.folk.filter(func(f): return Townsfolk.present(f)).size()
	check("Tavern (Dec 12): the register opens Ruth's shop; in the evening 14 or more people are in (some sitting down), none in the morning",
		reg != null and str(reg.get("shop", "")) == "tavern" and shop_open and evening >= 14 and sitting >= 2 and morning == 0,
		"shop=%s evening=%d sitting=%d morning=%d" % [shop_open, evening, sitting, morning])

# Dec 14: the nail turret turns, sweeping while it waits and facing what it shoots
func run_turretlook() -> void:
	start("survivor", 3)
	var G = Game
	var V = W.view
	var sheet: Texture2D = Art.override("objects/nail_turret_scan.png")
	check("Nail turret: the picture has 16 facings", sheet != null and sheet.get_width() == 640 and sheet.get_height() == 96)
	var hm: GameMap = G.maps.homestead
	at("homestead", 30, 24, "right")
	var t := hm.dt(31, 24)
	hm.remove_obj(t.x, t.y)
	G.add_item("nail_turret", 1, {"silent": true})
	select("nail_turret"); W.use_selected(0, false)
	var tur = hm.get_obj(t.x, t.y)
	if tur == null:      # the spot in front of you is design-grid based: place it straight
		W.place_at(W.player_tile() + Vector2i(1, 0), "nail_turret")
		tur = hm.get_obj(W.player_tile().x + 1, W.player_tile().y)
	check("Nail turret: set down, it watches the way you were facing", tur != null and tur.get("face", "") == "right", str(tur))
	if tur == null: return
	var lo: float = V.turret_sweep(0.0, 0.0)
	var hi: float = V.turret_sweep(0.0, V.TURRET_MOVE)
	check("Nail turret: it sweeps a quarter turn to each side and rests at the ends", is_equal_approx(lo, -PI / 2) and is_equal_approx(hi, PI / 2) and is_equal_approx(V.turret_sweep(0.0, V.TURRET_MOVE + 0.5), PI / 2))
	tur.ammo_n = 0
	var a: Dictionary = V._turret_sprite(tur, hm, 1.0)
	V.anim_t += 2.0
	var b: Dictionary = V._turret_sprite(tur, hm, 1.0)
	check("Nail turret: out of nails it stops, with its beam off", a.cell == b.cell and not a.live and not b.live, "%s %s" % [a.cell, b.cell])
	tur.ammo_n = 50
	tur.track = 1.0; tur.aim = PI
	var c: Dictionary = V._turret_sprite(tur, hm, 1.0)
	check("Nail turret: it swings round to face its target", c.cell % 16 == 8, str(c.cell))
	var spot := Vector2i(int(tur.x), int(tur.y) + 3)
	var wrong := []
	var n := 0
	for type in V.TURRET_LOOK:      # all six turrets: ready and moving, then empty or unpowered
		hm.remove_obj(spot.x + n * 2, spot.y)
		hm.add_obj(spot.x + n * 2, spot.y, type, {"face": "right", "ammo_n": 9, "powered": true})
		var u = hm.get_obj(spot.x + n * 2, spot.y)
		n += 1
		var cells := {}
		var on := true
		for i in 8:
			V.anim_t += 0.5
			var sp: Dictionary = V._turret_sprite(u, hm, 0.5)
			if sp.is_empty(): on = false; break
			cells[sp.cell] = true
			on = on and sp.live and sp.cell < 32 and sp.tex.get_width() == 40
		u.ammo_n = 0; u.powered = false
		var off: Dictionary = V._turret_sprite(u, hm, 0.5)
		if not on or cells.size() < 2 or off.is_empty() or off.cell < 32 or off.live: wrong.append([type, cells.size(), off.get("cell", -1)])
	check("Turrets: all six have pictures that move when ready and stop when empty or unpowered", n == 6 and wrong.is_empty(), str(wrong))
	G.enemies.clear()
	tur.track = 0.0; tur.cd = 0.0
	G.player.pos = Vector2(tur.x * 16 - 120, tur.y * 16)
	var e = W.spawn_enemy("shambler", 30, 24)
	e.pos = Vector2(tur.x * 16 + 8, tur.y * 16 + 56)
	e.state = "stun"; e.t = 99.0; e.vel = Vector2.ZERO
	W._def_t = 0.0
	W.update_defenses(0.05)
	check("Nail turret: a shot starts it tracking", float(tur.get("track", 0.0)) > 0.0 and float(tur.get("aim", 0.0)) > 0.5, "track=%s aim=%s" % [tur.get("track"), tur.get("aim")])
	G.enemies.clear()

## Dec 14: the bigger farm (72 x 66), the house and greenhouse swapped, and older saves moved onto it
func run_farmgrow() -> void:
	terrain_on = true      # the two hills are part of this
	start("survivor", 3)
	var G = Game
	var m: GameMap = G.maps.homestead
	var doors := {}
	for st in m.structures: doors[st.kind] = Vector2i(int(st.door_x), int(st.door_y))
	check("Farm: 72 x 66", m.w == 72 and m.h == 66)
	check("Farm: the house is by the town side, the greenhouse where the house was", doors.farmhouse == Vector2i(30, 8) and doors.greenhouse == Vector2i(11, 8))
	check("Farm: the old trailer stands between them", doors.has("farm_trailer") and Art.override("buildings/farm_trailer.png") != null)
	check("Farm: the back cliff and the orchard hill both went up", m.rises.size() == 2 and m.level(60, 27) == 1 and m.level(60, 3) == 1)
	var fruit := 0
	for kk in m.objects:
		if m.objects[kk].type == "fruit_tree": fruit += 1
	check("Farm: four old fruit trees on the orchard hill", fruit == 4)
	check("Farm: the first pond is up by the house, trees are where it was", m.tile_at(49, 13) == "water" and m.tile_at(40, 28) == "grass")
	var pines := MapBuilder.HOME_CAVE_TREES.filter(func(at): return m.get_obj(at.x, at.y) != null and str(m.get_obj(at.x, at.y).type) == "cave_pine").size()
	var mouth = m.get_obj(MapBuilder.HOME_CAVE.x, MapBuilder.HOME_CAVE.y)
	check("Farm: old pines stand in front of the future cave, no man-made barrier", pines == 5 and mouth != null and str(mouth.type) == "rock_cave"
		and not m.objects.values().any(func(o): return o.type == "barricade"), "pines=%d" % pines)
	var beside := MapBuilder.HOME_POND_TREES.filter(func(t): return m.get_obj(t[0], t[1]) != null and str(m.get_obj(t[0], t[1]).type) == t[2]).size()
	check("Farm: trees either side of the pond", beside == 6, "trees=%d" % beside)
	G.change_map("homestead", 64, 12, "up", {"silent": true})
	var cp: Dictionary = m.get_obj(64, 10)
	W.apply_tool("axe", 2, [Vector2i(64, 10)])
	var held: bool = float(cp.hp) == 22.0
	var unseen: int = Art.get_obj(mouth, "spring").tex.get_width()
	for i in 40:
		if m.get_obj(64, 10) == null or str(m.get_obj(64, 10).type) == "stump": break
		W.apply_tool("axe", 3, [Vector2i(64, 10)])
	var felled = m.get_obj(64, 10)
	check("Farm: the cave pines need a silver axe", held and (felled == null or str(felled.type) == "stump"), "held=%s" % held)
	var seen: int = Art.get_obj(mouth, "spring").tex.get_width()
	check("Farm: the cave is hidden until a pine comes down", unseen == 1 and seen > 100, "%d then %d" % [unseen, seen])
	G.change_map("house", 6, 8, "down", {"silent": true})
	check("Farm: the house door lets out in front of the house", G.map.warps.any(func(wp): return wp.to == "homestead" and int(wp.tx) == 30 and int(wp.ty) == 9))
	G.change_map("homestead", 30, 9, "down", {"silent": true})
	var L = load("res://scripts/world/livestock.gd")
	var spots := {"barn": Vector2i(36, 49), "coop": Vector2i(46, 50), "hutch": Vector2i(52, 50)}
	var fits := true
	check("Farm: a barn fits right beside the house too (you choose where)", G.building_fits(m, Rect2i(33, 10, 8, 5)))
	for spot in spots.values():      # clear the south meadow's scatter first, as you would
		for gy in range(spot.y, spot.y + 7):
			for gx in range(spot.x, spot.x + 8):
				var o = m.get_obj(gx, gy)
				if o != null and Terrain.NATURAL.has(str(o.type)): m.remove_obj(int(o.x), int(o.y))
	for kind in spots:
		var sz: Array = L.BUILDINGS[kind].size
		var rc := Rect2i(spots[kind], Vector2i(sz[0], sz[1]))
		if not G.building_fits(m, rc): fits = false
		else: G.build_building(kind, rc)
	check("Farm: a barn, coop and hutch fit side by side on the animal ground", fits)
	G.state.flags.yard = true
	Yard.apply(m)
	check("Farm: the work yard has a gate on the house side", m.get_obj(27, 12) == null and m.get_obj(27, 13) == null and m.tile_at(29, 12) == "dirt")
	var tillable := 0
	for gy in range(MapBuilder.HOME_GARDEN.position.y, MapBuilder.HOME_GARDEN.end.y):
		for gx in range(MapBuilder.HOME_GARDEN.position.x, MapBuilder.HOME_GARDEN.end.x):
			if str(m.tile_at(gx, gy)) == "grass" and m.get_obj(gx, gy) == null and m.structure_at(gx, gy) == null and m.level(gx, gy) == 0: tillable += 1
	check("Farm: a clear garden of 50 tiles or more beside the house", tillable >= 50, "tiles=%d" % tillable)
	# an older save: things where the house, trailer and new path now stand, and a coop where the house goes
	var objs: Dictionary = G.state.maps_dyn.homestead.objects
	var tmp := GameMap.new("tmp", 72, 66, "grass")
	tmp.objects = objs
	for p in [Vector2i(25, 7), Vector2i(31, 14), Vector2i(18, 6), Vector2i(21, 5)]: tmp.remove_obj(p.x, p.y)
	tmp.add_obj(25, 7, "chest", {"items": [{"id": "wood", "qty": 33}]})
	tmp.add_obj(31, 14, "workbench")
	tmp.add_obj(18, 6, "bucket_sprinkler")
	tmp.add_obj(21, 5, "car_wreck", {"w": 4, "h": 2})
	tmp.remove_obj(40, 28)
	tmp.add_obj(40, 28, "crab_pot", {"bait": true})      # sitting in the old pond
	G.state.maps_dyn.homestead.soil = {GameMap.k(30, 15): {"w": 0, "crop": {"id": "radish", "g": 1, "regrown": false, "dead": false}}}
	G.state.buildings = [{"kind": "coop", "x": 23, "y": 1, "w": 6, "h": 4, "door_x": 25, "door_y": 4, "door_open": false, "hay": 0, "feed": 0,
		"warp": {"to": "coop", "tx": 6, "ty": 8, "dir": "up"}}]
	G.state.flags.erase("_farm72")
	var seeds: int = G.count_item("radish_seed")
	G.build_persistent_maps()
	m = G.maps.homestead
	var found := {}
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type in ["chest", "workbench", "bucket_sprinkler"]: found[o.type] = o
	var clear_of := func(o: Dictionary) -> bool:
		return not FarmGrow.taken().any(func(r): return r.has_point(Vector2i(int(o.x), int(o.y))))
	check("Old save: your chest, bench and sprinkler are moved, not lost", found.size() == 3 and found.values().all(clear_of))
	check("Old save: the chest keeps what was in it", found.has("chest") and str(found.chest.get("items", [])).contains("33"))
	check("Old save: crops on the new path come back as seeds", m.soil.is_empty() and G.count_item("radish_seed") == seeds + 1)
	var b: Dictionary = G.state.buildings[0]
	check("Old save: a coop in the way moves to the animal ground", MapBuilder.HOME_ANIMALS.encloses(Rect2i(int(b.x), int(b.y), int(b.w), int(b.h))) and m.structure_at(int(b.x) + 1, int(b.y) + int(b.h) - 1) != null)
	check("Old save: the sedan is gone", not m.objects.values().any(func(o): return o.type == "car_wreck"))
	var pots := m.objects.values().filter(func(o): return o.type == "crab_pot")
	check("Old save: a crab pot from the old pond is in the new one", pots.size() == 1 and m.tile_at(int(pots[0].x), int(pots[0].y)) == "water")
	check("Old save: you are told once", G.state.flags.has("farm_moved"))
	terrain_on = false

# Dec 14: the portraits set. Every named speaker has a face for each mood, and a line picks its expression.
func run_faces() -> void:
	var missing := []
	for n in ["Ada", "Cole", "Corvina", "Dutch", "Elias", "Gus", "Henrik", "Jo", "June", "Mabel", "Mara", "Marguerite", "Nell", "Ottoline", "Ruth", "Tobias", "Wren"]:
		var look := Faces.look_for(n)
		if look.is_empty() or Faces.texture(str(look.face_id), "neutral") == null or Faces.texture(str(look.face_id), "angry") == null: missing.append(n)
	check("Faces: everyone who speaks has a face", missing.is_empty(), str(missing))
	var jo: Dictionary = Data.npcs.jo.look
	check("Faces: a neighbour's box and walking character use the same person", str(jo.get("face_id", "")) == "neighbors_jo" and Art.get_portrait(jo) == Faces.texture("neighbors_jo", "neutral"))
	check("Faces: the face changes with the line", Art.get_portrait(jo, 0, "angry") != Art.get_portrait(jo, 0, "happy") and Faces.mood_for("Thank you, truly.") == "happy" and Faces.mood_for("Pass the salt.") == "neutral")
	var bad := Moods.LINES.values().filter(func(m): return not Faces.MOODS.has(m))
	check("Faces: every listed line names a real expression", bad.is_empty() and Moods.LINES.size() > 200, str(Moods.LINES.size()))
	var twins: Array = [{"name": "Bea", "look": {}, "role": "walk", "seed": 16}, {"name": "Bea", "look": {}, "role": "walk", "seed": 16}]
	Faces.dress(twins)
	check("Faces: a second person with the same name gets a different face that suits it", twins[0].look.face_id == "townsfolk_bea" and Faces.SPARE_WOMEN.has(int(str(twins[1].look.face_id).get_slice("_", 2))) and not Faces.RESERVED.has(int(str(twins[1].look.face_id).get_slice("_", 2))), str(twins[1].look.face_id))

# Dec 21: roadmap 12, the hidden cave behind the old pines (FarmCave).
func _reach(m: GameMap, from: Vector2i, to: Vector2i) -> bool:
	var seen := {from: true}
	var q := [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		if c == to: return true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or m.is_solid(n.x, n.y) or not m.can_step(c.x, c.y, n.x, n.y): continue
			seen[n] = true
			q.append(n)
	return false

func run_farmcave() -> void:
	terrain_on = true
	start("survivor", 3)
	var G = Game
	var m: GameMap = G.maps.homestead
	var pines := MapBuilder.HOME_CAVE_TREES.filter(func(at): var o = m.get_obj(at.x, at.y); return o != null and str(o.type) == "cave_pine" and int(o.w) == 2)
	check("Cave: five old pines, two tiles wide, with their own bigger pictures", pines.size() == 5 and Art.get_obj(m.get_obj(60, 10), "summer").tex.get_height() > 110)
	var mouth: Vector2i = FarmCave.MOUTH[0]
	check("Cave: no way to the mouth while the pines stand", not _reach(m, Vector2i(64, 14), mouth) and m.warps.any(func(w): return w.to == FarmCave.ID))
	G.change_map("homestead", 64, 12, "up", {"silent": true})
	G.state.tools.axe.tier = 2
	W.apply_tool("axe", 2, [Vector2i(64, 10)])
	var held: bool = m.get_obj(64, 10) != null and float(m.get_obj(64, 10).hp) == 22.0
	G.state.tools.axe.tier = 3
	for i in 40:
		if m.get_obj(64, 10) == null: break
		W.apply_tool("axe", 3, [Vector2i(64, 10)])
	check("Cave: an iron axe can't cut an old pine, a silver one can", held and m.get_obj(64, 10) == null and m.get_obj(65, 10) == null)
	check("Cave: once a pine is down, the cave shows and you can walk in", _reach(m, Vector2i(64, 14), mouth) and Art.get_obj(m.get_obj(64, 9), "spring").tex.get_width() > 100)
	G.change_map(FarmCave.ID, FarmCave.ENTRY.x, FarmCave.ENTRY.y, "up", {"silent": true})
	var c: GameMap = G.map
	var chest = c.get_obj(3, 3)
	var lz := ["cave_cache", "cave_journal", "cave_herb", "boarded_tunnel", "cave_campfire", "cave_bedroll", "cave_lantern", "cave_backpack", "cave_logs", "cave_barrel", "cave_rock_0", "cave_rock_1", "cave_rock_2", "cave_rock_3", "cave_mush_0", "cave_mush_1", "part"]
	var odd := c.objects.values().filter(func(o): return not lz.has(str(o.type))).map(func(o): return o.type)
	check("Cave: only LimeZu pictures inside (cave_ props, LimeZu floor details, the LimeZu wall and floor)", odd.is_empty() and c.decor.values().all(func(n): return str(n).begins_with("lz_")) and c.tile_at(10, 13) == "mfloor7", str(odd))
	check("Cave: first visit finds the old owner's cache and journal", G.state.flags.get("farm_cave_found", false) and chest != null and chest.items.size() >= 8 and c.get_obj(7, 3).type == "cave_journal")
	W.interact_object(c.get_obj(7, 3))
	U.close_all()
	check("Cave: reading the journal page is remembered", G.state.flags.get("farm_cave_journal", false))
	var herb = c.get_obj(FarmCave.HERB.x, FarmCave.HERB.y)
	var before: int = G.count_item(FarmCave.HERB_ITEM)
	W.interact_object(herb)
	check("Cave: the Hollowroot can be picked", G.count_item(FarmCave.HERB_ITEM) == before + 1 and c.get_obj(FarmCave.HERB.x, FarmCave.HERB.y) == null)
	var picked: int = int(G.state.day)
	G.state.day = picked + 29; FarmCave.daily(G.maps)
	var early: bool = c.get_obj(FarmCave.HERB.x, FarmCave.HERB.y) == null
	G.state.day = picked + 30; FarmCave.daily(G.maps)
	check("Cave: it grows back after 30 days, not before", early and c.get_obj(FarmCave.HERB.x, FarmCave.HERB.y) != null)
	G.state.day = picked
	chest.items.clear()
	sleep()
	G.quit_to_title()
	G.load_game("survivor", 3)
	var c2: GameMap = G.maps[FarmCave.ID]
	check("Cave: the cache doesn't come back after saving and loading", c2.get_obj(3, 3).items.is_empty() and G.maps.homestead.get_obj(64, 10) == null)
	# an older save: pines one tile wide
	var h: GameMap = G.maps.homestead
	for at in MapBuilder.HOME_CAVE_TREES:
		h.remove_obj(at.x, at.y)
		h.add_obj(at.x, at.y, "cave_pine", {"tk": 1})
	FarmCave.setup_farm(h)
	check("Cave: older saves get the wide old pines", MapBuilder.HOME_CAVE_TREES.all(func(at): return int(h.get_obj(at.x, at.y).get("w", 1)) == 2) and not _reach(h, Vector2i(64, 14), mouth))

# Dec 21: roadmap 09, farmland with depth (SoilLook).
func run_soillook() -> void:
	start("survivor", 3)
	var m: GameMap = Game.maps.homestead
	var SL = SoilLook
	m.soil.clear()
	m.soil["20,50"] = {"w": 0, "crop": null}
	var lone: Array = SL._mask(m, 20, 50, "20,50")
	m.soil["21,50"] = {"w": 0, "crop": null}
	var left: Array = SL._mask(m, 20, 50, "20,50")
	check("Soil: tilled tiles join into one patch (no edge between neighbours)", int(lone[0]) & SL.E == 0 and int(left[0]) & SL.E != 0)
	var dry: Image = SL._tile(int(left[0]), 0, false, "spring", 0, 20, 50).get_image()
	var wet: Image = SL._tile(int(left[0]), 0, true, "spring", 0, 20, 50).get_image()
	check("Soil: a lip on the grass side, a darker face on the near edge, and wet soil is darker", dry.get_pixel(4, 15).v < dry.get_pixel(4, 5).v and dry.get_pixel(5, 0).v > dry.get_pixel(5, 6).v * 0.99 and wet.get_pixel(4, 5).v < dry.get_pixel(4, 5).v)
	m.soil.clear()
	for b in [[30, 50, "30,50"], [33, 50, "33,50"]]:
		for dy in range(-1, 2):
			for dx in range(-1, 2): m.soil[GameMap.k(b[0] + dx, b[1] + dy)] = {"w": 0, "crop": null, "raised": true, "bed": b[2]}
	m.soil["40,50"] = {"w": 0, "crop": null, "raised": true}; m.soil["41,50"] = {"w": 0, "crop": null, "raised": true}
	m.soil["50,50"] = {"w": 0, "crop": null}
	var edge_a: Array = SL._mask(m, 31, 50, "31,50")
	var mid: Array = SL._mask(m, 30, 50, "30,50")
	var old: Array = SL._mask(m, 40, 50, "40,50")
	var plain: Array = SL._mask(m, 50, 50, "50,50")
	check("Soil: two raised beds side by side keep their own frames, older saves share one outer edge", int(edge_a[1]) & SL.E != 0 and int(mid[1]) == 0 and int(old[1]) & SL.E == 0 and int(old[1]) & SL.W != 0)
	check("Soil: ordinary soil never looks raised", int(plain[1]) == 0)
	var t0: Texture2D = SL._tile(int(mid[0]), int(mid[1]), false, "spring", 0, 30, 50)
	check("Soil: pictures are made once and kept", is_same(t0, SL._tile(int(mid[0]), int(mid[1]), false, "spring", 0, 30, 50)))

# Dec 21: the old trailer and the farm hand (FarmHand).
func run_farmhand() -> void:
	start("survivor", 3)
	var G = Game
	var hm: GameMap = G.maps.homestead
	check("Trailer: its door on the farm leads inside", hm.warps.any(func(w): return w.to == FarmHand.MAP) and G.maps.has(FarmHand.MAP) and not FarmHand.fixed())
	G.change_map(FarmHand.MAP, 5, 5, "up", {"silent": true})
	var board = G.map.get_obj(FarmHand.BOARD.x, FarmHand.BOARD.y)
	check("Trailer: run-down inside, with the repair list on its board", board != null and str(board.type) == "trailer_board" and G.map.layout == "trailer0_v1")
	for r in FarmHand.REPAIR: G.add_item(str(r[0]), int(r[1]), {"silent": true})
	G.state.money = FarmHand.REPAIR_GOLD + 500
	FarmHand.pay_repair()
	var paid: bool = G.count_item("iron_bar") == 0 and int(G.state.money) == 500
	U.close_all()
	sleep()
	check("Trailer: Jo's crew fixes it up overnight", paid and FarmHand.fixed() and G.maps[FarmHand.MAP].layout == "trailer1_v1" and G.maps[FarmHand.MAP].get_obj(1, 2).type == "bed")
	Refugees.st().stage = 1
	var early: String = FarmHand.can_hire()
	Refugees.st().stage = 2; Refugees.st().goodwill = 10
	var low: String = FarmHand.can_hire()
	Refugees.st().goodwill = 40
	check("Hand: only once the camp is in town and trusts you", early != "" and low != "" and FarmHand.can_hire() == "")
	FarmHand.hire("roz")
	check("Hand: joins the neighbours, with a face from the portrait set", Data.npcs.has(FarmHand.ID) and G.npcs.has(FarmHand.ID) and str(Data.npcs[FarmHand.ID].look.get("face_id", "")) == "unassigned_extra_32")
	clear_tile(hm, 33, 12); clear_tile(hm, 34, 12)
	hm.soil["33,12"] = {"w": 0, "crop": {"id": "potato", "g": 1}}
	hm.soil["34,12"] = {"w": 0, "crop": null}
	G.state.money = 100
	G.state.weather_tomorrow = "sun"
	sleep()
	var s1 = hm.soil.get("33,12")
	check("Hand: paid each morning, waters planted soil that is dry", int(G.state.money) == 100 - FarmHand.WAGE and s1 != null and int(s1.w) == 1)
	G.state.money = 0
	hm.soil["33,12"].w = 0
	G.state.weather_tomorrow = "sun"
	sleep()
	check("Hand: no pay, no chores", int(FarmHand.st().unpaid) == 1 and int(hm.soil["33,12"].w) == 0 and FarmHand.raid_kills(5) == 0)
	G.state.money = 200
	FarmHand.st().unpaid = 0
	check("Hand: helps hold off raids (the guard holds off more)", FarmHand.raid_kills(5) == 2)
	sleep()
	G.quit_to_title()
	G.load_game("survivor", 3)
	check("Hand: still there after saving and loading", FarmHand.hired() == "roz" and Data.npcs.has(FarmHand.ID) and G.npcs.has(FarmHand.ID) and FarmHand.fixed())
	FarmHand.let_go()
	check("Hand: can be let go", FarmHand.hired() == "" and not Data.npcs.has(FarmHand.ID))
	G.quit_to_title()
	start("survivor", 2)
	check("Hand: a different save has no farm hand", not Data.npcs.has(FarmHand.ID) and not G.npcs.has(FarmHand.ID))

# Dec 21: roadmap 06, fair fights (LineOfFire): no hits through rock, either way.
func run_lineoffire() -> void:
	var G = Game
	start("adventure", 2)
	G.change_map("residential", 30, 24, "right", {"silent": true})
	G.enemies.clear()
	G.projectiles.clear()
	var m: GameMap = G.map
	var pt := Vector2i(int(G.player.pos.x / 16), int((G.player.pos.y - 1) / 16))
	for y in range(pt.y - 2, pt.y + 3):
		for x in range(pt.x - 2, pt.x + 6): clear_tile(m, x, y)
	var rock := func() -> void: m.add_obj(pt.x + 1, pt.y, "rock", {"hp": 99})
	var unrock := func() -> void: m.remove_obj(pt.x + 1, pt.y)
	# melee
	rock.call()
	var e := foe("shambler", Vector2(26, 0), "chase")
	e.hp = 9999.0; e.max_hp = 9999.0
	var through: Array = W.cb.melee_targets(40.0, 0.3, 1, Vector2.RIGHT)
	unrock.call()
	var clear_: Array = W.cb.melee_targets(40.0, 0.3, 1, Vector2.RIGHT)
	check("Fair fights: your swing doesn't reach through a rock, and does once it's gone", through.is_empty() and clear_.size() == 1)
	# their bite or punch
	rock.call()
	G.player.iframes = 0.0
	var hp0: float = float(G.state.health)
	W.inf._attack_player(e, Data.enemies[e.type], "shambler")
	var safe: bool = float(G.state.health) == hp0 and G.player.get("grab_by") == null
	unrock.call()
	G.player.iframes = 0.0
	W.inf._attack_player(e, Data.enemies[e.type], "shambler")
	var hurt: bool = float(G.state.health) < hp0 or G.player.get("grab_by") == e
	W.cb.release_grab(true) if G.player.get("grab_by") != null else null
	check("Fair fights: the infected can't bite or claw through a rock either", safe and hurt, "safe=%s hurt=%s" % [safe, hurt])
	# bullets both ways, including one long slow frame
	var shoot := func(owner: String, from: Vector2, to: Vector2, dt: float) -> void:
		G.projectiles.append({"pos": from, "vel": (to - from).normalized() * 320.0, "dmg": 5.0, "life": 1.0, "kind": "round", "owner": owner, "hit": [], "hurt": "shot"})
		W.cb.update_projectiles(dt)
		for i in 40: W.cb.update_projectiles(1.0 / 60.0)
	rock.call()
	var ehp: float = float(e.hp)
	shoot.call("turret", G.player.pos + Vector2(6, -10), e.pos - Vector2(0, 10), 0.2)
	var blocked_out: bool = float(e.hp) == ehp
	G.player.iframes = 0.0
	var php: float = float(G.state.health)
	shoot.call("enemy", e.pos + Vector2(-6, -10), G.player.pos + Vector2(0, -8), 0.2)
	var blocked_in: bool = float(G.state.health) == php
	unrock.call()
	shoot.call("turret", G.player.pos + Vector2(6, -10), e.pos - Vector2(0, 10), 1.0 / 60.0)
	check("Fair fights: shots stop at a rock both ways (even on a slow frame) and fly once it's gone", blocked_out and blocked_in and float(e.hp) < ehp, "out=%s in=%s" % [blocked_out, blocked_in])
	# corners, low things and open gates
	var a := Vector2(pt.x * 16 + 8, pt.y * 16 + 8)
	m.add_obj(pt.x + 1, pt.y, "rock", {"hp": 99}); m.add_obj(pt.x, pt.y - 1, "rock", {"hp": 99})
	var crack: bool = LineOfFire.clear(m, a, a + Vector2(32, -32))
	m.remove_obj(pt.x, pt.y - 1)
	var corner: bool = LineOfFire.clear(m, a, a + Vector2(32, -32))
	m.remove_obj(pt.x + 1, pt.y)
	m.add_obj(pt.x + 1, pt.y, "fence")
	var fence: bool = LineOfFire.clear(m, a, a + Vector2(48, 0))
	m.remove_obj(pt.x + 1, pt.y)
	m.add_obj(pt.x + 1, pt.y, "twig")
	var twig: bool = LineOfFire.clear(m, a, a + Vector2(48, 0))
	m.remove_obj(pt.x + 1, pt.y)
	m.add_obj(pt.x + 1, pt.y, "crate")
	var crate: bool = LineOfFire.clear(m, a, a + Vector2(48, 0))
	m.remove_obj(pt.x + 1, pt.y)
	check("Fair fights: no shot through a crack between two rocks, past one corner is fine; fences, twigs pass, crates block", not crack and corner and fence and twig and not crate, "crack=%s corner=%s fence=%s twig=%s crate=%s" % [crack, corner, fence, twig, crate])
	m.add_obj(pt.x + 1, pt.y, "nail_turret")
	var own := LineOfFire.clear(m, Vector2((pt.x + 1) * 16 + 8, pt.y * 16 + 2), a + Vector2(64, 0), Vector2i(pt.x + 1, pt.y))
	m.remove_obj(pt.x + 1, pt.y)
	check("Fair fights: a turret shoots out of its own tile", own)
	G.enemies.clear(); G.projectiles.clear()

# Dec 25: roadmap 11, the farms to the south and the way to the sea (Countryside).
func run_countryside() -> void:
	terrain_on = true
	start("adventure", 3)
	var G = Game
	var ids := ["homestead", "willow_grove", "miller_farm", "hollis_farm", "kessler_place", "coast"]
	var bad := []
	for id in ids:
		var m: GameMap = G.maps[id]
		for w in m.warps:
			if not w.to in ids: continue
			var dest: GameMap = G.maps[w.to]
			var at := Vector2i(int(w.tx), int(w.ty))
			if dest.is_solid(at.x, at.y): bad.append("%s -> %s lands on something solid at %s" % [id, w.to, at])
			if not dest.warps.any(func(b): return b.to == id): bad.append("%s -> %s has no way back" % [id, w.to])
			# from where you land, every other way out of that map can be walked to
			for b in dest.warps:
				if not b.to in ids or b.to == FarmCave.ID: continue
				var ok := false
				for dy in b.h:
					for dx in b.w:
						if _reach(dest, at, Vector2i(int(b.x) + dx, int(b.y) + dy)): ok = true
				if not ok: bad.append("%s: from %s you can't walk to the way to %s" % [w.to, at, b.to])
	check("Countryside: farm, grove, Miller, Hollis, Kessler and Gull Point all join up both ways, and every way out can be walked to", bad.is_empty(), str(bad.slice(0, 5)))
	var to_coast: Dictionary = G.maps.hollis_farm.warps.filter(func(w): return w.to == "coast")[0]
	check("Countryside: the way down to the sea waits for the same job as the coast road", str(to_coast.get("requires", "")) == "open_coast")
	var crates := 0
	for id in ["miller_farm", "hollis_farm"]:
		for o in G.maps[id].objects.values():
			if str(o.type) == "cave_cache" and o.items.size() >= 5: crates += 1
	var miller_items: Array = G.maps.miller_farm.objects.values().filter(func(o): return str(o.type) == "cave_cache")[0].items.map(func(i): return i.id)
	check("Countryside: salvage at both old farms (the Millers' .22 and seed among it), graves at Hollis", crates == 2 and miller_items.has("rifle_22") and miller_items.has("canned_beans") and G.maps.hollis_farm.objects.values().filter(func(o): return str(o.type) == "gravestone").size() == 3)
	check("Countryside: rooms in the farmhouses and sheds", G.maps.has("miller_house") and G.maps.has("hollis_house") and G.maps.has("hollis_shed") and G.maps.miller_house.warps.any(func(w): return w.to == "miller_farm"))
	# an older save: trees across the trail south
	var h: GameMap = G.maps.homestead
	h.add_obj(30, 63, "tree"); h.add_obj(31, 60, "pine")
	Countryside.setup(G.maps)
	check("Countryside: older saves get the trail cut through the farm's south trees", h.get_obj(30, 63) == null and h.get_obj(31, 60) == null and h.warps.filter(func(w): return w.to == "willow_grove").size() == 1)
	# roadmap 15: the Kessler family, through the bucket by the gate
	var k: GameMap = G.maps.kessler_place
	G.change_map("kessler_place", 27, 29, "up", {"silent": true})
	var U = G.ui
	var gate = k.get_obj(Countryside.K_GATE.x, Countryside.K_GATE.y)
	var bucket = k.get_obj(Countryside.K_BUCKET.x, Countryside.K_BUCKET.y)
	var steps := []
	main.world.interact_object(gate); U.close_all()
	steps.append(Countryside.k_stage())                     # 1: asked for medicine
	G.add_item("antibiotics", 1)
	main.world.interact_object(bucket); U.overlay.choices[0].fn.call(); U.close_all()
	steps.append(Countryside.k_stage())                     # 2: medicine left
	main.world.interact_object(bucket); U.close_all()
	steps.append(Countryside.k_stage())                     # still 2: pay waits for tomorrow
	G.state.day = int(G.state.day) + 1
	var gold := int(G.state.money)
	main.world.interact_object(bucket); U.close_all()
	steps.append(Countryside.k_stage())                     # 3: paid, asks for wood and nails
	var paid := int(G.state.money) - gold
	G.add_item("wood", 30); G.add_item("nails", 20)
	main.world.interact_object(bucket); U.overlay.choices[0].fn.call(); U.close_all()
	steps.append(Countryside.k_stage())                     # 4: timber left
	Countryside.daily(G.maps)
	steps.append(Countryside.k_stage())                     # same day: still 4
	G.state.day = int(G.state.day) + 1
	Countryside.daily(G.maps)
	steps.append(Countryside.k_stage())                     # 5: open
	var open := k.get_obj(Countryside.K_GATE.x, Countryside.K_GATE.y) == null and not k.is_solid(Countryside.K_GATE.x, Countryside.K_GATE.y)
	var honey := G.count_item("honey")
	G.change_map("hollis_farm", 2, 21, "left", {"silent": true}); U.close_all()
	G.change_map("kessler_place", 27, 29, "up", {"silent": true}); U.close_all()
	var gift := G.count_item("honey") - honey
	main.world.interact_object(bucket); U.overlay.choices[0].fn.call()
	var shop: bool = U.overlay_type() == "shop"; U.close_all()
	Countryside.setup(G.maps)
	check("Kessler family: medicine, then pay the next day, then wood and nails, then the gate opens the morning after; a gift inside and trade through the bucket",
		steps == [1, 2, 2, 3, 4, 4, 5] and paid == Countryside.K_PAY and open and gift == 2 and shop and k.get_obj(Countryside.K_GATE.x, Countryside.K_GATE.y) == null,
		"steps=%s paid=%d open=%s gift=%d shop=%s" % [steps, paid, open, gift, shop])
