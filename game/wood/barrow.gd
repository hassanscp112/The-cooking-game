class_name Barrow
extends Item
## The wheelbarrow. Whoever has it by both handles pushes it before them: it comes round a moment after you do, its wheel feels every root,
## and with a full load a sharp turn at a run throws it over. It carries wood, or a friend.
## Zero is between its handles; the cook stands at +Z. Where it is comes out of where its cook is, never out of the hands.

const HANDS := Vector3(0, 0.470, 1.475)          # between the handles, seen from the ground under the wheel, as it is modelled
const AXLE := 0.235
const TYRE := 0.231
const AHEAD := 0.42              # the handles are so far before you,
const HIGH := 0.70               # and so high over your feet
const LOAD := 40.0               # kilograms: six or seven round logs
const MOST := 26                 # pieces
const ROWS: Array[float] = [0.43, 0.78]           # the wood lies along it in two rows, one behind the other: how far from the wheel
const BED := 0.52                # how wide it is
const SEAT := Vector3(0, 0.375, 0.80)
const OVER := 0.53               # radians: further than this it goes over
const ROOTS := 1.7               # so far from a tree there are roots under the leaves

var number := 0                  # as a pile of wood it goes by the number of the thing, see Woods.pile
var parts: Array[Timber] = []
var places: Array[Vector3] = []
var rows := PackedByteArray()
var rider := 0                   # who sits in it, 0 nobody
var knob: Item                   # what a hand aims at that wants wood out of it
var dir := 0.0                   # where it points: turned like a cook's yaw
var lean := 0.0                  # to its left is more than 0
var tipping := 0.0               # 0..1 how far its cook lifts it to pour it out
var letting := 0.0               # 0..1 how far it is let down onto its legs
var rolled := 0.0                # metres, for the wheel
var gone_over := 9.0             # seconds since it went over
var _free := Vector2.INF          # where you last stood and it could be
var _free_dir := 0.0
var _spin := 0.0
var _lean_v := 0.0
var _y := INF                    # how high the wheel is, and how fast that changes
var _yv := 0.0
var _hop := 0.0                  # the load jumps in it
var _hop_v := 0.0
var _side := 0.0                 # to which side it is going over
var _meshes: Array[Mesh] = []
var _frame := Node3D.new()       # everything one sees
var _wheel: MeshInstance3D
var _wood := MeshInstance3D.new()
var _box := CollisionShape3D.new()
var _late := 0
var _dirty := false
var _from := Transform3D()       # it is on its way to where it stands
var _t := 9.0
var _was := Vector3.INF
var _blocks: Array[Vector3] = []
var _trees := []                 # those near by
var _trees_at := Vector2.INF
var _squeak := 0.0


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	add_child(_frame)
	skin = Paint.part("res://wood/wood.glb", "Barrow")
	skin.material_override = WoodPiece.paint()
	skin.position = -HANDS
	_frame.add_child(skin)
	_wheel = Paint.part("res://wood/wood.glb", "Barrow_Disc")
	_wheel.material_override = WoodPiece.paint()
	_wheel.position = Vector3(0, AXLE, 0) - HANDS
	_frame.add_child(_wheel)
	_wood.material_override = WoodPiece.paint()
	_frame.add_child(_wood)
	_box.shape = BoxShape3D.new()
	_box.disabled = true
	add_child(_box)
	number = id
	_wide = 0.35
	knob = Woods.knob(self, _wood)
	_frame.add_child(knob)


func one_of_many() -> bool:
	return false


func pace() -> Vector3:
	return Vector3.ZERO


func cook() -> Cook:
	return holders[0].cook if holders else null


# ---------------------------------------------------------------- what is in it: the same questions as to a stack, see WoodStack

func takes(t: Timber) -> bool:
	return rider == 0 and parts.size() < MOST and load_now() + t.weight() <= LOAD


func load_now() -> float:
	var w := 0.0
	for t in parts:
		w += t.weight()
	return w


## 0 empty, 1 full
func full() -> float:
	return 1.0 if rider else clampf(load_now() / LOAD, 0.0, 1.0)


func add(t: Timber, in_air := false) -> int:
	var best := 0
	var least := INF
	var at := Vector3.ZERO
	for r in 2:
		var there := []
		for i in parts.size():
			if rows[i] == r:
				there.append(places[i])
		var p := Packer.drop(there, Packer.radius(t), BED)
		if p.y < least - 0.01:
			least = p.y
			best = r
			at = p
	parts.append(t)
	places.append(at)
	rows.append(best)
	_meshes.append(t.mesh(t.middle()))
	if in_air:
		_late += 1
	else:
		_dirty = true
	return parts.size() - 1


