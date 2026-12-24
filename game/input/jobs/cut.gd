extends HandJob
## Cutting with the knife on a flat screen. Aim at a food: the knife waits right over that place, square across it.
## Press and pull down: the blade goes down with your hand, push up and it comes up again, to the side it wanders along the food.
## So how thick a slice gets is up to you. A short press is one chop. The wheel or a second finger turns the knife.
##
## This only says where the knife is. That something falls apart is the business of Cuts, which watches the edge.

enum { ABOVE, IN, DOWN }

const PULL := 0.42               # metres of knife for a movement as high as the picture
const SIDE := 0.30

var _food: Food                  # what I cut
var _root := -1
var _aim := Vector3.ZERO         # where the player points
var _blade := Vector3.FORWARD    # flat, from the heel to the tip
var _spin := 0.0                 # turned by the wheel
var _at := Vector3.ZERO          # the place of the cut, on the board
var _state := ABOVE
var _high := 0.1                 # height of the edge
var _want := 0.1                 # where the player's hand wants it
var _top := 1.0                  # of the food under the edge
var _floor := 1.0                # what it lies on
var _bite_top := 1.0
var _stroke := 0.0               # sawing: how far the knife is pushed forward
var _stroke_v := 0.0
var _auto := -1.0                # seconds into a chop that runs by itself after a short press
var _last := 0.0
var _speed := 0.0


func title() -> String:
	return "cut"


func _cuts() -> Node:
	return f.cook.kitchen.get_node_or_null("Cuts")


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or _cuts() == null:
		return null
	if _auto >= 0.0 and is_instance_valid(_food) and _food.holders.is_empty():
		return _food
	if hit.is_empty():
		return null
	var food := hit.collider as Food
	if food == null:                                        # just beside it counts too, so the end of a carrot is easy to reach
		var near := 0.03
		for it in f.cook.kitchen.items:
			if it is Food and it.holders.is_empty() and it.inside == null:
				var g: float = Vector2(it.global_position.x - hit.position.x, it.global_position.z - hit.position.z).length() - it.wide()
				if g < near and absf(it.global_position.y - hit.position.y) < 0.08:
					near = g
					food = it
	if food == null or food.holders or food.inside or f.cook.kitchen.vessel_at(food.global_position, food):
		return null
	_aim = hit.position
	return food


# ---------------------------------------------------------------- where and which way

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## square across what is long, otherwise the way your arm points. Once you have started, the next cuts stay in line
func _choose(food: Food) -> void:
	if food == _food:
		return
	var same := food.root == _root and _now() - _last < 25.0
	_food = food
	if same:
		return
	_root = food.root
	_spin = 0.0
	var ahead := (f.cook.facing() * Vector3(-0.30, 0, -1.0)).normalized()
	_blade = ahead
	var long := food.long_way()
	if long.length() > 1.3:
		var b := long.normalized().cross(Vector3.UP)
		b = b if b.dot(ahead) > 0.0 else -b
		var off := ahead.signed_angle_to(b, Vector3.UP)
		_blade = ahead.rotated(Vector3.UP, clampf(off, -0.85, 0.85))      # a wrist only turns so far: then it is a slanted cut


func _place(food: Food, p: Vector3) -> void:
	var n := _blade.cross(Vector3.UP)
	var inv := food.global_basis.inverse()
	var span := food.lump.along(inv * n)
	var zero := food.global_position.dot(n) - food.mid.dot(inv * n)
	var s := clampf(p.dot(n), zero + span.x + 0.0025, zero + span.y - 0.0025)
	var c := food.global_transform * (food.lump.middle - food.mid)
	_at = n * s + _blade * c.dot(_blade)


