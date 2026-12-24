class_name GroundMap
## How high the ground is at a place, read once from the picture of the ground itself (it has no solid shape of its own).

const CELL := 0.25
var from := Vector2(-6, -4)
var size := Vector2i(52, 74)                 # to x 7, z 14.5
var high := PackedFloat32Array()


static func read(world: Node) -> GroundMap:
	var g := GroundMap.new()
	g.high.resize(g.size.x * g.size.y)
	var n := world.find_child("Ground", true, false) as MeshInstance3D
	if n == null:
		return g
	var a := n.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var p := v[ix[i]]
		var q := v[ix[i + 1]]
		var r := v[ix[i + 2]]
		var x0 := ceili((minf(p.x, minf(q.x, r.x)) - g.from.x) / CELL)
		var x1 := floori((maxf(p.x, maxf(q.x, r.x)) - g.from.x) / CELL)
		var z0 := ceili((minf(p.z, minf(q.z, r.z)) - g.from.y) / CELL)
		var z1 := floori((maxf(p.z, maxf(q.z, r.z)) - g.from.y) / CELL)
		if x1 < 0 or z1 < 0 or x0 >= g.size.x or z0 >= g.size.y:
			continue
		var d := (q.z - r.z) * (p.x - r.x) + (r.x - q.x) * (p.z - r.z)
		if absf(d) < 1e-9:
			continue
		for z in range(maxi(z0, 0), mini(z1, g.size.y - 1) + 1):
			for x in range(maxi(x0, 0), mini(x1, g.size.x - 1) + 1):
				var w := Vector2(g.from.x + x * CELL, g.from.y + z * CELL)
				var l0 := ((q.z - r.z) * (w.x - r.x) + (r.x - q.x) * (w.y - r.z)) / d
				var l1 := ((r.z - p.z) * (w.x - r.x) + (p.x - r.x) * (w.y - r.z)) / d
				if l0 >= -0.001 and l1 >= -0.001 and l0 + l1 <= 1.001:
					g.high[z * g.size.x + x] = l0 * p.y + l1 * q.y + (1.0 - l0 - l1) * r.y
	return g


func at(p: Vector3) -> float:
	var u := clampf((p.x - from.x) / CELL, 0.0, size.x - 1.001)
	var w := clampf((p.z - from.y) / CELL, 0.0, size.y - 1.001)
	var x := int(u)
	var z := int(w)
	var i := z * size.x + x
	return lerpf(lerpf(high[i], high[i + 1], u - x), lerpf(high[i + size.x], high[i + size.x + 1], u - x), w - z)
