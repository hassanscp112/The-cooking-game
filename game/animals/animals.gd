class_name Animals
extends Node3D
## Whole animals. A raw one lies on the bench beside the spit. Both hands carry it: on to the spit, where it turns with the bar and roasts from the skin
## inwards, or to a table. Raw or roasted, the cleaver takes it apart, and every part is a food like any other from then on.
##
## Who does what: animal.gd is what the parts hang on, limb.gd a part, crust.gd what the fire did to it, bench.gd the bench. Which animals there are
## stands in part.gd. The spit belongs to spit/, the cutting to cutting/. Every device cooks for itself, the host's crust counts.

const FIRST := 39300                         # numbers of the first animal and its parts. Those that come later get new ones from the host
const CLEAVER := FIRST + 90                  # the one in the slit of the bench
const SOON := 25.0                           # seconds until another one is brought when the last is gone
const STEP := 0.12                           # each part looks at the fire this often, one after the other
const TELL := 0.25
const JUDGE := 0.5
const TURN := Basis(Vector3.UP, PI)

var kitchen: Kitchen
var bench: AnimalBench
var all: Array[Animal] = []
var _mount: Mount                            # what hangs on the spit
var _next := 0                               # whose turn it is to be cooked
var _cooked := {}                            # number of a limb -> when, seconds
var _now := 0.0
var _tell := 0.0
var _told := 0
var _judge := 0.0
var _gone := 0.0
var _drip := 0.0
var _hands := -1.0                           # when the free hand has caught something
var _loose: Array[Limb] = []                 # what came off: none of it falls from the bench


## the animal as the spit knows it
class Mount:
	extends Node3D
	var animal: Animal

	func heavy() -> float:
		return animal.kilos()

	func wide() -> float:
		return 0.20

	func turned(_a: float, _dt: float) -> void:
		pass


static func at(k: Kitchen) -> Animals:
	return k.get_node_or_null("Animals") as Animals


static func plan(kind: String) -> Array:
	return Cards.all[kind].plan


func _ready() -> void:
	bench = AnimalBench.make()
	add_child(bench)
	kitchen.tables.append(bench)
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % ["wood", "log_end", "bark"][i]))
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night:
			n.night.lit(m)
	var look := Paint.part("res://animals/bench.glb", "Bench")
	look.material_override = m
	look.layers = 2
	bench.add_child(look)
	for x: float in [-0.42, 0.0, 0.42]:
		var p := bench.to_global(Vector3(x, 0, 0))
		kitchen.blocks.append(Vector3(p.x, p.z, 0.25))
	var cuts := kitchen.get_node_or_null("Cuts")
	if cuts:
		cuts.off_body.connect(_came_off)
	kitchen.child_entered_tree.connect(_new_piece)
	if Cards.all.has("cleaver"):
		kitchen.make("cleaver", CLEAVER, bench.slit()).shelve(true)
	_bring("sheep", range(FIRST, FIRST + 10), _on_bench())


func _exit_tree() -> void:
	if spit() and spit().is_inside_tree() and _mount and spit().load_ == _mount:
		spit().take_off()
	if _mount:
		_mount.queue_free()


func spit() -> Spit:
	return kitchen.get_node_or_null("Spit") as Spit


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ------------------------------------------------------------ bringing one

## on every device, with the same numbers: one for itself, and one for each part
func _bring(kind: String, ids: Array, at_: Transform3D, gone := []) -> Animal:
	var a := kitchen.make(kind, ids[0], at_) as Animal
	for i in a.plan.size():
		if i in gone:
			continue
		var l := kitchen.thing(ids[i + 1]) as Limb
		if l == null:
			l = kitchen.make(a.plan[i].kind, ids[i + 1], at_ * a.plan[i].at)
		_hang(a, i, l)
	all.append(a)
	a.shelve(true)
	return a


func _hang(a: Animal, i: int, l: Limb) -> void:
	a.limbs[i] = l
	l.sit_on(a, (a.plan[i].at as Transform3D) * Transform3D(Basis(), l.form * l.mid))
	l.process_priority = 0


