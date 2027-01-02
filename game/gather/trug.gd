class_name Trug
extends Item
## A basket for the forest. It hangs on your left arm, so both hands stay free, and it swings when you run. What is in it is only a list, drawn
## as one heap; a thing out of it becomes a real thing again as soon as somebody takes it, or when the basket is tipped out.

const FLOOR := 0.014
const AX := 0.150                # half its width and length at the rim, metres. The arm goes along Z
const AZ := 0.205
const BRIM := 0.140
const HIGHEST := 0.205           # nothing's middle lies higher than this
const MOST := 40
const HANDLE := 0.372            # how high its handle is
const SLEEVE := 0.050            # the handle lies on the arm, not in it
const BACK := Vector3(-0.13, 1.02, 0.37)      # while both hands work it hangs behind you, out of your sight: its handle, seen from between your feet
const SIDE := Vector3(-0.56, 0.98, 0.06)      # and it goes there round your side
const OUT := Vector3(-0.36, -0.24, -0.42)     # and where the arm holds it while it is filled at a crate, seen from the head
const DRAWN := 26                # so many of the heap are drawn, the topmost

var things: Array[Dictionary] = []      # kind, data (what a fish or so must know about itself), at (Vector4: place and radius), turn, air
var worn := 0                    # on whose arm, 0 nobody's
var hooked := false
var hook := -1                   # and on which one, see Gather.hooks
var left := 0.0                  # seconds it has been standing somewhere, empty and forgotten
var _heap := Node3D.new()
var _box := CollisionShape3D.new()
var _dirty := false
var _bob := Vector3.INF          # the basket's weight, as a pendulum under the arm
var _bob_v := Vector3.ZERO
var _from := Transform3D()
var _t := 9.0                    # seconds since it was taken or put down
var _to := Transform3D()
var _held_at := Transform3D()    # somebody tips it out, here
var _held_t := 0.0
var _tilted := 0.0
var _dip := Vector2.ZERO         # it gives a little when something falls in
var _step := 0.0
var _away := 0.0                 # 0 on the arm, 1 on your back
var _rest := 9.0                 # seconds since both hands had work
var fills := 0.0                 # 1: its cook fills it at a crate and holds it out in front, where one sees it
var fill_t := 0.0                # seconds that goes on after the last one
var aside := 0.0                 # 1: its cook looks at something on the ground to take


func _dress() -> void:
	super()
	skin.material_override = Paint.mat(Gather.PAINT)
	add_child(_heap)
	_box.shape = BoxShape3D.new()
	add_child(_box)
	_draw()


func settle() -> void:
	shelved = true
	super()
	if worn:
		collision_layer = CARRIED
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func one_of_many() -> bool:
	return false


func pace() -> Vector3:                                      # it hangs or stands: nobody has to catch it
	return Vector3.ZERO


# ---------------------------------------------------------------- what is in it

## may this thing go in?
static func likes(it: Item, k: Kitchen) -> bool:
	if it.card.has("trug"):                                  # its card says so: a fish does, a spoonful of butter doesn't
		return it.card.trug
	if not it.card.get("food", false) or it.is_vessel() or it is Dough:
		return false
	if it is Food and (it.cuts > 0 or it.root != it.id):
		return false
	var m := Morsels.at(k)
	return m == null or not m.all.has(it.id)


## is there room for one more of these?
func room(what: String) -> bool:
	if _stiff(what):
		return things.size() < 20 and not things.any(func(e: Dictionary) -> bool: return _stiff(e.kind))
	return things.size() < MOST and _drop(Gather.model(what).r).y < HIGHEST


## and for so many of them? `without`: as if those weren't there
func holds(what: String, n: int, without := Callable()) -> bool:
	if without.is_valid():
		var all := things
		things = all.filter(func(e: Dictionary) -> bool: return not without.call(e.kind))
		var fits := holds(what, n)
		things = all
		return fits
	if things.size() + n > MOST:
		return false
	if _stiff(what):
		return n == 1 and room(what)
	var was := things.size()
	var r: float = Gather.model(what).r
	var yes := true
	for i in n:
		var p := _drop(r)
		yes = yes and p.y < HIGHEST
		if not yes:
			break
		things.append({kind = what, at = p})
	things.resize(was)
	return yes


