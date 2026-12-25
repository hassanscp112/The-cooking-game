class_name Knocking
extends Node
## Knocks the seeds out of a pomegranate. A half, or any other piece of it, is picked up, turned with its cut side down and knocked on:
## with every knock red seeds rain onto the board. What stays is a heap of seeds, a food like any other, and the empty rind.
##
## Everybody hears once that it begins. From then on every device plays the same four knocks by itself. The two things that come out of it
## lie at their last place from the first moment on, only what you see of them is still on its way.

const LIFT := 0.30                # seconds: up and over
const HITS: Array[float] = [0.38, 0.55, 0.72, 0.89]
const DOWN := 1.04                # from here on the rind is put aside
const END := 1.36
const FALL := 0.17                # seconds a seed takes, about
const HIGH := 0.115               # so far over the board it is held, its middle
const ASIDE := 0.135

var kitchen: Kitchen
var cuts: Node
var _shows := {}                  # number of the seeds -> Show
static var _all := {}             # kind -> every seed of a whole one


class Show:
	var food: Food                # the seeds
	var rind: Food
	var guise: MeshInstance3D     # until the first knock it looks as it did before
	var from := Transform3D()     # where it lay
	var over := Transform3D()     # where it is held, cut side down
	var to := Transform3D()       # where the rind ends
	var shift := Vector3.ZERO     # from the rind's zero point to that of the piece as it was
	var seat := Transform3D()     # from the seeds as they grew to how they hang over the heap, in the heap's own space
	var t := 0.0
	var hits := 0


# ---------------------------------------------------------------- what can be asked

## can something be knocked out of this piece? It has to be cut open
func can(food: Food) -> bool:
	return food != null and food.traits.has("knock") and not food.seeds and food.lump != Foods.whole(food.kind) and food.form == Basis() and food.ops.is_empty() \
			and food.on_body == null and food.holders.is_empty() and food.inside == null and not open_sides(food.lump).is_empty()


## seconds since it began, or -1
func time(food: Food) -> float:
	return _shows[food.id].t if food and _shows.has(food.id) else -1.0


func raining(food: Food) -> bool:
	return _shows.has(food.id)


## where the piece is held now, in the world, and its middle in there
func held(food: Food) -> Transform3D:
	return _pose(_shows[food.id])


func rind_of(food: Food) -> Food:
	return _shows[food.id].rind if _shows.has(food.id) else null


## the flat cuts it was made with: [which way out, how far], in the whole food
static func open_sides(l: Lump) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in range(0, l.t.size(), 3):
		var k := l.t[i]
		if l.uv[k].x > -0.5:
			continue
		var n := l.n[k]
		if not out.any(func(o: Vector4) -> bool: return Vector3(o.x, o.y, o.z).dot(n) > 0.9995):
			out.append(Vector4(n.x, n.y, n.z, n.dot(l.p[k])))
	return out


## what was in there: every seed whose middle is on this side of all cuts
static func seeds_in(kind: String, sides: Array[Vector4]) -> Lump:
	if not _all.has(kind):
		_all[kind] = Foods.body(kind, Foods.ALL[kind].knock.seeds).islands()
	var l := Lump.new()
	for one: Lump in _all[kind]:
		if sides.all(func(s: Vector4) -> bool: return Vector3(s.x, s.y, s.z).dot(one.middle) < s.w):
			l.join(one)
	if l.t:
		l.weigh()
	return l


static func rind_in(kind: String, sides: Array[Vector4]) -> Lump:
	var l := Foods.whole(Foods.ALL[kind].knock.rind)
	for s in sides:
		var two := l.cut(Vector3(s.x, s.y, s.z), s.w)
		if not two.is_empty():
			l = two.under
	return l


# ---------------------------------------------------------------- doing it

## Whoever holds the knife calls it. `right`: to the right of the cook, `ahead`: away from them
func open(food: Food, right: Vector3, ahead: Vector3) -> bool:
	if not can(food):
		return false
	kitchen.claim(food)
	var id := kitchen.new_id()
	var c := food.global_transform * food.heart()
	var low := food.low()
	var over := _cut_side_down(food, Vector3(c.x, low + HIGH, c.z))
	var to := _place_for(food, c, right, ahead)
	if not apart(food, id, kitchen.me(), over, to, low):
		return false
	if kitchen.linked() and kitchen.multiplayer.get_peers():
		_hear_knock.rpc(food.id, food.cuts - 1, id, over, to, low)
	return true


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_knock(id: int, count: int, rind: int, over: Transform3D, to: Transform3D, low: float) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not kitchen.cooks.has(who) or not over.is_finite() or not to.is_finite() or not is_finite(low):
		return
	var food := kitchen.thing(id) as Food
	if food == null or food.cuts != count or kitchen.thing(rind) or not apart(food, rind, who, over.orthonormalized(), to.orthonormalized(), low):
		cuts._differ()


