class_name Packer
## Lays round things into a heap, one after the other, each where it rolls to by itself. For armfuls, stacks and barrows.
## A place is Vector3(how far to the side, how high, radius), all seen along the grain.


## where the next one comes to rest between two walls `wide` apart
static func drop(there: Array, r: float, wide: float) -> Vector3:
	var room := maxf(0.0, wide * 0.5 - r)
	var best := Vector3(0, INF, r)
	for i in 25:
		var x := lerpf(-room, room, i / 24.0)
		var y := r
		for o: Vector3 in there:
			var dx := absf(o.x - x)
			if dx < r + o.z - 0.0005:
				y = maxf(y, o.y + sqrt((r + o.z) * (r + o.z) - dx * dx))
		if y + absf(x) * 0.02 < best.y + absf(best.x) * 0.02 - 0.0005:
			best = Vector3(x, y, r)
	return best


## how a piece lies there: its grain along X, turned about it, a little out of line, like a hand leaves it
static func place(t: Timber, at: Vector3, number: int) -> Transform3D:
	var spin := fposmod(number * 2.39996, TAU)
	var b := Basis(Vector3.UP, 0.05 * sin(number * 1.7)) * Basis(Vector3.RIGHT, spin) * Basis(Vector3.BACK, PI / 2.0)
	return Transform3D(b, Vector3(0.018 * sin(number * 2.3), at.y, at.x))


static func radius(t: Timber) -> float:
	return (t.slim() + t.wide()) * 0.25 * (1.0 if t.how.count(0) == t.how.size() else 0.90)


## all of them in one mesh: one thing to draw
static func melt(meshes: Array, places: Array) -> ArrayMesh:
	if meshes.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in meshes.size():
		st.append_from(meshes[i], 0, places[i])
	return st.commit()
