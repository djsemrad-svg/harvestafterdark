extends Node2D
## Everything that happens in the world each frame: walking, tools, farming,
## fishing, combat, the infected, items on the ground, doors and ladders.
## Drawing lives in world_view.gd; saved data lives in the Game autoload.

const DIRS := {"up": Vector2i(0, -1), "down": Vector2i(0, 1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0)}
const TOOLBAR_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]

var view                # WorldView
var mouse_inside := true
var mouse_aim_t := 99.0   # seconds since the mouse last moved or clicked: guns follow the pointer while it's in use

func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion or ev is InputEventMouseButton:
		mouse_aim_t = 0.0

## Aiming a gun or bow (Nov 22): the angle you aim at, smoothed so the gun swings round rather than snapping, and
## your body turns to face it. With the mouse in use you aim at the pointer; otherwise the way you face.
func aiming_weapon() -> bool:
	var hs = Game.selected_stack()
	return hs != null and Data.weapons.has(hs.id) and str(Data.weapons[hs.id].mode) in HELD_MODES and Game.player.swing == null and Game.fishing == null

## Weapons held out and turned to your aim: guns, bows and slingshots, and (Dec 2) knives, axes, boomerangs and
## bombs ready to throw, so you can see what you're holding.
const HELD_MODES := ["shoot", "throw", "boomerang", "consumable"]

func update_aim(dt: float) -> void:
	var p: Dictionary = Game.player
	mouse_aim_t += dt
	var dirs := {"up": -PI / 2, "down": PI / 2, "left": PI, "right": 0.0}
	var target: float = dirs.get(p.dir, 0.0)
	var hs0 = Game.selected_stack()
	var torch: bool = hs0 != null and hs0.id == "flashlight" and p.swing == null      # the beam follows the pointer too (Dec 2)
	if (aiming_weapon() or torch) and mouse_inside and mouse_aim_t < 4.0:
		var d: Vector2 = get_global_mouse_position() - (p.pos + Vector2(0, -11))
		if d.length() > 4:
			target = d.angle()
			p.dir = (("right" if d.x > 0 else "left") if abs(d.x) >= abs(d.y) else ("down" if d.y > 0 else "up"))
	if not p.has("aim_a"): p.aim_a = target
	p.aim_a = lerp_angle(float(p.aim_a), target, 1.0 - exp(-dt * 20.0))
	p.recoil = maxf(0.0, float(p.get("recoil", 0.0)) - dt * 6.0)
var held_use := false   # Space or left mouse held (used by fishing, charging and automatic weapons)
var cb: Combat          # attacks, projectiles, damage (combat.gd)
var inf: Infected       # the infected: looks and behaviour (infected.gd)
var _last_shift := -10.0

func _ready() -> void:
	cb = Combat.new(self)
	inf = Infected.new(self)
	view = preload("res://scripts/world/world_view.gd").new()
	view.world = self
	add_child(view)

func on_map_changed() -> void:
	if not Game.no_spawn_once:
		spawn_map_enemies()
	if view:
		view.snap_camera()

# ================================================================ input
func handle_event(e: InputEvent) -> void:
	if not (Game.screen == "game") or Game.overlay_open() or Game.paused or Talk.running():
		return
	if Decorate.on and _decorate_event(e):      # Dec 2: moving furniture
		return
	if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventJoypadButton and e.pressed):
		match Keys.action_of(e):      # rebindable keys and controller buttons (Keys)
			"pause": Game.ui.open_pause(); return
			"decorate": Decorate.toggle(); return
			"journal": Game.ui.open("journal", {"tab": "inventory"}); return
			"map": Game.ui.open("journal", {"tab": "map"}); return
			"tasks": Game.ui.open("journal", {"tab": "quests"}); return
			"goals": Game.ui.toggle_goals(); return
			"crafting": Game.ui.open("journal", {"tab": "crafting"}); return
			"next_slot": Game.state.selected = (int(Game.state.selected) + 1) % Balance.inventory.toolbar_size; return
			"prev_slot": Game.state.selected = (int(Game.state.selected) - 1 + Balance.inventory.toolbar_size) % Balance.inventory.toolbar_size; return
			"eat":
				var s = Game.selected_stack()
				if s != null and Data.items[s.id].has("edible") and can_act(): Game.eat_item(s.id)
				return
			"interact": interact(false); return
			"reload":
				var rs = Game.selected_stack()
				if rs != null and Data.weapons.has(rs.id) and not cb.start_reload(rs) and cb.uses_mag(Data.weapons[rs.id]):
					if Game.mag_of(rs) < float(Data.weapons[rs.id].mag): Game.toast("No ammo for that.", "", "warn")
				return
			"shove": cb.shove(); return
			"dodge": roll(); return
			"sprint":
				# double-tap sprint to dash (with the right shoes)
				var now := Time.get_ticks_msec() / 1000.0
				run_on = not run_on
				if now - _last_shift < 0.3: dash()
				_last_shift = now
			"use": held_use = true; use_pressed(false); return
		if not e is InputEventKey:
			return
		var k: int = e.keycode
		if k == KEY_K:
			if Game.sandbox_on(): Game.ui.open("sandbox")
			return
		var idx := TOOLBAR_KEYS.find(k)
		if idx >= 0 and Game.charge == null and (Game.fishing == null or Game.fishing.phase == "result"):
			Game.state.selected = idx
	elif (e is InputEventKey and not e.pressed and Keys.action_of(e) == "use") or (e is InputEventJoypadButton and not e.pressed and e.button_index == JOY_BUTTON_X):
		held_use = false
		use_released()
	elif e is InputEventMouseButton:
		if e.pressed:
			# a click right after a dialogue or menu closed (often the very click that closed it) does nothing
			if e.button_index == MOUSE_BUTTON_LEFT and Time.get_ticks_msec() < Game.click_guard_ms:
				return
			match e.button_index:
				MOUSE_BUTTON_LEFT: held_use = true; use_pressed(true)
				MOUSE_BUTTON_RIGHT: interact(true)
				MOUSE_BUTTON_WHEEL_DOWN: Game.state.selected = (int(Game.state.selected) + 1) % Balance.inventory.toolbar_size
				MOUSE_BUTTON_WHEEL_UP: Game.state.selected = (int(Game.state.selected) - 1 + Balance.inventory.toolbar_size) % Balance.inventory.toolbar_size
		elif e.button_index == MOUSE_BUTTON_LEFT:
			held_use = false
			use_released()

func use_pressed(from_mouse: bool) -> void:
	var f = Game.fishing
	if f != null and f.phase == "bite":
		hook_fish()
		return
	if f != null or not can_act():
		return
	var s = Game.selected_stack()
	if s != null and (s.id == "fishing_rod" or Data.items[s.id].has("rod")):
		if from_mouse: target_tile(true)
		start_fishing_charge()
	elif s != null and Data.items[s.id].has("tool") and Data.tool_defs[s.id].get("chargeable", false) and Game.tool_tier(s.id) >= 1 and Game.tool_busy(s.id) == null:
		Game.charge = {"t": 0.0, "tool": s.id, "from_mouse": from_mouse}
		if from_mouse: target_tile(true)
	else:
		use_selected(0, from_mouse)

## Holding the button (Dec 2, Daniel): the axe keeps chopping, the pickaxe keeps mining, the scythe keeps cutting,
## and the hoe and can keep working until they're upgraded (then holding charges them instead). Stops when a use
## doesn't start a swing (too tired, nothing to do with it), so a refusal isn't repeated every frame.
const REPEAT_TOOLS := ["axe", "pickaxe", "scythe"]
func _repeat_tool() -> void:
	if not held_use or Game.charge != null or Game.fishing != null or not can_act() or Game.player.has("sit"):
		return
	var s = Game.selected_stack()
	if s == null or not Data.items[s.id].has("tool"): return
	var tl: String = Data.items[s.id].tool
	if not (tl in REPEAT_TOOLS or (tl in ["hoe", "watering_can"] and Game.tool_tier(tl) == 0)): return
	use_selected(0, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if Game.player.swing == null: held_use = false

func use_released() -> void:
	if Game.fishing != null and Game.fishing.phase == "charge":
		release_cast()
	if Game.charge != null:
		var lvl := charge_level()
		var fm: bool = Game.charge.from_mouse
		Game.charge = null
		use_selected(lvl, fm)

# ================================================================ step
func step(dt: float) -> void:
	if Game.screen != "game" or Game.paused or Game.overlay_open():
		return
	if Game.hitstop > 0:
		Game.hitstop -= dt      # hold everything still for a moment on a solid melee hit (the picture keeps drawing)
		return
	if Game.charge != null:
		Game.charge.t += dt
	Game.update_clock(dt)
	if Game.screen != "game" or Game.overlay_open() or Talk.running():
		return
	update_player(dt)
	_repeat_tool()
	update_aim(dt)
	Coast.tick(dt)
	# Dec 7: tall grass sways round whoever walks through it
	TallGrass.tick(dt)
	if Game.map != null and Game.map.outdoor:
		if Keys.move_dir() != Vector2.ZERO or test_input != Vector2.ZERO: TallGrass.brush(Game.map, Game.player.pos)
		for en in Game.enemies:
			if en.get("vel", Vector2.ZERO) != Vector2.ZERO: TallGrass.brush(Game.map, en.pos)
	update_fishing(dt)
	var mini: bool = Game.fishing != null and Game.fishing.phase == "mini"
	if not mini:
		Game.update_npcs(dt)
		Townsfolk.update(dt)
		update_aside(dt)
		Festivals.update(dt)
		Wildlife.update(dt)
		Tutorial.update(dt)      # Dec 8: the first-steps tutorial
		Game.update_animals(dt)
		inf.update(dt)
	if Game.overlay_open():
		return
	cb.update(dt)
	update_traps(dt)
	update_defenses(dt)
	cb.update_projectiles(dt)
	update_bombs(dt)
	update_drops(dt)
	update_particles(dt)
	Game.update_event(dt)

# ================================================================ targeting
func player_tile() -> Vector2i:
	return Vector2i(int(Game.player.pos.x) >> 4, int(Game.player.pos.y - 4) >> 4)

func facing_tile() -> Vector2i:
	var d: Vector2i = DIRS[Game.player.dir]
	var p: Vector2 = Game.player.pos
	return Vector2i(int(floor((p.x + d.x * 13) / 16.0)), int(floor((p.y - 6 + d.y * 13) / 16.0)))

## Input while moving furniture: clicks pick up and set down, R turns, Esc or a right click puts it back, G finishes.
## Walking still works.
func _decorate_event(e: InputEvent) -> bool:
	var mt = mouse_tile()
	if e is InputEventMouseMotion:
		if mt != null: Decorate.hover(mt)
		return false
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and mt != null:
			Decorate.hover(mt)
			Decorate.click(mt)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			Decorate.cancel()
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		var act := Keys.action_of(e)
		if act == "decorate": Decorate.toggle(); return true
		if e.keycode == KEY_R: Decorate.turn(); return true
		if act == "pause" or e.keycode == KEY_ESCAPE:
			if Decorate.held.is_empty(): Decorate.finish()
			else: Decorate.cancel()
			return true
		if act in ["use", "interact", "eat", "shove", "reload"]: return true
	return false

func mouse_tile():
	if not mouse_inside:
		return null
	var m := get_global_mouse_position()
	return Vector2i(int(floor(m.x / 16.0)), int(floor(m.y / 16.0)))

func target_tile(from_mouse: bool) -> Vector2i:
	var pt := player_tile()
	if from_mouse:
		var mt = mouse_tile()
		if mt != null and abs(mt.x - pt.x) <= 1 and abs(mt.y - pt.y) <= 1:
			var d: Vector2i = mt - pt
			if d != Vector2i.ZERO:
				Game.player.dir = (("right" if d.x > 0 else "left") if abs(d.x) >= abs(d.y) else ("down" if d.y > 0 else "up"))
			return mt
	return facing_tile()

func target_preview() -> Vector2i:
	var pt := player_tile()
	var mt = mouse_tile()
	if mt != null and abs(mt.x - pt.x) <= 1 and abs(mt.y - pt.y) <= 1:
		return mt
	return facing_tile()

func area_tiles(origin: Vector2i, level: int) -> Array:
	var d: Vector2i = DIRS[Game.player.dir]
	var out := []
	for fs in Data.area_patterns[clamp(level, 0, Data.area_patterns.size() - 1)]:
		out.append(Vector2i(origin.x + d.x * fs[0] - d.y * fs[1], origin.y + d.y * fs[0] + d.x * fs[1]))
	return out

func charge_level() -> int:
	if Game.charge == null:
		return 0
	return min(Game.tool_tier(Game.charge.tool), int(Game.charge.t / 0.45))

# ================================================================ using items
func can_act() -> bool:
	return Game.screen == "game" and not Game.overlay_open() and not Game.paused and Game.player.swing == null and Game.fishing == null

func use_selected(level := 0, from_mouse := false) -> void:
	if Game.player.has("sit"):
		stand_up()
		return
	if not can_act():
		return
	var s = Game.selected_stack()
	if s == null:
		Winter.pack(self, target_tile(from_mouse))      # Dec 13: an empty hand on the snow packs snowballs
		return
	var it: Dictionary = Data.items[s.id]
	var t := target_tile(from_mouse)
	if it.get("snowball", false): Winter.throw(self, from_mouse)
	elif it.get("sled", false): Winter.start_sled(self, from_mouse)
	elif it.has("tool"): use_tool(it.tool, level, t)
	elif it.has("weapon"):
		cb.attack(s, from_mouse)
	elif it.cat == "seed": plant_at(t, s.id)
	elif it.has("fert"): apply_fert(t, s.id)
	elif it.has("spray"): apply_spray(t, s.id)
	elif it.has("bed"): make_raised_bed(t, s.id)
	elif it.has("bomb"): place_bomb(t, s.id)
	elif it.has("building"): place_building(t, s.id)
	elif it.has("place"): place_at(t, s.id)
	elif it.has("tackle"):
		rig_toggle(s.id)
	elif it.has("pack_slots"):
		var pid: String = s.id
		var nt := Game.next_pack_tier()
		if nt.is_empty(): Game.toast("Your pack is already as big as it gets.", pid, "warn")
		else: Game.ui.confirm("Stitch the %s onto your pack? It will hold %d instead of %d." % [it.name, int(nt.size), int(Game.state.inv_size)], func(): Game.use_pack_upgrade(pid))
	elif it.has("gadget"):
		use_gadget(s.id, t)
	elif it.has("edible"):
		var id: String = s.id
		Game.ui.confirm(it.get("use_word", "Drink" if it.get("drink", false) else "Eat") + " " + it.name + "?", func(): Game.eat_item(id))
	elif it.cat == "geode":
		Game.toast("Ines at Varga Forge can crack Unusual Stones open, or use a Builder's Hammer.", s.id)

func use_tool(tool: String, level: int, t: Vector2i) -> void:
	var busy = Game.tool_busy(tool)
	if busy != null:
		Game.toast("Your %s is at Varga Forge until %s." % [Data.tool_defs[tool].name, Game.date_label(int(busy.ready_day))], "", "warn")
		Sfx.play("error")
		return
	if tool == "fishing_rod":
		return
	var cost := Game.tool_energy_cost(tool, level + 1)
	if Game.state.energy < cost:
		Game.toast("You're too exhausted. Eat something or get some sleep.", "ui:sym_bolt", "bad")
		Sfx.play("error")
		return
	# energy is only spent if the swing does something (Nov 30: Daniel, swinging at thin air shouldn't tire you)
	var tier := Game.tool_tier(tool)
	var tiles: Array
	if tool == "hoe" or tool == "watering_can": tiles = area_tiles(t, level)
	elif tool == "scythe": tiles = scythe_tiles(t)
	else: tiles = [t]
	# axe, pickaxe, hoe and watering can play the farmer's chop, dig and water poses (MiChars.compose_farm): a little
	# longer, with the work done at the moment the tool lands
	var farm: bool = MiChars.FARM_TOOLS.has(tool) and MiChars.farm_frames(MiChars.FARM_TOOLS[tool]) > 0 and MiChars.available()
	var quick: float = 1.0 - Balance.player.tool_speed_per_tier * tier      # each upgrade swings a little faster
	Game.player.swing = {"t": 0.0, "dur": (Balance.player.farm_swing_sec if farm else Balance.player.swing_sec) * quick, "at": MiChars.FARM_HIT.get(tool, 0.45) if farm else 0.45,
		"tool": tool, "tier": tier, "applied": false, "apply": func(): _apply_and_pay(tool, tier, tiles, cost)}
	Sfx.play("swing")

## The scythe's swing grows with its tier (item sheet: Copper wider, Iron 2 rows, Silver/Gold 3x3, Aurium 5x5).
func scythe_tiles(t: Vector2i) -> Array:
	var d: Vector2i = DIRS[Game.player.dir]
	var tier := Game.tool_tier("scythe")
	var out := []
	var side: int = 1 if tier == 0 else 2
	var rows: int = 1 if tier <= 1 else (2 if tier == 2 else (3 if tier <= 4 else 5))
	if tier >= 3: side = 1 if tier <= 4 else 2
	for f in rows:
		for sx in range(-side, side + 1):
			out.append(Vector2i(t.x + d.x * f - d.y * sx, t.y + d.y * f + d.x * sx))
	return out

var tool_did := false     # set by apply_tool when a swing changes something

## Do the swing's work, then take its energy only if it hit something it can act on.
func _apply_and_pay(tool: String, tier: int, tiles: Array, cost: float) -> void:
	tool_did = false
	apply_tool(tool, tier, tiles)
	if tool_did:
		Game.state.energy = maxf(0.0, float(Game.state.energy) - cost)

func apply_tool(tool: String, tier: int, tiles: Array) -> void:
	var m: GameMap = Game.map
	var st: Dictionary = Game.state
	match tool:
		"hoe":
			var tilled := 0
			var warned := false
			for t in tiles:
				var o = m.get_obj(t.x, t.y)
				if o != null:
					if o.type in ["dig_spot", "detector_mark"] or Data.obj_defs[o.type].get("tool", "") == "any":
						break_object(o)
						tool_did = true
					continue
				var kk := GameMap.k(t.x, t.y)
				if m.soil.has(kk):
					if m.soil[kk].get("crop") != null and m.soil[kk].crop.get("dead", false):
						m.soil[kk].crop = null
						tool_did = true
					continue
				if not m.in_bounds(t.x, t.y) or not Art.TILE_PROPS[m.tile_at(t.x, t.y)].get("till", false) or m.solid_mask[t.y * m.w + t.x] or m.is_ramp(t.x, t.y):
					continue
				if not m.farmable:
					if not warned:
						Game.toast("This ground is not yours to farm. Use your homestead.", "", "warn")
						warned = true
					continue
				m.soil[kk] = {"w": 1 if (Data.weather_info[st.weather].waters and m.outdoor) else 0, "crop": null}
				tilled += 1
				tool_did = true
				var turned := Relics.roll("till", Game.rng)      # the hoe turns up something old now and then
				if turned != "": spawn_drop(turned, 1, Vector2(t.x * 16 + 8, t.y * 16 + 8))
				burst(Vector2(t.x * 16 + 8, t.y * 16 + 10), Color("#7a5a3a"), 4)
			if tilled:
				Sfx.play("hoe")
		"watering_can":
			var f: Vector2i = tiles[0]
			var fo = m.get_obj(f.x, f.y)
			if Art.TILE_PROPS[m.tile_at(f.x, f.y)].get("water", false) or (fo != null and fo.type == "pump"):
				st.can_water = Game.can_capacity()
				Game.toast("Watering can refilled (%d uses)." % st.can_water, "watering_can")
				Sfx.play("water")
				return
			if int(st.can_water) <= 0:
				Game.toast("Your watering can is empty. Refill it at the pump or any water.", "watering_can", "warn")
				return
			for t in tiles:
				var s = m.soil.get(GameMap.k(t.x, t.y))
				if s != null and not int(s.w) and int(st.can_water) > 0:
					s.w = 1
					tool_did = true
					st.can_water = int(st.can_water) - 1
					splash(t)
			Sfx.play("water")
		"pickaxe", "axe":
			var t: Vector2i = tiles[0]
			var o = m.get_obj(t.x, t.y)
			var kk := GameMap.k(t.x, t.y)
			if o != null:
				var pw: Array = Balance.mining.tool_power
				hit_object(o, tool, float(pw[clampi(tier, 0, pw.size() - 1)]), tier)
			elif tool == "pickaxe" and m.soil.has(kk) and (m.soil[kk].get("crop") == null or m.soil[kk].crop.get("dead", false)):
				m.soil.erase(kk)
				tool_did = true
				Sfx.play("pick")
			else:
				Sfx.play("swing")
		"scythe":
			for t in tiles:
				var o = m.get_obj(t.x, t.y)
				if o != null and Data.obj_defs[o.type].get("tool", "") in ["any", "scythe"]:
					break_object(o)
					tool_did = true
				var s = m.soil.get(GameMap.k(t.x, t.y))
				if s != null and s.get("crop") != null:
					if s.crop.get("dead", false):
						s.crop = null
						tool_did = true
						burst(Vector2(t.x * 16 + 8, t.y * 16 + 10), Color("#8a7a5a"), 4)
					elif crop_ready(s.crop):
						harvest_at(t)
						tool_did = true
			if hit_enemies_in_front(1, 0.5) > 0: tool_did = true

func hit_object(o: Dictionary, tool: String, power: float, tier: int) -> void:
	var def: Dictionary = Data.obj_defs.get(o.type, {})
	if def.get("unbreakable", false):
		Game.ui.say("", def.get("text", "It will not budge."))
		return
	if def.get("fixture", false):
		Sfx.play("pick")
		return
	if def.has("returns"):
		if def.has("storage") and o.get("items", []).any(func(x): return x != null):
			Game.toast("Empty the chest before moving it.", "", "warn")
			return
		if o.get("job") != null:
			Game.toast("Wait until it finishes, then collect what's inside.", "", "warn")
			return
		var at := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 8)
		Game.map.remove_obj(int(o.x), int(o.y))
		tool_did = true
		spawn_drop(def.returns, 1, at)
		if int(o.get("ammo_n", 0)) > 0: spawn_drop(def.ammo, int(o.ammo_n), at)
		if int(o.get("fuel", 0)) > 0: spawn_drop("coal", int(o.fuel), at)
		if int(o.get("water", 0)) > 0: spawn_drop("water_bottle", int(o.water), at)
		Sfx.play("pick")
		return
	if def.get("tool", "") != tool and def.get("tool", "") != "any":
		Sfx.play("chop" if tool == "axe" else "pick")
		return
	if int(def.get("min_tier", 0)) > tier:
		Game.toast(def.get("hint", "You need a better tool for this."), "", "warn")
		Sfx.play("error")
		o.shake = 0.2
		return
	o.hp = float(o.get("hp", def.get("hp", 1))) - power
	if absf(o.hp) < 0.01: o.hp = 0.0
	tool_did = true
	o.shake = 0.2
	Sfx.play("chop" if tool == "axe" else "pick")
	var woody: bool = o.type in ["tree", "pine", "stump", "big_stump", "cave_pine"]
	burst(Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 8), Color("#8a6040" if woody else "#8a8a90"), 3)
	if not woody and fx_on(): sparks(Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 6), 4)
	if o.hp <= 0:
		break_object(o)

