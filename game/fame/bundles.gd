class_name Bundles
extends Node3D
## A gift from very far away. It comes down the road in the bag of whoever brings it, tied up in a cloth; that one sets it down beside its slip and
## unties it. From then on what lies there are things like all others, and the cooks may do with them what they like.
## The cloth stays as long as something lies on it. Whoever brought it takes it along; if that one has gone already, it is folded away.
## The host says what there is and when it is open. A piece of Fame (fame.gd), which keeps and packs it.

const MODEL := "res://fame/bundle.glb"
const PAINT := "res://fame/bundle.png"
const HALF := Vector2(0.150, 0.136)          # of the open cloth
const WIDE := 0.104                          # of the bundle
const BEHIND := 0.225                        # so far behind the slips the cloth lies: a bowl still has room before it
const LATE := 7.0                            # seconds. By then it is open, or nobody is there who could do it
const SINKS := 0.13                          # seconds until one sees what was in it
## where the things lie: along the cloth, across it (+ is towards the travelers), and turned. First what only this one brings, then the big piece
const LIES := {
	dune = [[-0.072, -0.040, 20.0], [0.078, -0.048, 75.0], [0.0, 0.050, 84.0]],
	cliff = [[-0.082, -0.040, 12.0], [0.084, -0.046, -24.0], [0.0, 0.052, 84.0]],
	diver = [[-0.100, 0.000, 6.0], [-0.036, 0.012, -8.0], [0.030, 0.004, 4.0], [0.096, 0.012, -10.0]],
	frost = [[-0.082, -0.045, 0.0], [0.082, -0.045, 0.0], [0.0, 0.050, 84.0]],
	leaf = [[-0.020, -0.060, 88.0], [0.000, -0.082, 96.0], [0.010, -0.038, 82.0], [0.0, 0.050, 0.0]],
}

var fame: Node                               # a Fame, see there
var kitchen: Kitchen
var all := {}                                # traveler -> {kind, meal, at: Transform3D, open, full: the things lie on it, node, late}
var _look := 0.0


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


func _guest(n: int) -> Traveler:
	var g := kitchen.get_node_or_null("Guests") as Guests
	return g.who.get(n) if g else null


## the host: this one has something in its bag
func bring(n: int, kind: String, meal: String) -> void:
	_all(_comes, [n, kind, meal, _room(n), false])


## beside its slip, where nothing stands
func _room(n: int) -> Transform3D:
	var e := kitchen.get_node("Evening") as Evening
	var from := e.slip_place(n).origin.x
	var z := Evening.SLIP_Z - BEHIND
	var best := from
	var least := INF
	for i in 21:
		var x := clampf(from + 0.085 * ((i + 1) / 2) * (1 if i % 2 else -1), -1.20, 1.20)
		var cost := absf(x - from)
		for it in kitchen.items:
			var p := it.global_position
			if p.y > 0.9 and p.y < 1.6 and absf(p.x - x) < HALF.x + it.wide() and absf(p.z - z) < HALF.y + it.wide():
				cost += 1.0
		for o: Dictionary in all.values():
			if absf(o.at.origin.x - x) < HALF.x * 2.0:
				cost += 2.0
		if cost < least:
			least = cost
			best = x
	return Transform3D(Basis(Vector3.UP, 0.10 * sin(n * 1.7)), Vector3(best, Kitchen.TOP, z))


@rpc("authority", "reliable")
func _comes(n: int, kind: String, meal: String, at: Transform3D, open: bool) -> void:
	if all.has(n) or not Specials.is_one(kind):
		return
	var node := Node3D.new()
	add_child(node)
	node.global_transform = at
	for part: String in ["Tied", "Open"]:
		var m := Paint.part(MODEL, part)
		m.material_override = Paint.mat(PAINT, 0.0, Specials.ALL[kind].cloth)
		m.visible = (part == "Open") == open
		node.add_child(m)
	node.visible = open
	all[n] = {kind = kind, meal = meal, at = at, open = open, node = node, late = 0.0, full = open}


func _process(dt: float) -> void:
	_look -= dt
	for n: int in all.keys():
		var b: Dictionary = all[n]
		var t := _guest(n)
		if t and t.offers.get("node") != b.node:                # a friend who came later, or a saved evening: that one is new here
			t.offers = {node = b.node, at = b.at, wide = WIDE, open = b.open, bare = bare.bind(n), folds = _rolls_up.bind(b.node), gone = _taken.bind(n)}
			if not t.unties.is_connected(_untied):
				t.unties.connect(_untied.bind(n))
		if not kitchen.host():
			continue
		if not b.open:
			if t == null or Guests.is_off(t) or t.laid and t.state != "ordering":
				b.late += dt
				if b.late > LATE:
					_untied(n)
		elif _look <= 0.0 and (t == null or Guests.is_off(t)) and bare(n):
			_all(_folds, [n])
	if _look <= 0.0:
		_look = 0.5


