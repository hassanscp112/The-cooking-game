class_name DolmaStation
extends Node3D
## Rice and dolma: the table behind the cart with everything on it, and the clay stove beside it. See core/plugs.gd

const FIRST := 38000             # numbers nobody else gives away
const SEAT := 0.664              # the pot stands so high on it
const BENCH_TOP := 0.72

var STOVE: Vector2                # beside the table and turned with it: the clay counter grows out of it, see game/stations/
var BENCH: Vector2
var kitchen: Kitchen
var table: Table
var stove: Table                 # a pot stands on it, so it counts as a small table
var bench: Table
var fire := 0.6                  # 0 shut .. 1 the door wide open
var _bed := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _door: MeshInstance3D
var _t := 0.0
var packs := {}                  # vessel id -> Pack: what is packed in the pot, and the cake on the tray
var flips := {}                  # pot id -> PotFlip: the tray lies on it, or it lies on the tray
var _views := {}                 # vessel id -> PackView
var _beds := {}                  # vessel id -> what other things lie on in there


func _ready() -> void:
	table = kitchen.bring_table("back_right")
	STOVE = table.out(Vector2(-1.16, 0.06))
	BENCH = table.out(Vector2(1.02, -0.03))
	stove = _small_table(STOVE, 0.16, SEAT, table.turn)
	bench = _small_table(BENCH, 0.24, BENCH_TOP, table.turn)
	_build_stove()
	_build_bench()
	_lay()


func _small_table(at: Vector2, half: float, top: float, turn: float) -> Table:
	var t := Table.new()
	t.at = at
	t.half = Vector2(half, half)
	t.top = top
	t.turn = turn
	kitchen.add_child(t)
	kitchen.tables.append(t)
	return t


## everything in its place. Numbers follow the order here: only add at the end
func _lay() -> void:
	var on := func(x: float, z: float, turn := 0.0, y := 0.0) -> Transform3D:
		var p := table.out(Vector2(x, z))
		return Transform3D(Basis(Vector3.UP, table.turn + deg_to_rad(turn)), Vector3(p.x, table.top + 0.002 + y, p.y))
	var plan := [
		["rice_sack", on.call(-0.565, -0.185, 20)],
		["scoop", on.call(-0.565, -0.185, -38, 0.262)],
		["wash_bowl", on.call(-0.225, -0.165)],
		["filling_bowl", on.call(0.115, -0.170)],
		["water_jar", on.call(0.345, -0.215, -60)],
		["veg_basket", on.call(0.565, -0.175)],
		["pot_weight", on.call(-0.580, 0.205)],
		["rib_dish", on.call(-0.580, 0.205, 0, 0.018)],
		["roll_board", on.call(-0.085, 0.185)],
		["leaf_dish", on.call(0.395, 0.170)],
		["sauce_jug", on.call(0.610, 0.180, -50)],
		["saffron_cup", on.call(-0.385, 0.010)],
		["wide_pot", Transform3D(Basis(Vector3.UP, stove.turn), Vector3(STOVE.x, SEAT + 0.002, STOVE.y))],
		["cloth_lid", Transform3D(Basis(Vector3.UP, stove.turn), Vector3(STOVE.x, SEAT + 0.154, STOVE.y))],
		["big_tray", Transform3D(Basis(Vector3.UP, bench.turn), Vector3(BENCH.x, BENCH_TOP + 0.002, BENCH.y))],
		["turner", on.call(0.500, 0.012, -90)],
	]
	for i in plan.size():
		kitchen.make(plan[i][0], FIRST + i, plan[i][1])


func _build_stove() -> void:
	var at := Transform3D(Basis(Vector3.UP, stove.turn), Vector3(STOVE.x, 0, STOVE.y))
	var root := Node3D.new()
	root.name = "Stove"
	root.transform = at
	add_child(root)
	var body := Paint.part("res://dolma/kit.glb", "Stove")
	body.material_override = Paint.mat("res://dolma/kit.png")
	root.add_child(body)
	_door = Paint.part("res://dolma/kit.glb", "Stove_Door")
	_door.material_override = Paint.mat("res://dolma/kit.png")
	root.add_child(_door)
	_bed.shader = preload("res://liquid/coals.gdshader")
	_bed.set_shader_parameter("ash", preload("res://liquid/art/coals.png"))
	var bed := MeshInstance3D.new()
	bed.mesh = Embers._heap()
	bed.scale = Vector3(0.82, 1.5, 0.82)
	bed.position.y = 0.095
	bed.material_override = _bed
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bed)
	_light.light_color = Color("ff6a24")
	_light.omni_range = 0.9
	_light.omni_attenuation = 1.3
	_light.position = Vector3(0, 0.22, 0.20)
	root.add_child(_light)
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	for s: Array in [[0.212, 0.0, 0.64], [0.165, 0.64, SEAT]]:
		var c := CollisionShape3D.new()
		var can := CylinderShape3D.new()
		can.radius = s[0]
		can.height = s[2] - s[1]
		can.margin = 0.004
		c.shape = can
		c.position.y = (s[1] + s[2]) * 0.5
		solid.add_child(c)
	root.add_child(solid)
	kitchen.blocks.append(Vector3(STOVE.x, STOVE.y, 0.46))


