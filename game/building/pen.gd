class_name HousePen
extends RefCounted
## Collects the corners and faces of one lump of a house and makes a shape of them. What the numbers on a corner mean: part.gdshaderinc and the paints.
var at := PackedVector3Array()
var side := PackedVector3Array()
var uv := PackedVector2Array()
var when := PackedVector2Array()                             # when it came, its turn in the building order
var tint := PackedColorArray()
var faces := PackedInt32Array()
var now := Vector2(-100.0, 0.0)                              # the `when` of what is being made
var flip := false                                            # drawn in a mirrored place: the faces turn round


func dot(p: Vector3, n: Vector3, t: Vector2, c: Color) -> void:
	at.append(p)
	side.append(n)
	uv.append(t)
	when.append(now)
	tint.append(c)


## a face with four corners, seen from outside: bottom left, bottom right, top right, top left
func quad(a: int, b: int, c: int, d: int) -> void:
	if flip:
		faces.append_array([a, c, d, a, b, c])
	else:
		faces.append_array([a, d, c, a, c, b])


func three(a: int, b: int, c: int) -> void:
	if flip:
		faces.append_array([a, b, c])
	else:
		faces.append_array([a, c, b])


## rows of corners set before, each `wide` long, the next row above the last
func net(first: int, wide: int, rows: int) -> void:
	for r in rows - 1:
		for i in wide - 1:
			var a := first + r * wide + i
			quad(a, a + 1, a + wide + 1, a + wide)


## lets the faces since then say which way their corners look
func smoothed(first_dot: int, first_face: int) -> void:
	for i in range(first_dot, side.size()):
		side[i] = Vector3.ZERO
	for i in range(first_face, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var n := (at[c] - at[a]).cross(at[b] - at[a])
		side[a] += n
		side[b] += n
		side[c] += n
	for i in range(first_dot, side.size()):
		side[i] = side[i].normalized()


func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = side
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = when
	a[Mesh.ARRAY_COLOR] = tint
	a[Mesh.ARRAY_INDEX] = faces
	return a