func _on_bench() -> Transform3D:
	return bench.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, AnimalBench.TOP + 0.135, 0.0))


func _new_one(kind: String) -> void:
	var ids := []
	for i in plan(kind).size() + 1:
		ids.append(kitchen.new_id())
		kitchen.by_id[ids[-1]] = null                        # not given again before it is made
	for i: int in ids:
		kitchen.by_id.erase(i)
	if _friends():
		_say_new.rpc(kind, ids)
	_say_new(kind, ids)


@rpc("authority", "reliable", "call_remote", 4)
func _say_new(kind: String, ids: Array) -> void:
	if ids.any(func(i: int) -> bool: return kitchen.thing(i) != null):
		return
	var a := _bring(kind, ids, _on_bench())
	Sfx.play("soft", a.global_position, 0.7, 0.6)


# ------------------------------------------------------------ where it lies

## where it belongs when somebody who carries it points here
func home_for(it: Item, hit: Dictionary) -> Variant:
	if it.id == CLEAVER and not hit.is_empty() and bench.is_ancestor_of(hit.collider):
		return bench.slit()
	if not it is Animal or hit.is_empty():
		return null
	var c: Object = hit.collider
	var s := spit()
	if s and s.here and (c == s.stones or c == s.wheel or _near_bar(hit.position)):
		return _over_bar(it) if s.is_free() or s.load_ != _mount else null
	if c is Node and bench.is_ancestor_of(c) and _bench_free(it):
		return _on_bench()
	return null


func _near_bar(p: Vector3) -> bool:
	var q := spit().to_local(p)
	return absf(q.x) < 1.2 and absf(q.z) < 0.62 and q.y > 0.1


func _bench_free(but: Item) -> bool:
	for a in all:
		if a != but and not a.holders and bench.gap(Vector2(a.global_position.x, a.global_position.z)) <= 0.0:
			return false
	return true


## with the bar through it, its back up, its neck towards the wheel or away from it, as it is held
func _over_bar(it: Item) -> Transform3D:
	var s := spit()
	var b := (s.global_basis * Basis(Vector3.UP, PI * 0.5)).orthonormalized()
	if it.global_basis.z.dot(b.z) < 0.0:
		b = b * TURN
	return Transform3D(b, s.to_global(Vector3(0, Spit.HIGH, 0)))


