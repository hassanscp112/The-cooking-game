class_name Pantry
extends Node3D
## What never runs out: crates full of carrots, onions, mushrooms, beef and whatever the other pieces of the kitchen bring.
## Most of what you see in a crate is only a heap for the eye. What lies on top is real: take it, and the next one comes up out of the heap.
## Put a whole one back and it is part of the heap again.
##
## The host decides when a new one comes up and tells everybody its number. A piece of the kitchen like the soup, see PARTS in core/kitchen.gd.

const FIRST := 40000                         # numbers nobody else gives away, see Kitchen.new_id()
const HALF := Vector3(0.165, 0.055, 0.137)   # half the outside of a crate
const RISES := 0.45                          # seconds until the next one lies on top
const SOON := 0.35                           # and so long after the last one was taken it sets off

## Kind, where the crate stands (x, z, degrees), and where the real ones lie on the heap: x, y, z, turned by x, y, z degrees.
## More crates come out of the part.gd of any other folder, see plugs.gd:
##   var crates := {potato = {at = Vector3(3.0, -0.35, 4), floor = 1.0, places = [[...], ...], heap = {many = [...], turn = 8.0, tip = 3.0}}}
## `floor`: how high it stands, the counter if there is nothing
const CRATES := [
	["carrot", Vector3(1.02, -0.46, 4), [[-0.035, 0.108, -0.010, 0, 14, 0], [0.050, 0.110, 0.006, 0, 172, 0]]],
	["onion", Vector3(1.385, -0.44, -5), [[-0.046, 0.098, -0.012, 14, 30, 8], [0.058, 0.100, 0.016, -10, 160, -12]]],
	["mushroom", Vector3(1.00, -0.145, -3), [[-0.056, 0.082, -0.020, 24, 20, 10], [0.030, 0.086, 0.030, -18, 150, 14]]],
	["meat", Vector3(1.375, -0.125, 6), [[0.004, 0.106, 0.004, 0, 74, 0]]],
]
## the heap under them: rows in x, rows in z, first height, how far they are apart, how much each is turned about at random
const HEAPS := {
	carrot = {many = [[6, 1, 0.034, 0.046, 0.0], [5, 1, 0.070, 0.050, 0.0]], turn = 8.0, tip = 3.0, flip = true},
	onion = {many = [[3, 2, 0.022, 0.096, 0.100], [2, 1, 0.064, 0.120, 0.0]], turn = 180.0, tip = 22.0},
	mushroom = {many = [[3, 2, 0.022, 0.094, 0.098], [2, 2, 0.048, 0.100, 0.090]], turn = 180.0, tip = 30.0},
	meat = {many = [[2, 1, 0.026, 0.142, 0.0]], turn = 6.0, tip = 2.0},
}

var kitchen: Kitchen
var crates: Array[Crate] = []
var _next := FIRST


## a crate: it stands fast, and whatever part of it you point at, you mean what lies on top
class Crate:
	extends StaticBody3D
	var kind := ""
	var places: Array[Transform3D] = []      # in the world
	var ids: Array[int] = []                 # what lies there
	var gone: Array[float] = []              # seconds since it was taken
	var kitchen: Kitchen

	func gives(p: Vector3) -> Item:
		var best: Item = null
		for id in ids:
			var it := kitchen.thing(id)
			if it and it.shelved and (best == null or it.global_position.distance_to(p) < best.global_position.distance_to(p)):
				best = it
		return best

	## inside of it, a little above its rim too
	func over(p: Vector3) -> bool:
		var q := global_transform.affine_inverse() * p
		return absf(q.x) < HALF.x and absf(q.z) < HALF.z and q.y > 0.0 and q.y < 0.24


## every crate there is: [kind, place, what lies on top, heap, floor]
static func lines() -> Array:
	var out := CRATES.map(func(c: Array) -> Array: return c + [HEAPS[c[0]], Kitchen.TOP])
	var more := Plugs.lines("crates")
	for kind: String in more:
		var c: Dictionary = more[kind]
		out.append([kind, c.at, c.places, c.heap, c.get("floor", Kitchen.TOP)])
	return out


