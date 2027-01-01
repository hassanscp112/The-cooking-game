extends HandJob
## A boiled egg out of its shell: press on the table with the egg in your hand. It knocks once, and as you rub to and fro your other hand takes
## the shell off. A short click does all of it.

const KNOCK := 0.20
const RUB := 1.05                # so far to and fro, in heights of the picture, and it is bare
const LEFT := Vector3(0, -0.045, -0.030)

var _at := Vector3.ZERO
var _t := 0.0
var _hit := false
var _gone := 0.0
var _told := 0.0
var _self := false
var _over := true
var _way := 0.0


func title() -> String:
	return "peel"


func motion() -> String:
	return "side"


func alone(t: float) -> Vector2:
	return side_to_side(t, 0.45)


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is BoiledEgg or held.shell <= 0.0 or hit.is_empty():
		return null
	var it := hit.collider as Item
	if it and (it.is_vessel() or it.inside) or f.cook.kitchen.vessel_at(hit.position, held) or (hit.normal as Vector3).y < 0.6 \
			or f.cook.kitchen.table_gap(Vector2(hit.position.x, hit.position.z)) > 0.0:
		return null
	if not f.working():
		_at = hit.position
	return held


func begin(_on: Item, at: Vector3) -> void:
	_at = at
	_t = 0.0
	_hit = false
	_gone = 1.0 - (f.hand().held as BoiledEgg).shell
	_told = _gone
	_self = false
	_over = false
	_way = 0.0


func _level() -> Basis:
	var see := f.cook.facing()
	return Basis(see.z, Vector3.UP, see.z.cross(Vector3.UP)).orthonormalized()


func work_at() -> Vector3:
	return _at + Vector3.UP * 0.07


func near() -> float:
	return 0.42


func pace() -> float:
	return 0.05 if _t < KNOCK * 1.5 else 0.10


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var egg := f.hand().held as BoiledEgg
	if egg == null:
		_over = true
		return f.hand().aim
	var n := Noodles.at(f.cook.kitchen)
	var up := _at + Vector3.UP * 0.105
	if _t < KNOCK:
		var s := _t / KNOCK
		return Transform3D(_level(), _at + Vector3.UP * (0.026 + 0.05 * (1.0 - s * s)))
	if not _hit:
		_hit = true
		Sfx.play("clay", _at, 0.30, 1.9)
		Sfx.buzz(14)
		_gone = maxf(_gone, 0.10)
	var rub := absf(drag.x) + absf(drag.y) * 0.6
	if _self:
		rub += dt * 1.5
	_way += rub
	if _t > KNOCK + 0.16:
		_gone = minf(1.0, _gone + rub / RUB)
	if _gone > _told + 0.09 or _gone >= 1.0 and _told < 1.0:
		n.say("peel", [egg.id, _gone])
		_told = _gone
		Sfx.buzz(5)
	if _gone >= 1.0:
		_over = true
	return Transform3D(Basis(f.cook.facing().x, sin(_way * 9.0) * 0.5) * _level(), up)


## the other hand rubs along it
func left(_dt: float) -> Variant:
	if _over or _t < KNOCK:
		return null
	var see := f.cook.facing()
	var h := f.other()
	h.mood = "reach"
	h.squeeze = 0.55
	var z := (see.z * 0.62 - see.x * 0.78).normalized()
	var b := Basis(Vector3.UP.cross(z), Vector3.UP, z)
	b = b * Basis(Vector3.RIGHT, 0.35)
	var p := _at + Vector3.UP * (0.105 + 0.030) + see.z * (0.016 * sin(_way * 14.0)) - see.x * 0.004
	return [Transform3D(b, p - b * LEFT), 0.12]


func end(_moved: float, _seconds: float) -> void:
	_self = _moved < 0.05 or _gone > 0.75


func busy() -> bool:
	return not _over and _self