## a hand has let go of it here
func put_down(a: Animal) -> void:
	var s := spit()
	var to := a.global_transform
	if s and (s.is_free() or s.load_ != _mount) and to.origin.distance_to(s.to_global(Vector3(0, Spit.HIGH, 0))) < 0.05:
		var back := to.basis.z.dot((s.global_basis * Basis(Vector3.UP, PI * 0.5)).z) < 0.0
		if _friends():
			_say_on.rpc(a.id, s.angle, back)
		_put_on(a, s.angle, back)
	elif to.origin.distance_to(_on_bench().origin) < 0.08:
		if _friends():
			_say_lies.rpc(a.id)
		_say_lies(a.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_on(id: int, angle: float, back: bool) -> void:
	var a := kitchen.thing(id) as Animal
	if a and is_finite(angle):
		_put_on(a, angle, back)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_lies(id: int) -> void:
	var a := kitchen.thing(id) as Animal
	if a and a.seat_on == null:
		a.shelve(true)


func _put_on(a: Animal, angle: float, back: bool) -> void:
	var s := spit()
	if s == null or _mount and s.load_ == _mount:
		return
	if not s.is_free() and not _clear():
		return
	_mount = Mount.new()
	_mount.animal = a
	var seat := Node3D.new()
	seat.basis = Basis(Vector3.BACK, -angle) * (TURN if back else Basis())
	_mount.add_child(seat)
	s.put_on(_mount)
	a.seat_on = seat
	a.skin.visible = true
	a.settle()
	Sfx.play("wood", a.global_position, 0.7, 0.6)
	Sfx.play("creak", a.global_position, 0.5, 0.7)


## The roll of shawarma that turned there goes on the lower board of the bench. Whoever presses on it hangs it back once the bar is free
func _clear() -> bool:
	var w := kitchen.get_node_or_null("Shawarma")
	return w != null and w.put_away(bench.below())


## somebody has it in both hands
func taken(a: Animal) -> void:
	a.skin.visible = false
	if a.seat_on == null:
		return
	a.seat_on = null
	a.fire = 0.0
	var s := spit()
	if s and _mount and s.load_ == _mount:
		s.take_off()
	if _mount:
		_mount.queue_free()
	_mount = null
	for l in a.limbs:
		if is_instance_valid(l):
			l.set_fire(0.0)
	a.settle()


func on_spit() -> Animal:
	return _mount.animal if _mount and is_instance_valid(_mount.animal) else null


# ------------------------------------------------------------ over the fire

func _physics_process(dt: float) -> void:
	for i in range(_loose.size() - 1, -1, -1):
		var l: Variant = _loose[i]
		if not is_instance_valid(l) or l.is_queued_for_deletion():
			_loose.remove_at(i)
		elif l.homing > 0.0:
			l.home_in(dt)
		elif not l.freeze and l.mine() and l.holders.is_empty() and not l.sleeping:
			_keep(l)


## a shoulder that rolls over the edge of the bench thinks better of it
func _keep(l: Limb) -> void:
	var q := bench.to_local(l.global_position)
	var off := Vector3(signf(q.x) * maxf(0.0, absf(q.x) - AnimalBench.HALF_.x + 0.05), 0, signf(q.z) * maxf(0.0, absf(q.z) - AnimalBench.HALF_.y + 0.05))
	if off == Vector3.ZERO or off.length() > 0.40 or q.y > AnimalBench.TOP + 0.35 or q.y < AnimalBench.TOP - 0.45 or l.linear_velocity.length() > 3.0:
		return
	var v := bench.to_global(-off.normalized() * 0.55) - bench.global_position
	l.linear_velocity.x = v.x
	l.linear_velocity.z = v.z
	if q.y < AnimalBench.TOP + 0.05:
		l.linear_velocity.y = maxf(l.linear_velocity.y, 1.5)


func _process(dt: float) -> void:
	_now += dt
	var a := on_spit()
	if a:
		_roast(a, dt)
	var tool := kitchen.thing(CLEAVER)
	if tool and tool.holders.is_empty() and not tool.shelved and tool.carrier == null and tool.global_position.distance_to(bench.slit().origin) < 0.02:
		tool.global_transform = bench.slit()
		tool.shelve(true)
	if not kitchen.host():
		return
	all = all.filter(func(x: Variant) -> bool: return is_instance_valid(x) and not x.is_queued_for_deletion())
	_gone = 0.0 if all else _gone + dt
	if _gone > SOON and _bench_free(null) and not kitchen.items.any(func(it: Item) -> bool: return it.holders.is_empty() and bench.gap(Vector2(it.global_position.x, it.global_position.z)) <= 0.0 and it.global_position.y < bench.top + 0.4):
		_gone = 0.0
		_new_one("sheep")


## one part after the other
func _roast(a: Animal, dt: float) -> void:
	var s := spit()
	if s == null or a.limbs.is_empty():
		return
	_next = (_next + 1) % a.limbs.size()
	var l: Limb = a.limbs[_next] if is_instance_valid(a.limbs[_next]) else null
	if l and l.on_body == a:
		var secs: float = _now - _cooked.get(l.id, _now)
		if secs >= STEP or not _cooked.has(l.id):
			_cooked[l.id] = _now
			_cook(a, l, s, minf(secs, 1.0))
	if kitchen.host():
		_tell += dt
		if _tell > TELL and _friends():
			_tell = 0.0
			_told = (_told + 1) % a.limbs.size()
			var o: Limb = a.limbs[_told] if is_instance_valid(a.limbs[_told]) else null
			if o and o.crust.touched:
				_say_crust.rpc(o.id, o.crust.pack())
		_judge += dt
		if _judge > JUDGE / a.limbs.size():
			_judge = 0.0
			if l and l.on_body == a and l.crust.touched:
				_say_done(l)


func _cook(a: Animal, l: Limb, s: Spit, secs: float) -> void:
	var n := l.net
	var at_ := l.global_transform * Transform3D(Basis(), -(l.form * l.mid))
	var down := (Vector3.DOWN * at_.basis).normalized()
	var heats := PackedFloat32Array()
	heats.resize(RoastCrust.ALONG)
	var bar := s.to_local(a.global_position).y
	for j in range(0, RoastCrust.ALONG, 2):
		var p := s.to_local(at_ * n.edge(j, down))
		p.y = minf(p.y, bar - 0.105)           # what is thin hangs higher over the embers, but the hot air rises round it: neck and tail don't stay pale
		heats[j] = sqrt(s.rises(p))       # hot air fills the place between the embers and all of it: a thin loin is not left out
	for j in range(1, RoastCrust.ALONG, 2):
		heats[j] = (heats[j - 1] + heats[mini(j + 1, RoastCrust.ALONG - 2)]) * 0.5
	l.crust.cook(n, secs, heats, down, func(i: int) -> bool: return not is_instance_valid(a.limbs[i]) or a.limbs[i].on_body != a)
	l.crust.show()
	l.set_fire(l.crust.hot)
	a.fire = maxf(l.crust.hot, a.fire - 0.02)
	# fat that has gone clear runs down and drips off where it hangs lowest
	_drip += l.crust.hot * secs * 0.8 * smoothstep(0.08, 0.35, l.crust.brown_all())
	if _drip > 0.6:
		_drip = randf_range(-0.3, 0.1)
		s.drip(at_ * n.row[randi() % RoastCrust.ALONG] + Vector3.DOWN * 0.08)


## the kitchen's own rules for food hear how done and brown it is. Only the host says it
func _say_done(l: Limb) -> void:
	var m := Morsels.at(kitchen)
	if m == null:
		return
	var by := l.by_crust()
	var more := maxf(0.0, m.of(l).done - l.had) if not l.on_body else 0.0
	l.had = by[0]
	m.tell(l, {done = by[0] + more, brown = by[1], black = by[2], how = "spit", heat = 30.0 + 55.0 * minf(1.0, by[0])})


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _say_crust(id: int, b: PackedByteArray) -> void:
	var l := kitchen.thing(id) as Limb
	if l and l.on_body:
		l.crust.unpack(b)


# ------------------------------------------------------------ taking it apart

## something has come off an animal, on every device
func _came_off(body: Item, part: Food, piece: Food) -> void:
	var a := body as Animal
	if a == null or not part is Limb:
		return
	(piece as Limb).set_fire(0.0)
	_loose.append(piece)
	var i := a.limbs.find(part)
	var mine := piece.mine()
	if piece == part and i >= 0:
		a.limbs[i] = null
		if mine:
			var cuts := kitchen.get_node("Cuts")
			for k: int in a.plan[i].holds:
				if is_instance_valid(a.limbs[k]) and a.limbs[k].on_body == a:
					cuts.take_off.call_deferred(a.limbs[k])
			if a.left_on() == 1:
				for l in a.limbs:
					if is_instance_valid(l) and l.on_body == a:
						cuts.take_off.call_deferred(l)
	if kitchen.host():
		_later.call_deferred(part, piece)
	if mine and a.seat_on:
		_catch(piece, a)
	if a.left_on() == 0:
		_empty(a)


func _later(part: Food, piece: Food) -> void:
	for l: Variant in [part, piece]:
		if is_instance_valid(l) and l is Limb and l.crust.touched:
			_say_done(l)


## nothing hangs on it any more
func _empty(a: Animal) -> void:
	taken(a)
	all.erase(a)
	kitchen.remove_item.call_deferred(a.id)


## over the fire nothing may fall into the embers: a big part stays in the free hand, the rest lands on the bench
func _catch(piece: Food, _a: Animal) -> void:
	var cook := kitchen.my_cook()
	for h in cook.hands:
		if h.held == null and piece.mass > 0.35 and h.side < 0.0 and _now - _hands > 0.1:
			_hands = _now
			kitchen.grab.call_deferred(h, piece, piece.grip_for(h.side, piece.to_local(h.global_position), piece.global_basis.inverse() * (cook.head - piece.global_position)))
			return
	_hop.call_deferred(piece)


## through the air to the bench
func _hop(piece: Limb) -> void:
	if not is_instance_valid(piece) or piece.holders:
		return
	piece.let_go()
	var to := bench.to_global(Vector3(_free_end(piece), AnimalBench.TOP + 0.10, randf_range(-0.05, 0.05)))
	var way := to - piece.global_position
	var side := way.cross(Vector3.UP).normalized()                       # round the cook, on the side where there is nobody
	var me := kitchen.my_cook().head - piece.global_position
	piece.fly(Vector3.UP, Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3)))
	piece.leap(to, 0.8, side * (0.55 if side.dot(me - way * 0.5) < 0.0 else -0.55))


