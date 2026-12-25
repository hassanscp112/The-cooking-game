class_name PestleCoat
extends MeshInstance3D
## What sticks to a pestle or a spoon: the same skin as the tool's own end, and out of it the paste grows in lumps.
## Nothing of it is ever counted, it is only seen. It hangs on the tool's own skin.

const ENDS := {stone_pestle = [0.058, 0.0036], mixing_spoon = [0.052, 0.0030]}      # so far up it sticks, and so thick at most, metres
static var _skins := {}                                       # kind of tool -> its mesh

var amount := 0.0
var _want := 0.0
var _tone := Color.WHITE
var _goal := Color.WHITE
var _idle := 0.0


## the coat of this tool, made when it first gets dirty
static func of(it: Item) -> PestleCoat:
	var c := it.skin.get_node_or_null("PestleCoat") as PestleCoat
	if c == null and ENDS.has(it.kind):
		c = PestleCoat.new()
		c.name = "PestleCoat"
		c.mesh = _skin_of(it)
		c.material_override = ShaderMaterial.new()
		c.material_override.shader = preload("res://mortar/coat.gdshader")
		c.material_override.set_shader_parameter("thick", ENDS[it.kind][1])
		c.material_override.set_shader_parameter("skins", preload("res://mortar/art/skins.png"))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.visible = false
		it.skin.add_child(c)
	return c


## the tool was in something of this colour. goal: 0 to 1, how much of it would stick in the end
func dirty(c: Color, goal: float, much: float) -> void:
	if amount < 0.02 and _want < 0.02:
		_tone = c
	_goal = _goal.lerp(c, clampf(much * 4.0, 0.0, 1.0)) if _want > 0.02 else c
	_want = move_toward(_want, goal, much) if goal > _want else lerpf(_want, goal, much * 0.3)
	_idle = 0.0
	set_process(true)


func rinse() -> void:
	_want = 0.0
	set_process(true)


func is_dirty() -> bool:
	return _want > 0.0


func pack() -> Array:
	return [_want, _goal]


func unpack(w: Array) -> void:
	_want = clampf(float(w[0]), 0.0, 1.0)
	_goal = w[1]
	_tone = _goal
	amount = _want
	_dress()


func _process(dt: float) -> void:
	_idle += dt
	if _idle > 40.0:                                          # it dries, and most of it falls off
		_want = move_toward(_want, minf(_want, 0.30), dt * 0.01)
	amount = lerpf(amount, _want, 1.0 - exp(-8.0 * dt))
	_tone = _tone.lerp(_goal, 1.0 - exp(-6.0 * dt))
	_dress()
	if absf(amount - _want) < 0.002 and (_idle > 90.0 or _want == 0.0):
		amount = _want
		_dress()
		set_process(false)


func _dress() -> void:
	visible = amount > 0.02
	material_override.set_shader_parameter("amount", amount)
	material_override.set_shader_parameter("tone", _tone)


## the end of the tool's own mesh, without seams, twice as fine. In its colour: how early paste sticks here, and where it ends
static func _skin_of(it: Item) -> ArrayMesh:
	if _skins.has(it.kind):
		return _skins[it.kind]
	var far: float = ENDS[it.kind][0]
	var a := it.skin.mesh.surface_get_arrays(0)
	var from: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var at := {}                                              # place -> its number
	var p := PackedVector3Array()
	var three := PackedInt32Array()
	var number := func(v: Vector3) -> int:
		var k := Vector3i((v * 20000.0).round())
		if not at.has(k):
			at[k] = p.size()
			p.append(v)
		return at[k]
	for t in range(0, all.size(), 3):
		var c := [from[all[t]], from[all[t + 1]], from[all[t + 2]]]
		if minf(c[0].z, minf(c[1].z, c[2].z)) < far:
			for v: Vector3 in c:
				three.append(number.call(v))
	for turn in 3:                                            # every long edge gets a corner in its middle
		var out := PackedInt32Array()
		for t in range(0, three.size(), 3):
			var i := [three[t], three[t + 1], three[t + 2]]
			var m := []
			for k in 3:
				var u: Vector3 = p[i[k]]
				var w: Vector3 = p[i[(k + 1) % 3]]
				m.append(number.call((u + w) * 0.5) if u.distance_to(w) > 0.0085 else -1)
			var ring := []
			for k in 3:
				ring.append(i[k])
				if m[k] >= 0:
					ring.append(m[k])
			match ring.size():
				3:
					out.append_array(ring)
				6:
					out.append_array([i[0], m[0], m[2], m[0], i[1], m[1], m[2], m[1], i[2], m[0], m[1], m[2]])
				_:                                           # a fan from a new corner, or from the one the rest can be seen from
					var k0 := 0
					for k in ring.size():
						if ring[k] in m and (ring.size() == 4 or not ring[(k + ring.size() - 2) % ring.size()] in m or true):
							k0 = k
							break
					for k in range(1, ring.size() - 1):
						out.append_array([ring[k0], ring[(k0 + k) % ring.size()], ring[(k0 + k + 1) % ring.size()]])
		three = out
	var n := PackedVector3Array()
	n.resize(p.size())
	for t in range(0, three.size(), 3):
		var f := (p[three[t + 2]] - p[three[t]]).cross(p[three[t + 1]] - p[three[t]])
		for k in 3:
			n[three[t + k]] += f
	var say := PackedColorArray()
	for i in p.size():
		n[i] = n[i].normalized()
		var q := p[i] * 95.0
		var lump := 0.5 + 0.5 * sin(q.x * 1.7 + 1.3 * sin(q.z * 1.1 + 0.7)) * sin(q.y * 1.9 + 1.1 * sin(q.x * 0.9 + 2.0)) + 0.35 * sin(q.z * 2.3 + q.x * 1.3)
		var end := 1.0 - smoothstep(far * 0.55, far, p[i].z + 0.006 * sin(atan2(p[i].x, p[i].y) * 3.0))
		say.append(Color(clampf(lump, 0.0, 1.0), end, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = say
	arr[Mesh.ARRAY_INDEX] = three
	var mesh_ := ArrayMesh.new()
	mesh_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_skins[it.kind] = mesh_
	return mesh_