## its hands are at the knot. Only the host says what was in there
func _untied(n: int) -> void:
	if not kitchen.host() or not all.has(n) or all[n].open:
		return
	var b: Dictionary = all[n]
	var out := []
	var carries: Dictionary = Specials.ALL[b.kind].meals[b.meal][3]
	var i := 0
	var ids := {}
	for kind: String in carries:
		for k: int in carries[kind]:
			var p: Array = LIES[b.kind][i if kind == Specials.ALL[b.kind].rare else -1]
			i += 1
			var id := kitchen.new_id()
			while ids.has(id):
				id += 1
			ids[id] = true
			var turn: Vector3 = Cards.all[kind].get("lay", Vector3.ZERO)
			out.append([kind, id, b.at * Transform3D(Basis(Vector3.UP, deg_to_rad(p[2])) * Basis.from_euler(turn * PI / 180.0), Vector3(p[0], 0.008 if turn == Vector3.ZERO else 0.018, p[1]))])
	_all(_opens, [n, out])


@rpc("authority", "reliable")
func _opens(n: int, things: Array) -> void:
	if not all.has(n) or all[n].open:
		return
	var b: Dictionary = all[n]
	b.open = true                                               # and a moment later `full`
	var t := _guest(n)
	if t:
		t.offers.open = true
		if t._gift == b.node:                                   # a little behind here
			t._gift = null
	var node: Node3D = b.node
	node.visible = true
	node.global_transform = b.at
	var tied: Node3D = node.get_child(0)
	var open: Node3D = node.get_child(1)
	open.visible = true
	open.scale = Vector3(0.55, 1.0, 0.55)
	var w := node.create_tween().set_parallel()
	w.tween_property(tied, "scale", Vector3(1.25, 0.10, 1.2), 0.24).set_ease(Tween.EASE_IN)
	w.tween_property(open, "scale", Vector3.ONE, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	w.chain().tween_callback(tied.hide)
	var tells: String = Specials.ALL[b.kind].tells
	await get_tree().create_timer(SINKS).timeout
	if not is_inside_tree() or not all.has(n):
		return
	var g := kitchen.get_node_or_null("Guests") as Guests
	for p: Array in things:
		if kitchen.thing(p[1]):
			continue
		var it := kitchen.make(p[0], p[1], p[2])
		if kitchen.host() and g:
			g._left[it.id] = true                                # it is for the cooks: nobody eats it off the counter
	all[n].full = true
	kitchen.say(tells, 7.0)
	fame.opened.emit(n)


## nothing lies on the cloth any more
func bare(n: int) -> bool:
	if not all.has(n) or not all[n].full:
		return false
	var back: Transform3D = (all[n].at as Transform3D).affine_inverse()
	return not kitchen.items.any(func(it: Item) -> bool:
		var p := back * it.global_position
		return absf(p.x) < HALF.x + 0.02 and absf(p.z) < HALF.y + 0.02 and p.y > -0.05 and p.y < 0.20 and it.holders.is_empty())


@rpc("authority", "reliable")
func _folds(n: int) -> void:
	if not all.has(n):
		return
	var node: Node3D = all[n].node
	all.erase(n)
	if node.visible:
		Sfx.play("rustle", node.global_position, 0.6)
	_rolls_up(node)
	node.create_tween().tween_callback(node.queue_free).set_delay(0.45)


func _rolls_up(node: Node3D) -> void:
	var open: Node3D = node.get_child(1)
	var w := open.create_tween()
	w.tween_property(open, "scale", Vector3(0.30, 3.0, 0.9), 0.22).set_ease(Tween.EASE_IN)
	w.tween_property(open, "scale", Vector3(0.28, 3.0, 0.25), 0.20).set_ease(Tween.EASE_OUT)


## it has it in its bag again
func _taken(n: int) -> void:
	if all.has(n):
		all[n].node.queue_free()
		all.erase(n)


func pack() -> Array:
	return all.keys().map(func(n: int) -> Array: return [n, all[n].kind, all[n].meal, all[n].at, all[n].open])


func unpack(list: Array) -> void:
	for n: int in all.keys():
		_taken(n)
	for p: Array in list:
		_comes(p[0], p[1], p[2], p[3], p[4])