func _cut_side_down(food: Food, at: Vector3) -> Transform3D:
	var most := Vector3.DOWN
	var wide := 0.0
	var l := food.lump
	for s in open_sides(l):                                  # its widest cut
		var n := Vector3(s.x, s.y, s.z)
		var sum := 0.0
		for i in range(0, l.t.size(), 3):
			if l.uv[l.t[i]].x < -0.5 and l.n[l.t[i]].dot(n) > 0.9995:
				sum += (l.p[l.t[i + 1]] - l.p[l.t[i]]).cross(l.p[l.t[i + 2]] - l.p[l.t[i]]).length()
		if sum > wide:
			wide = sum
			most = n
	var now := food.global_basis.orthonormalized()
	var b := Basis(Dice._arc((now * most).normalized(), Vector3.DOWN)) * now
	return Transform3D(b, at - b * food.heart())


## Where the rind ends: beside the heap, where nothing lies yet, open side up. Not over the edge of the board, there it would slide off
func _place_for(food: Food, c: Vector3, right: Vector3, ahead: Vector3) -> Transform3D:
	var best := c
	var least := INF
	for k in 9:
		var way := (ahead - right * 0.5).rotated(Vector3.UP, [0.0, 0.5, -0.5, 0.95, -0.95, 1.4, -1.4, 1.9, -1.9][k]).normalized()
		var p := c + way * ASIDE
		var bad := 0.25 * k
		var gap := kitchen.table_gap(Vector2(p.x, p.z))
		if gap > -0.05:
			bad += 20.0
		var high := kitchen.top_at(Vector2(p.x, p.z))
		for it in kitchen.items:
			var tray: Vector3 = it.card.get("tray", Vector3.ZERO)
			if tray and it.holders.is_empty() and it.global_basis.y.y > 0.9 and absf(it.global_position.y - c.y) < 0.12:
				var on := it.to_local(p)
				var over := maxf(absf(on.x) - tray.x, absf(on.z) - tray.z)
				if over < 0.0:
					high = it.to_global(Vector3(on.x, tray.y, on.z)).y
				if absf(over) < 0.05:
					bad += 3.0
			elif it != food and it.holders.is_empty() and it.inside == null and it.kind != "board" and absf(it.global_position.y - c.y) < 0.12:
				var free := Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() - 0.055 - it.round_part()
				bad += maxf(0.0, -free) * 60.0
		if bad < least:
			least = bad
			best = Vector3(p.x, high, p.z)
	var up := _cut_side_down(food, Vector3.ZERO).basis
	up = Basis(ahead.cross(Vector3.UP).normalized(), PI) * up            # turned over
	return Transform3D(up, best)


## The same on every device, also for a friend who comes later: then without `over`, and nothing moves
func apart(food: Food, id: int, who: int, over := Transform3D(), to := Transform3D(), low := INF) -> bool:
	if not food.traits.has("knock") or food.seeds or food.lump == Foods.whole(food.kind) or food.ops:
		return false
	var kind := food.kind
	var sides := open_sides(food.lump)
	var inner := seeds_in(kind, sides)
	if inner.t.is_empty():
		return false
	var shell := rind_in(kind, sides)
	var live := low != INF
	cuts._story.append([food.id, PackedInt32Array([id]), 0.0, id, true, food.root, kind, "knock"])
	cuts._numbers[id] = true
	var s := Show.new()
	s.from = food.global_transform
	var was := food.mid
	var rind: Food = cuts._sprout(food, shell, id, who, food.traits.knock.rind)
	rind.root = food.root
	rind.cuts = 1
	if live:
		s.guise = MeshInstance3D.new()
		s.guise.mesh = food.skin.mesh
		s.guise.material_override = food._paint.duplicate()
		s.guise.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	food.cuts += 1
	food.reshape(inner, inner.middle)
	food.seeds = true
	if not live:
		return true
	var c := over * food.heart()
	var lowest := INF
	for q in food._pts:
		lowest = minf(lowest, q.y)
	_lay(food, Transform3D(Basis(), Vector3(c.x, low - lowest + 0.0005, c.z)))
	lowest = INF
	for q in rind._pts:
		lowest = minf(lowest, (to.basis * q).y)
	_lay(rind, Transform3D(to.basis, to.origin + Vector3.UP * (0.002 - lowest)))
	s.food = food
	s.rind = rind
	s.over = over
	s.to = rind.global_transform
	s.shift = was - shell.middle
	s.seat = food.global_transform.affine_inverse() * over * Transform3D(Basis(), inner.middle - was)
	rind.add_child(s.guise)
	rind.skin.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rind.skin.visible = false
	food.skin.visible = false
	_shows[food.id] = s
	var up := Vector3.UP * 2.45                                # they tumble into a heap, see Mincer
	cuts.mincer._add(food, Vector4(up.x, up.y, up.z, float((food.id * 7) % 9973)))
	_draw(s)
	set_process(true)
	return true


