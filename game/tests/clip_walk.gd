extends "res://tests/hands_sheet.gd"
## Walks along every table and station with this and that in the hand, close to them and looking all about, and measures in every third frame
## whether the thing, the hands or your own eyes are inside something solid.
##   godot --headless --fixed-fps 60 res://tests/clip_walk.tscn -- check                      the usual loads, a minute
##   godot --headless --fixed-fps 60 res://tests/clip_walk.tscn -- check ladle rod all        only these; all: every station is there
##   ... trace                                                                                says where
## Ends with an error when something is inside for more than MOST of the time

const LOADS := ["", "ladle", "knife", "bowl", "carrot", "pot", "axe", "rod", "peel", "skewer"]
const MOST := 0.035             # a corner that brushes a crate for a moment is not worth a jump of the hand

var _all := 0
var _in := {}


func _process(_dt: float) -> void:
	pass


func _ready() -> void:
	process_priority = 100
	var a := Array(OS.get_cmdline_user_args())
	out = a.pop_front()
	check = true
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.start()
	main.mouse.set_process(false)
	trace = "trace" in a
	a.erase("trace")
	if "all" in a:
		for p in Plugs.all():
			if p.get("node"):
				main.kitchen.bring_part(p.title)
	a.erase("all")
	await get_tree().create_timer(1.5).timeout
	var bad := 0
	for k: String in a if a else LOADS:
		bad += int(await _walk_all(k))
	print("CLIP WALK: %d faults" % bad)
	get_tree().quit(mini(bad, 100))


## where to go: round every table, the cart's posts and what stands on the ground, a cook's half width away
func _ways() -> Array:
	var w := []
	for t in main.kitchen.tables:
		var a := t.low() - Vector2(0.32, 0.32)
		var b := t.high() + Vector2(0.32, 0.32)
		for p: Array in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
			w.append([t.out(p[0]), t.out(p[1])])
	for g: String in Places.GROUND:
		var at: Vector2 = Places.GROUND[g].at
		var c: Vector2 = Places.GROUND[g].cook
		w.append([c, c + (at - c).normalized() * 0.4])
		w.append([c + (at - c).orthogonal().normalized() * 0.6, c - (at - c).orthogonal().normalized() * 0.6])
	return w


func _walk_all(k: String) -> bool:
	var c := main.kitchen.my_cook()
	var f := main.kitchen.flat
	_all = 0
	_in.clear()
	await _stand(Vector2(0.0, -1.5), PI, -0.3)
	if k and not await _hold(k):
		print("CLIP %s could not be taken" % k)
		return false
	var it := f.hand().held
	var n := 0
	for w: Array in _ways():
		var from: Vector2 = w[0]
		var to: Vector2 = w[1]
		var long := maxf(from.distance_to(to), 0.4)
		c.place = main.kitchen.room_for(from, from)
		var frames := int(long / 1.9 * 60.0) + 15
		for i in frames:
			var s := maxf(0.0, float(i - 14) / (frames - 14))
			n += 1
			c.place = main.kitchen.room_for(c.place, from.lerp(to, s))
			c.yaw += 0.045 * sin(n * 0.021) + 0.02
			c.pitch = -0.45 + 0.55 * sin(n * 0.043)
			await get_tree().process_frame
			if i % 3 == 2 and i > 14:                              # it was put here, the hands need a moment
				_measure(k, it)
	if k:
		await _away()
	var t := ""
	var bad := false
	for what: String in _in:
		var e: Array = _in[what]
		t += "  %s %.1f %% of the time, worst %.0f %% of it, in %s;" % [what, 100.0 * e[0] / _all, 100.0 * e[1], e[2]]
		bad = bad or float(e[0]) / _all > MOST
	print("%s %-10s %d looks.%s" % ["BAD " if bad else "ok  ", k if k else "(empty)", _all, t])
	return bad


func _measure(k: String, it: Item) -> void:
	_all += 1
	var c := main.kitchen.my_cook()
	if it and it.skin.mesh:
		var pts := PackedVector3Array()
		var v := _corners(it.skin.mesh)
		for p in v:
			pts.append(it.skin.global_transform * p)
		_count("thing", pts, 0.02)
	for h in c.hands:
		var pts := PackedVector3Array()
		for z: float in [-0.10, -0.06, -0.02, 0.02, 0.05]:
			pts.append(h.shown * Vector3(0, -0.01, z))
		_count("hand", pts, 0.0)
		pts.clear()
		for i in 7:
			pts.append((h.shown * Hand.WRIST).lerp(h.elbow, i / 6.0))
		for i in 4:
			pts.append(h.elbow.lerp(c.shoulder(h.side), i / 6.0))
		_count("arm", pts, 0.0)
	var eye := PackedVector3Array([c.head])
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		eye.append(c.camera.global_transform * Vector3(q.x * 0.062, q.y * 0.035, -0.061))
	_count("eye", eye, 0.0)
	var body := PackedVector3Array()                             # as friends see you
	for y: float in [0.35, 0.6, 0.85, 1.1, 1.35]:
		for a in 6:
			var r := 0.15 if y > 0.5 else 0.10
			body.append(Vector3(c.place.x + cos(a * TAU / 6) * r, c.stride.feet + y, c.place.y + sin(a * TAU / 6) * r))
	_count("body", body, 0.0)


func _count(what: String, pts: PackedVector3Array, more: float) -> void:
	var space := main.kitchen.get_world_3d().direct_space_state
	var n := 0
	var who := ""
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = 1
	for p in pts:
		q.position = p
		var hit := space.intersect_point(q, 1)
		if hit:
			n += 1
			if who == "":
				who = "%s/%s" % [hit[0].collider.get_parent().name, hit[0].collider.name]
	var share := float(n) / pts.size()
	if share > more:
		var e: Array = _in.get_or_add(what, [0, 0.0, "", {}])
		e[0] += 1
		e[3][who] = e[3].get(who, 0) + 1
		if share > e[1]:
			e[1] = share
			e[2] = "%s at %.2v" % [who, main.kitchen.my_cook().head]
		if trace:
			print("TRACE %s %.0f %% in %s, head %.2v yaw %.2f pitch %.2f" % [what, share * 100.0, who, main.kitchen.my_cook().head, main.kitchen.my_cook().yaw, main.kitchen.my_cook().pitch], " ways ", main.kitchen.flat._rests.map(func(r: FlatHands.Rest) -> String: return "%d:%d" % [r.aside, r.stuck]))


var _seen := {}


## some of its corners, evenly picked
func _corners(m: Mesh) -> PackedVector3Array:
	if not _seen.has(m):
		var v := m.get_faces()
		var o := PackedVector3Array()
		var step := maxi(1, v.size() / 80)
		for i in range(0, v.size(), step):
			o.append(v[i])
		_seen[m] = o
	return _seen[m]