func _build_bench() -> void:
	var m := Node3D.new() if ResourceLoader.exists("res://stations/part.gd") else Paint.part("res://dolma/kit.glb", "Stump")      # the clay body has a step for the tray
	if m is MeshInstance3D:
		m.material_override = Paint.mat("res://dolma/kit.png")
	m.transform = Transform3D(Basis(Vector3.UP, bench.turn), Vector3(BENCH.x, 0, BENCH.y))
	add_child(m)
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	var c := CollisionShape3D.new()
	var can := CylinderShape3D.new()
	can.radius = 0.245
	can.height = BENCH_TOP
	can.margin = 0.004
	c.shape = can
	c.position.y = BENCH_TOP * 0.5
	solid.add_child(c)
	m.add_child(solid)


# ---------------------------------------------------------------- what others ask

## 0..1, how hard the fire works on what stands on it
func heat_under(v: Item) -> float:
	var d := v.global_position - Vector3(STOVE.x, SEAT, STOVE.y)
	if absf(d.y) > 0.05 or Vector2(d.x, d.z).length() > 0.10:
		return 0.0
	return lerpf(0.12, 1.25, fire)


## a pot goes right onto the fire, not a hand's width beside it
func seat(v: Item, at: Vector3) -> Vector3:
	if v.card.solid[0].has("wall") and v.round_part() > 0.10 and Vector2(at.x - STOVE.x, at.z - STOVE.y).length() < 0.16 + v.round_part() and kitchen.table_at(Vector2(at.x, at.z)) == stove:
		return Vector3(STOVE.x, SEAT, STOVE.y)
	return at


## the filling that is nearest to this board: a bowl somebody mixed something in, or plain rice if there is nothing better
func filling_for(board: Item) -> Item:
	var g := Grains.at(kitchen)
	var best: Item = null
	var least := INF
	for it in kitchen.items:
		if g == null or not it.is_vessel() or it.holders or it.card.get("refills", false) or g.ml(it) < 20.0 or g.lot(it).heat > 60.0:
			continue
		var d := Vector2(it.global_position.x - board.global_position.x, it.global_position.z - board.global_position.z).length()
		if d > 1.1:
			continue
		d += 0.0 if g.lot(it).parts.size() > 1 else 2.0
		if d < least:
			least = d
			best = it
	return best


## the dish with the leaves
func leaves_for(board: Item) -> Item:
	var best: Item = null
	var least := 1.3
	for it in kitchen.items:
		if it.kind == "leaf_dish" and it.holders.is_empty():
			var d := it.global_position.distance_to(board.global_position)
			if d < least:
				least = d
				best = it
	return best


# ---------------------------------------------------------------- the same for everybody

## something happens to a thing of this station: here at once, and with every friend
func tell(it: Item, what: String, a: Array) -> void:
	it.call("does", what, a, kitchen.me())
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear.rpc(it.id, what, a)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear(id: int, what: String, a: Array) -> void:
	var it := kitchen.thing(id)
	if it and it.has_method("does"):
		it.call("does", what, a, multiplayer.get_remote_sender_id())


## the same for what is in a pot
func tell_pot(v: Item, what: String, a: Array) -> void:
	_pot_does(v, what, a)
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear_pot.rpc(v.id, what, a)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_pot(id: int, what: String, a: Array) -> void:
	var v := kitchen.thing(id)
	if v and v.is_inside_tree():
		_pot_does(v, what, a)


