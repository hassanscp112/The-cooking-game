class_name DolmaStation
extends Node3D
## Rice and dolma: the table behind the cart with everything on it, and the clay stove beside it. See core/plugs.gd

const FIRST := 38000             # numbers nobody else gives away
const SEAT := 0.664              # the pot stands so high on it
const BENCH_TOP := 0.72
const PLATE_UP := 0.0086         # one plate in the other stands so much higher
const PORTION := {plate = 8, turner = 6}                    # so many pieces go on it; in anything else five

var STOVE: Vector2                # beside the table and turned with it: the clay counter grows out of it, see game/stations/
var BENCH: Vector2
var kitchen: Kitchen
var table: Table
var stove: Table                 # a pot stands on it, so it counts as a small table
var bench: Table
var fire := 0.6                  # 0 shut .. 1 the door wide open
var _scraped := 0.6              # where it was when one last heard it
var goal := 0.6                  # where the door is going
const MOUTH := 0.2375            # the middle of the stove's mouth
const SLIDES := 0.215            # so far the door goes up
var _bed := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _door: MeshInstance3D
var _stands: Node3D              # the stove, and the step for the tray
var _step: Node3D
var _t := 0.0
var packs := {}                  # vessel id -> Pack: what is packed in the pot, and the cake on the tray
var flips := {}                  # pot id -> PotFlip: the tray lies on it, or it lies on the tray
var _views := {}                 # vessel id -> PackView
var carry := DolmaCarry.new()     # what the cooks have between their fingers
var hands: DolmaByHand            # your own work here, while it goes on
var _bed_top := {}               # and how high the rolls were when that was made
var _beds := {}                  # vessel id -> what other things lie on in there


func _ready() -> void:
	table = kitchen.bring_table("back_right")
	STOVE = table.out(Vector2(-1.49, -0.03))
	BENCH = table.out(Vector2(1.35, -0.12))
	stove = _small_table(STOVE, 0.16, SEAT, table.turn + PI)          # its mouth looks at the cook
	bench = _small_table(BENCH, 0.24, BENCH_TOP, table.turn)
	_build_stove()
	_build_bench()
	carry.kitchen = kitchen
	add_child(carry)
	kitchen.went.connect(_lost)
	_lay()


## what of this station goes along when a cook moves it, see moves/
func station_takes(station: String) -> Array:
	return [_stands, _step] if station == "rice" else []


func station_moved(station: String, _by: Transform3D) -> void:
	if station == "rice":
		STOVE = stove.at
		BENCH = bench.at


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
	var plan := [                                            # the cook stands at the far side, the table's own -z, and looks over it at the fire
		["rice_sack", on.call(-0.820, 0.255, 20)],
		["scoop", on.call(-0.820, 0.255, 218, 0.262)],
		["wash_bowl", on.call(0.195, 0.225)],
		["filling_bowl", on.call(-0.170, 0.040)],              # behind the board at your right, so the arm that goes for it doesn't stand before the leaf
		["water_jar", on.call(0.520, 0.280, 60)],
		["veg_basket", on.call(0.650, 0.000)],
		["pot_weight", on.call(0.765, -0.290, 30)],
		["rib_dish", on.call(-0.635, 0.020)],
		["roll_board", on.call(0.046, -0.275, 180)],
		["leaf_dish", on.call(0.430, -0.285)],
		["sauce_jug", on.call(0.850, 0.290, 50)],
		["saffron_cup", on.call(0.410, -0.030)],
		["wide_pot", on.call(-0.355, -0.285, 40)],
		["cloth_lid", on.call(-0.855, -0.265)],                 # beside the stove: there it is needed, and nobody has to walk round the table for it
		["big_tray", Transform3D(Basis(Vector3.UP, bench.turn), Vector3(BENCH.x, BENCH_TOP + 0.002, BENCH.y))],
		["turner", on.call(-0.415, 0.030, 0)],               # behind the pot, and free when that has gone to the fire: only then it is used
		["plate", on.call(0.930, 0.065, 40)],
		["plate", on.call(0.930, 0.065, 170, PLATE_UP)],
		["plate", on.call(0.930, 0.065, -80, PLATE_UP * 2.0)],
		["plate", on.call(0.930, 0.065, 95, PLATE_UP * 3.0)],
	]
	for i in plan.size():
		kitchen.make(plan[i][0], FIRST + i, plan[i][1])