## the board under it, and how high the food stands under the edge
func _feel(food: Food) -> void:
	var space := f.cook.get_world_3d().direct_space_state
	var but: Array[RID] = []
	for it in f.cook.kitchen.items:
		if it is Food:
			but.append(it.get_rid())
	if f.hand().held:
		but.append(f.hand().held.get_rid())
	var c := food.global_position
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(_at.x, c.y + 0.02, _at.z), Vector3(_at.x, c.y - 0.2, _at.z), 1 | Item.LAYER, but))
	_floor = hit.position.y if hit else Kitchen.TOP
	_top = _floor
	for k in 5:
		var p := _at + _blade * (k - 2) * 0.018
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, _floor + 0.16, p.z), Vector3(p.x, _floor + 0.001, p.z), Item.LAYER, [f.hand().held.get_rid()] if f.hand().held else []))
		if up and up.collider is Food:
			_top = maxf(_top, up.position.y)


## the knife with its edge this high over the place of the cut. The higher, the more the tip hangs
func _pose() -> Transform3D:
	var knife := f.hand().held
	var e: Array = _cuts().edge_of(knife)
	var nod := clampf((_high - _floor) / 0.06, 0.0, 1.4) * 0.15
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	var c := (e[0] as Vector3).lerp(e[1], 0.5)
	return Transform3D(b, Vector3(_at.x, _high, _at.z) + _blade * _stroke - b * c)


# ---------------------------------------------------------------- waiting over the food

func hover(dt: float) -> Variant:
	var food := f.over as Food
	if food == null or _cuts() == null or f.hand().held == null:
		return null
	if _auto >= 0.0:
		return _chop(dt)
	_choose(food)
	_turn(f.turn)
	if _state == IN and _cuts().bite() and _flat(_aim - _at).length() < 0.05:      # it stays in what it has begun
		return _pose()
	_state = ABOVE
	_place(food, _aim)
	_feel(food)
	_stroke = 0.0
	_high = _top + 0.020
	_want = _high
	return _pose()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _turn(by: float) -> void:
	if by == 0.0:
		return
	_spin += by
	_blade = _blade.rotated(Vector3.UP, by)


# ---------------------------------------------------------------- cutting

func begin(on: Item, at: Vector3) -> void:
	_auto = -1.0
	_aim = at
	if _state != IN:
		_choose(on as Food)
		_place(on as Food, _aim)
		_feel(on as Food)
		_state = ABOVE
		_want = _top + 0.004
	else:
		_want = _high


func help() -> Item:
	if not is_instance_valid(_food) or _food.holders or _food.wide() < 0.028:
		return null
	var n := _blade.cross(Vector3.UP)
	var inv := _food.global_basis.inverse()
	var span := _food.lump.along(inv * n)
	var left := _food.global_position.dot(n) - _food.mid.dot(inv * n) + span.x
	return _food if _at.dot(n) - left > 0.055 else null       # no fingers under the blade