func has_place(i: int) -> bool:
	return i < parts.size()


func take_last() -> Timber:
	var t: Timber = parts.pop_back()
	places.pop_back()
	rows.resize(rows.size() - 1)
	_meshes.pop_back()
	_late = mini(_late, parts.size())
	_dirty = true
	return t


func landed() -> void:
	_late = maxi(0, _late - 1)
	_dirty = true
	_hop_v += 0.25


## how number `i` lies in here: its grain runs along the barrow
func place(i: int) -> Transform3D:
	var z := ROWS[rows[i]]
	var floor_y := AXLE + 0.045 + (z - 0.25) * 0.155 + 0.024
	var b := Basis(Vector3.RIGHT, -0.154) * Basis(Vector3.UP, PI * 0.5)
	return Transform3D(b, Vector3(0, floor_y, z) - HANDS) * Packer.place(parts[i], places[i], parts[i].log + i)


func top() -> Vector3:
	var high := 0.0
	for p in places:
		high = maxf(high, p.y + p.z)
	return global_transform * (Vector3(0, 0.36 + high, 0.62) - HANDS)


## does this place on it mean its handles, or what lies in it?
func at_handles(p: Vector3) -> bool:
	return parts.is_empty() or to_local(p).z + HANDS.z > 1.04


func _draw() -> void:
	_dirty = false
	var n := parts.size() - _late
	_wood.mesh = Packer.melt(_meshes.slice(0, n), range(n).map(func(i: int) -> Transform3D: return place(i)))
	var high := 0.0
	for p in places:
		high = maxf(high, p.y + p.z)
	_box.disabled = parts.is_empty()
	(_box.shape as BoxShape3D).size = Vector3(BED, maxf(high, 0.05), 0.68)
	_box.position = Vector3(0, 0.36 + high * 0.5, 0.60) - HANDS


func pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(rider)
	b.put_float(dir)
	b.put_u8(parts.size())
	for t in parts:
		t.pack(b)
	return b.data_array