## A long box (`stiff` on its card): it lies as the basket is long, on its floor, and the rest lies beside and on it. There is room for one
static func _stiff(what: String) -> bool:
	return Cards.all[what].get("stiff", false)


## how much room one of them takes: a ball, or a row of them for a long box
func _balls(e: Dictionary) -> Array:
	if not _stiff(e.kind):
		return [e.at]
	if not e.has("balls") or e.ball_at != e.at:
		var half: Vector3 = (Gather.model(e.kind).mesh as Mesh).get_aabb().size * 0.5
		var w := maxf(half.y, half.z)
		var far := half.x - w * 0.8
		e.ball_at = e.at
		e.balls = range(5).map(func(i: int) -> Vector4:
			var q: Vector3 = Vector3(e.at.x, e.at.y, e.at.z) + (e.turn as Basis).x * far * (i * 0.5 - 1.0)
			return Vector4(q.x, q.y, q.z, w))
	return e.balls


## The long box goes to the bottom, and what was there already moves over
func _makes_way(box: Dictionary) -> void:
	var rest := things
	things = []
	box.at = Vector4(0.0, FLOOR + Gather.model(box.kind).mesh.get_aabb().size.y * 0.5, 0.0, box.at.w)
	box.turn = Basis(Vector3.UP, PI * 0.5)
	_keep_inside(box, Gather.ends(box.kind), Gather.model(box.kind).mid)
	things.append(box)
	for e in rest:
		e.at = _drop(e.at.w)
		_keep_inside(e, Gather.ends(e.kind), Gather.model(e.kind).mid)
		things.append(e)


## where the next one comes to rest: the lowest place there is
func _drop(r: float) -> Vector4:
	var all := []
	for o in things:
		all.append_array(_balls(o))
	var best := Vector4(0, INF, 0, r)
	for k in 30:
		var q := sqrt((k + 0.5) / 30.0)
		var x := cos(k * 2.39996) * q * (AX - 0.012 - r * 0.7)
		var z := sin(k * 2.39996) * q * (AZ - 0.012 - r * 0.7)
		var out := Vector2(x / AX, z / AZ).length() + r * 0.8 / AX
		var y := FLOOR + r * 0.8 + maxf(0.0, (out - 0.76) / 0.24) * 0.030       # the sides come in towards the bottom
		for p: Vector4 in all:
			var far := (r + p.w) * 0.92
			var d := Vector2(p.x - x, p.z - z).length()
			if d < far:
				y = maxf(y, p.y + sqrt(far * far - d * d) * 0.86)
		if y + q * 0.006 < best.y - 0.0004:
			best = Vector4(x, y, z, r)
	return best


func add(what: String, data := PackedByteArray(), in_air := false) -> Dictionary:
	var n := things.size()
	var m := Gather.model(what)
	var e := {kind = what, data = data, at = _drop(m.r), air = in_air}
	var spin := fposmod(n * 2.39996 + what.length(), TAU)
	if m.long:                                               # bunches lie along the basket, heads and tails: never across each other
		spin = 0.42 * sin(n * 2.1) + (PI if n % 2 else 0.0)
	e.turn = Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, 0.35 * sin(n * 1.7)) * Basis(Vector3.BACK, 0.30 * sin(n * 2.9))
	if _stiff(what):
		_makes_way(e)
		_dirty = true
		return e
	_keep_inside(e, Gather.ends(what), m.mid)
	things.append(e)
	if not in_air:
		_dirty = true
	return e


## how wide it is inside at this height, as a part of its rim
static func _wall(y: float) -> float:
	return 0.73 + 2.5 * clampf(y, 0.0, 0.04) + 1.4 * clampf(y - 0.04, 0.0, 0.05) + 0.5 * clampf(y - 0.09, 0.0, 0.05)