func _lay(piece: Food, at: Transform3D) -> void:
	piece.global_transform = at
	piece.hear(at, Vector3.ZERO)
	piece.reset_physics_interpolation()
	piece.linear_velocity = Vector3.ZERO
	piece.angular_velocity = Vector3.ZERO
	piece.sleeping = false


## the seeds are ready to be drawn: they come from up there
func above(food: Food, d: Dice) -> void:
	var s: Show = _shows[food.id]
	for r in d.was.size():
		d.was[r] = s.seat


# ---------------------------------------------------------------- while it goes on

## the piece as it was, in the world
func _pose(s: Show) -> Transform3D:
	var up := smoothstep(0.0, 1.0, s.t / LIFT)
	var p := _between(s.from, s.over, up, 0.03)
	if s.t < DOWN:
		for h in HITS:                                          # each knock pushes it down a little, and it comes back
			var q := s.t - h
			if q > 0.0:
				p.origin.y -= 0.011 * exp(-q * 22.0)
				p = p * Transform3D(Basis(Vector3.RIGHT, 0.10 * exp(-q * 20.0) * sin(q * 60.0)), Vector3.ZERO)
		return p
	var on := smoothstep(0.0, 1.0, (s.t - DOWN) / (END - DOWN))
	return _between(s.over, s.to * Transform3D(Basis(), s.shift), on, 0.02)


static func _between(a: Transform3D, b: Transform3D, k: float, hop: float) -> Transform3D:
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)
	return Transform3D(Basis(q), a.origin.lerp(b.origin, k) + Vector3.UP * hop * sin(PI * k))


func _draw(s: Show) -> void:
	var on := s.rind.global_transform.affine_inverse() * _pose(s)
	if is_instance_valid(s.guise):
		s.guise.transform = on
	s.rind.skin.transform = on * Transform3D(Basis(), -s.shift)


func _process(dt: float) -> void:
	for id: int in _shows.keys():
		var s: Show = _shows[id]
		var ok := is_instance_valid(s.food) and is_instance_valid(s.rind)
		s.t += dt
		if not ok or s.t >= END or s.rind.holders or s.food.holders or s.rind.inside or s.food.inside:
			_finish(id)
			continue
		s.rind.keep_still()
		s.rind.leave_alone()
		s.food.leave_alone()
		if s.hits < HITS.size() and s.t >= HITS[s.hits]:
			_hit(s)
		s.food._paint.set_shader_parameter("rain", maxf(0.0, s.t - HITS[0]) + 0.0001)
		_draw(s)
	if _shows.is_empty():
		set_process(false)


func _hit(s: Show) -> void:
	if s.hits == 0:                                           # from here on it is a rind, and seeds
		if is_instance_valid(s.guise):
			s.guise.queue_free()
		s.rind.skin.visible = true
		s.food.skin.visible = true
	s.hits += 1
	var at := s.food.global_position
	Sfx.play("slap", at, 0.75, 0.86 + 0.05 * s.hits)
	Sfx.play("seeds", at, 0.9, 1.0)
	cuts._spray(s.food, at + Vector3.UP * 0.02)


func _finish(id: int) -> void:
	var s: Show = _shows[id]
	_shows.erase(id)
	if is_instance_valid(s.rind):
		if is_instance_valid(s.guise):
			s.guise.queue_free()
		s.rind.skin.visible = true
		s.rind.skin.transform = Transform3D()
		s.rind.skin.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		s.rind.sleeping = false
	if is_instance_valid(s.food):
		s.food.skin.visible = true
		s.food._paint.set_shader_parameter("rain", 0.0)
		s.food.chips_go(1.0)


## everything is put away: nothing is on its way any more
func forget() -> void:
	for id: int in _shows.keys():
		_finish(id)
