extends Node
## The game's memory and rules: everything that gets saved (state), plus the
## systems that change it (calendar, inventory, survival, NPCs, tasks, shops,
## the forge, saving, and the end-of-day sequence).
## World actions (movement, tools, fishing, combat) live in scripts/world/world.gd.

signal state_loaded

var SAVE_DIR := "user://saves/"      # tests point these at a scratch folder
var BACKUP_DIR := "user://backups/"
var SETTINGS_PATH := "user://settings.json"

var screen := "title"          # "title" or "game"
var state := {}                # everything that is saved
var maps := {}                 # persistent maps by id
var map: GameMap               # current map
var click_guard_ms := 0        # Nov 30: a click that closes a dialogue or menu mustn't also swing your tool (until this time, or until the button is let go)
var world                      # World node (scripts/world/world.gd)
var ui                         # UI node (scripts/ui/ui.gd)

# runtime (never saved)
var player := {}
var npcs := {}
var enemies := []
var particles := []
var floaters := []
var fishing = null
var charge = null
var paused := false
var clock_acc := 0.0
var mine_visit := 0
var mountain_night_spawned := false
var event := {}                # a running contract event (the Overpass waves), not saved
var last_warp_tile := ""
var pass_out_lost := 0
var projectiles := []          # bolts and turret rounds in flight
var arcs := []                 # arc pylon lightning, drawn briefly
var bombs := []                # lit charges on the current map
var fires := []                # burning ground, acid puddles and gas clouds
var shake := 0.0
var hitstop := 0.0      # a melee hit freezes the action for a few hundredths of a second, so it lands with weight
var rng := RandomNumberGenerator.new()

var settings := {"sfx": 70, "music": 45, "ambience": 60, "pause_on_blur": true, "large_text": false, "show_target": true, "high_contrast": false, "detail_art": false, "effects": true, "light_shadows": true, "keys": {}, "hud": "compact", "text_style": "ospixel", "ui_theme": "warm", "text_default": 2, "voice": "m1", "run_mode": "hold", "gore": "full"}

func _ready() -> void:
	rng.randomize()
	load_settings()

# ================================================================ settings
func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if d is Dictionary:
			settings.merge(d, true)
			if int(d.get("text_default", 0)) < 2:   # Dec 14: Daniel asked for a new default font, so older settings move to it once
				settings.text_style = "ospixel"
				settings.text_default = 2
	apply_settings()

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))
	apply_settings()

func apply_settings() -> void:
	Sfx.set_volumes(settings.sfx, settings.music)
	Soundscape.set_volume(float(settings.get("ambience", 60)))
	Art.set_detail(settings.get("detail_art", false))
	if ui:
		ui.apply_settings()

# ================================================================ calendar
func _day(d) -> int:
	return int(state.day) if d == null else int(d)

func season_index(d = null) -> int:
	return ((_day(d) - 1) / Balance.calendar.days_per_season) % 4

func season(d = null) -> String:
	return Balance.calendar.seasons[season_index(d)]

func day_of_season(d = null) -> int:
	return (_day(d) - 1) % Balance.calendar.days_per_season + 1

func year(d = null) -> int:
	return (_day(d) - 1) / (Balance.calendar.days_per_season * 4) + 1

func weekday(d = null) -> String:
	return Balance.calendar.weekdays[(_day(d) - 1) % 7]

func date_label(d = null) -> String:
	return "%s %d, Year %d" % [season(d).capitalize(), day_of_season(d), year(d)]

func abs_day(season_i: int, d: int, y: int) -> int:
	return (y - 1) * 120 + season_i * 30 + d

func mode_cfg() -> Dictionary:
	return Balance.modes[state.mode]

func is_survivor() -> bool:
	return not state.is_empty() and state.mode == "survivor"

static func fmt_time(minutes: int) -> String:
	var m := minutes % (24 * 60)
	var h := m / 60
	var mm := m % 60
	var ap := "pm" if h >= 12 else "am"
	h = h % 12
	if h == 0:
		h = 12
	return "%d:%02d %s" % [h, mm, ap]

# ================================================================ new game state
func new_game_state(opts: Dictionary) -> Dictionary:
	var mode: String = opts.mode
	var st := {
		"version": Balance.SAVE_VERSION, "mode": mode, "slot": opts.slot, "created": Time.get_unix_time_from_system(), "saved_at": 0,
		"seed": int(opts.get("seed", randi() % 2147483647)),      # a fixed seed only from tests (before and after screenshots)
		"character": {"name": opts.name, "look": opts.look.duplicate(true)},
		"property_name": opts.property_name,
		"day": 1, "time": Balance.time.day_start,
		"money": Balance.player.start_money,
		"health": float(Balance.player.max_health), "energy": float(Balance.player.max_energy),
		"hunger": 80.0, "thirst": 80.0, "zero_hunger_min": 0, "zero_thirst_min": 0,
		"inv_size": Balance.inventory.survivor_slots if mode == "survivor" else Balance.inventory.adventure_slots,
		"inventory": [], "selected": 0,
		"tools": {}, "can_water": Balance.farming.can_base_capacity,
		"shipping": [], "last_report": null,
		"maps_dyn": {},
		"npcs": {}, "quests": {"active": [], "done": [], "progress": {}},
		"skills": {}, "collections": {"found": {}, "shipped": {}},
		"mine": {"deepest": 0, "lifts": [1]},
		"forge": {"orders": [], "geodes_opened": 0},
		"unlocked": {"homestead": true, "town": true, "mountain": true, "mine": true},
		"weather": "sun", "weather_tomorrow": "sun",
		"flags": {}, "buildings": [], "animals": [], "stats": {"crops_harvested": 0, "fish_caught": 0, "items_shipped": 0, "earned": 0, "infected_defeated": 0, "collapses": 0},
		"factions": {}, "story": {"chapter": 0},
		"equip": {"head": null, "chest": null, "legs": null, "feet": null},
		"loot_seen": {},
		"buffs": [],
		"contracts": {"active": [], "done": [], "progress": {}, "found": {}},
		"achievements": {"done": []},
	}
	for i in st.inv_size:
		st.inventory.append(null)
	for t in Data.tool_defs:
		st.tools[t] = {"tier": 0, "upgrading": null}
	for s in Data.skills:
		st.skills[s] = {"xp": 0}
	for n in Data.npcs:
		st.npcs[n] = {"points": 0, "talked_day": 0, "gifted_day": 0, "met": false, "known": {}}
	return st

func give_starting_kit() -> void:
	for pair in [["hoe", 1], ["watering_can", 1], ["axe", 1], ["pickaxe", 1], ["scythe", 1], ["club", 1], ["radish_seed", 15], ["water_bottle", 3], ["canned_beans", 2]]:
		add_item(pair[0], pair[1], {"silent": true})

# ================================================================ inventory
func inv() -> Array:
	return state.inventory

func selected_stack():
	return inv()[int(state.selected)]

func count_item(id: String) -> int:
	if (sandbox_on() or FestGames.range_live()) and is_ammo(id):
		return 999       # the sandbox never runs out of ammo
	var n := pool_count(id)
	for s in inv():
		if s != null and s.id == id:
			n += int(s.qty)
	return n

func matches(spec: String, id: String) -> bool:
	if spec.begins_with("cat:"):
		return Data.items.has(id) and Data.items[id].cat == spec.substr(4)
	if spec.begins_with("grp:"):
		var g := spec.substr(4)
		if g == "produce": return Data.items.has(id) and (Data.items[id].cat == "crop" or Data.groups.fruit.has(id))
		if g == "meat_fish": return Data.groups.meat_fish.has(id) or (Data.items.has(id) and Data.items[id].cat == "fish")
		return Data.groups.get(g, []).has(id)
	if spec == "milk" and id == "powdered_milk": return true   # the sheet: a substitute for Milk in recipes
	return spec == id

func count_match(spec: String) -> int:
	var n := pool_count(spec)
	for s in inv():
		if s != null and matches(spec, s.id):
			n += int(s.qty)
	return n

# ---------------------------------------------------------------- crafting from chests (Nov 30)
const CRAFT_REACH := 12.0     # tiles: chests, fridges and lockboxes this close on the same map feed crafting and cooking

## The contents of every chest, fridge and lockbox crafting can draw from: on this map within CRAFT_REACH tiles of
## you; in the farmhouse, every one in the house and the cellar.
## Dec 5: the crafting list asks for every material of every recipe, and each ask walked every object on the map
## (thousands in town); the crafting tab took a third of a second to open. The chests found are kept for the rest
## of the frame. They are the chests' own lists, so counts stay right after crafting.
var _stores_at := -1
var _stores_for: Variant = null
var _stores := []

func craft_stores() -> Array:
	if _stores_at == Engine.get_process_frames() and _stores_for == [map, Vector2i(Vector2(player.get("pos", Vector2.ZERO)) / 16.0)]:
		return _stores
	_stores_at = Engine.get_process_frames()
	_stores_for = [map, Vector2i(Vector2(player.get("pos", Vector2.ZERO)) / 16.0)]
	_stores = _craft_stores()
	return _stores

func _craft_stores() -> Array:
	var out := []
	if map == null: return out
	var here: Vector2 = Vector2(player.get("pos", Vector2.ZERO)) / 16.0
	var ids := [map.id]
	if map.id in ["house", "cellar"]: ids = ["house", "cellar"]
	for mid in ids:
		var m: GameMap = maps.get(mid)
		if m == null: continue
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			if not Data.obj_defs.get(o.type, {}).has("storage") or not (o.get("items") is Array): continue
			if mid == map.id and ids.size() == 1 and Vector2(int(o.x) + 0.5, int(o.y) + 0.5).distance_to(here) > CRAFT_REACH: continue
			out.append(o.items)
	return out

## How many you have for a recipe: your pack plus nearby chests.
func count_near(spec: String) -> int:
	var n := count_match(spec)
	for lst in craft_stores():
		for s in lst:
			if s != null and matches(spec, s.id): n += int(s.qty)
	return n

## Use up a recipe's materials: from your pack first, then nearby chests (Normal quality first in each).
func consume_near(spec: String, qty: int) -> bool:
	var have := mini(qty, count_match(spec))
	if have > 0: consume_match(spec, have)
	qty -= have
	for lst in craft_stores():
		for ql in 3:
			for i in lst.size():
				if qty <= 0: return true
				var s = lst[i]
				if s != null and matches(spec, s.id) and quality_of(s) == ql:
					var take: int = mini(qty, int(s.qty))
					s.qty = int(s.qty) - take
					qty -= take
					if s.qty <= 0: lst[i] = null
	return qty <= 0

## Quick stack: put every stack from your pack into this box where the box already holds the same item (never tools),
## topping up stacks first, then empty slots. Returns how many items moved.
func quick_stack(box: Array) -> int:
	var moved := 0
	var have := {}
	for s in box:
		if s != null: have[s.id] = true
	var list := inv()
	for i in list.size():
		var s = list[i]
		if s == null or not have.has(s.id) or Data.items[s.id].has("tool"): continue
		var mx: int = Data.items[s.id].stack
		var key := stack_key(stack_extras(s))
		for b in box:
			if int(s.qty) <= 0: break
			if b != null and b.id == s.id and stack_key(stack_extras(b)) == key and int(b.qty) < mx:
				var t: int = mini(mx - int(b.qty), int(s.qty))
				b.qty = int(b.qty) + t
				s.qty = int(s.qty) - t
				moved += t
		for j in box.size():
			if int(s.qty) <= 0: break
			if box[j] == null:
				box[j] = s.duplicate(true)
				moved += int(s.qty)
				s.qty = 0
		if int(s.qty) <= 0: list[i] = null
	return moved

## Uses up items, Normal quality first, then Silver, then Gold.
func consume_match(spec: String, qty: int) -> bool:
	if pooled(spec):      # Adventure Mode ammo: from the ammo pouch first
		var have: int = mini(qty, pool_count(spec))
		if have > 0:
			state.ammo_pool[spec] = pool_count(spec) - have
			qty -= have
	var list := inv()
	for ql in 3:
		for i in list.size():
			if qty <= 0:
				break
			var s = list[i]
			if s != null and matches(spec, s.id) and quality_of(s) == ql:
				var take: int = min(qty, int(s.qty))
				s.qty = int(s.qty) - take
				qty -= take
				if s.qty <= 0:
					list[i] = null
	return qty == 0

## Crop quality on a stack: 0 Normal, 1 Silver, 2 Gold.
func quality_of(s) -> int:
	return int(s.get("q", 0)) if s is Dictionary else 0

func quality_mult(q: int) -> float:
	return [1.0, 1.25, 1.5][clampi(q, 0, 2)]

## Stacks merge only when their extra data matches; quality alone still stacks.
func stack_key(e: Dictionary) -> String:
	if e.is_empty(): return ""
	if e.size() == 1 and e.has("q"): return "" if int(e.q) == 0 else "q%d" % int(e.q)
	return "#single"

func can_fit(id: String, qty: int, list = null, extra := {}) -> bool:
	if list == null:
		list = inv()
	var mx: int = Data.items[id].stack
	var key := stack_key(extra)
	var room := 0
	for s in list:
		if s == null:
			room += mx
		elif s.id == id and key != "#single" and stack_key(stack_extras(s)) == key:
			room += mx - int(s.qty)
		if room >= qty:
			return true
	return room >= qty

## Adds items; returns how many did not fit. opts: silent, list (another container)
func add_item(id: String, qty: int, opts := {}) -> int:
	if not Data.items.has(id):
		push_warning("Unknown item " + id)
		return qty
	if pooled(id) and not opts.has("list") and qty > 0:
		# Adventure Mode: ammo goes into the ammo pouch, not a pack slot (Dec 12, Daniel)
		if not state.has("ammo_pool"): state.ammo_pool = {}
		state.ammo_pool[id] = pool_count(id) + qty
		mark_discovered(id)
		if not opts.get("silent", false):
			toast("+%d %s" % [qty, Data.items[id].name], id)
		return 0
	if id == "conspiracy_note" and not opts.has("list") and state.has("stats"):
		state.stats.notes = int(state.stats.get("notes", 0)) + qty
	if Stones.is_stone(id) and not opts.get("no_src", false):
		Stones.note(id, qty)
	var mx: int = Data.items[id].stack
	var list: Array = opts.get("list", inv())
	var extra: Dictionary = opts.get("extra", {})
	if extra.has("q") and int(extra.q) == 0: extra = {}
	var key := stack_key(extra)
	var left := qty
	for s in list:
		if left > 0 and s != null and s.id == id and int(s.qty) < mx and key != "#single" and stack_key(stack_extras(s)) == key:
			var a: int = min(mx - int(s.qty), left)
			s.qty = int(s.qty) + a
			left -= a
	for i in list.size():
		if left <= 0:
			break
		if list[i] == null:
			var a: int = min(mx, left)
			list[i] = {"id": id, "qty": a}
			list[i].merge(extra.duplicate(true))
			left -= a
	var got := qty - left
	if got > 0 and not opts.has("list"):
		mark_discovered(id)
		if not opts.get("silent", false):
			toast("+%d %s" % [got, Data.items[id].name], id)
	return left

func remove_item(id: String, qty: int) -> bool:
	if (sandbox_on() or FestGames.range_live()) and is_ammo(id):
		return true
	if count_item(id) < qty:
		return false
	return consume_match(id, qty)

func remove_from_slot(i: int, qty: int) -> void:
	var s = inv()[i]
	if s == null:
		return
	s.qty = int(s.qty) - qty
	if s.qty <= 0:
		inv()[i] = null

func sort_inventory() -> void:
	var tb: int = Balance.inventory.toolbar_size
	var merged := {}
	var singles := []   # weapons and gear keep their durability, so they are not merged
	for i in range(tb, inv().size()):
		var s = inv()[i]
		if s != null and stack_key(stack_extras(s)) == "#single":
			singles.append(s)
		elif s != null:
			var mk: String = s.id + "|" + str(quality_of(s))
			merged[mk] = merged.get(mk, 0) + int(s.qty)
	var order := Data.categories.keys()
	var ids := merged.keys()
	ids.sort_custom(func(a, b):
		var ia: String = a.split("|")[0]
		var ib: String = b.split("|")[0]
		var ca := order.find(Data.items[ia].cat)
		var cb := order.find(Data.items[ib].cat)
		if ca != cb: return ca < cb
		if ia != ib: return Data.items[ia].name < Data.items[ib].name
		return a < b)
	for i in range(tb, inv().size()):
		inv()[i] = null
	var i := tb
	singles.sort_custom(func(a, b):
		var ca := order.find(Data.items[a.id].cat)
		var cb := order.find(Data.items[b.id].cat)
		return ca < cb if ca != cb else Data.items[a.id].name < Data.items[b.id].name)
	for sg in singles:
		inv()[i] = sg
		i += 1
	for mk in ids:
		var q: int = merged[mk]
		var id: String = mk.split("|")[0]
		var ql := int(mk.split("|")[1])
		while q > 0 and i < inv().size():
			var a: int = min(q, Data.items[id].stack)
			inv()[i] = {"id": id, "qty": a}
			if ql > 0: inv()[i].q = ql
			i += 1
			q -= a

func item_flags(id: String) -> Dictionary:
	var it: Dictionary = Data.items[id]
	var cat: Dictionary = Data.categories[it.cat]
	# Nov 29: weapons and clothing can be dropped or thrown away (Daniel couldn't get rid of a hat);
	# tools and quest items still can't, so you can't lose something you need
	var keep: bool = cat.get("protected", false) and not it.cat in ["weapon", "gear"]
	return {
		"sellable": it.price > 0 and not cat.get("protected", false),
		"edible": it.has("edible"), "donatable": cat.get("donatable", false), "protected": keep,
		"placeable": it.has("place"), "plantable": it.has("crop") and it.cat == "seed", "tool": it.has("tool"), "weapon": it.has("weapon"),
		"giftable": not cat.get("protected", false) and it.cat != "placeable",
	}

# ================================================================ weapons and gear
## Weapons and gear keep their own data on the stack: "dur" (durability left),
## "mag" (rounds loaded) and "broken". Missing "dur" means brand new.
var _gear_cache = null

func stack_extras(s: Dictionary) -> Dictionary:
	var e := {}
	for kk in s:
		if kk != "id" and kk != "qty":
			e[kk] = s[kk]
	return e

func max_dur(id: String) -> int:
	var it: Dictionary = Data.items.get(id, {})
	if it.has("weapon") and it.weapon.mode != "consumable": return int(it.weapon.dur)
	if it.has("gear") and not it.gear.cosmetic: return int(it.gear.dur)
	return 0

func stack_dur(s) -> int:
	if s == null: return 0
	var m := max_dur(s.id)
	return int(s.get("dur", m)) if m > 0 else 0

func is_broken(s) -> bool:
	return s != null and bool(s.get("broken", false))

func gear_changed() -> void:
	_gear_cache = null
	sync_worn_look()

## What you wear shows on your character: the look's "wear" lists the gear id in each slot (broken gear too).
## Dec 2 (Daniel): each worn slot can be hidden on your character and still give its bonuses.
func wear_hidden(slot: String) -> bool:
	return not state.is_empty() and state.get("flags", {}).get("hide_wear", []).has(slot)

func set_wear_hidden(slot: String, hide: bool) -> void:
	var h: Array = state.flags.get("hide_wear", [])
	h.erase(slot)
	if hide: h.append(slot)
	state.flags.hide_wear = h
	sync_worn_look()

func sync_worn_look() -> void:
	if state.is_empty() or not state.has("character"):
		return
	var w := {}
	for slot in Arsenal.SLOTS:
		var s = state.equip.get(slot)
		if s != null and Data.gear.has(s.id) and Art.has_override("characters/mi/wear/%s.png" % s.id) and not wear_hidden(slot):
			w[slot] = s.id
	if w.is_empty(): state.character.look.erase("wear")
	else: state.character.look.wear = w

## Totals from everything you are wearing. Broken gear gives nothing except its pockets.
func gear_total() -> Dictionary:
	if _gear_cache != null:
		return _gear_cache
	var t := {"armor": 0.0, "hp": 0.0, "move": 0.0, "regen": 0.0, "bite": 0.0, "noise": 0.0, "carry": 0, "fx": {}}
	if state.is_empty():
		return t
	for slot in Arsenal.SLOTS:
		var s = state.equip.get(slot)
		if s == null or not Data.gear.has(s.id):
			continue
		var g: Dictionary = Data.gear[s.id]
		t.carry += int(g.carry)
		if is_broken(s) or g.cosmetic:
			continue
		for kk in ["armor", "hp", "move", "regen", "bite", "noise"]:
			t[kk] += float(g[kk])
		for kk in g.fx:
			var v = g.fx[kk]
			if v is bool: t.fx[kk] = true
			elif (v is float or v is int) and t.fx.has(kk) and (t.fx[kk] is float or t.fx[kk] is int): t.fx[kk] += v
			elif not t.fx.has(kk): t.fx[kk] = v
	_gear_cache = t
	return t

func max_health() -> float:
	if state.is_empty(): return float(Balance.player.max_health)
	return maxf(10.0, float(Balance.player.max_health) + gear_total().hp + buff("max hp") - float(conditions().get("blood_loss", 0)))

## Energy cap: lower when sick or fighting an infected wound; Vitamins raise it.
func max_energy() -> float:
	var m := float(Balance.player.max_energy)
	if state.is_empty(): return m
	var c := conditions()
	var mult := 1.0 + buff("max energy")
	if c.has("sick"): mult *= float(Balance.injuries.sick_energy_mult)
	if c.has("wound"): mult *= float(Balance.injuries.wound_energy_mult)
	if c.has("turning"): mult *= float(Balance.bites.fever_energy_mult)
	return round(m * mult)

## Makes the pack the right size for your pockets. Returns false if items would be lost.
func apply_carry(extra := -999) -> bool:
	var carry: int = gear_total().carry if extra == -999 else extra
	var target := int(state.inv_size) + carry
	var list := inv()
	if list.size() > target:
		# move anything in the slots that would vanish into free slots earlier on
		for i in range(target, list.size()):
			if list[i] == null: continue
			var moved := false
			for j in range(Balance.inventory.toolbar_size, target):
				if list[j] == null:
					list[j] = list[i]
					list[i] = null
					moved = true
					break
			if not moved:
				return false
		while list.size() > target:
			list.pop_back()
	while list.size() < target:
		list.append(null)
	return true

func equip_from(i: int) -> void:
	var s = inv()[i]
	if s == null or not Data.items[s.id].has("gear"):
		return
	var slot: String = Data.gear[s.id].slot
	var old = state.equip.get(slot)
	state.equip[slot] = s
	inv()[i] = old
	gear_changed()
	if not apply_carry():
		# the new item has fewer pockets and the pack is full: undo
		inv()[i] = s
		state.equip[slot] = old
		gear_changed()
		apply_carry()
		toast("Your pack is too full to swap that. Make room first.", "", "warn")
		return
	state.health = min(float(state.health), max_health())
	Sfx.play("cloth_on")

func unequip(slot: String) -> bool:
	var s = state.equip.get(slot)
	if s == null:
		return false
	var carry_after: int = gear_total().carry - int(Data.gear[s.id].carry)
	var target := int(state.inv_size) + carry_after
	var free := -1
	for j in min(target, inv().size()):
		if inv()[j] == null:
			free = j
			break
	if free < 0:
		toast("No room in your pack.", "", "warn")
		return false
	inv()[free] = s
	state.equip[slot] = null
	gear_changed()
	if not apply_carry():
		inv()[free] = null
		state.equip[slot] = s
		gear_changed()
		apply_carry()
		toast("Empty some of those pockets before taking it off.", "", "warn")
		return false
	state.health = min(float(state.health), max_health())
	Sfx.play("cloth_off")
	return true

func _remove_stack_ref(s: Dictionary) -> void:
	var list := inv()
	for i in list.size():
		if list[i] != null and is_same(list[i], s):
			list[i] = null
			return
	for slot in Arsenal.SLOTS:
		if state.equip.get(slot) != null and is_same(state.equip[slot], s):
			state.equip[slot] = null
			gear_changed()
			apply_carry()
			return

## Wears an item down. At zero it breaks: gone for good in Survivor Mode,
## unusable until repaired in Adventure Mode.
func wear_item(s: Dictionary, n := 1) -> void:
	if sandbox_on() or FestGames.range_live():
		return
	var m := max_dur(s.id)
	if m <= 0 or is_broken(s):
		return
	var before := stack_dur(s)
	var d := before - n
	s.dur = max(d, 0)
	var nm: String = Data.items[s.id].name
	if d <= 0:
		if is_survivor():
			_remove_stack_ref(s)
			toast("Your %s broke. It's gone." % nm, s.id, "bad")
		else:
			s.broken = true
			toast("Your %s broke. Repair it at Varga Forge or Mercer Workshop." % nm, s.id, "bad")
		Sfx.play("error")
		if Data.items[s.id].has("gear"):
			gear_changed()
			state.health = min(float(state.health), max_health())
	elif before > int(m * 0.15) and d <= int(m * 0.15):
		toast("Your %s is close to breaking." % nm, s.id, "warn")