func work_at() -> Vector3:
	return Vector3(_at.x, _floor + 0.02, _at.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_turn(f.turn if _state != IN else 0.0)
	_want -= drag.y * PULL
	_step(dt, drag.x)
	return _pose()


func _step(dt: float, side: float) -> void:
	_last = _now()
	if not is_instance_valid(_food):
		return
	var bite: Object = _cuts().bite()
	match _state:
		ABOVE:
			_at += _blade.cross(Vector3.UP) * side * SIDE
			_feel(_food)
			_want = minf(_want, _top + 0.075)
			_high = lerpf(_high, maxf(_want, _top + 0.0005), 1.0 - exp(-32.0 * dt))
			_stroke = lerpf(_stroke, 0.0, 1.0 - exp(-10.0 * dt))
			if _want < _top and _high < _top + 0.004:
				_state = IN if _top > _floor + 0.002 else DOWN
				_bite_top = _top
				_speed = 0.0
		IN:
			_sink(dt, side, bite.food if bite else _food)
			if _want > _high:
				_high = lerpf(_high, _want, 1.0 - exp(-22.0 * dt))
				if _high > _bite_top:
					_state = ABOVE
			if _high <= _floor + 0.0004:
				_high = _floor + 0.0004
				_want = maxf(_want, _high - 0.004)
				_state = DOWN
				_knock()
		DOWN:
			_want = maxf(_want, _floor - 0.004)
			_high = lerpf(_high, maxf(_want, _floor + 0.0004), 1.0 - exp(-30.0 * dt))
			_at += _blade.cross(Vector3.UP) * side * SIDE * smoothstep(0.3, 0.6, (_high - _floor) / maxf(0.012, _bite_top - _floor))
			if _high > _floor + (_bite_top - _floor) * 0.6 + 0.004:
				_state = ABOVE


## The blade in the food. You push, the food pushes back, and each food does that in its own way
func _sink(dt: float, side: float, food: Food) -> void:
	var t: Dictionary = food.traits
	var deep := clampf((_bite_top - _high) / maxf(0.004, _bite_top - _floor), 0.0, 1.0)
	var push := maxf(0.0, _high - _want)
	var speed := 0.0
	var tall := smoothstep(0.004, 0.03, _bite_top - _floor)     # thin things give way at once
	if t.saw:                                                   # strokes along the blade
		var s := side * 0.34
		_stroke_v = lerpf(_stroke_v, s / maxf(dt, 0.001), 1.0 - exp(-25.0 * dt))
		_stroke += s
		_stroke = clampf(_stroke, -0.05, 0.05)
		if absf(_stroke) >= 0.05:
			_stroke_v = 0.0
		speed = minf(absf(_stroke_v), 0.8) * 0.30 * clampf(0.35 + push / 0.03, 0.35, 1.3) + maxf(0.0, push - float(t.hard)) * 1.1
	elif deep >= float(t.snap):                                 # it cracks
		speed = 0.55 + push * 14.0
	else:
		var need := float(t.hard) * tall
		if t.skins > 0:
			var coat := fposmod(deep * float(t.skins), 1.0)
			need *= 0.4 + 2.2 * (1.0 - smoothstep(0.0, 0.45, coat))
		speed = maxf(0.0, push - need) * 20.0 * float(t.glide)
	_speed = lerpf(_speed, speed, 1.0 - exp(-40.0 * dt))
	_high = maxf(_floor, _high - minf(_speed, 1.3) * dt)


func _knock() -> void:
	Sfx.play("board_%d" % (randi() % 3), Vector3(_at.x, _floor, _at.z), 0.5)
	Sfx.buzz(14)


## a short press: down and up again, right here
func end(moved: float, seconds: float) -> void:
	var bite: Object = _cuts().bite()
	if (moved < 0.035 and seconds < 0.28) or (_state == IN and bite and bite.deep > 0.5):
		_auto = 0.0
	elif _state != IN:
		_state = ABOVE


func _chop(dt: float) -> Transform3D:
	_auto += dt
	if not is_instance_valid(_food):
		_auto = -1.0
		return _pose()
	var bite: Object = _cuts().bite()
	var food: Food = bite.food if bite else _food
	if _state == DOWN and _high <= _floor + 0.001:              # through: up again, ready for the next one
		_auto = maxf(_auto, 1.0)
	if _auto < 1.0:
		var side := 0.0
		if _state == IN and food.traits.saw:                      # one pull of the knife for every press
			side = cos(_auto * TAU / 0.42) * 0.9 * dt / 0.12
			_want = _high - 0.018
			if _auto > 0.42:
				_auto = -1.0                                      # it stays in the meat until you press again
				return _pose()
		else:
			_want = minf(_want, _top) - 0.9 * dt / 0.10 * 0.10
			_want = maxf(_want, _floor - 0.05)
		_step(dt, side)
		if _auto > 0.9:
			_auto = 1.0
	else:
		_state = DOWN if _high < _bite_top else ABOVE
		_want = _bite_top + 0.02
		_high = lerpf(_high, _want, 1.0 - exp(-16.0 * dt))
		if _auto > 1.0 + 0.16:
			_auto = -1.0
			_state = ABOVE
	return _pose()