func _build_stove() -> void:
	var at := Transform3D(Basis(Vector3.UP, stove.turn), Vector3(STOVE.x, 0, STOVE.y))
	var root := Node3D.new()
	root.name = "Stove"
	_stands = root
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
	_light.light_cull_mask = 1                               # it is under the pot: what swims in there doesn't see it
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
	solid.set_meta("stove", true)
	root.add_child(solid)
	kitchen.blocks.append(Vector3(STOVE.x, STOVE.y, 0.46))


func _build_bench() -> void:
	var m := Node3D.new() if ResourceLoader.exists("res://stations/part.gd") else Paint.part("res://dolma/kit.glb", "Stump")      # the clay body has a step for the tray
	if m is MeshInstance3D:
		m.material_override = Paint.mat("res://dolma/kit.png")
	_step = m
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


## the door's handle, in the world
func handle() -> Vector3:
	return _door.global_transform * Vector3(0, 0.075, 0.276)


func pot_on_stove() -> Item:
	for it in kitchen.items:
		if it.is_vessel() and it.holders.is_empty() and heat_under(it) > 0.0:
			return it
	return null


## somebody slides the door, 0..1
func draft(to: float) -> void:
	goal = clampf(to, 0.0, 1.0)
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear_draft.rpc(goal)


@rpc("any_peer", "unreliable_ordered", "call_remote", 6)
func _hear_draft(to: float) -> void:
	if is_finite(to):
		goal = clampf(to, 0.0, 1.0)


# ---------------------------------------------------------------- what others ask

## 0..1, how hard the fire works on what stands on it
func heat_under(v: Item) -> float:
	var d := v.global_position - Vector3(STOVE.x, SEAT, STOVE.y)
	if absf(d.y) > 0.05 or Vector2(d.x, d.z).length() > 0.10:
		return 0.0
	return lerpf(0.0, 1.2, smoothstep(0.02, 1.0, fire)) if fire > 0.05 else 0.03


## Who stands at the stove and looks into the pot on it bends over it: from up there it is a small thing on the ground, from here one sees the grains
## dance (see input/flat_hands.gd). Not with something large in the hands, that needs the room
func peeks(c: Cook, hit: Dictionary, already: bool) -> Dictionary:
	var at := Vector3(STOVE.x, SEAT, STOVE.y)
	var d: Vector3 = hit.position - at
	var more := 0.03 if already else 0.0
	if Vector2(d.x, d.z).length() > 0.19 + more or d.y < 0.015 - more or d.y > 0.34 or c.place.distance_to(STOVE) > 1.05 + more * 4.0:
		return {}
	if not hit.collider is Item or not hit.collider.holders.is_empty() or c.hands.any(func(h: Hand) -> bool: return h.held != null and h.held.card.has("two")):
		return {}
	return {at = at + Vector3.UP * 0.10, near = PEEK.x, low = PEEK.y}


const PEEK := Vector2(0.34, 0.16)        # so near one bends over the pot, and so much lower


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


## the dish that has this, "leaf", "onion" or "cup", and isn't empty
func leaves_for(board: Item, what := "leaf") -> DolmaThing:
	var kind := "leaf_dish" if what == "leaf" else "veg_basket"
	var best: DolmaThing = null
	var least := 1.3
	for it in kitchen.items:
		if it.kind == kind and it.holders.is_empty() and (it as DolmaThing).has(what):
			var d := it.global_position.distance_to(board.global_position)
			if d < least:
				least = d
				best = it
	return best


# ---------------------------------------------------------------- the same for everybody

## one less in the dish it comes from, -1: it was put back. Whoever takes it says so
func took(what: String, n := 1) -> void:
	var s := kitchen.get_node_or_null("Stock") as Stock
	if s:
		s.gives_out(what, n)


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


## a hand takes something that belongs to no board, or lets go of it: [which hand, what, its Wrap or [parts, ml] or null, where it lay]. Without
## all that it is empty again
func tell_hand(a: Array) -> void:
	_hand_does(a, kitchen.me())
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear_hand.rpc(a)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_hand(a: Array) -> void:
	_hand_does(a, multiplayer.get_remote_sender_id())


