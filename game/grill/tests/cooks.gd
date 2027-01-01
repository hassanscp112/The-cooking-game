extends Node3D
## Food on the grate of the grill: how long it takes, what it looks like.
##   godot --headless --fixed-fps 60 res://grill/tests/cooks.tscn -- - beef_steak,lamb_ribs 0,20,40,60
##   xvfb-run ... res://grill/tests/cooks.tscn -- DIR KIND,KIND SECONDS,SECONDS [turn] [at X Z] [cut MM] [eye X Y Z TX TY TZ FOV]
## turn: at each of these moments every piece is turned over. cut: a slice so thick of it. eye: seen from the middle of the grate

var main := Main.new()
var k: Kitchen


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	k = main.kitchen
	main.start()
	await get_tree().create_timer(1.0).timeout
	k.get_node("Guests").coming = false
	var a := OS.get_cmdline_user_args()
	var on := OnStation.new(k)
	var fry := on.fry
	var g := k.get_node("Grill") as Grill
	var pan := g.grate
	var i := fry.irons[pan.id] as Grate
	var x := a.find("at")
	var z := a.find("cut")
	var e := a.find("eye")
	var cam: Camera3D
	if a[0] != "-":
		k.get_node("Day").set_to(float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 15.0, Day.number)
		cam = main.title_cam
		main.set_process(false)
		cam.make_current()
		main.view.use_camera(cam)
	for n in 400:                                            # it has burned for a while already
		i.warm(0.95, 0.1)
	var kinds := a[1].split(",")
	var some: Array[Item] = []
	for j in kinds.size():
		var one: Array[Item] = on.pieces(kinds[j], "whole")
		if z > 0 and one[0] is Food:
			var c := InPan.cut(k, one[0] as Food, float(a[z + 1]) * 0.001)
			one.assign([c[c.size() / 2]])
		var r := 0.0 if kinds.size() == 1 else 0.14
		var p := Vector3(r * cos(j * TAU / kinds.size()), 0.05, r * sin(j * TAU / kinds.size()))
		if x > 0:
			p += Vector3(float(a[x + 1]), 0, float(a[x + 2]))
		# laid down flat, as a hand does
		var o: Item = one[0]
		if o is Food:
			var box := (o as Food).box()
			var thin: int = (box[0] as Vector3).min_axis_index()
			var up := o.global_basis * (box[1] as Basis)[thin]
			o.global_basis = Basis(Quaternion(up.normalized(), Vector3.UP)) * o.global_basis
		on._drop(o, pan.global_transform * p)
		some.append(o)
	await on.wait(1.5)
	print("FIRE %.2f HEAT %.2f  lies: %s" % [i.fire, i.heat, i.t.bits.map(func(b: Tumble.Bit) -> String: return "%s half %s" % [k.thing(b.id).kind, b.half])])
	for o in some:
		if o.inside != pan:
			print("NOT ON IT ", o.kind, " ", o.global_position - pan.global_position, " wide ", o.wide())
	var was := 0.0
	for t in a[2].split(","):
		for n in int(float(t) - was):
			await on.second("grill", some)
		if a.has("turn") and float(t) > 0.0:
			for b in i.t.bits.duplicate():
				i.t.turn_over(b, Vector3(1, 0, 0.1))
			await on.wait(1.2)
		was = float(t)
		for o: Variant in some:
			if not is_instance_valid(o) or k.thing(o.id) == null:
				print("%4s gone" % t)
				continue
			var s: Skillet.Sear = fry.sears.get(o.id)
			var m := on.all.of(o)
			print("%4s s  %-14s done %.2f brown %.2f black %.2f how %s sides %s lick %.2f ran %.1f gave %.1f marks %s" % [t, o.kind, m.done, m.brown, m.black, m.how, Array(s.brown).map(func(q: float) -> float: return snappedf(q, 0.01)) if s else [], i.licks.get(o.id, 0.0), s.ran if s else 0.0, s.gave if s else 0.0,
				i.marks.get(o.id, []).map(func(q: Array) -> float: return snappedf(q[3], 0.01))])
			if OS.has_environment("SIDES") and o is Limb:
				print("   s  sides ", (o as Limb)._sides, " seared ", (o as Limb).seared, " damp ", (o as Limb)._damp)
		if cam:
			var from := Vector3(0.0, 0.42, -0.42)
			var to := Vector3.ZERO
			if e > 0:
				from = Vector3(float(a[e + 1]), float(a[e + 2]), float(a[e + 3]))
				to = Vector3(float(a[e + 4]), float(a[e + 5]), float(a[e + 6]))
				cam.fov = float(a[e + 7])
			else:
				cam.fov = 46
			cam.look_at_from_position(g.global_transform * (Grill.SITS + from), g.global_transform * (Grill.SITS + to))
			RenderingServer.render_loop_enabled = true
			for n in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [a[0], "_".join(kinds), int(float(t))])
			RenderingServer.render_loop_enabled = false
	get_tree().quit()
