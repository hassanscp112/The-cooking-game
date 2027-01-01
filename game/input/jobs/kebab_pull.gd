extends HandJob
## Pulling the iron out: a skewer in your hand over a flatbread, a plate or the board, press. It comes to lie there, your left hand holds the
## meat, over a bread the bread closes round it. Then one long pull towards you, and the iron slides out while the meat stays.
## Let go early, and the hand finishes the pull by itself.

const LAYS := 0.30               # seconds until it lies there
const HOLDS := 0.16              # and until the left hand has it
const MOUSE := 0.75              # metres for a movement as high as the picture
const STICKS := 0.012            # so far the meat still clings to the iron
const ITSELF := 0.85             # metres a second when nobody moves the mouse

enum { LAY, HOLD, PULL, OUT }

var _on: Item
var _state := OUT
var _t := 0.0
var _at := Transform3D()         # the skewer as it lies there, meat still on
var _turn_from := Transform3D()  # and the bread, before and after the left hand has turned it
var _turn_to := Transform3D()
var _far := 0.0                  # how far the iron is out
var _want := 0.0
var _long := 0.3                 # how far it has to go
var _mid := 0.2                  # the middle of the meat, from the grip
var _high := 0.01
var _wide := 0.02
var _off := false                # the meat has let go of it
var _held := true
var _slip := 0.0
var _askew := 0.0                # so far the handle looks another way than usual, radians


func title() -> String:
	return "pull"


func motion() -> String:
	return "side"


func alone(_t: float) -> Vector2:
	return Vector2(0, 0.45)


func _wraps() -> Wraps:
	return (f.cook.kitchen.get_node("Manqal") as Manqal).wraps


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Skewer or hit.is_empty() or not f.cook.kitchen.has_node("Manqal"):
		return null
	var sk := held as Skewer
	if sk.bare():
		return null
	var o := hit.collider as Item
	if o and o.inside and Wraps.is_bread(o.inside):            # what lies in the bread already means the bread
		o = o.inside
	if o and not Wraps.takes(o):
		o = f.cook.kitchen.vessel_at(hit.position, held)
	if o == null or not Wraps.takes(o):
		return null
	return o if o.kind != "board" or _ready_to_eat(sk) else null       # raw meat only lies down on the board


func _ready_to_eat(sk: Skewer) -> bool:
	if not sk.meat.bare():
		return sk.meat.judge().done > 0.5
	var m := Morsels.at(f.cook.kitchen)
	return m != null and sk.pieces.things().any(func(it: Item) -> bool: return m.of(it).done > 0.4 or m.of(it).brown > 0.2)


## where the handle looks: to your right and a little towards you, there is room to pull
func _handle() -> Vector3:
	return (f.cook.facing() * Vector3(0.86, 0, 0.51)).normalized().rotated(Vector3.UP, _askew)


## A mortar or a jug may stand where the iron has to come out: then the handle looks another way, as little askew as it can be
func _find_way(sk: Skewer) -> void:
	var mid := _on.global_position + Vector3.UP * (Wraps.floor_of(_on) + _high + 0.002)
	var least := INF
	var best := 0.0
	for a: float in [0.0, 0.25, -0.25, 0.5, -0.5, 0.75, -0.75, 1.0]:
		_askew = a
		var z := _handle()
		var b := Basis(Vector3.UP.cross(z), Vector3.UP, z)
		var n := 0.0
		for out: float in [0.0, 0.35, 0.7, 1.0]:
			n += 0.0 if f.room_for(f.hand(), Transform3D(b, mid + z * (_mid + _long * out)), [_on, sk]) else 1.0
		if n < least:
			least = n
			best = a
		if n == 0.0:
			break
	_askew = best