func _hand_does(a: Array, who: int) -> void:
	if a.size() == 1 and a[0] is int:
		carry.gives(who, a[0])
	if a.size() != 4 or not a[0] is int or not a[1] is String or not a[3] is Transform3D or not (a[3] as Transform3D).is_finite():
		return
	var w: Wrap = null
	if a[1] == "stuff" and a[2] is Array and a[2].size() == 2 and a[2][0] is Dictionary and a[2][1] is float and Grains._fair({parts = a[2][0], ml = a[2][1], share = Color(), tint = Color()}):
		var l := Lot.look_of(a[2][0])
		w = Wrap.new()
		w.fill = {parts = a[2][0], ml = clampf(a[2][1], 0.0, 160.0), share = l[0], tint = l[1]}
	elif a[2] is Array and a[1] in ["leaf", "wrap"]:
		w = Wrap.from(a[2])
	if w:
		carry.takes(who, a[0], a[1], w, a[3])
		if a[1] != "stuff":
			Sfx.play({leaf = "leaf", onion = "squish", rib = "slap"}.get(w.kind, "wicker"), (a[3] as Transform3D).origin, 0.4, randf_range(1.0, 1.2))


## Where the dolma go that are made on this board: an open pot within reach that isn't full. null: there is none
func pot_for(near: Vector3) -> Item:
	var best: Item = null
	var least := 0.62
	for it in _of_mine().packs:
		var far := Vector2(it.global_position.x - near.x, it.global_position.z - near.z).length()
		if far < least and absf(it.global_position.y - near.y) < 0.12 and it.holders.is_empty() and it.inside == null and it.global_basis.y.y > 0.95 and takes_more(it):
			least = far
			best = it
	return best


func takes_more(v: Item) -> bool:
	if shuts(v) or weight_on(v):
		return false
	var p: Pack = packs.get(v.id)
	return p == null or not p.cake and p.top() < _rim(v) - 0.022


## the same for what is in a pot
func tell_pot(v: Item, what: String, a: Array) -> void:
	_pot_does(v, what, a, kitchen.me())
	if kitchen.linked() and not multiplayer.get_peers().is_empty():
		_hear_pot.rpc(v.id, what, a)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_pot(id: int, what: String, a: Array) -> void:
	var v := kitchen.thing(id)
	if v and v.is_inside_tree():
		_pot_does(v, what, a, multiplayer.get_remote_sender_id())


func _pot_does(v: Item, what: String, a: Array, who: int) -> void:
	match what:
		"add":                                               # [the hand that lays it down or -1, [wrap ...], places]
			if a.size() != 3 or not a[0] is int or not a[1] is Array or not a[2] is PackedFloat32Array or a[2].size() != a[1].size() * 7:
				return
			var from: Variant = carry.gives(who, a[0]) if a[0] >= 0 else null
			var p := pack_of(v)
			for i in (a[1] as Array).size():
				var w := Wrap.from(a[1][i])
				if w and p.what.size() < 120:
					p.add(w, Pack.place_of(a[2], i * 7))
			if from is Transform3D and p.what:
				_views[v.id].laid(v.global_transform.affine_inverse() * (from as Transform3D))
			Sfx.play("roll", v.global_position, 0.45, randf_range(1.0, 1.2))
			_bedding(v)
		"serve":                                             # [onto which thing, the pieces' own numbers, which way they lie there]
			if a.size() == 3 and a[0] is int and a[1] is PackedFloat32Array and a[2] is float and is_finite(a[2]) and kitchen.thing(a[0]):
				_serve(v, kitchen.thing(a[0]), a[1], a[2])
		"eat":                                               # [the piece's own number]
			var from: Pack = packs.get(v.id)
			var one := from.find(a[0]) if from and a.size() == 1 and a[0] is float else -1
			if one >= 0:
				from.what.remove_at(one)
				from.at.remove_at(one)
				from.heights()
				from.changed = true
				if from.empty():
					_forget(v.id)
				else:
					_views[v.id].tumbles(from.settled(), 0.4)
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
		"hold":                                              # [who]: a second one has the other side
			if flips.has(v.id) and a.size() == 1 and a[0] is int:
				flips[v.id].helper = a[0]
				flips[v.id].helped = 0.0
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
				f.goal_up = clampf(a[0], 0.0, PotFlip.TOP)
				f.who = int(a[1])
				f.heard = 0.0
		"spill":                                             # [where they go: a tray, a plate or -1, a number for the mess, how many]
			if a.size() == 3 and a[0] is int and a[1] is int and a[2] is int and packs.has(v.id):
				_tumble(v, kitchen.thing(a[0]) if a[0] >= 0 else null, a[1], a[2])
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
	var g := Grains.at(kitchen)
	if g:
		g.turn_out(pot, tray, tray.global_basis.orthonormalized().inverse() * Basis(f.axis, PI) * f.base.basis)
	if _soup() and kitchen.host() and _soup().brews.has(pot.id):         # what sauce was left runs out under it
		var b: Brew = _soup().brews[pot.id]
		if b.amount() > 0.5:
			_soup()._pass(pot.id, tray.id, b.take(b.amount()), b.heat)
	turned_over.emit(pot, tray)