func _ready() -> void:
	var wood := Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.25, 1.02, 0.80))
	var box := _build()
	for c: Array in lines():
		var b := Crate.new()
		b.name = "Crate_" + str(c[0])
		b.kitchen = kitchen
		b.kind = c[0]
		b.collision_layer = 1
		b.collision_mask = 0
		b.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(c[1].z)), Vector3(c[1].x, c[4], c[1].y))
		add_child(b)
		var m := MeshInstance3D.new()
		m.mesh = box
		m.material_override = wood
		b.add_child(m)
		_solid(b)
		b.add_child(_heap(c[0], c[3]))
		for p: Array in c[2]:
			b.places.append(b.transform * Transform3D(Basis.from_euler(Vector3(p[3], p[4], p[5]) * PI / 180.0), Vector3(p[0], p[1], p[2])))
			b.ids.append(-1)
			b.gone.append(0.0)
		crates.append(b)
	_stock_all()


func _stock_all() -> void:
	for n in crates.size():
		for i in crates[n].places.size():
			if kitchen.thing(crates[n].ids[i]) == null or not kitchen.thing(crates[n].ids[i]).shelved:
				_put(n, i, _next, false)
				_next += 1


# ------------------------------------------------------------ the host

func _physics_process(dt: float) -> void:
	if not kitchen.host():
		return
	for n in crates.size():
		var c := crates[n]
		for i in c.ids.size():
			var it := kitchen.thing(c.ids[i])
			if it and it.shelved:
				c.gone[i] = 0.0
				continue
			c.gone[i] += dt
			if c.gone[i] > SOON:
				c.gone[i] = 0.0
				_say_stock.rpc(n, i, _number()) if _friends() else _say_stock(n, i, _number())
		if Engine.get_physics_frames() % maxi(20, crates.size()) == n:
			_take_back(c)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _number() -> int:
	_next = FIRST if _next > 64000 else _next + 1
	while kitchen.by_id.has(_next):
		_next += 1
	return _next


## a whole one that was laid back
func _take_back(c: Crate) -> void:
	for it in kitchen.items:
		if it.kind == c.kind and it is Food and not it.shelved and it.holders.is_empty() and it.inside == null and it.carrier == null and not it.afloat \
				and it.cuts == 0 and it.root == it.id and it.quiet > 0.3 and c.over(it.global_position):
			kitchen.vanish(it, true)
			return


@rpc("authority", "reliable", "call_local", 4)
func _say_stock(n: int, i: int, id: int) -> void:
	if n >= 0 and n < crates.size() and i >= 0 and i < crates[n].places.size() and kitchen.thing(id) == null:
		_put(n, i, id, true)


func _put(n: int, i: int, id: int, rises: bool) -> void:
	var c := crates[n]
	var it := kitchen.make(c.kind, id, c.places[i])
	it.shelve(true)
	c.ids[i] = id
	if rises:
		it.skin.position = it.global_basis.inverse() * Vector3.DOWN * 0.075
		var t := it.create_tween()
		t.tween_property(it.skin, "position", Vector3.ZERO, RISES).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play("put", c.places[i].origin, 0.25, 1.2)


# ------------------------------------------------------------ friends who come later, and starting over

func pack() -> Dictionary:
	var out := {}
	for c in crates:
		out[c.kind] = c.ids.duplicate()
	return out


func unpack(w: Dictionary) -> void:
	for c in crates:
		var ids: Array = w.get(c.kind, [])
		for i in mini(ids.size(), c.ids.size()):
			c.ids[i] = int(ids[i])
			var it := kitchen.thing(int(ids[i]))
			if it and it.global_position.distance_to(c.places[i].origin) < 0.02 and it.holders.is_empty():
				it.shelve(true)


