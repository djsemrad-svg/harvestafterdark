class_name ZombieDecay
extends RefCounted
## Dec 8 pilot (Daniel: "make the existing zombies more scary ... different stages of decomp, some more fresh, with
## fresher clothes, clothes with holes, missing arms, eyes, blood, puss, gun and stab wounds"). Each infected gets a
## stage of decay and a few wounds when it's made (`roll`, from `Infected.make_look`); `MiChars.compose` fades its
## clothes by stage (`cloth`) and then paints the damage over the finished picture (`finish`), the same way in every
## direction and frame (placement comes from the look's own seed, never from the frame).
##
## Stages (look.rot): 0 fresh (just turned: pallid skin, clothes still their colours, fresh blood), 1 turning (the
## old look), 2 rotting (yellow-green mottled skin, stained and holed clothes, pus, thinning hair), 3 far gone
## (dark olive skin, bone showing, rags, missing parts). Wounds (look.wounds): mouth_blood, shirt_blood, gunshot,
## stab, bite, pus, holes, no_arm_l, no_arm_r, no_eye_l, no_eye_r.

static var enabled := true      # the pilot switch
const STAGES := ["Fresh", "Turning", "Rotting", "Far gone"]
const STAGE_WEIGHT := [0.25, 0.35, 0.27, 0.13]
## how far clothes fade toward grey, and how dark they get, by stage
const FADE := [0.1, 0.35, 0.55, 0.72]
const DARK := [0.96, 0.88, 0.8, 0.7]
## blood by stage: [bright, dark]; fresh blood is red, old blood is brown
const BLOOD := [["#b3322b", "#741b1a"], ["#93302a", "#5f1c19"], ["#6e3022", "#4a221a"], ["#5c3c2a", "#3e2a20"]]
const PUS := ["#eee4b4", "#b9a84c", "#8f9a3c"]      # cream blister, yellow rim, green weep (not the eyes' yellow)
const BONE := ["#ddd5bd", "#a9a088"]
const HOLE := "#24191c"
const TEETH := ["#e2d394", "#b9a45e", "#2b1719"]      # Dec 8 (Daniel): lips rotted away, bare yellowed teeth: tooth, shadowed tooth, gum
const SOCKET := "#150d11"
## chance of each wound by stage
const WOUNDS := {
	"mouth_blood": [0.75, 0.45, 0.25, 0.1], "shirt_blood": [0.65, 0.45, 0.3, 0.15], "gunshot": [0.3, 0.25, 0.2, 0.15],
	"stab": [0.2, 0.2, 0.15, 0.1], "bite": [0.5, 0.35, 0.2, 0.1], "pus": [0.0, 0.15, 0.55, 0.45],
	"holes": [0.1, 0.35, 0.75, 0.95], "teeth": [0.0, 0.15, 0.4, 0.6], "no_arm": [0.0, 0.05, 0.12, 0.25], "no_eye": [0.0, 0.07, 0.15, 0.3]}

## Dec 8 (Daniel's "do them"): how each stage fights. Fresh ones move faster, wind up their lunge sooner and go down
## quicker; far-gone ones are slow and fragile. spd: walking and chasing speed, tele: lunge wind-up time, hp: health.
const STATS := [{"spd": 1.15, "tele": 0.8, "hp": 0.85}, {"spd": 1.0, "tele": 1.0, "hp": 1.0}, {"spd": 0.93, "tele": 1.05, "hp": 1.0}, {"spd": 0.82, "tele": 1.15, "hp": 0.8}]
## voice pitch by stage (fresh more human and higher, far gone low and gurgling), times the type's own pitch
const VOICE := [1.08, 1.0, 0.94, 0.88]
## Dec 8 (Daniel): some leave a trail of blood as they walk, and many of the rotten ones limp (slower, a halting step
## with a dip on the bad leg). Chance by stage, and how much slower a limper is.
const TRAIL := [0.3, 0.22, 0.14, 0.08]
const LIMP := [0.0, 0.1, 0.45, 0.75]
const LIMP_SPEED := 0.82
## chance a heavy blow tears an arm off, by stage
const TEAR := [0.12, 0.2, 0.3, 0.5]
## posture by behaviour: reach (both arms out front), reach1 (one arm out, the other hanging), lean (head pushed forward)
const POSES := {"walker": "reach", "brute": "reach", "screamer": "reach", "spitter": "reach1", "runner": "lean", "stalker": "lean"}
## wounds shown with Gore on Mild (no blood): torn clothes, bare teeth, sores. Off: none, and the old colours.
const MILD := ["holes", "teeth", "pus"]
const WOOD := ["#8a6a40", "#5a4632", "#d8d0c0", "#a83a2e"]      # stuck arrows: shaft, bolt shaft, fletching, red feather

