class_name Garnish
extends Node3D
## Onion with sumac and pickles on a fish and around it on the tray, strewn there by hand out of their bowls (strew/strew.gd lets them fall).
## Every piece keeps the place it fell on and goes along with what it lies on; tip that and they slide off. Whoever eats takes the nearest ones along.
##
## A child of Seafood. Whoever strews says where they lie, everybody lays them down alike.

const MOST := 70                         # pieces on one thing
const KINDS := {onion_sumac = ["Onion"], pickles = ["Turnip", "Cucumber", "Turnip"]}
const MODELS: Array[String] = ["Onion", "Turnip", "Cucumber"]
const A_GRAM := 1.3                      # pieces
const OVAL := Vector2(0.235, 0.155)      # where the tray is flat

var kitchen: Kitchen
var sea: Seafood
var lies := {}                           # number of a fish or a tray -> [[model, place on it], ...]
var _falling := []                       # [model, place, speed, spin, age]
var _draws: Array[MultiMeshInstance3D] = []
var _due := 0.0
var _last := {}                          # number -> where that thing was when they were drawn
var _changed := true


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for part in MODELS:
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.mesh = Seafood._mesh(part)
		m.material_override = Paint.mat(Seafood.SHEET)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-8, -0.5, -8), Vector3(16, 4, 20))
		m.visible = false
		add_child(m)
		_draws.append(m)


static func is_tray(it: Item) -> bool:
	return it != null and it.kind == "fish_tray"


## may it be strewn there? On a fish only while it lies
func takes(on: Item, what: String) -> bool:
	return KINDS.has(what) and on.global_basis.y.y > 0.8 and (is_tray(on) or on is Carp and (on as Carp).opened())


func strewn(on: Item, what: String, grams: float, place: Vector3) -> void:
	_due += grams * A_GRAM
	var all := PackedFloat32Array()
	var who: Item = on
	while _due >= 1.0:
		_due -= 1.0
		var a := randf() * TAU
		var p := place + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * 0.058
		var c := sea.sauces.under(p + Vector3.UP * 0.05)
		if c and c != who and c.opened():
			_tell(who, what, all)
			all = PackedFloat32Array()
			who = c
		var q := who.global_transform.affine_inverse() * p
		all.append_array([q.x, q.z, randf() * TAU])
	_tell(who, what, all)
	var eaten := who as Carp
	if eaten == null:                                         # beside the fish it is eaten with the fish
		for it in kitchen.items:
			if it is Carp and (it as Carp).opened() and Vector2(it.global_position.x - place.x, it.global_position.z - place.z).length() < 0.35 and absf(it.global_position.y - place.y) < 0.1:
				eaten = it
	if eaten and Morsels.at(kitchen):
		Morsels.at(kitchen).season(eaten, Flavour.of(what, grams))


func _tell(on: Item, what: String, all: PackedFloat32Array) -> void:
	if all.is_empty():
		return
	_lay(on.id, what, all)
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_say_lay.rpc(on.id, what, all)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_lay(id: int, what: String, all: PackedFloat32Array) -> void:
	if KINDS.has(what) and all.size() < 200 and Array(all).all(func(x: float) -> bool: return is_finite(x)):
		_lay(id, what, all)


