extends "res://tests/hands_sheet.gd"
## Walks along every table and station with this and that in the hand, close to them and looking all about, and measures in every third frame
## whether the thing, the hands or your own eyes are inside something solid.
##   godot --headless --fixed-fps 60 res://tests/clip_walk.tscn -- check                      the usual loads, a minute
##   godot --headless --fixed-fps 60 res://tests/clip_walk.tscn -- check ladle rod all        only these; all: every station is there
##   ... fast                                                                                 running, and looking about in jerks
##   ... trace                                                                                says where
## Ends with an error when something is inside for more than MOST of the time

const LOADS := ["", "ladle", "knife", "bowl", "carrot", "pot", "axe", "rod", "peel", "skewer"]
const MOST := 0.004             # a corner that brushes a crate for a moment is not worth a jump of the hand

var fast := false
var _was := [Vector3.ZERO, Vector3.ZERO]
var _hops := 0                   # how often a hand jumped, seen from the cook: over 9 cm from one picture to the next
var _hop := 0.0
var _all := 0
var _in := {}
var _skip: Array[RID] = []        # what it may be in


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
	fast = "fast" in a
	a.erase("fast")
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
	_hops = 0
	_hop = 0.0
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
		c.stride.feet = Clearing.bed(from)
		if main.kitchen.way_for(from, from, c.stride.feet).distance_to(from) > 0.35:      # nobody can stand there: a wall, a shelf
			continue
		c.place = main.kitchen.way_for(from, from, c.stride.feet)
		c.stride.v = Vector2.ZERO
		var frames := int(long / 1.9 * 60.0) + 15
		for i in frames:
			n += 1
			if fast:
				c.yaw += 0.16 * (1.0 if (n / 45) % 2 == 0 else -1.0) if (n / 9) % 2 == 0 else 0.0
				c.pitch = lerpf(c.pitch, -0.45 + 0.65 * sin(floorf(n / 30.0) * 2.1), 0.25)
			else:
				c.yaw += 0.045 * sin(n * 0.021) + 0.02
				c.pitch = -0.45 + 0.55 * sin(n * 0.043)
			var way := (to - c.place).limit_length(1.0) * ((1.0 if fast else 0.75) if i > 14 else 0.0)       # on its own feet, as a player walks: against a wall it stops
			var l := c.facing().inverse() * Vector3(way.x, 0, way.y)
			f.walk = Vector2(l.x, l.z)
			await get_tree().process_frame
			for h in c.hands:
				var own := c.global_frame().affine_inverse() * h.shown.origin
				var hop := own.distance_to(_was[h.number])
				_was[h.number] = own
				if i > 14:
					_hop = maxf(_hop, hop)
					_hops += int(hop > 0.09)
					if trace and hop > 0.09:
						print("HOP %.2f hand %d, head %.2v" % [hop, h.number, c.head], " off %s gives %.1v at %.2v" % [f._rests[h.number].off, f._rests[h.number].gives, own])
			if i % 3 == 2 and i > 14:                              # it was put here, the hands need a moment
				_measure(k, it)
		f.walk = Vector2.ZERO
	if k:
		await _away()
	var t := ""
	var bad := false
	for what: String in _in:
		var e: Array = _in[what]
		t += "  %s %.1f %% of the time, worst %.0f %% of it, in %s;" % [what, 100.0 * e[0] / _all, 100.0 * e[1], e[2]]
		bad = bad or float(e[0]) / _all > MOST
	print("%s %-10s %d looks. A hand jumped %d times, at most %.2f m.%s" % ["BAD " if bad else "ok  ", k if k else "(empty)", _all, _hops, _hop, t])
	return bad


func _measure(k: String, it: Item) -> void:
	_all += 1
	var c := main.kitchen.my_cook()
	if it and it.skin.mesh:
		var pts := PackedVector3Array()
		var v := _corners(it.skin.mesh)
		for p in v:
			pts.append(it.skin.global_transform * p)
		_count("thing", pts, 0.0)
		_count("thing in things", pts, 0.0, 2, it)
	for h in c.hands:
		var pts := PackedVector3Array()
		for z: float in [-0.10, -0.06, -0.02, 0.02, 0.05]:
			pts.append(h.shown * Vector3(0, -0.01, z))
		_count("hand", pts, 0.0)
		_count("hand in things", pts, 0.0, 2, h.held)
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


func _count(what: String, pts: PackedVector3Array, more: float, mask := 1, own: Item = null) -> void:
	var space := main.kitchen.get_world_3d().direct_space_state
	var n := 0
	var who := ""
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = mask
	if own:
		q.exclude = [own.get_rid()] + own.cargo.map(func(o: Item) -> RID: return o.get_rid())
	if mask == 2:
		q.exclude = q.exclude + _skip
	for p in pts:
		q.position = p
		var hit := space.intersect_point(q, 4).filter(func(e: Dictionary) -> bool: return not _shell(e))
		if hit.is_empty():                                     # a wall is only a skin: a point is in it or not, "behind" it means nothing
			_dot.transform.origin = p + Vector3.UP * 0.004         # standing on it isn't being in it
			_dot.collision_mask = mask
			_dot.exclude = q.exclude
			hit = space.intersect_shape(_dot, 4).filter(_shell)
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


var _dot := _new_dot()


func _new_dot() -> PhysicsShapeQueryParameters3D:
	var d := PhysicsShapeQueryParameters3D.new()
	d.shape = SphereShape3D.new()
	d.shape.radius = 0.006
	return d


## one of the houses and the cart: triangles, not something with an inside
func _shell(e: Dictionary) -> bool:
	return PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(e.rid, e.shape)) == PhysicsServer3D.SHAPE_CONCAVE_POLYGON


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
