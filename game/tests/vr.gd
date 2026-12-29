extends Node
## Plays the VR test without a headset: a script moves head and controllers, as a headset would, and takes pictures.
##   godot res://tests/vr.tscn -- OUT_DIR "head 0 1.62 -1.1 180 -40; hand 0 -0.4 1.2 -0.5 0 0.3 1 0 1 -0.3 0.3; close 0; shot a"
## All places as seen from the cart: x to your left, z away from you. `from cutting`: from now on as seen from the middle of that table, `from cart` again from the cart, `from cart 0 -0.1`: from 10 cm nearer.
## head X Y Z YAW PITCH [S], hand N X Y Z (where the thumb points) (where the wrist is) [S], to N X Y Z [S] (the same turn),
## at N THING DX DY DZ (thumb) (wrist) [S]: seen from a thing, close N, open N, wait S, shot NAME, say, both X Y Z S: both hands go that far at once, tilt N AX AY AZ DEG [S], stir N VESSEL R TURNS S,
## mad S SEED EVERY: both hands go anywhere, take and throw anything, with a dump every so many seconds; trace N: every frame of a hand, dump NAME: the shapes for tools/clip/find.py, clip: how deep a hand and what it holds was in anything since the last time,
## push N X Y Z S, stick N X Y S, cam X Y Z TX TY TZ FOV, mycam, kind NAME: where they are, soup THING: how much is in it, lay THING X Y Z DEG: puts a thing there, home THING: to where it belongs,
## each: does a hand that comes to a thing also take that one, ways: does one get caught walking straight on between the stations,
## reach X0 Z0 X1 Z1 X Z: both hands come from above to everything between those corners, standing at the edge X Z
## DEEP=4 in the environment names every frame in which something is deeper than 4 mm in something

class Fake extends VrSource:
	func buzz(n: int, strong: float, _secs := 0.03) -> void:
		felt[n] = maxf(felt[n], strong)
	var felt := [0.0, 0.0]

var src := Fake.new()
var main: VrMain
var out := ""
var _cam: Camera3D
var _from := Transform3D()         # see `from`
var _edge := Vector2()             # see `reach`


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	src.head_seen = true
	main = VrMain.new()
	main.name = "Main"
	main.source = src
	add_child(main)
	for i in 3:
		await get_tree().process_frame
	while main.warming():
		await get_tree().process_frame
	main.start()
	await get_tree().create_timer(0.3).timeout
	for n in 2:
		src.sides[n].seen = true
		_put(n, main.me.rest_up(1.0 if n == 0 else -1.0))
	RenderingServer.render_loop_enabled = false
	for c in a[1].split(";"):
		await _do(c.strip_edges().split(" ", false))
	print("done")
	get_tree().quit()


var deep := [0.0, 0.0]
var deep_in := ["", ""]
var over := [0, 0]
var spent := [0.0, 0.0]
var slowest := [0, 0]
var frames := 0
var tracing := -1

## every frame, after everything has moved: is a hand, an arm or what it holds in anything?
func _process(_dt: float) -> void:
	if main == null or main.me == null or main.me.work == null or main.me.work.ones.is_empty():
		return
	frames += 1
	for n in 2:
		var o: VrHands.One = main.me.work.ones[n]
		spent[n] += o.solid.took
		slowest[n] = maxi(slowest[n], o.solid.took)
		var d := o.solid.deep_here(main.me.work._not_in_the_way(o))
		if d > 0.004:
			over[n] += 1
			if OS.has_environment("DEEP") and d * 1000.0 > float(OS.get_environment("DEEP")):
				print("deep %d hand %d %.0f mm in %s, holds %s, at %.2v real %.2v free %d shifts %.2f" % [frames, n, d * 1000.0, o.solid.deepest, o.hand.held.name if o.hand.held else "-", o.at.origin, o.real.origin, o.solid.free.size(), o.hand._shift])
		if d > deep[n]:
			deep[n] = d
			deep_in[n] = o.solid.deepest
		if n == tracing:
			var met := []
			for t: Dictionary in o.solid.touched:
				met.append("%s %s n(%.2f %.2f %.2f)" % [["hand", "arm", "thing"][t.by], t.what.name if t.what else "other", t.n.x, t.n.y, t.n.z])
			print("%d at %.3v real %.3v up %.2v free %d  slits %s skid %s %s" % [frames, o.at.origin, o.real.origin, o.at.basis.y, o.solid.free.size(), main.kitchen.get_node("Cuts").slits.keys(), main.kitchen.get_node("Cuts")._skid.keys(), ", ".join(met)])