func unpack(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	parts.clear()
	places.clear()
	rows.clear()
	_meshes.clear()
	_late = 0
	var b := StreamPeerBuffer.new()
	b.data_array = data
	rider = b.get_u32()
	dir = b.get_float()
	for i in b.get_u8():
		add(Timber.unpack(b))
	if holders.is_empty():
		_t = 9.0
		_stand(global_transform)
		_t = 9.0


# ---------------------------------------------------------------- standing on its legs

## somebody took it or let it go
func settle() -> void:
	var led := not holders.is_empty()
	var stood := shelved
	shelved = not led
	super()
	if led and stood:
		_block(false)
		_y = INF
		lean = 0.0
		_lean_v = 0.0
		_spin = 0.0
		tipping = 0.0
		letting = 1.0
		dir = _points(global_transform)
	elif not led and not stood:
		_stand(global_transform if mine() else _goal)


## the one who moved it says where it came to stand
func hear(at: Transform3D, v: Vector3) -> void:
	super(at, v)
	if shelved and at.origin.distance_to(global_position) > 0.002:
		_stand(at)


static func _points(t: Transform3D) -> float:
	return atan2(t.basis.z.x, t.basis.z.z)


## flat on wheel and legs, where its wheel is now
static func resting(at: Transform3D) -> Transform3D:
	var yaw := Basis(Vector3.UP, _points(at))
	var w := at * -HANDS
	var a := Vector3(w.x, Clearing.high(Vector2(w.x, w.z)), w.z)
	var l := a + yaw.z * 0.95
	var b := Vector3(l.x, Clearing.high(Vector2(l.x, l.z)), l.z)
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var t := Basis(x, z.cross(x), z)
	return Transform3D(t, a + t * HANDS)


func _stand(at: Transform3D) -> void:
	_from = drawn() if _t > 0.3 else _frame.global_transform
	global_transform = resting(at)
	dir = _points(global_transform)
	_goal = global_transform
	home = global_transform if home == Transform3D() else home
	reset_physics_interpolation()
	_t = 0.0
	quiet = 0.0
	_block(true)


## nobody walks through it while it stands there
func _block(on: bool) -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	if on:
		for z: float in [0.0, 0.42, 0.84]:
			var p := global_transform * (Vector3(0, 0, z) - HANDS)
			_blocks.append(Vector3(p.x, p.z, 0.36 if z == 0.0 else 0.46))
		kitchen.blocks.append_array(_blocks)


func _exit_tree() -> void:
	_block(false)


func _physics_process(dt: float) -> void:
	_lost = 0.0
	super(dt)


# ---------------------------------------------------------------- pushed

func wanted() -> Transform3D:
	return global_transform


## how deep its wheel would stand in something, for a cook there who holds it that way
func _off(p: Vector2, turned: float) -> float:
	var on := p + Vector2(-sin(turned), -cos(turned)) * (AHEAD + HANDS.z)
	return kitchen.room_for(on, on, cook().stride.feet).distance_to(on)


## one drawn frame in your own hands
func follow(dt: float) -> void:
	var c := cook()
	if c == null or dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	gone_over += dt
	var full_now := full()
	# it comes round after you, a full one later
	var to_go := wrapf(c.yaw - dir, -PI, PI)
	var most := lerpf(4.6, 3.3, full_now)
	_spin = lerpf(_spin, clampf(to_go * 9.0, -most, most), 1.0 - exp(-lerpf(16.0, 9.0, full_now) * dt))
	dir = wrapf(dir + _spin * dt, -PI, PI)
	var way := -Basis(Vector3.UP, dir).z
	var reach := AHEAD + HANDS.z
	var on := c.place + Vector2(way.x, way.z) * reach
	var was := c.place
	for i in 3:                                              # something is in its way: it slides along, and pushes you back
		var q := kitchen.room_for(on, on, c.stride.feet)
		if q.distance_to(on) < 0.002:
			break
		var d := q - c.place
		var far := maxf(d.length(), 0.01)
		d /= far
		dir = atan2(-d.x, -d.y)
		_spin *= 0.8
		c.place = kitchen.room_for(c.place, was + (c.place - d * maxf(0.0, reach - far) - was).limit_length(14.0 * dt), c.stride.feet)
		c.stride.v -= d * maxf(0.0, c.stride.v.dot(d))
		way = Vector3(d.x, 0, d.y)
		on = c.place + d * reach
	if _off(c.place, dir) > 0.04 and _free.distance_to(c.place) < 0.6:      # caught between two things: only what doesn't push it in deeper
		var best := INF
		var to := [c.place, dir]
		for t: Array in [[c.place, _free_dir], [_free, dir], [_free, _free_dir]]:
			var o := _off(t[0], t[1])
			if o < best - 0.005:
				best = o
				to = t
			if o < 0.04:
				break
		c.place = to[0]
		dir = to[1]
		_spin = 0.0
		c.stride.v *= 0.4
		way = -Basis(Vector3.UP, dir).z
		on = c.place + Vector2(way.x, way.z) * reach
	_free = c.place
	_free_dir = dir
	var fast := c.stride.v.length()
	_wheel_height(on, fast, dt)
	_sway(fast, full_now, dt)
	letting = move_toward(letting, 0.0, dt * 4.5) if not _down else move_toward(letting, 1.0, dt * 5.0)
	_down = false
	_lay_out(c, way)
	for h in c.hands:
		if h.held == self:
			h.aim = global_transform * h.grip


var _down := false


## its cook lets it down: said every frame
func let_down() -> void:
	_down = true


## the ground under the wheel, its roots and stones. At a run it jumps off them
func _wheel_height(p: Vector2, fast: float, dt: float) -> void:
	var g := Clearing.high(p) + _rough(p)
	if _y == INF:
		_y = g
		_yv = 0.0
	_yv -= 13.0 * dt
	_y += _yv * dt
	if _y <= g:
		var up := (g - _y) / dt
		if _yv < -0.55 or up > 0.55:                           # a jolt goes through it all
			var hit := clampf(maxf(-_yv, up) * 0.35, 0.0, 1.0)
			_hop_v += hit * 0.9
			_lean_v += randf_range(-1.0, 1.0) * hit * (0.5 + full())
			if hit > 0.25:
				Sfx.play("wood_knock", Vector3(p.x, g + 0.2, p.y), 0.25 + hit * 0.5, randf_range(0.75, 0.9))
				Sfx.buzz(int(6 + hit * 16.0))
		_y = g
		_yv = clampf(up * 0.55, 0.0, 1.5) if fast > 1.0 else 0.0


func _rough(p: Vector2) -> float:
	if p.distance_to(_trees_at) > 0.7:
		_trees_at = p
		_trees = Clearing.camp().trees.filter(func(t: Array) -> bool: return Vector2(t[1] - p.x, t[3] - p.y).length_squared() < 9.0)
	var out := 0.007 * sin(p.x * 9.1 + p.y * 3.3) * sin(p.y * 7.7 - p.x * 2.1)
	for t: Array in _trees:
		var d := p - Vector2(t[1], t[3])
		var far := d.length() / maxf(0.5, t[5])
		if far < ROOTS:
			out += 0.060 * pow(absf(cos(d.angle() * 2.5 + float(t[4]))), 14.0) * (1.0 - smoothstep(0.7, ROOTS, far))
	return out


## it leans out of a turn. Too much, and over it goes
func _sway(fast: float, much: float, dt: float) -> void:
	if gone_over < 1.1:                                       # lying on its side, then its cook rights it
		var goal := _side * (1.25 if gone_over < 0.45 else 0.0)
		lean = lerpf(lean, goal, 1.0 - exp(-(13.0 if gone_over < 0.45 else 7.0) * dt))
		_lean_v = 0.0
		return
	var run := lerpf(0.92, 1.28, smoothstep(4.0, 5.2, fast))    # walking it never goes over, running round a corner with a full one it does
	var pull := clampf(-_spin * fast * lerpf(0.010, 0.034, much) * run, -1.0, 1.0)
	var soft := lerpf(12.0, 7.6, much)
	_lean_v += ((pull - lean) * soft * soft - _lean_v * soft * 0.75) * dt
	lean = clampf(lean + _lean_v * dt, -1.2, 1.2)
	if absf(lean) > OVER and much > 0.2:
		_side = signf(lean)
		gone_over = 0.0
		(kitchen.get_node("Woods") as Woods).wheel_over(self, _side)


## from its cook, its wheel and how it leans to where it is
func _lay_out(c: Cook, way: Vector3) -> void:
	var yaw := Basis(Vector3.UP, atan2(-way.x, -way.z))
	var long := Vector2(HANDS.z, HANDS.y - AXLE).length()
	var rest := atan2(HANDS.y - AXLE, HANDS.z)
	var axle := _y + AXLE
	var high := lerpf(c.stride.feet + HIGH, _y + HANDS.y, smoothstep(0.0, 1.0, letting)) + tipping * 0.62
	var a := asin(clampf((high - axle) / long, -0.6, 0.97))
	var flat := long * cos(a)
	var wheel := Vector3(c.place.x, 0, c.place.y) + way * (AHEAD + HANDS.z)
	wheel.y = _y
	var hands := wheel - way * flat + Vector3.UP * (high - _y)
	var line := (wheel - hands).normalized()
	var b := Basis(line, -lean) * yaw * Basis(Vector3.RIGHT, rest - a)
	global_transform = Transform3D(b.orthonormalized(), hands)


# ---------------------------------------------------------------- what everybody sees

func _process(dt: float) -> void:
	if _dirty:                                                # however many came in this frame: drawn once
		_draw()
	var at := drawn()
	if _t < 0.25:
		_t += dt
		at = _from.interpolate_with(at, smoothstep(0.0, 1.0, _t / 0.25))
		_frame.global_transform = at
		if _t >= 0.25:
			_frame.transform = Transform3D()
			Sfx.play("wood_knock", global_position, 0.5, 0.7)
	elif _frame.transform != Transform3D():
		_frame.transform = Transform3D()
	var w := at * (Vector3(0, AXLE, 0) - HANDS)
	if _was != Vector3.INF and w.distance_to(_was) < 1.0:
		var went := (w - _was).dot(-at.basis.z)
		rolled += went
		_squeak += absf(went)
		if absf(went) > 0.002:
			Sfx.hold("barrow%d" % id, "barrow_roll", w, clampf(absf(went) / maxf(dt, 0.001) * 0.11, 0.05, 0.45))
		if _squeak > TYRE * TAU:                               # once in every turn
			_squeak = 0.0
			Sfx.play("barrow_squeak", w, 0.35, randf_range(0.94, 1.06))
	_was = w
	_wheel.basis = Basis(Vector3.RIGHT, -fposmod(rolled / TYRE, TAU))
	_hop_v += (-_hop * 260.0 - _hop_v * 13.0) * minf(dt, 0.03)
	_hop = maxf(-0.004, _hop + _hop_v * minf(dt, 0.03))
	_wood.position.y = _hop


## where a friend sits in it, on its boards, looking ahead
func seat_place() -> Transform3D:
	var at := drawn()
	if mine() and cook():                                     # it goes on this frame, after its friend was put there
		at.origin += Vector3(cook().stride.v.x, 0, cook().stride.v.y) * get_process_delta_time()
	return at * Transform3D(Basis(), SEAT - HANDS + Vector3(0, _hop * 0.5, 0))