func _soup() -> Liquids:
	return kitchen.get_node_or_null("Liquids") as Liquids


## How well would it stand if the pot came off now, so fast? 1 like a cake
func stands(f: PotFlip, fast: float) -> float:
	var wet: float = _soup().brews[f.tray].amount() if _soup() and _soup().brews.has(f.tray) else 0.0
	if packs.has(f.tray):
		return packs[f.tray].stands(fast, wet)
	var g := Grains.at(kitchen)
	var l := g.lot(kitchen.thing(f.tray)) if g else null
	return l.holds(fast, wet) if l and not l.empty() else 1.0


## From the tray, or right out of the pot, onto a plate, and off the turner again. Two may take the same piece at once: whoever is heard first has it
func _serve(v: Item, to: Item, whose: PackedFloat32Array, yaw: float) -> void:
	if not packs.has(v.id) or v == to or hollow(to).is_empty():
		return
	var p: Pack = packs[v.id]
	var out: Array[Wrap] = []
	var from: Array[Vector3] = []
	var here := to.global_transform.affine_inverse() * v.global_transform
	for s in whose:
		var i := p.find(s)
		if i < 0:
			continue
		out.append(p.what[i])
		from.append(here * p.at[i].origin)
		p.what.remove_at(i)
		p.at.remove_at(i)
	if out.is_empty():
		return
	p.heights()
	p.changed = true
	var q := pack_of(to)
	if q.empty():
		to.remove_meta("eaten")                              # a new meal on it
		_meals.erase(to.id)
		q.heat = p.heat
		q.crust = p.crust
	q.serve_up(out, yaw)
	_views[to.id].falls(out.size(), Vector3.ZERO, from)
	if p.empty():
		_forget(v.id)
	else:
		_bedding(v)
	_bedding(to)
	Sfx.play("squish" if randf() < 0.4 else "roll", to.global_position, 0.4, randf_range(0.95, 1.2))


## how many more pieces go on it
func room_on(it: Item) -> int:
	return int(PORTION.get(it.kind, 5)) - (packs[it.id].what.size() if packs.has(it.id) else 0)


## the inside of whatever pieces can lie on, [radius, height] from its middle to its edge
static func hollow(v: Item) -> Array:
	return BLADE if v.card.get("turns", false) else Grains.inside(v)


const BLADE := [[0.050, 0.008], [0.062, 0.009]]


## the pot is held on its head, or the tray too steep: they come out and lie where they fall
func _tumble(v: Item, to: Item, seed_: int, many: int) -> void:
	var p: Pack = packs[v.id]
	var out: Array[Wrap] = []
	for i in mini(many, p.what.size()):
		out.append(p.what.pop_back())
		p.at.pop_back()
	p.heights()
	p.changed = true
	p.stuck = 0.0
	if p.empty():
		_forget(v.id)
	else:
		_bedding(v)
	Sfx.play("grain_dig", v.global_position, 0.8, 0.9)
	Sfx.play("roll", v.global_position, 0.8, 0.8)
	if to == null or not to.is_vessel():                     # on the ground nobody eats them any more
		return
	var q := pack_of(to)
	q.heat = p.heat
	q.crust = maxf(q.crust, p.crust)
	q.heap_up(out, seed_, float(Grains.inside(to)[-1][0]))
	_views[to.id].falls(out.size(), to.global_transform.affine_inverse() * v.global_position)
	_bedding(to)


var _slides := {}                # vessel id -> seconds until the next ones fall


## what is held too steep empties itself, a few at a time
func _spilling(dt: float) -> void:
	for id: int in packs.keys():
		var v := kitchen.thing(id)
		if v == null or not v.mine() or flips.has(id) or packs[id].empty() or lid_on(v):
			continue
		var tip := v.global_basis.y.angle_to(Vector3.UP)
		var steep := 1.15 if not packs[id].cake else 0.62
		if v.is_vessel() and hollow(v)[-1][1] > 0.08:
			steep = 1.25
		if v.card.get("turns", false):                       # it has to be steep to get under them
			steep = 1.0
		if tip < steep:
			_slides.erase(id)
			continue
		_slides[id] = float(_slides.get(id, 0.05)) - dt
		if _slides[id] > 0.0:
			continue
		_slides[id] = 0.09
		var out := v.global_basis.y
		var lip := v.global_transform * Vector3(0, hollow(v)[-1][1], 0) + Vector3(out.x, 0, out.z).normalized() * float(hollow(v)[-1][0]) * 0.7
		var g := Grains.at(kitchen)
		var u := g.below(lip, Vector3(out.x, 0, out.z) * 0.15, v) if g else {}
		var to: Item = u.get("item")
		if to and float(Grains.inside(to)[-1][0]) < 0.07:
			to = null
		tell_pot(v, "spill", [to.id if to else -1, randi() % 100000, maxi(1, ceili(packs[id].what.size() * 0.16))])


