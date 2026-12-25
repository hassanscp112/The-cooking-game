class_name Bite
## A bite through a whole pile: one cut with the marks of teeth, the same for every piece of it. What was beyond it is pushed back onto it,
## so no new corners are needed. The lowest piece is bitten by travelers/ware.gd, and this follows it exactly.

var from := Vector3.ZERO         # in the space of whatever is bitten: where the mouth began
var way := Vector3.BACK          # into it
var side := Vector3.RIGHT
var deep := -1.0
var wave := 0.0


## `it`: the lowest piece, or a thing that is eaten alone
static func of(it: Item, share: float) -> Bite:
	if not it.has_meta("shape") and not it.has_meta("ends"):
		it.set_meta("ends", ends(it))                        # of all of it: it is less after the first bite
	var s: Dictionary = it.get_meta("shape") if it.has_meta("shape") else it.get_meta("ends")
	var b := Bite.new()
	var along: Vector3 = s.to - s.from
	b.from = s.from
	b.way = along.normalized()
	b.side = b.way.cross(s.up).normalized()
	b.deep = along.length() * share
	b.wave = share * 9.0
	return b


## as Ware.shape() finds them
static func ends(it: Item) -> Dictionary:
	var box: AABB = (it.skin.get_meta("lay", it.skin.transform) as Transform3D) * it.skin.mesh.get_aabb()
	var i := box.get_longest_axis_index()
	var a := box.get_center()
	var b := a
	a[i] = box.end[i]
	b[i] = box.position[i]
	var way := (b - a).normalized()
	var up := Vector3.ZERO
	var least := INF
	for u: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:
		if absf(u.dot(way)) < 0.7 and absf(box.size.dot(u)) < least - 0.004:
			least = absf(box.size.dot(u))
			up = u
	return {from = a, to = b, up = up}


## the same seen from another space
func seen(t: Transform3D) -> Bite:
	var b := Bite.new()
	var i := t.affine_inverse()
	b.from = i * from
	b.way = (i.basis * way).normalized()
	b.side = (i.basis * side).normalized()
	b.deep = deep
	b.wave = wave
	return b


func paint(m: ShaderMaterial) -> void:
	m.set_shader_parameter("bite_from", from)
	m.set_shader_parameter("bite_way", way)
	m.set_shader_parameter("bite_side", side)
	m.set_shader_parameter("bite_deep", deep)
	m.set_shader_parameter("bite_wave", wave)


## `crumb`: what was bitten shows its inside, which lies in the lower left quarter of its picture, as after a cut
func mesh(whole: Mesh, crumb := false) -> Mesh:
	var out := ArrayMesh.new()
	var up := side.cross(way)
	for k in whole.get_surface_count():
		var a := whole.surface_get_arrays(k)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var gone := PackedByteArray()
		gone.resize(points.size())
		for i in points.size():
			var p := points[i] - from
			var t := p.dot(way)
			var to := deep + 0.014 * absf(sin(p.dot(side) * 58.0 + wave)) - 0.007
			if t < to:
				points[i] += way * (to - t)
				normals[i] = -way
				gone[i] = 1
		var own := []
		own.resize(Mesh.ARRAY_MAX)
		if crumb and a[Mesh.ARRAY_TEX_UV]:
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
			for i in range(0, idx.size(), 3):
				if gone[idx[i]] and gone[idx[i + 1]] and gone[idx[i + 2]]:
					for j in 3:
						var p := points[idx[i + j]]
						idx[i + j] = points.size()
						points.append(p)
						normals.append(-way)
						uv.append(Vector2(0.25, 0.75) + Vector2((p - from).dot(side), (p - from).dot(up)).limit_length(0.06) * 3.4)
			own[Mesh.ARRAY_TEX_UV] = uv
			own[Mesh.ARRAY_INDEX] = idx
		else:
			own[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]
			own[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		own[Mesh.ARRAY_VERTEX] = points
		own[Mesh.ARRAY_NORMAL] = normals
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, own)
		out.surface_set_material(k, whole.surface_get_material(k))
	return out