## a controller held like that, both ways in the world
static func grip(p: Vector3, thumb: Vector3, wrist: Vector3) -> Transform3D:
	var z := -thumb.normalized()
	var y := (wrist - z * wrist.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p)


func _put(n: int, world: Transform3D) -> void:
	src.sides[n].at = main.me.room.affine_inverse() * world


func _now(n: int) -> Transform3D:
	return main.me.room * src.sides[n].at


func _move(n: int, to: Transform3D, secs: float) -> void:
	var from := _now(n)
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		var e := smoothstep(0.0, 1.0, minf(t / secs, 1.0))
		_put(n, Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), e)), from.origin.lerp(to.origin, e)))
	_put(n, to)
	await get_tree().process_frame


## nobody has to be careful in a headset
func _mad(secs: float, seed_: int, every: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var t := 0.0
	var last := 0.0
	var count := 0
	var legs := [{t = 0.0, long = 0.0}, {t = 0.0, long = 0.0}]
	while t < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		for n in 2:
			var l: Dictionary = legs[n]
			l.t += dt
			if l.t >= l.long:
				l.t = 0.0
				l.long = r.randf_range(0.12, 0.9)
				l.from = _now(n)
				var side := 1.0 if n == 0 else -1.0
				var head: Vector3 = main.me.head
				var at := head + main.me.facing() * Vector3(side * r.randf_range(-0.15, 0.5), r.randf_range(-0.80, -0.10), r.randf_range(-0.62, -0.15))
				if r.randf() < 0.55:                           # after a thing
					var near: Array = main.kitchen.items.filter(func(it: Item) -> bool: return it.global_position.distance_to(head) < 0.95)
					if near:
						at = near[r.randi() % near.size()].global_position + Vector3(0, r.randf_range(-0.03, 0.06), 0)
				var b := Basis(Vector3.UP, main.me.yaw + r.randf_range(-0.9, 0.9)) * Basis(Vector3.RIGHT, r.randf_range(-1.3, 0.5)) * Basis(Vector3.BACK, r.randf_range(-1.2, 1.2))
				l.to = Transform3D(b, at)
				if r.randf() < 0.45:
					src.sides[n].closed = 1.0 - src.sides[n].closed
			var e := smoothstep(0.0, 1.0, minf(l.t / l.long, 1.0))
			_put(n, (l.from as Transform3D).interpolate_with(l.to, e))
		if t - last > every:
			last = t
			count += 1
			ClipShapes.dump(main, out.path_join("mad%d_%02d.clip" % [seed_, count]), 1.6)
			for o: VrHands.One in main.me.work.ones:
				var w := o.at * Hand.WRIST
				print("mad%d_%02d hand %d: at %.2v wrist %.2v elbow %.2v shoulder %.2v, holds %s, still in %d%s" % [seed_, count, o.hand.number, o.at.origin, w, o.arm.elbow, main.me.shoulder(o.hand.side), o.hand.held.name if o.hand.held else "-", o.solid.free.size(), " the other hand" if main.me.work.ones[1 - o.hand.number].solid.walls()[1] in o.solid.free else ""])


## where a hand takes this thing most easily from here
func _easy(it: Item, side: float) -> Transform3D:
	var p := it.global_position
	var shoulder: Vector3 = main.me.shoulder(side)
	return it.drawn() * it.easy_grip(side, it.drawn().affine_inverse() * (p + Vector3(0, 0.12, 0) + (shoulder - p).normalized() * 0.1), it.drawn().basis.inverse() * (shoulder - p).normalized())


## Each hand comes from above to every loose thing between two corners of the floor (the way real hands do, so it can be stopped on the way), takes it up by 25 cm,
## and everything goes back. Prints what it couldn't take, what it took instead, and what it pushed away
func _reach(lo: Vector2, hi: Vector2) -> void:
	var k := main.kitchen
	var there: Array = k.items.filter(func(it: Item) -> bool:
		var p := it.global_position
		return p.y > 0.8 and p.x > lo.x and p.x < hi.x and p.z > lo.y and p.z < hi.y and not (it.card.has("hangs") or it.card.has("fixed") or it.afloat))
	var was := {}
	for it: Item in k.items:
		was[it] = it.global_transform
	var all := 0
	var bad := 0
	for it: Item in there:
		for n in 2:
			var o: VrHands.One = main.me.work.ones[n]
			var side: float = o.hand.side
			var facing: Basis = main.me.facing()
			var p := it.global_position
			src.head = main.me.room.affine_inverse() * Transform3D(facing * Basis(Vector3.RIGHT, -0.75), Vector3(p.x, 1.6, p.z) + facing * Vector3(-side * 0.18, 0, maxf(0.35, (facing.inverse() * (Vector3(_edge.x, 0, _edge.y) - p)).z + 0.15)))
			await get_tree().process_frame
			var g := _easy(it, side)
			var by := VrHands.hand_of(Transform3D(), side)
			var to := g * by.affine_inverse()
			_put(1 - n, main.me.rest_up(-side) * by.affine_inverse())
			await _move(n, to.translated(Vector3(0, 0.30, 0)), 0.2)
			await _move(n, to, 0.3)
			var off := o.at.origin.distance_to(g.origin)
			src.sides[n].closed = 1.0
			await get_tree().create_timer(0.25).timeout
			var got: Item = o.hand.held
			await _move(n, to.translated(Vector3(0, 0.25, 0)), 0.4)
			var pushed := ""
			for other: Item in was:
				if other != got and other != it and other.mass > 0.02 and other.global_position.distance_to((was[other] as Transform3D).origin) > 0.03:
					pushed += " %s %.0f cm" % [other.name, other.global_position.distance_to((was[other] as Transform3D).origin) * 100.0]
			all += 1
			if got != it or off > 0.03 or pushed:
				bad += int(got != it)
				print("REACH %s %s: has %s, hand %.0f cm away%s" % [o.hand.name, it.name, got.name if got else "-", off * 100.0, ", pushed" + pushed if pushed else ""])
			src.sides[n].closed = 0.0
			await get_tree().process_frame
			await get_tree().process_frame
			_put(n, main.me.rest_up(side) * by.affine_inverse())
			await get_tree().create_timer(0.3).timeout
			for other: Item in was:
				if other.global_position.distance_to((was[other] as Transform3D).origin) > 0.004 and other.holders.is_empty():
					other.global_transform = was[other]
					other.linear_velocity = Vector3.ZERO
					other.angular_velocity = Vector3.ZERO
					other.reset_physics_interpolation()
			await get_tree().create_timer(0.3).timeout
	print("REACH %d of %d" % [bad, all])


## as tests/straight.gd does it for the flat game
func _ways() -> void:
	var at := {tripod = Vector2(0.0, -4.72), counter = Vector2(0.0, -0.85)}
	for t: String in Places.TABLES:
		if t not in ["tray_stand", "block"]:
			at[t] = Places.stand(t)
	for g: String in Places.GROUND:
		if Places.GROUND[g].has("cook") and g not in ["wagon_1", "wagon_2", "wagon_3", "gifts", "guest_horse", "horse"]:
			at[g] = Places.ground(g).cook
	var ways := 0
	var bad := 0
	var where := {}
	for a: String in at:
		for b: String in at:
			if a == b:
				continue
			for off: Vector2 in [Vector2(0, 0), Vector2(0.18, 0), Vector2(-0.18, 0), Vector2(0, 0.18), Vector2(0.12, 0.12), Vector2(-0.12, 0.12)]:
				var p: Vector2 = main.me._way_for(at[a] + off)
				var to: Vector2 = main.me._way_for(at[b])
				var near := INF
				var stuck := 0.0
				main.me.stride = VrCook.Feet.new()
				main.me.pitch = -0.2
				while stuck < 8.0 and p.distance_to(to) > 0.15:      # one goes slower in VR
					p += main.me._stick(p, (to - p).normalized() * clampf(p.distance_to(to) * 1.6, 0.25, 1.0) * VrCook.WALK, 1.0 / 60)
					stuck = 0.0 if p.distance_to(to) < near - 0.002 else stuck + 1.0 / 60
					near = minf(near, p.distance_to(to))
				ways += 1
				if p.distance_to(to) > 0.35:
					bad += 1
					var spot := "%.1v" % p
					where[spot] = where.get(spot, []) + [a + "-" + b]
	for spot: String in where:
		print("CAUGHT at %s: %d, %s" % [spot, where[spot].size(), ", ".join(where[spot].slice(0, 6))])
	print("WAYS: %d of %d ways end somewhere else" % [bad, ways])


func _thing(w: String) -> Item:
	if w.is_valid_int():
		return main.kitchen.thing(int(w))
	return main.kitchen.of(w)[0]


func _do(w: PackedStringArray) -> void:
	var v := func(i: int) -> Vector3: return _from * Vector3(float(w[i]), float(w[i + 1]), float(w[i + 2]))      # a place,
	var d := func(i: int) -> Vector3: return _from.basis * Vector3(float(w[i]), float(w[i + 1]), float(w[i + 2]))      # and a way
	var k := main.kitchen
	match w[0] if w else "":
		"from":
			_from = Transform3D()
			if w[1] != "cart":
				var l := Places.line(w[1])
				_from = Transform3D(Basis(Vector3.UP, l[1]), Vector3(l[0].x, 0, l[0].y))
			if w.size() > 3:                                       # and so far beside it
				_from = _from.translated_local(Vector3(float(w[2]), 0, float(w[3])))
		"head":
			var b := _from.basis * Basis(Vector3.UP, deg_to_rad(float(w[4]))) * Basis(Vector3.RIGHT, deg_to_rad(float(w[5])))
			src.head = main.me.room.affine_inverse() * Transform3D(b, v.call(1))
			await get_tree().process_frame
		"hand":
			await _move(int(w[1]), grip(v.call(2), d.call(5), d.call(8)), float(w[11]) if w.size() > 11 else 0.3)
		"at":
			await _move(int(w[1]), grip(_thing(w[2]).global_position + d.call(3), d.call(6), d.call(9)), float(w[12]) if w.size() > 12 else 0.3)
		"grab":                                                  # hand N takes the thing ID from above, where that is easiest, and lifts it
			var n := int(w[1])
			var side: float = main.me.hands[n].side
			var on := _easy(_thing(w[2]), side) * VrHands.hand_of(Transform3D(), side).affine_inverse()
			await _move(n, on.translated(Vector3(0, 0.30, 0)), 0.4)
			await _move(n, on, 0.4)
			src.sides[n].closed = 1.0
			await get_tree().create_timer(0.25).timeout
			await _move(n, on.translated(Vector3(0, 0.25, 0)), 0.4)
		"bring":                                                 # hand N moves until what it holds is at X Y Z, in S seconds
			var it: Item = main.me.hands[int(w[1])].held
			if it:
				await _move(int(w[1]), _now(int(w[1])).translated((v.call(2) as Vector3) - it.global_position), float(w[5]))
				await get_tree().create_timer(0.15).timeout
				print("BRING %s: it is %.1f cm away from there, the arm is %.0f cm from the shoulder on" % [it.name, it.global_position.distance_to(v.call(2)) * 100.0, main.me.shoulder(main.me.hands[int(w[1])].side).distance_to(_now(int(w[1])).origin) * 100.0])
		"to":
			await _move(int(w[1]), Transform3D(_now(int(w[1])).basis, v.call(2)), float(w[5]) if w.size() > 5 else 0.3)
		"by":
			await _move(int(w[1]), Transform3D(_now(int(w[1])).basis, _now(int(w[1])).origin + d.call(2)), float(w[5]) if w.size() > 5 else 0.3)
		"both":                                                  # both hands at once by X Y Z in S seconds
			var end := [_now(0).translated(d.call(1)), _now(1).translated(d.call(1))]
			_move(1, end[1], float(w[4]))
			await _move(0, end[0], float(w[4]))
		"roll":                                                  # both hands turn about the middle between them: axis, degrees, seconds
			var r0 := _now(0)
			var r1 := _now(1)
			var mid := (r0.origin + r1.origin) * 0.5
			var t2 := 0.0
			while t2 < float(w[5]):
				await get_tree().process_frame
				t2 = minf(t2 + get_process_delta_time(), float(w[5]))
				var b := Basis((d.call(1) as Vector3).normalized(), deg_to_rad(float(w[4])) * smoothstep(0.0, 1.0, t2 / float(w[5])))
				var by := Transform3D(b, mid - b * mid)
				_put(0, by * r0)
				_put(1, by * r1)
		"throw":                                                 # hand N moves with X Y Z metres a second for S seconds and opens on the way
			var from_ := _now(int(w[1]))
			var gone := 0.0
			while gone < float(w[5]):
				await get_tree().process_frame
				gone += get_process_delta_time()
				_put(int(w[1]), from_.translated(d.call(2) * gone))
				if gone > float(w[5]) * 0.8:
					src.sides[int(w[1])].closed = 0.0
		"set":                                                   # set 25 continuous_cd 0
			_thing(w[1]).set(w[2], str_to_var(w[3]))
			print("%s of %s is %s, %.3f kg" % [w[2], w[1], _thing(w[1]).get(w[2]), _thing(w[1]).mass])
		"path":                                                  # where thing N is, ten times a second for S seconds, and how high the ground is there
			for i in int(float(w[2]) * 10.0):
				await get_tree().create_timer(0.1).timeout
				var it := _thing(w[1])
				var ray := PhysicsRayQueryParameters3D.create(it.global_position + Vector3(0, 3, 0), it.global_position - Vector3(0, 6, 0), 1)
				var hit := main.me.get_world_3d().direct_space_state.intersect_ray(ray)
				print("path %.2v v %.1v mask %d layer %d, ground %s" % [it.global_position, it.linear_velocity, it.collision_mask, it.collision_layer, "%.2f %s" % [hit.position.y, hit.collider.name] if hit else "none"])
		"tilt":
			var t := _now(int(w[1]))
			await _move(int(w[1]), Transform3D(Basis((d.call(2) as Vector3).normalized(), deg_to_rad(float(w[5]))) * t.basis, t.origin), float(w[6]) if w.size() > 6 else 0.5)
		"close":
			src.sides[int(w[1])].closed = 1.0
			await get_tree().create_timer(0.25).timeout
		"open":
			src.sides[int(w[1])].closed = 0.0
			await get_tree().process_frame
		"stir":
			var n := int(w[1])
			var c := _thing(w[2]).global_position
			var from := _now(n)
			var on := main.me.hands[n].held.global_position
			var t := 0.0
			var start := Vector2(on.x - c.x, on.z - c.z).angle()
			while t < float(w[5]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var a := start + TAU * float(w[4]) * t / float(w[5])
				_put(n, Transform3D(from.basis, from.origin + Vector3(c.x + cos(a) * float(w[3]) - on.x, 0, c.z + sin(a) * float(w[3]) - on.z)))
		"stick":
			src.sides[int(w[1])].stick = Vector2(float(w[2]), float(w[3]))
			await get_tree().create_timer(float(w[4])).timeout
			src.sides[int(w[1])].stick = Vector2.ZERO
			await get_tree().process_frame
		"wait":
			await get_tree().create_timer(float(w[1])).timeout
		"cam":
			if _cam == null:
				_cam = Camera3D.new()
				_cam.near = 0.03
				_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				main.world.add_child(_cam)
			_cam.look_at_from_position(v.call(1), v.call(4))
			_cam.fov = float(w[7])
			_cam.make_current()
			main.view.use_camera(_cam)
		"mycam":
			main.me.camera.make_current()
			main.view.use_camera(main.me.camera)
		"shot":
			RenderingServer.force_draw(false)
			await get_tree().process_frame
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
		"lay":                                                   # a thing lies there, turned by DEGREES
			var it := _thing(w[1])
			it.global_transform = Transform3D(_from.basis * Basis(Vector3.UP, deg_to_rad(float(w[5]) if w.size() > 5 else 0.0)), v.call(2))
			it.linear_velocity = Vector3.ZERO
			it.sleeping = false
			it.reset_physics_interpolation()
		"each":                                                  # the right hand comes to every loose thing where it lies: is that what it would take?
			var o: VrHands.One = main.me.work.ones[0]
			var bad := 0
			var all := 0
			for it in k.items:
				if it.card.has("hangs") or it.card.has("fixed") or it.afloat or it.global_position.y < 0.2:
					continue
				var back := Vector3(0, 0, 1).rotated(Vector3.UP, PI if absf(it.global_position.z) < 1.0 else 0.0)
				var g: Transform3D = it.drawn() * it.easy_grip(1.0, it.drawn().affine_inverse() * (it.global_position + Vector3(0, 0.1, 0) + back * 0.1), it.drawn().basis.inverse() * back)
				for up: float in [0.0, 0.015]:
					o.at = g.translated(Vector3(0, up, 0))
					o.solid.jump(o.at)
					o.closed = false
					main.me.work._look(o)
					all += 1
					if o.near != it:
						bad += 1
						print("EACH %s: %s" % [it.name, o.near.name if o.near else "-"])
			print("EACH %d of %d" % [bad, all])
		"reach":                                                 # reach X0 Z0 X1 Z1, and X Z of the edge you stand at
			var a := _from * Vector3(float(w[1]), 0, float(w[2]))
			var c := _from * Vector3(float(w[3]), 0, float(w[4]))
			var e := _from * Vector3(float(w[5]), 0, float(w[6]))
			_edge = Vector2(e.x, e.z)
			await _reach(Vector2(minf(a.x, c.x), minf(a.z, c.z)), Vector2(maxf(a.x, c.x), maxf(a.z, c.z)))
		"home":                                                  # a thing goes back to its place
			k.go_home(_thing(w[1]))
		"kind":
			for it in k.of(w[1]):
				var q: Transform3D = _from.affine_inverse() * it.global_transform
				print("%s %d at %.3v, up %.2v, z %.2v" % [w[1], it.id, q.origin, q.basis.y, q.basis.z])
				for g: Dictionary in it.card.grips + it.card.solid:
					if g.has("bar"):
						print("   bar from %.3v to %.3v" % [q * (g.bar as Vector3), q * (g.to as Vector3)])
		"say":
			for n in 2:
				var h := main.me.hands[n]
				print("%s: at %.3v holds %s, would take %s, felt %.2f" % [h.name, _from.affine_inverse() * h.shown.origin, h.held.name if h.held else "-", main.me.work.ones[n].near.name if main.me.work.ones[n].near else "-", src.felt[n]])
				if h.held:
					print("   it is at %.3v, up %.2v, carries %d" % [_from.affine_inverse() * h.held.global_position, h.held.global_basis.y, h.held.cargo.size()])
			src.felt = [0.0, 0.0]
			print("   head %.2v yaw %.0f, things %d, cuts %d" % [_from.affine_inverse() * main.me.head, rad_to_deg(main.me.yaw), k.items.size(), k.get_node("Cuts").made])
		"mad":
			await _mad(float(w[1]), int(w[2]), float(w[3]))
		"trace":                                                 # every frame of hand N is written down. trace -1: no more
			tracing = int(w[1])
		"dump":
			ClipShapes.dump(main, out.path_join(w[1] + ".clip"), 1.6)
		"clip":
			for n in 2:
				print("hand %d: at most %.1f mm in %s, %d frames of %d over 4 mm, usual %.0f us, most %d us" % [n, deep[n] * 1000.0, deep_in[n], over[n], frames, spent[n] / maxf(frames, 1), slowest[n]])
			print("   other ways %d" % main.me.work.others_ways)
			deep = [0.0, 0.0]
			over = [0, 0]
			spent = [0.0, 0.0]
			slowest = [0, 0]
			frames = 0
		"ways":                                                  # the stick held straight on, from every station to every other one: where does one get caught?
			_ways()
		"soup":                                                  # how much is in it, and what lies or swims in it
			var l: Node = k.get_node("Liquids")
			var it := _thing(w[1])
			var inside := 0
			for f in k.items:
				if f is Food and Vector2(f.global_position.x - it.global_position.x, f.global_position.z - it.global_position.z).length() < it.round_part() and f.global_position.y > it.global_position.y - 0.02 and f.global_position.y < k.rim_of(it) + 0.02:
					inside += 1
			print("%s %d: %.0f ml, %d pieces" % [w[1], it.id, l.brews[it.id].amount() if l.brews.has(it.id) else 0.0, inside])