## x, z on it, turned by
func _lay(id: int, what: String, all: PackedFloat32Array) -> void:
	var on := kitchen.thing(id)
	if on == null:
		return
	var here: Array = lies.get_or_add(id, [])
	for i in range(0, all.size() - 2, 3):
		if here.size() >= MOST:
			return
		var q := Vector2(all[i], all[i + 1])
		var up := Vector3.UP
		var p: Vector3
		if on is Carp:
			var c := on as Carp
			var f := c.flat_place(c.global_transform * Vector3(q.x, 0.03, q.y))
			f = Vector2(clampf(f.x, -0.15, 0.15), clampf(f.y, 0.012, 0.30))
			if not Coat.on(f, 0.008):
				f.x *= 0.7
			p = c.flat_spot(f)
			var a := c.flat_spot(f + Vector2(0.012, 0)) - p
			var b := c.flat_spot(f + Vector2(0, 0.012)) - p
			up = a.cross(b).normalized()
			up = (up if up.y > 0.0 else -up).lerp(Vector3.UP, 0.4).normalized()
		else:
			q *= minf(1.0, 1.0 / maxf(0.001, (q / OVAL).length()))
			p = Vector3(q.x, 0.0155, q.y)
		p.y += 0.0012 * (here.size() % 4)
		var x := up.cross(Vector3.BACK).normalized()
		var model := MODELS.find(KINDS[what][here.size() % KINDS[what].size()])
		here.append([model, Transform3D(Basis(x, up, x.cross(up)) * Basis(Vector3.UP, all[i + 2]) * Basis(Vector3.RIGHT, 0.25 * sin(all[i + 2] * 5.0)), p)])
	_changed = true


## they go with the bite: what lies on it, and now and then one from beside it
func bitten(c: Carp, p: Vector2, r: float) -> void:
	var at := c.global_transform * c.flat_spot(p)
	var here: Array = lies.get(c.id, [])
	lies[c.id] = here.filter(func(g: Array) -> bool: return at.distance_to(c.global_transform * (g[1] as Transform3D).origin) > r + 0.012)
	if lies[c.id].size() == here.size():
		for id: int in lies:
			var t := kitchen.thing(id)
			if is_tray(t) and lies[id] and t.global_position.distance_to(c.global_position) < 0.25:
				lies[id].pop_front()
				break
	_changed = true


func _process(dt: float) -> void:
	var moved := _changed or not _falling.is_empty()
	for id: int in lies.keys():
		var on := kitchen.thing(id)
		if on == null or lies[id].is_empty():
			moved = moved or on == null
			lies.erase(id)
			_last.erase(id)
			continue
		var t := on.global_transform
		if t.basis.y.normalized().y < 0.72:                  # off they slide
			for g: Array in lies[id]:
				_falling.append([g[0], t * g[1], Vector3(randfn(0, 0.12), 0, randfn(0, 0.12)), Vector3(randfn(0, 5), randfn(0, 3), randfn(0, 5)), 0.0])
			lies.erase(id)
			moved = true
		elif not _last.has(id) or not (_last[id] as Transform3D).is_equal_approx(t):
			_last[id] = t
			moved = true
	if not moved:
		return
	_changed = false
	for g: Array in _falling:
		g[2] += Vector3.DOWN * 9.8 * dt
		g[1] = Transform3D(Basis.from_euler(g[3] * dt) * g[1].basis, g[1].origin + g[2] * dt)
		g[4] += dt
	_falling = _falling.filter(func(g: Array) -> bool: return g[4] < 0.6 and g[1].origin.y > 0.0)
	if _falling.is_empty():
		_changed = true                                       # once more, without them
	_draw()


func _draw() -> void:
	var all: Array[Array] = [[], [], []]
	for id: int in lies:
		var t := kitchen.thing(id).global_transform
		for g: Array in lies[id]:
			all[g[0]].append(t * (g[1] as Transform3D))
	for g: Array in _falling:
		all[g[0]].append(g[1])
	if _falling.is_empty():
		_changed = false
	for k in 3:
		var mm := _draws[k].multimesh
		if mm.instance_count < all[k].size():
			mm.instance_count = all[k].size() + 24
		mm.visible_instance_count = all[k].size()
		_draws[k].visible = not all[k].is_empty()
		for i in all[k].size():
			mm.set_instance_transform(i, all[k][i])


func pack() -> Dictionary:
	return lies


func unpack(w: Dictionary) -> void:
	lies = w.duplicate(true)
	_last.clear()
	_changed = true


func tidy() -> void:
	unpack({})