func _pot_does(v: Item, what: String, a: Array) -> void:
	match what:
		"add":                                               # [whose rolls, [wrap ...], places, from where]
			if a.size() != 4 or not a[0] is int or not a[1] is Array or not a[2] is PackedFloat32Array or a[2].size() != a[1].size() * 7 or not a[3] is Vector3 or a[1].size() > 20:
				return
			var p := pack_of(v)
			for i in (a[1] as Array).size():
				var w := Wrap.from(a[1][i])
				if w and p.what.size() < 120:
					p.add(w, Pack.place_of(a[2], i * 7))
			_views[v.id].falls(a[1].size(), a[3])
			var from := kitchen.thing(a[0]) as Rolls
			if from:
				from.lose(a[1].size())
			Sfx.play("roll", v.global_position, 0.45, 1.1)
			_bedding(v)
		"press":
			if a.size() == 1 and a[0] is float and packs.has(v.id):
				packs[v.id].press(clampf(a[0], 0.0, 0.3))
				_bedding(v)
		"cover":                                             # [tray, where the pot stands, turning about, how high its rim is]
			var tray := kitchen.thing(a[0]) if a.size() == 4 and a[0] is int else null
			if tray and a[1] is Transform3D and a[2] is Vector3 and a[3] is float and not flips.has(v.id):
				var f := PotFlip.new()
				f.pot = v.id
				f.tray = tray.id
				f.base = (a[1] as Transform3D).orthonormalized()
				f.axis = (a[2] as Vector3).normalized()
				f.high = clampf(a[3], 0.02, 0.4)
				flips[v.id] = f
				Sfx.hit("copper", "copper", v.global_position, 0.5, 1.6)
		"turn":                                              # [radians, who]
			if flips.has(v.id) and a.size() == 2 and a[0] is float and is_finite(a[0]):
				var f: PotFlip = flips[v.id]
				f.goal = clampf(a[0], 0.0, PI)
				f.who = int(a[1])
				f.heard = 0.0
		"off":                                               # nobody has their hands on it any more
			if flips.has(v.id):
				flips[v.id].who = 0
		"knock":
			if flips.has(v.id) and flips[v.id].turned:
				var f: PotFlip = flips[v.id]
				f.knocks += 1
				f.shake = 0.006
				if packs.has(f.tray):
					packs[f.tray].stuck *= 0.55
				Sfx.hit("copper", "wood", v.global_position, 0.8, 1.0)
		"lift":                                              # [metres, who]
			if flips.has(v.id) and flips[v.id].turned and a.size() == 2 and a[0] is float and is_finite(a[0]):
				var f: PotFlip = flips[v.id]
				f.goal_up = clampf(a[0], 0.0, 0.30)
				f.who = int(a[1])
				f.heard = 0.0
		"open":                                              # [how well it stands, a number for the mess, how fast]
			if flips.has(v.id) and not flips[v.id].opened and a.size() == 3 and a[0] is float and a[1] is int and a[2] is float:
				_opens(flips[v.id], clampf(a[0], 0.0, 1.0), a[1], clampf(a[2], 0.05, 3.0))


## the pot lies on its head: what was in it lies on the tray
func _turned_over(f: PotFlip) -> void:
	f.turned = true
	f.a = PI
	f.v = 0.0
	var pot := kitchen.thing(f.pot)
	var tray := kitchen.thing(f.tray)
	Sfx.hit("copper", "wood", pot.global_position, 1.0, 3.0)
	Sfx.play("grain_dig", pot.global_position, 0.9, 0.6)
	Sfx.buzz(45)
	if packs.has(pot.id) and not packs[pot.id].empty():
		var p: Pack = packs[pot.id]
		_forget(pot.id)
		_forget(tray.id)
		p.turn_over(f.base.basis.inverse() * f.axis, f.high, float(Grains.inside(tray)[0][1]))
		packs[tray.id] = p
		_show(tray)
	turned_over.emit(pot, tray)


signal turned_over(pot: Item, tray: Item)


func _opens(f: PotFlip, q: float, seed_: int, fast: float) -> void:
	f.opened = true
	var tray := kitchen.thing(f.tray)
	if tray == null or not packs.has(f.tray):
		return
	var p: Pack = packs[f.tray]
	var w := Grains.inside(tray)
	_views[f.tray].tumbles(p.fall(q, seed_, float(w[-1][0]) - 0.010), fast)
	_bedding(tray)
	if q < 0.72:
		Sfx.play("grain_dig", tray.global_position, 0.9, 0.8)


func _flipping(dt: float) -> void:
	for id: int in flips.keys():
		var f: PotFlip = flips[id]
		var pot := kitchen.thing(id)
		var tray := kitchen.thing(f.tray)
		if pot == null or tray == null or pot.holders or tray.holders or pot.inside or tray.inside:      # somebody has taken one of them
			flips.erase(id)
			for it: Item in [pot, tray]:
				if it and it.shelved:
					it.shelve(false)
			continue
		var was := f.a
		f.frame(dt)
		if f.a <= 0.0 and was > 0.02:
			Sfx.hit("copper", "copper", pot.global_position, 0.5, 1.6)
		if not f.turned and f.a >= PI - 0.001:
			_turned_over(f)
		if f.up > 0.02 and _views.has(f.tray):
			_views[f.tray].freed(f.up)
		var at := f.places()
		for i in 2:
			var it: Item = [pot, tray][i]
			if not it.shelved:
				it.shelve(true)
				it.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			it.global_transform = at[i]