## where along the bench there is most room
func _free_end(but: Item) -> float:
	var best := 0.0
	var most := -1.0
	for x: float in [-0.42, 0.40, -0.21, 0.19, 0.0]:
		var p := bench.to_global(Vector3(x, AnimalBench.TOP, 0))
		var room := 0.6
		for it in kitchen.items:
			if it != but and not it.shelved and it.holders.is_empty():
				var q: Vector3 = it.goal() if it is Limb else it.global_position
				room = minf(room, q.distance_to(p))
		if room > most + 0.02:
			most = room
			best = x
	return best


## a piece that was cut from another has its own place in the crust, so it is as done as it is there
func _new_piece(n: Node) -> void:
	if n is Limb and n.root != n.id:
		_loose.append(n)
		if kitchen.host():
			_after_cut.call_deferred(n)


func _after_cut(n: Limb) -> void:
	if not is_instance_valid(n) or not n.crust.touched:
		return
	_say_done(n)
	for it in kitchen.items:
		if it is Limb and it.root == n.root and it != n and it.on_body == null and it.crust == n.crust:
			_say_done(it)


# ------------------------------------------------------------ friends who come later, and the start

func pack() -> Dictionary:
	var out := {animals = [], crusts = []}
	for a in all:
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			var ids := []
			for l in a.limbs:
				ids.append(l.id if is_instance_valid(l) and l.on_body == a else -1)
			out.animals.append([a.kind, a.id, ids, a.shelved, a.seat_on != null, spit().angle if a.seat_on else 0.0, a.seat_on.transform.basis if a.seat_on else Basis()])
	var seen: Array[RoastCrust] = []
	for it in kitchen.items:
		if it is Limb and it.crust.touched:
			var i := seen.find(it.crust)
			if i < 0:
				seen.append(it.crust)
				out.crusts.append([it.crust.pack(), []])
				i = seen.size() - 1
			out.crusts[i][1].append(it.id)
	return out