## The closer to breaking, the more a repair costs. Broken items cost the most.
func repair_cost(s: Dictionary) -> Dictionary:
	var m := max_dur(s.id)
	if m <= 0:
		return {}
	var broken := is_broken(s)
	var wear: float = 1.0 if broken else 1.0 - float(stack_dur(s)) / float(m)
	if wear <= 0.0:
		return {}
	var it: Dictionary = Data.items[s.id]
	var price: float = float(it.price)
	var R: Dictionary = Balance.repair
	var gold := int(round(price * R.base_pct + price * R.wear_pct * pow(wear, R.curve)))
	if broken: gold += int(price * R.broken_pct)
	gold = max(gold, R.min_gold)
	var rar: String = it.get("rarity", "Normal")
	var mat: String = R.mats.get(rar, "scrap")
	if it.has("gear") and rar == "Normal": mat = "cloth"
	var units = int(ceil(wear * R.units_per_wear)) + (R.broken_units if broken else 0)
	if mat in ["scrap", "cloth"]: units *= 3
	return {"gold": gold, "mats": [[mat, units]], "wear": wear}

func repair_item(s: Dictionary) -> String:
	var c := repair_cost(s)
	if c.is_empty(): return "Nothing to repair."
	if int(state.money) < int(c.gold): return "You need %d gold." % int(c.gold)
	for p in c.mats:
		if count_item(p[0]) < int(p[1]): return "You need %d %s." % [int(p[1]), Data.items[p[0]].name]
	state.money = int(state.money) - int(c.gold)
	for p in c.mats:
		remove_item(p[0], int(p[1]))
	s.erase("dur")
	s.erase("broken")
	if Data.items[s.id].has("gear"): gear_changed()
	Sfx.play("buy")
	return ""

## Every damaged weapon and piece of gear you have on you or are wearing.
func repairable_items() -> Array:
	var out := []
	for s in inv():
		if s != null and not repair_cost(s).is_empty(): out.append(s)
	for slot in Arsenal.SLOTS:
		var s = state.equip.get(slot)
		if s != null and not repair_cost(s).is_empty(): out.append(s)
	return out

## Rounds in a weapon's magazine. New weapons come loaded.
func mag_of(s: Dictionary) -> float:
	if s.has("mag"):
		return float(s.mag)
	return float(Data.weapons[s.id].mag) if Data.weapons.has(s.id) else 0.0

func tool_tier(id: String) -> int:
	return int(state.tools[id].tier) if state.tools.has(id) else 0

func tool_busy(id: String):
	return state.tools[id].upgrading if state.tools.has(id) else null

## "cat:fish" -> "any Fish", "grp:fruit" -> "any fruit", otherwise the item's name.
func spec_name(spec: String) -> String:
	if spec.begins_with("cat:"): return "any " + Data.categories[spec.substr(4)].label
	if spec.begins_with("grp:"): return {"produce": "any fruit or vegetable", "meat_fish": "any meat or fish", "raw_meat": "any raw meat"}.get(spec.substr(4), "any " + spec.substr(4).replace("_", " "))
	return Data.items[spec].name

func item_display_name(id: String) -> String:
	var it: Dictionary = Data.items[id]
	if it.has("tool") and Data.tool_defs[it.tool].upgradable:
		var tr := tool_tier(it.tool)
		return (Data.tool_tiers[tr].name + " " if tr > 0 else "") + it.name
	return it.name

# ================================================================ collections and skills
func mark_discovered(id: String) -> void:
	var cat: Dictionary = Data.categories[Data.items[id].cat]
	if not cat.has("collection") or state.collections.found.has(id):
		return
	state.collections.found[id] = true
	if screen == "game":
		toast("New discovery: %s added to Collections" % Data.items[id].name, id, "gold")

func collection_items(col: String) -> Array:
	return Data.items.keys().filter(func(id): return Data.categories[Data.items[id].cat].get("collection", "") == col)

func skill_level(id: String) -> int:
	var xp: int = int(state.skills[id].xp)
	var t: Array = Balance.skills.xp_table
	var lvl := 0
	for i in range(1, t.size()):
		if xp >= t[i]:
			lvl = i
	return min(lvl, Balance.skills.max_level)

func add_xp(id: String, amt: int) -> void:
	if not state.skills.has(id) or Data.skills[id].phase > 1:
		return
	var before := skill_level(id)
	state.skills[id].xp = int(state.skills[id].xp) + amt
	var after := skill_level(id)
	if after > before:
		toast("%s reached level %d!" % [Data.skills[id].name, after], "", "gold")
		Sfx.play("levelup")
		if id == "mining" and not DeepMine.pending().is_empty():
			toast("A new Mining perk is ready to choose in the Skills tab.", "", "gold")

var toast_count := 0      # how many toasts so far (tests use it to tell whether something said anything)
func toast(text: String, icon := "", style := "") -> void:
	toast_count += 1
	if ui:
		ui.toast(text, icon, style)

# ================================================================ saving
func slot_path(mode: String, slot: int) -> String:
	return SAVE_DIR + "%s_%d.json" % [mode, slot]

static func normalize(v):
	# JSON turns every number into a float. Turn whole numbers back into ints.
	if v is float and v == floor(v) and abs(v) < 1e15:
		return int(v)
	if v is Dictionary:
		for kk in v.keys():
			v[kk] = normalize(v[kk])
	elif v is Array:
		for i in v.size():
			v[i] = normalize(v[i])
	return v

func validate_save(d) -> String:
	if not (d is Dictionary): return "Not a save file"
	if not d.has("version"): return "Missing version"
	if int(d.version) > Balance.SAVE_VERSION: return "Save is from a newer version of the game"
	if not Balance.MODES.has(d.get("mode", "")): return "Unknown game mode"
	if not (d.get("character") is Dictionary) or not (d.character.get("name") is String): return "Missing character"
	if not d.has("day") or int(d.day) < 1: return "Invalid date"
	if not (d.get("inventory") is Array): return "Invalid inventory"
	if not (d.get("maps_dyn") is Dictionary): return "Missing world data"
	return ""

func migrate_save(d: Dictionary) -> Dictionary:
	# Fills in anything added in later versions so older saves keep loading.
	var base := new_game_state({"mode": d.mode, "slot": d.get("slot", 1), "name": d.character.name, "look": d.character.get("look", Data.default_look), "property_name": d.get("property_name", "Homestead")})
	for kk in base:
		if not d.has(kk):
			d[kk] = base[kk]
	for t in Data.tool_defs:
		if not d.tools.has(t): d.tools[t] = {"tier": 0, "upgrading": null}
	for s in Data.skills:
		if not d.skills.has(s): d.skills[s] = {"xp": 0}
	for n in Data.npcs:
		if not d.npcs.has(n): d.npcs[n] = {"points": 0, "talked_day": 0, "gifted_day": 0, "met": false, "known": {}}
	# Nov 30: packs start at two rows (24); older saves with less are brought up to it
	if int(d.get("inv_size", 0)) < int(Balance.inventory.survivor_slots) and not d.get("sandbox", false):
		d.inv_size = int(Balance.inventory.survivor_slots)
	while d.inventory.size() < int(d.inv_size):
		d.inventory.append(null)
	# items renamed to match the item spreadsheet
	for i in d.inventory.size():
		var s0 = d.inventory[i]
		if s0 != null and Catalog.RENAMES.has(s0.get("id", "")): s0.id = Catalog.RENAMES[s0.id]
	for mid in d.maps_dyn:
		var objs = d.maps_dyn[mid].get("objects", {})
		if objs is Dictionary:
			for kk in objs:
				var ob: Dictionary = objs[kk]
				if Catalog.RENAMES.has(ob.get("type", "")): ob.type = Catalog.RENAMES[ob.type]
				for st2 in ob.get("items", []):
					if st2 != null and Catalog.RENAMES.has(st2.get("id", "")): st2.id = Catalog.RENAMES[st2.id]
	for i in d.inventory.size():
		var s = d.inventory[i]
		if s != null and not Data.items.has(s.get("id", "")):
			d.inventory[i] = null
	d.version = Balance.SAVE_VERSION
	return d

func write_save() -> bool:
	if sandbox_on():
		return true      # the weapons sandbox never touches your saves
	state.saved_at = Time.get_unix_time_from_system()
	_keep_dropped()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := slot_path(state.mode, int(state.slot))
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		toast("Could not save the game.", "", "bad")
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)
	return true

func parse_save_text(text: String) -> Dictionary:
	var d = JSON.parse_string(text)
	var err := validate_save(d)
	if err != "":
		return {"error": err}
	return {"data": migrate_save(normalize(d))}

func read_slot(mode: String, slot: int):
	var path := slot_path(mode, slot)
	if not FileAccess.file_exists(path):
		return null
	var r := parse_save_text(FileAccess.get_file_as_string(path))
	if r.has("error"):
		return {"corrupt": true, "error": r.error}
	return r.data

func delete_slot(mode: String, slot: int) -> void:
	DirAccess.remove_absolute(slot_path(mode, slot))

func export_slot(mode: String, slot: int) -> String:
	var path := slot_path(mode, slot)
	if not FileAccess.file_exists(path):
		return ""
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var d = read_slot(mode, slot)
	var label: String = str(d.get("property_name", "save")) if d is Dictionary else "save"
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var out := BACKUP_DIR + "%s_slot%d_%s_%s.json" % [mode, slot, label.validate_filename().replace(" ", "_"), stamp]
	DirAccess.copy_absolute(path, out)
	return out

func list_backups() -> Array:
	var out := []
	var dir := DirAccess.open(BACKUP_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".json"):
			out.append(BACKUP_DIR + f)
	out.sort()
	out.reverse()
	return out

func import_save_file(path: String, to_slot: int) -> String:
	var r := parse_save_text(FileAccess.get_file_as_string(path))
	if r.has("error"):
		return "That backup could not be restored: " + r.error + "."
	var d: Dictionary = r.data
	d.slot = to_slot
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var f := FileAccess.open(slot_path(d.mode, to_slot), FileAccess.WRITE)
	if f == null:
		return "Could not write the save file."
	f.store_string(JSON.stringify(d))
	return ""

# ================================================================ sessions
func new_game(opts: Dictionary) -> void:
	state = new_game_state(opts)
	state.weather_tomorrow = roll_weather(2)
	start_session()
	give_starting_kit()
	check_quest_unlocks(true)
	spawn_daily_content(true)
	Radio.morning(null)
	write_save()                     # first checkpoint: Spring 1, 6:00 AM
	if ui:
		ui.open("story_card", {"page": 0})      # Dec 7: Ruth's radio call, then the intro window

func load_game(mode: String, slot: int) -> String:
	var d = read_slot(mode, slot)
	if d == null:
		return "That slot is empty."
	if d.get("corrupt", false):
		return "That save is damaged and could not be loaded (%s). Your other saves are untouched." % d.error
	state = d
	start_session()
	Radio.morning(null)      # older saves: today's bulletin (Dec 2)
	return ""

func build_persistent_maps() -> void:
	maps = {
		"homestead": MapBuilder.homestead(int(state.seed)),
		"house": MapBuilder.house(house_level()),
		"town": MapBuilder.town(int(state.seed)),
		"store": MapBuilder.store(),
		"forge": MapBuilder.forge(),
		"mountain": MapBuilder.mountain(int(state.seed)),
		"ranch": MapBuilder.ranch(),
		"clinic": MapBuilder.room("clinic"),
		"workshop": MapBuilder.room("workshop"),
		"guild": MapBuilder.room("guild"),
	}
	var gh := {"kind": "greenhouse", "x": 8, "y": 3, "w": 7, "h": 6, "door_x": MapBuilder.HOME_GREENHOUSE_DOOR.x, "door_y": MapBuilder.HOME_GREENHOUSE_DOOR.y,
		"warp": {"to": "greenhouse", "tx": 7, "ty": 9, "dir": "up", "requires": "greenhouse"},
		"locked_text": "The old greenhouse. Most of the glass is cracked and vines have taken the benches. Jo at Mercer Workshop could restore it."}
	MapScale.fit_to_art(gh, 1)
	maps.homestead.add_structure(gh)
	maps["greenhouse"] = MapBuilder.room("greenhouse", ["homestead", MapBuilder.HOME_GREENHOUSE_DOOR.x, MapBuilder.HOME_GREENHOUSE_DOOR.y + 1])
	maps.merge(Districts.all_maps(int(state.seed)))
	maps.merge(Halvorsen.all_maps(int(state.seed)))
	maps.merge(Raiders.all_maps(int(state.seed)))
	maps.merge(Coast.all_maps(int(state.seed)))
	maps.merge(Countryside.all_maps(int(state.seed)))      # Dec 25: the farms to the south, and the way to the sea
	maps.merge(Hollow.all_maps(int(state.seed)))      # Dec 7: Cedar Hollow, down the river
	maps.merge(Highlands.all_maps(int(state.seed)))      # Dec 13: Frostback Highlands, up past the Ridge
	maps.merge(Riverside.all_maps(int(state.seed)))
	maps[FarmCave.ID] = FarmCave.build()
	maps[FarmHand.MAP] = FarmHand.trailer(FarmHand.fixed())      # Dec 21
	Angling.add_to_town(maps)
	Restoration.setup(maps)
	# outdoor maps are laid out on a design grid and built at twice the size (see MapScale)
	for sid in MapScale.SCALED:
		if maps.has(sid): maps[sid] = MapScale.upscale(maps[sid])
	Hollow.link_town(maps.get("town"))
	Highlands.link_ridge(maps.get("mountain"))
	MapScale.fix_arrivals(maps)
	TownDress.home_rooms(maps)
	_migrate_scale()
	var old_farm: bool = state.maps_dyn.has("homestead") and state.maps_dyn.homestead.get("objects") is Dictionary
	var grow: bool = old_farm and not state.flags.get("_farm72", false)
	if grow: FarmGrow.move_buildings(maps.homestead, state.get("buildings", []))      # before their insides are made
	for b in state.get("buildings", []):
		maps.homestead.add_structure(b)
		maps[b.kind] = Livestock.interior(b)
	if house_level() >= 3: maps.cellar = MapBuilder.cellar()
	_fit_house(maps.house)
	_sync_house_door()
	for id in maps:
		var m: GameMap = maps[id]
		# a room whose layout changed since this save was made is rebuilt fresh
		if m.layout != "" and state.maps_dyn.has(id) and str(state.maps_dyn[id].get("layout", "")) != m.layout:
			state.maps_dyn.erase(id)
		if state.maps_dyn.has(id) and state.maps_dyn[id].get("objects") is Dictionary:
			var anchors := []
			for kk in m.objects:
				if m.objects[kk].get("anchor", false):
					anchors.append(m.objects[kk])
			m.objects = state.maps_dyn[id].objects
			if not (state.maps_dyn[id].get("soil") is Dictionary):
				state.maps_dyn[id].soil = {}
			m.soil = state.maps_dyn[id].soil
			_reconcile(m, anchors)
		else:
			Spacing.tidy(m)      # Dec 13: a new map: details spaced out, crates stored against something and given looks that fit
			state.maps_dyn[id] = {"objects": m.objects, "soil": m.soil}
		if m.layout != "": state.maps_dyn[id].layout = m.layout
	if grow: FarmGrow.apply(maps.homestead, int(state.seed))      # Dec 14: an older farm moves onto the bigger one
	state.flags["_farm72"] = true
	FarmCave.setup_farm(maps.homestead)      # Dec 21: the old pines and the way into the cave
	Countryside.setup(maps)      # Dec 25: the trail south off the farm and down into Gull Point
	_restore_dropped()
	sync_gates()
	Terrain.setup(maps)
	Yard.setup(maps)            # Dec 13: Jo's work yard, once built (needs the terrain)
	Climate.freeze(maps)        # Dec 13: frozen ponds in winter
	Winter.setup(maps)          # Dec 13: holiday trees and wreaths (winter)
	Winter.power(maps)          # Dec 13: the wind turbines on the Ridge that power the town
	PathShape.setup(maps)       # Dec 12, 17:22: dirt paths worn into the grass here and there (once per world)
	RiverPosts.setup(maps)      # Dec 5: guard posts on the town's riverbanks (needs the terrain)
	TownDress.backstop(maps)    # Dec 13: the wall and sandbags behind the militia drill targets
	ZooDress.setup(maps)        # Dec 6
	Climate.dress(maps)         # Dec 13: what grows only at the north or south end (once per world): Modern Zoo pieces about the world (needs the terrain)
	Coast.dress_dec12(maps)     # Dec 12: more LimeZu sea rocks, arches, bobbing buoys and dune plants
	TallGrass.setup(maps)       # Dec 7: tall grass in the wild places
	Spacing.tidy_details(maps)  # Dec 13: once per world, rocks, sticks, pebbles and flowers kept apart
	Festivals.setup(maps)
	Refugees.setup(maps)
	Relics.migrate()
	_fix_lift()
	_fix_scythe()
	_fix_watchtower()
	_fix_trade_crate()
	Relics.daily()
	# older saves: clear anything sitting where a newer building now stands
	for id in ["homestead", "town"] + Districts.DISTRICTS.keys():
		var mm: GameMap = maps[id]
		for st in mm.structures:
			var tiles := []
			for y in range(st.y, st.y + st.h):
				for x in range(st.x, st.x + st.w):
					tiles.append(Vector2i(x, y))
			for y in range(st.door_y + 1, st.door_y + (1 if st.get("no_doorstep", false) else 3)):       # keep the doorstep clear too
				for x in range(st.door_x - 1, st.door_x + 2):
					tiles.append(Vector2i(x, y))
			for t in tiles:
				var o = mm.get_obj(t.x, t.y)
				if o != null and not Data.obj_defs.get(o.type, {}).get("fixture", false):
					mm.remove_obj(t.x, t.y)

## Older saves: put back fixed things a newer version added (district gates,
## updated signs) and clear trees and weeds off newly built roads.
## Saves made before the outdoor maps doubled: the farm keeps what you built and planted, moved onto the
## new grid; the other scaled maps are rebuilt fresh; farm buildings move with the farm.
## Dec 2: the lift by the mine is two tiles wide and set into the cliff (row 4). Older saves had a one-tile lift,
## or a two-tile one standing on the grass in front of the cliff.
## Dec 7: the starting Scythe was taken over by a weapon of the same name, so it wore down, could break for good in
## Survivor Mode and could be thrown away. It's a tool again (the weapon is now the War Scythe): stacks lose their
## wear, and anyone who lost theirs gets one back, once.
func _fix_scythe() -> void:
	if inv().all(func(x): return x == null): return      # a new game: the starting kit comes after the world is built
	var found := false
	var stacks: Array = inv().duplicate()
	for mid in maps:
		for k in maps[mid].objects:
			var o: Dictionary = maps[mid].objects[k]
			if o.get("items") is Array: stacks.append_array(o.items)
	for s in stacks:
		if s is Dictionary and str(s.get("id", "")) == "scythe":
			found = true
			for key in ["dur", "broken", "mag"]: s.erase(key)
	if not found and not state.flags.get("scythe_back", false) and not sandbox_on():
		state.flags.scythe_back = true
		add_item("scythe", 1, {"silent": true})

## Dec 12: the craftable Watchtower was taken out of the game (Daniel: "Remove watchtower"; it never did anything).
## Older saves: one in a pack or a box becomes what it cost (60 wood, 20 hardwood, 5 rope each, in the pack or the
## box it was in), and a placed one is taken down and its materials put in your pack.
const WATCHTOWER_REFUND := [["wood", 60], ["hardwood", 20], ["rope", 5]]
func _fix_watchtower() -> void:
	var back := 0
	for i in inv().size():
		var s = inv()[i]
		if s is Dictionary and str(s.get("id", "")) == "watchtower":
			back += int(s.get("qty", 1))
			inv()[i] = null
	for mid in maps:
		var m: GameMap = maps[mid]
		for k in m.objects.keys():
			var o: Dictionary = m.objects[k]
			if str(o.get("type", "")) == "watchtower":
				back += 1
				m.remove_obj(int(o.x), int(o.y))
				continue
			if o.get("items") is Array:
				for j in o.items.size():
					var s = o.items[j]
					if s is Dictionary and str(s.get("id", "")) == "watchtower":
						var cnt := int(s.get("qty", 1))
						o.items[j] = null
						for r in WATCHTOWER_REFUND: add_item(str(r[0]), int(r[1]) * cnt, {"list": o.items, "silent": true})
	for r in WATCHTOWER_REFUND:
		if back > 0: add_item(str(r[0]), int(r[1]) * back, {"silent": true})

## Dec 8: the trade crate is two tiles wide now (LimeZu's crate), with a sign beside it saying what it's for.
## Older saves: widen it if the tile to its right is free, and put the sign on a free tile next to it.
const TRADE_SIGN := "TRADE CRATE: put in anything you want to sell. Hal collects it overnight and leaves the gold for you in the morning."
func _fix_trade_crate() -> void:
	var m: GameMap = maps.get("homestead")
	if m == null: return
	var box = null
	for kk in m.objects.keys():
		if str(m.objects[kk].get("type", "")) == "shipping_box": box = m.objects[kk]
	if box == null: return
	var bx := int(box.x)
	var by := int(box.y)
	var free := func(x: int, y: int) -> bool:
		return m.in_bounds(x, y) and not m.objects.has(GameMap.k(x, y)) and not m.is_solid(x, y) and str(m.tile_at(x, y)) in ["grass", "dirt", "sand", "pave"]
	if int(box.get("w", 1)) < 2 and free.call(bx + 1, by):
		var keep: Dictionary = box.duplicate(true)
		m.remove_obj(bx, by)
		keep.w = 2
		m.add_obj(bx, by, "shipping_box", keep)
	for kk in m.objects.keys():
		if m.objects[kk].get("trade_sign", false): return
	var w := int(m.get_obj(bx, by).get("w", 1)) if m.get_obj(bx, by) != null else 1
	for c in [Vector2i(bx + w, by), Vector2i(bx - 1, by), Vector2i(bx + w, by + 1), Vector2i(bx, by + 1)]:
		if free.call(c.x, c.y):
			m.add_obj(c.x, c.y, "sign", {"text": TRADE_SIGN, "trade_sign": true})
			return

func _fix_lift() -> void:
	var mt: GameMap = maps.get("mountain")
	if mt == null: return
	for k in mt.objects.keys():
		var o: Dictionary = mt.objects[k]
		if o.type == "mine_lift" and (int(o.get("w", 1)) == 1 or int(o.y) != 4):
			mt.remove_obj(int(o.x), int(o.y))
			if mt.get_obj(23, 4) == null and mt.get_obj(24, 4) == null:
				mt.add_obj(23, 4, "mine_lift", {"w": 2})
			return

func _migrate_scale() -> void:
	if int(state.get("map_scale", 0)) >= MapScale.VERSION:
		return
	for sid in MapScale.SCALED:
		if not state.maps_dyn.has(sid): continue
		var sc = MapScale.f(sid)
		if sid != "homestead":
			state.maps_dyn.erase(sid)
			continue
		var old_objs: Dictionary = state.maps_dyn[sid].get("objects", {})
		var tmp := GameMap.new("tmp", 2000, 2000, "grass")
		for kk in old_objs:
			var o: Dictionary = old_objs[kk]
			if o.type == "part": continue
			var e: Dictionary = o.duplicate(true)
			e.erase("x"); e.erase("y")
			tmp.add_obj(int(o.x) * sc, int(o.y) * sc, o.type, e)
		state.maps_dyn[sid].objects = tmp.objects
		var old_soil: Dictionary = state.maps_dyn[sid].get("soil", {})
		var ns := {}
		for kk in old_soil:
			var p := GameMap.unk(kk)
			ns[GameMap.k(p.x * sc, p.y * sc)] = old_soil[kk]
		state.maps_dyn[sid].soil = ns
	for b in state.get("buildings", []):
		for key in ["x", "y", "door_x", "door_y"]:
			if b.has(key): b[key] = int(b[key]) * MapScale.f("homestead")
		if b.has("door_y"): b.door_y = int(b.y) + int(b.h) - 1
	state.map_scale = MapScale.VERSION

func _reconcile(m: GameMap, anchors: Array) -> void:
	for a in anchors:
		var o = m.objects.get(GameMap.k(int(a.x), int(a.y)))
		if o != null and o.type == a.type and str(o.get("text", "")) == str(a.get("text", "")):
			continue
		m.remove_obj(int(a.x), int(a.y))
		m.objects.erase(GameMap.k(int(a.x), int(a.y)))
		m.add_obj(int(a.x), int(a.y), a.type, a)
	for rc in m.purge:
		for kk in m.objects.keys():
			var o2 = m.objects.get(kk)
			if o2 != null and o2.type in ["tree", "pine", "weeds", "twig", "rock", "stump", "boulder", "forage", "dig_spot"] and rc.has_point(Vector2i(int(o2.x), int(o2.y))):
				m.remove_obj(int(o2.x), int(o2.y))