## what is packed in there, or an empty one
func pack_of(v: Item) -> Pack:
	if not packs.has(v.id):
		var w := Grains.inside(v)
		packs[v.id] = Pack.new(float(w[1][0]) - 0.001, float(w[0][1]))
		_show(v)
	return packs[v.id]


func _show(v: Item) -> void:
	if _views.has(v.id) and is_instance_valid(_views[v.id]):
		_views[v.id].queue_free()
	var s := PackView.new(packs[v.id])
	v.add_child(s)
	_views[v.id] = s


## things lie on what is packed, and a look finds it
func _bedding(v: Item) -> void:
	var c: CollisionShape3D = _beds.get(v.id)
	var p: Pack = packs.get(v.id)
	if p == null or p.empty():
		if c:
			c.disabled = true
		return
	if c == null:
		c = CollisionShape3D.new()
		c.shape = CylinderShape3D.new()
		c.shape.margin = 0.002
		v.add_child(c)
		_beds[v.id] = c
	var tall := maxf(p.level() - p.low, 0.012)
	c.disabled = false
	c.shape.radius = p.r - 0.004
	c.shape.height = tall
	c.position.y = p.low + tall * 0.5


## Liquids asks: the sauce stands higher between the rolls
func displaces(v: Item) -> Vector2:
	var p: Pack = packs.get(v.id)
	return Vector2(p.ml(), p.top()) if p and not p.empty() else Vector2.ZERO


func pack() -> Dictionary:
	var out := {}
	for id: int in packs:
		if not packs[id].empty():
			out[id] = packs[id].pack()
	return {packs = out, fire = fire, flips = flips.values().map(func(f: PotFlip) -> Array: return f.pack())}


func unpack(w: Dictionary) -> void:
	_clear()
	fire = clampf(float(w.get("fire", 0.6)), 0.0, 1.0)
	for id: int in w.get("packs", {}):
		var v := kitchen.thing(id)
		var p := Pack.from(w.packs[id])
		if v and p:
			packs[id] = p
			_show(v)
			_bedding(v)
	for f: Array in w.get("flips", []):
		if f.size() == 9 and kitchen.thing(f[0]) and kitchen.thing(f[1]):
			flips[f[0]] = PotFlip.from(f)


## Kitchen asks the host: everything back to the start
func tidy() -> void:
	_clear()
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear_tidy.rpc()


@rpc("authority", "reliable", "call_remote", 6)
func _hear_tidy() -> void:
	_clear()


func _clear() -> void:
	for it: Item in kitchen.items.duplicate():
		if it is RollBoard:
			it.clear()
		elif it is Rolls:
			kitchen.remove_item(it.id)
	for id: int in packs.keys():
		_forget(id)
	for f: PotFlip in flips.values():
		for id: int in [f.pot, f.tray]:
			if kitchen.thing(id):
				kitchen.thing(id).shelve(false)
	flips.clear()


func _forget(id: int) -> void:
	packs.erase(id)
	if _views.has(id) and is_instance_valid(_views[id]):
		_views[id].queue_free()
	_views.erase(id)
	if _beds.has(id) and is_instance_valid(_beds[id]):
		_beds[id].queue_free()
	_beds.erase(id)


static func at(k: Kitchen) -> DolmaStation:
	return k.get_node_or_null("Dolma") as DolmaStation


func _process(dt: float) -> void:
	_t += dt
	var flick := 0.86 + 0.10 * sin(_t * 9.0) + 0.06 * sin(_t * 23.7)
	_light.light_energy = (0.35 + 0.9 * fire) * flick
	_flipping(dt)
	for it in kitchen.items:
		if it.card.get("packs", false):                      # the lid is tied on: only the sauce gets out
			it.piled = it.cargo.size() > 0 and lid_on(it) != null
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	for id: int in _views.keys():
		var v := kitchen.thing(id)
		if v == null:
			_forget(id)
			continue
		var shut := kitchen.ask("shuts", v)
		_views[id].visible = not shut
		_views[id].frame(dt, not shut and eye != null and eye.global_position.distance_to(v.global_position) < 6.0)


## Grains ask: is a lid on it? One that belongs on it lies on its rim
func shuts(v: Item) -> bool:
	return lid_on(v) != null


func lid_on(v: Item) -> Item:
	for it in kitchen.items:
		if it.card.get("covers", "") == v.kind and it.global_position.distance_squared_to(v.global_transform * Vector3(0, _rim(v), 0)) < 0.0012 and (it.holders.is_empty() or it.inside == v):
			return it
	return null


static func _rim(v: Item) -> float:
	return float(v.card.solid[0].wall[-1][1])