# ---------------------------------------------------------------- eating

var _meals := {}                 # vessel id -> how many pieces there were when somebody began to eat


## Dish asks: every roll is a bite, with everything that is round it, in it and soaked up by it. Loose rice beside them counts too
func eats(v: Item) -> Dictionary:
	var p: Pack = packs.get(v.id)
	if p == null or p.empty():
		return {}
	var bites := p.what.map(func(w: Wrap) -> Dictionary: return w.bite(p.heat))
	var g := Grains.at(kitchen)
	if g:
		bites.append_array(g.bites(v))
	return {what = "dolma", how = "pot", bites = bites, brew = _soup().brews.get(v.id) if _soup() else null}


## Grains ask: rolls lie on it, so what I say about it goes for the rice beside them too
func speaks_for(v: Item) -> bool:
	return packs.has(v.id) and not packs[v.id].empty()


## Somebody eats from it: 0 all is there, 1 all is gone. Called on every device
func eaten_from(v: Item, share: float) -> void:
	var p: Pack = packs.get(v.id)
	if p == null:
		return
	if not _meals.has(v.id):
		_meals[v.id] = p.what.size()
	var left := ceili(int(_meals[v.id]) * (1.0 - clampf(share, 0.0, 1.0)) - 0.001)
	if left >= p.what.size():
		return
	while p.what.size() > left:                              # from the top
		p.what.pop_back()
		p.at.pop_back()
	p.heights()
	p.changed = true
	if p.empty():
		_forget(v.id)
		return
	_bedding(v)


## what fingers bring up from there: the next piece as it is
func handful(v: Item) -> Node3D:
	var p: Pack = packs.get(v.id)
	if p == null or p.empty():
		return null
	return PackView.one(p.what.back())


## several sit round the big tray and take one after another with their fingers, see travelers/feast.gd
func fish_on(tray: Item) -> PackView:
	return _views[tray.id] if tray and tray.card.get("takes_flip", false) and packs.has(tray.id) and _views.has(tray.id) and not _on_pot(tray) else null


func _on_pot(tray: Item) -> bool:
	return flips.values().any(func(f: PotFlip) -> bool: return f.tray == tray.id)


## the host says so, everybody sees it
func bite(food: PackView, place: Vector2, _wide: float) -> void:
	var i := food.pack.next(place, 0.08)
	if i >= 0 and food.get_parent() is Item:
		tell_pot(food.get_parent(), "eat", [food.pack.what[i].seed])


# ---------------------------------------------------------------- cooking

var _cook := 0.0
var _truth := 0.0


func _cooks(dt: float) -> void:
	for id: int in packs.keys():
		var v := kitchen.thing(id)
		var p: Pack = packs[id]
		if v == null or p.empty() or flips.has(id):
			continue
		var was := p.top()
		var plate := weight_on(v)
		if plate and v.mine() and not p.cake and p.pressed < 0.6 and p.what[0].skin < 0.4:       # the plate does what two hands would do
			tell_pot(v, "press", [0.09])
		DolmaCooking.step(p, v, _soup(), _heat(v), lid_on(v) != null, plate, dt)
		p.plate = plate
		if plate and not p.cake:
			p.flatten()
		if absf(p.top() - float(_bed_top.get(id, was))) > 0.0005:
			var up := p.top() - float(_bed_top.get(id, was))
			_bedding(v)
			for it in kitchen.riders(v):
				if up > 0.0 and it.mine():                   # they lift what lies on them, asleep or not
					it.global_position.y += up
				it.sleeping = false
		if plate:                                            # it came to rest between them, or they swelled: it lies on the highest
			var w := _weight(v)
			var under := v.global_position.y + p.tips() - w.global_position.y
			if under > 0.0004 and w.mine() and w.holders.is_empty():
				w.global_position.y += minf(under, dt * 0.15)
				w.linear_velocity = Vector3.ZERO
				w.sleeping = false
	_truth += dt
	if _truth > 2.0 and kitchen.host() and kitchen.linked() and not multiplayer.get_peers().is_empty():
		_truth = 0.0
		for id: int in packs:
			if not packs[id].empty() and packs[id].heat > 45.0:
				var c: Array = packs[id].cooked()
				_hear_cooked.rpc(id, c[0], c[1])