func break_object(o: Dictionary) -> void:
	var m: GameMap = Game.map
	var def: Dictionary = Data.obj_defs[o.type]
	var ox := int(o.x)
	var oy := int(o.y)
	var c := Vector2(ox * 16 + 8, oy * 16 + 8)
	var rng: RandomNumberGenerator = Game.rng
	m.remove_obj(ox, oy)
	if o.type == "detector_mark":
		Detector.dig(m, ox, oy, self)
	if o.type == "tall_grass":
		TallGrass.cut(c, self)      # Dec 7
	if o.type == "weeds" and not Game.state.get("buildings", []).is_empty():
		var silo = Game.maps.homestead.objects.values().any(func(q): return q.type == "hay_silo")
		if rng.randf() < (Balance.animals.silo_hay_chance if silo else Balance.animals.hay_from_weeds_chance):
			if not Game.store_hay(1):
				spawn_drop("hay", 1, c)
	for d in def.get("drops", []):
		var q := rng.randi_range(d[1], d[2])
		if d[0] == "wood" and rng.randf() < Game.skill_level("foraging") * 0.05:
			q += 1
		if q > 0:
			spawn_drop(d[0], q, c)
	if o.type == "ore_rock" and o.has("ore"):
		var cat: String = Data.items[o.ore].cat
		var gem := cat == "gem" or cat == "mineral"
		var q := 1
		if not gem:
			q += (1 if rng.randf() < 0.4 else 0) + (1 if rng.randf() < Game.skill_level("mining") * 0.04 else 0)
			if DeepMine.has_perk("prospector") and rng.randf() < 0.25: q += 1
		elif DeepMine.has_perk("geologist") and rng.randf() < 0.3:
			q += 1
		spawn_drop(o.ore, q, c)
		if not gem and rng.randf() < 0.5:
			spawn_drop("stone", 1, c)
	if o.type == "geode_rock":
		var n := 2 if DeepMine.has_perk("geologist") and rng.randf() < 0.3 else 1
		for i in n: spawn_drop(Stones.roll_tier(rng, Stones.depth_of(m)), 1, c)
	# Dec 7: an Unusual Stone can turn up in any rock in the mine (no more rocks that always hold one)
	if m.mine and o.type in ["rock", "ore_rock"] and not Data.items.get(str(o.get("ore", "")), {}).get("cat", "") in ["gem", "mineral"]:
		var MB: Dictionary = Balance.mining
		var sc: float = minf(float(MB.stone_chance_max), float(MB.stone_chance) + float(MB.stone_chance_per_floor) * int(m.floor_n))
		if rng.randf() < sc: spawn_drop(Stones.roll_tier(rng, Stones.depth_of(m)), 1, c)
	if o.type == "rock" and m.mine:
		if rng.randf() < 0.008:
			spawn_drop(Relics.dig_pick(rng), 1, c)
		if rng.randf() < 0.05:
			spawn_drop("coal", 1, c)
	if def.get("dig", false):
		var roll: String = MapBuilder.weighted(rng, [{"id": "clay", "w": 30}, {"id": "artifact", "w": 22}, {"id": "geode", "w": 10}, {"id": "stone", "w": 18}, {"id": "scrap", "w": 20}]).id
		if roll == "geode":
			roll = Stones.roll_tier(rng)
		if roll == "artifact":
			roll = Relics.dig_pick(rng)
		spawn_drop(roll, 3 if roll == "stone" else 1, c)
	if def.has("xp"):
		Game.add_xp(def.xp[0], def.xp[1])
	if def.has("becomes"):
		m.add_obj(ox, oy, def.becomes)
	Woodland.on_felled(o.type, c, self)
	if m.mine and o.type in ["rock", "ore_rock", "geode_rock"] and m.floor_n < Balance.mining.max_floor_phase1 and not m.ladder_shown:
		if o.get("has_ladder", false) or rng.randf() < Balance.mining.ladder_chance_per_rock * (1.6 if DeepMine.has_perk("excavator") else 1.0):
			m.add_obj(ox, oy, "ladder_down")
			m.ladder_shown = true
			Game.toast("You uncovered a ladder leading down!", "", "gold")
	Sfx.play("break")
	var woody: bool = def.get("drops", []).size() > 0 and def.drops[0][0] == "wood"
	burst(c, Color("#8a6040" if woody else "#9a9aa0"), 8)

# ================================================================ farming
func crop_ready(c) -> bool:
	return c != null and not c.get("dead", false) and int(c.g) >= Data.crops[c.id].days

func crop_stage(c: Dictionary) -> int:
	var d: int = Data.crops[c.id].days
	if int(c.g) >= d: return 4
	if c.get("regrown", false): return 3
	if int(c.g) == 0: return 0
	var f := float(c.g) / d
	return 1 if f < 0.34 else (2 if f < 0.67 else 3)

func plant_at(t: Vector2i, seed_id: String) -> void:
	var m: GameMap = Game.map
	var s = m.soil.get(GameMap.k(t.x, t.y))
	if s == null:
		Game.toast("Till the soil with your hoe first.", "hoe", "warn")
		return
	if s.get("crop") != null:
		return
	var crop_id: String = Data.items[seed_id].crop
	if m.outdoor and not Data.crops[crop_id].seasons.has(Game.season()) and not Game.has_obj_at(m, GameMap.k(t.x, t.y), "cold_frame"):
		Game.toast("%s won't grow in %s." % [Data.items[seed_id].name, Game.season().capitalize()], seed_id, "warn")
		return
	if not Game.remove_item(seed_id, 1):
		return
	s.crop = {"id": crop_id, "g": 0}
	Sfx.play("hoe")
	Game.quest_event("plant", {"n": 1})

func harvest_at(t: Vector2i) -> bool:
	var s = Game.map.soil.get(GameMap.k(t.x, t.y))
	if s == null or not crop_ready(s.get("crop")):
		return false
	var cr: Dictionary = Data.crops[s.crop.id]
	Game.player.pick_t = 0.0
	var ql := FarmCare.roll_quality(Game.rng, Game.skill_level("farming"), FarmCare.fert_level(s))
	var extra := {"q": ql} if ql > 0 else {}
	var n := 1
	if FarmCare.CLIMBERS.has(s.crop.id) and Game.has_obj_at(Game.map, GameMap.k(t.x, t.y), "trellis"):
		n = 2
	if not Game.can_fit(s.crop.id, n, null, extra):
		Game.toast("Your inventory is full.", "", "warn")
		return false
	Game.add_item(s.crop.id, n, {"extra": extra, "silent": ql > 0})
	if ql > 0:
		Game.toast("+%d %s %s" % [n, FarmCare.QUALITY[ql], Data.items[s.crop.id].name], s.crop.id, "gold" if ql == 2 else "")
	Game.add_xp("farming", 6 + int(round(cr.sell / 20.0)))
	Game.state.stats.crops_harvested = int(Game.state.stats.crops_harvested) + 1
	Game.quest_event("harvest", {"n": 1})
	if cr.regrow:
		s.crop.g = cr.days - cr.regrow
		s.crop.regrown = true
	else:
		s.crop = null
	Sfx.play("pickup")
	burst(Vector2(t.x * 16 + 8, t.y * 16 + 8), Color("#62b04a"), 5)
	return true

func place_at(t: Vector2i, id: String) -> void:
	var m: GameMap = Game.map
	var it: Dictionary = Data.items[id]
	if not m.placeable:
		Game.toast("You can only place that on your own property.", id, "warn")
		return
	if m.id == "house" and not it.place in ["chest", "ammo_bench", "recycler", "smoker", "preserves_jar"] and not Data.obj_defs.get(it.place, {}).get("indoor", false):
		Game.toast("That belongs outside.", id, "warn")
		return
	var over_soil: bool = Data.obj_defs.get(it.place, {}).get("over_soil", false)
	if over_soil:
		if not m.soil.has(GameMap.k(t.x, t.y)) or m.get_obj(t.x, t.y) != null:
			Game.toast("Place it on tilled soil.", id, "warn")
			return
	elif not m.tile_free(t.x, t.y) or m.is_ramp(t.x, t.y):
		Game.toast("Something is in the way.", id, "warn")
		return
	if player_tile() == t and Data.obj_defs[it.place].get("solid", false):
		Game.toast("Step back first.", id, "warn")
		return
	var fr: Rect2i = Game.place_rect(it.place, t, Game.player.dir)
	if fr.size != Vector2i.ONE and not over_soil:
		if not Game.place_fits(m, fr, player_tile()):
			Game.toast("It needs a clear space %d wide and %d deep." % [fr.size.x, fr.size.y], id, "warn")
			return
	var extra := {}
	var pd: Dictionary = Data.obj_defs.get(it.place, {})
	if it.place == "chest" or pd.has("storage"): extra = {"items": []}
	if it.has("tree_seed"):
		if not m.outdoor:
			Game.toast("Trees need to be planted outside.", id, "warn")
			return
		extra = {"kind": it.tree_seed, "g": 0}
	if it.place == "fruit_tree":
		extra = {"fruit": it.tree_fruit, "age": 0, "planted": int(Game.state.day)}
		if not m.outdoor and m.id != "greenhouse":
			Game.toast("Fruit trees need to be planted outside or in the greenhouse.", id, "warn")
			return
	if pd.get("crab_pot", false):
		var near_water := false
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if m.tile_at(t.x + dx, t.y + dy) == "water": near_water = true
		if not near_water:
			Game.toast("A crab pot goes right beside the water.", id, "warn")
			return
	Game.remove_item(id, 1)
	if Data.obj_defs.get(it.place, {}).get("turret", false): extra.face = Game.player.dir      # it sweeps the way you were facing
	if fr.size != Vector2i.ONE and not over_soil:
		extra.w = fr.size.x; extra.h = fr.size.y
		t = fr.position
	m.add_obj(t.x, t.y, it.place, extra)
	Sfx.play("drag" if m.indoor or not m.outdoor else "pick")      # furniture scrapes into place indoors