## District gates in town stand open once that district is unlocked.
func sync_gates() -> void:
	for mid in ["town", "riverlands"]:
		if not maps.has(mid): continue
		for kk in maps[mid].objects:
			var o: Dictionary = maps[mid].objects[kk]
			if o.type == "district_gate":
				o.open = state.unlocked.get(o.region, false)

func unlock_region(id: String, silent := false) -> void:
	state.unlocked[id] = true
	state.flags["open_" + id] = true
	sync_gates()
	if not silent:
		toast("%s is open: %s" % [Districts.UNLOCKS[id].gate, region_title(id)], "", "gold")

## A region's name for messages (the three districts, or the coast).
func region_title(id: String) -> String:
	if Districts.DISTRICTS.has(id): return Districts.DISTRICTS[id].name
	if id == "coast": return Coast.OUT.name
	if id == Hollow.OUT.id: return Hollow.OUT.name
	if id == Highlands.OUT.id: return Highlands.OUT.name
	return id.capitalize()

func start_session() -> void:
	gear_changed()
	apply_carry()
	build_persistent_maps()
	FarmHand.sync_npc()      # Dec 21: a hired farm hand is one of the neighbours
	player = {"pos": Vector2.ZERO, "dir": "down", "frame": 0, "walk_t": 0.0, "moving": false, "swing": null, "iframes": 0.0, "kb": Vector2.ZERO}
	npcs = {}
	for id in Data.npcs:
		npcs[id] = {"id": id, "map": "", "pos": Vector2.ZERO, "dir": "down", "path": null, "entry": null, "frame": 0, "walk_t": 0.0}
	enemies = []; particles = []; floaters = []; projectiles = []; arcs = []; bombs = []; fires = []
	fishing = null; charge = null; paused = false; clock_acc = 0.0; mountain_night_spawned = false
	pool_ammo()      # Adventure Mode: ammo in the pack moves to the ammo pouch (older saves too)
	fit_footprints()      # Dec 12: LimeZu crafting tables take their real size
	screen = "game"
	change_map("house", 2, 4, "down", {"silent": true})
	sync_npcs()
	sync_animals(true)
	if ui:
		ui.enter_game()
		ui.fade_in(0.9)      # Dec 25: the farm fades up from black
	Sfx.play_music(season())
	state_loaded.emit()

# ================================================================ the weapons sandbox
## True while you're in the hidden weapons sandbox (see Sandbox).
func sandbox_on() -> bool:
	return not state.is_empty() and state.get("sandbox", false)

# ---------------------------------------------------------------- ammo (Dec 12, Daniel: "we need to decide how picked
# up ammo attaches itself to the weapon in hand")
# Adventure Mode: ammo takes no pack slot. It goes into an ammo pouch (state.ammo_pool), one count per ammo type.
# Survivor Mode: ammo stays in the pack and takes room. Either way every weapon that uses a type shows (loaded + what you
# carry) and reloads by itself from it, so two guns using the same rounds share them.
const POOL_SKIP := ["stone"]      # slingshot stones are a building material too: they stay in the pack

## True when this item goes into the ammo pouch instead of the pack.
func pooled(id: String) -> bool:
	return not state.is_empty() and str(state.get("mode", "")) == "adventure" and not sandbox_on() \
		and is_ammo(id) and not POOL_SKIP.has(id)

func pool_count(id: String) -> int:
	if state.is_empty() or not state.has("ammo_pool"): return 0
	return int(state.ammo_pool.get(id, 0))

## Moves any ammo sitting in the pack into the pouch (Adventure Mode). Run on load and now and then while playing,
## so ammo taken out of a chest ends up there too.
func pool_ammo() -> void:
	if state.is_empty() or str(state.get("mode", "")) != "adventure" or sandbox_on(): return
	var list := inv()
	for i in list.size():
		var s = list[i]
		if s != null and pooled(str(s.id)):
			if not state.has("ammo_pool"): state.ammo_pool = {}
			state.ammo_pool[s.id] = pool_count(str(s.id)) + int(s.qty)
			list[i] = null

## What a weapon can still fire: rounds loaded plus everything carried that it takes (for a chainsaw, each can is a
## full tank).
func ammo_total(s: Dictionary) -> int:
	if not Data.weapons.has(str(s.id)): return 0
	var wd: Dictionary = Data.weapons[s.id]
	var n := int(mag_of(s))
	for a in Arsenal.ammo_ids(wd):
		var c := count_item(a)
		n += c * int(wd.mag) if wd.mode == "saw" else c
	return n

var _ammo_ids := {}
func is_ammo(id: String) -> bool:
	if _ammo_ids.is_empty():
		for w in Data.weapons:
			for a in Arsenal.ammo_ids(Data.weapons[w]):
				_ammo_ids[a] = true
	return _ammo_ids.has(id)

## Opens the sandbox from the title screen: a throwaway game that is never saved.
func start_sandbox() -> void:
	state = new_game_state({"mode": "adventure", "slot": 0, "name": "Tester", "look": Data.default_look.duplicate(true), "property_name": "Sandbox"})
	state.sandbox = true
	state.time = 720
	state.inv_size = 36
	while state.inventory.size() < 36: state.inventory.append(null)
	for wid in ["baseball_bat", "pistol_9mm", "recurve_bow"]:
		add_item(wid, 1, {"silent": true})
	start_session()
	maps["sandbox"] = Sandbox.build()
	change_map("sandbox", Sandbox.START.x, Sandbox.START.y, "down", {"silent": true})
	if ui:
		ui.banner("Weapons sandbox")
		toast("Weapons sandbox: nothing here is saved. Press K to spawn infected.", "", "gold")

func quit_to_title() -> void:
	screen = "title"
	state = {}
	map = null
	paused = false
	Sfx.stop_music()
	if ui:
		ui.show_title()

# ================================================================ maps
var no_spawn_once := false     # waking in a safehouse: nothing comes back in overnight

func change_map(id: String, tx: int, ty: int, dir: String, opts := {}) -> void:
	var m: GameMap
	if id == "mine":
		mine_visit += 1
		var fl: int = opts.floor
		m = MapBuilder.mine_floor(fl, int(state.seed), int(state.day), mine_visit)
		tx = m.entry.x
		ty = m.entry.y + (0 if m.is_solid(m.entry.x, m.entry.y + 1) else 1)
		dir = "down"
		if fl > int(state.mine.deepest):
			state.mine.deepest = fl
		if (fl % Balance.mining.lift_every == 0 or fl == 1) and not state.mine.lifts.has(fl):
			state.mine.lifts.append(fl)
			toast("Lift checkpoint unlocked: Floor %d" % fl, "", "gold")
		quest_event("mine_floor", {"floor": fl})
	else:
		m = maps[id]
	_recover_thrown()
	if not event.is_empty() and event.get("map", "") != id:
		fail_event("You left the overpass. The bus won't come without a clear road. Light the flare again to retry.")
	map = m
	if id == FarmCave.ID and not state.is_empty(): FarmCave.entered()
	if id == "kessler_place" and not state.is_empty(): Countryside.entered()
	if not player.is_empty(): player.erase("sit")
	if Decorate.on: Decorate.finish()
	if m.indoor:
		MapBuilder.orient_chairs(m)      # older saves keep their own chairs: turn them to their tables too
		Dresser.dress(m)      # rooms get their pictures, rugs and clutter (Dec 2)
	player.pos = Vector2(tx * 16 + 8, ty * 16 + 14)
	player.dir = dir
	player.swing = null
	player.kb = Vector2.ZERO
	enemies = []
	projectiles = []
	arcs = []
	bombs = []
	fires = []
	player.reload = null
	player.boomerangs = 0
	fishing = null
	charge = null
	last_warp_tile = GameMap.k(tx, ty)
	mountain_night_spawned = false
	no_spawn_once = opts.get("no_spawn", false)
	if id == "dry_creek" and not state.is_empty() and not state.flags.has("met_raiders_day"):
		state.flags.met_raiders_day = int(state.day)
	if world:
		world.on_map_changed()
	no_spawn_once = false
	if not state.is_empty():
		contract_event("enter", {"map": id})
	if not opts.get("silent", false):
		Sfx.play("ladder" if id == "mine" else "door")
		if ui: ui.fade_in(0.3)      # Dec 25
		var label := ""
		if id == "mine": label = "Old Mine, Floor %d (%s)" % [m.floor_n, m.band.name]
		elif id == "homestead": label = state.property_name
		else: label = Data.location_names.get(id, "")
		if label != "" and ui:
			ui.banner(label)

## Things you dropped stay where they fell, even after saving and loading (kept in maps_dyn[map].dropped).
func _keep_dropped() -> void:
	for id in maps:
		if not state.maps_dyn.has(id): continue
		var keep := []
		for d in maps[id].drops:
			if d.get("dropped", false):
				keep.append({"id": d.id, "qty": int(d.qty), "x": float(d.pos.x), "y": float(d.pos.y), "extra": d.get("extra", {})})
		if keep.is_empty(): state.maps_dyn[id].erase("dropped")
		else: state.maps_dyn[id].dropped = keep

func _restore_dropped() -> void:
	for id in maps:
		if not state.maps_dyn.has(id): continue
		for d in state.maps_dyn[id].get("dropped", []):
			if not Data.items.has(str(d.id)): continue
			maps[id].drops.append({"id": str(d.id), "qty": int(d.qty), "pos": Vector2(float(d.x), float(d.y)), "z": 0.0, "vz": 0.0,
				"vel": Vector2.ZERO, "t": 1.0, "dropped": true, "extra": d.get("extra", {})})

## Drops a stack (or part of it) from the pack at your feet. You can pick it up again by walking back over it.
func drop_from_slot(i: int, n: int) -> bool:
	var s = inv()[i] if i >= 0 and i < inv().size() else null
	if s == null or n <= 0 or map == null or player == null:
		return false
	if item_flags(s.id).protected:
		toast("You'd better keep the %s." % Data.items[s.id].name, s.id, "warn")
		return false
	n = mini(n, int(s.qty))
	var extra := stack_extras(s)
	var face := {"left": Vector2(-10, 0), "right": Vector2(10, 0), "up": Vector2(0, -8), "down": Vector2(0, 8)}.get(str(player.get("dir", "down")), Vector2.ZERO) as Vector2
	map.drops.append({"id": s.id, "qty": n, "pos": player.pos + face + Vector2(0, -2), "z": 4.0, "vz": 30.0, "vel": face * 2.0, "t": 0.0,
		"dropped": true, "hold": true, "extra": extra})
	remove_from_slot(i, n)
	Sfx.play("bag_drop")
	toast("Dropped %d %s" % [n, Data.items[s.id].name], s.id)
	return true

## Leaving a map: knives, axes and javelins you threw come back with you.
func _recover_thrown() -> void:
	var back := []
	for pr in projectiles:
		if pr.has("stack") and pr.get("kind", "") in ["knife", "axe", "javelin"]:
			back.append(pr.src)
	if map != null:
		for d in map.drops:
			if d.get("retrieve", false):
				back.append(d.id)
		map.drops = map.drops.filter(func(d): return not d.get("retrieve", false))
	for id in back:
		for s in inv():
			if s != null and s.id == id and mag_of(s) < float(Data.weapons[id].mag):
				s.mag = mag_of(s) + 1
				break

func location_name() -> String:
	if map == null:
		return ""
	if map.id == "mine": return "Old Mine, Floor %d" % map.floor_n
	if map.id == "homestead": return state.property_name
	return Data.location_names.get(map.id, map.id)

# ================================================================ clock
func overlay_open() -> bool:
	return ui != null and ui.overlay_open()

func is_clock_paused() -> bool:
	return screen != "game" or sandbox_on() or paused or overlay_open() or (fishing != null and fishing.phase == "mini")

func update_clock(dt: float) -> void:
	if is_clock_paused():
		return
	clock_acc += dt
	while clock_acc >= Balance.time.real_sec_per_10_min and screen == "game" and not overlay_open():
		clock_acc -= Balance.time.real_sec_per_10_min
		tick10()

func tick10() -> void:
	expire_buffs()
	FirstWeek.check_reward()
	conditions_tick10()
	pool_ammo()      # ammo taken out of a chest ends up in the pouch (Adventure Mode)
	check_achievements()
	if state.get("frost_night", false) and int(state.time) >= 1080 and int(state.flags.get("frost_warned", -1)) != int(state.day):
		state.flags.frost_warned = int(state.day)
		toast("It's turning cold. Frost tonight: cover young crops with Frost Cloth.", "frost_cloth", "warn")
	state.time = int(state.time) + 10
	survival_tick(10)
	if state.time == Balance.time.midnight:
		toast("It's midnight. You're getting very tired. Head to bed before 2:00 am.", "", "warn")
	if state.time == Balance.time.midnight + 60:
		toast("1:00 am. You can barely keep your eyes open.", "", "warn")
	if map and (map.id == "mountain" or map.foes.has("night")) and state.time >= 1200 and not mountain_night_spawned and world:
		world.spawn_night_infected()
	if state.time == 1200:
		start_generators(maps.homestead)
	if int(state.time) in [Balance.animals.outside_start, Balance.animals.outside_end]:
		sync_animals()
	raid_tick()
	Raiders.farm_raid_tick()
	if state.time >= Balance.time.pass_out:
		pass_out()



# ================================================================ injuries and sickness
## See scripts/world/injuries.gd for what each condition does and what treats it.
func conditions() -> Dictionary:
	if not (state.get("conditions") is Dictionary): state.conditions = {}
	return state.conditions

func injury_mult() -> float:
	return float(mode_cfg().get("injury_mult", 1.0))

func add_condition(k: String, silent := false) -> void:
	var c := conditions()
	var I: Dictionary = Balance.injuries
	match k:
		"bleed":
			c.bleed = {"until": abs_min() + int(I.bleed_minutes), "risk": float(c.get("bleed", {}).get("risk", 1.0)) if c.has("bleed") else 1.0}
			c.dirty = {"risk": 1.0}
		"wound", "fracture", "sick":
			if c.has(k): return
			c[k] = {"day": int(state.day)}
		"chilled":
			if c.has(k): return
			c[k] = {"since": abs_min()}
	state.energy = minf(float(state.energy), max_energy())
	if not silent:
		var msg := {"bleed": "You're bleeding! Bandage it.", "fracture": "Something snaps. Your limb is broken: you'll be slow until you splint it.", "wound": "Your wound is infected.", "sick": "You feel sick.", "chilled": "You're chilled to the bone. Get indoors or near a fire."}
		toast(msg.get(k, Injuries.NAMES[k]), "", "bad")

func cure_condition(k: String) -> bool:
	var c := conditions()
	if k == "blood_loss":
		var had := int(c.get("blood_loss", 0)) > 0
		c.erase("blood_loss")
		return had
	if c.has(k):
		c.erase(k)
		return true
	return false

## A hit from the infected can start bleeding or break a limb.
func injure_from_hit(dmg: float, kind: String) -> void:
	if state.is_empty() or dmg <= 0: return
	var I: Dictionary = Balance.injuries
	var m := injury_mult()
	if kind in ["bite", "hit", "shot"] and rng.randf() < float(I.bleed_chance) * m:
		add_condition("bleed")
	if kind in ["bite", "hit", "blast"] and dmg >= float(I.fracture_hit) and rng.randf() < float(I.fracture_chance) * m:
		add_condition("fracture")

## Using a medical item (called from eat_item).
func apply_treatment(id: String, parts: Array) -> void:
	var T: Dictionary = Data.items[id].treat
	var c := conditions()
	if T.get("stop", false) and cure_condition("bleed"):
		parts.append("bleeding stopped")
	if T.has("clean") and c.has("dirty"):
		c.dirty.risk = float(c.dirty.risk) * float(T.clean)
		parts.append("wound cleaned")
	for k in T.get("cure", []):
		if cure_condition(k):
			parts.append({"wound": "infection cured", "sick": "you feel better", "fracture": "limb set", "blood_loss": "blood restored"}.get(k, k))
	if T.get("full", false):
		c.erase("dirty")
		state.health = max_health()
		parts.append("fully healed")
	if T.has("painkiller"):
		add_buff("painkillers", 1.0, int(T.painkiller))
		parts.append("pain dulled for %d min" % int(T.painkiller))
	if T.get("vitamins", false):
		add_buff("max energy", 0.1, 1440)
		parts.append("+10% max energy for a day")
	if T.get("clean_buff", false):
		add_buff("clean", float(Balance.injuries.soap_clean), 1440)
		parts.append("clean for a day")
	if T.has("burn_resist"):
		add_buff("burn resistance", 0.5, 60)
		parts.append("-50% burn damage for an hour")
	if T.get("antiviral", false) and c.has("turning"):
		# Dec 2: within a day of the bite it cures the turn; later it only buys time
		if abs_min() - int(c.turning.since) <= int(Balance.bites.antiviral_cure_hours) * 60:
			c.erase("turning")
			c.sick = {"day": int(state.day)}
			parts.append("the turn is stopped (you'll have a fever for a while; sleeping saves again)")
		else:
			c.turning.until = int(c.turning.until) + int(Balance.bites.antiviral_cure_hours) * 60
			parts.append("too late to cure it, but it slows the turn by a day")
	if T.has("purify"):
		var n: int = min(count_item("dirty_water"), int(T.purify))
		if n > 0:
			remove_item("dirty_water", n)
			add_item("water_bottle", n, {"silent": true})
			parts.append("purified %d dirty water" % n)
		else:
			parts.append("no dirty water to purify")

## Every 10 game minutes: bleeding wears off, winter nights chill you.
func conditions_tick10() -> void:
	if state.is_empty() or map == null: return
	var c := conditions()
	var I: Dictionary = Balance.injuries
	state.energy = minf(float(state.energy), max_energy())
	if c.has("bleed") and abs_min() >= int(c.bleed.until):
		c.erase("bleed")
		toast("The bleeding has stopped by itself. Keep the wound clean.")
	# Dec 7: you shiver out in the cold and cough when you're sick
	if c.has("chilled") and randf() < 0.35: Sfx.voice("frozen")
	elif (c.has("sick") or c.has("wound")) and randf() < 0.25: Sfx.voice("cough")
	if c.has("turning"):
		# Dec 2: the turn runs down; in the last hours it costs health; at the end you turn
		var left: int = int(c.turning.until) - abs_min()
		if left <= 0:
			turn_now()
			return
		if left <= int(Balance.bites.late_hours) * 60:
			state.health = maxf(1.0, float(state.health) - float(Balance.bites.late_hp_per_10min))
			if not c.turning.get("warned", false):
				c.turning.warned = true
				toast("The fever is burning you up. You don't have long. An Antiviral, now.", "", "bad")
	var t := int(state.time)
	var blizzard: bool = state.weather == "blizzard"       # Dec 2: a blizzard chills you day or night, and twice as fast
	var cold: bool = season() == "winter" and map.outdoor and (t >= 1080 or t < 420 or blizzard) and buff("cold resistance") <= 0 and not near_fire()
	if cold:
		if not c.has("chilled"):
			add_condition("chilled")
		state.energy = maxf(0.0, float(state.energy) - float(I.chill_energy_per_10min) * (2.0 if blizzard else 1.0))
		if abs_min() - int(c.chilled.since) >= int(I.chill_sick_after) / (2 if blizzard else 1) and not c.has("sick") and rng.randf() < 0.1 * injury_mult():
			add_condition("sick")
	elif c.has("chilled"):
		c.erase("chilled")
		toast("You warm up.")

func near_fire() -> bool:
	var pt := Vector2i(int(player.pos.x) / 16, int(player.pos.y - 4) / 16)
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var o = map.get_obj(pt.x + dx, pt.y + dy)
			if o != null and (o.type in ["campfire", "campfire_ring", "fire_pit", "generator"] or Data.obj_defs.get(o.type, {}).get("light", 0) > 0 and Data.obj_defs.get(o.type, {}).get("station", "") == "stove"):
				return true
	return false

## Overnight: uncleaned wounds may turn, infections hurt, sickness and breaks heal slowly.
func conditions_overnight(rep: Dictionary) -> void:
	var c := conditions()
	var I: Dictionary = Balance.injuries
	var day := int(state.day)
	c.erase("bleed")
	c.erase("chilled")
	if c.has("dirty"):
		var risk: float = float(I.wound_chance) * float(c.dirty.risk) - buff("clean")
		if not c.has("wound") and rng.randf() < risk * injury_mult():
			c.wound = {"day": day}
			rep.lines.append("Your wound got infected overnight. Antibiotics will clear it.")
		c.erase("dirty")
	if c.has("wound"):
		if day - int(c.wound.day) >= int(I.wound_heal_days):
			c.erase("wound")
			rep.lines.append("Your infected wound has finally cleared up on its own.")
		else:
			state.health = maxf(10.0, float(state.health) - float(I.wound_morning_hp))
			rep.lines.append("Your infected wound throbs (-%d health). Antibiotics would clear it." % int(I.wound_morning_hp))
	if c.has("sick") and day - int(c.sick.day) >= int(I.sick_days):
		c.erase("sick")
		rep.lines.append("You feel better today.")
	if c.has("fracture") and day - int(c.fracture.day) >= int(I.fracture_heal_days):
		c.erase("fracture")
		rep.lines.append("Your broken limb has knitted back together.")
	if int(c.get("blood_loss", 0)) > 0:
		c.blood_loss = max(0, int(c.blood_loss) - int(I.blood_loss_recover))
		if int(c.blood_loss) == 0: c.erase("blood_loss")
	state.health = minf(float(state.health), max_health())
	state.energy = minf(float(state.energy), max_energy())

# ================================================================ crop care: quality, frost, pests, crows
func has_obj_at(m: GameMap, kk: String, type: String) -> bool:
	var o = m.objects.get(kk)
	return o != null and o.type == type

## Frost comes on some nights in the first and last 8 days of spring and autumn.
func roll_frost(day: int) -> bool:
	if day <= int(Balance.crop_care.grace_days): return false
	var sn := season(day)
	var dos := day_of_season(day)
	var early: bool = sn == "spring" and dos <= 8
	var late: bool = sn == "autumn" and dos >= Balance.calendar.days_per_season - 7
	if not (early or late): return false
	var r := RandomNumberGenerator.new()
	r.seed = int(state.seed) * 7919 + day * 104729
	return r.randf() < Balance.crop_care.frost_chance

## Frost, pests and crows overnight. Returns {"stunted": [crops that don't grow tonight]}.
func crop_care_overnight(rep: Dictionary) -> Dictionary:
	var C: Dictionary = Balance.crop_care
	var day := int(state.day)
	var stunted := []
	if day <= int(C.grace_days):
		return {"stunted": stunted}
	var frosted := 0
	var frost_killed := 0
	var new_pests := 0
	var pest_killed := 0
	var crows := 0
	for id in maps:
		var m: GameMap = maps[id]
		if not m.outdoor: continue
		var scarers := []
		for ok in m.objects:
			var so: Dictionary = m.objects[ok]
			if Data.obj_defs.get(so.type, {}).has("scare"):
				scarers.append(Vector2(int(so.x), int(so.y)))
		var growing := []
		for kk in m.soil.keys():
			var s: Dictionary = m.soil[kk]
			var c = s.get("crop")
			if c == null or c.get("dead", false): continue
			growing.append(kk)
			var framed := has_obj_at(m, kk, "cold_frame")
			# frost: sets crops back two days; seedlings can die
			if state.get("frost_last_night", false) and not framed and int(s.get("frost_until", -1)) < day and not Data.crops[c.id].seasons.has("winter"):
				if int(c.g) <= 1 and not c.get("regrown", false) and rng.randf() < C.frost_kill_seedling:
					c.dead = true
					frost_killed += 1
					continue
				c.g = max(0, int(c.g) - 2)
				stunted.append(c)
				frosted += 1
			# pests: an infested crop stops growing, spreads, and dies after a few days
			if c.has("pests"):
				if day - int(c.pests) >= C.pest_days_to_kill:
					c.dead = true
					pest_killed += 1
					continue
				stunted.append(c)
				var t := GameMap.unk(kk)
				for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nk := GameMap.k(t.x + dv.x, t.y + dv.y)
					var ns = m.soil.get(nk)
					if ns != null and ns.get("crop") != null and not ns.crop.get("dead", false) and not ns.crop.has("pests") and int(ns.get("pest_until", -1)) < day and rng.randf() < C.pest_spread:
						ns.crop.pests = day
						new_pests += 1
			elif int(s.get("pest_until", -1)) < day and not framed and rng.randf() < float(C.pest_chance.get(season(), 0.0)):
				c.pests = day
				new_pests += 1
		# crows go for unprotected crops on bigger fields
		if id == "homestead" and growing.size() >= C.crow_min_crops and rng.randf() < C.crow_chance:
			var targets := growing.filter(func(kk2):
				var t2 := GameMap.unk(kk2)
				var cc = m.soil[kk2].get("crop")
				if cc == null or cc.get("dead", false) or has_obj_at(m, kk2, "cold_frame"): return false
				return not scarers.any(func(p): return p.distance_to(Vector2(t2)) <= 8.0))
			targets.shuffle()
			for i in min(targets.size(), 1 + growing.size() / 30):
				m.soil[targets[i]].crop = null
				crows += 1
	if frosted + frost_killed > 0:
		rep.lines.append("Frost last night set back %d crop%s%s. Frost Cloth or a Cold Frame protects them." % [frosted + frost_killed, "" if frosted + frost_killed == 1 else "s", " and killed %d seedling%s" % [frost_killed, "" if frost_killed == 1 else "s"] if frost_killed > 0 else ""])
	if new_pests > 0:
		rep.lines.append("Pests got into %d crop%s. Pest Spray clears them; untreated crops die in %d days." % [new_pests, "" if new_pests == 1 else "s", int(C.pest_days_to_kill)])
	if pest_killed > 0:
		rep.lines.append("Pests killed %d crop%s." % [pest_killed, "" if pest_killed == 1 else "s"])
	if crows > 0:
		rep.lines.append("Crows ate %d of your crops. A Scarecrow keeps them off within 8 tiles." % crows)
	return {"stunted": stunted}