## Everything that came out of the crates goes back into them. Only the host is asked
func tidy() -> void:
	for it in kitchen.items.duplicate():
		if it.id >= FIRST and not it.shelved and it.holders.is_empty() and it.inside == null:
			kitchen.vanish(it, true)


# ------------------------------------------------------------ how it looks

func _heap(kind: String, h: Dictionary) -> Node3D:
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind)
	var all: Array[Transform3D] = []
	var skin := Foods.whole(kind).to_mesh(Vector3.ZERO)
	var mid := skin.get_aabb().get_center() * Vector3(1, 0, 1)                  # a carrot's zero is not its middle
	for row: Array in h.many:
		for x: int in row[0]:
			for z: int in row[1]:
				var turn := deg_to_rad(r.randf_range(-h.turn, h.turn)) + (PI if h.has("flip") and r.randf() < 0.5 else 0.0)
				var tip := deg_to_rad(r.randf_range(-h.tip, h.tip))
				all.append(Transform3D(Basis(), Basis(Vector3.UP, turn) * -mid) * Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, deg_to_rad(r.randf_range(-h.tip, h.tip))),
						Vector3((x - (row[0] - 1) * 0.5) * row[3], row[2] + r.randf_range(-0.003, 0.003), (z - (row[1] - 1) * 0.5) * row[4])))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = skin
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, all[i])
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = Foods.look(kind)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


func _solid(b: Crate) -> void:
	for w: Array in [[Vector3(0, 0.036, 0), Vector3(HALF.x, 0.036, HALF.z)],                    # the heap: things lie on it
			[Vector3(HALF.x - 0.008, HALF.y, 0), Vector3(0.008, HALF.y, HALF.z)], [Vector3(-HALF.x + 0.008, HALF.y, 0), Vector3(0.008, HALF.y, HALF.z)],
			[Vector3(0, HALF.y, HALF.z - 0.008), Vector3(HALF.x, HALF.y, 0.008)], [Vector3(0, HALF.y, -HALF.z + 0.008), Vector3(HALF.x, HALF.y, 0.008)]]:
		var s := BoxShape3D.new()
		s.size = w[1] * 2.0
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = w[0]
		b.add_child(c)


## rough boards, two on every side with a gap between them, posts in the corners on the inside
static func _build() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var t := 0.009
	for y: Array in [[0.029, 0.021], [0.083, 0.024]]:                                          # height, half width of the board
		for s: float in [-1.0, 1.0]:
			_board(st, r, Vector3(0, y[0], s * (HALF.z - t * 0.5)), Vector3(HALF.x + 0.004, y[1], t * 0.5), 0)
			_board(st, r, Vector3(s * (HALF.x - t * 0.5), y[0] + 0.002, 0), Vector3(t * 0.5, y[1], HALF.z - t - 0.001), 2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_board(st, r, Vector3(x * (HALF.x - t - 0.010), 0.056, z * (HALF.z - t - 0.010)), Vector3(0.010, 0.056, 0.010), 1)
	_board(st, r, Vector3(0, 0.010, 0), Vector3(HALF.x - t, 0.006, HALF.z - t), 0)
	return st.commit()


## one board. `long`: which way its grain runs
static func _board(st: SurfaceTool, r: RandomNumberGenerator, at: Vector3, half: Vector3, long: int) -> void:
	var b := Basis.from_euler(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * 0.010)
	var from := Vector2(r.randf(), r.randf())
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			if v == long or u != long and half[u] > half[v]:
				var k := u
				u = v
				v = k
			var c := []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := n * half
				p[u] = q.x * half[u]
				p[v] = q.y * half[v]
				c.append([at + b * p, from + Vector2(p[v], p[u]) / 0.34])
			var turned: bool = (c[1][0] - c[0][0]).cross(c[2][0] - c[0][0]).dot(b * n) > 0.0
			for i: int in ([0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]):
				st.set_normal(b * n)
				st.set_uv(c[i][1])
				st.add_vertex(c[i][0])