@rpc("authority", "reliable", "call_remote", 6)
func _hear_cooked(id: int, b: PackedByteArray, g: PackedFloat32Array) -> void:
	if packs.has(id):
		packs[id].cook_as(b, g)


## any fire counts, not only my stove
func _heat(v: Item) -> float:
	var g := Grains.at(kitchen)
	return g.fire_under(v) if g else heat_under(v)


## the clay plate lies on top of it and keeps everything down
func weight_on(v: Item) -> bool:
	return _weight(v) != null


func _weight(v: Item) -> Item:
	for it in kitchen.items:
		if it.kind == "pot_weight" and Vector2(it.global_position.x - v.global_position.x, it.global_position.z - v.global_position.z).length() < 0.05 and absf(it.global_position.y - v.global_position.y - 0.08) < 0.09:
			return it
	return null


## the lid of a pot that boils hard dances
func _lids(dt: float) -> void:
	var g := Grains.at(kitchen)
	if g == null:
		return
	var open := _under_lid.duplicate()
	for lid: Item in _of_mine().covers:
		var v := pot_under(lid) if lid.skin else null
		if v == null:
			continue
		open.erase(v.id)
		var l := g.lot(v)
		var p: Pack = packs.get(v.id)
		var on := g.fire_under(v)
		var heat := 0.0
		if p and not p.empty():
			heat = p.heat
			talk.frame(lid, v, _rim(v), p.boil, 0.8 * DolmaCooking.steams(p), smoothstep(0.08, 0.35, p.crust) * smoothstep(0.03, 0.2, on), smoothstep(0.86, 1.15, p.crust) if on > 0.05 else 0.0, dt, g)
		elif l and not l.empty():
			var b: Brew = g._soup.brews.get(v.id) if g._soup else null
			var water := b.amount() if b else 0.0
			heat = l.heat
			var push: float = g._soup.boils(v) if water > GrainCooking.DRY else 0.55 * smoothstep(90.0, 99.0, l.heat) * smoothstep(0.05, 0.3, on) * (1.0 - smoothstep(0.84, 0.97, l.done))
			talk.frame(lid, v, _rim(v), push, 0.85 * smoothstep(60.0, 96.0, l.heat), smoothstep(0.08, 0.35, l.crust) * smoothstep(0.03, 0.2, on), GrainCooking.smokes(l) if on > 0.05 else 0.0, dt, g)
		_under_lid[v.id] = heat
	talk.rest()
	for id: int in open:                                     # the lid came off: all the steam that was under it goes up at once
		_under_lid.erase(id)
		if open[id] > 62.0:
			_cloud[id] = [CLOUD, smoothstep(50.0, 96.0, open[id])]
	for id: int in _cloud.keys():
		var c: Array = _cloud[id]
		c[0] -= dt
		var v := kitchen.thing(id)
		if c[0] <= 0.0 or v == null:
			_cloud.erase(id)
			continue
		g.steams_there(v.global_transform * Vector3(0, _rim(v) * 0.6, 0), v.round_part() * 0.9, 2.3 * c[1] * smoothstep(0.0, CLOUD * 0.8, c[0]), 9)


const CLOUD := 2.2               # seconds
var talk := LidTalk.new()
var _under_lid := {}             # pot id -> how hot it is in there, as long as a lid is on it
var _cloud := {}                 # pot id -> [seconds left, how much]


## what this lid lies on, or null
func pot_under(lid: Item) -> Item:
	if lid.holders and lid.inside == null:
		return null
	for v: Item in _of_mine().packs:
		if v.kind == lid.card.covers and lid_on(v) == lid:
			return v
	return null


## what one can tell about a closed pot: only what comes out at its edge
func tells(it: Item) -> String:
	if not it.card.has("covers"):
		return ""
	var v := pot_under(it)
	if v == null:
		return ""
	var p: Pack = packs.get(v.id)
	if p and not p.empty():
		return "" if p.heat < 60.0 else "smells burnt" if p.crust > 1.0 else "burning" if p.crust > 0.84 else "smells done" if p.done() > 0.93 else "still boiling" if p.boil > 0.2 else ""
	var g := Grains.at(kitchen)
	var l := g.lot(v) if g else null
	if l == null or l.heat < 60.0:
		return ""
	var b: Brew = g._soup.brews.get(v.id) if g._soup else null
	match GrainCooking.says(l, b.amount() if b else 0.0, true):
		"burnt at the bottom": return "smells burnt"
		"burning": return "burning"
		"golden crust": return "smells toasted"
		"done", "very soft": return "smells done"
		"needs more water": return "dry and still hard"
		"still hard", "nearly done": return "still boiling" if b and b.amount() > GrainCooking.DRY else "nearly done"
	return ""