# ================================================================ farm buildings and animals
## Coops, barns and hutches (see scripts/world/livestock.gd), plus doghouses and house cats.
func has_building(kind: String) -> bool:
	return state.get("buildings", []).any(func(b): return b.kind == kind)

func get_building_rec(kind: String):
	for b in state.get("buildings", []):
		if b.kind == kind: return b
	return null

## The footprint a building kit would cover if used now (in front of the player).
## Dec 12: where a placeable lands. One tile for most things; LimeZu's crafting tables are bigger (obj def fw x fh),
## laid out away from you like a building kit.
func place_rect(place: String, t: Vector2i, dir: String) -> Rect2i:
	var d: Dictionary = Data.obj_defs.get(place, {})
	var sz := Vector2i(int(d.get("fw", 1)), int(d.get("fh", 1)))
	if sz == Vector2i.ONE: return Rect2i(t, sz)
	var hx: int = (sz.x - 1) / 2
	match dir:
		"up": return Rect2i(t.x - hx, t.y - sz.y + 1, sz.x, sz.y)
		"down": return Rect2i(t.x - hx, t.y, sz.x, sz.y)
		"left": return Rect2i(t.x - sz.x + 1, t.y - sz.y + 1, sz.x, sz.y)
		_: return Rect2i(t.x, t.y - sz.y + 1, sz.x, sz.y)

