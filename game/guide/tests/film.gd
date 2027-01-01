extends "res://tests/menu_play.gd"
## menu_play.gd for somebody who learns to cook: what they do follows the sheet and the arrow
##   step X Z [S]           walks there in so many seconds            hold S         the button stays down so long
##   hold_till KEY S        down until the guide says something new, or KEY, at most S seconds
##   till KEY S             waits for that sheet                      sheet          what one reads now, what the dot is on and what a press would do
##   cut_in KIND WIDTH      one of these, cut, is in the cooks' pot
##   toast WORDS            a line at the top of the picture, as when friends can't join
##   water_in ML            so much water is in the cooks' pot
##   clip, endclip          with --write-movie: from here to there every picture is drawn, and it says which ones these are


var _first := Engine.get_process_frames()


func _guide() -> Guide:
	return Guide.at(main.kitchen)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var f := main.kitchen.flat
	match w[0]:
		"step":
			var me := main.kitchen.my_cook()
			var a := me.place
			var b := Vector2(float(w[1]), float(w[2]))
			var s := float(w[3]) if w.size() > 3 else a.distance_to(b) / 3.0
			var t := 0.0
			while t < s:
				await get_tree().process_frame
				t += get_process_delta_time()
				me.place = a.lerp(b, smoothstep(0.0, 1.0, minf(t / s, 1.0)))
		"toast":
			main.hud.toast(" ".join(w.slice(1)))
		"water_in":
			(main.kitchen.get_node("Liquids") as Liquids).brews[_guide().pot_now().id] = Brew.new({water = float(w[1])}, 15.0)
		"cut_in":
			var k := main.kitchen
			var pot := _guide().pot_now()
			var n := 0
			for o: Item in InPan.cut(k, k.of(w[1]).filter(func(i: Item) -> bool: return i is Food and i.cuts == 0 and i.shelved)[0], float(w[2]), 1 if w[1] == "onion" else 0):
				o.shelve(false)
				o.set_boss(k.me())
				o.global_position = pot.global_position + Vector3(0.05 * cos(n * 2.4), 0.10 + 0.015 * n, 0.05 * sin(n * 2.4))
				o.reset_physics_interpolation()
				o.fly(Vector3.ZERO, Vector3.ZERO)
				n += 1
		"clip":
			RenderingServer.render_loop_enabled = true
			print("CLIP from ", Engine.get_process_frames() - _first)
		"endclip":
			print("CLIP to ", Engine.get_process_frames() - _first)
			RenderingServer.render_loop_enabled = false
		"hold":
			f.grip = true
			await get_tree().create_timer(float(w[1])).timeout
			f.grip = false
			await get_tree().process_frame
		"hold_till", "till":
			f.grip = w[0] == "hold_till"
			var was: String = _guide().sheet.get("key", "")
			var t := 0.0
			while t < float(w[2]) and _guide().sheet.get("key", "") != w[1] and (w[1] != "-" or _guide().sheet.get("key", "") == was):
				await get_tree().process_frame
				t += get_process_delta_time()
			if w[0] == "hold_till":
				f.grip = false
			print("%s after %.1f s" % [_guide().sheet.get("key", ""), t])
		"sheet":
			var of: Variant = _guide().sheet.get("of")
			print("SHEET %s %.2f of %s at %s | over %s job %s holds %s" % [_guide().sheet.get("key", "-"), _guide().sheet.get("part", 0.0), of.name if is_instance_valid(of) else "-", _guide().sheet.get("at", ""), f.over.name if is_instance_valid(f.over) else "-", f.job, f.hand().held])
		_:
			await super(c)