# ================================================================ drops and particles
func spawn_drop(id: String, qty: int, at: Vector2) -> void:
	if not Data.items.has(id):      # Dec 26: an unknown item on the ground broke pickups (Daniel's log); say which, drop nothing
		push_warning("spawn_drop: no item called \"%s\"" % id)
		return
	var rng: RandomNumberGenerator = Game.rng
	for i in qty:
		Game.map.drops.append({"id": id, "qty": 1, "pos": at + Vector2(rng.randf_range(-3, 3), 2), "z": 0.0, "vz": 50 + rng.randf() * 40,
			"vel": Vector2(rng.randf_range(-25, 25), rng.randf_range(-15, 15)), "t": 0.0})

func update_drops(dt: float) -> void:
	var drops: Array = Game.map.drops
	var p: Vector2 = Game.player.pos
	for i in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		d.t += dt
		if d.z > 0 or d.vz > 0:
			d.vz -= 260 * dt
			d.z += d.vz * dt
			d.pos += d.vel * dt
			if d.z <= 0:
				d.z = 0.0
				d.vz = -d.vz * 0.35 if d.vz < -20 else 0.0
				d.vel *= 0.5
		if d.t < 0.4:
			continue
		var to: Vector2 = (p + Vector2(0, -6)) - d.pos
		var dist := to.length()
		if d.get("hold", false):
			# something you just dropped stays put until you've walked away from it
			if dist > 26: d.hold = false
			continue
		if d.get("retrieve", false):
			# a knife or axe you threw: it goes back into the weapon, not the pack
			if dist < 12:
				for st in Game.inv():
					if st != null and st.id == d.id and Game.mag_of(st) < float(Data.weapons[d.id].mag):
						st.mag = Game.mag_of(st) + 1
						break
				drops.remove_at(i)
				Sfx.play("pickup")
			continue
		if not Data.items.has(d.id):      # Dec 26: an unknown item on the ground; clear it instead of erroring every frame
			push_warning("drop of unknown item \"%s\" removed" % d.id)
			drops.remove_at(i)
			continue
		if dist < 44 and Game.can_fit(d.id, d.qty):
			d.pos += to.normalized() * min(150 * dt, dist)
			if dist < 8:
				Game.add_item(d.id, d.qty, {"extra": d.get("extra", {})})
				drops.remove_at(i)
				Sfx.play("pickup")

func burst(at: Vector2, c: Color, n: int) -> void:
	var rng: RandomNumberGenerator = Game.rng
	for i in n:
		Game.particles.append({"pos": at, "vel": Vector2(rng.randf_range(-45, 45), rng.randf_range(-72, 18)), "t": 0.4 + rng.randf() * 0.3, "color": c, "g": 200.0})

## Small effects can be turned off in Settings.
func fx_on() -> bool:
	return Game.settings.get("effects", true)

## Metal on stone: quick bright sparks that fall and fade.
func sparks(at: Vector2, n: int) -> void:
	var rng: RandomNumberGenerator = Game.rng
	for i in n:
		Game.particles.append({"pos": at, "vel": Vector2(rng.randf_range(-60, 60), rng.randf_range(-80, -20)), "t": 0.18 + rng.randf() * 0.12,
			"color": Color("#ffe080") if i % 2 else Color("#ff9a30"), "g": 260.0})

## A puff of dust at your feet on dirt, roads and sand.
func dust(at: Vector2) -> void:
	var rng: RandomNumberGenerator = Game.rng
	for i in 2:
		Game.particles.append({"pos": at + Vector2(rng.randf_range(-3, 3), rng.randf_range(-1, 1)), "vel": Vector2(rng.randf_range(-6, 6), rng.randf_range(-10, -4)),
			"t": 0.35, "color": Color(0.78, 0.7, 0.56, 0.45), "g": 0.0})

func splash(t: Vector2i) -> void:
	var rng: RandomNumberGenerator = Game.rng
	for i in 5:
		Game.particles.append({"pos": Vector2(t.x * 16 + 4 + rng.randf() * 8, t.y * 16 + 4 + rng.randf() * 6), "vel": Vector2(rng.randf_range(-15, 15), -20 - rng.randf() * 30), "t": 0.4, "color": Color("#8ac8f0"), "g": 160.0})

func update_particles(dt: float) -> void:
	for i in range(Game.particles.size() - 1, -1, -1):
		var q: Dictionary = Game.particles[i]
		q.t -= dt
		q.vel.y += q.g * dt
		q.pos += q.vel * dt
		if q.t <= 0:
			Game.particles.remove_at(i)
	for i in range(Game.floaters.size() - 1, -1, -1):
		var f: Dictionary = Game.floaters[i]
		f.t -= dt
		f.pos.y -= 18 * dt
		if f.t <= 0:
			Game.floaters.remove_at(i)

# ================================================================ movement
func box_blocked(m: GameMap, pos: Vector2, hw: float, h: float, lvl := -1) -> bool:
	var x0 := int(floor((pos.x - hw) / 16.0))
	var x1 := int(floor((pos.x + hw) / 16.0))
	var y0 := int(floor((pos.y - h) / 16.0))
	var y1 := int(floor((pos.y - 1) / 16.0))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			if not m.in_bounds(tx, ty):
				var near_warp := false
				for w in m.warps:
					if not w.get("door", false) and tx >= w.x - 1 and tx <= w.x + w.w and ty >= w.y - 1 and ty <= w.y + w.h:
						near_warp = true
				if near_warp:
					continue
				return true
			if m.is_solid(tx, ty):
				return true
			# raised ground: stay on your own level unless you're on steps (or stepping onto them)
			if lvl >= 0 and m.level(tx, ty) != lvl and not m.is_ramp(tx, ty):
				return true
	return false

## The level something is standing on, or -1 on steps (where both levels are open).
func level_of(m: GameMap, pos: Vector2) -> int:
	if m.height.is_empty(): return -1
	var tx := int(floor(pos.x / 16.0))
	var ty := int(floor((pos.y - 1) / 16.0))
	return -1 if m.is_ramp(tx, ty) else m.level(tx, ty)

func move_entity(e: Dictionary, delta: Vector2, hw: float, h: float) -> void:
	var m: GameMap = Game.map
	var me := e == Game.player
	var wall_x := false
	var wall_y := false
	# people are solid; push for a moment and they step aside, or if they can't, you squeeze past after 1.4 s
	var polite: bool = me and float(e.get("push_t", 0.0)) < 1.4
	var pushed := false
	var who: Variant = null
	var lvl := level_of(m, e.pos)
	if delta.x != 0:
		wall_x = box_blocked(m, e.pos + Vector2(delta.x, 0), hw, h, lvl)
		var qx: Variant = person_in_way(e.pos, e.pos + Vector2(delta.x, 0)) if me else null
		var px: bool = qx != null
		if px: who = qx
		pushed = pushed or px
		if not wall_x and not (px and polite):
			e.pos.x += delta.x
	if delta.y != 0:
		wall_y = box_blocked(m, e.pos + Vector2(0, delta.y), hw, h, lvl)
		var qy: Variant = person_in_way(e.pos, e.pos + Vector2(0, delta.y)) if me else null
		var py: bool = qy != null
		if py: who = qy
		pushed = pushed or py
		if not wall_y and not (py and polite):
			e.pos.y += delta.y
	if me:
		e.push_t = float(e.get("push_t", 0.0)) + 1.0 / 60.0 if pushed else 0.0
		if who != null and float(e.push_t) >= ASIDE_AFTER:
			_ask_aside(who, delta)
	# corner sliding: walking straight into the edge of a wall or post slips round it (not round people)
	if me and delta.x != 0 and delta.y == 0 and wall_x:
		_slide(m, e, Vector2(delta.x, 0), Vector2(0, 1), hw, h, lvl)
	elif me and delta.y != 0 and delta.x == 0 and wall_y:
		_slide(m, e, Vector2(0, delta.y), Vector2(1, 0), hw, h, lvl)

const SLIDE_PX := 7

func _slide(m: GameMap, e: Dictionary, step: Vector2, side: Vector2, hw: float, h: float, lvl := -1) -> void:
	for k in range(1, SLIDE_PX + 1):
		for sgn in [-1, 1]:
			var off: Vector2 = side * k * sgn
			if not box_blocked(m, e.pos + off + step, hw, h, lvl) and not box_blocked(m, e.pos + side * sgn * minf(k, step.length()), hw, h, lvl):
				e.pos += side * sgn * minf(float(k), step.length())
				return

## Neighbours and townsfolk are solid to the player (moving away from someone you overlap is always allowed).
func person_blocked(from: Vector2, to: Vector2) -> bool:
	return person_in_way(from, to) != null

## Neighbours and townsfolk on this map.
func people_here() -> Array:
	var who := []
	for id in Game.npcs:
		var n: Dictionary = Game.npcs[id]
		if n.map == Game.map.id: who.append(n)
	if Townsfolk.map_id == Game.map.id:
		for f in Townsfolk.folk:
			if Townsfolk.present(f): who.append(f)
	return who

## The person the player would walk into going from `from` to `to`, or null.
func person_in_way(from: Vector2, to: Vector2) -> Variant:
	for q in people_here():
		var d1: Vector2 = to - q.pos
		if absf(d1.x) < 9.0 and absf(d1.y) < 6.0 and d1.length() < (from - q.pos).length():
			return q
	return null

# ---------------------------------------------------------------- stepping aside (Nov 23)
## Push into someone who is standing still for about half a second and they step to one side, wait until you're
## past, then go back to their spot. Someone marked `blocking` (an event that wants them in the way) stays put.
## With no room either side, the old rule still applies: after a moment of pushing you squeeze past.
const ASIDE_AFTER := 0.45
const ASIDE_SPEED := 44.0
var aside: Array = []     # {"who", "map", "home", "spot", "phase": out / wait / back, "t"}

func _ask_aside(q: Dictionary, push: Vector2) -> void:
	if q.get("blocking", false) or q.get("moving", false) or (q.get("path") != null and not q.path.is_empty()):
		return
	if q.get("goal") != null or q.get("role", "") == "patrol":
		return
	for a in aside:
		if is_same(a.who, q): return
	var m: GameMap = Game.map
	var fwd := push.normalized()
	var side := Vector2(-fwd.y, fwd.x)
	# step to the side they're already leaning toward, away from the line you're walking
	if (q.pos - Game.player.pos).dot(side) < 0: side = -side
	var lvl := level_of(m, q.pos)
	for s in [side, -side]:
		for dist in [16.0, 13.0]:
			var spot: Vector2 = q.pos + s * dist
			if box_blocked(m, spot, 5, 6, lvl) or m.is_ramp(int(spot.x) / 16, int(spot.y - 4) / 16): continue
			if not box_blocked(m, q.pos + s * dist * 0.5, 5, 6, lvl):
				var crowded := false
				for o in people_here():
					if not is_same(o, q) and o.pos.distance_to(spot) < 10.0: crowded = true
				if crowded: continue
				aside.append({"who": q, "map": m.id, "home": q.pos, "spot": spot, "phase": "out", "t": 0.0})
				return

func update_aside(dt: float) -> void:
	var p: Dictionary = Game.player
	for a in aside.duplicate():
		var q: Dictionary = a.who
		# gone, or off about their own business again: let them be
		if a.map != Game.map.id or (q.has("map") and q.map != a.map) or (q.get("path") != null and not q.path.is_empty()) or q.get("goal") != null:
			if a.map != Game.map.id and a.phase != "back": q.pos = a.home
			aside.erase(a)
			continue
		var goal: Vector2 = a.spot if a.phase != "back" else a.home
		if a.phase == "wait":
			q.moving = false
			q.frame = 0
			var dv: Vector2 = p.pos - q.pos
			q.dir = ("left" if dv.x < 0 else "right") if absf(dv.x) > absf(dv.y) else ("up" if dv.y < 0 else "down")
			a.t = float(a.t) + dt if p.pos.distance_to(a.home) > 26.0 else 0.0
			if float(a.t) > 1.2:
				a.phase = "back"
			continue
		# walking back: wait if you're standing on their spot
		if a.phase == "back" and p.pos.distance_to(a.home) < 12.0:
			q.moving = false
			continue
		var d: Vector2 = goal - q.pos
		var sp := ASIDE_SPEED * dt
		if d.length() <= sp:
			q.pos = goal
			q.moving = false
			q.frame = 0
			if a.phase == "out":
				a.phase = "wait"
			else:
				if q.has("entry") and q.entry is Array and q.entry.size() > 4: q.dir = q.entry[4]
				aside.erase(a)
			continue
		q.pos += d.normalized() * sp
		q.dir = ("left" if d.x < 0 else "right") if absf(d.x) > absf(d.y) else ("up" if d.y < 0 else "down")
		q.walk_t = float(q.get("walk_t", 0.0)) + dt
		q.frame = int(q.walk_t / 0.11) % 6
		q.moving = true

## Someone stepping aside right now (for tests and drawing).
func is_aside(q: Dictionary) -> bool:
	for a in aside:
		if is_same(a.who, q): return true
	return false

