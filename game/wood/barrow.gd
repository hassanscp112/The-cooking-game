class_name Barrow
extends Item
## The wheelbarrow. Whoever has it by both handles pushes it before them. It points where you look, stays level and never falls over:
## calm and useful, after Hassan's "too funky". It carries wood, or a friend. Its shape: tools/art/barrow.py, the numbers here are the same.
## Zero is between its handles; the cook stands at +Z. Where it is comes out of where its cook is, never out of the hands.

const HANDS := Vector3(0, 0.473, 1.475)          # between the handles, seen from the ground under the wheel, as it is modelled
const AXLE := 0.250
const TYRE := 0.248
const FEET := 0.985              # its legs stand so far behind the wheel
const FLOOR := 0.303             # how high its bed would be over the axle,
const SLOPE := 0.120             # and how much it goes up towards the cook
const AHEAD := 0.40              # the handles are so far before you,
const HIGH := 0.68               # and so high over your feet
const BOX := 1.05                # so far before you is the middle of its box and its legs
const TURNS := 1.5               # how gladly it turns away from something instead of pushing its cook aside
const ASIDE := 0.45              # radians: no further away from where its cook looks, or the wrists would break
const LOAD := 62.0               # kilograms: ten round logs
const MOST := 40                 # pieces
const ROWS: Array[float] = [0.445, 0.785]         # the wood lies along it in two rows, one behind the other: how far from the wheel
const BED: Array[float] = [0.475, 0.515]          # and how wide the box is there for a log
const SEAT := Vector3(0, 0.395, 0.76)
const LEANS := 0.045             # radians, the most it leans in a turn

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
var _free := Vector2.INF         # where its cook stood a frame ago
var _tight := 0.0                # so many seconds already it is squeezed between things
var _y := INF                    # how high the wheel is
var _hop := 0.0                  # what lies in it gives a little when more comes in
var _hop_v := 0.0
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
static var _mat: ShaderMaterial


static func paint() -> ShaderMaterial:
	if _mat == null:
		_mat = WoodPiece.paint().duplicate()
		_mat.set_shader_parameter("paint", load("res://wood/barrow.png"))
	return _mat


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	add_child(_frame)
	skin = Paint.part("res://wood/barrow.glb", "Barrow")
	skin.material_override = paint()
	skin.position = -HANDS
	_frame.add_child(skin)
	_wheel = Paint.part("res://wood/barrow.glb", "Barrow_Disc")
	_wheel.material_override = paint()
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
		var p := Packer.drop(there, Packer.radius(t), BED[r])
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
	_hop_v += 0.12


## how number `i` lies in here: its grain runs along the barrow
func place(i: int) -> Transform3D:
	var z := ROWS[rows[i]]
	var b := Basis(Vector3.RIGHT, -SLOPE) * Basis(Vector3.UP, PI * 0.5)
	return Transform3D(b, Vector3(0, FLOOR + SLOPE * z, z) - HANDS) * Packer.place(parts[i], places[i], parts[i].log + i)


func top() -> Vector3:
	var high := 0.0
	for p in places:
		high = maxf(high, p.y + p.z)
	return global_transform * (Vector3(0, FLOOR + SLOPE * 0.62 + high, 0.62) - HANDS)


## does this place on it mean its handles, or what lies in it?
func at_handles(p: Vector3) -> bool:
	return parts.is_empty() or to_local(p).z + HANDS.z > 1.02


func _draw() -> void:
	_dirty = false
	var n := parts.size() - _late
	_wood.mesh = Packer.melt(_meshes.slice(0, n), range(n).map(func(i: int) -> Transform3D: return place(i)))
	var high := 0.0
	for p in places:
		high = maxf(high, p.y + p.z)
	_box.disabled = parts.is_empty()
	(_box.shape as BoxShape3D).size = Vector3(BED[0], maxf(high, 0.05), 0.66)
	_box.position = Vector3(0, FLOOR + SLOPE * 0.62 + high * 0.5, 0.615) - HANDS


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
	var l := a + yaw.z * FEET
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