## how far the points of a thing reach through the side: the way back in for the farthest of them, and how far under the floor the lowest is
static func _through(turn: Basis, at: Vector3, ends: PackedVector3Array, mid: Vector3) -> Vector3:
	var back := Vector2.ZERO
	var low := INF
	for v in ends:
		var q := at + turn * (v - mid)
		low = minf(low, q.y)
		if q.y < BRIM:
			var w := _wall(q.y)
			var far := Vector2(q.x / (AX * w), q.z / (AZ * w)).length()
			if far > 1.0:
				var by := Vector2(q.x, q.z) * (1.0 / far - 1.0)
				if by.length_squared() > back.length_squared():
					back = by
	return Vector3(back.x, maxf(0.0, FLOOR - 0.008 - low), back.y)


## Nothing sticks out through the wicker: it lies as the basket is long if it has to, and a little farther in
func _keep_inside(e: Dictionary, ends: PackedVector3Array, mid: Vector3) -> void:
	var was: Basis = e.turn
	var at := Vector3(e.at.x, e.at.y, e.at.z)
	var best := INF
	for i in 16:                                             # this way round, or another one
		var turn := Basis(Vector3.UP, i * TAU / 16.0) * was
		var p := at
		for k in 9:
			var by := _through(turn, p, ends, mid)
			if by.length_squared() < 1e-7:
				break
			p += by + Vector3.UP * (0.005 if k > 4 else 0.0)     # too long for it down there: a little higher, where it is wider
		var left_ := Vector3(1, 1, 1).dot(_through(turn, p, ends, mid).abs())
		var much := p.distance_to(at) + left_ * 80.0 + (0.004 if i else 0.0)
		if much < best:
			best = much
			e.turn = turn
			e.at = Vector4(p.x, p.y, p.z, e.at.w)
		if much < 0.004:
			break


## the last one of this kind, or the last one of all
func pop(what := "") -> Dictionary:
	for i in range(things.size() - 1, -1, -1):
		if what == "" or things[i].kind == what:
			_dirty = true
			return things.pop_at(i)
	return {}


func has_place(e: Dictionary) -> bool:
	return things.has(e)


## how this one lies in here
func place(e: Dictionary) -> Transform3D:
	var p: Vector4 = e.at
	return Transform3D(e.turn, Vector3(p.x, p.y, p.z) - e.turn * (Gather.model(e.kind).mid as Vector3))


func landed(e: Dictionary) -> void:
	e.air = false
	_dirty = true
	_dip.y += 0.22 + minf(0.5, float(Cards.all[e.kind].mass) * 2.0)
	_bob_v += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.12


## does this line of sight go in over the rim?
func seen_into(from: Vector3, way: Vector3) -> bool:
	var inv := global_transform.affine_inverse()
	var a := inv * from
	var n := inv.basis * way
	if a.y < BRIM or n.y > -0.05:
		return false
	var p := a + n * ((BRIM - a.y) / n.y)
	return Vector2(p.x / AX, p.z / AZ).length() < 0.95


## the one you point at
func at_ray(from: Vector3, way: Vector3) -> Dictionary:
	var inv := global_transform.affine_inverse()
	var a := inv * from
	var n := inv.basis * way
	var best := {}
	var near := 0.09
	for e in things:
		var p := Vector3(e.at.x, e.at.y, e.at.z)
		var along := (p - a).dot(n)
		var off := (a + n * along).distance_to(p) - float(e.at.w)
		var d := maxf(off, 0.0) - p.y * 0.3                   # the top one first
		if off < 0.05 and d < near:
			near = d
			best = e
	return best


func _draw() -> void:
	_dirty = false
	for c in _heap.get_children():
		c.queue_free()
	var top := 0.03
	var by := {}
	var order := things.filter(func(e: Dictionary) -> bool: return not e.air)
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.y > b.at.y)
	for i in order.size():
		var e: Dictionary = order[i]
		top = maxf(top, e.at.y + e.at.w * 0.6)
		if i < DRAWN:
			if not by.has(e.kind):
				by[e.kind] = []
			by[e.kind].append(place(e))
	for what: String in by:
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.mesh = Gather.model(what).mesh
		m.multimesh.instance_count = by[what].size()
		m.material_override = Gather.model(what).mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in by[what].size():
			m.multimesh.set_instance_transform(i, by[what][i])
		_heap.add_child(m)
	(_box.shape as BoxShape3D).size = Vector3(AX * 1.6, top, AZ * 1.6)
	_box.position.y = top * 0.5