func update_player(dt: float) -> void:
	var p: Dictionary = Game.player
	p.iframes = max(0.0, p.iframes - dt)
	p.hurt_t = float(p.get("hurt_t", 9.0)) + dt
	p.pick_t = float(p.get("pick_t", 9.0)) + dt
	if p.kb != Vector2.ZERO:
		move_entity(p, p.kb * dt, 5, 6)
		p.kb *= 0.85
		if p.kb.length() < 5:
			p.kb = Vector2.ZERO
	if p.has("sit"):      # sitting: stay put until you move
		if Keys.move_dir() + test_input != Vector2.ZERO or p.get("hurt_t", 9.0) < 0.1: stand_up()
		else: return
	if p.has("sled") and Winter.sled_step(self, p, dt): return      # Dec 13: gliding on a sled
	if p.swing != null:
		p.swing.t += dt
		if not p.swing.applied and p.swing.t >= p.swing.dur * float(p.swing.get("at", 0.45)):
			p.swing.applied = true
			p.swing.apply.call()
		if p.swing != null and p.swing.t >= p.swing.dur:
			p.swing = null
		return
	var dir := Vector2.ZERO
	dir = Keys.move_dir()
	dir += test_input
	dir = dir.clamp(Vector2(-1, -1), Vector2(1, 1))
	# sprint (Shift), crouch (Ctrl), grabbed by a Crawler, dash
	var gfx: Dictionary = Game.gear_total().fx
	# Dec 7: hold to run, or (Settings) press once to start running and again to walk
	var sprint_key: bool = Keys.held("sprint") or test_sprint
	if str(Game.settings.get("run_mode", "hold")) == "toggle":
		sprint_key = run_on or test_sprint
		if Game.state.energy <= 0: run_on = false
	var crouch_key: bool = Keys.held("crouch") or test_crouch
	p.crouching = crouch_key and not sprint_key
	var broken: bool = Game.conditions().has("fracture") and Game.buff("painkillers") <= 0
	p.sprinting = sprint_key and dir != Vector2.ZERO and Game.state.energy > 0 and float(p.get("grab", 0.0)) <= 0 and not broken
	update_bleeding(dt)
	Detector.tick(dt)
	if float(p.get("roll_t", 0.0)) > 0:
		# fast at the start, easing off: distance covered is roll_dist * f(progress), f(u) = u * (1.6 - 0.6u)
		var rs: float = Balance.movement.roll_sec
		var u0: float = clampf(1.0 - float(p.roll_t) / rs, 0.0, 1.0)
		p.roll_t = float(p.roll_t) - dt
		var u1: float = clampf(1.0 - float(p.roll_t) / rs, 0.0, 1.0)
		var trail: Array = p.get("roll_trail", [])
		trail.push_front(p.pos)
		if trail.size() > 6: trail.pop_back()
		p.roll_trail = trail
		move_entity(p, p.roll_v * rs * (u1 * (1.6 - 0.6 * u1) - u0 * (1.6 - 0.6 * u0)), 5, 6)
		if float(p.roll_t) <= 0.0:
			p.roll_trail = []
			if fx_on(): burst(p.pos + Vector2(0, -1), Color(0.75, 0.68, 0.55), 4)
		return
	if float(p.get("dash_t", 0.0)) > 0:
		p.dash_t = float(p.dash_t) - dt
		move_entity(p, p.dash_v * dt, 5, 6)
		return
	if float(p.get("grab", 0.0)) > 0:
		dir = Vector2.ZERO
	if Game.fishing != null:
		if dir != Vector2.ZERO and Game.fishing.phase != "mini":
			Game.fishing = null
			Game.toast("You reel the line back in.")
		else:
			return
	if Game.charge != null:
		dir = Vector2.ZERO
	if dir != Vector2.ZERO:
		var sp: float = Game.player_speed() * cb.speed_mult()
		if p.sprinting:
			sp *= Balance.movement.sprint_mult * (1.0 + float(gfx.get("sprint_speed", 0.0)))
			p.sprint_t = float(p.get("sprint_t", 0.0)) + dt
			var free: bool = gfx.has("free_sprint") and float(p.sprint_t) <= float(gfx.free_sprint)
			if not free:
				var cost: float = Balance.movement.sprint_energy_per_sec * (1.0 + float(gfx.get("sprint_cost", 0.0))) * (1.0 - float(gfx.get("sprint_duration", 0.0))) * clampf(1.0 - Game.gear_total().regen, 0.3, 2.0)
				Game.state.energy = maxf(0.0, Game.state.energy - cost * dt)
			Game.state.stats.sprint_px = float(Game.state.stats.get("sprint_px", 0.0)) + sp * dt
			if gfx.get("sprint_bash", false):
				for e in Game.enemies:
					if e.pos.distance_to(p.pos) < 14.0 and e.state != "down": cb.knock_down(e, 1.2)
		else:
			p.sprint_t = 0.0
		if p.crouching:
			sp *= Balance.movement.crouch_mult
		move_entity(p, dir.normalized() * sp * dt, 5, 6)
		p.dust_t = float(p.get("dust_t", 0.0)) - dt
		if p.dust_t <= 0 and fx_on() and Game.map.outdoor:
			p.dust_t = 0.28
			var ft := str(Game.map.tile_at(int(p.pos.x) / 16, int(p.pos.y - 2) / 16))
			if ft.begins_with("dirt") or ft.begins_with("road") or ft.begins_with("sand"): dust(p.pos)
		if dir.x != 0: p.dir = "left" if dir.x < 0 else "right"
		elif dir.y != 0: p.dir = "up" if dir.y < 0 else "down"
		p.walk_t += dt
		var fr0: int = int(p.frame)
		p.frame = int(p.walk_t / 0.1) % 6
		p.moving = true
		if p.frame != fr0 and (p.frame == 0 or p.frame == 3): _footstep()
	else:
		p.frame = 0
		p.walk_t = 0.0
		p.moving = false
	# doors, map edges and ladders
	var pt := player_tile()
	var tk := GameMap.k(pt.x, pt.y)
	if Game.last_warp_tile != "" and Game.last_warp_tile != tk:
		Game.last_warp_tile = ""
	if Game.last_warp_tile == "":
		for w in Game.map.warps:
			if pt.x >= w.x and pt.x < w.x + w.w and pt.y >= w.y and pt.y < w.y + w.h:
				if w.has("requires") and not Game.state.flags.get(w.requires, false) and w.has("key") and Game.count_item(w.key) > 0:
					Game.state.flags[w.requires] = true
					Sfx.play("unlock")
					Game.toast("You swipe the %s. The light turns green." % Data.items[w.key].name, w.key, "gold")
				if w.has("requires") and not Game.state.flags.get(w.requires, false):
					Game.last_warp_tile = tk
					var st = Game.map.structure_at(w.x, w.y)
					Game.ui.say("", str(w.get("locked_text", st.get("locked_text", "It's locked.") if st != null else "It's locked.")))
					break
				if w.has("hours") and (int(Game.state.time) < int(w.hours[0]) or int(Game.state.time) >= int(w.hours[1])):
					Game.last_warp_tile = tk
					Game.ui.say("", str(w.get("closed_text", "The door's locked.")))
					return
				if w.has("shop") and not Game.shop_door_open(w.shop):
					Game.last_warp_tile = tk
					Game.ui.say("", Game.shop_closed_text(w.shop))
					return
				# a door into or out of a building only (Dec 7, Daniel: it played walking from the farm to town):
				# never between two outdoor maps, never the mine
				var dest = Game.maps.get(w.to)
				var dest_inside: bool = dest != null and not dest.outdoor and not dest.mine
				if w.to != "mine" and not Game.map.mine and (dest_inside or not Game.map.outdoor): Sfx.play("door")
				if w.to == "mine":
					Game.change_map("mine", 0, 0, "down", {"floor": w.get("floor", 1)})
				else:
					Game.change_map(w.to, w.tx, w.ty, w.dir)
				return
		var o = Game.map.objects.get(tk)
		if o != null and o.type == "ladder_down":
			Game.change_map("mine", 0, 0, "down", {"floor": Game.map.floor_n + 1})

## Dec 7: footsteps (Daniel's recordings), every other walk frame, a little louder when sprinting. The ground
## decides the sound (Sfx.step finds the recordings, step_<surface>_<walk|run>_NN):
##   winter outdoors: soft snow, packed snow on roads and paving
##   rain: mud on bare ground, splashing elsewhere
##   grass: grass, or the rustle of tall grass when you're in it (Dec 7); crunching leaves in autumn
##   roads, paving and stone paths: rock; dirt, tilled ground and gravel: gravel; beaches: sand; mines: rock
##   bridges and plank floors: wood; lab floors: metal; concrete: rock; other hard floors indoors: tile; carpet: quiet
const HARD_GROUND := ["road", "pave", "sidewalk", "bridge", "floor_concrete"]
const ROCK_GROUND := ["road", "pave", "sidewalk", "stone_path", "stone", "rock"]
const GRAVEL_GROUND := ["dirt", "gravel", "floor_gravel", "path"]
const WILD_MAPS := ["riverlands", "mountain", "coast", "hollow", "highlands"]
func step_surface() -> String:
	var m: GameMap = Game.map
	if m == null: return ""
	var pt := player_tile()
	var tl := str(m.tile_at(pt.x, pt.y))
	if tl == "water": return "snow_hard" if Climate.is_ice(m, pt.x, pt.y) else ""
	if m.mine: return "rock"
	if m.outdoor and TallGrass.is_grass(m, pt.x, pt.y): return "tallgrass"      # Dec 7: rustling through tall grass
	if m.outdoor:
		if tl == "bridge" and Game.season() != "winter": return "wood"      # bridges, the pier and docks
		if Game.season() == "winter": return "snow_hard" if HARD_GROUND.has(tl) else "snow"
		var bare: bool = GRAVEL_GROUND.has(tl) or tl.begins_with("soil")
		if str(Game.state.get("weather", "")) in ["rain", "storm"]: return "mud" if bare else "water"
		if tl == "sand": return "sand"
		if ROCK_GROUND.has(tl): return "rock"
		if bare: return "gravel"
		if tl.begins_with("grass") or tl == "":
			if Game.season() == "autumn": return "leaves"
			return "grass"
		return "gravel"
	if tl in ["floor", "floor_oak"] or tl.contains("wood"): return "wood"
	if tl == "floor_carpet": return ""
	if tl == "floor_gravel": return "gravel"
	if tl == "floor_lab": return "metal"
	if tl == "floor_concrete": return "rock"
	if tl.begins_with("floor"): return "tile"      # tile and the room builder's other floors
	return ""

func _footstep() -> void:
	var sf := step_surface()
	if sf != "": Sfx.step(sf, Game.player.get("sprinting", false))
	if not Game.player.get("sled", false): Prints.add(Game.player.pos, str(Game.player.get("dir", "down")), sf)      # Dec 13: boot prints

var run_on := false      # Dec 7: running in toggle mode
## Tests set these to walk, sprint and crouch without a keyboard.
var test_input := Vector2.ZERO
var test_sprint := false
var test_crouch := false

## Searching a container or wreck: loot depends on what kind of place it is.
## Wrecks and suitcases are worth checking again after a week.
func search(o: Dictionary, tags: Array, what: String, quality := 0.0, rolls := [1, 3]) -> void:
	var day := int(Game.state.day)
	var last := int(o.get("searched", -99))
	var at: Vector2 = Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 12)
	# quest items for an active contract wait here whether or not it was searched this week
	var quest_item := Game.contract_find(Game.map.id, o)
	if quest_item != "":
		Game.give_or_drop(quest_item, at)
		Game.toast("You found %s!" % Data.items[quest_item].name, quest_item, "gold")
		Sfx.play("pickup")
		Game.check_contracts()
	if day - last < Balance.loot.respawn_days:
		if quest_item == "":
			Game.toast("You already searched %s. Maybe in a few days." % what, "", "warn")
		return
	o.searched = day
	var ty := str(o.type)
	for word in ["desk", "dresser", "cabinet", "drawer", "locker", "filing", "medicine", "toolbox", "fridge", "shelf"]:
		if word in ty:
			Sfx.play("drawer")      # a drawer or door pulled open
			break
	if ty in ["tent", "army_tent", "medical_tent", "loot_bag", "suitcase", "backpack"]: Sfx.play("zipper")
	if o.type in ["car_wreck", "police_car"]:
		if not (Game.state.stats.get("wrecks") is Dictionary): Game.state.stats.wrecks = {}
		Game.state.stats.wrecks["%s:%d,%d" % [Game.map.id, int(o.x), int(o.y)]] = true
	var got := Arsenal.roll_loot(tags, Game.rng, Game.rng.randi_range(int(rolls[0]), int(rolls[1])), quality,
		float(Balance.loot.search_empty_chance), float(Balance.loot.search_amount_mult))
	for extra in Game.contract_collect_roll(tags):
		got.append([extra, 1])
	var relic := Relics.roll_search(tags, Game.rng)      # now and then a relic from that kind of place
	if relic != "": got.append([relic, 1])
	# the medevac crash: a very small chance of an antiviral in the medical supplies
	if o.type in ["medical_tent", "heli_wreck"] and Game.rng.randf() < float(Balance.injuries.antiviral_find):
		got.append(["antiviral", 1])
	if got.is_empty():
		Game.toast("You search %s. Nothing useful." % what)
	else:
		Game.toast("You search %s." % what)
	for g in got:
		spawn_drop(g[0], int(g[1]), at)
	Sfx.play("pick")
	cb.alert(Game.player.pos, 2 * 16.0)

# ================================================================ things from the item sheet
## Stations, machines, producers, fruit trees, crab pots, the decoy radio and decorations.
func interact_catalog(o: Dictionary, def: Dictionary) -> void:
	var sel = Game.selected_stack()
	if def.has("station"):
		if def.get("machine", false) and (o.get("job") != null or (sel != null and not Game.machine_recipe_for(o.type, sel.id).is_empty())):
			interact_machine(o)
			return
		if o.type == "anvil":
			Game.ui.open("anvil")
			return
		Game.ui.open("craft", {"station": def.station})
		return
	if def.get("machine", false):
		interact_machine(o)
		return
	if def.has("producer"):
		if o.type == "well":
			Game.state.can_water = Game.can_capacity()
			if Game.can_fit("dirty_water", 1): Game.add_item("dirty_water", 1)
			Sfx.play("water")
			Game.toast("You draw water from the well. Watering can refilled.", "dirty_water")
			return
		if o.get("ready", "") != "":
			var item: String = o.ready
			if not Game.can_fit(item, 1):
				Game.toast("Your inventory is full.", "", "warn")
				return
			Game.add_item(item, 1)
			if o.type == "bee_house" and Game.rng.randf() < 0.3: Game.add_item("beeswax", 1)
			o.ready = ""
			Sfx.play("pickup")
		else:
			Game.toast("%s: nothing ready yet. It makes %s every %d day%s." % [def.name, Data.items[def.producer[0]].name, int(def.producer[1]), "" if int(def.producer[1]) == 1 else "s"], o.type)
		return
	if o.type == "fruit_tree":
		var fr: String = o.get("fruit", "apple")
		if int(o.get("fruit_n", 0)) > 0:
			var n := int(o.fruit_n)
			Game.add_item(fr, n)
			o.fruit_n = 0
			Game.add_xp("foraging", 5)
			Sfx.play("pickup")
		else:
			var left: int = Balance.trees.grow_days - int(o.get("age", 0))
			Game.toast(("%s tree: %d more days to grow." % [Data.items[fr].name, left]) if left > 0 else "%s tree: no fruit right now. It fruits in %s." % [Data.items[fr].name, ", ".join(Data.items[fr].sheet.tree.seasons)], fr)
		return
	if def.get("crab_pot", false):
		if o.get("catch", "") != "":
			Game.add_item(o.catch, 1)
			o.catch = ""
			Sfx.play("catch")
		elif not o.get("bait", false):
			if Game.remove_item("bait", 1) or Game.remove_item("premium_bait", 1):
				o.bait = true
				Game.toast("Baited the crab pot. Check it tomorrow.", "bait")
			else:
				Game.toast("The crab pot needs bait.", "bait", "warn")
		else:
			Game.toast("The crab pot is baited. Check it tomorrow morning.", "crab_pot")
		return
	if def.get("decoy", false):
		cb.alert(Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 8), 24 * 16.0, true)
		Game.toast("The radio crackles to life. Anything nearby will come to it.", o.type)
		Sfx.play("zap")
		return
	Game.ui.say("", Describe.line(o, def) + ((" (" + str(def.todo) + ")") if def.has("todo") else ""))

static func _compass(v: Vector2) -> String:
	var a := fposmod(rad_to_deg(v.angle()) + 90.0, 360.0)      # 0 = north (up)
	return ["to the north", "to the northeast", "to the east", "to the southeast", "to the south", "to the southwest", "to the west", "to the northwest"][int(round(a / 45.0)) % 8]

## Tools from the item sheet.
func use_gadget(id: String, t: Vector2i) -> void:
	var m: GameMap = Game.map
	if id in ["shears", "milk_pail"]:
		var an = animal_in_front()
		if an == null:
			Game.toast("Face a %s and use the %s." % ["sheep" if id == "shears" else "cow or goat", Data.items[id].name], id)
			return
		var err := Game.collect_from_animal(an, id)
		if err != "":
			Game.toast(err, id, "warn")
		else:
			Sfx.play("pickup")
		return
	match id:
		"metal_detector":
			var n := Detector.nearest(m, Game.player.pos / 16.0) if Detector.MAPS.has(m.id) else {}
			if not Detector.MAPS.has(m.id): Game.toast("Nothing but interference here. Try the farm, the Ridge, the districts or the coast.", id, "warn")
			elif n.is_empty() or float(n.d) > Detector.RANGE: Game.toast("Static. Nothing buried close by. Walk around with it in your hand and listen for beeps.", id)
			else: Game.toast("Beep... beep. Something's buried %s, about %d steps away." % [_compass(Vector2(int(n.x), int(n.y)) - Game.player.pos / 16.0), maxi(1, int(round(float(n.d))))], id)
		"toolbox":
			var tobj = m.get_obj(t.x, t.y)
			if tobj != null and tobj.type == "part": tobj = m.get_obj(GameMap.unk(tobj.of).x, GameMap.unk(tobj.of).y)
			Repairs.use_toolbox(tobj)
		"builders_hammer":
			var o = m.get_obj(t.x, t.y)
			if o != null and Data.obj_defs.get(o.type, {}).get("barrier", false) and Game.barrier_damaged(o):
				interact_barrier(o)
				return
			for g in Data.geode_tables:
				if Game.count_item(g) > 0:
					var res: Dictionary = Game.crack_geode(g, true)
					if res.has("id"): Game.toast("Cracked the %s: %d %s!" % [Data.items[g].name, int(res.qty), Data.items[res.id].name], res.id, "gold")
					return
			Game.toast("Point it at a damaged barrier to repair it, or carry an Unusual Stone to crack.", id)
		"gold_pan":
			if m.tile_at(t.x, t.y) != "water" or m.fish_zone != "river":
				Game.toast("Pan in a river.", id, "warn")
				return
			if Game.state.energy < 3:
				Game.toast("You're too tired.", "", "bad")
				return
			Game.state.energy -= 3
			var r := Game.rng.randf()
			var got := ""
			if r < 0.25: got = "copper_ore"
			elif r < 0.4: got = "quartz"
			elif r < 0.5: got = "iron_ore"
			elif r < 0.56: got = "gold_ore"
			elif r < 0.62: got = ["amethyst", "topaz", "garnet"][Game.rng.randi() % 3]
			elif r < 0.68: got = "sand"
			splash(t)
			Sfx.play("water")
			if got == "": Game.toast("Just silt this time.")
			else: Game.add_item(got, 1)
		"seed_spreader":
			var seed_id := ""
			for st in Game.inv():
				if st != null and Data.items[st.id].cat == "seed":
					seed_id = st.id
					break
			if seed_id == "":
				Game.toast("Carry some seeds to spread.", id, "warn")
				return
			var n := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if Game.count_item(seed_id) <= 0: break
					var tt := Vector2i(t.x + dx, t.y + dy)
					var sl = m.soil.get(GameMap.k(tt.x, tt.y))
					if sl != null and sl.crop == null:
						plant_at(tt, seed_id)
						n += 1
			if n == 0: Game.toast("Point it at tilled, empty soil.", id, "warn")
		"flashlight":
			Game.toast("The flashlight lights your way while you hold it.", id)
		_:
			var it: Dictionary = Data.items[id]
			Game.ui.say("", "%s: %s.%s" % [it.name, it.desc, (" (" + str(it.todo) + ")") if it.has("todo") else ""])

