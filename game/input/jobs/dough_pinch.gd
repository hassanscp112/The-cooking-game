extends HandJob
## Dumplings: hold a dough over a pot with something wet in it and press. The other hand pinches one bit after the other off it, and they
## fall where you point. A short click is one of them.

const HIGH := 0.070              # metres from the rim to where they are pinched off
const EACH := 0.36               # seconds for one
const TAKES := 0.13              # until the fingers have closed on it
const OFF := 0.24                # and until it is off
const FIRST := 0.20              # the hand has to get there
const MOUSE := 0.42
const WET := 120.0               # millilitres: less, and there is nothing to boil them in

var _v: Item
var _want := Vector3.ZERO        # over this place, seen from the vessel's middle, in the world
var _at := Vector3.ZERO
var _t := 0.0                    # seconds into this one; under zero the hand is still on its way
var _on := false
var _down := false                # the player still presses
var _many := 0
var _bit: MeshInstance3D         # what the fingers have hold of
var _tip := Vector3.ZERO         # where they are
var _seed := 0
var _twist := 0.0
var _r := 0.04                   # how far the dough reaches to that side


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node_or_null("Bakery") as Bakery


func title() -> String:
	return "pinch off"


func motion() -> String:
	return "round"


func pace() -> float:
	return 0.09


func near() -> float:
	return 0.42


func work_at() -> Vector3:
	return _v.global_position + _at * 0.6 + Vector3.UP * 0.05 if is_instance_valid(_v) else f._spot


func fits(held: Item, hit: Dictionary) -> Item:
	if not (held is Dough or held is ShapedDough) or hit.is_empty() or _bakery() == null or held is Dough and (held as Dough).taken():
		return null
	for h in f.cook.hands:                                   # it takes the other hand too
		if h.held and h.held != held:
			return null
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or v.kind == "trough" or v.round_part() < 0.055 or v.card.has("points") or v.card.has("pool") or v.has_meta("shut") or v.basis.y.y < 0.8:
		return null
	var soup := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	if soup == null or not soup.brews.has(v.id) or soup.brews[v.id].amount() < WET:
		return null
	if not f.working():
		_aim(v, hit.position)
	return v


## no more of them find room in there
func _full() -> bool:
	var n := 0
	for it: Item in f.cook.kitchen.of(Dumpling.KIND):
		n += int(it.inside == _v)
	return n >= Dumpling.CROWD


func _high() -> float:
	return f.cook.kitchen.rim_of(_v) + HIGH


## the hands are where you point, not over the place in the soup behind them
func _aim(v: Item, p: Vector3) -> void:
	_v = v
	var from := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	if n.y < -0.05:
		p = from + n * ((_high() - 0.03 - from.y) / n.y)
	_want = Vector3(p.x - v.global_position.x, 0, p.z - v.global_position.z).limit_length(maxf(0.0, v.round_part() - 0.045))


func _far(d: Item) -> float:
	return (d as Dough).radius * 0.94 if d is Dough else minf((d as ShapedDough).long * 0.5, 0.05)


## The dough hangs from its hand beside the place you point at, so that its near side is over it and nothing hides where they fall
func _pose() -> Transform3D:
	var d := f.hand().held
	_r = lerpf(_r, _far(d), 0.2) if _on else _far(d)
	var p := _place() + f.cook.facing() * Vector3(_r + 0.012, 0.012, 0)
	return Transform3D(f._turned(p, true), p)


## where they come off, in the world
func _place() -> Vector3:
	return Vector3(_v.global_position.x + _at.x, _high(), _v.global_position.z + _at.z)


func hover(_dt: float) -> Variant:
	if not is_instance_valid(_v):
		return null
	_at = _want
	return _pose()


func begin(on: Item, at: Vector3) -> void:
	_aim(on, at)
	_at = _want
	_t = -FIRST
	_on = not _full()
	_down = true
	_many = 0
	_twist = 0.0
	_seed = randi() % 1000


