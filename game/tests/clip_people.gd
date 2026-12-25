extends "res://tests/hands_sheet.gd"
## Walks straight at every traveler, at our horse's head and past them, with this and that in the hand: your head, your hand and the thing must stay out of them.
##   godot --headless --fixed-fps 60 res://tests/clip_people.tscn -- check [axe ladle ...]
## Ends with an error when something is inside one of them

const HEAD := 0.30               # so near your eyes may come to the middle of a hood
const HAND := 0.13               # and a hand or the end of a thing to the middle of a body

var _bad := 0


func _ready() -> void:
	process_priority = 100
	check = true
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.start()
	main.mouse.set_process(false)
	for p in Plugs.all():
		if p.get("node"):
			main.kitchen.bring_part(p.title)
	await get_tree().create_timer(1.0).timeout
	var g: Guests = main.kitchen.get_node("Guests")
	for i in 4:
		var n := g.call_one()
		await get_tree().process_frame
		var t: Traveler = g.who.get(n)
		if t:
			t.new_run()
			if i % 2 == 0:
				t.skip_to(t.spot, t.yaw, true, "")
			else:                                            # and some stand
				t.skip_to(Vector3(-0.8 - i * 0.6, 0.0, 2.2), 0.4 * i, false, "")
			t.wait_here()
	await get_tree().create_timer(1.0).timeout
	var kinds := Array(OS.get_cmdline_user_args().slice(1))
	trace = "trace" in kinds
	kinds.erase("trace")
	for k: String in kinds if kinds else ["", "axe", "ladle", "bowl"]:
		await _at_all(k)
	print("CLIP PEOPLE: %d faults" % _bad)
	get_tree().quit(mini(_bad, 100))


func _at_all(k: String) -> void:
	var c := main.kitchen.my_cook()
	var f := main.kitchen.flat
	await _stand(Vector2(0.0, -1.5), PI, -0.3)
	if k and not await _hold(k):
		print("CLIP %s could not be taken" % k)
		return
	var names := []
	for part: Node in main.kitchen.who("people"):
		for i in part.people().size():
			names.append([part, i])
	for w: Array in names:
		for a in 4:
			for aside: float in [0.0, 0.25]:
				var p: Vector4 = w[0].people()[w[1]]
				var way := Vector2.from_angle(a * TAU / 4.0 + 0.4)
				var from := Vector2(p.x, p.y) + way * 1.5 + way.orthogonal() * aside
				if main.kitchen.room_for(from, from).distance_to(from) > 0.1:       # the fire, a table
					continue
				c.place = from
				c.yaw = atan2(way.x, way.y)
				c.pitch = -0.1
				var near := INF
				var hand := INF
				for i in 75:
					f.walk = Vector2(0, -1) if i > 20 else Vector2.ZERO
					await get_tree().process_frame
					p = w[0].people()[w[1]]
					var on := Vector2(p.x, p.y)
					if i > 20:
						near = minf(near, Vector2(c.head.x, c.head.z).distance_to(on))
					if i > 20 and w[0] is Guests:
						for h in c.hands:
							if h.shown.origin.y < p.w + 0.04:         # higher up it goes over the hood
								hand = minf(hand, Vector2(h.shown.origin.x, h.shown.origin.z).distance_to(on))
							if h.held:
								var tip := h.held.drawn() * h.held.shapes_middle()
								if tip.y < p.w + 0.04:
									hand = minf(hand, Vector2(tip.x, tip.z).distance_to(on))
					if trace and i > 20 and i % 6 == 0 and w[0] is Guests and c.hands[0].held:
						var h := c.hands[0]
						var tip := h.held.drawn() * h.held.shapes_middle()
						print("TRACE %d: cook %.2f, hand %.2f, thing %.2f, way %d, still in %d, high %.2f %.2f, top %.2f" % [i, c.place.distance_to(on), Vector2(h.shown.origin.x, h.shown.origin.z).distance_to(on), Vector2(tip.x, tip.z).distance_to(on), f._rests[0].aside, f._rests[0].stuck, h.shown.origin.y, tip.y, p.w])
				f.walk = Vector2.ZERO
				var bad := near < HEAD or hand < HAND
				_bad += int(bad)
				print("%s %-8s at %s %d, way %d aside %.2f: eyes %.2f m, hand %.2f m" % ["BAD " if bad else "ok  ", k if k else "(empty)", w[0].name, w[1], a, aside, near, hand])
	if k:
		await _away()