## The Gore setting: "full" (default), "mild" or "off".
static func gore() -> String:
	return str(Game.settings.get("gore", "full"))

## The wounds this look shows at the current Gore setting.
static func shown(look: Dictionary) -> Array:
	var g := gore()
	if g == "off": return []
	var w: Array = look.get("wounds", [])
	if g == "mild": return w.filter(func(k): return MILD.has(k))
	return w

## The stage's speed, lunge and health on a new infected (Infected.spawn).
static func apply_stats(e: Dictionary) -> void:
	var lk: Dictionary = e.get("look", {})
	if not enabled or not lk.has("rot"): return
	var st: Dictionary = STATS[clampi(int(lk.rot), 0, 3)]
	e.spd = float(st.spd) * (LIMP_SPEED if lk.get("limp", false) else 1.0)
	e.tele = float(st.tele)
	e.hp = maxf(1.0, round(float(e.hp) * float(st.hp)))
	e.max_hp = e.hp

## A limper's step: the bad leg takes a short slow step, the good one a quicker one (one cycle per 4 walk frames).
static func limp_step(e: Dictionary) -> float:
	var ph := fmod(float(e.get("walk_t", 0.0)), 0.8) / 0.8
	return 0.55 if ph < 0.5 else 1.3

## How far a limper dips on its bad leg (pixels down), for drawing.
static func limp_dip(e: Dictionary) -> int:
	if not e.get("look", {}).get("limp", false) or not e.get("moving_now", false): return 0
	var ph := fmod(float(e.get("walk_t", 0.0)), 0.8) / 0.8
	return 1 if ph > 0.12 and ph < 0.45 else 0

static func _h(seed: int, salt: int) -> int:
	return absi(hash(seed * 7919 + salt * 104729))

## Picks the stage and wounds for a new infected look, and shifts its skin for the stage (keeping the type's tint).
static func roll(look: Dictionary, rng: RandomNumberGenerator, stage := -1, pose := "") -> void:
	if pose != "": look.pose = pose
	if stage < 0:
		var r := rng.randf()
		stage = 3
		var acc := 0.0
		for i in 4:
			acc += float(STAGE_WEIGHT[i])
			if r < acc:
				stage = i
				break
	look.rot = stage
	look.dseed = rng.randi() % 100000
	var w: Array = []
	for k in WOUNDS:
		if rng.randf() < float(WOUNDS[k][stage]):
			if k == "no_arm" or k == "no_eye": w.append(k + ("_l" if rng.randf() < 0.5 else "_r"))
			else: w.append(k)
	look.wounds = w
	look.trail = rng.randf() < float(TRAIL[stage])
	look.limp = rng.randf() < float(LIMP[stage])
	if not look.has("skin_base"): look.skin_base = str(look.get("skin", "#8fa58a"))
	look.skin = stage_skin(Color(str(look.skin_base)), stage).to_html(false)

## The type's skin moved toward each stage: fresh is pallid grey flesh, rotting yellower and darker, far gone dark olive.
static func stage_skin(c: Color, stage: int) -> Color:
	match stage:
		0: return c.lerp(Color("#b9b6a6"), 0.55)
		2: return c.lerp(Color("#7d9050"), 0.35).darkened(0.06)
		3: return c.lerp(Color("#5e6a4c"), 0.5).darkened(0.1)
	return c