func unpack(w: Dictionary) -> void:
	for a in all:
		if is_instance_valid(a):
			taken(a)
	all.clear()
	for n: Array in w.animals:
		var a := kitchen.thing(n[1]) as Animal
		if a == null:
			continue
		for i in a.limbs.size():
			a.limbs[i] = null
			var l := kitchen.thing(n[2][i]) as Limb if n[2][i] >= 0 else null
			if l:
				_hang(a, i, l)
		all.append(a)
		a.shelve(n[3])
		if n[4]:
			_put_on(a, 0.0, false)
			if a.seat_on:
				a.seat_on.basis = n[6]
	for n: Array in w.crusts:
		var c := RoastCrust.new()
		c.unpack(n[0])
		for id: int in n[1]:
			var l := kitchen.thing(id) as Limb
			if l:
				l.take_crust(c)
				l.had = l.by_crust()[0]


## starting over: a whole raw one lies on the bench. Only the host is asked
func tidy() -> void:
	if all.size() == 1 and all[0].shelved and all[0].left_on() == all[0].plan.size() and not all[0].limbs.any(func(l: Limb) -> bool: return l.crust.touched):
		return
	for it in kitchen.items.duplicate():
		if it is Limb or it is Animal:
			kitchen.vanish(it)
	_loose.clear()
	_gone = 0.0
	_new_one("sheep")