## Traps and alarms: the infected set them off by walking over them.
func update_traps(dt: float) -> void:
	var m: GameMap = Game.map
	for e in Game.enemies.duplicate():
		if not Game.enemies.has(e): continue
		var tx := int(e.pos.x) >> 4
		var ty := int(e.pos.y - 4) >> 4
		var o = m.get_obj(tx, ty)
		if o == null: continue
		var def: Dictionary = Data.obj_defs.get(o.type, {})
		if def.has("trap"):
			var tr: Array = def.trap
			if bool(tr[2]):   # mines go off once
				m.remove_obj(tx, ty)
				if o.type == "nail_mine":
					for e2 in Game.enemies.duplicate():
						if e2.pos.distance_to(e.pos) < 40: cb.damage(e2, float(tr[0]), (e2.pos - e.pos).normalized() * 60, {"kind": "blast"}); cb.add_dot(e2, "bleed", [5, 4])
					Sfx.play("boom")
				else:
					cb.explode(e.pos, 4.0, float(tr[0]), {})
				continue
			o.cd = maxf(0.0, float(o.get("cd", 0.0)) - dt)
			if float(o.cd) <= 0:
				o.cd = 1.0
				cb.damage(e, float(tr[0]), Vector2.ZERO, {"kind": "trap"})
				if float(tr[1]) > 0 and Game.enemies.has(e): e.pin = float(tr[1])
				if Game.enemies.has(e): e.slow = 2.0
		elif def.get("alarm", false) and float(o.get("rang", -99.0)) < Time.get_ticks_msec() / 1000.0 - 20.0:
			o.rang = Time.get_ticks_msec() / 1000.0
			Game.toast("Something rattles the %s!" % def.name.to_lower(), o.type, "warn")
			Sfx.play("pick")

## Dodge roll (Nov 30): a quick low dive the way you're moving (or facing, standing still). Costs a little energy;
## bites, blows, shots and blasts miss you while you're in it, and a Crawler can't grab you.
func roll() -> void:
	var p: Dictionary = Game.player
	if float(p.get("roll_t", 0.0)) > 0 or float(p.get("roll_cd", 0.0)) > 0 or not can_act():
		return
	if float(p.get("grab", 0.0)) > 0 or Game.fishing != null or Game.charge != null or p.get("swing") != null or float(p.get("dash_t", 0.0)) > 0:
		return
	if Game.conditions().has("fracture") and Game.buff("painkillers") <= 0:
		Game.toast("Not with a broken limb.", "", "warn")
		return
	var cost: float = Balance.movement.roll_energy
	if float(Game.state.energy) < cost:
		Game.toast("Too tired to roll.", "ui:sym_bolt", "warn")
		Sfx.play("error")
		return
	Game.state.energy = float(Game.state.energy) - cost
	if randf() < 0.6: Sfx.voice("effort")      # Dec 7
	var d: Vector2 = (Keys.move_dir() + test_input).clamp(Vector2(-1, -1), Vector2(1, 1))
	if d == Vector2.ZERO: d = Vector2(DIRS[p.dir])
	d = d.normalized()
	if absf(d.x) >= absf(d.y): p.dir = "right" if d.x > 0 else "left"
	else: p.dir = "down" if d.y > 0 else "up"
	p.roll_t = Balance.movement.roll_sec
	p.roll_v = d * Balance.movement.roll_dist / Balance.movement.roll_sec
	p.roll_cd = Balance.movement.roll_sec + Balance.movement.roll_cooldown
	p.roll_dodged = false
	p.roll_trail = []
	p.iframes = maxf(float(p.iframes), Balance.movement.roll_sec)
	Sfx.play("swing")
	if fx_on(): burst(p.pos + Vector2(0, -1), Color(0.75, 0.68, 0.55), 5)

## Double-tap Shift: a quick burst, if your shoes allow it.
func dash() -> void:
	var p: Dictionary = Game.player
	var gfx: Dictionary = Game.gear_total().fx
	if not gfx.has("dash") or float(p.get("dash_cd", 0.0)) > 0 or not can_act():
		return
	p.dash_cd = float(gfx.dash)
	p.dash_t = Balance.movement.dash_sec
	p.dash_v = Vector2(DIRS[p.dir]) * Balance.movement.dash_speed
	p.iframes = maxf(p.iframes, 0.25)

# ================================================================ combat
## Old-style hit used by a few tests: the nearest infected in front takes damage.
func hit_enemies_in_front(damage: int, knock: float) -> int:
	var n := 0
	for e in cb.melee_targets(20.0, Balance.weapons.cone, 1, Vector2(DIRS[Game.player.dir])):
		cb.damage(e, damage, Vector2(DIRS[Game.player.dir]) * Balance.combat.knockback * knock * 2.2, {"stun": 0.38})
		n += 1
	return n

func kill_enemy(e: Dictionary) -> void:
	var d: Dictionary = Data.enemies[e.type]
	Game.enemies.erase(e)
	burst(e.pos + Vector2(0, -8), Gore.blood(e), 12)
	Gore.on_kill(e)      # Dec 8: the body and a pool of blood stay a while
	if e.has("radio_id"): Radio.on_kill(e, self)      # one of the radio's horde (Dec 2)
	if d.get("nest", false):
		nest_destroyed(e)
		return
	if d.get("human", false): Sfx.voice("pain", Infected.raider_voice(e))      # Dec 7
	elif not d.get("nest", false): Sfx.zombie("dead", e.pos, e)
	if d.get("human", false):
		raider_down(e, d)
		return
	if e.type == "boss_foreman":
		DeepMine.foreman_down(e.pos, self)
	if d.get("burst", false): MineFolk.burst(e, self)      # Dec 7: a Bloater bursts
	for dr in d.drops:
		var ch: float = float(dr[1]) * (float(Balance.loot.kill_common_mult) if dr[0] in ["cloth", "scrap"] else 1.0)
		if Game.rng.randf() < ch:
			spawn_drop(dr[0], 1, e.pos + Vector2(0, -6))
	# drops from the item sheet (every infected, then this type)
	for dr in Data.enemy_drops.get("*", []) + Data.enemy_drops.get(e.type, []):
		if Game.rng.randf() < float(dr[1]):
			spawn_drop(dr[0], 1, e.pos + Vector2(0, -6))
	# rare weapon and gear drops from the spreadsheets
	for dr in Data.rare_drops.get(e.type, []):
		if Game.rng.randf() < float(dr[1]):
			spawn_drop(dr[0], 1, e.pos + Vector2(0, -6))
			Game.toast("Rare drop: %s!" % Data.items[dr[0]].name, dr[0], "gold")
	var pocket := Relics.roll("kill", Game.rng)      # something still in their pockets
	if pocket != "": spawn_drop(pocket, 1, e.pos + Vector2(0, -6))
	Game.add_xp("survival", d.xp)
	Game.state.stats.infected_defeated = int(Game.state.stats.infected_defeated) + 1
	Game.quest_event("kill", {"n": 1})
	Game.contract_event("kill", {"type": e.type, "stealth": e.get("stealth_killed", false)})
	if d.get("boss", false):
		Game.contract_event("boss", {"type": e.type, "at": e.pos})
	if e.get("raider", false) and Game.raid_tonight():
		Game.state.raid.killed = int(Game.state.raid.killed) + 1
	Game.check_room_cleared()

## A raider goes down: their own drops (no infected leftovers), and they count as raiders.
func raider_down(e: Dictionary, d: Dictionary) -> void:
	for dr in d.drops:
		if Game.rng.randf() < float(dr[1]):
			spawn_drop(dr[0], 1, e.pos + Vector2(0, -6))
	for dr in Data.rare_drops.get(e.type, []):
		if Game.rng.randf() < float(dr[1]):
			spawn_drop(dr[0], 1, e.pos + Vector2(0, -6))
			Game.toast("Rare drop: %s!" % Data.items[dr[0]].name, dr[0], "gold")
	Game.add_xp("survival", d.xp)
	Game.state.stats.raiders_defeated = int(Game.state.stats.get("raiders_defeated", 0)) + 1
	Game.check_room_cleared()
	Game.contract_event("kill", {"type": e.type, "stealth": e.get("stealth_killed", false)})
	if d.get("boss", false):
		Game.contract_event("boss", {"type": e.type, "at": e.pos})

## The nest falls apart: a cache of what the infected dragged in, and the area goes quiet.
func nest_destroyed(e: Dictionary) -> void:
	var H: Dictionary = Balance.hordes
	var N: Dictionary = Hordes.NESTS[e.nest_id]
	var ghost: bool = not e.get("seen", false)
	burst(e.pos + Vector2(0, -6), Color("#2a3020"), 24)
	Game.shake = 0.3
	Sfx.play("boom")
	var got := Arsenal.roll_loot(N.tags, Game.rng, Game.rng.randi_range(int(H.cache_rolls[0]), int(H.cache_rolls[1])), float(H.cache_quality))
	for g in got:
		spawn_drop(g[0], int(g[1]), e.pos + Vector2(0, -4))
	var gold := Game.rng.randi_range(int(H.cache_gold[0]), int(H.cache_gold[1]))
	Game.state.money = int(Game.state.money) + gold
	Game.toast("The nest collapses. In the junk: %d gold and whatever they dragged in.%s" % [gold, " Not one of them saw you." if ghost else ""], "", "gold")
	Game.add_xp("survival", int(Data.enemies[e.type].xp))
	Game.state.stats.infected_defeated = int(Game.state.stats.infected_defeated) + 1
	Game.contract_event("kill", {"type": e.type})
	Game.clear_nest(e.nest_id, ghost)

func spawn_enemy(type: String, tx: int, ty: int, opts := {}) -> Dictionary:
	return inf.spawn(type, tx, ty, opts)

## Bleeding costs 1 health every few seconds, and the lost blood lowers max health for a while.
var _bleed_t := 0.0
func update_bleeding(dt: float) -> void:
	var c := Game.conditions()
	if not c.has("bleed"):
		return
	_bleed_t += dt
	if _bleed_t < float(Balance.injuries.bleed_tick_sec):
		return
	_bleed_t = 0.0
	Game.state.health = maxf(0.0, float(Game.state.health) - 1.0)
	c.blood_loss = min(int(Balance.injuries.blood_loss_cap), int(c.get("blood_loss", 0)) + 1)
	Game.state.health = minf(float(Game.state.health), Game.max_health())
	Game.particles.append({"pos": Game.player.pos + Vector2(Game.rng.randf_range(-3, 3), -8), "vel": Vector2(0, 20), "t": 0.6, "color": Color("#a82020"), "g": 60.0})
	if Game.state.health <= 0:
		Game.collapse("bleeding")

func spawn_map_enemies() -> void:
	var m: GameMap = Game.map
	if m.mine:
		if m.has_meta("camp_note") and str(m.get_meta("camp_note")) != "": Game.toast(str(m.get_meta("camp_note")), "", "warn")      # Dec 7
		if m.get_meta("pitch_dark", false):      # Dec 7
			Game.toast("Pitch dark down here." if MineLights.has_light() else "Pitch dark down here. A flashlight or a lamp on your hat would help.", "", "warn")
		for s in m.spawns:
			var en := spawn_enemy(s.type, s.x, s.y, {"hp_mult": float(s.get("power", 1.0))})
			if s.has("power"):      # deeper bands: tougher, and tinted so they look different
				en.dmg_mult = float(s.power)
				if s.has("tint"): en.tint = str(s.tint)
	if m.id == "mountain" and int(Game.state.time) >= 1200:
		spawn_night_infected()
	if not m.foes.is_empty() and not FestGames.swept(m):      # Dec 12: Cedar Hollow is swept on Hollow Night
		spawn_district_foes(m)
	Radio.spawn_on_map(m, self)      # a horde or a cache the radio told you about (Dec 2)
	Story.on_enter(m)      # Dec 7: Dutch at Dry Creek's gate; Dry Creek empties once Duncan goes home

## Districts: infected roam outside (more after 8 pm) and wait inside buildings.
## They come back each time you walk in, like the mine.
func spawn_district_foes(m: GameMap) -> void:
	var F: Dictionary = m.foes
	if F.has("spots"):
		var pt := player_tile()
		for sp in F.spots:
			if Vector2(sp - pt).length() < 4.5:
				continue   # nothing right inside the door: you get a moment to look around
			if Game.rng.randf() < float(F.chance):
				spawn_enemy(pick_foe(F.table), sp.x, sp.y, {"asleep": Game.rng.randf() < float(F.asleep)})
		spawn_bosses(m)
		if Halvorsen.LAB_MAPS.has(m.id) and Game.contract_state().active.has("clean_room_3"):
			spawn_lockdown(m)
		return
	spawn_roamers(m, Game.rng.randi_range(int(F.day[0]), int(F.day[1])), F.table, float(F.asleep))
	spawn_bosses(m)
	spawn_nests(m)
	for f in F.get("fixed", []):
		if Game.rng.randf() < float(f.chance):
			var t := free_tile_near(m, int(f.x), int(f.y))
			if t.x >= 0 and Vector2(t - player_tile()).length() >= 13.0:
				spawn_enemy(f.type, t.x, t.y, {"asleep": Game.rng.randf() < 0.3})
	Outpost.spawn(self, m)      # Dec 13: the army outpost's garrison, asleep behind its gate
	if int(Game.state.time) >= 1200:
		spawn_night_infected()

## Horde nests: the nest and its sleeping horde, unless it was destroyed recently.
func spawn_nests(m: GameMap) -> void:
	var H: Dictionary = Balance.hordes
	for id in Hordes.at_map(m.id):
		if not Game.nest_active(id) or Game.enemies.any(func(o): return o.get("nest_id", "") == id):
			continue
		var N: Dictionary = Hordes.NESTS[id]
		var nt := m.dt(int(N.at[0]), int(N.at[1]))
		var t := free_tile_near(m, nt.x, nt.y)
		if t.x < 0: continue
		var nest := spawn_enemy("horde_nest", t.x, t.y)
		nest.nest_id = id
		var want := Game.rng.randi_range(int(H.horde[0]), int(H.horde[1]))
		var placed := 0
		var r: int = int(H.radius)
		for tries in 200:
			if placed >= want: break
			var x := t.x + Game.rng.randi_range(-r, r)
			var y := t.y + Game.rng.randi_range(-r, r)
			if Vector2i(x, y) == t or Vector2(x - t.x, y - t.y).length() < 1.5: continue
			if not m.tile_free(x, y) or Vector2(Vector2i(x, y) - player_tile()).length() < 10.0: continue
			var z := spawn_enemy(pick_foe(N.table), x, y, {"asleep": Game.rng.randf() < float(H.asleep)})
			z.nest_id = id
			placed += 1

## Lab 6 lockdown: the containment cells are open and everything inside hunts you.
func spawn_lockdown(m: GameMap) -> void:
	var table := [["hazmat", 40], ["runner", 25], ["lurcher", 20], ["crawler", 15]]
	var want := 4 if m.id == "hv_vault" else 6
	var pt := player_tile()
	var placed := 0
	for tries in 300:
		if placed >= want: break
		var x := Game.rng.randi_range(1, m.w - 2)
		var y := Game.rng.randi_range(1, m.h - 2)
		if not m.tile_free(x, y) or Vector2(x - pt.x, y - pt.y).length() < 4.0: continue
		var z := spawn_enemy(pick_foe(table), x, y)
		z.hunt = true
		z.state = "chase"
		z.alert_t = 6.0
		placed += 1

