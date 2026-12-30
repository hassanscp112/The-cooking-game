class_name Peeling
extends Node3D
## The burnt skin comes off a vegetable in strips, five of them, and last its hat with what is left round its neck. Under it is the soft inside,
## a food of its own (`peels` in its line, see cutting/foods.gd). A child of the Mortars.
## show_off(food, far): so far everybody sees it, 0 to WHOLE; from there on it is the other food.

const STRIPS := 5
const WHOLE := 6.0               # five strips and the hat
const BLACK := 0.45              # so much of its skin has to be burnt
const SOFT := 0.80               # and so done it has to be
const BOW := 24.0                # how the strip winds back while it is pulled, radians a metre
const TELL := 0.08
const FULL := 1.16               # the soft inside is so much higher as long as it is in its skin
const LIES := 7.0                # seconds that strips lie about

var kitchen: Kitchen
var views := {}                  # number -> View
var _rest: Array[Dictionary] = []      # strips that fell
var _told := 0.0


## what one sees of a half peeled one. It hangs on the food and stands in for its own shape
class View:
	extends Node3D
	var food: Food
	var far := 0.0
	var roll := 0.0:               # the hand on its stem turns it round itself
		set(v):
			roll = v
			var b := Basis(Vector3.BACK, v)
			var c := food.heart()
			transform = Transform3D(b, c - b * c)
	var from := 0.0                # along its line: where a strip begins, and where it tears off
	var to := 0.0
	var strips: Array[MeshInstance3D] = []
	var out: Array[Vector3] = []   # which way each one looks
	var begins: Array[Vector3] = []      # the middle of its free end
	var hat := MeshInstance3D.new()
	var flesh := MeshInstance3D.new()

	func _init(f: Food) -> void:
		food = f
		var inside: String = f.traits.peels
		var shape: Dictionary = Plugs.lines("shapes")[f.kind]
		var spine := PackedVector3Array(shape.spine)
		from = shape.from
		to = lerpf(shape.from, shape.to, 0.80)
		flesh.mesh = Foods.skin(inside)
		var m := Foods.look(inside)
		m.set_shader_parameter("cooked", 1.0)
		m.set_shader_parameter("wet", 0.5)
		flesh.material_override = m
		add_child(flesh)
		var skin: ShaderMaterial = f.skin.material_override
		var l := f.lump
		var parts: Array[PackedInt32Array] = []
		for i in STRIPS + 1:
			parts.append(PackedInt32Array())
			out.append(Vector3.ZERO)
			begins.append(Vector3.ZERO)
		for i in range(0, l.t.size(), 3):
			var c := (l.p[l.t[i]] + l.p[l.t[i + 1]] + l.p[l.t[i + 2]]) / 3.0
			var u := (l.uv[l.t[i]] + l.uv[l.t[i + 1]] + l.uv[l.t[i + 2]]) / 3.0
			var k := STRIPS
			if c.z < to + 0.006 * sin(c.x * 400.0 + c.y * 300.0) and not (u.x > 0.5 and u.y > 0.5):
				var s := _at(spine, shape, c.z)
				k = int(fposmod(atan2(c.y - s.y, c.x - s.x) + PI * 0.5 + PI / STRIPS, TAU) / TAU * STRIPS) % STRIPS
			parts[k].append_array([l.t[i], l.t[i + 1], l.t[i + 2]])
		for k in STRIPS:
			var a := (k + 0.0) * TAU / STRIPS - PI * 0.5
			out[k] = Vector3(cos(a), sin(a), 0.0)
			var s := _at(spine, shape, from + 0.012)
			begins[k] = Vector3(s.x, s.y, from) + out[k] * s.z * 0.55
			var one := MeshInstance3D.new()
			one.mesh = _strip(l, parts[k], f.mid)
			var bare := m.duplicate() as ShaderMaterial         # the back of the skin: brown, and some of the soft inside sticks to it
			bare.set_shader_parameter("coat", Color(0.25, 0.17, 0.10, 0.66))
			bare.set_shader_parameter("sinks", 0.0)
			one.set_surface_override_material(0, skin.duplicate())
			one.set_surface_override_material(1, bare)
			for i in 2:
				var w := one.get_surface_override_material(i) as ShaderMaterial
				var side := _at(spine, shape, lerpf(from, to, 0.5))
				w.set_shader_parameter("blade", Vector4(out[k].x, out[k].y, 0.0, out[k].dot(side) + side.z))
				w.set_shader_parameter("edge", Vector4(0, 0, -1, -from))
				if i == 0:
					w.set_shader_parameter("sinks", 0.0045)      # the soft inside must not look through it
			strips.append(one)
			add_child(one)
		hat.mesh = _strip(l, parts[STRIPS], f.mid)
		hat.set_surface_override_material(0, skin.duplicate())
		hat.set_surface_override_material(1, m.duplicate())
		add_child(hat)
		for q: MeshInstance3D in strips + [hat, flesh] as Array[MeshInstance3D]:
			q.layers = f.skin.layers
			q.cast_shadow = f.skin.cast_shadow

	static func _at(spine: PackedVector3Array, shape: Dictionary, z: float) -> Vector3:
		var t := clampf((z - float(shape.from)) / (float(shape.to) - float(shape.from)), 0.0, 1.0) * (spine.size() - 1)
		var i := mini(int(t), spine.size() - 2)
		return spine[i].lerp(spine[i + 1], t - i)

	## a piece of the skin with two sides
	static func _strip(l: Lump, t: PackedInt32Array, mid: Vector3) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for side in 2:
			var p := PackedVector3Array()
			var n := PackedVector3Array()
			var uv := PackedVector2Array()
			var ix := PackedInt32Array()
			var had := {}
			for i in range(0, t.size(), 3):
				for j: int in ([0, 2, 1] if side == 0 else [0, 1, 2]):
					var v := t[i + j]
					if not had.has(v):
						had[v] = p.size()
						p.append(l.p[v] - mid - (l.n[v] * 0.0012 if side else Vector3.ZERO))
						n.append(-l.n[v] if side else l.n[v])
						uv.append(l.uv[v] * Vector2(1.0, 0.92) if side else l.uv[v])
					ix.append(had[v])
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = p
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_INDEX] = ix
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return mesh

	## how far one strip is off, 0 to 1
	func off(k: int) -> float:
		return clampf(far - k, 0.0, 1.0)

	func edge(k: int) -> float:
		return lerpf(from + 0.004, to, off(k))

	func set_far(v: float) -> void:
		far = v
		for k in STRIPS:
			var s := off(k)
			strips[k].visible = s < 1.0
			for i in 2:
				var w := strips[k].get_surface_override_material(i) as ShaderMaterial
				w.set_shader_parameter("limp", BOW if s > 0.0 else 0.0)
				w.set_shader_parameter("edge", Vector4(0, 0, -1, -edge(k)))
		var s := off(STRIPS)
		hat.position = Vector3(0.004, 0.010, 0.085) * s * s
		hat.visible = s < 1.0
		var free := clampf(far / STRIPS, 0.0, 1.0)            # as long as it is in its skin it can't lie down flat
		var high := lerpf(FULL, 1.0, free * free)
		var form := Vector3(lerpf(0.88, 1.0, free * free), high, 1.0)
		flesh.transform = Transform3D(Basis.from_scale(form), Vector3(0, 0.0082, 0) * (1.0 - free) - food.mid * form)
		flesh.visible = far > 0.0

	## where the free end of a strip is now, and which way its edge runs, in my own space
	func end_of(k: int) -> Transform3D:
		var up := maxf(edge(k) - from, 0.0)
		var w: Vector4 = (strips[k].get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("blade")
		var q := begins[k]
		var o := out[k].dot(q) - w.w
		var a := up * BOW
		q += Vector3(0, 0, -1) * (sin(a) / BOW - o * sin(a) - up) + out[k] * ((1.0 - cos(a)) / BOW + o * cos(a) - o)
		var along := Vector3(0, 0, -1).cross(out[k])
		return Transform3D(Basis(along, out[k], along.cross(out[k])), q - food.mid)


func _ready() -> void:
	name = "Peeling"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_listen.call_deferred()


func _listen() -> void:
	var cuts := kitchen.get_node_or_null("Cuts")
	if cuts:
		cuts.turned.connect(func(food: Food) -> void: _forget(food.id))


func _cinders() -> Cinders:
	return get_parent().get_node("Cinders")


## Is its skin black enough to come off, and is it soft inside?
func can(it: Item) -> bool:
	var food := it as Food
	if food == null or not food.traits.has("peels") or food.cuts > 0 or food.root != food.id or food.form != Basis() or food.ops:
		return false
	if views.has(food.id):
		return true
	var all := Morsels.at(kitchen)
	return all != null and all.of(food).done >= SOFT and _cinders().black(food) >= BLACK


func far_of(food: Item) -> float:
	return views[food.id].far if views.has(food.id) else 0.0


func view_of(food: Food) -> View:
	if not views.has(food.id):
		var v := View.new(food)
		views[food.id] = v
		food.add_child(v)
		food.skin.visible = false
		v.set_far(0.0)
	return views[food.id]


## whoever does it calls it all the time
func show_off(food: Food, far: float, roll := 0.0) -> void:
	_show(food, far, true)
	view_of(food).roll = roll
	var now := Time.get_ticks_msec() * 0.001
	if _friends() and (now - _told > TELL or far >= WHOLE):
		_told = now
		_say.rpc(food.id, far, roll)
	if far >= WHOLE:
		kitchen.get_node("Cuts").turn_into(food, food.traits.peels)
		if kitchen.host():
			_clean(food)
		else:
			_please_clean.rpc_id(1, food.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say(id: int, far: float, roll: float) -> void:
	var food := kitchen.thing(id) as Food
	if food and food.traits.has("peels") and food.cuts == 0 and is_finite(far) and is_finite(roll):
		_show(food, clampf(far, 0.0, WHOLE), true)
		view_of(food).roll = roll


@rpc("any_peer", "reliable", "call_remote", 4)
func _please_clean(id: int) -> void:
	var food := kitchen.thing(id) as Food
	if kitchen.host() and food:
		_clean(food)


## no coal is left on it
func _clean(food: Food) -> void:
	var all := Morsels.at(kitchen)
	if all:
		all.tell(food, {brown = 0.0, black = 0.0, done = clampf(all.of(food).done, 0.9, 1.2)})


func _show(food: Food, far: float, falls: bool) -> void:
	var v := view_of(food)
	far = maxf(far, v.far)
	for k in STRIPS + 1:
		if v.far < k + 1.0 and far >= k + 1.0 and falls and food.is_inside_tree():
			_drop(food, v, k)
	v.set_far(far)


func _forget(id: int) -> void:
	if views.has(id):
		var v: Variant = views[id]
		views.erase(id)
		if is_instance_valid(v):
			for o: MeshInstance3D in v.strips + [v.hat] as Array[MeshInstance3D]:
				_bare(o)
			v.queue_free()


## the engine complains if a body goes together with a look of its own: first the look
static func _bare(o: MeshInstance3D) -> void:
	for i in 2:
		o.set_surface_override_material(i, null)


# ---------------------------------------------------------------- what is off falls beside it and lies there for a while

func _drop(food: Food, v: View, k: int) -> void:
	var one: MeshInstance3D = v.strips[k] if k < STRIPS else v.hat
	var n := MeshInstance3D.new()
	n.mesh = one.mesh
	for i in 2:
		n.set_surface_override_material(i, one.get_surface_override_material(i).duplicate())
	n.layers = one.layers
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	var whole := food.drawn() * v.transform
	var at := whole * one.transform
	n.global_transform = at
	var o: Vector3 = v.out[k] if k < STRIPS else Vector3.UP
	var yaw := atan2(food.global_basis.z.x, food.global_basis.z.z) + (randf_range(-0.30, 0.30) if k < STRIPS else randf() * TAU)      # side by side, never one across the other
	var c := Vector3(0, 0.035, lerpf(v.from, v.to, 0.55)) + o * 0.03 if k < STRIPS else Vector3(0.006, 0.030, 0.075)
	var from := whole * (c - food.mid)
	var side: Vector3 = food.global_basis.x * float([0.045, -0.050, 0.088, -0.095, 0.130, -0.14][k]) * randf_range(0.92, 1.08) - food.global_basis.z * randf_range(-0.03, 0.04)
	side.y = 0.0
	var lands := from + side
	var t := kitchen.table_at(Vector2(from.x, from.z))
	var mid := t.out(Vector2.ZERO)
	for i in 8:                                              # not over the edge
		if t.gap(Vector2(lands.x, lands.z) + (Vector2(lands.x, lands.z) - mid).normalized() * 0.10) > 0.0:
			lands += Vector3(mid.x - lands.x, 0.0, mid.y - lands.z).normalized() * 0.03
	if k == STRIPS:
		lands = _free_place(food, t, lands)
	lands.y = kitchen.top_at(Vector2(lands.x, lands.z)) + (0.014 if k < STRIPS else 0.016)
	var up := Vector3.DOWN if k % 3 == 1 else Vector3.UP      # most of them lie with their black side up
	var along := Vector3(sin(yaw), 0.0, cos(yaw))
	var turned := Basis(up, along, up.cross(along)) * Basis(o, Vector3.BACK, o.cross(Vector3.BACK)).transposed()
	_rest.append({node = n, t = 0.0, from = at, mid = c - food.mid, at = from, to = lands, turn = turned, strip = k < STRIPS})
	while _rest.size() > 14:
		_bare(_rest[0].node)
		(_rest[0].node as Node).queue_free()
		_rest.remove_at(0)
	Sfx.play("peel", from, 0.5, randf_range(0.92, 1.1))


## the stalk lies by itself: across a strip of skin it would look like something else
func _free_place(food: Food, t: Table, otherwise: Vector3) -> Vector3:
	var best := 0.0
	var out := otherwise
	var mid := t.out(Vector2.ZERO)
	for far: float in [0.15, 0.20, 0.25]:
		for i in 12:
			var q := food.global_position + Vector3(far, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 12.0)
			q.y = otherwise.y
			var flat := Vector2(q.x, q.z)
			if t.gap(flat + (flat - mid).normalized() * 0.05) > 0.0:
				continue
			var free := 0.11
			for r: Dictionary in _rest:
				var half: Vector3 = (r.turn as Basis) * Vector3.BACK * (0.085 if r.strip else 0.0)
				half.y = 0.0
				var at := Vector3(r.to.x, q.y, r.to.z)
				free = minf(free, Geometry3D.get_closest_point_to_segment(q, at - half, at + half).distance_to(q) - 0.02)
			for o in kitchen.items:
				if o != food and o.is_inside_tree() and o.skin.mesh and o.global_position.distance_to(q) < 0.4:
					var its := o.global_transform * o.skin.mesh.get_aabb().get_center()
					free = minf(free, Vector2(its.x, its.z).distance_to(flat) - o.wide())
			if free > best + 0.004:
				best = free
				out = q
	return out


func _process(dt: float) -> void:
	for r: Dictionary in _rest.duplicate():
		r.t += dt
		var n: MeshInstance3D = r.node
		if r.t > LIES:
			_rest.erase(r)
			_bare(n)
			n.queue_free()
			continue
		if r.t > 0.6 and r.t < LIES - 0.5:
			continue
		var s := clampf(r.t / 0.38, 0.0, 1.0)
		var p: Vector3 = (r.at as Vector3).lerp(r.to, s)
		p.y = lerpf(r.at.y, r.to.y, s * s) + 0.03 * s * (1.0 - s)
		var b := Basis(((r.from as Transform3D).basis.orthonormalized().get_rotation_quaternion()).slerp((r.turn as Basis).get_rotation_quaternion(), smoothstep(0.0, 1.0, s)))
		b = b.scaled(Vector3.ONE * smoothstep(0.0, 0.5, LIES - r.t))
		n.global_transform = Transform3D(b, p - b * r.mid)
		if r.strip:
			for i in 2:
				(n.get_surface_override_material(i) as ShaderMaterial).set_shader_parameter("limp", lerpf(BOW, 6.0, s))


# ---------------------------------------------------------------- friends

func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func pack() -> Dictionary:
	var out := {}
	for id: int in views:
		out[id] = views[id].far
	return out


func unpack(w: Dictionary) -> void:
	wipe()
	for id: int in w:
		var food := kitchen.thing(id) as Food
		if food and food.traits.has("peels"):
			_show(food, w[id], false)


func wipe() -> void:
	for id: int in views.keys():
		var food := kitchen.thing(id) as Food
		_forget(id)
		if food:
			food.skin.visible = true
	for r in _rest:
		r.node.queue_free()
	_rest.clear()
