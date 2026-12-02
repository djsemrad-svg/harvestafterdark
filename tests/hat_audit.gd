extends SceneTree
## Renders the creator's hat accessories over every hairstyle (and worn head gear), for checking by eye.
## godot --headless --path . --script res://tests/hat_audit.gd -- OUT.png [walk|chop|dig]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "/tmp/hat_audit.png"
	var anim: String = args[1] if args.size() > 1 else "walk"
	var hats := ["04_Snapback", "06_Policeman_Hat", "08_Detective_Hat", "11_Beanie", "18_Chef", "19_Party_Cone", "20_Worker_Helmet", "26_Postman_Hat", "27_Soldier_Helmet", "28_General_Hat"]
	var hairs := []
	for i in range(1, 30): hairs.append("%02d" % i)
	var dirs := ["down", "right", "up", "left"]
	var cw := 18; var ch := 34
	var img := Image.create(cw * hats.size() * dirs.size(), ch * hairs.size(), false, Image.FORMAT_RGBA8)
	img.fill(Color("#c8b898"))
	for hi in hairs.size():
		for ai in hats.size():
			for di in dirs.size():
				var look := {"skin": "#e8b48f", "mi_hair_style": hairs[hi], "hair": "#5a3a22", "mi_acc_style": hats[ai], "mi_acc_color": 1}
				var fr: Image = MiChars.compose(look, dirs[di], 0, anim)
				if fr == null: continue
				fr.convert(Image.FORMAT_RGBA8)
				img.blend_rect(fr, Rect2i(0, 0, fr.get_width(), fr.get_height()), Vector2i((ai * dirs.size() + di) * cw + 1, hi * ch + 1))
	img.save_png(out_path)
	print("saved ", out_path)
	quit()