## Named bosses wait at their lair while you have their contract (night-only ones after 8 pm).
func spawn_bosses(m: GameMap) -> void:
	for id in Game.contract_state().active:
		var c := Contracts.get_def(id)
		if c.get("kind", "") != "boss" or c.map != m.id: continue
		if c.get("night", false) and int(Game.state.time) < 1200: continue
		if Game.enemies.any(func(e): return e.type == c.boss): continue
		var ct := m.dt(int(c.at[0]), int(c.at[1]))
		var t := free_tile_near(m, ct.x, ct.y)
		if t.x < 0: continue
		spawn_enemy(c.boss, t.x, t.y)
		Game.toast("%s is here." % Data.enemies[c.boss].name, "", "bad")

## The Overpass: each wave comes up Elm Street from the south.
func spawn_wave(n: int, at: Vector2) -> void:
	var m: GameMap = Game.map
	var table := [["shambler", 40], ["lurcher", 20], ["runner", 15 + n * 2], ["crawler", 10], ["spitter", 5 + n]]
	if n >= 4: table.append(["riot", 10])
	if n >= 6: table.append(["brute", 4 + n])
	var count := 2 + n
	var tries := 0
	var placed := 0
	while placed < count and tries < 400:
		tries += 1
		var x := Game.rng.randi_range(22, 38)
		var y := Game.rng.randi_range(14, 24)
		if not m.tile_free(x, y) or Vector2(x * 16 + 8, y * 16 + 8).distance_to(at) < 9 * 16:
			continue
		var e := spawn_enemy(pick_foe(table), x, y)
		e.hunt = true
		e.state = "chase"
		placed += 1

func pick_foe(table: Array) -> String:
	var total := 0.0
	for t in table: total += float(t[1])
	var v := Game.rng.randf() * total
	for t in table:
		v -= float(t[1])
		if v <= 0: return t[0]
	return table[table.size() - 1][0]

func free_tile_near(m: GameMap, x: int, y: int) -> Vector2i:
	for rad in 4:
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if max(abs(dx), abs(dy)) == rad and m.tile_free(x + dx, y + dy):
					return Vector2i(x + dx, y + dy)
	return Vector2i(-1, -1)

func spawn_roamers(m: GameMap, n: int, table: Array, asleep: float) -> int:
	var pt := player_tile()
	var placed := 0
	var tries := 0
	while placed < n and tries < 400:
		tries += 1
		var x := Game.rng.randi_range(2, m.w - 3)
		var y := Game.rng.randi_range(2, m.h - 3)
		if not m.tile_free(x, y) or Vector2(x - pt.x, y - pt.y).length() < 13.0:
			continue
		spawn_enemy(pick_foe(table), x, y, {"asleep": Game.rng.randf() < asleep})
		placed += 1
	return placed

func spawn_night_infected() -> void:
	Game.mountain_night_spawned = true
	var m: GameMap = Game.map
	if FestGames.swept(m): return
	if m.foes.has("night"):
		var F: Dictionary = m.foes
		if spawn_roamers(m, Game.rng.randi_range(int(F.night[0]), int(F.night[1])), F.table, 0.0) > 0:
			Game.toast(str(F.get("night_text", "It's dark. More of them are moving in the streets.")), "", "warn")
		spawn_bosses(m)
		return
	var pt := player_tile()
	var placed := 0
	var tries := 0
	while placed < 2 and tries < 200:
		tries += 1
		var x := Game.rng.randi_range(2, m.w - 3)
		var y := Game.rng.randi_range(7, m.h - 3)
		if not m.tile_free(x, y) or abs(x - pt.x) + abs(y - pt.y) < 10:
			continue
		var r := Game.rng.randf()
		spawn_enemy("runner" if r < 0.2 else ("crawler" if r < 0.3 else ("screamer" if r < 0.36 and int(Game.state.day) > 10 else "shambler")), x, y)
		placed += 1
	if placed:
		Game.toast("Something is moving on the ridge in the dark...", "", "warn")

# ================================================================ animals and farm buildings
func animal_in_front():
	var d: Vector2i = DIRS[Game.player.dir]
	var f: Vector2 = Game.player.pos + Vector2(d.x * 13, -4 + d.y * 13)
	var best = null
	var bd := 13.0
	for a in Game.state.get("animals", []):
		var r = Game.animals_rt.get(int(a.uid))
		if r == null or r.map != Game.map.id: continue
		var dd: float = (r.pos + Vector2(0, -4)).distance_to(f)
		if dd < bd:
			bd = dd
			best = a
	return best

func interact_animal(a: Dictionary) -> void:
	var kind: String = Data.animals[a.type].name.to_lower()
	var r = Game.animals_rt.get(int(a.uid))
	if Game.pet_animal(a):
		Sfx.play("pickup")
		# (Dec 5: the floating "♥" text is gone: the font has no heart, and Game.pet_animal already shows a heart bubble)
		Game.toast("You pet %s. %s" % [a.name, {"happy": "They look delighted.", "content": "They nuzzle your hand.", "shy": "They're warming up to you.", "hungry": "They seem hungry."}[Game.animal_mood(a)]])
	else:
		var age: int = int(Game.state.day) - int(a.born)
		Game.toast("%s the %s%s. Friendship %d/1000. Mood: %s." % [a.name, kind, "" if Game.animal_mature(a) else " (still growing, day %d)" % age, int(a.friendship), Game.animal_mood(a)])

func place_building(t: Vector2i, id: String) -> void:
	var kind: String = Data.items[id].building
	var r := Game.building_rect(kind, t, Game.player.dir)
	if Game.map.id != "homestead":
		Game.toast("Build it on your farm.", id, "warn")
		return
	if not Game.building_fits(Game.map, r):
		var bsz: Array = Livestock.BUILDINGS[kind].size
		Game.toast("Not enough clear ground. The %s needs a %d by %d space with nothing on it, plus room in front of the door." % [Livestock.BUILDINGS[kind].name.to_lower(), bsz[0], bsz[1]], id, "warn")
		Sfx.play("error")
		return
	Game.remove_item(id, 1)
	Game.build_building(kind, r)
	burst(Vector2(r.get_center()) * 16, Color("#c8a070"), 16)
	Sfx.play("chop")
	Game.toast("Your %s is built! Fill the feeder inside, then buy animals from Marisol at Reyes Ranch." % Livestock.BUILDINGS[kind].name.to_lower(), id, "gold")

# ================================================================ defenses, raids, projectiles and bombs
var _def_t := 0.0
var _turrets := []
var _fences := []

func update_defenses(dt: float) -> void:
	var m: GameMap = Game.map
	_def_t -= dt
	if _def_t <= 0:
		_def_t = 0.5
		Game.compute_power(m)
		_turrets.clear()
		_fences.clear()
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			if o.type == "part": continue
			var d: Dictionary = Data.obj_defs.get(o.type, {})
			if d.get("turret", false): _turrets.append(o)
			elif d.has("electric") or d.has("barbed"): _fences.append(o)
	for o in _turrets:      # how much longer the picture stays turned to its last target
		if float(o.get("track", 0.0)) > 0.0: o.track = float(o.track) - dt
	for i in range(Game.arcs.size() - 1, -1, -1):
		Game.arcs[i].t -= dt
		if Game.arcs[i].t <= 0: Game.arcs.remove_at(i)
	if Game.enemies.is_empty():
		return
	for o in _turrets:
		var d: Dictionary = Data.obj_defs[o.type]
		o.cd = float(o.get("cd", 0.0)) - dt
		o.flash = max(0.0, float(o.get("flash", 0.0)) - dt)
		if o.cd > 0: continue
		var has_ammo: bool = int(o.get("ammo_n", 0)) > 0 if d.has("ammo") else o.get("powered", false)
		if not has_ammo or Repairs.broken(o): continue
		var muzzle := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 2)
		var best = null
		var bd: float = d.range * 16.0
		var own := Vector2i(int(o.x), int(o.y))
		for e in Game.enemies:
			var dd: float = (e.pos - Vector2(0, 10)).distance_to(muzzle)
			if dd < bd and LineOfFire.clear(Game.map, muzzle, e.pos - Vector2(0, 10), own):      # Dec 21: no shooting into rock
				bd = dd
				best = e
		if best == null: continue
		o.cd = d.rate
		o.flash = 0.08
		o.aim = (best.pos - Vector2(0, 10) - muzzle).angle()
		o.track = float(d.rate) + 0.7
		if d.has("ammo"): o.ammo_n = int(o.ammo_n) - 1
		if d.has("chain"):
			var hit := [best]
			var last: Vector2 = muzzle
			for i in int(d.chain):
				var tgt = hit[i] if i < hit.size() else null
				if tgt == null: break
				# drawn from the ball on top of the pylon; the reach is still measured from its tile
				Game.arcs.append({"a": last - Vector2(0, 24) if i == 0 else last, "b": tgt.pos - Vector2(0, 10), "t": 0.15})
				last = tgt.pos - Vector2(0, 10)
				damage_enemy(tgt, int(d.damage), Vector2.ZERO)
				var nxt = null
				var nd := 56.0
				for e2 in Game.enemies:
					if hit.has(e2): continue
					var dd2: float = e2.pos.distance_to(tgt.pos)
					if dd2 < nd:
						nd = dd2
						nxt = e2
				if nxt != null: hit.append(nxt)
			Sfx.play("zap")      # Dec 8: an arc crackles (was the old synth hit beep)
		else:
			var dir: Vector2 = Vector2.from_angle(o.aim)
			var n: int = d.get("pellets", 1)
			for i in n:
				var spread := (i - (n - 1) / 2.0) * 0.16
				Game.projectiles.append({"look": {"shotgun_turret": "pellet", "crossbow_turret": "bolt", "flame_turret": "flame"}.get(o.type, "round"), "pos": muzzle, "vel": dir.rotated(spread) * 320.0, "dmg": max(1, int(d.damage / float(n) + 0.5)) if n > 1 else int(d.damage), "life": d.range * 16.0 / 320.0 + 0.05, "kind": "round", "skip": own})
			Sfx.play("swing")

## Raiders that bump into a barrier claw at it until it breaks.
func raider_push(e: Dictionary, mv: Vector2, dt: float) -> void:
	var ahead: Vector2 = e.pos + mv.normalized() * 10 + Vector2(0, -3)
	var o = Game.map.get_obj(int(floor(ahead.x / 16)), int(floor(ahead.y / 16)))
	if o == null or not Data.obj_defs.get(o.type, {}).get("barrier", false) or o.get("broken", false):
		# slide around natural obstacles
		e.wander = mv.rotated(PI / 2 if Game.rng.randf() < 0.5 else -PI / 2)
		move_entity(e, e.wander * dt, 4, 5)
		return
	e.claw = float(e.get("claw", 0.0)) - dt
	if e.claw > 0:
		return
	e.claw = Balance.raids.live_attack_sec
	o.shake = 0.2
	Sfx.play("chop")
	var d: Dictionary = Data.obj_defs[o.type]
	if d.has("barbed"):
		damage_enemy(e, int(d.barbed), -mv.normalized() * 20)
	if Game.barrier_hit(o, Balance.raids.live_barrier_damage):
		Game.toast("The infected broke through your %s!" % d.name, "", "bad")
		burst(Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 8), Color("#8a6040"), 10)

## Electric fences shock anything that touches them while powered.
func _touch_fences(e: Dictionary, _dt: float) -> void:
	if e.get("zap", 0.0) > 0: return
	for o in _fences:
		if not Data.obj_defs[o.type].has("electric") or not o.get("powered", false) or o.get("broken", false): continue
		var c := Vector2(int(o.x) * 16 + 8, int(o.y) * 16 + 10)
		if e.pos.distance_to(c) < 15:
			e.zap = 1.0
			Game.arcs.append({"a": c + Vector2(0, -6), "b": e.pos - Vector2(0, 10), "t": 0.12})
			damage_enemy(e, int(Data.obj_defs[o.type].electric), (e.pos - c).normalized() * 40)
			return

func damage_enemy(e: Dictionary, dmg: int, push: Vector2) -> void:
	cb.damage(e, dmg, push, {"kind": "turret"})

func apply_fert(t: Vector2i, id: String) -> void:
	var sl = Game.map.soil.get(GameMap.k(t.x, t.y))
	if sl == null:
		Game.toast("Spread it on tilled soil.", id, "warn")
		return
	if sl.get("fert", "") != "":
		Game.toast("This soil is already treated.", id, "warn")
		return
	sl.fert = Data.items[id].fert
	Game.remove_item(id, 1)
	burst(Vector2(t.x * 16 + 8, t.y * 16 + 10), Color("#8a6a3a"), 6)
	Sfx.play("hoe")

## Pest Spray and Frost Cloth cover the crop in front of you and the 8 tiles around it.
func apply_spray(t: Vector2i, id: String) -> void:
	var m: GameMap = Game.map
	var kind: String = Data.items[id].spray
	var day := int(Game.state.day)
	var n := 0
	var cured := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var s = m.soil.get(GameMap.k(t.x + dx, t.y + dy))
			if s == null: continue
			n += 1
			if kind == "pest":
				s.pest_until = day + int(Balance.crop_care.pest_spray_days)
				if s.get("crop") != null and s.crop.has("pests"):
					s.crop.erase("pests")
					cured += 1
			else:
				s.frost_until = day + int(Balance.crop_care.frost_cloth_days)
	if n == 0:
		Game.toast("Use it on tilled soil or a crop.", id, "warn")
		return
	Game.remove_item(id, 1)
	burst(Vector2(t.x * 16 + 8, t.y * 16 + 8), Color("#b8e0a0") if kind == "pest" else Color("#f0f4f8"), 10)
	Sfx.play("water")
	if kind == "pest":
		Game.toast("Sprayed %d tiles%s. Pests stay off for %d days." % [n, " and cleared pests from %d crop%s" % [cured, "" if cured == 1 else "s"] if cured > 0 else "", int(Balance.crop_care.pest_spray_days)], id)
	else:
		Game.toast("Covered %d tiles. Safe from frost for %d nights." % [n, int(Balance.crop_care.frost_cloth_days)], id)

## A Raised Bed turns a 3 by 3 patch in front of you into permanent raised soil.
func make_raised_bed(t: Vector2i, id: String) -> void:
	var m: GameMap = Game.map
	if not m.farmable:
		Game.toast("Build it on your farm.", id, "warn")
		return
	var d: Vector2i = DIRS[Game.player.dir]
	var c := t + d     # centre one tile further on, so the bed starts at the tile you face
	var tiles := []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := Vector2i(c.x + dx, c.y + dy)
			var kk := GameMap.k(p.x, p.y)
			var ok: bool = m.in_bounds(p.x, p.y) and not m.solid_mask[p.y * m.w + p.x] and m.get_obj(p.x, p.y) == null and p != player_tile()
			ok = ok and (m.soil.has(kk) or Art.TILE_PROPS[m.tile_at(p.x, p.y)].get("till", false))
			if not ok:
				Game.toast("A raised bed needs a clear 3 by 3 patch of open ground in front of you.", id, "warn")
				Sfx.play("error")
				return
			tiles.append(p)
	Game.remove_item(id, 1)
	for p in tiles:
		var kk2 := GameMap.k(p.x, p.y)
		if not m.soil.has(kk2):
			m.soil[kk2] = {"w": 0, "crop": null}
		m.soil[kk2].raised = true
		m.soil[kk2].bed = GameMap.k(c.x, c.y)      # Dec 21: which bed, so two beds side by side keep their own frames
	m.soil_rev += 1
	burst(Vector2(c.x * 16 + 8, c.y * 16 + 8), Color("#8a6a40"), 14)
	Sfx.play("chop")
	Game.toast("Raised bed built. Crops here grow a little faster and can't be trampled.", id)

func place_bomb(t: Vector2i, id: String) -> void:
	var m: GameMap = Game.map
	if not m.tile_free(t.x, t.y) or player_tile() == t:
		Game.toast("Find a clear spot in front of you.", id, "warn")
		return
	Game.remove_item(id, 1)
	var type: String = Data.items[id].place
	m.add_obj(t.x, t.y, type)
	Game.bombs.append({"x": t.x, "y": t.y, "t": Balance.bombs.fuse_sec, "r": int(Data.obj_defs[type].bomb)})
	Sfx.play("pick")

func update_bombs(dt: float) -> void:
	for i in range(Game.bombs.size() - 1, -1, -1):
		var b: Dictionary = Game.bombs[i]
		b.t -= dt
		if b.t > 0: continue
		Game.bombs.remove_at(i)
		explode(b)