## Clothes, hair and hats: faded and darkened by stage (in place of MiChars._dead).
static func cloth(fr: Image, stage: int) -> Image:
	var f: float = FADE[clampi(stage, 0, 3)]
	var dk: float = DARK[clampi(stage, 0, 3)]
	for y in fr.get_height():
		for x in fr.get_width():
			var c := fr.get_pixel(x, y)
			if c.a == 0 or MiChars._is_outline(c): continue
			var g := c.get_luminance()
			fr.set_pixel(x, y, Color(lerpf(c.r, g, f) * dk, lerpf(c.g, g, f) * (dk + 0.02), lerpf(c.b, g, f) * (dk - 0.04), c.a))
	return fr

## Side on: the last face pixel toward the way it faces on this row (the tip of the face).
static func _face_front(out: Image, y: int, cx: int, front: int) -> int:
	var x := cx
	while _op(out, x + front, y) and not MiChars._is_outline(out.get_pixel(x + front, y)): x += front
	return x

static func _op(im: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height() and im.get_pixel(x, y).a > 0.5

static func _paint(im: Image, x: int, y: int, c: Color, only_opaque := true) -> void:
	if x < 0 or y < 0 or x >= im.get_width() or y >= im.get_height(): return
	if only_opaque and (im.get_pixel(x, y).a < 0.5 or MiChars._is_outline(im.get_pixel(x, y))): return
	im.set_pixel(x, y, c)

## Paints the stage and wounds over a finished infected picture. masks: the frame's own body, eyes, outfit and hair
## layers (after recolouring), used to find the face, chest, arms and skin.
static func finish(out: Image, look: Dictionary, dir: String, masks: Dictionary) -> Image:
	var stage: int = clampi(int(look.get("rot", 1)), 0, 3)
	var seed: int = int(look.get("dseed", 0))
	var wounds: Array = shown(look)
	var gore_on: bool = gore() != "off" and look.has("rot")
	var body: Image = masks.get("body")
	var eyes: Image = masks.get("eyes")
	var outfit: Image = masks.get("outfit")
	var hair: Image = masks.get("hair")
	var W := out.get_width()
	var H := out.get_height()
	var blood := Color(str(BLOOD[stage][0]))
	var blood_dk := Color(str(BLOOD[stage][1]))
	var side := dir == "left" or dir == "right"
	# --- where things are in this frame
	var eye_px: Array = []
	if eyes != null:
		for y in H:
			for x in W:
				if eyes.get_pixel(x, y).a > 0.5 and out.get_pixel(x, y) == eyes.get_pixel(x, y): eye_px.append(Vector2i(x, y))
	var collar := -1      # first row of the outfit below the head
	if outfit != null:
		for y in range(14, H):
			var n := 0
			for x in W:
				if outfit.get_pixel(x, y).a > 0.5: n += 1
			if n >= 6:
				collar = y
				break
	if collar < 0: collar = 22
	var chest := collar + 2
	var ox: Array = []
	for x in W:
		if outfit != null and outfit.get_pixel(x, chest).a > 0.5 and not MiChars._is_outline(outfit.get_pixel(x, chest)): ox.append(x)
	var cx := 8
	if not ox.is_empty():
		cx = int(round((float(ox.min()) + float(ox.max())) / 2.0))
	var front := 1 if dir == "right" else (-1 if dir == "left" else 0)
	var fx := cx
	if side and not ox.is_empty(): fx = int(ox.max()) - 1 if dir == "right" else int(ox.min()) + 1
	var skin_vis := func(x: int, y: int) -> bool:
		return body != null and _op(body, x, y) and out.get_pixel(x, y) == body.get_pixel(x, y) and not MiChars._is_outline(body.get_pixel(x, y))
	# --- skin: rot mottling and bone (stage 2-3), sunken eyes (all)
	if gore_on and stage >= 2 and body != null:
		var ax := cx
		var ay := collar
		for y in H:
			for x in W:
				if not skin_vis.call(x, y): continue
				var rx := (x - ax) + 20
				var ry := (y - ay) + 40
				var hv := _h(seed, (rx / 2) * 37 + (ry / 2) * 101) % (7 if stage == 2 else 5)
				if hv == 0: out.set_pixel(x, y, out.get_pixel(x, y).darkened(0.16))
				elif hv == 1 and stage == 3 and _h(seed, rx * 3 + ry) % 3 == 0: out.set_pixel(x, y, out.get_pixel(x, y).lerp(Color(BONE[1]), 0.5))
	for e in eye_px if gore_on else []:
		if skin_vis.call(e.x, e.y + 1): out.set_pixel(e.x, e.y + 1, out.get_pixel(e.x, e.y + 1).darkened(0.35))
		if skin_vis.call(e.x, e.y - 1): out.set_pixel(e.x, e.y - 1, out.get_pixel(e.x, e.y - 1).darkened(0.2))
	# --- thinning hair (stage 2-3): bits of hair gone, scalp shows from the body layer underneath
	if gore_on and stage >= 2 and hair != null and body != null:
		var hr := hair.get_used_rect()
		if hr.size.x > 4:
			for i in (1 if stage == 2 else 2):
				var px := hr.position.x + 2 + _h(seed, 201 + i) % maxi(1, hr.size.x - 4)
				var py := hr.position.y + 2 + _h(seed, 211 + i) % maxi(1, mini(5, hr.size.y - 3))
				if dir == "left": px = hr.end.x - 1 - (px - hr.position.x)
				for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(px, py) + d
					if _op(hair, q.x, q.y) and out.get_pixel(q.x, q.y) == hair.get_pixel(q.x, q.y) and not MiChars._is_outline(hair.get_pixel(q.x, q.y)) and _op(body, q.x, q.y):
						out.set_pixel(q.x, q.y, body.get_pixel(q.x, q.y).darkened(0.1 if d != Vector2i(0, 0) else 0.2))
	# --- a missing eye: the socket is empty, a dark tear runs down
	for k in ["no_eye_l", "no_eye_r"]:
		if not wounds.has(k) or eye_px.is_empty(): continue
		var xs: Array = eye_px.map(func(v): return v.x)
		var mid := (float(xs.min()) + float(xs.max())) / 2.0
		# the character's right eye is on the viewer's left from the front; side on, only the near eye shows
		var want_left_px: bool = (k == "no_eye_r")
		if side:
			var near_r: bool = dir == "right"
			if (k == "no_eye_r") != near_r: continue
		for e in eye_px:
			if side or (want_left_px and e.x <= mid) or (not want_left_px and e.x > mid):
				out.set_pixel(e.x, e.y, Color(SOCKET))
				if _op(out, e.x, e.y + 2): _paint(out, e.x, e.y + 2, blood_dk)
	# --- a missing arm: gone from the shoulder (front and back), the hand and forearm gone side on
	for k in ["no_arm_l", "no_arm_r"]:
		if not wounds.has(k): continue
		var right_arm: bool = k == "no_arm_r"
		if dir == "down" or dir == "up":
			# from the front the character's right arm is on the viewer's left; from behind, on the right
			var on_left: bool = right_arm if dir == "down" else not right_arm
			var x0 := 0 if on_left else 12
			var x1 := 3 if on_left else W - 1
			for y in range(collar + 1, mini(collar + 6, H)):
				for x in range(x0, x1 + 1):
					out.set_pixel(x, y, Color(0, 0, 0, 0))
				var edge := 4 if on_left else 11
				var ox2 := 3 if on_left else 12
				if _op(out, edge, y): out.set_pixel(ox2, y, Color(MiChars.OUTLINE[1]))
			# the stump at the shoulder: torn sleeve, blood, a glint of bone
			var sx := 3 if on_left else 12
			out.set_pixel(sx, collar + 1, blood)
			out.set_pixel(sx, collar + 2, Color(BONE[0]) if stage >= 2 else blood_dk)
			out.set_pixel(sx, collar + 3, Color(MiChars.OUTLINE[1]))
		elif (dir == "right") == right_arm:
			# side on, the near arm: its hand and forearm are gone, the sleeve ends in a bloody stump
			var top := 99
			for y in range(collar + 1, mini(collar + 7, H)):
				for x in W:
					if skin_vis.call(x, y):
						var nb := Color(0, 0, 0, 0)
						for d in [Vector2i(-front, 0), Vector2i(front, 0), Vector2i(0, -1)]:
							var q: Vector2i = Vector2i(x, y) + d
							if outfit != null and _op(outfit, q.x, q.y) and not MiChars._is_outline(out.get_pixel(q.x, q.y)): nb = out.get_pixel(q.x, q.y).darkened(0.25)
						out.set_pixel(x, y, nb if nb.a > 0 else Color(0, 0, 0, 0))
						top = mini(top, y)
			if top < 99:
				for x in W:
					if outfit != null and _op(outfit, x, top - 1) and _op(out, x, top - 1) and not MiChars._is_outline(out.get_pixel(x, top - 1)) and absi(x - fx) <= 4:
						out.set_pixel(x, top - 1, blood)
						break
	# --- holes in the clothes: skin (or bone, far gone) shows through, edges frayed dark
	if wounds.has("holes") and outfit != null:
		var n_holes := 1 + _h(seed, 3) % (2 if stage < 3 else 3)
		for i in n_holes:
			var hy := collar + 1 + (_h(seed, 11 + i) % 3 if i == 0 else 3 + _h(seed, 11 + i) % 3)
			var hx := cx - 3 + _h(seed, 21 + i) % 7
			if side: hx = fx - front * (_h(seed, 21 + i) % 4)
			var size := 2 + (1 if stage >= 2 and i == 0 else 0)
			for dy in size:
				for dx in size:
					var x := hx + dx
					var y := hy + dy
					if not (_op(outfit, x, y) and out.get_pixel(x, y) == outfit.get_pixel(x, y)) or MiChars._is_outline(out.get_pixel(x, y)): continue
					var under := Color(HOLE)
					if body != null and _op(body, x, y) and not MiChars._is_outline(body.get_pixel(x, y)): under = body.get_pixel(x, y).darkened(0.1)
					if stage == 3 and i == 0: under = Color(BONE[0]) if (y - hy) % 2 == 0 else Color(HOLE)   # ribs
					out.set_pixel(x, y, under)
			for dy in range(-1, size + 1):
				for dx in range(-1, size + 1):
					var x := hx + dx
					var y := hy + dy
					if (dx < 0 or dy < 0 or dx >= size or dy >= size) and _op(outfit, x, y) and out.get_pixel(x, y) == outfit.get_pixel(x, y) and _h(seed, x + y * 17) % 2 == 0:
						_paint(out, x, y, out.get_pixel(x, y).darkened(0.3))
	# --- no lips left: a grin of bare yellow teeth in dark gums, the jaw hanging open over the chin line (front and
	# side; nothing from behind). The mouth row is the one just under the eyes.
	if wounds.has("teeth") and not eye_px.is_empty() and dir != "up":
		var ty: int = eye_px.map(func(v): return v.y).max() + 1
		var tx := _face_front(out, ty, cx, front) if side else cx
		var upper: Array = [[-2, 2], [-1, 0], [0, 1], [1, 0], [2, 2]] if not side else [[0, 0], [-front, 1], [-front * 2, 2]]
		var lower: Array = [[-1, 1], [0, 2], [1, 1]] if not side else [[0, 1], [-front, 2]]
		for t in upper:
			var x: int = tx + int(t[0])
			if _op(out, x, ty) and not eye_px.has(Vector2i(x, ty)): out.set_pixel(x, ty, Color(TEETH[int(t[1])]))
		for t in lower:
			var x: int = tx + int(t[0])
			if _op(out, x, ty + 1): out.set_pixel(x, ty + 1, Color(TEETH[int(t[1])]))
	# --- blood round the mouth and down the chin (it fed recently)
	if wounds.has("mouth_blood") and not eye_px.is_empty() and dir != "up":
		var ey: int = eye_px.map(func(v): return v.y).max()
		var mx: int = _face_front(out, ey + 1, cx, front) - front if side else cx
		var teeth: bool = wounds.has("teeth")
		for p in [Vector2i(mx - 1, ey + 1), Vector2i(mx, ey + 1), Vector2i(mx + 1, ey + 1)]:
			if teeth and absi(p.x - mx) <= 1 and not side: continue      # the teeth stay bare; blood at the corners only
			if _op(out, p.x, p.y) and not MiChars._is_outline(out.get_pixel(p.x, p.y)) and not eye_px.has(p):
				out.set_pixel(p.x, p.y, blood)
		for p in [Vector2i(mx, collar), Vector2i(mx - 1, collar), Vector2i(mx + 1, collar), Vector2i(mx, collar + 1), Vector2i(mx, collar + 2), Vector2i(mx - 1, collar + 1)]:
			_paint(out, p.x, p.y, blood if (p.x + p.y) % 2 == 0 else blood_dk)
	# --- blood soaked into the shirt front
	if wounds.has("shirt_blood") and outfit != null:
		var bx0 := (fx - front if side else cx + (_h(seed, 51) % 5) - 2)
		if dir == "up": bx0 = W - 1 - bx0      # it soaked through: a stain on the back too
		var by0 := collar + 1 + _h(seed, 61) % 2
		var patch := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, -1), Vector2i(-1, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(1, 3), Vector2i(0, 4)]
		if dir == "up": patch = patch.slice(0, 7)
		for i in patch.size():
			var q: Vector2i = Vector2i(bx0, by0) + patch[i]
			if _op(outfit, q.x, q.y) and out.get_pixel(q.x, q.y) == outfit.get_pixel(q.x, q.y):
				_paint(out, q.x, q.y, blood if i < 3 or i == 5 else blood_dk)
	# --- a gunshot that didn't put it down: a dark hole, blood round it and a run below; bigger exit wound behind
	for gk in ["gunshot", "gunshot2"]:
		if not wounds.has(gk): continue
		var gs := 0 if gk == "gunshot" else 40
		var gx := cx + (_h(seed, 71 + gs) % 5) - 2
		if side: gx = fx
		if dir == "up": gx = W - 1 - gx
		var gy := chest + (_h(seed, 73 + gs) % 2) + (2 if gs > 0 else 0)
		if _op(out, gx, gy):
			out.set_pixel(gx, gy, Color(HOLE))
			if dir == "up": _paint(out, gx + 1, gy, Color(HOLE))
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				_paint(out, gx + d.x + (1 if dir == "up" and d.x > 0 else 0), gy + d.y, blood)
			_paint(out, gx, gy + 1, blood)
			_paint(out, gx, gy + 2, blood_dk)
			if dir == "up": _paint(out, gx + 1, gy + 1, blood_dk)
	# --- a stab wound: a short slash across the belly
	if wounds.has("stab") and dir != "up":
		var sx := cx - 2 + _h(seed, 81) % 3
		if side: sx = fx - front
		var sy := collar + 3 + _h(seed, 83) % 2
		for i in 4:
			var x := sx + i * (front if side else 1)
			var y := sy + (i / 2 if not side else 0) - (1 if side and i == 3 else 0)
			if _op(out, x, y) and not MiChars._is_outline(out.get_pixel(x, y)):
				out.set_pixel(x, y, Color(HOLE) if i == 1 or i == 2 else blood_dk)
				_paint(out, x, y + 1, blood)
				if i == 1: _paint(out, x, y + 2, blood_dk)
	# --- a bite on the neck or shoulder
	if wounds.has("bite"):
		var bx := (cx + 3 if _h(seed, 91) % 2 == 0 else cx - 3)
		if side: bx = fx - front * 2
		if dir == "up": bx = W - 1 - bx
		for p in [Vector2i(bx, collar - 1), Vector2i(bx + 1, collar - 1), Vector2i(bx, collar), Vector2i(bx + 1, collar), Vector2i(bx - 1, collar), Vector2i(bx, collar + 1)]:
			if _op(out, p.x, p.y) and not MiChars._is_outline(out.get_pixel(p.x, p.y)):
				out.set_pixel(p.x, p.y, Color(HOLE) if p == Vector2i(bx, collar) else (blood if p.y < collar + 1 else blood_dk))
	# --- pus: weeping yellow sores on the skin
	if wounds.has("pus") and body != null:
		var spots: Array = []
		for y in H:
			for x in W:
				if skin_vis.call(x, y) and (eye_px.is_empty() or not eye_px.has(Vector2i(x, y))) and _h(seed, x * 5 + y * 3 + 1) % 7 == 0:
					spots.append(Vector2i(x, y))
		var take := mini(spots.size(), 1 + stage)
		for i in take:
			var p: Vector2i = spots[_h(seed, 101 + i) % spots.size()]
			out.set_pixel(p.x, p.y, Color(PUS[0]))
			if skin_vis.call(p.x + 1, p.y): out.set_pixel(p.x + 1, p.y, Color(PUS[1]))
			if i == 0: _paint(out, p.x, p.y + 1, Color(PUS[2]))
	# --- posture: head sunk into the shoulders and pushed forward, arms reaching out in front
	var pose: String = str(look.get("pose", ""))
	if pose != "" and collar > 6 and not look.get("lying", false):
		var head := out.get_region(Rect2i(0, 0, W, collar))
		for y in collar:
			for x in W: out.set_pixel(x, y, Color(0, 0, 0, 0))
		out.blend_rect(head, Rect2i(0, 0, W, collar), Vector2i(front if side else 0, 1))
		if pose == "reach" or pose == "reach1":
			out = _reach(out, look, dir, masks, collar, cx, chest, front, wounds, pose == "reach1")
	# --- arrows and bolts still stuck in it (Gore.stick, from a hit that didn't put it down); drawn last, over the arms
	var ow := (out.get_width() - W) / 2
	var stuck: Array = look.get("stuck", []) if gore() != "off" else []
	for i in stuck.size():
		var bolt: bool = str(stuck[i]) == "bolt"
		var ex := cx + ow + (_h(seed, 301 + i) % 5) - 2
		var ey := chest + (_h(seed, 311 + i) % 3)
		var shaft := Color(WOOD[1] if bolt else WOOD[0])
		if dir == "down":
			_paint(out, ex, ey, Color(HOLE))
			for k in (2 if bolt else 3):
				_paint(out, ex - 1 - k, ey - 1 - k, shaft, false)
			_paint(out, ex - (3 if bolt else 4), ey - (3 if bolt else 4), Color(WOOD[2] if bolt else WOOD[3]), false)
			if not bolt: _paint(out, ex - 4, ey - 3, Color(WOOD[2]), false)
		elif side:
			var sx := _face_front(out, ey, cx + ow, front)
			for k in (2 if bolt else 3):
				_paint(out, sx + front * (1 + k), ey - (1 if k == 2 else 0), shaft, false)
			_paint(out, sx + front * (3 if bolt else 4), ey - 1, Color(WOOD[2] if bolt else WOOD[3]), false)
		elif dir == "up" and not bolt:
			_paint(out, out.get_width() - 1 - ex, ey, Color("#9a9aa2"))      # the arrowhead poking out of its back
	return out

