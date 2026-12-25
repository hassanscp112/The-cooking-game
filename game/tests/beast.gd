extends RefCounted
## A stand-in for a whole animal, so that the cleaver can be tried without one: a big lump of beef with four legs on it. Tests only.
## The real ones are made where the roasting is made, and call the same things: Food.sit_on(), Cuts.off_body, traits `joint` and `bone`.

const BODY := 6900               # its number, the legs have the next four
const LINE := [0.056, 0.066, 0.072, 0.070, 0.062, 0.053, 0.044, 0.036, 0.030, 0.027, 0.026, 0.028]      # how thick a leg is, from the joint on
const LONG := 0.36


static func register() -> void:
	if Foods.ALL.has("limb"):
		return
	var t: Dictionary = Foods.ALL.meat.duplicate()
	t.joint = {at = Vector3.ZERO, out = Vector3(0, 0, 1)}
	t.bone = [Vector3(0, 0, 0.01), Vector3(0, 0, LONG - 0.01)]
	Foods.ALL["limb"] = t
	var c: Dictionary = Cards.all.meat.duplicate(true)
	c.mass = 2.2
	c.solid = [{bar = Vector3(0, 0, 0.06), to = Vector3(0, 0, 0.12), r = 0.062}, {bar = Vector3(0, 0, 0.12), to = Vector3(0, 0, LONG - 0.03), r = 0.034}]
	c.grips = [{bar = Vector3(0, 0, LONG - 0.02), to = Vector3(0, 0, LONG - 0.12), r = 0.027, back = Vector3(0, 1, 0), diag = 10.0}]
	Cards.all["limb"] = c
	var b: Dictionary = Cards.all.meat.duplicate(true)
	b.erase("food")
	b.file = Cards.FOOD
	b.paint = "res://assets/food/meat.png"
	b.mass = 14.0
	b.solid = [{box = Vector3(0, 0.10, 0), half = Vector3(0.10, 0.09, 0.20)}]
	b.grips = [{edge = Vector2(0.10, 0.20), y = 0.10}]
	b.erase("goes_in")
	Cards.all["beast"] = b
	Foods._whole["limb"] = _leg()
	var spine := PackedVector3Array()
	for i in 16:
		spine.append(Vector3(0, 0, _wide(i / 15.0)))
	var m := Foods.look("meat")
	m.set_shader_parameter("spine", spine)
	m.set_shader_parameter("ends", Vector2(0, LONG))
	Foods._look["limb"] = m


static func _wide(t: float) -> float:
	var s := t * (LINE.size() - 1)
	var i := mini(int(s), LINE.size() - 2)
	return lerpf(LINE[i], LINE[i + 1], s - i)


static func _leg() -> Lump:
	const ROUND := 14
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for i in LINE.size():
		for k in ROUND + 1:
			var a := TAU * (k % ROUND) / ROUND                  # the seam has to close to the last digit, or a cut leaves a hole
			p.append(Vector3(cos(a) * LINE[i], sin(a) * LINE[i], LONG * i / (LINE.size() - 1)))
			n.append(Vector3(cos(a), sin(a), 0))
			uv.append(Vector2(0.05 + 0.4 * k / ROUND, 0.05 + 0.4 * i / (LINE.size() - 1)))
	for i in LINE.size() - 1:
		for k in ROUND:
			var a := i * (ROUND + 1) + k
			var b := a + ROUND + 1
			t.append_array([a, b, a + 1, a + 1, b, b + 1])
	for e: int in [0, LINE.size() - 1]:
		var at := p.size()
		var z := LONG * e / (LINE.size() - 1)
		var out := Vector3(0, 0, -1.0 if e == 0 else 1.0)
		p.append(Vector3(0, 0, z))
		n.append(out)
		uv.append(Vector2(0.25, 0.25))
		for k in ROUND + 1:
			p.append(p[e * (ROUND + 1) + k])
			n.append(out)
			uv.append(Vector2(0.25, 0.25) + Vector2.from_angle(TAU * k / ROUND) * 0.1)
		for k in ROUND:
			t.append_array([at, at + 1 + k, at + 2 + k] if e == 0 else [at, at + 2 + k, at + 1 + k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return Lump.from_mesh(m)


## where each leg sits on the body: its joint, and which way it goes from there
static func place(i: int) -> Transform3D:
	var way := Vector3([1, 1, -1, -1][i], 0.0, [0.35, -0.35, 0.35, -0.35][i]).normalized()
	return Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), Vector3([0.09, 0.09, -0.09, -0.09][i], 0.075, [0.12, -0.12, 0.12, -0.12][i]))


static func bring(k: Kitchen, at: Transform3D) -> Item:
	register()
	var body := k.make("beast", BODY, at)
	body.skin.scale = Vector3(1.6, 1.9, 2.4)
	body.shelve(true)
	for i in 4:
		var leg := k.make("limb", BODY + 1 + i, at * place(i)) as Food
		leg.sit_on(body, place(i))
	return body
