extends HandJob
## An egg over a pan, a pot or a bowl. Press: it knocks on the rim and has a crack. Keep pressing and pull down: it opens, and what is in
## it slides out where you point. Pulled open roughly, the yolk breaks. Let go after the knock and it waits, cracked, for the next press.

const HIGH := 0.092              # metres over the bottom of the pan
const KNOCK := 0.17              # seconds down to the rim
const BACK := 0.20               # and back over the middle
const PULL := 0.20               # so far down, in heights of the picture, and it is open
const ROUGH := 3.4               # open faster than this, parts of the way a second: the yolk breaks
const FALLS := 0.52              # so far open it falls out

enum { KNOCKS, WAITS, EMPTY }

var _v: Item
var _state := WAITS
var _t := 0.0
var _want := Vector3.ZERO        # over this place in the vessel, in the world, seen from its middle
var _pull := 0.0
var _shown := 0.0
var _fast := 0.0
var _hit := false
var _over := true
var _swing := 0.0


func _frying() -> Frying:
	return f.cook.kitchen.get_node_or_null("Frying") as Frying


func title() -> String:
	return "crack"


func motion() -> String:
	return "down"


## gently, and the yolk stays whole
func alone(_t: float) -> Vector2:
	return Vector2(0, 0.14)


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is EggShell or hit.is_empty() or _frying() == null:
		return null
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null:
		v = _dough(hit.position)
		if v and not f.working():
			_aim(v, hit.position)
		return v
	if v.round_part() < 0.05 or v.card.has("points") or v.basis.y.y < 0.8 or v.has_meta("shut") or v.card.get("open", false) or not _frying().open(v):
		return null
	if not f.working():
		_aim(v, hit.position)
	return v


## a flat dough that is still raw: the egg bakes with it, in the middle of the cheese
func _dough(p: Vector3) -> Dough:
	var pizzas := f.cook.kitchen.get_node_or_null("Pizzas") as Pizzas
	var d := pizzas.under(p) if pizzas else null
	return d if d and d.holders.is_empty() and d.inside == null and not d.shelved and d.global_basis.y.y > 0.9 and d.radius > 0.07 and not (pizzas.all.has(d.id) and (pizzas.all[d.id] as Pizza).baked()) else null


## so far from its middle the egg may be opened, and how high its rim is: of a dough it is the table beside it
func _reach() -> float:
	return maxf(0.0, (_v as Dough).radius - 0.060 if _v is Dough else _v.round_part() - 0.078)


func _rim_high() -> float:
	return _v.global_position.y if _v is Dough else f.cook.kitchen.rim_of(_v)


func _aim(v: Item, p: Vector3) -> void:
	_v = v
	var from := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var y := v.global_position.y + 0.015
	if Frying.fries(v) and n.y < -0.05:
		p = from + n * ((y - from.y) / n.y)
	_want = Vector3(p.x - v.global_position.x, 0, p.z - v.global_position.z).limit_length(_reach())


func pace() -> float:
	return 0.05 if _state == KNOCKS else 0.10


func near() -> float:
	return 0.42


func work_at() -> Vector3:
	return _v.global_position + _want * 0.6 + Vector3.UP * 0.03 if is_instance_valid(_v) else f._spot


## its long side lies across, seen from you
func _level() -> Basis:
	return Basis(f.cook.facing().z, Vector3.UP, f.cook.facing().z.cross(Vector3.UP)).orthonormalized()


func _over_it() -> Vector3:
	var top := maxf(_rim_high() + 0.052, _v.global_position.y + HIGH)
	return Vector3(_v.global_position.x + _want.x, top, _v.global_position.z + _want.z)


func hover(_dt: float) -> Variant:
	if not is_instance_valid(_v):
		return null
	return Transform3D(_level(), _over_it())


func begin(on: Item, at: Vector3) -> void:
	_aim(on, at)
	_t = 0.0
	_pull = 0.0
	_shown = 0.0
	_fast = 0.0
	_hit = false
	_over = false
	_swing = 0.0
	_state = WAITS if (f.hand().held as EggShell).cracked else KNOCKS


## the nearest part of the rim, a little on your side
func _rim() -> Vector3:
	var side := _want + f.cook.facing() * Vector3(0.10, 0, 0.05)
	side = side.normalized() * (((_v as Dough).radius if _v is Dough else _v.round_part()) + 0.004)
	return Vector3(_v.global_position.x + side.x, _rim_high() + 0.021, _v.global_position.z + side.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var egg := f.hand().held as EggShell
	if not is_instance_valid(_v) or egg == null:
		_over = true
		return f.hand().aim
	match _state:
		KNOCKS:
			var up := _over_it()
			var rim := _rim()
			var p: Vector3
			if _t < KNOCK:
				var s := _t / KNOCK
				p = up.lerp(rim + Vector3.UP * 0.045 * (1.0 - s * s * s), smoothstep(0.0, 0.8, s))
			else:
				if not _hit:
					_hit = true
					_frying().crack(egg, _v)
					Sfx.buzz(22)
				var s := minf(1.0, (_t - KNOCK) / BACK)
				p = rim.lerp(up, smoothstep(0.0, 1.0, s)) + Vector3.UP * 0.02 * sin(s * PI)
				if s >= 1.0:
					_state = WAITS
			return Transform3D(Basis(f.cook.facing().z, 0.25 * smoothstep(0.0, KNOCK, _t) * (1.0 - smoothstep(KNOCK, KNOCK + 0.1, _t))) * _level(), p)
		WAITS:
			_pull = clampf(_pull + drag.y / PULL, 0.0, 1.0)
			_want = (_want + f.cook.facing() * Vector3(drag.x * 0.35, 0, 0)).limit_length(_reach())
			var was := _shown
			_shown = lerpf(_shown, _pull, 1.0 - exp(-dt * 24.0))
			_fast = maxf(_fast, (_shown - was) / maxf(dt, 0.001))
			egg.open = _shown * 0.72
			if _shown > FALLS:
				_state = EMPTY
				_t = 0.0
				_frying().open_egg(egg, _v, _over_it() + Vector3.DOWN * 0.012, _fast > ROUGH * 3.0)
				Sfx.buzz(14)
				_over = true
				return f.hand().aim
			var shake := Vector3(sin(_t * 47.0), 0, cos(_t * 53.0)) * 0.0012 * _shown
			return Transform3D(_level(), _over_it() + shake + Vector3.DOWN * 0.012 * _shown)
	return f.hand().aim


func end(_m: float, _seconds: float) -> void:
	if _state != KNOCKS:
		_over = true
		var egg := f.hand().held as EggShell
		if egg and _state == WAITS:
			egg.open = 0.0
	elif f.hand().held == null:
		_over = true


func busy() -> bool:
	if _state == WAITS:
		return false
	return not _over and _state == KNOCKS and _t < 0.6
