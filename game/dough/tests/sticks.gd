extends Node
## Rolling small dough by hand, winding it round a stick, baking it over the fire. godot --headless --fixed-fps 60 res://dough/tests/sticks.tscn [-- names]
## The hands get what a mouse or a finger would send.

var main: Main
var k: Kitchen
var f: FlatHands
var b: Bakery
var _fine := 0
var _wrong := 0


func _ready() -> void:
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	main.start()
	await get_tree().create_timer(0.6).timeout
	k = main.kitchen
	f = k.flat
	b = k.get_node("Bakery")
	var only := OS.get_cmdline_user_args()
	for what: String in ["_heats"]:
		if only.is_empty() or what in only:
			print("-- ", what)
			await call(what)
	print("%d checks fine, %d wrong" % [_fine, _wrong])
	get_tree().quit(mini(_wrong, 100))


func _is(what: String, ok: bool, more: Variant = "") -> void:
	if ok:
		_fine += 1
		print("ok     ", what, "  ", more)
	else:
		_wrong += 1
		print("WRONG  ", what, "  ", more)


func _stick() -> BreadStick:
	return k.thing(b.sticks.jar.ids[0]) as BreadStick


## only numbers: how long it takes in different places
func _heats() -> void:
	for far: float in [0.05, 0.2, 0.36, 0.5, 0.62]:
		for turns: float in [2.0, 0.0]:
			var s := BreadStick.new()
			s.setup("bread_stick", 1, Transform3D(), k)
			add_child(s)
			b.sticks.wound(s, 110.0, 0.45)
			var sp := s.span()
			var z := (Vector3(0, 0, -1).rotated(Vector3.UP, 0.95) * cos(0.36) + Vector3.UP * sin(0.36)).normalized()
			var x := Vector3.UP.cross(z).normalized()
			var mid := Clearing.FIRE + Vector3(0, lerpf(0.52, 0.42, inverse_lerp(0.04, 0.62, far)), -far)
			s.shelve(true)
			s.global_transform = Transform3D(Basis(x, z.cross(x), z), mid - z * (sp.x + sp.y) * 0.5)
			var t := 0.0
			var told := {}
			while t < 150.0:
				t += 0.2
				s.spin_to(t * turns)
				s.bake(0.2)
				var sum := s.sum_up()
				for w: Array in [["golden", sum.x > 0.30], ["brown", sum.x > 0.5], ["done", s.done > BreadStick.RAW], ["burns", sum.y > 0.15]]:
					if w[1] and not told.has(w[0]):
						told[w[0]] = roundi(t)
			print("far %.2f turning %.0f: mean heat %.2f hottest %.2f  %s" % [far, turns, s.hot, s.hottest, told])
			s.queue_free()