func explode(b: Dictionary) -> void:
	var m: GameMap = Game.map
	m.remove_obj(int(b.x), int(b.y))
	var c := Vector2(int(b.x) * 16 + 8, int(b.y) * 16 + 8)
	var r: int = b.r
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r + 1: continue
			var o = m.get_obj(int(b.x) + dx, int(b.y) + dy)
			if o != null and o.type in ["rock", "ore_rock", "geode_rock", "weeds", "twig", "stump", "boulder"]:
				break_object(o)
	for e in Game.enemies.duplicate():
		if e.pos.distance_to(c) < r * 16 + 8:
			damage_enemy(e, 60, (e.pos - c).normalized() * 90)
	if Game.player.pos.distance_to(c) < r * 16 + 4:
		Game.damage_player(Balance.bombs.player_damage, c, "blast")
	for i in 3:
		burst(c + Vector2(Game.rng.randf_range(-12, 12), Game.rng.randf_range(-12, 12)), Color("#f0a030") if i == 0 else Color("#5a5048"), 12)
	Game.shake = 0.35
	Sfx.play("break")

## Raids grow nastier as the year goes on.
func raid_type() -> String:
	var day: int = int(Game.state.day)
	var table := [["shambler", 8.0], ["lurcher", 3.0]]
	if day >= 15: table.append_array([["runner", 3.0], ["crawler", 2.0]])
	if day >= 30: table.append_array([["charred", 1.5], ["spitter", 1.5], ["brute", 0.8]])
	if day >= 60: table.append_array([["riot", 1.0], ["soldier", 1.0], ["screamer", 0.6], ["stalker", 0.8]])
	var total := 0.0
	for t in table: total += t[1]
	var r := Game.rng.randf() * total
	for t in table:
		r -= t[1]
		if r <= 0: return t[0]
	return "shambler"

func spawn_raid(n: int) -> void:
	var m: GameMap = Game.map
	var house := Vector2(14 * 16, 9 * 16)
	for st in m.structures:
		if st.kind == "farmhouse":
			house = Vector2(st.door_x * 16 + 8, (st.door_y + 1) * 16 + 12)
	var spots := []
	for x in range(1, m.w - 1):
		for y in [1, 2, m.h - 2, m.h - 3]:
			spots.append(Vector2i(x, y))
	for y in range(1, m.h - 1):
		for x in [1, 2, m.w - 2]:
			spots.append(Vector2i(x, y))
	spots.shuffle()
	var made := 0
	for t in spots:
		if made >= n: break
		if m.is_solid(t.x, t.y) or m.tile_at(t.x, t.y) == "water": continue
		if m.level(t.x, t.y) != 0 or m.is_ramp(t.x, t.y): continue      # not up on a cliff they can't get down from
		if Vector2(t * 16).distance_to(Game.player.pos) < 120: continue
		var e: Dictionary = spawn_enemy(raid_type(), t.x, t.y)
		e.raider = true
		e.goal = house
		made += 1


func interact_barrier(o: Dictionary) -> void:
	var d: Dictionary = Data.obj_defs[o.type]
	if Game.barrier_damaged(o):
		var err := Game.barrier_repair(o)
		if err == "":
			Game.toast("Repaired the %s." % d.name, o.type)
		else:
			Game.toast(err, o.type, "warn")
		return
	if d.get("gate", false):
		var pt := player_tile()
		if pt == Vector2i(int(o.x), int(o.y)):
			return
		o.open = not o.get("open", false)
		Sfx.play("door")
		if o.get("outpost", false) and o.open: Outpost.wake(self)      # Dec 13: the garrison inside
		return
	Game.toast("%s: %d/%d. Press E on damaged sections to repair them." % [d.name, int(o.hp), int(d.max_hp)], o.type)

func interact_turret(o: Dictionary) -> void:
	var d: Dictionary = Data.obj_defs[o.type]
	if Repairs.broken(o):
		Game.ui.say("", "%s: smoking and out of action since the raid. Fix it with a Toolbox: %s." % [d.name, ", ".join(Repairs.cost(o).map(func(p): return "%d %s" % [p[1], Data.items[p[0]].name]))])
		return
	if not d.has("ammo"):
		Game.ui.say("", "%s: %s Range %d tiles." % [d.name, "powered and watching the treeline." if o.get("powered", false) else "no power. Put a generator or solar panel within %d tiles." % Balance.power.radius_tiles, int(d.range)])
		return
	var ammo: String = d.ammo
	var info := "%s: %d of %d %s loaded. Range %d tiles." % [d.name, int(o.get("ammo_n", 0)), int(d.ammo_cap), Data.items[ammo].name, int(d.range)]
	if Game.count_item(ammo) > 0 and int(o.get("ammo_n", 0)) < int(d.ammo_cap):
		Game.ui.choice(d.name, info, [{"label": "Load %s (you have %d)" % [Data.items[ammo].name, Game.count_item(ammo)], "fn": func():
			var err := Game.turret_load(o)
			Game.toast(err if err != "" else "%s loaded: %d rounds." % [d.name, int(o.ammo_n)], ammo, "warn" if err != "" else "")}, {"label": "Close", "fn": func(): pass}])
	else:
		Game.ui.say("", info + ("" if Game.count_item(ammo) > 0 else " Make %s at an Ammo Bench." % Data.items[ammo].name))

func interact_machine(o: Dictionary) -> void:
	var d: Dictionary = Data.obj_defs[o.type]
	if Game.machine_ready(o):
		var j: Dictionary = o.job
		var n := Game.machine_collect(o)
		if n > 0:
			Game.toast("Collected %d %s." % [n, Data.items[j.out].name], j.out, "gold")
			Sfx.play("pickup")
		return
	if o.get("job") != null:
		Game.toast("%s: working. Ready in %s." % [d.name, Game.machine_time_left(o)], o.type)
		return
	var sel = Game.selected_stack()
	if sel != null and not Game.machine_recipe_for(o.type, sel.id).is_empty():
		var err := Game.machine_load(o, sel.id)
		if err != "":
			Game.toast(err, sel.id, "warn")
		else:
			Sfx.play("pick")
			Game.toast("%s started. Ready in %s." % [d.name, Game.machine_time_left(o)], o.type)
		return
	Game.toast("Hold %s in your hand and press E to load the %s." % [Data.machines[o.type].hint, d.name], o.type)

# ================================================================ fishing
func start_fishing_charge() -> void:
	if not can_act():
		return
	if Game.state.energy < 3:
		Game.toast("You're too exhausted to fish.", "ui:sym_bolt", "bad")
		return
	Game.fishing = {"phase": "charge", "power": 0.0, "up": true}

func release_cast() -> void:
	var f = Game.fishing
	if f == null or f.phase != "charge":
		return
	Game.state.energy = max(0.0, Game.state.energy - 3)
	var baits := ["minnows", "premium_bait", "bait"]
	if Game.map.fish_zone == "ocean": baits.push_front("shrimp_bait")      # shrimp only at the sea
	for bt in baits:
		if Game.count_item(bt) > 0:
			Game.remove_item(bt, 1)
			f.bait = true
			f.premium = bt == "premium_bait" or bt == "shrimp_bait"
			f.minnows = bt == "minnows"
			f.shrimp = bt == "shrimp_bait"
			break
	var d: Vector2i = DIRS[Game.player.dir]
	var pt := player_tile()
	var dist := 1 + int(round(f.power * 4))
	f.phase = "cast"
	f.t = 0.0
	f.tile = pt + d * dist
	f.bob = Vector2(f.tile.x * 16 + 8, f.tile.y * 16 + 8)
	Sfx.play("swing")

func update_fishing(dt: float) -> void:
	var f = Game.fishing
	if f == null:
		return
	var F: Dictionary = Balance.fishing
	match f.phase:
		"charge":
			f.power += (1.0 if f.up else -1.0) * dt / 0.9
			if f.power >= 1.0: f.power = 1.0; f.up = false
			if f.power <= 0.0: f.power = 0.0; f.up = true
		"cast":
			f.t += dt
			if f.t >= 0.3:
				var tl: Vector2i = f.tile
				if not Art.TILE_PROPS[Game.map.tile_at(tl.x, tl.y)].get("water", false) or Game.map.fish_zone == "":
					Game.toast("The line landed on dry ground.")
					Game.fishing = null
					return
				Sfx.play("splash")
				if fx_on(): splash(tl)
				f.phase = "wait"
				f.spot = FishSpots.near(Game.map, f.bob)      # Dec 12: on bubbles or a fish shadow
				f.t = (FishSpots.BITE if f.spot else 1.0) * (F.bite_min_sec + Game.rng.randf() * (F.bite_max_sec - F.bite_min_sec)) * (0.5 if f.get("bait", false) else 1.0) * (0.6 if f.get("premium", false) else 1.0) * (0.75 if has_tackle("spinner") else 1.0) * (0.7 if has_tackle("glow_lure") and (Game.map.mine or int(Game.state.time) >= 1140) else 1.0) * bite_bonus()
		"wait":
			f.t -= dt
			if f.t <= 0:
				f.phase = "bite"
				f.t = F.react_sec + (0.5 if has_tackle("barbed_hook") else 0.0)
				Sfx.play("bite")
		"bite":
			f.t -= dt
			if f.t <= 0:
				Game.toast("It got away...")
				Game.fishing = null
		"mini":
			update_minigame(dt)
		"result":
			f.t -= dt
			if f.t <= 0:
				Game.fishing = null

## The rod in your hand, and the tackle it can use (Fiberglass: 1 slot, Iron-Reel and Aurium: 2).
func rod_id() -> String:
	var s = Game.selected_stack()
	return s.id if s != null else ""

## Tackle, in Wren's shop order. You choose what's on your rod by using a piece from the toolbar (rig_toggle);
## until you do, the first pieces you carry in this order are used.
const TACKLE := ["spinner", "cork_bobber", "lead_weight", "trap_bobber", "glow_lure", "treasure_hook", "circle_hook", "barbed_hook",
	"braided_line", "fluoro_line", "crankbait", "spoon_lure", "popper", "moonlight_lure", "jig_lure"]
const PREDATORS := ["pike", "pickerel", "gar", "bass", "trout", "char", "catfish", "lurker", "sturgeon"]

func rod_slots(rod := "") -> int:
	return {"fishing_rod_fiberglass": 1, "fishing_rod_ironreel": 2, "fishing_rod_aurium": 2}.get(rod if rod != "" else rod_id(), 0)

## The tackle on the rod in your hand.
func rigged(rod := "") -> Array:
	var slots := rod_slots(rod)
	var out := []
	if slots <= 0: return out
	for t in Game.state.get("rig", []):
		if Game.count_item(t) > 0 and out.size() < slots: out.append(t)
	if out.is_empty():
		for t in TACKLE:
			if Game.count_item(t) > 0 and out.size() < slots: out.append(t)
	return out

func has_tackle(t: String) -> bool:
	return rigged().has(t)

## Using a piece of tackle puts it on your rod (or takes it off). Up to two are kept; a Fiberglass rod uses the first.
func rig_toggle(id: String) -> void:
	var rig: Array = (Game.state.get("rig", []) as Array).duplicate()
	var nm: String = Data.items[id].name
	if rig.has(id):
		rig.erase(id)
		Game.toast("You take the %s off your rod." % nm, id)
	else:
		rig.push_front(id)
		while rig.size() > 2: rig.pop_back()
		var names: Array = rig.map(func(x): return Data.items[x].name)
		Game.toast("On your rod: %s. A Fiberglass rod uses the first; Iron-Reel and Aurium rods use both." % " and ".join(names), id)
	Game.state.rig = rig
	Sfx.play("pick")

func _fish_name_has(id: String, words: Array) -> bool:
	for w in words:
		if id.contains(w): return true
	return false

## Ponds and lakes count as clear water (the Fluorocarbon Line); rivers and cave pools don't.
func clear_water() -> bool:
	return Game.map != null and Game.map.fish_zone in ["pond", "lake"]

## How much the new tackle shortens the wait for a bite (1.0 = no change).
func bite_bonus() -> float:
	var k := 1.0
	var tm := int(Game.state.time)
	if has_tackle("circle_hook"): k *= 0.85
	if has_tackle("fluoro_line") and clear_water(): k *= 0.9
	if has_tackle("popper") and ((tm >= 300 and tm < 480) or (tm >= 1050 and tm < 1230)): k *= 0.6
	if has_tackle("moonlight_lure") and (Game.map.mine or tm >= 1140 or tm < 300): k *= 0.55
	if has_tackle("jig_lure") and Game.map.fish_zone == "ocean": k *= 0.9
	return k

func pick_fish(zone: String) -> String:
	var st: Dictionary = Game.state
	var s := Game.season()
	var rainy: bool = st.weather == "rain" or st.weather == "storm"
	var pool := []
	for id in Data.fish:
		var d: Dictionary = Data.fish[id]
		if id == "lantern_queen" and (not Game.map.mine or Game.map.floor_n < DeepMine.QUEEN_FLOOR): continue
		if d.locs.has(zone) and d.seasons.has(s) and int(st.time) >= d.time[0] and int(st.time) < d.time[1] and (d.weather == "any" or (d.weather == "rain" and rainy)):
			var w: float = float(d.w)
			if has_tackle("crankbait") and _fish_name_has(id, ["bass", "perch"]): w *= 3.0
			if has_tackle("spoon_lure") and _fish_name_has(id, ["pike", "pickerel", "gar"]): w *= 3.0
			if has_tackle("moonlight_lure") and int(d.time[0]) >= 1080: w *= 2.0
			if Game.fishing != null and Game.fishing.get("minnows", false) and _fish_name_has(id, PREDATORS): w *= 2.5
			if Game.fishing != null and Game.fishing.get("spot", false): w *= FishSpots.rare_mult(float(d.w))
			if zone == "ocean" and float(d.w) <= 6.0:
				if has_tackle("jig_lure"): w *= 2.5      # the rare sea fish go for a jig
				if Game.fishing != null and Game.fishing.get("shrimp", false): w *= 1.8
			pool.append({"id": id, "w": w})
	var junk_k: float = FishSpots.JUNK if Game.fishing != null and Game.fishing.get("spot", false) else 1.0
	if pool.is_empty() or Game.rng.randf() < Balance.fishing.junk_chance * junk_k:
		if has_tackle("treasure_hook") and Game.rng.randf() < 0.4:
			var arts := ["old_coin", "wedding_ring", "pocket_watch", "polaroid", "cassette_tape", "rusted_key", "silver_dollar", "life_ring", "brass_compass"]
			return arts[Game.rng.randi() % arts.size()]
		var lost := Relics.roll("fish", Game.rng)
		if lost != "": return lost
		var junk := ["soggy_paper", "old_can", "broken_glasses", "torn_boot", "empty_bottle", "bent_fork", "dead_battery", "plastic_bag", "shredded_tire"]
		return junk[Game.rng.randi() % junk.size()]
	return MapBuilder.weighted(Game.rng, pool).id

func hook_fish() -> void:
	var f = Game.fishing
	if f == null or f.phase != "bite":
		return
	var id := pick_fish(Game.map.fish_zone)
	if not Data.fish.has(id):
		finish_catch(id)
		return
	var F: Dictionary = Balance.fishing
	f.phase = "mini"
	f.fish = id
	f.diff = Data.fish[id].diff
	f.move = Data.fish[id].move
	f.pos = 0.5
	f.target = 0.5
	f.move_t = 0.0
	f.bar = 0.2
	f.bar_v = 0.0
	f.bar_size = F.bar_base + Game.skill_level("fishing") * F.bar_per_level + (0.05 if has_tackle("cork_bobber") else 0.0) + (0.05 if Game.buff("easier catches") > 0 else 0.0) + (0.04 if has_tackle("fluoro_line") and clear_water() else 0.0)
	f.calm = has_tackle("lead_weight")
	f.slow_loss = (0.7 if has_tackle("trap_bobber") else 1.0) * (0.7 if rod_id() == "fishing_rod_aurium" and Data.fish[id].get("legendary", false) else 1.0) * (0.85 if has_tackle("barbed_hook") else 1.0)
	f.fast_reel = 1.2 if rod_id() in ["fishing_rod_ironreel", "fishing_rod_aurium"] else 1.0
	f.prog = F.start_progress
	f.inside = false

