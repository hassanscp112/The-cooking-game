extends "res://tests/both.gd"
## How much room both carts have under the roofed bridge of the village, on its real shapes: over their roofs, and left and right of everything above the low walls.
## Drives over it in both directions by keys, in the middle and as far left and right as the horses let themselves be steered:
##   KITCHEN=1 godot --headless --fixed-fps 60 res://tests/under_bridge.tscn -- rooms journey        (ASIDE=0, 1.4 or -1.4: only that one)
## To be run again whenever the bridge, a cart's roof or the sinking of the kitchen's roof changes.

const LOW := 1.15                   # what is lower stands beside the walls of the bridge, and the horses keep away from that by themselves
const SPARE := 0.02
const LOOK := 0.6                   # more room than this at the sides is not told
const OVER := 3.0

var _shell: Array = []              # [the shape, its triangles, its box in the world]
var _hulls := {}                    # cart: [the cart, points on top, points at its left side, at its right side]


func rooms() -> void:
	var b: Array = [Vector2(56.72, 53.45), Vector2(70.48, 55.99)]      # tools/art/village/layout.json
	var mid: Vector2 = (b[0] + b[1]) / 2.0
	var there := lane(24.0, 150.0).filter(func(p: Vector2) -> bool: return p.x > 38.0 and p.x < 93.0)
	var back := there.duplicate()
	back.reverse()
	for aside: float in ([float(OS.get_environment("ASIDE"))] if OS.has_environment("ASIDE") else [0.0, 1.4, -1.4]):
		for way_: Array in [["there", there], ["back", back]]:
			var pts: Array = way_[1]
			var side := []
			for i in pts.size():
				var d: Vector2 = ((pts[mini(i + 1, pts.size() - 1)] as Vector2) - pts[maxi(i - 1, 0)]).normalized()
				var on: bool = (pts[i] as Vector2).distance_to(mid) < 12.0
				side.append(pts[i] + d.orthogonal() * (aside if on else 0.0))
			await at_place(side[0], side[1] - side[0])
			await secs(1.0)
			if _shell.is_empty():
				await _roof()
				_gather(mid)
				_skin("first cart", t.cart, [t.journey._roof] if t.journey._roof else [])
				_skin("kitchen cart", r_().cart().cart, [])
			var least := {}
			var far_ := [0.0, 0.0]
			var seen := [0]
			var on_ := func() -> void: _look(mid, least, far_, seen, b)
			get_tree().process_frame.connect(on_)
			var secs_ := await follow(side.slice(1), false, 2.0, 60.0)
			get_tree().process_frame.disconnect(on_)
			var name_ := "%s, %.1f m aside" % [way_[0], aside]
			check(name_ + " drives over it", secs_ > 0.0 and seen[0] > 100, "%.0f s, looked %d times, from %.2f to %.2f m beside the middle" % [secs_, seen[0], far_[0], far_[1]])
			for key: String in least:
				check("   %s | %s" % [name_, key], least[key][0] > SPARE, least[key])


func _gather(mid: Vector2) -> void:
	var v: Node = main.find_child("Village", true, false)
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		var n := str(v.get_path_to(m))
		if m.mesh == null or m.skin or not m.is_visible_in_tree() or ["Crowns_", "Plants_", "Tufts_", "Ground_", "Low_", "Villagers", "Inside"].any(func(w: String) -> bool: return n.contains(w)):
			continue
		var box := m.global_transform * m.mesh.get_aabb()
		if box.end.y > Clearing.high(mid) + LOW and box.grow(1.0).intersects(AABB(Vector3(mid.x - 9.0, -20.0, mid.y - 5.0), Vector3(18.0, 60.0, 10.0))) and not m.mesh is QuadMesh:
			var tri := m.mesh.generate_triangle_mesh()
			if tri:
				_shell.append([m, tri, box, n])
	print("   %d shapes at the bridge: %s" % [_shell.size(), ", ".join(_shell.map(func(o: Array) -> String: return o[3])).left(500)])
	check("there is a bridge to measure", _shell.size() > 0)


## the outermost points of a cart, looked at from above, from its left and from its right
func _skin(name_: String, of: Node3D, more: Array) -> void:
	var up_ := {}
	var left := {}
	var right := {}
	var all := of.find_children("*", "MeshInstance3D", true, false)
	for o: Node in more:
		all.append_array([o] + o.find_children("*", "MeshInstance3D", true, false))
	for m: Node in all:
		if not m is MeshInstance3D or (m as MeshInstance3D).mesh == null or not (m as MeshInstance3D).is_visible_in_tree() or (m as MeshInstance3D).skin:
			continue
		var at := of.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform
		for i in (m as MeshInstance3D).mesh.get_surface_count():
			for q: Vector3 in (m as MeshInstance3D).mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var p := at * q
				if p.y < LOW:
					continue
				var a := Vector2i(roundi(p.x / 0.12), roundi(p.z / 0.12))
				if not up_.has(a) or p.y > up_[a].y:
					up_[a] = p
				a = Vector2i(roundi(p.x / 0.12), roundi(p.y / 0.12))
				if p.z < 0.0 and (not left.has(a) or p.z < left[a].z):
					left[a] = p
				if p.z > 0.0 and (not right.has(a) or p.z > right[a].z):
					right[a] = p
	_hulls[name_] = [of, up_.values(), left.values(), right.values()]
	var top := 0.0
	var wide := 0.0
	for p: Vector3 in up_.values():
		top = maxf(top, p.y)
		wide = maxf(wide, absf(p.z))
	print("   %s: %.2f m high, %.2f m to each side, %d points" % [name_, top, wide, up_.size() + left.size() + right.size()])
	check("%s has a roof to measure" % name_, top > 1.9, top)


var _every := 0


func _look(mid: Vector2, least: Dictionary, far_: Array, seen: Array, b: Array) -> void:
	_every += 1
	if _every % 2:
		return
	for name_: String in _hulls:
		var of: Node3D = _hulls[name_][0]
		var here := Vector2(of.global_position.x, of.global_position.z)
		if here.distance_to(mid) > 12.0:
			continue
		seen[0] += 1
		if here.distance_to(mid) < 6.0:
			var a: float = (here - mid).dot((b[1] - b[0]).normalized().orthogonal())
			far_[0] = minf(far_[0], a)
			far_[1] = maxf(far_[1], a)
		var g := of.global_transform
		var near := _shell.filter(func(o: Array) -> bool: return (o[2] as AABB).grow(OVER).intersects(AABB(g.origin - Vector3(4, 1, 4), Vector3(8, 5, 8))))
		for k in 3:
			var far := OVER if k == 0 else LOOK
			var d: Vector3 = [g.basis.y, -g.basis.z, g.basis.z][k].normalized()
			for p: Vector3 in _hulls[name_][k + 1]:
				var w := g * p
				for o: Array in near:
					if not (o[2] as AABB).grow(0.01).intersects_segment(w - d * 0.3, w + d * far) and not (o[2] as AABB).has_point(w):
						continue
					var m := o[0] as Node3D
					var inv := m.global_transform.affine_inverse()
					var hit: Dictionary = (o[1] as TriangleMesh).intersect_segment(inv * (w - d * 0.3), inv * (w + d * far))
					if hit:
						var room := (m.global_transform * (hit.position as Vector3) - w).dot(d)
						var key := "%s, %s" % [name_, ["over it", "left of it", "right of it"][k]]
						if not least.has(key) or room < least[key][0]:
							least[key] = [snappedf(room, 0.001), o[3], "on the cart", p.snapped(Vector3.ONE * 0.01), "in the world", w.snapped(Vector3.ONE * 0.01)]