## one drawn frame in your own hands
func follow(dt: float) -> void:
	var c := cook()
	if c == null or dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	# it comes round with you: no swinging on, a full one only a touch later
	var most := lerpf(8.0, 5.5, full()) * dt
	var turned := clampf(wrapf(c.yaw - dir, -PI, PI) * (1.0 - exp(-lerpf(20.0, 13.0, full()) * dt)), -most, most)
	dir = wrapf(dir + turned, -PI, PI)
	_find_room(c, dt)
	var way := -Basis(Vector3.UP, dir).z
	var on := c.place + Vector2(way.x, way.z) * (AHEAD + HANDS.z)
	_free = c.place
	_wheel_height(on, dt)
	lean = lerpf(lean, clampf(-turned / dt * c.stride.v.length() * 0.006, -LEANS, LEANS), 1.0 - exp(-6.0 * dt))
	letting = move_toward(letting, 0.0, dt * 4.5) if not _down else move_toward(letting, 1.0, dt * 5.0)
	_down = false
	_lay_out(c, way)
	for h in c.hands:
		if h.held == self:
			h.aim = global_transform * h.grip


## Things are in the way of its wheel or of its box: cook and barrow are one stiff thing that slides along them and turns away from them
func _find_room(c: Cook, dt: float) -> void:
	var was := c.place
	var asked := dir
	var aside := maxf(ASIDE, absf(wrapf(dir - c.yaw, -PI, PI)) * 0.8)
	var hit := false
	for i in 5:
		var more := false
		for far: float in ([AHEAD + HANDS.z, BOX] if _tight < 0.25 else [AHEAD + HANDS.z]):
			var way := Vector2(-sin(dir), -cos(dir))
			var p := c.place + way * far
			var out := kitchen.room_for(p, p, c.stride.feet) - p
			if out.length() < 0.004:
				continue
			more = true
			var side := Vector2(-way.y, way.x)                 # turning by a little moves p along this
			var n := out.normalized()
			var arm := n.dot(side) * far                       # the longer the lever, the more it turns instead of shoving its cook
			var share := out.length() / (1.0 + arm * arm * TURNS)
			c.place += n * share
			dir = c.yaw + clampf(wrapf(dir - share * arm * TURNS - c.yaw, -PI, PI), -aside, aside)
		if not more:
			break
		hit = true
		c.place = kitchen.room_for(c.place, c.place, c.stride.feet)
	if hit:
		c.place = was + (c.place - was).limit_length(14.0 * dt)
		dir = asked + clampf(wrapf(dir - asked, -PI, PI), -8.0 * dt, 8.0 * dt)
		var back := c.place - was
		if back.length() > 0.001:
			c.stride.v -= back.normalized() * minf(0.0, c.stride.v.dot(back.normalized()))
	_tight = _tight + dt if hit and c.place.distance_to(_free) < 0.5 * dt else 0.0


var _down := false


## its cook lets it down: said every frame
func let_down() -> void:
	_down = true


## the ground under the wheel: it rolls over all of it evenly
func _wheel_height(p: Vector2, dt: float) -> void:
	var g := Clearing.high(p)
	_y = g if _y == INF else clampf(lerpf(_y, g, 1.0 - exp(-16.0 * dt)), g - 0.012, g + 0.05)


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
		if absf(went) > 0.002:
			Sfx.hold("barrow%d" % id, "barrow_roll", w, clampf(absf(went) / maxf(dt, 0.001) * 0.11, 0.05, 0.45))
	_was = w
	_wheel.basis = Basis(Vector3.RIGHT, -fposmod(rolled / TYRE, TAU))
	_hop_v += (-_hop * 260.0 - _hop_v * 24.0) * minf(dt, 0.03)
	_hop = maxf(-0.004, _hop + _hop_v * minf(dt, 0.03))
	_wood.position.y = _hop


## where a friend sits in it, on its boards, looking ahead
func seat_place() -> Transform3D:
	var at := drawn()
	if mine() and cook():                                     # it goes on this frame, after its friend was put there
		at.origin += Vector3(cook().stride.v.x, 0, cook().stride.v.y) * get_process_delta_time()
	return at * Transform3D(Basis(), SEAT - HANDS + Vector3(0, _hop * 0.5, 0))