func frame(dt: float, drag: Vector2) -> Transform3D:
	var d := f.hand().held
	if d == null or not is_instance_valid(_v) or not (d is Dough or d is ShapedDough):
		_stop()
		return f.hand().aim
	var by: Variant = under(dt)
	if by != null:
		_want = by
	else:
		_want += f.cook.facing() * Vector3(drag.x, 0, drag.y) * MOUSE
	_want = _want.limit_length(maxf(0.0, _v.round_part() - 0.045))
	_at = _at.lerp(_want, 1.0 - exp(-dt * 16.0))
	var was := _t
	_t += dt
	if _on and _t >= 0.0:
		if was < TAKES and _t >= 0.0 and _bit == null:
			_take_hold()
		if was < OFF and _t >= OFF and _bit:
			_let_fall(d)
			if f.hand().held == null:                        # that was the last of it
				_stop()
				return f.hand().aim
		if _t >= EACH:
			_t -= EACH
			_twist = randf_range(-0.5, 0.5)
			if not _down or _full():
				_stop()
	return _pose()


## a finger points at the place itself
func under(_dt: float) -> Variant:
	var p: Variant = under_finger(Plane(Vector3.UP, _high() - 0.03))
	return Vector3(p.x - _v.global_position.x, 0, p.z - _v.global_position.z) if p is Vector3 else null


func _take_hold() -> void:
	_bit = MeshInstance3D.new()
	_bit.mesh = Foods.whole(Dumpling.KIND).to_mesh(Vector3.ZERO)
	_seed += 1
	_bit.material_override = Dumpling.skin_of(_seed)
	var d := f.hand().held
	_bit.material_override.set_shader_parameter("kneaded", d.get("kneaded"))
	_bit.material_override.set_shader_parameter("puff", d.get("puff"))
	_bit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bit.scale = Vector3.ONE * 0.01
	f.cook.kitchen.add_child(_bit)


func _let_fall(d: Item) -> void:
	var at := _bit.global_transform.orthonormalized()
	_bit.queue_free()
	_bit = null
	_many += 1
	Sfx.buzz(12)
	_bakery().pinch(d, at, Vector3.DOWN * 0.25 + f.cook.facing() * Vector3(-0.05, 0, 0))
	if is_instance_valid(d) and f.hand().held == d:          # the hand closes after it
		f.cook.kitchen.shift(f.hand(), d.use_grip(f.hand().side, f.hand().use, d.global_basis.inverse() * f._arm(d.global_position, f.hand().side)) if d is ShapedDough
				else (d as Dough).grip_for(f.hand().side, f.hand().use.origin, d.global_basis.inverse() * f._arm(d.global_position, f.hand().side)), 0.16)


## the hand that pinches: thumb and fingers from above at the side of the dough, a short pull with a turn, and open again
func left(_dt: float) -> Variant:
	if not is_instance_valid(_v) or not _on and _bit == null:
		return null
	var o := f.other()
	o.reach_to = null
	o.mood = "squeeze"
	var pulled := smoothstep(TAKES, OFF, _t) * (1.0 - smoothstep(OFF + 0.03, EACH, _t))
	o.push = smoothstep(0.0, TAKES, _t) * (1.0 - smoothstep(OFF - 0.01, OFF + 0.05, _t))
	var way := f.cook.facing()
	_tip = _place() + way * Vector3(-0.050, -0.018, 0.006) * pulled + way * Vector3(-0.012, 0.012, 0) * (1.0 - o.push) * (1.0 - pulled)
	var arm := f._arm(_tip, o.side)
	var z := (Vector3(arm.x, 0.0, arm.z).normalized() + Vector3.UP * 0.75).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(z, (0.55 + _twist) * pulled) * Basis(y.cross(z), y, z)
	if _bit:
		var big := smoothstep(0.0, OFF * 0.8, _t)
		_bit.global_transform = Transform3D((way * Basis(Vector3.UP, 1.3 + _twist) * Basis(Vector3.RIGHT, 0.5 * pulled)).scaled(Vector3.ONE * maxf(big, 0.01)), _tip + way * Vector3(0.010 + 0.006 * pulled, -0.018, 0))
	return [Transform3D(b, _tip + z * 0.088 + y * 0.004), 0.16 if _t < 0.0 else 0.05]


func _stop() -> void:
	_on = false
	if is_instance_valid(_bit):
		_bit.queue_free()
	_bit = null


func end(_m: float, _seconds: float) -> void:
	_down = false


## the one it has begun with still comes off
func busy() -> bool:
	return _on and _t < 1.0