# ---------------------------------------------------------------- on the arm, on its hook, on the ground

func wear(who: int) -> void:
	worn = who
	hooked = false
	_from = global_transform
	_t = 0.0
	_bob = Vector3.INF
	settle()


func lay(to: Transform3D, on_hook: bool, which := -1) -> void:
	worn = 0
	hooked = on_hook
	hook = which
	left = 0.0
	_from = global_transform
	_to = to
	_t = 0.0
	settle()


## its hook is here now
func hangs_at(at: Transform3D) -> void:
	if not _to.is_equal_approx(at):
		_to = at
		_goal = at
		if _t >= 9.0:
			global_transform = at


## It stands on something that moves, like the balance in a shop, and goes along with it
func ride_on(was: Transform3D, now: Transform3D) -> void:
	_to = (now * was.affine_inverse() * _to).orthonormalized()
	if _t >= 9.0:
		global_transform = _to


## Somebody tips it out: its rim is here, and so far over
func tip_at(at: Transform3D, still := 0.35) -> void:
	_held_at = at
	_held_t = still


## Where an idle left hand waits while this hangs on its arm, seen from the head. aside: 1 when what you look at on the ground is something to
## take, so that the basket must not hang before it
static func arm_place(c: Cook, tuck: float, aside := 0.0, fills := 0.0) -> Transform3D:
	var lean := c.facing().inverse() * (Vector3(c.place.x, c.head.y, c.place.y) - c.head)      # the body stays behind when the head bends forward
	var p := Vector3(-0.285, -0.50, -0.36).lerp(Vector3(-0.30, -0.56, -0.16), tuck)
	var down := smoothstep(0.20, 0.50, c.place.distance_to(Vector2(c.head.x, c.head.z))) * (1.0 - tuck)       # bent over a patch: the basket comes along, beside it
	p = p.lerp(Vector3(-0.34, -0.40, -0.40), down)
	p = p.lerp(Vector3(-0.02, -0.40, -0.36), smoothstep(-0.98, -1.20, c.pitch) * (1.0 - down) * (1.0 - tuck) * (1.0 - aside))       # you look down: there it is, right in front of you
	p = p.lerp(Vector3(-0.44, -0.46, -0.24), aside * smoothstep(-0.55, -0.85, c.pitch) * (1.0 - down) * (1.0 - tuck))
	p = p.lerp(OUT, fills)
	p += lean * lerpf(lerpf(0.75, 0.12, down), 1.0, tuck)
	var w := c.global_frame() * p                                # when you kneel the basket stands on the ground, and the arm goes over it
	p.y += maxf(0.0, Clearing.high(Vector2(w.x, w.z)) + HANDLE + 0.03 - w.y)
	return Transform3D(Basis(Vector3.UP, -0.22) * Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, 1.25), p)


## one drawn frame, after all arms have found their place
func frame(dt: float) -> void:
	_t += dt
	_held_t = maxf(0.0, _held_t - dt)
	if _dirty:
		_draw()
	var c: Cook = kitchen.cooks.get(worn)
	if c == null:
		if _t < 9.0:
			var s := smoothstep(0.0, 1.0, minf(1.0, _t / 0.32))
			var g := _from.interpolate_with(_to, s)
			g.origin.y += 0.10 * 4.0 * s * (1.0 - s)
			global_transform = g
			if s >= 1.0:
				_t = 9.0
				Sfx.play("wicker", global_position, 0.5)
		return
	# an empty one on an arm is nothing to empty hands: they mean the ground or the hook behind it
	var me := kitchen.my_cook()
	var solid_ := CARRIED if things or me == null or me.hands.any(func(h: Hand) -> bool: return h.held != null) else 0
	if collision_layer != solid_:
		collision_layer = solid_
	var goal := _hang(c, minf(dt, 0.05))
	_tilted = move_toward(_tilted, 1.0 if _held_t > 0.0 else 0.0, dt * 5.0)
	if _tilted > 0.0:
		goal = goal.interpolate_with(_held_at, smoothstep(0.0, 1.0, _tilted))
	if _t < 0.36:
		var s := smoothstep(0.0, 1.0, _t / 0.36)
		goal = _from.interpolate_with(goal, s)
	global_transform = goal.orthonormalized()


