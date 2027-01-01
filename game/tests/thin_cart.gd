extends Node3D
## Can everything on the thin cart be reached, and is nothing of it in the way of an arm?
##   godot --headless res://tests/thin_cart.tscn
## The reach is the one measured for VR (thread "Try cooking in VR"), past the counter's edge at its height: arms bent, straight, leaning a little, leaning far.

# At 1.10 m deep a light lean is enough everywhere. Hassan chose 1.20 m on 2026-12-29, knowing that the middle then needs a far lean, and that evening 1.40 m.
# So a strip down the very middle is out of reach in VR, and it must not get wider than this to each side:
const STRIP := 0.03
const PAST := {"bent arms": 0.28, "straight arm": 0.40, "leaning a little": 0.55, "leaning far": 0.68}
const FIST := 0.045
const STEP := 0.04

var posts := 0.0                        # beyond it one reaches round a post, and the slate stands there
var bad := 0
var missed := 0
var behind: Array[Vector2] = []


func _ready() -> void:
	var counter := StaticBody3D.new()
	var rest := StaticBody3D.new()
	add_child(counter)
	add_child(rest)
	ThinCart.solid(counter, rest)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var i := ThinCart.info()
	var half := Vector2(i.half[0], i.half[1])
	posts = float(i.posts[3][0]) - float(i.post) / 2 - 0.01
	print("the counter: %.2f x %.2f m, %.2f high; solid shapes: %d for the counter, %d for the rest" % [half.x * 2, half.y * 2, i.top, counter.get_child_count(), rest.get_child_count()])
	for side: String in ["the cook's side", "the travelers' side", "the nearest side"]:
		var line := "from %s:" % side
		for how: String in PAST:
			line += "  %s %d %%" % [how, roundi(100.0 * _share(side, PAST[how], half, i.top))]
		print(line)
	_say("between the posts every place but a strip of %d cm down the middle is within a far lean of the nearest side" % roundi(STRIP * 200), missed == 0)
	behind = behind.filter(func(p: Vector2) -> bool: return absf(p.y) > STRIP)
	print("out of reach besides: ", behind)
	_say("those are only between the two posts at the shafts, where the slate stands", behind.all(func(p: Vector2) -> bool: return p.x < -posts and absf(p.y) < float(i.posts[1][1])))
	_say("nothing of the cart is lower than 1.95 m over the place where a cook stands", _head_room(half) > 1.95)
	for n: String in ["Wheel_Big_Back", "Wheel_Small_Back", "Cart_Body"]:
		var box := Paint.mesh(ThinCart.PIECES, n).get_aabb()
		var out := maxf(-(box.position.z + float(i.pivots[n][2])), box.end.z + float(i.pivots[n][2])) - half.y
		_say("%s stays inside the counter's edge (%.0f mm)" % [n, out * 1000], out <= 0.0)
	print("%d wrong" % bad)
	Paint.forget()
	get_tree().quit(1 if bad else 0)


func _say(what: String, fine: bool) -> void:
	print(("ok     " if fine else "WRONG  ") + what)
	bad += int(not fine)


## how much of the counter a fist comes to from that side. The cook may step along the edge, so a post is only in the way when it is from everywhere
func _share(side: String, past: float, half: Vector2, top: float) -> float:
	var all := 0
	var got := 0
	var x := -half.x + STEP / 2
	while x < half.x:
		var z := -half.y + STEP / 2
		while z < half.y:
			if not _filled(Vector3(x, top + FIST + 0.01, z)):
				all += 1
				var ends: Array = [-1.0] if side == "the cook's side" else [1.0] if side == "the travelers' side" else [-1.0, 1.0]
				for s: float in ends:
					if _comes(Vector3(x, top + FIST + 0.01, z), s, past, half):
						got += 1
						break
					if side == "the nearest side" and s > 0.0:
						if _comes_from_end(Vector3(x, top + FIST + 0.01, z), past, half):
							got += 1
						elif past == PAST["leaning far"] and absf(x) < posts and absf(z) > STRIP:
							missed += 1
						if past == PAST["leaning far"] and not _comes_from_end(Vector3(x, top + FIST + 0.01, z), past, half):
							behind.append(Vector2(x, z).snapped(Vector2(0.01, 0.01)))
			z += STEP
		x += STEP
	return float(got) / all


func _comes(to: Vector3, side: float, past: float, half: Vector2) -> bool:
	for k in 13:
		var stand := clampf(to.x + (k - 6) * 0.08, -half.x, half.x)
		if Vector2(to.x - stand, to.z - side * half.y).length() > past:
			continue
		if not _hits(Vector3(stand, 1.35, side * (half.y + 0.14)), to):
			return true
	return false


## from the short end without the shafts
func _comes_from_end(to: Vector3, past: float, half: Vector2) -> bool:
	for k in 9:
		var stand := clampf(to.z + (k - 4) * 0.08, -half.y, half.y)
		if Vector2(half.x - to.x, to.z - stand).length() <= past and not _hits(Vector3(half.x + 0.14, 1.35, stand), to):
			return true
	return false


func _query(at: Vector3) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = FIST
	q.shape = s
	q.transform.origin = at
	return q


func _filled(at: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_shape(_query(at), 1).is_empty()


func _hits(from: Vector3, to: Vector3) -> bool:
	var q := _query(from)
	q.motion = to - from
	return get_world_3d().direct_space_state.cast_motion(q)[0] < 0.999


## how high the lowest thing hangs over the strip along both long sides where cooks stand
func _head_room(half: Vector2) -> float:
	var low := 9.0
	for s in [-1.0, 1.0]:
		for i in 90:
			for d in [0.10, 0.20, 0.30, 0.45]:
				var at := Vector3(lerpf(-half.x, half.x, i / 89.0), 1.02, s * (half.y + d))
				var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 3.0))
				if hit:
					low = minf(low, hit.position.y)
	print("the lowest solid thing over a cook: %.2f m (loose straw hangs to about 2.05)" % low)
	return low