# ----------------------------------------------------------------

signal turned_over(pot: Item, tray: Item)


func _opens(f: PotFlip, q: float, seed_: int, fast: float) -> void:
	f.opened = true
	var tray := kitchen.thing(f.tray)
	if tray and Grains.at(kitchen):
		Grains.at(kitchen).opened(tray, q)
	if tray == null or not packs.has(f.tray):
		return
	var p: Pack = packs[f.tray]
	var w := Grains.inside(tray)
	_puff[f.tray] = 2.6
	_sticks(f, p, seed_)
	_views[f.tray].tumbles(p.fall(q, seed_, float(w[-1][0]) - 0.010), fast)
	_bedding(tray)
	if q < 0.72:
		Sfx.play("grain_dig", tray.global_position, 0.9, 0.8)


## what has burnt on doesn't come out: some of the top layer stays in the pot
func _sticks(f: PotFlip, p: Pack, seed_: int) -> void:
	if p.stuck < 0.25:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 7
	var pot := kitchen.thing(f.pot)
	var high := p.top()
	var back := Basis(f.base.basis.inverse() * f.axis, PI)
	var stay: Pack = null
	for i in range(p.what.size() - 1, -1, -1):
		var s := Pack.size(p.what[i])
		if p.at[i].origin.y + s.y < high - 0.012 or rng.randf() > p.stuck * 0.55:
			continue
		if stay == null:
			var w := Grains.inside(pot)
			stay = Pack.new(float(w[1][0]) - 0.001, float(w[0][1]))
		var t := p.at[i]
		stay.what.append(p.what[i])
		stay.at.append(Transform3D(back.inverse() * t.basis, back.inverse() * Vector3(t.origin.x, 0, t.origin.z) + Vector3.UP * (stay.low + s.y)))
		p.what.remove_at(i)
		p.at.remove_at(i)
	if stay:
		stay.crust = p.crust
		stay.stuck = 1.0
		stay.heights()
		packs[f.pot] = stay
		_show(pot)
		p.heights()
		p.changed = true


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
					it.hear(it.global_transform, Vector3.ZERO)      # friends last heard of it before it was turned: it stays as they see it now,
					it.quiet = 0.0                                  # and whoever has it says so once more
			continue
		var was := f.a
		f.frame(dt)
		if f.a <= 0.0 and was > 0.02:
			Sfx.hit("copper", "copper", pot.global_position, 0.5, 1.6)
		if not f.turned and f.a >= PI - 0.001:
			_turned_over(f)
		if f.up > 0.02 and _views.has(f.tray):
			_views[f.tray].freed(f.up)
		if _soup():                                          # nothing runs out between them
			_soup().calm(pot, 0.3)
			_soup().calm(tray, 0.3)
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
		var w := hollow(v)
		packs[v.id] = Pack.new(float(w[1][0]) - 0.001, float(w[0][1])) if v.round_part() > 0.13 else Pack.new(float(w[-1][0]), float(w[0][1]), w)
		_show(v)
	elif not _views.has(v.id):
		_show(v)
	return packs[v.id]


func _show(v: Item) -> void:
	if _views.has(v.id) and is_instance_valid(_views[v.id]):
		_views[v.id].queue_free()
	var s := PackView.new(packs[v.id], v.card.get("packs", false))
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
	var tall := maxf((p.tips() if weight_on(v) else p.level()) - p.low, 0.012)
	_bed_top[v.id] = p.top()
	c.disabled = false
	c.shape.radius = p.r - 0.004
	c.shape.height = tall
	c.position.y = p.low + tall * 0.5


## Liquids asks: the sauce stands higher between the rolls
func displaces(v: Item) -> Vector2:
	var p: Pack = packs.get(v.id)
	if p == null or p.empty():
		return Vector2.ZERO
	var known: Array = _takes.get(v.id, [])                  # asked several times a frame, and rolls swell slowly
	if known.is_empty() or known[1] != p or known[2] != p.what.size() or absf(_t - float(known[3])) > 0.2:
		known = [Vector2(p.ml(), p.top()), p, p.what.size(), _t]
		_takes[v.id] = known
	return known[0]


var _puff := {}                  # tray id -> seconds a cloud still comes out from under the pot
var _takes := {}                 # vessel id -> [how much room, whose, of how many, when]


