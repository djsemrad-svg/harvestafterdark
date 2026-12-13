class_name Outpost
## Forward Observation Post 12 (Dec 13, Daniel: "the remains of a US army outpost with weapons, military personnel turned
## zombie, high difficulty once you open the gate ... a sweet cache of military-level loot, like weapons, body armor").
## A fenced compound on the north half of the Highlands' lodge plateau (tier E): chain fence all round, a metal gate
## on the south side (500 hp, opens with E), army tents, sealed lockers and supply crates inside, and the armory
## (hl_armory, an enterable building) with the best loot in the north. Everyone in it is asleep behind the fence. The
## first time the gate opens, the whole garrison wakes up and comes for you: soldiers, riot infected, brutes, a
## spitter brute and stalkers, all tougher than their usual selves (HP_MULT).

const BOX := Rect2i(71, 6, 22, 11)      # the fence line: x 71..92, y 6..16
const GATE_X := 80                      # the gate is 2 tiles wide, in the south fence
const HP_MULT := 1.5
## [type, x, y]: who is waiting inside (all asleep until the gate opens)
const GARRISON := [
	["soldier", 74, 9], ["soldier", 77, 11], ["soldier", 84, 9], ["soldier", 88, 11], ["soldier", 74, 13], ["soldier", 90, 14],
	["soldier", 79, 14], ["soldier", 86, 14], ["riot", 76, 8], ["riot", 87, 8], ["riot", 90, 10], ["brute", 81, 8],
	["brute", 73, 11], ["spitter_brute", 89, 13], ["stalker", 78, 12], ["stalker", 85, 12],
]

static func build(m: GameMap) -> void:
	var x0 := BOX.position.x; var y0 := BOX.position.y; var x1 := x0 + BOX.size.x - 1; var y1 := y0 + BOX.size.y - 1
	for x in range(x0, x1 + 1):
		m.add_obj(x, y0, "chain_fence")
		if x != GATE_X and x != GATE_X + 1: m.add_obj(x, y1, "chain_fence")
	for y in range(y0 + 1, y1):
		m.add_obj(x0, y, "chain_fence"); m.add_obj(x1, y, "chain_fence")
	for gx in [GATE_X, GATE_X + 1]: m.add_obj(gx, y1, "metal_gate", {"outpost": true})
	# outside the gate: a sign, a barrier, sandbags and the first sentries' leftovers
	m.add_obj(GATE_X - 2, y1 + 2, "sign", {"text": "U.S. ARMY. FORWARD OBSERVATION POST 12. NO ENTRY. Under the stencil, in a steady hand: \"We held. Then we didn't. Do not open this gate.\""})
	for c in [[GATE_X - 4, y1 + 1], [GATE_X - 3, y1 + 1], [GATE_X + 5, y1 + 1], [GATE_X + 6, y1 + 1]]: m.add_obj(c[0], c[1], "sandbags")
	m.add_obj(GATE_X + 3, y1 + 2, "jersey_barrier"); m.add_obj(GATE_X - 5, y1 + 3, "barricade")
	# inside: three army tents, sealed lockers and supply crates, floodlights, sandbag lines, a radio mast of poles
	Districts._place(m, 73, 7, "field_tent"); Districts._place(m, 86, 7, "field_tent"); Districts._place(m, 75, 11, "field_tent")
	Districts._place(m, 90, 8, "loot_vault"); Districts._place(m, 72, 14, "loot_vault")
	for c in [[89, 12, 0.8], [72, 9, 0.75], [91, 15, 0.8], [76, 15, 0.7], [84, 15, 0.75]]:
		m.add_obj(c[0], c[1], "supply_crate", {"loot": ["military", "gun_store", "police"], "quality": c[2], "inside": true})
	for c in [[73, 7], [91, 7], [73, 15], [91, 15]]: m.add_obj(c[0], c[1], "lamp_post"); m.lights.append({"x": c[0], "y": c[1], "r": 70})
	for x in [77, 78, 79, 83, 84, 85]: m.add_obj(x, 15, "sandbags")
	m.add_obj(76, 12, "jersey_barrier"); m.add_obj(88, 12, "jersey_barrier")
	for c in [[78, 7], [81, 7]]: m.add_obj(c[0], c[1], "power_pole")
	m.add_obj(80, 10, "campfire_ring"); m.lights.append({"x": 80, "y": 10, "r": 56, "fire": true})

## Put the garrison in (called when the map is entered; asleep, tougher than usual).
static func spawn(w, m: GameMap) -> void:
	if m.id != "highlands": return
	for g in GARRISON:
		var t: Vector2i = w.free_tile_near(m, int(g[1]), int(g[2]))
		if t.x < 0: continue
		var en: Dictionary = w.spawn_enemy(str(g[0]), t.x, t.y, {"asleep": true, "hp_mult": HP_MULT})
		if not en.is_empty(): en["garrison"] = true

## The gate has been opened: everything inside wakes and comes.
static func wake(w) -> void:
	var n := 0
	for e in Game.enemies:
		if e.get("garrison", false) and str(e.get("state", "")) == "asleep":
			e.state = "chase"; n += 1
	if n > 0:
		Game.toast("The gate swings open. Something inside stands up. Then everything does.", "metal_gate", "warn")
		w.cb.alert(Game.player.pos, 260.0, false)