func begin(on: Item, _p: Vector3) -> void:
	var sk := f.hand().held as Skewer
	_on = on
	_state = LAY
	_t = 0.0
	_far = 0.0
	_want = 0.0
	_off = false
	_held = true
	_slip = 0.0
	var from := Meat.START
	var to := sk.end()
	_high = 0.010
	_wide = 0.018
	if not sk.meat.bare():
		var s := sk.meat.span()
		from = s.x
		_high = sk.meat.thick((s.x + s.y) * 0.5).y
		_wide = sk.meat.thick((s.x + s.y) * 0.5).x
	for e in sk.pieces.all:                                    # how far a piece reaches below the iron
		if is_instance_valid(e.it):
			for q in (e.it as Food)._pts:
				_high = maxf(_high, absf(((e.seat as Transform3D) * q).y))
				_wide = maxf(_wide, absf(((e.seat as Transform3D) * q).x))
	_mid = (from + to) * 0.5
	_long = Skewer.LONG + 0.02 - from
	_find_way(sk)
	var z := _handle()
	_turn_from = on.global_transform
	_turn_to = _turn_from
	if Wraps.is_bread(on):                                     # the meat lies along the bread, so the left hand turns the bread
		var way := _turn_from.basis.z
		way = Vector3(way.x, 0, way.z).normalized()
		_turn_to.basis = Basis(Vector3.UP, way.signed_angle_to(z, Vector3.UP)) * _turn_from.basis
		f.cook.kitchen.claim(on)
	var mid := on.global_position + Vector3.UP * (Wraps.floor_of(on) + _high + 0.002)
	var b := Basis(Vector3.UP.cross(z), Vector3.UP, z)
	_at = Transform3D(b, mid + z * _mid)
	var up := sk.global_basis.y.dot(Vector3.UP)
	if up < 0.0:                                               # the side that is up stays up
		_at.basis = _at.basis * Basis(Vector3.BACK, PI)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var sk := f.hand().held as Skewer
	if sk == null or not is_instance_valid(_on):
		_state = OUT
		return f.hand().aim
	_t += dt
	var z := _handle()
	match _state:
		LAY:
			if Wraps.is_bread(_on) and _on.holders.is_empty():
				var k := smoothstep(0.0, 1.0, _t / LAYS)
				var a := _turn_from.basis.get_rotation_quaternion().slerp(_turn_to.basis.get_rotation_quaternion(), k)
				_on.global_transform = Transform3D(Basis(a), _turn_from.origin)
			if _t > LAYS:
				_state = HOLD
				f._l.turn_to()                                       # the left hand comes down the last bit
				_t = 0.0
				Sfx.play("soft", _on.global_position, 0.5, 0.9)
				if Wraps.is_bread(_on):
					_wraps().shut_to(_on, Wraps.HELD, HOLDS, Vector2(_wide * 2.0, _high * 2.0))
					_wraps().busy(_on, true)
		HOLD:
			if _t > HOLDS:
				_state = PULL
				_t = 0.0
		PULL:
			var cam := f.cook.camera.global_basis
			var way := Vector2(z.dot(cam.x), -z.dot(cam.y)).normalized()
			_want += maxf(0.0, drag.dot(way)) * MOUSE + maxf(0.0, absf(drag.y) + absf(drag.x) - absf(drag.dot(way))) * 0.25
			if not _held:
				_want += ITSELF * dt
			var give := _want if _want > STICKS * 3.0 else _want / 3.0          # it clings, then it lets go
			var was := _far
			_far = minf(lerpf(_far, give, 1.0 - exp(-dt * 22.0)), _long)
			if not _off and _far > STICKS * 0.8:
				_off = true
				sk.global_transform = _at                             # the meat stays exactly where it lies
				_wraps().take_off(sk, _on)
				Sfx.play("squish", _on.global_position, 0.7, 1.05)
				Sfx.buzz(18)
			_slip += _far - was
			if _slip > 0.06:
				_slip = 0.0
				Sfx.play("slide", _on.global_position, 0.22, 1.5)
			if _far > _long - 0.004:
				_state = OUT
				_wraps().busy(_on, false)
				Sfx.play("iron", sk.global_position, 0.18, 1.3)
	var out := _at
	out.origin += z * _far
	if _state == LAY:
		out.origin.y += 0.05 * (1.0 - smoothstep(0.4, 1.0, _t / LAYS))
	return out


func pace() -> float:
	return 0.16 if _state == LAY else 0.05 if _state == HOLD else 0.0


## the left hand comes down on the meat, from the left, fingers over it
func left(_dt: float) -> Variant:
	if _state == OUT or not is_instance_valid(_on):
		return null
	var o := f.other()
	o.mood = "steady"
	o.reach_to = null
	var z := _handle()
	var arm := (f.cook.facing() * Vector3(-0.35, 0.40, 0.85)).normalized()       # from the fingers to the wrist
	var y := Vector3.UP + f.cook.facing() * Vector3(-0.15, 0, 0)
	y = (y - arm * y.dot(arm)).normalized()
	var b := Basis(y.cross(arm), y, arm)
	var p := _at * Vector3(0, 0, -_mid) + z * 0.015 + Vector3.UP * (_high + 0.016)
	o.push = 0.0 if _state == LAY else 0.5
	var t := Transform3D(b, p + b * Vector3(0, 0.004, 0.055))
	if _state == LAY:
		t.origin.y += 0.03
		return [t, LAYS - _t]
	return [t, maxf(HOLDS - _t, 0.0) if _state == HOLD else 0.0]


func work_at() -> Vector3:
	return _on.global_position + _handle() * 0.05 if is_instance_valid(_on) else f.hand().aim.origin


func near() -> float:
	return 0.55


func end(_moved: float, _seconds: float) -> void:
	_held = false


func busy() -> bool:
	return _state != OUT