## Every tile of the footprint is free, on one level, off steps, and not where you stand.
func place_fits(m: GameMap, r: Rect2i, me: Vector2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not m.in_bounds(x, y) or not m.tile_free(x, y) or m.is_ramp(x, y): return false
			if m.level(x, y) != m.level(r.position.x, r.position.y): return false
			if Vector2i(x, y) == me: return false
	return true

## Older saves: crafting tables placed when everything took one tile grow to their new size where there's room
## (to the right and up first), so the bigger picture doesn't sit over its neighbours.
func fit_footprints() -> void:
	for id in maps:
		var m: GameMap = maps[id]
		for o in m.objects.values().duplicate():
			if not (o is Dictionary) or o.get("type", "") == "part": continue
			var d: Dictionary = Data.obj_defs.get(str(o.type), {})
			var fw: int = int(d.get("fw", 1)); var fh: int = int(d.get("fh", 1))
			if fw * fh <= 1 or int(o.get("w", 1)) * int(o.get("h", 1)) > 1: continue
			var x0 := int(o.x); var y0 := int(o.y)
			for oy in range(0, fh):
				var done := false
				for ox in range(0, fw):
					var r := Rect2i(x0 - ox, y0 - oy, fw, fh)
					var ok := true
					for y in range(r.position.y, r.end.y):
						for x in range(r.position.x, r.end.x):
							if Vector2i(x, y) == Vector2i(x0, y0): continue
							if not m.in_bounds(x, y) or not m.tile_free(x, y) or m.is_ramp(x, y): ok = false
					if not ok: continue
					var keep: Dictionary = o.duplicate(true)
					m.remove_obj(x0, y0)
					keep.erase("x"); keep.erase("y"); keep.erase("type")
					keep.w = fw; keep.h = fh
					m.add_obj(r.position.x, r.position.y, str(o.type), keep)
					done = true
					break
				if done: break

func building_rect(kind: String, t: Vector2i, dir: String) -> Rect2i:
	var sz := Vector2i(int(Livestock.BUILDINGS[kind].size[0]), int(Livestock.BUILDINGS[kind].size[1]))
	var hx := sz.x / 2 - 1
	match dir:
		"up": return Rect2i(t.x - hx, t.y - sz.y + 1, sz.x, sz.y)
		"down": return Rect2i(t.x - hx, t.y, sz.x, sz.y)
		"left": return Rect2i(t.x - sz.x + 1, t.y - sz.y + 1, sz.x, sz.y)
		_: return Rect2i(t.x, t.y - sz.y + 1, sz.x, sz.y)

func building_fits(m: GameMap, r: Rect2i) -> bool:
	if m.id != "homestead":
		return false
	for y in range(r.position.y, r.end.y + 1):        # one extra row so the door isn't blocked
		for x in range(r.position.x, r.end.x):
			if x < 1 or y < 1 or x >= m.w - 1 or y >= m.h - 1:
				return false
			var tt := m.tile_at(x, y)
			if tt == "water" or Art.tile_solid(tt):
				return false
			if m.solid_mask[y * m.w + x] or m.get_obj(x, y) != null or m.soil.has(GameMap.k(x, y)) or m.structure_at(x, y) != null:
				return false
			# raised ground: the whole building and its door row on one level, and not on steps
			if m.is_ramp(x, y) or m.level(x, y) != m.level(r.position.x, r.position.y):
				return false
	var pt := Vector2i(int(player.pos.x) / 16, int(player.pos.y - 4) / 16)
	return not r.has_point(pt)

func build_building(kind: String, r: Rect2i) -> void:
	var b := {"kind": kind, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y,
		"door_x": r.position.x + r.size.x / 2, "door_y": r.position.y + r.size.y - 1, "door_open": false, "hay": 0, "feed": 0,
		"warp": {"to": kind, "tx": 6, "ty": 8, "dir": "up"}}
	state.buildings.append(b)
	_attach_building(b)

func _attach_building(b: Dictionary) -> void:
	# the door where the building's picture has it (older saves had it in the middle); kept in the middle if
	# something you placed now stands in front of the new spot
	if Livestock.DOOR_COL.has(b.kind) and Art.override("buildings/%s.png" % b.kind) != null:
		var nx: int = int(b.x) + int(Livestock.DOOR_COL[b.kind])
		var front = maps.homestead.get_obj(nx, int(b.door_y) + 1)
		if front == null or Data.obj_defs.get(front.type, {}).get("natural", false) or not Data.obj_defs.get(front.type, {}).get("solid", false):
			b.door_x = nx
	maps.homestead.add_structure(b)
	var inner := Livestock.interior(b)
	maps[b.kind] = inner
	if state.maps_dyn.has(b.kind) and state.maps_dyn[b.kind].get("objects") is Dictionary:
		inner.objects = state.maps_dyn[b.kind].objects
		inner.soil = state.maps_dyn[b.kind].get("soil", {})
	else:
		state.maps_dyn[b.kind] = {"objects": inner.objects, "soil": inner.soil}

func animal_door_tile(b: Dictionary) -> Vector2i:
	var col := 1
	if Livestock.ANIMAL_COL.has(b.kind) and Art.override("buildings/%s.png" % b.kind) != null: col = int(Livestock.ANIMAL_COL[b.kind])
	return Vector2i(int(b.x) + col, int(b.y) + int(b.h) - 1)

## How much hay and feed a building's feeder holds (more with Feed Troughs inside).
func feeder_cap(b: Dictionary) -> int:
	var cap: int = Balance.animals.hopper_cap
	var inner = maps.get(b.kind)
	if inner != null:
		for k in inner.objects:
			if inner.objects[k].type == "feed_trough": cap += 30
	return cap

func doghouses() -> Array:
	var out := []
	if not maps.has("homestead"): return out
	for k in maps.homestead.objects:
		var o: Dictionary = maps.homestead.objects[k]
		if o.type == "doghouse": out.append(o)
	return out

## Room left for animals in one home ("coop", "barn", "hutch", "doghouse", "house").
func animal_room(home: String) -> int:
	var living: int = state.animals.filter(func(a): return Livestock.home_of(a) == home).size()
	match home:
		"doghouse": return doghouses().size() - living
		"house": return 1 - living
	if not has_building(home):
		return 0
	return int(Livestock.BUILDINGS[home].cap) - living

## The first of an animal's homes with room ("" if none).
func home_for(kind: String) -> String:
	for h in Data.animals[kind].homes:
		if animal_room(h) > 0: return h
	return ""

func random_animal_name() -> String:
	var used: Array = state.animals.map(func(a): return a.name)
	var pool: Array = Data.animal_names.filter(func(n): return not used.has(n))
	return pool[rng.randi() % pool.size()] if not pool.is_empty() else "Animal %d" % (state.animals.size() + 1)

func adopt_animal(kind: String, name: String) -> Dictionary:
	var home := home_for(kind)
	if home == "": home = Data.animals[kind].homes[0]
	var a := {"uid": int(state.get("next_animal", 1)), "type": kind, "name": name.strip_edges().substr(0, 14), "born": int(state.day), "friendship": 100,
		"petted_day": -1, "fed": true, "last_product": int(state.day), "color": rng.randi() % Data.animals[kind].colors.size(), "home": home, "ready": false}
	if a.name == "": a.name = random_animal_name()
	state.next_animal = int(a.uid) + 1
	state.animals.append(a)
	quest_event("animal", {"n": 1})
	sync_animals(true)
	return a

func animal_mature(a: Dictionary) -> bool:
	return int(state.day) - int(a.born) >= int(Data.animals[a.type].mature_days)

func animal_mood(a: Dictionary) -> String:
	if not a.fed: return "hungry"
	if int(a.petted_day) == int(state.day): return "happy"
	return "content" if int(a.friendship) >= 300 else "shy"

## A speech-bubble emote over someone's head (art/ui/emote_<id>.png): heart, angry, dots,
## alert, alarm, question, sleep, music, sweat.
func emote(ent, id: String, secs := 1.8) -> void:
	if ent is Dictionary:
		ent.emote = id
		ent.emote_t = secs

func pet_animal(a: Dictionary) -> bool:
	if int(a.petted_day) == int(state.day):
		return false
	a.petted_day = state.day
	emote(animals_rt.get(int(a.uid)), "heart")
	a.friendship = min(1000, int(a.friendship) + Balance.animals.pet_points)
	add_xp("farming", 5)
	return true

## Collect milk or wool with the right tool. Returns a message.
func collect_from_animal(a: Dictionary, tool: String) -> String:
	var D: Dictionary = Data.animals[a.type]
	if D.get("tool", "") != tool:
		return "That won't work on %s." % a.name
	if not animal_mature(a):
		return "%s is too young." % a.name
	if not a.get("ready", false):
		return "%s has nothing for you yet. Try tomorrow." % a.name
	var item: String = D.product
	if D.has("big_product") and (a.get("premium", false) or (int(a.friendship) >= Balance.animals.big_product_friendship and rng.randf() < Balance.animals.big_product_chance)):
		item = D.big_product
	if not can_fit(item, 1):
		return "Your inventory is full."
	add_item(item, 1)
	a.ready = false
	a.premium = false
	a.friendship = min(1000, int(a.friendship) + 5)
	add_xp("farming", 6)
	return ""

## Animals go outside on fair days when their building's animal door is open.
func animals_outside(home := "coop") -> bool:
	if home == "doghouse": return true
	if home == "house": return false
	var b = get_building_rec(home)
	if b == null or not b.door_open: return false
	if season() == "winter" or state.weather in ["rain", "storm", "snow", "blizzard"]: return false
	return int(state.time) >= Balance.animals.outside_start and int(state.time) < Balance.animals.outside_end

var animals_rt := {}   # uid -> {pos, map, dir, frame, t, goal}

func sync_animals(force := false) -> void:
	var keep := {}
	var dogs := doghouses()
	var dog_i := 0
	for a in state.get("animals", []):
		var uid := int(a.uid)
		keep[uid] = true
		var home := Livestock.home_of(a)
		var out := animals_outside(home)
		var want: String = "homestead" if out else home
		var spot := Vector2(rng.randf_range(2, 10) * 16, rng.randf_range(4, 8) * 16)
		var b = get_building_rec(home)
		if home == "doghouse":
			if dog_i < dogs.size():
				spot = Vector2(int(dogs[dog_i].x) * 16 + 8, (int(dogs[dog_i].y) + 1) * 16 + 12)
			dog_i += 1
		elif want == "homestead" and b != null:
			spot = Vector2((int(b.door_x) + rng.randf_range(-3, 3)) * 16 + 8, (int(b.door_y) + rng.randf_range(2, 4)) * 16 + 12)
		var r = animals_rt.get(uid)
		if r != null and r.map == want and not force:
			continue
		animals_rt[uid] = {"pos": spot, "map": want, "dir": "down", "frame": 0, "t": rng.randf() * 2.0, "goal": spot, "home": spot}
	for uid in animals_rt.keys():
		if not keep.has(uid): animals_rt.erase(uid)

var _bark_cd := 0.0

func update_animals(dt: float) -> void:
	if state.get("animals", []).is_empty():
		return
	_bark_cd = maxf(0.0, _bark_cd - dt)
	for a in state.animals:
		var r = animals_rt.get(int(a.uid))
		if r == null or map == null or r.map != map.id:
			continue
		if a.type == "guard_dog" and _guard_dog(a, r, dt):
			continue
		r.t -= dt
		if r.t <= 0:
			r.t = rng.randf_range(1.5, 4.0)
			if rng.randf() < 0.6:
				var span := 20.0 if Livestock.home_of(a) == "doghouse" else 48.0
				r.goal = r.home + Vector2(rng.randf_range(-span, span), rng.randf_range(-span * 0.7, span * 0.7))
			else:
				r.goal = r.pos
		_walk_animal(a, r, r.goal, (14.0 if a.type in ["chicken", "quail", "duck"] else 18.0) * dt)

func _walk_animal(a: Dictionary, r: Dictionary, goal: Vector2, step_len: float) -> void:
	var d: Vector2 = goal - r.pos
	if d.length() > 2:
		var step: Vector2 = d.normalized() * step_len
		# straight there, or slide along whatever is in the way
		var moved := false
		var here := Vector2i(int(floor(r.pos.x / 16)), int(floor((r.pos.y - 3) / 16)))
		for np in [r.pos + step, r.pos + Vector2(step.x, 0), r.pos + Vector2(0, step.y)]:
			if np == r.pos: continue
			var tx := int(floor(np.x / 16))
			var ty := int(floor((np.y - 3) / 16))
			# the tile it already stands on never blocks it (something may have grown there)
			if Vector2i(tx, ty) == here or map.in_bounds(tx, ty) and not map.is_solid(tx, ty) and map.tile_at(tx, ty) != "water" and not Art.tile_solid(map.tile_at(tx, ty)) and map.can_step(here.x, here.y, tx, ty):
				r.pos = np
				moved = true
				break
		if moved:
			r.dir = ("left" if d.x < 0 else "right") if abs(d.x) > abs(d.y) else ("up" if d.y < 0 else "down")
			r.frame = int(Time.get_ticks_msec() / 160) % 4
		else:
			r.goal = r.pos
	else:
		r.frame = 0

## The guard dog barks at infected that come near and goes after the closest one.
## Returns true while it's busy fighting.
func _guard_dog(a: Dictionary, r: Dictionary, dt: float) -> bool:
	if not animal_mature(a) or enemies.is_empty():
		return false
	var best = null
	var bd := 7.0 * 16.0
	for e in enemies:
		var dd: float = (e.pos as Vector2).distance_to(r.home)
		if dd < bd:
			bd = dd
			best = e
	var near_any := enemies.any(func(e): return (e.pos as Vector2).distance_to(r.pos) < 11.0 * 16.0)
	if near_any and _bark_cd <= 0:
		_bark_cd = 45.0
		toast("%s is barking! Something's coming." % a.name, "", "warn")
		Sfx.play("scream")
	if best == null:
		return false
	_walk_animal(a, r, best.pos, 52.0 * dt)
	r.bite_t = float(r.get("bite_t", 0.0)) - dt
	if r.pos.distance_to(best.pos) < 14.0 and float(r.bite_t) <= 0 and world:
		r.bite_t = 1.0
		world.cb.damage(best, float(Balance.animals.dog_bite), (best.pos - r.pos).normalized(), {"kind": "dog"})
	return true

## Morning: animals eat from their feeder, grow, and leave products (or get ready for the
## milk pail or shears). Pigs dig truffles, cats bring small finds, mice raid unguarded hay.
func animals_overnight(rep: Dictionary) -> void:
	if state.animals.is_empty():
		return
	var A: Dictionary = Balance.animals
	var hungry := 0
	var made := 0
	var truffles := 0
	var cats = state.animals.filter(func(a): return a.type == "barn_cat" and animal_mature(a)).size()
	if cats == 0:
		for b in state.get("buildings", []):
			if b.kind == "barn" and int(b.hay) > 4 and rng.randf() < A.mice_chance:
				var lost: int = rng.randi_range(1, 3)
				b.hay = int(b.hay) - lost
				rep.lines.append("Mice got into the %s feeder and spoiled %d hay. A barn cat would keep them out." % [Livestock.BUILDINGS[b.kind].name.to_lower(), lost])
	for a in state.animals:
		var D: Dictionary = Data.animals[a.type]
		if D.get("pet", false):
			a.fed = true
			if int(a.petted_day) < int(state.day) - 1:
				a.friendship = max(0, int(a.friendship) + A.unpetted_points)
			continue
		var b = get_building_rec(Livestock.home_of(a))
		if b != null and int(b.get("feed", 0)) > 0:
			b.feed = int(b.feed) - 1
			a.fed = true
			a.premium = true
			a.friendship = min(1000, int(a.friendship) + A.fed_points * 2)
		elif b != null and int(b.hay) > 0:
			b.hay = int(b.hay) - 1
			a.fed = true
			a.friendship = min(1000, int(a.friendship) + A.fed_points)
		else:
			a.fed = false
			a.friendship = max(0, int(a.friendship) + A.unfed_points)
			hungry += 1
		if int(a.petted_day) < int(state.day) - 1:
			a.friendship = max(0, int(a.friendship) + A.unpetted_points)
	# products appear the next morning (called after the day advances)
	for a in state.animals:
		var D: Dictionary = Data.animals[a.type]
		var home := Livestock.home_of(a)
		if D.has("finds") and animal_mature(a) and rng.randf() < A.cat_find_chance:
			var pool: Array = D.finds.filter(func(f): return Data.items.has(f[0]))
			var tot := 0
			for f in pool: tot += int(f[1])
			var v = rng.randi() % max(1, tot)
			for f in pool:
				v -= int(f[1])
				if v < 0:
					if _drop_in(maps.get(home), f[0]): made += 1
					break
		if D.get("pet", false) or not a.fed or not animal_mature(a): continue
		if int(state.day) - int(a.last_product) < int(D.every): continue
		a.last_product = state.day
		if D.has("tool"):
			a.ready = true
			continue
		if D.get("digs", false):
			var b = get_building_rec(home)
			if b != null and b.door_open and season() != "winter":
				var n := 1 + (1 if int(a.friendship) >= A.big_product_friendship and rng.randf() < 0.5 else 0)
				for i in n:
					if _drop_near(maps.homestead, b, D.product): truffles += 1
			continue
		var item: String = D.product
		if D.has("big_product") and (a.get("premium", false) or (int(a.friendship) >= A.big_product_friendship and rng.randf() < A.big_product_chance)):
			item = D.big_product
		if D.has("rare_product") and int(a.friendship) >= A.rare_friendship and rng.randf() < A.rare_chance:
			item = D.rare_product
		a.premium = false
		if _drop_in(maps.get(home), item): made += 1
		# chickens shed feathers now and then (used for arrows)
		if a.type == "chicken" and rng.randf() < 0.3:
			_drop_in(maps.get(home), "feather")
	var ready = state.animals.filter(func(a): return a.get("ready", false)).size()
	if made > 0: rep.lines.append("Your animals left %d item%s in their homes." % [made, "" if made == 1 else "s"])
	if ready > 0: rep.lines.append("%d of your animals %s ready for the milk pail or shears." % [ready, "is" if ready == 1 else "are"])
	if truffles > 0: rep.lines.append("Your pigs dug up %d truffle%s near the barn." % [truffles, "" if truffles == 1 else "s"])
	if hungry > 0: rep.lines.append("%d of your animals went hungry. Fill the hay feeders." % hungry)

## A product on the floor of an animal home (not in the doorway).
func _drop_in(m, item: String) -> bool:
	if m == null: return false
	for tries in 40:
		var x := rng.randi_range(1, m.w - 2)
		var y := rng.randi_range(3, m.h - 2)
		if m.tile_free(x, y) and not (x == 6 and y >= 8):
			m.add_obj(x, y, "animal_product", {"item": item})
			return true
	return false

## Something dug up on the grass around a building.
func _drop_near(m: GameMap, b: Dictionary, item: String) -> bool:
	for tries in 60:
		var x := int(b.door_x) + rng.randi_range(-6, 6)
		var y := int(b.door_y) + rng.randi_range(2, 7)
		if m.in_bounds(x, y) and m.tile_at(x, y) == "grass" and m.tile_free(x, y):
			m.add_obj(x, y, "animal_product", {"item": item})
			return true
	return false

## Hay from cutting weeds. With a Hay Silo it goes straight into a feeder with room.
func store_hay(n: int) -> bool:
	var silo := false
	for k in maps.homestead.objects:
		if maps.homestead.objects[k].type == "hay_silo": silo = true
	if not silo: return false
	for b in state.get("buildings", []):
		var room := feeder_cap(b) - int(b.hay) - int(b.get("feed", 0))
		if room > 0:
			b.hay = int(b.hay) + min(n, room)
			return true
	return false

# ================================================================ machines, power and defenses
func abs_min() -> int:
	return int(state.day) * 1440 + int(state.time)

func obj_def(o: Dictionary) -> Dictionary:
	return Data.obj_defs.get(o.type, {})

## Finds the machine recipe that accepts the given item, or {}.
func machine_recipe_for(type: String, item_id: String) -> Dictionary:
	for r in Data.machines.get(type, {}).get("recipes", []):
		if matches(r.in, item_id):
			return r
	return {}

func machine_ready(o: Dictionary) -> bool:
	var j = o.get("job")
	return j != null and abs_min() >= int(j.ready)

func machine_load(o: Dictionary, item_id: String) -> String:
	if o.get("job") != null:
		return "It's already working."
	var r := machine_recipe_for(o.type, item_id)
	if r.is_empty():
		return "That won't go in the %s. It takes %s." % [obj_def(o).get("name", "machine"), Data.machines[o.type].hint]
	if count_item(item_id) < int(r.qty):
		return "You need %d %s." % [r.qty, Data.items[item_id].name]
	if r.has("fuel") and count_item(r.fuel[0]) < int(r.fuel[1]):
		return "It also needs %d %s." % [r.fuel[1], Data.items[r.fuel[0]].name]
	remove_item(item_id, int(r.qty))
	if r.has("fuel"):
		remove_item(r.fuel[0], int(r.fuel[1]))
	var ready: int = abs_min() + int(r.min)
	if int(r.min) >= 1440:
		ready = (int(state.day) + int(r.min) / 1440) * 1440 + Balance.time.day_start   # ready by that morning
	var out_id: String = r.out
	var out_q: int = int(r.get("out_qty", 1))
	if out_id == "$seed":
		out_id = item_id + "_seed" if Data.items.has(item_id + "_seed") else "wild_seed_mix"
		out_q = rng.randi_range(1, 3)
	o.job = {"out": out_id, "qty": out_q, "ready": ready}
	return ""

func machine_collect(o: Dictionary) -> int:
	if not machine_ready(o):
		return 0
	var j: Dictionary = o.job
	if not can_fit(j.out, int(j.qty)):
		toast("Your inventory is full.", "", "warn")
		return 0
	add_item(j.out, int(j.qty))
	o.job = null
	add_xp("foraging" if j.out == "coal" else ("fishing" if j.out == "smoked_fish" else ("mining" if Data.items[j.out].cat == "bar" else "farming")), 4)
	return int(j.qty)

func machine_time_left(o: Dictionary) -> String:
	var mins: int = max(0, int(o.job.ready) - abs_min())
	if mins >= 1440: return "%d day%s" % [ceil(mins / 1440.0), "" if mins <= 1440 else "s"]
	if mins >= 60: return "%d hour%s" % [ceil(mins / 60.0), "" if mins <= 60 else "s"]
	return "%d minutes" % mins

## Power: generators (with coal) and solar panels feed nearby turrets, electric fences and floodlights.
func source_supply(o: Dictionary) -> float:
	var d := obj_def(o)
	if d.get("solar", false):
		return 0.0 if state.weather in ["rain", "storm", "snow", "blizzard"] else float(d.power_source)
	if d.has("fuel"):
		return float(d.power_source) if (int(o.get("fuel", 0)) > 0 or int(o.get("running_day", -1)) == int(state.day)) else 0.0
	return float(d.power_source)

func compute_power(m: GameMap) -> void:
	var sources := []
	var users := []
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type == "part": continue
		var d := obj_def(o)
		if d.has("power_source"):
			sources.append({"o": o, "left": 0.0 if Repairs.broken(o) else source_supply(o)})
		elif d.has("power"):
			o.powered = false
			if not Repairs.broken(o): users.append(o)
	var R: float = Balance.power.radius_tiles
	for u in users:
		var need: float = obj_def(u).power
		for src in sources:
			if src.left + 0.001 >= need and Vector2(int(u.x), int(u.y)).distance_to(Vector2(int(src.o.x), int(src.o.y))) <= R:
				src.left -= need
				u.powered = true
				src.o.in_use = true
				break

## At 8:00 pm each generator that has something to power burns a coal for the night.
func start_generators(m: GameMap) -> void:
	if m == null: return
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type == "generator" and int(o.get("running_day", -1)) != int(state.day) and int(o.get("fuel", 0)) > 0:
			o.in_use = false
			compute_power(m)
			if o.get("in_use", false):
				o.fuel = int(o.fuel) - Balance.power.coal_per_night
				o.running_day = state.day
	compute_power(m)

func turret_load(o: Dictionary) -> String:
	var d := obj_def(o)
	var ammo: String = d.get("ammo", "")
	if ammo == "":
		return "This turret runs on power, not ammo."
	var room: int = int(d.ammo_cap) - int(o.get("ammo_n", 0))
	var have := count_item(ammo)
	if room <= 0:
		return "It's fully loaded."
	if have <= 0:
		return "You have no %s. Make some at an Ammo Bench." % Data.items[ammo].name
	var n: int = min(room, have)
	remove_item(ammo, n)
	o.ammo_n = int(o.get("ammo_n", 0)) + n
	Sfx.play("pick")
	return ""

func barrier_hp_max(o: Dictionary) -> int:
	return int(obj_def(o).get("max_hp", 1))

func barrier_damaged(o: Dictionary) -> bool:
	return int(o.get("hp", barrier_hp_max(o))) < barrier_hp_max(o) or o.get("broken", false)

func barrier_repair(o: Dictionary) -> String:
	var d := obj_def(o)
	if not barrier_damaged(o):
		return "It's in good shape."
	for c in d.repair:
		if count_item(c[0]) < int(c[1]):
			return "Repairing this needs %d %s." % [c[1], Data.items[c[0]].name]
	for c in d.repair:
		remove_item(c[0], int(c[1]))
	o.hp = barrier_hp_max(o)
	o.broken = false
	Sfx.play("chop")
	return ""

func barrier_hit(o: Dictionary, dmg: int) -> bool:
	o.hp = int(o.get("hp", barrier_hp_max(o))) - dmg
	if o.hp <= 0:
		o.hp = 0
		o.broken = true
		return true
	return false

# ---------------------------------------------------------------- night raids
func raid_tonight() -> bool:
	var r = state.get("raid")
	return r is Dictionary and int(r.get("day", -1)) == int(state.day)

func roll_raid(for_day: int) -> void:
	var R: Dictionary = Balance.raids
	state.raid = {}
	if for_day < R.grace_days:
		return
	var seasons_passed := int((for_day - 1) / Balance.calendar.days_per_season)
	var chance: float = min(R.max_chance, R.base_chance + R.chance_per_season * seasons_passed)
	var size: int = R.size_base + int(for_day / R.size_per_days) + rng.randi_range(0, R.size_random)
	if not is_survivor():
		chance *= R.adventure_chance_mult
		size = max(1, int(round(size * R.adventure_size_mult)))
	if rng.randf() < chance:
		state.raid = {"day": for_day, "size": min(size, R.max_size), "spawned": false, "killed": 0, "warned": false}

func raid_tick() -> void:
	if not raid_tonight():
		return
	var r: Dictionary = state.raid
	if int(state.time) >= Balance.raids.warn_time and not r.warned:
		r.warned = true
		toast("The dogs in town won't stop barking. Something is coming out of the trees tonight. Guard your homestead.", "", "bad")
	if int(state.time) >= Balance.raids.start_time and not r.spawned and map != null and map.id == "homestead" and world:
		r.spawned = true
		world.spawn_raid(int(r.size) - int(r.killed))
		toast("Infected are coming out of the treeline!", "", "bad")

## Tiles the infected can reach from the edge of the map. Trees, rocks and weeds
## don't stop them (they shamble around), but walls, fences and buildings do.
func raider_reach(m: GameMap) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(m.w * m.h)
	var q: Array[Vector2i] = []
	for x in m.w:
		for y in [0, m.h - 1]:
			q.append(Vector2i(x, y))
	for y in m.h:
		for x in [0, m.w - 1]:
			q.append(Vector2i(x, y))
	while not q.is_empty():
		var t: Vector2i = q.pop_back()
		if not m.in_bounds(t.x, t.y) or seen[t.y * m.w + t.x]:
			continue
		if not raider_passable(m, t.x, t.y):
			continue
		seen[t.y * m.w + t.x] = 1
		q.append(t + Vector2i(1, 0)); q.append(t + Vector2i(-1, 0)); q.append(t + Vector2i(0, 1)); q.append(t + Vector2i(0, -1))
	return seen

func raider_passable(m: GameMap, x: int, y: int) -> bool:
	var tt := m.tile_at(x, y)
	if tt == "water" or Art.tile_solid(tt):
		return false
	if m.solid_mask[y * m.w + x]:
		return false
	var o = m.get_obj(x, y)
	if o == null:
		return true
	var d := obj_def(o)
	if d.get("barrier", false):
		return o.get("broken", false) or o.get("open", false)
	# anything the player built blocks them; natural clutter does not
	return not (d.has("returns") or d.get("fixture", false) or d.get("storage", "") != "")

## Resolves tonight's raid while you sleep. Returns report lines.
func resolve_raid(m: GameMap) -> Array:
	if not raid_tonight():
		return []
	var R: Dictionary = Balance.raids
	var r: Dictionary = state.raid
	var left: int = int(r.size) - int(r.killed)
	state.raid = {}
	if left <= 0:
		var k0 := Repairs.after_raid(m, rng)
		return ["You fought off last night's raid. The homestead is quiet again."] + ([k0] if k0 != "" else [])
	var lines := []
	start_generators(m)
	compute_power(m)
	# 1. turrets
	var turret_kills := 0
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type == "part" or left <= 0: continue
		var d := obj_def(o)
		if not d.get("turret", false): continue
		var cap: int = d.night_kills
		if Repairs.broken(o):
			cap = 0
		elif d.has("ammo"):
			cap = min(cap, int(o.get("ammo_n", 0)) / int(d.ammo_per_kill))
		elif not o.get("powered", false):
			cap = 0
		var k: int = min(cap, left)
		if d.has("ammo"):
			o.ammo_n = int(o.get("ammo_n", 0)) - k * int(d.ammo_per_kill)
		turret_kills += k
		left -= k
	# guard dogs chase some off
	var dog_kills := 0
	for a in state.animals:
		if a.type == "guard_dog" and animal_mature(a) and left > 0:
			var k2: int = min(left, int(Balance.animals.dog_night_kills))
			dog_kills += k2
			left -= k2
	var hand_kills := FarmHand.raid_kills(left)      # Dec 21
	left -= hand_kills
	# an open animal door is an invitation
	var lost_names := []
	var open_doors := []
	for b in state.get("buildings", []):
		if b.door_open: open_doors.append(b)
	for b in open_doors:
		if left <= 0: break
		var inside: Array = state.animals.filter(func(a): return Livestock.home_of(a) == b.kind)
		if inside.is_empty(): continue
		var n_lost: int = min(inside.size(), int(ceil(left / float(Balance.animals.open_door_losses_per))))
		for i in n_lost:
			var a: Dictionary = inside[rng.randi() % inside.size()]
			inside.erase(a)
			lost_names.append(a.name)
			state.animals.erase(a)
	# 2. the perimeter
	var damaged := 0
	var broke := 0
	var wire_kills := 0
	var reach := raider_reach(m)
	var targets := _raid_targets(m, reach)
	if left > 0 and targets.crops.is_empty():
		var frontier := _frontier(m, reach)
		while left > 0 and not frontier.is_empty():
			var b: Dictionary = frontier[rng.randi() % frontier.size()]
			var d := obj_def(b)
			var kill_chance := 0.0
			if d.has("barbed"): kill_chance = 0.35
			if d.has("electric") and b.get("powered", false): kill_chance = 0.65
			if rng.randf() < kill_chance:
				wire_kills += 1
				left -= 1
				continue
			if int(b.get("hp", barrier_hp_max(b))) == barrier_hp_max(b):
				damaged += 1
			if barrier_hit(b, R.overnight_barrier_damage):
				broke += 1
				reach = raider_reach(m)
				targets = _raid_targets(m, reach)
				if not targets.crops.is_empty():
					break
				frontier = _frontier(m, reach)
			else:
				left -= 1   # this one gave up for the night
	# 3. anything left inside
	var trampled := 0
	if left > 0:
		var crops: Array = targets.crops
		crops.shuffle()
		for i in min(crops.size(), left * R.trample_per_raider):
			m.soil[crops[i]].crop = null
			trampled += 1
	var knocked := Repairs.after_raid(m, rng)
	var head := "Infected came out of the trees last night (%d of them)." % int(r.size)
	var parts := []
	if int(r.killed) > 0: parts.append("you put down %d yourself" % int(r.killed))
	if turret_kills > 0: parts.append("your turrets stopped %d" % turret_kills)
	if dog_kills > 0: parts.append("your dog drove off %d" % dog_kills)
	if hand_kills > 0: parts.append("your farm hand held off %d" % hand_kills)
	if wire_kills > 0: parts.append("your wire fences finished off %d" % wire_kills)
	if damaged > 0: parts.append("%d barrier section%s took damage" % [damaged, "" if damaged == 1 else "s"])
	if broke > 0: parts.append("%d broke" % broke)
	lines.append(head + (" " + ", ".join(parts).capitalize().substr(0, 1) + ", ".join(parts).substr(1) + "." if not parts.is_empty() else ""))
	if not lost_names.is_empty():
		lines.append("An animal door was left open. %s %s gone. Close the animal doors before nightfall." % [", ".join(lost_names), "is" if lost_names.size() == 1 else "are"])
	if trampled > 0:
		lines.append("They got into your fields and trampled %d crop%s. Fences and turrets will keep them out." % [trampled, "" if trampled == 1 else "s"])
	elif left > 0 and targets.door:
		lines.append("They clawed at your door until dawn, then drifted back into the trees.")
	elif damaged > 0 or broke > 0:
		lines.append("Your defenses held. Repair damaged sections by pressing E on them.")
	if knocked != "": lines.append(knocked)
	var xp: int = (turret_kills + wire_kills) * R.xp_per_turret_kill
	if xp > 0:
		add_xp("survival", xp)
	state.stats.infected_defeated = int(state.stats.infected_defeated) + turret_kills + wire_kills
	if turret_kills + wire_kills > 0:
		quest_event("kill", {"n": turret_kills + wire_kills})
	return lines

func _raid_targets(m: GameMap, reach: PackedByteArray) -> Dictionary:
	var crops := []
	for kk in m.soil:
		var sl: Dictionary = m.soil[kk]
		var c = sl.get("crop")
		if c == null or c.get("dead", false) or sl.get("raised", false): continue   # raised beds can't be trampled
		var t := GameMap.unk(kk)
		if reach[t.y * m.w + t.x] or _next_to_reach(m, reach, t):
			crops.append(kk)
	var door := false
	for st in m.structures:
		if st.kind == "farmhouse":
			door = _next_to_reach(m, reach, Vector2i(st.door_x, st.door_y + 1)) or reach[(st.door_y + 1) * m.w + st.door_x] == 1
	return {"crops": crops, "door": door}

func _next_to_reach(m: GameMap, reach: PackedByteArray, t: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = t + d
		if m.in_bounds(n.x, n.y) and reach[n.y * m.w + n.x]:
			return true
	return false

func _frontier(m: GameMap, reach: PackedByteArray) -> Array:
	var out := []
	for kk in m.objects:
		var o: Dictionary = m.objects[kk]
		if o.type == "part" or o.get("broken", false): continue
		if obj_def(o).get("barrier", false) and _next_to_reach(m, reach, Vector2i(int(o.x), int(o.y))):
			out.append(o)
	return out

# ================================================================ survival
func survival_tick(minutes: int) -> void:
	if not is_survivor():
		return
	var S: Dictionary = Balance.survival
	var red = 1.0 - skill_level("survival") * S.skill_drain_reduction
	var heat: float = S.summer_heat_thirst_mult if (season() == "summer" and state.weather == "sun" and map and map.outdoor) else 1.0
	var bh: float = state.hunger
	var bt: float = state.thirst
	state.hunger = max(0.0, state.hunger - S.hunger_drain_per_hour * red * minutes / 60.0)
	state.thirst = max(0.0, state.thirst - S.thirst_drain_per_hour * red * heat * minutes / 60.0)
	_warn(bh, state.hunger, "hungry")
	_warn(bt, state.thirst, "thirsty")
	state.zero_hunger_min = int(state.zero_hunger_min) + minutes if state.hunger <= 0 else 0
	state.zero_thirst_min = int(state.zero_thirst_min) + minutes if state.thirst <= 0 else 0
	var loss := 0.0
	for z in [state.zero_hunger_min, state.zero_thirst_min]:
		if z > S.grace_minutes:
			var hours_past = (z - S.grace_minutes) / 60.0
			loss += (S.health_loss_per_hour + S.health_loss_growth_per_hour * floor(hours_past)) * minutes / 60.0
	if loss > 0:
		state.health = max(0.0, state.health - loss)
		if state.health <= 0:
			collapse("dehydration" if state.thirst <= 0 else "starvation")

func _warn(before: float, now: float, label: String) -> void:
	var S: Dictionary = Balance.survival
	if before > S.low_threshold and now <= S.low_threshold:
		toast("You are %s. Movement and work are slowing down." % label, "", "warn")
	if before > S.critical_threshold and now <= S.critical_threshold:
		toast("You are dangerously %s!" % label, "", "bad")
	if before > 0 and now <= 0:
		toast("You are %s. Health will start dropping soon." % ("starving" if label == "hungry" else "dehydrated"), "", "bad")

func status_effects() -> Array:
	var out := []
	if state.is_empty():
		return out
	for b in state.get("buffs", []):
		if int(b.until) > abs_min() and b.stat != "crash":
			var left: int = int(b.until) - abs_min()
			out.append({"id": "buff_" + str(b.stat), "label": str(b.stat).capitalize(), "desc": buff_text(str(b.stat), float(b.v), left) + " left."})
	var S: Dictionary = Balance.survival
	var g := "Health drops after %d hours." % (S.grace_minutes / 60)
	if is_survivor():
		if state.hunger <= 0: out.append({"id": "starving", "label": "Starving", "bad": true, "desc": "Much slower, tools cost far more energy. " + g})
		elif state.hunger <= S.low_threshold: out.append({"id": "hungry", "label": "Hungry", "desc": "Slower movement, tools cost more energy, poorer rest."})
		if state.thirst <= 0: out.append({"id": "dehydrated", "label": "Dehydrated", "bad": true, "desc": "Much slower, tools cost far more energy. " + g})
		elif state.thirst <= S.low_threshold: out.append({"id": "thirsty", "label": "Thirsty", "desc": "Slower movement, tools cost more energy, poorer rest."})
	for k in conditions():
		if not Injuries.NAMES.has(k): continue      # "dirty" is bookkeeping, not a condition
		if k == "blood_loss" and int(conditions().blood_loss) <= 0: continue
		var lbl: String = Injuries.NAMES[k] + ((" " + turn_left_text()) if k == "turning" else "")
		out.append({"id": "cond_" + k, "label": lbl, "bad": true, "desc": Injuries.DESC[k] + (" (Painkillers: you're ignoring it for now.)" if k == "fracture" and buff("painkillers") > 0 else "")})
	if state.energy <= 10: out.append({"id": "exhausted", "label": "Exhausted", "bad": true, "desc": "Too tired for heavy work. Eat or sleep."})
	if state.time >= Balance.time.midnight: out.append({"id": "tired", "label": "Tired", "desc": "You will pass out at 2:00 am."})
	return out

func survival_mult(kind: String) -> float:
	if not is_survivor():
		return 1.0
	var S: Dictionary = Balance.survival
	var worst: float = min(state.hunger, state.thirst)
	match kind:
		"speed": return S.zero_speed_mult if worst <= 0 else (S.low_speed_mult if worst <= S.low_threshold else 1.0)
		"energy": return S.zero_tool_energy_mult if worst <= 0 else (S.low_tool_energy_mult if worst <= S.low_threshold else 1.0)
		"sleep": return S.zero_sleep_energy_mult if worst <= 0 else (S.low_sleep_energy_mult if worst <= S.low_threshold else 1.0)
	return 1.0

func player_speed() -> float:
	var s: float = Balance.player.walk_speed * survival_mult("speed")
	if state.energy <= 0:
		s *= 0.75
	return s

func tool_energy_cost(tool: String, levels: int) -> float:
	var skill: String = Data.tool_defs.get(tool, {}).get("skill", "")
	var red = 1.0 - skill_level(skill) * Balance.energy.skill_cost_reduction_per_level if skill != "" else 1.0
	if tool == "pickaxe" and DeepMine.has_perk("strongarm"): red *= 0.5
	return max(0.5, snappedf(Balance.energy.tool_base_cost * levels * mode_cfg().tool_energy_mult * survival_mult("energy") * red, 0.1))

func can_capacity() -> int:
	return Balance.farming.can_base_capacity + tool_tier("watering_can") * Balance.farming.can_capacity_per_tier

func eat_item(id: String) -> bool:
	var it: Dictionary = Data.items.get(id, {})
	if it.get("sleep_bag", false):
		return use_sleeping_bag()
	if it.get("treat", {}).get("antiviral", false) and not conditions().has("turning"):
		toast("Save it. You'll want it if you're ever bitten (it's used by itself when a bite breaks the skin).", "antiviral")
		return false
	if not it.has("edible") or not remove_item(id, 1):
		return false
	var e: Dictionary = it.edible
	var mult := 1.0 + skill_level("cooking") * 0.05 if it.cat == "cooked" else 1.0
	if it.cat == "medical": mult += float(gear_total().fx.get("med_bonus", 0.0))
	state.energy = clamp(state.energy + e.get("energy", 0) * mult, 0.0, max_energy())
	state.health = clamp(state.health + e.get("hp", 0) * mult, 0.0, max_health())
	var parts := []
	if e.get("energy", 0): parts.append("+%d energy" % round(e.energy * mult))
	if e.get("hp", 0): parts.append("+%d health" % round(e.hp * mult))
	if is_survivor():
		state.hunger = clamp(state.hunger + e.get("hunger", 0) * mult, 0.0, Balance.survival.hunger_max)
		state.thirst = clamp(state.thirst + e.get("thirst", 0) * mult, 0.0, Balance.survival.thirst_max)
		if e.get("hunger", 0): parts.append("%+d hunger" % round(e.hunger * mult))
		if e.get("thirst", 0): parts.append("%+d thirst" % round(e.thirst * mult))
		add_xp("survival", 3)
	for b in it.get("buffs", []):
		add_buff(str(b.stat), float(b.v), int(b.min))
		parts.append(buff_text(str(b.stat), float(b.v), int(b.min)))
	if it.get("wake_full", false):
		state.flags.wake_full = true
		parts.append("you'll wake with full energy")
	if it.has("crash"):
		add_buff("crash", float(it.crash), 60)
	if it.get("dirty", false) and rng.randf() < 0.35:
		state.health = maxf(1.0, state.health - 8.0)
		parts.append("your stomach turns (-8 health)")
		if rng.randf() < float(Balance.injuries.dirty_water_sick) / 0.35 * injury_mult():
			add_condition("sick", true)
			parts.append("you feel sick")
	if it.has("treat"):
		apply_treatment(id, parts)
	toast(("Used " if it.has("use_word") else ("Drank " if it.get("drink", false) else "Ate ")) + it.name + (": " + ", ".join(parts) if not parts.is_empty() else ""), id)
	Sfx.play("eat")
	return true

# ================================================================ timed effects from food and medicine
## stat names come from the item sheet ("move speed", "crit chance", "stamina regen", ...)
func add_buff(stat: String, v: float, minutes: int) -> void:
	if not state.has("buffs"): state.buffs = []
	state.buffs = state.buffs.filter(func(b): return b.stat != stat)
	state.buffs.append({"stat": stat, "v": v, "until": abs_min() + max(1, minutes)})

func buff(stat: String) -> float:
	var t := 0.0
	for b in state.get("buffs", []):
		if b.stat == stat and int(b.until) > abs_min():
			t += float(b.v)
	return t

func expire_buffs() -> void:
	if not state.has("buffs"): return
	var keep := []
	for b in state.buffs:
		if int(b.until) > abs_min():
			keep.append(b)
		elif b.stat == "crash":
			state.energy = maxf(0.0, state.energy - float(b.v))
			toast("The energy drink wears off. You feel drained.", "", "warn")
	state.buffs = keep

func buff_text(stat: String, v: float, minutes: int) -> String:
	var dur := "%d min" % minutes if minutes < 1440 else "a day"
	if stat in ["night vision", "cold resistance", "heat resistance", "easier catches"]:
		return "%s for %s" % [stat, dur]
	if stat == "max hp": return "+%d max health for %s" % [int(v), dur]
	return "%+d%% %s for %s" % [int(v * 100), stat, dur]

## Bags from the item sheet add pack slots for good (one of each kind).
func use_pack_upgrade(id: String) -> bool:
	var it: Dictionary = Data.items[id]
	var tier := next_pack_tier()
	if tier.is_empty():
		toast("Your pack is already as big as it gets.", id, "warn")
		return false
	if not remove_item(id, 1): return false
	grow_pack(int(tier.size))
	toast("You stitch the %s onto your pack: it now holds %d." % [it.name, int(tier.size)], id, "gold")
	Sfx.play("levelup")
	return true

## The next of Hal's pack upgrades above your current pack size, or {} at the largest.
## Works for any size (older saves keep theirs and simply continue from the next tier up).
func next_pack_tier() -> Dictionary:
	for t in Balance.inventory.pack_tiers:
		if int(t.size) > int(state.inv_size):
			return t
	return {}

## Makes the pack hold `size` slots (never shrinks it).
func grow_pack(size: int) -> void:
	var add: int = maxi(0, size - int(state.inv_size))
	state.inv_size = int(state.inv_size) + add
	for i in add:
		inv().append(null)

## Upgrading a tool yourself at an Anvil: bars only, done on the spot.
func anvil_upgrade(tool: String) -> String:
	var up := next_upgrade(tool)
	if up.is_empty(): return "That tool cannot be upgraded further."
	if tool_busy(tool) != null: return "That tool is at Varga Forge."
	var bars := 5
	if count_item(up.bar) < bars: return "You need %d %s." % [bars, Data.items[up.bar].name]
	if up.bar == "aurium_bar" and count_item("glimmerite") < 1: return "You also need a Glimmerite."
	remove_item(up.bar, bars)
	if up.bar == "aurium_bar": remove_item("glimmerite", 1)
	state.tools[tool].tier = int(up.tier)
	if tool == "watering_can": state.can_water = can_capacity()
	Sfx.play("levelup")
	quest_event("upgrade", {"n": 1})
	return ""

# ================================================================ weather and daily content
func roll_weather(d: int) -> String:
	if day_of_season(d) == 1:
		return "sun"
	var r := RandomNumberGenerator.new()
	r.seed = int(state.seed) ^ (d * 2654435761)
	return MapBuilder.weighted(r, Data.weather[season(d)]).id

func spawn_daily_content(first: bool) -> void:
	var s := season()
	var cfg := mode_cfg()
	var r := RandomNumberGenerator.new()
	r.seed = int(state.seed) + int(state.day) * 7919
	for mid in ["homestead", "town", "mountain", "residential", "riverlands", "hollow", "highlands"]:
		var m: GameMap = maps[mid]
		var pool := Data.forage.keys().filter(func(f): return Data.forage[f].seasons.has(s) and Data.forage[f].maps.has(mid))
		if pool.is_empty():
			continue
		var existing := 0
		for kk in m.objects:
			if m.objects[kk].type == "forage":
				existing += 1
		var n: int = min(Balance.world.forage_cap_per_map - existing, int(round(Balance.world.forage_per_day * cfg.forage_mult)) + (2 if first else 0))
		var tries := 0
		while n > 0 and tries < 300:
			tries += 1
			var x := r.randi_range(1, m.w - 2)
			var y := r.randi_range(1, m.h - 2)
			if m.tile_at(x, y) != "grass" or not m.tile_free(x, y) or m.is_clear(x, y) or RiverPosts.on_top(m, x, y):
				continue
			m.add_obj(x, y, "forage", {"item": pool[r.randi() % pool.size()]})
			n -= 1
		if mid != "homestead" and r.randf() < 0.45:
			for t in 100:
				var x := r.randi_range(1, m.w - 2)
				var y := r.randi_range(1, m.h - 2)
				if m.tile_at(x, y) == "grass" and m.tile_free(x, y) and not m.is_clear(x, y):
					m.add_obj(x, y, "dig_spot")
					break
	Coast.daily_beach(maps, r)
	Hollow.daily(maps, r)
	FarmCave.daily(maps)
	Countryside.daily(maps)
	Highlands.daily(maps, r)
	Detector.morning(maps, r)
	if first:
		return
	var hm: GameMap = maps.homestead
	var n2 := int(round(Balance.world.debris_per_night * cfg.debris_respawn_mult))
	var tries2 := 0
	while n2 > 0 and tries2 < 300:
		tries2 += 1
		var x := r.randi_range(2, hm.w - 3)
		var y := r.randi_range(2, hm.h - 3)
		if hm.tile_at(x, y) != "grass" or not hm.tile_free(x, y) or hm.is_clear(x, y):
			continue
		var v := r.randf()
		hm.add_obj(x, y, "weeds" if v < 0.6 else ("twig" if v < 0.8 else "rock"))
		n2 -= 1

# ================================================================ contracts (stage 3)
## Cole's board: bosses, the Guild's jobs and neighbours' jobs. See scripts/world/contracts.gd.
func contract_state() -> Dictionary:
	if not (state.get("contracts") is Dictionary): state.contracts = {}
	var cs: Dictionary = state.contracts
	for k in ["active", "done"]:
		if not (cs.get(k) is Array): cs[k] = []
	for k in ["progress", "found"]:
		if not (cs.get(k) is Dictionary): cs[k] = {}
	return cs

func contract_available(c: Dictionary) -> bool:
	var cs := contract_state()
	if cs.active.has(c.id) or cs.done.has(c.id): return false
	if c.get("hidden", false): return false          # starts by itself after another job
	if c.has("after") and not cs.done.has(c.after): return false
	return not c.has("needs") or state.unlocked.get(c.needs, false)

func take_contract(id: String) -> void:
	var cs := contract_state()
	if cs.active.has(id) or cs.done.has(id): return
	cs.active.append(id)
	var c := Contracts.get_def(id)
	toast("Contract taken: " + c.title, "", "gold")
	Sfx.play("writing")      # your name on the board
	check_contracts()

## [have, need] for the journal and the board.
func contract_progress(c: Dictionary) -> Array:
	var cs := contract_state()
	match c.kind:
		"boss": return [1 if cs.done.has(c.id) else 0, 1]
		"find":
			var n := 0
			for i in c.spots.size():
				if cs.found.has("%s:%d" % [c.id, i]): n += 1
			return [n, c.spots.size()]
		"collect": return [min(count_item(c.item), int(c.count)), int(c.count)]
		"waves": return [int(cs.progress.get(c.id, 0)), int(c.waves)]
		"escape": return [1 if cs.done.has(c.id) else 0, 1]
	return [min(int(cs.progress.get(c.id, 0)), int(c.count)), int(c.count)]

func contract_progress_text(c: Dictionary) -> String:
	var pr := contract_progress(c)
	match c.kind:
		"boss": return "Not yet" if pr[0] == 0 else "Done"
		"waves": return "Best: wave %d of %d" % [pr[0], pr[1]]
		"escape": return "Get out" if pr[0] == 0 else "Done"
	return "%d / %d" % pr

## Kills, catches and boss deaths count toward active jobs.
func contract_event(kind: String, data: Dictionary) -> void:
	var cs := contract_state()
	for id in cs.active.duplicate():
		var c := Contracts.get_def(id)
		if c.is_empty(): continue
		if kind == "kill" and c.kind == "kill":
			if c.has("types") and not c.types.has(data.type): continue
			if c.get("stealth", false) and not data.get("stealth", false): continue
			cs.progress[id] = int(cs.progress.get(id, 0)) + 1
		elif kind == "catch" and c.kind == "fish" and data.map == c.map:
			cs.progress[id] = int(cs.progress.get(id, 0)) + 1
		elif kind == "boss" and c.kind == "boss" and c.boss == data.type:
			complete_contract(c, data.get("at", player.pos))
			continue
		elif kind == "enter" and c.kind == "escape" and data.map == c.goal:
			complete_contract(c, player.pos)
			continue
		else:
			continue
		check_contracts()

func check_contracts() -> void:
	var cs := contract_state()
	for id in cs.active.duplicate():
		var c := Contracts.get_def(id)
		if c.is_empty() or c.kind in ["boss", "waves", "escape"]: continue
		var pr := contract_progress(c)
		if pr[0] >= pr[1]:
			complete_contract(c, player.pos)

func complete_contract(c: Dictionary, at: Vector2) -> void:
	var cs := contract_state()
	if not cs.active.has(c.id): return
	cs.active.erase(c.id)
	cs.done.append(c.id)
	if c.kind == "collect":
		remove_item(c.item, int(c.count))
	if c.kind == "find" and c.get("consume", false):
		for sp in c.spots:
			remove_item(sp[0], 1)
	for it in c.get("consume_items", []):
		remove_item(it, 1)
	var r: Dictionary = c.reward
	var parts := []
	if r.has("money"):
		var m := int(round(r.money * mode_cfg().bonus_reward_mult))
		state.money = int(state.money) + m
		parts.append("%d gold" % m)
	for it in r.get("items", []):
		give_or_drop(it, at)
		parts.append(Data.items[it].name)
	toast("Contract complete: %s (%s)" % [c.title, ", ".join(parts)], "", "gold")
	Sfx.play("coin")
	add_xp("survival", 80)
	if c.has("then") and not cs.done.has(c.then) and not cs.active.has(c.then):
		cs.active.append(c.then)
		var nx := Contracts.get_def(c.then)
		toast(nx.get("start_text", "New contract: " + nx.title), "", "bad")
		if world and Halvorsen.LAB_MAPS.has(map.id):
			world.spawn_lockdown(map)

func give_or_drop(id: String, at: Vector2) -> void:
	var left := add_item(id, 1, {"silent": true})
	if left > 0 and world:
		world.spawn_drop(id, left, at)

## Quest items waiting in a container for an active "find" job ("" if none).
func contract_find(map_id: String, o: Dictionary) -> String:
	var cs := contract_state()
	for id in cs.active:
		var c := Contracts.get_def(id)
		if c.get("kind", "") != "find": continue
		for i in c.spots.size():
			var sp: Array = c.spots[i]
			var key := "%s:%d" % [id, i]
			var spt := MapScale.t(str(sp[1]), int(sp[2]), int(sp[3]))
			if sp[1] == map_id and spt.x == int(o.x) and spt.y == int(o.y) and not cs.found.has(key):
				cs.found[key] = true
				return sp[0]
	return ""

## Items for "collect" jobs that turn up while you search ([] if none).
func contract_collect_roll(tags: Array) -> Array:
	var out := []
	var cs := contract_state()
	for id in cs.active:
		var c := Contracts.get_def(id)
		if c.get("kind", "") != "collect" or not c.tags.any(func(t): return tags.has(t)): continue
		if count_item(c.item) < int(c.count) and rng.randf() < 0.6:
			out.append(c.item)
	if int(state.stats.get("notes", 0)) < 10 and rng.randf() < 0.035:
		out.append("conspiracy_note")
	return out

# ---------------------------------------------------------------- the Overpass: waves
func start_waves(id: String) -> void:
	var c := Contracts.get_def(id)
	if not contract_state().active.has(id):
		ui.say("", "A road flare in a coffee can, wired to a post. Someone left a note: \"Light it when the road's clear. The bus will see it.\" (Take the Overpass contract from Cole's board first.)")
		return
	if not event.is_empty():
		return
	event = {"id": id, "map": c.map, "wave": 0, "t": 2.0, "spawned": false}
	toast("You light the flare. Hold the road!", "", "warn")
	Sfx.play("boom")

func fail_event(msg: String) -> void:
	for e in enemies.duplicate():
		if e.get("hunt", false): enemies.erase(e)
	event = {}
	toast(msg, "", "bad")

func update_event(dt: float) -> void:
	if event.is_empty() or map == null or map.id != event.map:
		return
	var c := Contracts.get_def(event.id)
	var ct := map.dt(int(c.at[0]), int(c.at[1]))
	var at := Vector2(ct.x * 16 + 8, ct.y * 16 + 8)
	if player.pos.distance_to(at) > float(c.radius) * 16.0 * 1.6 * map.scale:
		fail_event("You fell back too far. The road isn't clear. Light the flare again to retry.")
		return
	var left := enemies.filter(func(e): return e.get("hunt", false)).size()
	if left > 0:
		return
	event.t = float(event.t) - dt
	if float(event.t) > 0:
		return
	var cs := contract_state()
	if int(event.wave) >= int(c.waves):
		cs.progress[c.id] = int(c.waves)
		event = {}
		toast("Headlights on Elm Street. The last bus rattles over the overpass, full of faces at the windows.", "", "gold")
		complete_contract(c, player.pos)
		return
	event.wave = int(event.wave) + 1
	cs.progress[c.id] = max(int(cs.progress.get(c.id, 0)), int(event.wave) - 1)
	event.t = 3.0
	if world: world.spawn_wave(int(event.wave), at)
	toast("Wave %d of %d" % [int(event.wave), int(c.waves)], "", "warn")

# ---------------------------------------------------------------- achievements
func achievement_value(stat: String) -> float:
	var st: Dictionary = state.stats
	match stat:
		"sprint_km": return float(st.get("sprint_px", 0.0)) / 16.0 / 1000.0
		"meals": return float(st.get("meals", 0))
		"notes": return float(st.get("notes", 0))
		"wrecks": return float((st.get("wrecks", {}) as Dictionary).size()) if st.get("wrecks") is Dictionary else 0.0
		"long_crits": return float(st.get("long_crit_kills", 0))
		"deepest": return float(state.mine.deepest)
		"unbitten_day": return 0.0 if state.flags.get("bitten", false) else float(state.day)
		"chainsaw": return float(st.get("chainsaw_kills", 0))
		"ghost_nests": return float(st.get("ghost_nests", 0))
		"fast_food": return float((st.get("fast_food", {}) as Dictionary).size()) if st.get("fast_food") is Dictionary else 0.0
		"safehouses": return float((st.get("safehouses", {}) as Dictionary).size()) if st.get("safehouses") is Dictionary else 0.0
		"earned": return float(st.get("earned", 0))
	return 0.0

# ================================================================ sleeping bag
## Sleep where you are, if it's safe. Returns true if you went to sleep.
func use_sleeping_bag() -> bool:
	if map == null: return false
	if map.id == "house":
		toast("Your own bed is right here.", "", "warn")
		return false
	if map.id == "mine":
		toast("Not down here. Something would find you before morning.", "", "warn")
		return false
	var p: Vector2 = player.pos
	var close := enemies.filter(func(e): return float(e.get("turned", 0.0)) <= 0 and not Data.enemies[e.type].get("nest", false) and (map.indoor or (e.pos.distance_to(p) < Safehouses.SAFE_TILES * 16.0 and e.state != "asleep")))
	if not close.is_empty():
		toast("It isn't safe to sleep here. %s" % ("Clear the room first." if map.indoor else "Infected are too close."), "", "warn")
		return false
	if Safehouses.counts(map):
		if not (state.stats.get("safehouses") is Dictionary): state.stats.safehouses = {}
		if not state.stats.safehouses.has(map.id):
			state.stats.safehouses[map.id] = true
			toast("New safehouse: %s (%d)" % [Data.location_names.get(map.id, map.id), state.stats.safehouses.size()], "", "gold")
		check_achievements()
	var pt := Vector2i(int(p.x / 16), int(p.y / 16))
	state.flags.wake_at = {"map": map.id, "x": pt.x, "y": pt.y}
	end_day("sleep")
	return true

# ================================================================ cleared rooms
## After a kill: a fast food restaurant with nothing left in it counts as cleared.
func check_room_cleared() -> void:
	if map == null or not map.indoor: return
	var b := Districts.building(map.id)
	if not b.get("fast_food", false): return
	if enemies.any(func(e): return float(e.get("turned", 0.0)) <= 0): return
	if not (state.stats.get("fast_food") is Dictionary): state.stats.fast_food = {}
	if state.stats.fast_food.has(map.id): return
	state.stats.fast_food[map.id] = true
	toast("%s is clear. (%d of 5 restaurants)" % [b.name, state.stats.fast_food.size()], "", "gold")
	check_achievements()

# ================================================================ horde nests
func nests() -> Dictionary:
	if not (state.get("nests") is Dictionary): state.nests = {}
	return state.nests

## A nest stands unless it was destroyed less than regrow_days ago.
func nest_active(id: String) -> bool:
	var n: Dictionary = nests().get(id, {})
	return not n.has("cleared") or int(state.day) - int(n.cleared) >= int(Balance.hordes.regrow_days)

func nest_regrow_in(id: String) -> int:
	var n: Dictionary = nests().get(id, {})
	if not n.has("cleared"): return 0
	return maxi(0, int(Balance.hordes.regrow_days) - (int(state.day) - int(n.cleared)))

func clear_nest(id: String, ghost: bool) -> void:
	nests()[id] = {"cleared": int(state.day)}
	state.stats.nests_cleared = int(state.stats.get("nests_cleared", 0)) + 1
	if ghost:
		state.stats.ghost_nests = int(state.stats.get("ghost_nests", 0)) + 1
	check_achievements()

func check_achievements() -> void:
	if not (state.get("achievements") is Dictionary): state.achievements = {"done": []}
	var done: Array = state.achievements.get("done", [])
	state.achievements.done = done
	for a in Contracts.ACHIEVEMENTS:
		if a.has("todo") or done.has(a.id): continue
		if achievement_value(a.stat) >= float(a.goal):
			done.append(a.id)
			give_or_drop(a.reward, player.pos if not player.is_empty() else Vector2.ZERO)
			toast("Achievement: %s. Reward: %s" % [a.title, Data.items[a.reward].name], "", "gold")
			Sfx.play("coin")

# ================================================================ NPCs
func npc_schedule(id: String) -> Array:
	var S: Dictionary = Data.npcs[id].schedules
	var sv := Story.visit(id)
	if not sv.is_empty():
		return sv
	if S.has("day1") and int(state.get("day", 0)) == 1:
		return S.day1
	if S.has("tavern_open") and Restoration.done("tavern"):
		return S.tavern_open
	if S.has(weekday()):
		return S[weekday()]
	if S.has("rain") and (state.weather == "rain" or state.weather == "storm"):
		return S.rain
	return S.default

func npc_entry_now(id: String) -> Array:
	var fe := Festivals.npc_entry(id)      # on a festival day everyone is at the square (real tiles already)
	if not fe.is_empty():
		return fe
	var sch := npc_schedule(id)
	var e: Array = sch[0]
	for s in sch:
		if s[0] <= int(state.time):
			e = s
	# schedules are written on the design grid; scaled maps place them on the real one
	if e.size() >= 4 and MapScale.f(str(e[1])) > 1:
		var rt = MapScale.t(str(e[1]), int(e[2]), int(e[3]))
		e = e.duplicate()
		e[2] = rt.x; e[3] = rt.y
	return e

func sync_npcs() -> void:
	for id in npcs:
		var n: Dictionary = npcs[id]
		var e := npc_entry_now(id)
		n.entry = e
		n.path = null
		n.map = e[1]
		if e[1] != "":
			n.pos = Vector2(e[2] * 16 + 8, e[3] * 16 + 14)
			n.dir = e[4]

func update_npcs(dt: float) -> void:
	for id in npcs:
		var n: Dictionary = npcs[id]
		var e := npc_entry_now(id)
		if e != n.entry:
			n.entry = e
			if e[1] == "":
				n.map = ""
				n.path = null
			elif n.map == e[1] and maps.has(n.map):
				var p = MapBuilder.find_path(maps[n.map], int(n.pos.x) / 16, int(n.pos.y - 4) / 16, e[2], e[3])
				if p != null:
					n.path = p
				else:
					n.pos = Vector2(e[2] * 16 + 8, e[3] * 16 + 14)
					n.dir = e[4]
			else:
				n.map = e[1]
				n.pos = Vector2(e[2] * 16 + 8, e[3] * 16 + 14)
				n.dir = e[4]
				n.path = null
		if n.path != null and not n.path.is_empty() and maps.has(n.map):
			var nm: GameMap = maps[n.map]
			var here := Vector2i(int(n.pos.x) / 16, int(n.pos.y - 4) / 16)
			var end: Vector2i = n.path[n.path.size() - 1]
			# something was built in the way since the path was planned: find a new way (or skip ahead)
			if n.path[0] != end and nm.is_solid(n.path[0].x, n.path[0].y):
				var np = MapBuilder.find_path(nm, here.x, here.y, end.x, end.y)
				if np == null or np.is_empty():
					n.pos = Vector2(end.x * 16 + 8, end.y * 16 + 14)
					n.path = null
					n.dir = e[4] if e.size() > 4 else "down"
					continue
				n.path = np
			# the player is standing in the way: wait a moment, then walk round them
			var step: Vector2i = n.path[0]
			var step_pos := Vector2(step.x * 16 + 8, step.y * 16 + 14)
			if map != null and map.id == n.map and player.pos.distance_to(step_pos) < 11.0 and player.pos.distance_to(n.pos) < 22.0:
				n.wait_t = float(n.get("wait_t", 0.0)) + dt
				n.moving = false
				n.frame = 0
				if float(n.wait_t) < 1.0:
					continue
				n.wait_t = 0.0
				var pt := Vector2i(int(player.pos.x) / 16, int(player.pos.y - 4) / 16)
				var around = MapBuilder.find_path(nm, here.x, here.y, end.x, end.y, 4000, {pt: true})
				if around != null and not around.is_empty():
					n.path = around
				continue
			n.wait_t = 0.0
		if n.path != null and not n.path.is_empty():
			var t: Vector2i = n.path[0]
			var goal := Vector2(t.x * 16 + 8, t.y * 16 + 14)
			var d: Vector2 = goal - n.pos
			var sp := 34.0 * dt
			if d.length() <= sp:
				n.pos = goal
				n.path.pop_front()
				if n.path.is_empty():
					n.dir = e[4] if e.size() > 4 else "down"
					n.path = null
			else:
				n.pos += d.normalized() * sp
				n.dir = ("left" if d.x < 0 else "right") if abs(d.x) > abs(d.y) else ("up" if d.y < 0 else "down")
			n.walk_t += dt
			n.frame = int(n.walk_t / 0.11) % 6
			n.moving = true
		else:
			n.frame = 0
			n.moving = false

func hearts(id: String) -> int:
	return min(Balance.friendship.max_hearts, int(state.npcs[id].points) / Balance.friendship.points_per_heart)

func gift_taste(npc_id: String, item_id: String) -> String:
	var d: Dictionary = Data.npcs[npc_id]
	var cat = "cat:" + Data.items[item_id].cat
	for pair in [[d.loves, "love"], [d.dislikes, "dislike"], [d.likes, "like"]]:
		if pair[0].has(item_id): return pair[1]
	for pair in [[d.loves, "love"], [d.dislikes, "dislike"], [d.likes, "like"]]:
		if pair[0].has(cat): return pair[1]
	return "neutral"

func talk_to(id: String) -> void:
	var d: Dictionary = Data.npcs[id]
	var rel: Dictionary = state.npcs[id]
	var n: Dictionary = npcs[id]
	var dp: Vector2 = player.pos - n.pos
	n.dir = ("right" if dp.x > 0 else "left") if abs(dp.x) > abs(dp.y) else ("down" if dp.y > 0 else "up")
	if not rel.met:
		rel.met = true
		rel.talked_day = state.day
		rel.points = int(rel.points) + Balance.friendship.talk_points
		# Hal meets you at the farm gate on your first morning
		var first: Array = d.dialogue.gate if d.dialogue.has("gate") and n.map == "homestead" else d.dialogue.intro
		ui.dialogue(id, first.duplicate(), func():
			if id == "ruth":
				state.money = int(state.money) + 100
				toast("+100 gold from Ruth", "", "gold")
				Sfx.play("coin")
			if id == "wren":
				state.flags.got_rod = true
				var left := add_item("fishing_rod", 1)
				if left > 0 and world:
					world.spawn_drop("fishing_rod", 1, player.pos)
			check_quest_unlocks()
			quest_event("talk", {"npc": id})
			if ui.overlay.is_empty() and shop_at_work(id) != "": open_shop(shop_at_work(id)))
		return
	if Story.talk(id):      # Dec 7: the main story's beats come first
		return
	var ev := due_heart_event(id)
	if ev > 0:
		play_heart_event(id, ev)
		return
	var s = selected_stack()
	if s != null and item_flags(s.id).giftable and can_gift(id):
		var item_id: String = s.id
		ui.choice(d.name, "Give %s to %s?" % [Data.items[item_id].name, d.name.split(" ")[0]], [
			{"label": "Give gift", "fn": func(): give_gift(id, item_id)},
			{"label": "Just talk", "fn": func(): chat(id)},
			{"label": "Cancel", "fn": func(): pass},
		])
		return
	chat(id)

func is_birthday(id: String) -> bool:
	var b: Dictionary = Data.npcs[id].birthday
	return b.season == season() and int(b.day) == day_of_season()

func can_gift(id: String) -> bool:
	var rel: Dictionary = state.npcs[id]
	if int(rel.gifted_day) == int(state.day):
		return false
	if is_birthday(id):
		return true
	var week := int((int(state.day) - 1) / 7)
	return int(rel.get("gift_week", -1)) != week or int(rel.get("gifts_week_n", 0)) < Balance.friendship.gifts_per_week

func due_heart_event(id: String) -> int:
	var seen: Array = state.npcs[id].get("events_seen", [])
	if int(state.npcs[id].get("event_day", -1)) == int(state.day):
		return 0
	for h in [2, 4, 6]:
		if hearts(id) >= h and not seen.has(h) and Data.heart_events.get(id, {}).has(h):
			return h
	return 0

func play_heart_event(id: String, h: int) -> void:
	var ev: Dictionary = Data.heart_events[id][h]
	var rel: Dictionary = state.npcs[id]
	if not rel.has("events_seen"): rel.events_seen = []
	rel.events_seen.append(h)
	rel.event_day = state.day
	if int(rel.talked_day) != int(state.day):
		rel.talked_day = state.day
		rel.points = min(1000, int(rel.points) + Balance.friendship.talk_points)
	var nm: String = Data.npcs[id].name.split(" ")[0]
	ui.dialogue(id, ev.lines.duplicate(), func():
		if ev.has("reward"):
			add_item(ev.reward[0], int(ev.reward[1]))
		var opts := []
		for o in ev.options:
			var pts: int = o[1]
			var reply: String = o[2]
			opts.append({"label": o[0], "fn": func():
				rel.points = clamp(int(rel.points) + pts, 0, 1000)
				ui.dialogue(id, [reply])})
		ui.choice(nm, ev.q if ev.q != "" else "...", opts))

func chat(id: String) -> void:
	var d: Dictionary = Data.npcs[id]
	var rel: Dictionary = state.npcs[id]
	if int(rel.talked_day) != int(state.day):
		rel.talked_day = state.day
		rel.points = min(1000, int(rel.points) + Balance.friendship.talk_points)
	var D: Dictionary = d.dialogue
	var s := season()
	var pool: Array = D.generic.duplicate()
	if D.has(s): pool.append_array(D[s] + D[s])
	if (state.weather == "rain" or state.weather == "storm") and D.has("rain"): pool.append_array(D.rain + D.rain)
	if hearts(id) >= 3 and D.has("hearts"): pool.append_array(D.hearts)
	var b: Dictionary = d.birthday
	if b.season == s and int(b.day) == day_of_season():
		pool = ["It's my birthday today! Thanks for stopping by."]
	# Dec 7 (Daniel): a shopkeeper at work opens the shop once you've finished talking
	var sid := shop_at_work(id)
	ui.dialogue(id, [pool[rng.randi() % pool.size()]], (func(): open_shop(sid)) if sid != "" else null)

## The shop this neighbour is minding right now (they own it, it's open, and you're both in it), or "".
func shop_at_work(id: String) -> String:
	if map == null: return ""
	for sid in Data.shops:
		var sh: Dictionary = Data.shops[sid]
		if str(sh.get("owner", "")) == id and str(sh.get("map", "")) == map.id and is_shop_open(sid):
			return sid
	return ""

func open_shop(sid: String) -> void:
	if ui == null or sid == "": return
	ui.open("forge" if sid == "forge" else "shop", {"shop": sid})

func give_gift(id: String, item_id: String) -> void:
	var rel: Dictionary = state.npcs[id]
	var F: Dictionary = Balance.friendship
	var d: Dictionary = Data.npcs[id]
	if not remove_item(item_id, 1):
		return
	var taste := gift_taste(id, item_id)
	var pts: int = {"love": F.gift_love, "like": F.gift_like, "neutral": F.gift_neutral, "dislike": F.gift_dislike}[taste]
	if is_birthday(id) and pts > 0:
		pts *= F.birthday_mult
	else:
		var week := int((int(state.day) - 1) / 7)
		if int(rel.get("gift_week", -1)) != week:
			rel.gift_week = week
			rel.gifts_week_n = 0
		rel.gifts_week_n = int(rel.gifts_week_n) + 1
	rel.points = clamp(int(rel.points) + pts, 0, 1000)
	rel.gifted_day = state.day
	if int(rel.talked_day) != int(state.day):
		rel.talked_day = state.day
		rel.points = min(1000, int(rel.points) + F.talk_points)
	rel.known[item_id] = taste
	emote(npcs.get(id), {"love": "heart", "like": "heart", "neutral": "dots", "dislike": "angry"}[taste], 2.5)
	ui.dialogue(id, [d.dialogue.gift[taste]])

# ================================================================ quests
func quest_def(id: String) -> Dictionary:
	for q in Data.quests:
		if q.id == id:
			return q
	return {}

func check_quest_unlocks(silent := false) -> void:
	var q: Dictionary = state.quests
	for d in Data.quests:
		if q.active.has(d.id) or q.done.has(d.id):
			continue
		if d.has("requires") and not q.done.has(d.requires):
			continue
		if d.has("requires_flag") and not state.flags.get(d.requires_flag, false):
			continue
		if d.has("requires_met") and not state.npcs.get(d.requires_met, {}).get("met", false):
			continue
		q.active.append(d.id)
		if not silent:
			toast("New task: " + d.title, "", "gold")

func quest_event(type: String, data: Dictionary) -> void:
	var q: Dictionary = state.quests
	for id in q.active.duplicate():
		var d := quest_def(id)
		if d.is_empty() or d.type != type:
			continue
		var done := false
		if type == "talk":
			if not q.progress.has(id): q.progress[id] = []
			var list: Array = q.progress[id]
			if d.targets.has(data.npc) and not list.has(data.npc):
				list.append(data.npc)
			done = d.targets.all(func(t): return list.has(t))
		elif type == "mine_floor":
			q.progress[id] = max(int(q.progress.get(id, 0)), int(data.floor))
			done = q.progress[id] >= d.count
		else:
			q.progress[id] = int(q.progress.get(id, 0)) + int(data.get("n", 1))
			done = q.progress[id] >= d.count
		if done:
			complete_quest(d)

func quest_progress_text(d: Dictionary) -> String:
	var p = state.quests.progress.get(d.id)
	if d.type == "talk":
		return "%d / %d met" % [p.size() if p != null else 0, d.targets.size()]
	return "%d / %d" % [min(int(p) if p != null else 0, d.count), d.count]

func complete_quest(d: Dictionary) -> void:
	var q: Dictionary = state.quests
	q.active.erase(d.id)
	q.done.append(d.id)
	var r: Dictionary = d.get("reward", {})
	var parts := []
	if r.has("money"):
		var m := int(round(r.money * mode_cfg().bonus_reward_mult))
		state.money = int(state.money) + m
		parts.append("%d gold" % m)
	for pair in r.get("items", []):
		var left := add_item(pair[0], pair[1], {"silent": true})
		if left > 0 and world:
			world.spawn_drop(pair[0], left, player.pos)
		parts.append("%d %s" % [pair[1], Data.items[pair[0]].name])
	if r.has("unlock"):
		unlock_region(r.unlock, true)
		parts.append(Districts.UNLOCKS[r.unlock].gate + " opened")
	toast("Task complete: " + d.title + (" (" + ", ".join(parts) + ")" if parts.size() else ""), "", "gold")
	Sfx.play("coin")
	check_quest_unlocks()

# ================================================================ shops
func shop_owner_present(shop_id: String) -> bool:
	var sh: Dictionary = Data.shops[shop_id]
	if sh.get("resident", false): return true      # a shopkeeper who keeps shop hours (Mabel)
	return npcs.has(sh.owner) and npcs[sh.owner].map == sh.map

func shop_hours_open(shop_id: String) -> bool:
	var sh: Dictionary = Data.shops[shop_id]
	return not sh.closed_days.has(weekday()) and int(state.time) >= sh.open and int(state.time) < sh.close

func is_shop_open(shop_id: String) -> bool:
	return shop_hours_open(shop_id) and shop_owner_present(shop_id)

func shop_door_open(shop_id: String) -> bool:
	var sh: Dictionary = Data.shops[shop_id]
	if sh.closed_days.has(weekday()):
		return false
	return int(state.time) >= sh.open - 90 and int(state.time) < sh.close + 60

func shop_closed_text(shop_id: String) -> String:
	var sh: Dictionary = Data.shops[shop_id]
	return "%s is closed. Open %s to %s, closed %s." % [sh.name, fmt_time(sh.open), fmt_time(sh.close), ", ".join(sh.closed_days.map(func(x): return x + "days"))]

func shop_stock(shop_id: String) -> Array:
	var sh: Dictionary = Data.shops[shop_id]
	var s := season()
	var list: Array = []
	for e0 in sh.stock:
		if e0.has("rotating"): list.append_array(rotating_stock(e0.rotating, int(e0.count)))
		else: list.append(e0)
	if shop_id == "clinic" and Restoration.done("clinic"):
		list.append_array(Restoration.clinic_stock())
	list = list.filter(func(e): return (not e.has("seasons") or e.seasons.has(s)) and (not e.has("min_deepest") or int(state.mine.deepest) >= e.min_deepest))
	var sale_idx := -1
	if sh.daily_sale:
		var goods := []
		for i in list.size():
			if list[i].has("id"):
				goods.append(i)
		if not goods.is_empty():
			sale_idx = goods[int(Art.hash2(int(state.day), 3, 11) * goods.size())]
	var out := []
	for i in list.size():
		var e: Dictionary = list[i].duplicate()
		if e.get("service", "") == "house_repair":
			var stage := next_house_repair()
			if stage.is_empty() or state.flags.has("house_repair_to"):
				continue
			e.name = stage.name
			e.price = stage.price
			e.mats = stage.mats
			e.desc = stage.desc + " Needs " + ", ".join(stage.mats.map(func(m): return "%d %s" % [m[1], Data.items[m[0]].name])) + ". Ready tomorrow."
		if e.get("service", "") == "house_upgrade":
			var up := next_house_upgrade()
			if up.is_empty() or state.flags.has("house_upgrade_to"):
				continue
			e.name = up.name
			e.price = up.price
			e.mats = up.mats
			e.desc = up.desc + " Needs " + ", ".join(up.mats.map(func(m): return "%d %s" % [m[1], Data.items[m[0]].name])) + ". Ready tomorrow."
			if house_condition() < int(up.needs):
				e.desc = up.desc + " First the outside needs \"%s\"." % Balance.services.house_repairs.filter(func(r): return int(r.to) == int(up.needs))[0].name
		if e.get("service", "") == "pack_upgrade":
			var tier := next_pack_tier()
			if tier.is_empty():
				continue
			e.name = "Pack upgrade: %d slots" % int(tier.size)
			e.price = tier.price
			e.mats = tier.mats
			e.desc = "Hal stitches more pockets onto your pack (now %d slots). Needs %s." % [int(state.inv_size), ", ".join(tier.mats.map(func(m): return "%d %s" % [m[1], Data.items[m[0]].name]))]
		if e.get("service", "") == "coop" and (has_building("coop") or count_item("coop_kit") > 0):
			continue
		if e.get("service", "") == "greenhouse" and (state.flags.get("greenhouse", false) or state.flags.get("greenhouse_pending", false)):
			continue
		if e.get("service", "") == "yard" and (Yard.built() or state.flags.get("yard_pending", false) or not state.flags.get("yard_offer", false)):
			continue
		if e.get("service", "") == "unlock" and (state.unlocked.get(e.region, false) or state.flags.get("pending_unlocks", []).has(e.region)):
			continue
		if e.get("service", "") == "unlock" and e.has("needs_region") and not state.unlocked.get(e.needs_region, false):
			continue
		if e.get("service", "") == "fish_checklist":
			e.desc = Coast.checklist_text()
		if e.get("service", "") == "contracts":
			var avail := Contracts.CONTRACTS.filter(func(c): return contract_available(c)).size()
			e.desc = "Bosses, Guild jobs and neighbours' jobs. %d posted, %d in progress, %d done." % [avail, contract_state().active.size(), contract_state().done.size()]
		if e.get("service", "") == "bounty":
			var b = state.get("bounty")
			if b == null or b.is_empty():
				var done := int(state.flags.get("bounties_done", 0))
				e.name = "Take a bounty"
				e.desc = "Put down %d infected anywhere. Reward: %d gold." % [10 + 5 * done, 400 + 150 * done]
			else:
				var prog: int = int(state.stats.infected_defeated) - int(b.start)
				e.name = "Claim bounty" if prog >= int(b.target) else "Bounty in progress"
				e.desc = "%d of %d infected put down. Reward: %d gold." % [min(prog, int(b.target)), int(b.target), int(b.reward)]
		if e.get("service", "") == "animal":
			var homes: Array = Data.animals[e.animal].homes
			var room := 0
			for h in homes: room += max(0, animal_room(h))
			var where: String = " or ".join(homes.map(func(h): return {"house": "your house", "doghouse": "a doghouse"}.get(h, "a " + h)))
			e.desc = Data.shops[shop_id].stock[i].desc + (" Room: %d." % room if room > 0 else " You need %s with room first." % where)
		e.sale = i == sale_idx
		if shop_id == "clinic" and e.get("service", "") == "treatment" and Restoration.done("clinic"):
			e.price = int(e.price) / 2
		e.final_price = int(e.price * 0.75) if e.sale else int(e.price)
		if state.flags.get("brightwater_lives", false):
			e.final_price = int(round(e.final_price * Restoration.DISCOUNT))
		out.append(e)
	return out

## A shop's changing selection: new picks every Monday.
func rotating_stock(pool_id: String, n: int) -> Array:
	var pool: Array = []
	if pool_id == "guild_arms":
		for tag in ["police", "military", "sports", "hardware", "wilderness", "gun_store", "farm", "pawn", "construction"]:
			for id in Data.loot_tags.get(tag, []):
				if Data.items[id].get("rarity", "") == "Normal" and not pool.has(id) and Data.items[id].cat in ["weapon", "gear"] and not id in ["machete", "scrap_crossbow"]:
					pool.append(id)
	pool.sort()
	var r := RandomNumberGenerator.new()
	r.seed = int(state.seed) ^ (int((int(state.day) - 1) / 7) * 7919)
	var out := []
	for i in n:
		if pool.is_empty(): break
		var id: String = pool[r.randi() % pool.size()]
		pool.erase(id)
		out.append({"id": id, "price": int(Data.items[id].price * 2)})
	return out

func shop_buy(shop_id: String, e: Dictionary, qty: int) -> String:
	var cost: int = e.final_price * qty
	if int(state.money) < cost:
		Sfx.play("error")
		return "Not enough gold."
	if e.get("service", "") == "pack_upgrade":
		var tier := next_pack_tier()
		if tier.is_empty():
			return "Your pack can't get any bigger."
		for m in tier.mats:
			if count_item(m[0]) < m[1]:
				Sfx.play("error")
				return "Hal needs %d %s (you have %d)." % [m[1], Data.items[m[0]].name, count_item(m[0])]
		for m in tier.mats:
			remove_item(m[0], m[1])
		state.money = int(state.money) - cost
		grow_pack(int(tier.size))
		toast("Hal stitches on more pockets: your pack now holds %d." % int(tier.size), "", "gold")
		Sfx.play("coin")
		return ""
	if e.get("service", "") == "house_upgrade":
		var up := next_house_upgrade()
		if up.is_empty():
			return "There's nothing left for Hal to do inside."
		if house_condition() < int(up.needs):
			Sfx.play("error")
			return "Hal wants the outside sound first: \"%s\"." % Balance.services.house_repairs.filter(func(r): return int(r.to) == int(up.needs))[0].name
		for m in up.mats:
			if count_item(m[0]) < m[1]:
				Sfx.play("error")
				return "Hal needs %d %s (you have %d)." % [m[1], Data.items[m[0]].name, count_item(m[0])]
		for m in up.mats:
			remove_item(m[0], m[1])
		state.money = int(state.money) - cost
		state.flags.house_upgrade_to = int(up.to)
		Sfx.play("coin")
		toast("Hal will work inside the farmhouse tonight. Anything you've placed stays.")
		return ""
	if e.get("service", "") == "house_repair":
		var stage := next_house_repair()
		if stage.is_empty():
			return "Your farmhouse is already fully restored."
		for m in stage.mats:
			if count_item(m[0]) < m[1]:
				Sfx.play("error")
				return "Hal needs %d %s (you have %d)." % [m[1], Data.items[m[0]].name, count_item(m[0])]
		for m in stage.mats:
			remove_item(m[0], m[1])
		state.money = int(state.money) - cost
		state.flags.house_repair_to = stage.to
		Sfx.play("coin")
		toast("Hal will work on the farmhouse tonight.")
		return ""
	if e.get("service", "") == "repair":
		ui.open("repair", {"owner": Data.shops[shop_id].owner})
		return ""
	if e.get("service", "") == "treatment":
		if float(state.health) >= max_health() and float(state.energy) >= max_energy() * 0.5 and conditions().is_empty():
			return "Elias looks you over. \"You're fine. Go eat something.\""
		state.money = int(state.money) - cost
		var had := conditions().keys().filter(func(k): return k != "chilled" and k != "turning")
		var turning = conditions().get("turning")
		state.conditions = {}
		if turning != null:
			# Dec 2: Elias can't cure a bite, but he can slow it, once per bite
			if not turning.get("elias", false):
				turning.elias = true
				turning.until = int(turning.until) + int(Balance.bites.elias_slow_hours) * 60
				toast("Elias goes pale when he sees the bite. He gives you something from a locked drawer: \"It won't stop it. It buys you a day.\"", "", "bad")
			conditions().turning = turning
		state.health = max_health()
		state.energy = maxf(float(state.energy), max_energy() * 0.5)
		Sfx.play("eat")
		toast("Elias patches you up%s. Good as new." % (" and treats your " + ", ".join(had.map(func(k): return Injuries.NAMES[k].to_lower())) if not had.is_empty() else ""))
		return ""
	if e.get("service", "") == "yard":
		for m in e.mats:
			if count_item(m[0]) < m[1]:
				Sfx.play("error")
				return "Jo needs %d %s for the yard (you have %d)." % [m[1], Data.items[m[0]].name, count_item(m[0])]
		for m in e.mats:
			remove_item(m[0], m[1])
		state.flags.yard_pending = true
		Sfx.play("coin")
		toast("Jo will lay out your work yard tonight, east of the path by your front door.")
		return ""
	if e.get("service", "") == "greenhouse":
		for m in e.mats:
			if count_item(m[0]) < m[1]:
				Sfx.play("error")
				return "Jo needs %d %s for the greenhouse (you have %d)." % [m[1], Data.items[m[0]].name, count_item(m[0])]
		for m in e.mats:
			remove_item(m[0], m[1])
		state.money = int(state.money) - cost
		state.flags.greenhouse_pending = true
		Sfx.play("coin")
		toast("Jo will rebuild your greenhouse tonight.")
		return ""
	if e.get("service", "") == "contracts":
		ui.open("contracts")
		return ""
	if e.get("service", "") == "fish_checklist":
		return Coast.claim_checklist()
	if e.get("service", "") == "unlock":
		for m in e.mats:
			if count_item(m[0]) < m[1]:
				Sfx.play("error")
				return "Jo needs %d %s for this (you have %d)." % [m[1], Data.items[m[0]].name, count_item(m[0])]
		for m in e.mats:
			remove_item(m[0], m[1])
		state.money = int(state.money) - cost
		if not (state.flags.get("pending_unlocks") is Array): state.flags.pending_unlocks = []
		state.flags.pending_unlocks.append(e.region)
		Sfx.play("coin")
		toast("Jo will have it done by morning.")
		return ""
	if e.get("service", "") == "bounty":
		var b = state.get("bounty")
		var kills := int(state.stats.infected_defeated)
		if b == null or b.is_empty():
			var done := int(state.flags.get("bounties_done", 0))
			state.bounty = {"target": 10 + 5 * done, "start": kills, "reward": 400 + 150 * done}
			toast("Bounty taken: put down %d infected." % int(state.bounty.target))
			return ""
		if kills - int(b.start) >= int(b.target):
			state.money = int(state.money) + int(b.reward)
			state.flags.bounties_done = int(state.flags.get("bounties_done", 0)) + 1
			state.bounty = {}
			add_xp("survival", 40)
			Sfx.play("coin")
			toast("Bounty paid: +%d gold." % int(b.reward), "", "gold")
			return ""
		return "Not done yet: %d of %d infected." % [kills - int(b.start), int(b.target)]
	if e.get("service", "") == "coop":
		for m in e.mats:
			if count_item(m[0]) < m[1]:
				Sfx.play("error")
				return "Marisol needs %d %s for the coop (you have %d)." % [m[1], Data.items[m[0]].name, count_item(m[0])]
		if not can_fit("coop_kit", 1):
			return "Not enough room in your pack."
		for m in e.mats:
			remove_item(m[0], m[1])
		state.money = int(state.money) - cost
		add_item("coop_kit", 1)
		Sfx.play("coin")
		return ""
	if e.get("service", "") == "animal":
		var kind: String = e.animal
		if home_for(kind) == "":
			Sfx.play("error")
			var homes: Array = Data.animals[kind].homes
			if homes.has("doghouse"): return "You need a Doghouse on your farm (one per dog). Craft one at a Workbench."
			if homes.has("barn") and not has_building("barn"): return "You need a barn first. Craft a Barn Kit at a Workbench."
			if not homes.any(func(h): return h in ["coop", "barn", "hutch"] and has_building(h)): return "You need a coop first. Marisol sells Coop Kits."
			return "There's no room left for another %s." % Data.animals[kind].name.to_lower()
		state.money = int(state.money) - cost
		Sfx.play("coin")
		var kind2 := kind
		ui.close()
		ui.open("name_animal", {"kind": kind2, "name": random_animal_name()})
		return ""
	if e.get("service", "") == "backpack":
		if state.flags.get("backpack", false):
			return "You already own the large backpack."
		state.money = int(state.money) - cost
		state.flags.backpack = true
		var add: int = min(Balance.inventory.backpack_bonus, Balance.inventory.max_slots - int(state.inv_size))
		for i in add:
			state.inventory.append(null)
		state.inv_size = int(state.inv_size) + add
		Sfx.play("coin")
		return ""
	if not can_fit(e.id, qty):
		Sfx.play("error")
		return "Not enough room in your pack."
	state.money = int(state.money) - cost
	add_item(e.id, qty, {"silent": true})
	Sfx.play("coin")
	return ""

func sprinkler_tiles(o: Dictionary) -> Array:
	var out := []
	var x := int(o.x)
	var y := int(o.y)
	match obj_def(o).get("sprinkler", ""):
		"plus":
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: out.append(Vector2i(x, y) + d)
		"ring":
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx or dy: out.append(Vector2i(x + dx, y + dy))
		"big":
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if dx or dy: out.append(Vector2i(x + dx, y + dy))
	return out

## Bee houses, worm bins, mushroom logs, fruit trees and crab pots work overnight.
func overnight_object(m: GameMap, o: Dictionary, rep: Dictionary) -> void:
	var d: Dictionary = Data.obj_defs.get(o.type, {})
	if d.has("producer") and int(d.producer[1]) > 0:
		o.days = int(o.get("days", 0)) + 1
		if int(o.days) >= int(d.producer[1]) and o.get("ready", "") == "" and not (o.type == "bee_house" and season() == "winter"):
			var item: String = d.producer[0]
			if o.type == "bee_house" and rng.randf() < 0.35: item = "wildflower_honey"
			if o.type == "mushroom_log" and rng.randf() < 0.15: item = "morel" if season() == "spring" else "glowcap"
			o.ready = item
			o.days = 0
	if o.type == "fruit_tree":
		o.age = int(o.get("age", 0)) + (2 if o.get("fed", false) else 1)
		var fr: String = o.get("fruit", "apple")
		var seasons: Array = Data.items[fr].get("sheet", {}).get("tree", {}).get("seasons", ["autumn"])
		if int(o.age) >= Balance.trees.grow_days and seasons.has(season()):
			o.fruit_n = min(3, int(o.get("fruit_n", 0)) + 1)
		elif not seasons.has(season()):
			o.fruit_n = 0
	if d.get("crab_pot", false) and o.get("bait", false):
		var zone := ""
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if m.tile_at(int(o.x) + dx, int(o.y) + dy) == "water": zone = m.fish_zone if m.fish_zone != "" else "pond"
		if zone != "":
			var pool := []
			for f in Data.fish:
				var fd: Dictionary = Data.fish[f]
				if fd.get("crab", false) and fd.seasons.has(season()): pool.append(f)
			if not pool.is_empty():
				o.catch = pool[rng.randi() % pool.size()]
				o.bait = false

func run_sprinklers() -> int:
	var n := 0
	for mid in maps:
		var m: GameMap = maps[mid]
		for kk in m.objects:
			var o: Dictionary = m.objects[kk]
			if o.type == "part" or not obj_def(o).has("sprinkler"): continue
			for t in sprinkler_tiles(o):
				var sl = m.soil.get(GameMap.k(t.x, t.y))
				if sl != null and int(sl.w) == 0:
					sl.w = 1
					n += 1
	return n

func house_condition() -> int:
	return int(state.flags.get("house_condition", Data.buildings.farmhouse.condition))

## How far Hal has done up the inside of the farmhouse (0 to 3, see MapBuilder.house).
func house_level() -> int:
	return int(state.get("house_level", 0))

func next_house_upgrade() -> Dictionary:
	for stage in Balance.services.house_upgrades:
		if int(stage.to) == house_level() + 1:
			return stage
	return {}

## The farmhouse rebuilt for its level. Everything you placed comes along (same spot, or the nearest free one),
## and what was stored in the built-in chest, fridge or wardrobe moves to the new one.
func rebuild_house() -> void:
	var nm := MapBuilder.house(house_level())
	_fit_house(nm)
	maps.house = nm
	if house_level() >= 3 and not maps.has("cellar"):
		maps.cellar = MapBuilder.cellar()
		if not state.maps_dyn.has("cellar"): state.maps_dyn.cellar = {"objects": maps.cellar.objects, "soil": maps.cellar.soil, "layout": maps.cellar.layout}
		else: maps.cellar.objects = state.maps_dyn.cellar.objects
	_sync_house_door()
	if map != null and map.id == "house": map = nm

## For tests and screenshots: jump straight to a level.
func set_house_level(lv: int) -> void:
	state.house_level = clampi(lv, 0, 3)
	rebuild_house()
	if Yard.built() and maps.has("homestead"): Yard.apply(maps.homestead)

func _fit_house(nm: GameMap) -> void:
	var dyn = state.maps_dyn.get("house")
	if not (dyn is Dictionary) or str(dyn.get("layout", "")) == nm.layout:
		return
	var old: Dictionary = dyn.get("objects", {})
	var stored := {}
	var placed := []
	for kk in old:
		var o: Dictionary = old[kk]
		if o.type == "part": continue
		var built: bool = o.get("fixture", false) or Data.obj_defs.get(o.type, {}).get("fixture", false)
		if built:
			if o.get("items") is Array:
				if not stored.has(o.type): stored[o.type] = []
				stored[o.type].append_array(o.items.filter(func(s): return s != null))
			continue
		placed.append(o)
	# stored things go into the new built-ins of the same kind (a chest's into the chest, and so on)
	for t in stored:
		var dest: Array = []
		for kk in nm.objects:
			var o2: Dictionary = nm.objects[kk]
			if o2.type == t and o2.get("items") is Array: dest.append(o2)
		if dest.is_empty():
			for kk in nm.objects:
				if nm.objects[kk].type == "chest" and nm.objects[kk].get("items") is Array: dest.append(nm.objects[kk])
		if dest.is_empty(): continue
		var size: int = Balance.inventory.fridge_slots if t == "fridge" else Balance.inventory.chest_slots
		var di := 0
		for st in stored[t]:
			while di < dest.size() - 1 and (dest[di].items as Array).filter(func(s): return s != null).size() >= size: di += 1
			var lst: Array = dest[di].items
			var slot := lst.find(null)
			if slot >= 0: lst[slot] = st
			else: lst.append(st)
	# placed things keep their spot where they can, otherwise the nearest free floor
	for o in placed:
		var spot := _free_spot(nm, Vector2i(int(o.x), int(o.y)), int(o.get("w", 1)), int(o.get("h", 1)))
		if spot.x < 0: continue
		var extra: Dictionary = o.duplicate(true)
		extra.erase("x"); extra.erase("y"); extra.erase("type")
		nm.add_obj(spot.x, spot.y, o.type, extra)
	state.maps_dyn.house = {"objects": nm.objects, "soil": nm.soil, "layout": nm.layout}

func _free_spot(m: GameMap, want: Vector2i, w: int, h: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := 1 << 30
	for y in range(2, m.h - 1):
		for x in range(1, m.w - 1):
			var ok := true
			for dy in h:
				for dx in w:
					var tx := x + dx; var ty := y + dy
					if tx >= m.w - 1 or ty >= m.h - 1 or m.get_obj(tx, ty) != null or m.is_solid(tx, ty) or m.warps.any(func(wp): return Rect2i(int(wp.x), int(wp.y), int(wp.get("w", 1)), int(wp.get("h", 1))).has_point(Vector2i(tx, ty))):
						ok = false
			# keep the doorway and the wake-up spot clear
			if Vector2i(x, y) == Vector2i(2, 4) or y == m.h - 2: ok = false
			if not ok: continue
			var d := (x - want.x) * (x - want.x) + (y - want.y) * (y - want.y)
			if d < bd:
				bd = d; best = Vector2i(x, y)
	return best

## The farm's door into the house lands you just inside the house's door.
func _sync_house_door() -> void:
	var door: int = MapBuilder.HOUSE_DOOR[clampi(house_level(), 0, 3)]
	var hh: int = MapBuilder.HOUSE_SIZE[clampi(house_level(), 0, 3)].y
	if not maps.has("homestead"): return
	for w in maps.homestead.warps:
		if w.get("to", "") == "house":
			w.tx = door; w.ty = hh - 2
	for st in maps.homestead.structures:
		if st.get("warp", {}).get("to", "") == "house":
			st.warp.tx = door; st.warp.ty = hh - 2

func next_house_repair() -> Dictionary:
	for stage in Balance.services.house_repairs:
		if stage.to == house_condition() + 1:
			return stage
	return {}

func shop_buys_item(shop_id: String, id: String) -> bool:
	var cat: String = Data.items[id].cat
	if cat in ["weapon", "gear"]:
		return Data.shops[shop_id].buys.has(cat) and Data.items[id].price > 0
	return item_flags(id).sellable and Data.shops[shop_id].buys.has(cat)

## What a shop pays for one of these. Worn weapons and gear fetch less.
func sell_price(s: Dictionary) -> int:
	var it: Dictionary = Data.items[s.id]
	if it.cat in ["weapon", "gear"]:
		var md := max_dur(s.id)
		var frac: float = 1.0 if md <= 0 else float(stack_dur(s)) / float(md)
		return int(it.price * 0.4 * (0.25 + 0.75 * frac)) if not is_broken(s) else int(it.price * 0.05)
	return int(it.price * quality_mult(quality_of(s)))

func shop_sell(shop_id: String, slot: int, qty: int) -> void:
	var s = inv()[slot]
	if s == null or not shop_buys_item(shop_id, s.id):
		return
	qty = min(qty, int(s.qty))
	var gain: int = sell_price(s) * qty
	state.money = int(state.money) + gain
	state.stats.earned = int(state.stats.earned) + gain
	remove_from_slot(slot, qty)
	Sfx.play("coin")

## Buying back a stack you just sold, for what you were paid for it.
func shop_buyback(stack: Dictionary, price: int) -> String:
	if int(state.money) < price:
		Sfx.play("error")
		return "Not enough gold."
	if not can_fit(stack.id, int(stack.qty), null, stack_extras(stack)):
		Sfx.play("error")
		return "No room in your pack."
	add_item(stack.id, int(stack.qty), {"silent": true, "extra": stack_extras(stack)})
	state.money = int(state.money) - price
	state.stats.earned = maxi(0, int(state.stats.earned) - price)
	Sfx.play("coin")
	return ""

# ================================================================ Varga Forge
## Cracking a geode yourself with a Builder's Hammer: no fee.
func crack_geode(geode_id: String, free := false) -> Dictionary:
	return forge_open_geode(geode_id, free)

func forge_open_geode(geode_id: String, free := false) -> Dictionary:
	var fee: int = 0 if free else Balance.services.geode_fee
	if count_item(geode_id) < 1:
		return {"error": "You have no %s." % Data.items[geode_id].name}
	if int(state.money) < fee:
		return {"error": "Not enough gold for the fee."}
	var pick := Stones.crack(geode_id, rng)
	var qty: int = pick.qty
	remove_item(geode_id, 1)
	if not can_fit(pick.id, qty):
		add_item(geode_id, 1, {"silent": true, "no_src": true})
		return {"error": "Make some room in your pack first."}
	state.money = int(state.money) - fee
	add_item(pick.id, qty, {"silent": true})
	state.forge.geodes_opened = int(state.forge.geodes_opened) + 1
	quest_event("geode", {"n": 1})
	Sfx.play("break")
	return {"id": pick.id, "qty": qty, "rare": pick.rare}

func forge_refine(bar: String, qty: int) -> String:
	var r: Dictionary = Data.refining[bar]
	var fee: int = Balance.services.refine_fee_per_bar[bar] * qty
	if count_item(r.ore) < r.ore_qty * qty: return "You need %d %s." % [r.ore_qty * qty, Data.items[r.ore].name]
	if count_item("coal") < r.coal * qty: return "You need %d Coal." % (r.coal * qty)
	if int(state.money) < fee: return "Not enough gold for the fee."
	remove_item(r.ore, r.ore_qty * qty)
	remove_item("coal", r.coal * qty)
	state.money = int(state.money) - fee
	state.forge.orders.append({"bar": bar, "qty": qty, "ready_day": int(state.day) + 1})
	Sfx.play("coin")
	return ""

func forge_collect() -> int:
	var got := 0
	for o in state.forge.orders.duplicate():
		if int(o.ready_day) > int(state.day):
			continue
		if not can_fit(o.bar, int(o.qty)):
			toast("Not enough room to collect everything.", "", "warn")
			break
		add_item(o.bar, int(o.qty))
		got += int(o.qty)
		state.forge.orders.erase(o)
	return got

func next_upgrade(tool: String) -> Dictionary:
	var tr := tool_tier(tool)
	if not Data.tool_defs[tool].upgradable or tr >= Data.tool_tiers.size() - 1:
		return {}
	var u: Dictionary = Data.tool_upgrades[tr + 1].duplicate()
	u.tier = tr + 1
	return u

func tool_effect_text(tool: String, tier: int) -> String:
	match tool:
		"hoe": return ("Hold to till up to %d tiles at once." % Data.area_patterns[tier].size()) if tier else "Tills one tile."
		"watering_can": return "Holds %d waterings.%s" % [Balance.farming.can_base_capacity + tier * Balance.farming.can_capacity_per_tier, (" Hold to water up to %d tiles." % Data.area_patterns[tier].size()) if tier else ""]
		"pickaxe": return "Power %d.%s" % [1 + tier, " Breaks boulders." if tier >= 1 else ""]
		"axe": return "Power %d.%s" % [1 + tier, " Splits large stumps." if tier >= 1 else ""]
	return ""

func forge_upgrade(tool: String) -> String:
	var up := next_upgrade(tool)
	if up.is_empty(): return "That tool cannot be upgraded further."
	for t in state.tools:
		if state.tools[t].upgrading != null:
			return "Ines can only work on one tool at a time."
	if count_item(up.bar) < up.bars: return "You need %d %ss." % [up.bars, Data.items[up.bar].name]
	if int(state.money) < up.cost: return "You need %d gold." % up.cost
	remove_item(up.bar, up.bars)
	state.money = int(state.money) - up.cost
	state.tools[tool].upgrading = {"tier": up.tier, "ready_day": int(state.day) + up.days}
	Sfx.play("coin")
	return ""

# ================================================================ death, collapse, pass out
func player_bitten() -> void:
	# an Antiviral in your pack saves you, with a fever
	if remove_item("antiviral", 1):
		state.flags.bitten = true
		add_condition("sick", true)
		state.health = maxf(1.0, float(state.health) - 20.0)
		toast("The bite breaks the skin. You jam the Antiviral in your arm. You'll live, but the fever is coming.", "antiviral", "bad")
		Sfx.play("hurt")
		return
	# Survivor Mode (Dec 2): the turn starts. You have a while to find an Antiviral; there are no bed saves while you're
	# turning, so if you turn you wake on the morning of your last save from before the bite.
	state.flags.bitten = true
	var c := conditions()
	var B: Dictionary = Balance.bites
	if c.has("turning"):
		c.turning.until = int(c.turning.until) - 6 * 60       # bitten again: it comes on faster
		toast("Another bite. The fever surges.", "", "bad")
		if abs_min() >= int(c.turning.until): turn_now()
		return
	c.turning = {"since": abs_min(), "until": abs_min() + int(B.turn_hours) * 60}
	state.energy = minf(float(state.energy), max_energy())
	Sfx.play("hurt")
	if ui:
		ui.open("message", {"title": "Bitten", "text": "The bite breaks the skin. The fever starts almost at once.\n\nYou will turn in about %d hours. An Antiviral cures it if you take it within a day; after that it only buys time. Dr. Elias may be able to slow it.\n\nYou can't rest easy like this: sleeping won't save your game until you're cured." % int(B.turn_hours)})

## The turn: hours left, or "" when you aren't turning.
func turn_left_text() -> String:
	var c := conditions()
	if not c.has("turning"): return ""
	var mins: int = maxi(0, int(c.turning.until) - abs_min())
	return "(%dh)" % int(ceil(mins / 60.0))

## You turn: back to the last bed save (from before the bite, since none are made while turning).
func turn_now() -> void:
	Sfx.play("death")
	fishing = null
	charge = null
	if reload_checkpoint():
		state.flags.bitten = true        # for the Unseen achievement; the rollback doesn't undo it
		write_save()
		ui.open("death", {"checkpoint": date_label(), "turned": true})

func reload_checkpoint() -> bool:
	var err := load_game(state.mode, int(state.slot))
	if err != "":
		ui.open("message", {"title": "Checkpoint unavailable", "text": err, "then": quit_to_title})
		return false
	return true

func damage_player(amt: float, src = null, cause := "infected") -> void:
	if sandbox_on():
		return
	state.health = max(0.0, state.health - amt)
	player.iframes = Balance.player.iframes_sec
	player.hurt_t = 0.0      # plays the hurt animation
	if src != null:
		player.kb = (player.pos - src).normalized() * 160.0
	floaters.append({"text": "-%d" % int(amt), "pos": player.pos + Vector2(0, -26), "t": 0.9, "color": Color("#ff6060")})
	Sfx.play("hurt")
	Sfx.voice("pain" if amt >= max_health() * 0.2 or state.health < max_health() * 0.25 else "hit")      # Dec 7
	shake = 0.2
	if state.health <= 0:
		collapse(cause)

func collapse(cause: String) -> void:
	if ui.overlay_type() == "collapse":
		return
	if not cause in ["starvation", "dehydration"] and remove_item("adrenaline_shot", 1):
		state.health = 30.0
		add_buff("move speed", 0.3, 3)
		toast("Adrenaline! You're back on your feet.", "adrenaline_shot", "gold")
		Sfx.play("zap")
		return
	var cfg := mode_cfg()
	var lost: int = min(cfg.collapse_money_max, int(state.money * cfg.collapse_money_pct))
	state.money = int(state.money) - lost
	state.stats.collapses = int(state.stats.collapses) + 1
	fishing = null
	charge = null
	enemies = []
	Sfx.play("death")
	ui.open("collapse", {"cause": cause, "lost": lost})

func recover_from_collapse() -> void:
	var cfg := mode_cfg()
	conditions().erase("bleed")      # whoever found you bandaged you up
	state.health = round(max_health() * cfg.collapse_health_restore)
	if is_survivor():
		state.hunger = max(state.hunger, 30.0)
		state.thirst = max(state.thirst, 30.0)
		state.zero_hunger_min = 0
		state.zero_thirst_min = 0
	state.time = int(ceil((int(state.time) + cfg.collapse_hours_lost * 60) / 10.0) * 10)
	if state.time >= Balance.time.pass_out:
		end_day("passout")
		return
	change_map("house", 2, 4, "down", {"silent": true})
	sync_npcs()
	sync_animals(true)

func pass_out() -> void:
	var cfg := mode_cfg()
	var lost: int = min(cfg.pass_out_money_max, int(state.money * cfg.pass_out_money_pct))
	state.money = int(state.money) - lost
	pass_out_lost = lost
	end_day("passout")

# ================================================================ end of day
func end_day(reason: String) -> void:
	var cfg := mode_cfg()
	var rep := {"reason": reason, "from_day": state.day, "lines": [], "sales": [], "total": 0, "lost": pass_out_lost if reason == "passout" else 0}
	pass_out_lost = 0
	if ui: ui.close_all()
	fishing = null
	charge = null
	var restore := 1.0
	if reason == "passout": restore = Balance.energy.pass_out_restore
	elif int(state.time) >= Balance.time.late_sleep_start: restore = Balance.energy.late_sleep_restore
	restore *= survival_mult("sleep")
	if restore < 1.0:
		rep.lines.append("You slept poorly and only recovered %d%% of your energy." % round(restore * 100))
	var prev_season := season()
	# friendships fade a little on days you don't talk
	for nid in state.npcs:
		var rel: Dictionary = state.npcs[nid]
		if rel.met and int(rel.talked_day) != int(state.day):
			rel.points = max(0, int(rel.points) - Balance.friendship.daily_decay)
	# 0. tonight's raid plays out while you sleep
	var had_raid := raid_tonight()
	rep.lines.append_array(resolve_raid(maps.homestead))
	Story.after_raid(had_raid)
	rep.lines.append_array(Raiders.resolve_farm_raid())
	# 1. advance the day
	state.day = int(state.day) + 1
	state.time = Balance.time.day_start
	if state.flags.get("wake_full", false):
		state.flags.erase("wake_full")
		restore = 1.0
	state.energy = round(max_energy() * restore)
	if is_survivor():
		state.health = min(max_health(), state.health + round((max_health() - state.health) * 0.6))
		state.hunger = max(0.0, state.hunger - Balance.survival.overnight_hunger_drain)
		state.thirst = max(0.0, state.thirst - Balance.survival.overnight_thirst_drain)
		if state.hunger <= 0 or state.thirst <= 0:
			rep.lines.append("You woke up %s. Eat and drink soon." % ("starving" if state.hunger <= 0 else "parched"))
	else:
		state.health = max_health()
	state.weather = state.weather_tomorrow
	state.weather_tomorrow = roll_weather(int(state.day) + 1)
	state.frost_last_night = state.get("frost_night", false)
	state.frost_night = roll_frost(int(state.day))
	if state.frost_night:
		rep.lines.append("Frost is forecast for tonight. Cover young crops with Frost Cloth.")
	roll_raid(int(state.day))
	Raiders.roll_farm_raid(int(state.day))
	Restoration.after_raid_rolls(rep)
	Riverside.after_raid_rolls(rep)
	var new_season := season()
	if new_season != prev_season:
		rep.lines.append("A new season begins: %s!%s" % [new_season.capitalize(), " Happy new year!" if season_index() == 0 else ""])
	# 2. crops (frost, pests and crows are in FarmCare; see crop_care_overnight)
	var grew := 0
	var withered := 0
	var waters: bool = Data.weather_info[state.weather].waters
	var care := crop_care_overnight(rep)
	for id in maps:
		var m: GameMap = maps[id]
		for kk in m.soil.keys():
			var s: Dictionary = m.soil[kk]
			var c = s.get("crop")
			if c != null and not c.get("dead", false):
				var framed := has_obj_at(m, kk, "cold_frame")
				if m.outdoor and new_season != prev_season and not Data.crops[c.id].seasons.has(new_season) and not framed:
					c.dead = true
					withered += 1
				elif care.stunted.has(c):
					pass    # frost-bitten or full of pests: no growth tonight
				elif int(s.w):
					c.g = int(c.g) + 1
					if s.get("fert", "") == "tonic" and rng.randf() < Balance.farming_extra.tonic_bonus_chance:
						c.g = int(c.g) + 1
					if s.get("raised", false) and rng.randf() < Balance.crop_care.raised_bonus_chance:
						c.g = int(c.g) + 1
					grew += 1
			elif c == null and not int(s.w) and not s.get("fixed", false) and not s.get("raised", false) and rng.randf() < Balance.farming.empty_soil_revert_chance:
				m.soil.erase(kk)
				continue
			var keep: bool = s.get("fert", "") == "mulch" and int(s.w) == 1 and rng.randf() < Balance.farming_extra.mulch_keep_chance
			s.w = 1 if ((waters and m.outdoor) or keep) else 0
	var sprinkled := run_sprinklers()
	if sprinkled: rep.lines.append("Your sprinklers watered %d tiles." % sprinkled)
	FarmHand.overnight(rep)      # Dec 21: the trailer repair, the farm hand's chores
	for mid in maps:
		for kk in maps[mid].objects:
			var o: Dictionary = maps[mid].objects[kk]
			if o.type == "rain_collector":
				o.water = min(Balance.farming_extra.rain_collector_cap, int(o.get("water", 0)) + (2 if waters else 1))
			overnight_object(maps[mid], o, rep)
	Woodland.overnight(maps)
	Restoration.overnight(rep)
	Refugees.overnight(rep)
	animals_overnight(rep)
	conditions_overnight(rep)
	if grew: rep.lines.append("Your crops grew overnight (%d plants watered)." % grew)
	if withered: rep.lines.append("%d out-of-season crops withered with the change of season." % withered)
	if waters: rep.lines.append("%s today. Your outdoor crops are already watered." % Data.weather_info[state.weather].name)
	# 3. animals (Phase 2) and 4. residents (Phase 4): not built yet
	# 5. projects: tool upgrades and refining
	for t in state.tools:
		var u = state.tools[t].upgrading
		if u != null and int(state.day) >= int(u.ready_day):
			state.tools[t].tier = int(u.tier)
			state.tools[t].upgrading = null
			if t == "watering_can":
				state.can_water = can_capacity()
			rep.lines.append("Ines finished your %s %s. It is back in your pack." % [Data.tool_tiers[int(u.tier)].name, Data.tool_defs[t].name])
			quest_event("upgrade", {"n": 1})
	if state.flags.get("yard_pending", false):
		Yard.build(rep)
	if state.flags.get("greenhouse_pending", false):
		state.flags.erase("greenhouse_pending")
		state.flags.greenhouse = true
		rep.lines.append("Jo rebuilt your greenhouse overnight. Crops planted inside grow in any season.")
	for reg in state.flags.get("pending_unlocks", []):
		unlock_region(reg, true)
		rep.lines.append({"industrial": "Jo got the east gate running overnight. The Industrial District is open.", "riverlands": "Jo rebuilt the far bridge overnight. The Riverlands are open.",
			"coast": "Jo's crew cleared the coast road overnight. Gull Point is open: the road runs east from the Riverlands, past the marina."}.get(reg, "%s is open." % region_title(reg)))
	state.flags.erase("pending_unlocks")
	if state.flags.has("house_upgrade_to"):
		state.house_level = int(state.flags.house_upgrade_to)
		state.flags.erase("house_upgrade_to")
		rebuild_house()
		if Yard.built():
			var lifted := Yard.apply(maps.homestead)
			if house_level() >= 2: rep.lines.append("Hal had wood and pavers to spare: your work yard is wider now, with new paving, a white fence and %s.%s" % ["a lamp post" if house_level() == 2 else "a bigger shed", " The seeds from crops that were in the way are back in your pack." if lifted > 0 else ""])
		rep.lines.append(["", "Hal cleaned up the farmhouse overnight. It finally feels like a home.", "Hal opened up the farmhouse overnight: a long kitchen, a bedroom nook and a hearth.", "Hal finished the spare room and the cellar overnight. The ladder is in the spare room."][house_level()])
	if state.flags.has("house_repair_to"):
		state.flags.house_condition = int(state.flags.house_repair_to)
		state.flags.erase("house_repair_to")
		rep.lines.append("Hal finished work on the farmhouse overnight. It looks %s now." % Data.CONDITIONS[house_condition()].to_lower())
	if state.forge.orders.any(func(o): return int(o.ready_day) <= int(state.day)):
		rep.lines.append("Your refined bars are ready to collect at Varga Forge.")
	# 6. trade crate
	var shipped := 0
	for it in state.shipping:
		if it == null:
			continue
		var ql := quality_of(it)
		var price: int = int(Data.items[it.id].price * quality_mult(ql))
		var line = null
		for l in rep.sales:
			if l.id == it.id and int(l.get("q", 0)) == ql: line = l
		if line != null:
			line.qty += int(it.qty)
			line.total += price * int(it.qty)
		else:
			rep.sales.append({"id": it.id, "q": ql, "name": (FarmCare.QUALITY[ql] + " " if ql > 0 else "") + Data.items[it.id].name, "qty": int(it.qty), "price": price, "total": price * int(it.qty)})
		state.collections.shipped[it.id] = int(state.collections.shipped.get(it.id, 0)) + int(it.qty)
		state.stats.items_shipped = int(state.stats.items_shipped) + int(it.qty)
		shipped += int(it.qty)
	for l in rep.sales:
		rep.total += l.total
	state.money = int(state.money) + rep.total
	state.stats.earned = int(state.stats.earned) + rep.total
	state.shipping = []
	# 7. daily activities
	spawn_daily_content(false)
	Festivals.setup(maps)
	Relics.daily()
	TallGrass.daily(maps)
	# 8. relationships and events
	Yard.morning(rep)      # Dec 13: Jo's offer of a work yard (spring 8)
	var was_ice: bool = maps.has("homestead") and not maps.homestead.ice.is_empty()
	Climate.freeze(maps)   # Dec 13: ponds freeze when winter comes and thaw in spring
	Winter.setup(maps)
	if not was_ice and maps.has("homestead") and not maps.homestead.ice.is_empty(): rep.lines.append("The pond froze over in the night. The ice looks thick enough to walk on.")
	elif was_ice and maps.has("homestead") and maps.homestead.ice.is_empty(): rep.lines.append("The ice on the pond broke up overnight. Spring's here.")
	if shipped:
		quest_event("ship", {"n": shipped})
	check_quest_unlocks()
	for f in Data.festivals:
		if f.season == new_season and f.day == day_of_season():
			var fd: Dictionary = Festivals.FEST.get(f.name, Festivals.PLAIN)
			rep.lines.append("Today: the %s, on the town square from %s to %s." % [f.name, fmt_time(int(fd.open)), fmt_time(int(fd.close))])
	for n in Data.npcs:
		var b: Dictionary = Data.npcs[n].birthday
		if b.season == new_season and b.day == day_of_season():
			rep.lines.append("It's %s's birthday today." % Data.npcs[n].name)
	Radio.morning(rep)      # the ham radio's bulletin (Dec 2)
	# 9. report, 10. save, 11. begin the next day
	state.last_report = rep
	clock_acc = 0.0
	var wake = state.flags.get("wake_at")
	state.flags.erase("wake_at")
	if wake is Dictionary and maps.has(str(wake.map)) and reason == "sleep":
		change_map(str(wake.map), int(wake.x), int(wake.y), "down", {"silent": true, "no_spawn": true})
	else:
		change_map("house", 2, 4, "down", {"silent": true})
	sync_npcs()
	sync_animals(true)
	if conditions().has("turning"):
		# Dec 2: no bed save while you're turning (so turning sends you back to before the bite)
		if abs_min() >= int(conditions().turning.until):
			turn_now()
			return
		rep.saved = false
		rep.turning = turn_left_text()
		rep.lines.append("Fever dreams all night. You'll turn in about %s unless you find an Antiviral." % turn_left_text().trim_prefix("(").trim_suffix(")").replace("h", " hours"))
	else:
		rep.saved = write_save()
	Sfx.play("sleep")
	Sfx.play_music(season())
	if ui:
		ui.open("report", {"report": rep})
