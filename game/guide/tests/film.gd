extends "res://tests/menu_play.gd"
## menu_play.gd for somebody who learns to cook: what they do follows the sheet and the arrow
##   step X Z [S]           walks there in so many seconds            hold S         the button stays down so long
##   hold_till KEY S        down until the guide says something new, or KEY, at most S seconds
##   till KEY S             waits for that sheet                      sheet          what one reads now, what the dot is on and what a press would do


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