func pack() -> Dictionary:
	var out := {}
	for id: int in packs:
		if not packs[id].empty():
			out[id] = packs[id].pack()
	return {packs = out, fire = goal, flips = flips.values().map(func(f: PotFlip) -> Array: return f.pack())}


func unpack(w: Dictionary) -> void:
	_clear()
	goal = clampf(float(w.get("fire", 0.6)), 0.0, 1.0)
	fire = goal
	for id: int in w.get("packs", {}):
		var v := kitchen.thing(id)
		var p := Pack.from(w.packs[id])
		if v and p:
			if v.round_part() <= 0.13:
				p.walls = hollow(v)
				p.heights()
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
	carry.clear()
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


## what one sees of it sat on that vessel, and went with it. Another one with this number shows it anew
func _lost(id: int) -> void:
	_views.erase(id)
	_beds.erase(id)


func _forget(id: int) -> void:
	packs.erase(id)
	_meals.erase(id)
	_takes.erase(id)
	_bed_top.erase(id)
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
	fire = lerpf(fire, goal, 1.0 - exp(-dt * 16.0))
	_door.position.y = MOUTH + SLIDES * fire
	if absf(fire - _scraped) > 0.14:
		_scraped = fire
		Sfx.play("iron", handle(), 0.22, 0.8)
	_bed.set_shader_parameter("glow", 0.35 + 0.65 * fire)
	if hands and kitchen.flat and (kitchen.flat.state != FlatHands.WORK or kitchen.flat._job != hands):        # you walked off in the middle of it
		hands.undo()
		hands = null
	_flipping(dt)
	_spilling(dt)
	_lids(dt)
	_cook += dt
	if _cook >= DolmaCooking.STEP:
		_cooks(_cook)
		_cook = 0.0
	for it: Item in _of_mine().packs:                        # the lid is tied on: only the sauce gets out
		it.piled = it.cargo.size() > 0 and lid_on(it) != null
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	for id: int in packs:
		if not _views.has(id) and kitchen.thing(id):
			_show(kitchen.thing(id))
	for id: int in _views.keys():
		var v := kitchen.thing(id)
		if v == null:
			_forget(id)
			continue
		var shut := kitchen.ask("shuts", v)
		_views[id].visible = not shut
		if not shut and packs.has(id) and not packs[id].empty() and Grains.at(kitchen):
			var s := DolmaCooking.steams(packs[id])
			if _puff.has(id):                                # the pot has just come off it
				_puff[id] -= dt
				for k in 3:
					Grains.at(kitchen).steams_there(v.global_transform * Vector3(cos(_t * 7.0 + k * 2.1) * packs[id].r, _views[id].level() * (0.3 + 0.35 * k), sin(_t * 7.0 + k * 2.1) * packs[id].r), packs[id].r * 0.7, 2.6 * smoothstep(40.0, 80.0, packs[id].heat) * smoothstep(0.0, 0.7, _puff[id]))
				if _puff[id] <= 0.0:
					_puff.erase(id)
			if s > 0.05:
				Grains.at(kitchen).steams_there(v.global_transform * Vector3(0, _views[id].level(), 0), packs[id].r * 0.8, s * (0.8 + 0.7 * packs[id].boil))
		_views[id].frame(dt, not shut and eye != null and eye.global_position.distance_to(v.global_position) < 6.0)


## the lids and the pots among all things there are. Asked for every vessel and every frame, so it is only looked up when things come or go
func _of_mine() -> Dictionary:
	if _mine.get("many", -1) != kitchen.comings or _t - float(_mine.at) > 1.0:
		_mine = {many = kitchen.comings, at = _t,
				covers = kitchen.having("covers"), packs = kitchen.having("packs").filter(func(it: Item) -> bool: return it.card.packs)}
	return _mine


var _mine := {}


## Grains ask: is a lid on it? One that belongs on it lies on its rim
func shuts(v: Item) -> bool:
	for f: PotFlip in flips.values():                        # one lies on the other
		if (v.id == f.pot or v.id == f.tray) and not f.opened:
			return true
	return lid_on(v) != null


func lid_on(v: Item) -> Item:
	for it in _of_mine().covers:
		if it.card.covers == v.kind and it.global_position.distance_squared_to(v.global_transform * Vector3(0, _rim(v), 0)) < 0.0012 and (it.holders.is_empty() or it.inside == v):
			return it
	return null


static func _rim(v: Item) -> float:
	return float(v.card.solid[0].wall[-1][1]) if v.card.solid[0].has("wall") else float(BLADE[-1][1])
