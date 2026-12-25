extends SceneTree
## godot --headless -s res://horse/tests/legs.gd -- SPEED: one stride of a fore and a hind leg in numbers
func _init() -> void:
	var h := Horse.new(3)
	root.add_child(h)
	h.dress()
	h.set_process(false)
	h.pace = float(OS.get_cmdline_user_args()[0])
	h.walk([Vector3(0, 0, -60)])
	for i in 240:
		h.frame(1.0 / 60.0)
	for i in 60:
		h.frame(1.0 / 60.0)
		if i % 3:
			continue
		var t := ""
		for n in [1, 3]:
			var d: Dictionary = h.bones._legs[n]
			var f: Dictionary = h._feet[n]
			var got: Vector3 = h.bones.place[d.end] + h.bones.turn[d.end] * HorseBones.SOLE
			t += " | leg %d %s p %.2f z %+.3f high %.3f roll %+.2f short %.0f" % [n, "up  " if f.up else "down", fposmod(h._beat - Horse.ORDER[n] + 1.0, 1.0), h.bones.sole[n].origin.z - h.bones.home[n].z, f.high, f.roll, got.distance_to(h.bones.sole[n].origin) * 1000]
		print("HORSE", t)
	quit()