func _hang(c: Cook, dt: float) -> Transform3D:
	var h := c.hands[1]
	var tuck := tucked(c)
	var wrist := h.shown * Vector3(0, 0, 0.054)
	var p := wrist.lerp(h.elbow, 0.45 + 0.45 * tuck)
	for t in kitchen.tables:                                 # not into the side of the cart
		var q := t.room_for(Vector2(p.x, p.z), 0.20)
		p.x = q.x
		p.z = q.y
	_dip.y += (-_dip.x * 420.0 - _dip.y * 16.0) * dt
	_dip.x += _dip.y * dt
	p.y -= clampf(_dip.x, -0.004, 0.030)
	p.y = maxf(p.y, Clearing.high(Vector2(p.x, p.z)) + HANDLE - SLEEVE + 0.004)      # you kneel: it stands on the ground beside you
	_rest = 0.0 if _works(h, c) else _rest + dt
	_away = move_toward(_away, 1.0 if _rest < 0.35 else 0.0, dt * 3.6)
	var s := smoothstep(0.0, 1.0, _away)
	if s > 0.0:
		var turned := Basis(Vector3.UP, c.yaw)
		var feet := Vector3(c.place.x, Clearing.high(c.place) + c.air, c.place.y)
		if not c.local and is_instance_valid(c.runner):       # a friend bends over the block, but the feet stay
			feet = Vector3(c.runner.feet.x, feet.y, c.runner.feet.z)
		var side := feet + turned * SIDE
		p = p.lerp(side, s).lerp(side.lerp(feet + turned * BACK, s), s)
	const LONG := 0.26
	if _bob == Vector3.INF or _bob.distance_to(p) > 1.5:
		_bob = p + Vector3.DOWN * LONG
		_bob_v = Vector3.ZERO
	var heavy := 1.0 + minf(things.size() * 0.02, 0.5)
	for i in 2:
		_bob_v += ((p + Vector3.DOWN * LONG - _bob) * 46.0 / heavy - _bob_v * 5.5) * dt * 0.5
		_bob += _bob_v * dt * 0.5
	var up := (p - _bob).normalized()
	var a := up.angle_to(Vector3.UP)
	if a > 0.50:
		up = Vector3.UP.slerp(up, 0.50 / a)
	_step += (_bob_v * Vector3(1, 0, 1)).length() * dt
	if _step > 0.55:                                         # wicker creaks when it swings
		_step = 0.0
		Sfx.play("wicker", p, clampf(0.10 + things.size() * 0.012, 0.1, 0.35), randf_range(0.9, 1.15))
	var z := Basis(Vector3.UP, s * PI * 0.5) * c.facing().z
	var x := up.cross(z).normalized()
	return Transform3D(Basis(x, up, x.cross(up)), p - up * (HANDLE - SLEEVE))


## does the arm it hangs on have work, so that it would only swing before your eyes?
func _works(h: Hand, c: Cook) -> bool:
	if h.held:
		return h.held == c.hands[0].held or not likes(h.held, kitchen)
	return h.mood in ["steady", "press", "fist"]


func tucked(c: Cook) -> float:
	return (1.0 - fills) * (1.0 - smoothstep(0.42, 0.95, kitchen.table_gap(c.place) + 0.45 * smoothstep(0.95, 1.20, -c.pitch)))      # but you look for it: there it is


# ---------------------------------------------------------------- friends who come later

func pack() -> PackedByteArray:
	return var_to_bytes([worn, hooked, things.map(func(e: Dictionary) -> Array: return [e.kind, e.data]), hook])


func unpack(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	var w: Array = bytes_to_var(data)
	things.clear()
	for e: Array in w[2]:
		if Cards.all.has(e[0]):
			add(e[0], e[1])
	hooked = w[1]
	hook = w[3] if w.size() > 3 else (get_parent().get_node("Gather") as Gather).hook_at(global_position) if hooked else -1      # a game saved before the pantry had baskets
	worn = w[0]
	_t = 9.0
	_to = global_transform
	settle()
	_draw()