func update_minigame(dt: float) -> void:
	var f: Dictionary = Game.fishing
	var F: Dictionary = Balance.fishing
	var d: float = f.diff / 100.0
	f.move_t -= dt
	if f.move_t <= 0:
		f.move_t = (0.25 if f.move == "dart" else 0.45) + Game.rng.randf() * (1.3 - d)
		var delta := (Game.rng.randf() - 0.5) * (0.25 + d * 0.9) * (0.7 if f.get("calm", false) else 1.0)
		if f.move == "sinker":
			delta -= 0.08
		f.target = clamp(f.pos + delta, 0.03, 0.97)
	f.pos += (f.target - f.pos) * min(1.0, dt * (1.4 + d * 4 * (1.7 if f.move == "dart" else 1.0)))
	var holding: bool = held_use or Keys.held("use") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	f.bar_v = clamp(f.bar_v + (F.bar_lift if holding else -F.bar_gravity) * dt, -F.bar_max_speed, F.bar_max_speed)
	f.bar += f.bar_v * dt
	if f.bar < 0:
		f.bar = 0.0
		f.bar_v = max(0.0, -f.bar_v * 0.3)
	if f.bar > 1.0 - f.bar_size:
		f.bar = 1.0 - f.bar_size
		f.bar_v = min(0.0, -f.bar_v * 0.3)
	f.inside = f.pos >= f.bar and f.pos <= f.bar + f.bar_size
	f.prog += F.gain_per_sec * float(f.get("fast_reel", 1.0)) * dt if f.inside else -F.loss_per_sec * (0.7 + d * 0.6) * float(f.get("slow_loss", 1.0)) * dt
	if f.prog >= 1.0:
		finish_catch(f.fish)
	elif f.prog <= 0.0:
		Game.toast("The %s slipped away." % Data.items[f.fish].name)
		Game.fishing = null

func finish_catch(id: String) -> void:
	var st: Dictionary = Game.state
	if not Game.can_fit(id, 1):
		Game.toast("No room in your pack. The catch slips back into the water.", "", "warn")
		Game.fishing = null
		return
	Game.add_item(id, 1)
	if Data.fish.has(id):
		Game.add_xp("fishing", 6 + int(round(Data.fish[id].diff / 3.0)))
		st.stats.fish_caught = int(st.stats.fish_caught) + 1
		Game.quest_event("catch", {"n": 1})
		Game.contract_event("catch", {"map": Game.map.id})
		Sfx.play("catch")
		var size := Angling.roll_size(id, has_tackle("braided_line"))
		var record := Angling.log_catch(id, size)
		Festivals.on_catch(id, size)
		Game.floaters.append({"text": Angling.fmt(size), "pos": Game.player.pos + Vector2(0, -40), "t": 1.6, "color": Color("#c8f0ff")})
		if record:
			Game.toast("New record: %s, %s!" % [Data.items[id].name, Angling.fmt(size)], id, "gold")
	else:
		Sfx.play("pickup")
	var bob: Vector2 = Game.fishing.bob if Game.fishing != null and Game.fishing.has("bob") else Game.player.pos
	Game.fishing = {"phase": "result", "t": 1.4, "caught": id, "bob": bob}

# ================================================================ interaction (E / right click)
func npc_in_front():
	var d: Vector2i = DIRS[Game.player.dir]
	var f: Vector2 = Game.player.pos + Vector2(d.x * 14, -6 + d.y * 14)
	var best = null
	var bd := 16.0
	for id in Game.npcs:
		var n: Dictionary = Game.npcs[id]
		if n.map != Game.map.id:
			continue
		var dd: float = (n.pos + Vector2(0, -6)).distance_to(f)
		if dd < bd:
			bd = dd
			best = id
	return best

## Dec 2: sitting. Press E at a chair, armchair or sofa and you sit facing the way it faces; any move, tool, E or
## hit gets you up again, back where you stood.
const SEAT_DIR := {"bar_stool": "up", "piano_bench": "up", "chair": "right", "chair_l": "left", "chair_u": "up", "armchair": "right", "lounge_chair": "down", "wait_chair": "down", "office_sofa": "down"}
func sit_on(o: Dictionary) -> void:
	var p: Dictionary = Game.player
	var d: String = SEAT_DIR.get(o.type, "down")
	p.sit = {"x": int(o.x), "y": int(o.y), "dir": d, "back": p.pos, "type": o.type}
	p.pos = Vector2(int(o.x) * 16 + 8 + (4 if o.type == "office_sofa" else 0), int(o.y) * 16 + (12 if d == "down" else (11 if d == "up" else 13)))
	p.dir = d
	p.moving = false
	p.swing = null

func stand_up() -> void:
	var p: Dictionary = Game.player
	if not p.has("sit"): return
	p.pos = p.sit.back
	p.erase("sit")

func interact(from_mouse: bool) -> void:
	if Game.player.has("sit"):
		stand_up()
		return
	if not can_act():
		return
	var npc = npc_in_front()
	if npc != null:
		Game.talk_to(npc)
		return
	var tf = Townsfolk.in_front(Game.player.pos, DIRS[Game.player.dir])
	if tf != null:
		Townsfolk.talk(tf)
		return
	var an = animal_in_front()
	if an != null:
		interact_animal(an)
		return
	var t := target_tile(from_mouse)
	var m: GameMap = Game.map
	for coop in Game.state.get("buildings", []):
		if m.id == "homestead" and t == Game.animal_door_tile(coop):
			coop.door_open = not coop.door_open
			Sfx.play("door")
			Game.toast("%s animal door %s." % [Livestock.BUILDINGS[coop.kind].name, "open: your animals can go out on fair days" if coop.door_open else "closed for the night"])
			Game.sync_animals()
			return
	var s = m.soil.get(GameMap.k(t.x, t.y))
	if s != null and crop_ready(s.get("crop")):
		harvest_at(t)
		return
	if s != null and s.get("crop") != null and s.crop.get("dead", false):
		Game.toast("This crop has withered. Clear it with your scythe.")
		return
	var o = m.get_obj(t.x, t.y)
	if o != null:
		interact_object(o)
		return
	var stc = m.structure_at(t.x, t.y)
	if stc != null and stc.has("text"):
		Game.ui.say("", stc.text)
		return
	var sel = Game.selected_stack()
	if sel != null and Data.items[sel.id].has("edible"):
		var id: String = sel.id
		Game.ui.confirm(("Drink " if Data.items[id].get("drink", false) else "Eat ") + Data.items[id].name + "?", func(): Game.eat_item(id))

func interact_object(o: Dictionary) -> void:
	var st: Dictionary = Game.state
	var def: Dictionary = Data.obj_defs.get(o.type, {})
	if Refugees.interact(o): return
	if FarmCave.interact(o): return
	if FarmHand.interact(o): return
	if Countryside.interact(o): return
	if o.has("owned"):      # a neighbour's cupboards and drawers (TownDress.home_rooms)
		Game.ui.say("", "Those are %s's things. Best leave them be." % str(o.owned))
		return
	match o.type:
		"bed", "big_bed":
			Game.ui.confirm("Go to sleep and start the next day?", func(): Game.end_day("sleep"))
		"wardrobe":
			Game.ui.open("chest", {"obj": o, "title": "Wardrobe"})
		"shipping_box":
			# Dec 8: the lid lifts a little, then the crate window opens; it settles back when you close it
			Tutorial.saw_crate = true
			if Time.get_ticks_msec() < Tutorial.ship_open_until: return
			Tutorial.ship_open_until = Time.get_ticks_msec() + 320
			Sfx.play("drawer")
			get_tree().create_timer(0.3).timeout.connect(func(): if Game.ui.overlay_type() == "": Game.ui.open("ship"))
		"chest":
			Game.ui.open("chest", {"obj": o, "title": "Storage Chest"})
		"fridge":
			Game.ui.open("chest", {"obj": o, "title": "Refrigerator"})
		"stove":
			Game.ui.open("craft", {"station": "stove"})
		"mirror":
			Game.ui.open("appearance")
		"chair", "chair_l", "chair_u", "armchair", "lounge_chair", "wait_chair", "office_sofa":
			sit_on(o)
		"ham_radio":      # Dec 2: the morning bulletin (Radio)
			Radio.listen()
			Sfx.play("click")
			Game.ui.open("radio")
		"radio_cache":
			Radio.open_cache(o, self)
		"pump":
			st.can_water = Game.can_capacity()
			var msg := "Watering can refilled."
			if Game.is_survivor():
				st.thirst = Balance.survival.thirst_max
				st.zero_thirst_min = 0
				msg = "You drink your fill of cold water. " + msg
				Game.add_xp("survival", 1)
			else:
				st.energy = min(Game.max_energy(), st.energy + 3)
				msg = "The water is cold and clean. " + msg
			Sfx.play("water")
			Game.toast(msg, "water_bottle")
		"counter", "hidden_counter", "tavern_bar":
			if not o.has("shop"):
				Game.ui.say("", Describe.line(o, def))
				return
			if Game.is_shop_open(o.shop):
				if o.shop == Relics.SHOP_ID and Talk.play("curio_mabel"):      # Mabel talks first (Dialogic)
					return
				Game.ui.open("forge" if o.shop == "forge" else "shop", {"shop": o.shop})
			else:
				Game.ui.say("", Game.shop_closed_text(o.shop) if Game.shop_owner_present(o.shop) else "Nobody is behind the counter. " + Game.shop_closed_text(o.shop))
		"notice_board":
			if str(o.get("text", "")) != "": Game.ui.say("", o.text)      # a posted notice (town dressing)
			else: Game.ui.open("notices")
		"race_pot":
			Festivals.use_pot(o)
		"fest_dummy":
			Festivals.hit_dummy(o)
		"whack_hole":
			Festivals.whack(o)
		"fest_bench":
			FestGames.use_bench()
		"maze_sign":
			FestGames.use_sign()
		"maze_candle":
			FestGames.use_candle(o)
		"fest_ghost":
			Game.ui.say("", "A bedsheet ghost on a pole. Someone drew the eyes on with charcoal.")
		"fest_cauldron":
			Game.ui.say("", "Green punch, bubbling over dry ice. It tastes of apples.")
		"fest_tree", "fest_gifts_0", "fest_gift_sack":
			Game.ui.say("", "Wrapped gifts under a tree hung with salvaged lights.")
		"fest_table":
			if o.get("lantern_dock", false): Festivals.use_dock()
			elif o.get("derby", false): Festivals.use_derby()
			elif o.get("showcase", false): Game.ui.open("showcase")
			elif o.get("exchange", false): Game.ui.open("hearth")
			else: Game.ui.say("", "A festival table, sticky with cider.")
		"fest_sign":
			Game.ui.say("", Describe.line(o, def))
		"town_ledger":
			if not Refugees.meeting(): Game.ui.open("restoration")
		"museum_desk":
			Game.ui.open("museum")
		"curio_wall":
			Game.ui.open("curio_wall")
		"curio_cabinet", "curio_wide":
			Game.ui.say("", "Behind the glass: relics from before. Pocket watches, keys, a music box, an old map." if Relics.cabinet_full(o) else "An empty glass cabinet. Mabel fills one each time the collection grows.")
		"sign":
			Game.ui.say("", Describe.line(o, def).replace("$PROPERTY", Game.state.property_name + ". Est. Spring, Year 1."))
		"forage":
			if not Game.can_fit(o.item, 1):
				Game.toast("Your inventory is full.", "", "warn")
				return
			Game.map.remove_obj(int(o.x), int(o.y))
			Game.add_item(o.item, 1)
			Game.player.pick_t = 0.0      # plays the pick-up animation
			Game.add_xp("foraging", 4)
			Sfx.play("pickup")
		"ladder_up":
			if Game.map.id == "cellar":
				Game.change_map("house", 21, 7, "down")
			else:
				Game.ui.confirm("Climb back up to the surface?", func(): Game.change_map("mountain", 19, 5, "down"))
		"cellar_ladder":
			Game.change_map("cellar", 6, 3, "down")
		"ladder_down":
			Game.change_map("mine", 0, 0, "down", {"floor": Game.map.floor_n + 1})
		"mine_lift":
			Game.ui.open("lift")
		"mine_loot_box", "mine_big_chest", "mine_legendary_chest":
			DeepMine.open_box(o)
		"car_wreck":
			search(o, o.get("loot", ["vehicle", "garage"]), "the wreck", float(o.get("quality", 0.0)))
		"suitcase":
			search(o, ["clothing", "home"], "the suitcase")
		"supply_crate":
			search(o, o.get("loot", def.loot), "the supply crate", float(o.get("quality", 0.3)))
		"overpass_flare":
			Game.start_waves("overpass")
		"district_gate":
			if not o.get("open", false):
				Game.ui.say("", Districts.UNLOCKS[o.region].locked)
		"rubble", "sandbags", "barricade", "toppled_sign":
			Game.ui.say("", Describe.line(o, def))
		"armory_bench":
			Game.ui.open("craft", {"station": "armory_bench"})
		"ammo_bench":
			Game.ui.open("craft", {"station": "ammo_bench"})
		"hay_hopper":
			var b = Game.get_building_rec(Game.map.id)
			if b == null: return
			var cap := Game.feeder_cap(b)
			var added := []
			for fid in ["hay", "mixed_feed"]:
				var key := "hay" if fid == "hay" else "feed"
				var room: int = cap - int(b.hay) - int(b.get("feed", 0))
				var have := Game.count_item(fid)
				if have > 0 and room > 0:
					var n: int = min(have, room)
					Game.remove_item(fid, n)
					b[key] = int(b.get(key, 0)) + n
					added.append("%d %s" % [n, Data.items[fid].name])
			if not added.is_empty():
				Sfx.play("pick")
				Game.toast("Added %s. The feeder holds %d hay and %d mixed feed (room for %d)." % [" and ".join(added), int(b.hay), int(b.get("feed", 0)), cap], "hay")
			else:
				Game.toast("Feeder: %d hay, %d mixed feed, room for %d. Each animal eats 1 a day; mixed feed first.%s" % [int(b.hay), int(b.get("feed", 0)), cap, " Buy hay from Marisol or scythe weeds." if Game.count_item("hay") == 0 else ""], "hay")
		"animal_product":
			if not Game.can_fit(o.item, 1):
				Game.toast("Your inventory is full.", "", "warn")
				return
			Game.map.remove_obj(int(o.x), int(o.y))
			Game.add_item(o.item, 1)
			Game.add_xp("farming", 3)
			Sfx.play("pickup")
		"nest_box", "water_trough", "hay_bale":
			Game.ui.say("", {"nest_box": "A nest box lined with straw. Eggs turn up here in the morning.", "water_trough": "A water trough. The animals keep it topped up themselves, somehow.", "hay_bale": "A bale of hay."}[o.type])
		"generator":
			var have := Game.count_item("coal")
			var cap: int = Balance.power.generator_fuel_cap
			var fuel := int(o.get("fuel", 0))
			var info := "Fuel: %d of %d coal. It burns 1 coal on nights when something is plugged in nearby (within %d tiles)." % [fuel, cap, Balance.power.radius_tiles]
			if have > 0 and fuel < cap:
				Game.ui.choice("Generator", info, [{"label": "Add coal (you have %d)" % have, "fn": func():
					var n: int = min(have, cap - fuel)
					Game.remove_item("coal", n)
					o.fuel = fuel + n
					Sfx.play("power_on")
					Game.compute_power(Game.map)
					Game.toast("Added %d coal to the generator." % n, "coal")}, {"label": "Close", "fn": func(): pass}])
			else:
				Game.ui.say("", info + ("" if have > 0 else " You have no coal."))
		"solar_panel":
			Game.ui.say("", "Solar Panel. %s It powers devices within %d tiles." % ["Charged from today's sun." if Game.source_supply(o) > 0 else "Too cloudy today to charge.", Balance.power.radius_tiles])
		"stolen_goods":
			Raiders.return_stolen()
		"rain_collector":
			var w := int(o.get("water", 0))
			if w <= 0:
				Game.ui.say("", "The rain collector is empty. It fills a bottle each day, two when it rains.")
			elif Game.can_fit("water_bottle", w):
				o.water = 0
				Game.add_item("water_bottle", w)
				Sfx.play("water")
		_:
			if def.get("container", false):
				var c: Dictionary = Districts.CONTAINERS[o.type]
				search(o, o.get("loot", c.tags), c.what, float(o.get("quality", 0.0)), c.rolls)
				return
			if def.get("district_art", false):
				Game.ui.say("", Describe.line(o, def))
				return
			if def.get("barrier", false):
				interact_barrier(o)
				return
			if def.get("turret", false):
				interact_turret(o)
				return
			if def.get("machine", false):
				interact_machine(o)
				return
			if def.has("sprinkler"):
				Game.ui.say("", Data.items[o.type].desc)
				return
			if def.has("power"):
				Game.ui.say("", "%s: %s" % [Data.items[o.type].name, "powered." if o.get("powered", false) else "no power. Place a generator or solar panel nearby."])
				return
			if def.has("storage"):
				Game.ui.open("chest", {"obj": o, "title": def.get("name", "Storage")})
				return
			interact_catalog(o, def)