## Arms out in front, the way the infected come at you. Side on, the near arm is held out level at the shoulder
## (its hand and forearm hanging at the side are taken away); from the front the arms come toward you, so the arms
## at the sides go and two hands show in front of the chest; from behind only the upper arms show.
## One-armed reach (reach1): only the right arm; a missing arm never reaches.
static func _reach(out: Image, look: Dictionary, dir: String, masks: Dictionary, collar: int, cx: int, chest: int, front: int, wounds: Array, one: bool) -> Image:
	var W := out.get_width()
	var H := out.get_height()
	var body: Image = masks.get("body")
	var outfit: Image = masks.get("outfit")
	var ol := Color(MiChars.OUTLINE[1])
	var sleeve := Color("#4a4a5a")
	if outfit != null and _op(outfit, cx, chest) and not MiChars._is_outline(outfit.get_pixel(cx, chest)): sleeve = outfit.get_pixel(cx, chest)
	var skin := Color(str(look.get("skin", "#8fa58a")))
	if body != null:
		for y in range(6, collar):
			if _op(body, cx, y) and not MiChars._is_outline(body.get_pixel(cx, y)):
				skin = body.get_pixel(cx, y)
				break
	var has_r: bool = not wounds.has("no_arm_r")
	var has_l: bool = not wounds.has("no_arm_l") and not one
	var r := collar + 1
	if dir == "left" or dir == "right":
		var near_right: bool = dir == "right"
		if not (has_r if near_right else has_l): return out
		# take away the hand hanging at its side, filling the gap with the shirt behind it
		if body != null:
			var gone: Array = []
			for y in range(collar + 1, mini(collar + 7, H)):
				for x in W:
					if _op(body, x, y) and out.get_pixel(x, y) == body.get_pixel(x, y) and not MiChars._is_outline(body.get_pixel(x, y)) and y > collar:
						gone.append(Vector2i(x, y))
			for p in gone:
				var fill := Color(0, 0, 0, 0)
				for dx in [-front, front, -2 * front, 2 * front]:
					var q: Vector2i = Vector2i(p.x + dx, p.y)
					if _op(out, q.x, q.y) and not gone.has(q) and not MiChars._is_outline(out.get_pixel(q.x, q.y)):
						fill = out.get_pixel(q.x, q.y)
						break
				out.set_pixel(p.x, p.y, fill)
		# a wider picture, so the arm can reach well out in front (drawn centred, so nothing else moves)
		var wide := Image.create(W + 4, H, false, Image.FORMAT_RGBA8)
		wide.blend_rect(out, Rect2i(0, 0, W, H), Vector2i(2, 0))
		var W2 := W + 4
		var xs := _face_front(wide, r, cx + 2, front) + front
		var hand := skin.lightened(0.08)
		for i in 6:
			var x := xs + i * front
			if x < 0 or x >= W2: break
			var c := sleeve if i < 3 else hand
			wide.set_pixel(x, r, c)
			if i < 5: wide.set_pixel(x, r + 1, c.darkened(0.15) if i < 3 else hand.darkened(0.1))
			_paint(wide, x, r - 1, ol, false) if not _op(wide, x, r - 1) or i > 0 else null
			if i < 5: _paint(wide, x, r + 2, ol, false) if not _op(wide, x, r + 2) or i > 0 else null
		var xe := xs + 6 * front
		if xe >= 0 and xe < W2: wide.set_pixel(xe, r, ol)
		var xe2 := xs + 5 * front
		if xe2 >= 0 and xe2 < W2: wide.set_pixel(xe2, r + 1, ol)
		return wide
	# front and back: the character's right arm is on the viewer's left from the front, on the right from behind
	var sides := []
	if has_r: sides.append(dir == "down")
	if has_l: sides.append(dir != "down")
	for on_left in sides:
		var x0 := 0 if on_left else 13
		var x1 := 2 if on_left else W - 1
		var from := collar + (1 if dir == "down" else 3)
		for y in range(from, mini(collar + 6, H)):
			for x in range(x0, x1 + 1):
				out.set_pixel(x, y, Color(0, 0, 0, 0))
			var edge := 3 if on_left else 12
			if _op(out, edge, y): out.set_pixel(edge, y, ol)
		if dir == "down":
			# arms held straight out at you: no arms at the sides, the hands together in front of the chest
			var hx := 3 if on_left else 11
			for k in 2:
				out.set_pixel(hx + k, r, skin.lightened(0.1))
				out.set_pixel(hx + k, r + 1, skin.darkened(0.06))
				out.set_pixel(hx + k, r + 2, ol)
			out.set_pixel(hx + 2 if on_left else hx - 1, r + 1, skin.darkened(0.25))      # a finger curled in
	return out
