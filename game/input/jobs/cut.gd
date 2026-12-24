extends HandJob
## Cutting with the knife on a flat screen. Aim at a food: the knife waits right over that place, square across it.
## Press and pull down: the blade goes down with your hand, push up and it comes up again, to the side it wanders along the food.
## So how thick a slice gets is up to you. A short press is one chop. The wheel or a second finger turns the knife.
##
## This only says where the knife is. That something falls apart is the business of Cuts, which watches the edge.

enum { ABOVE, IN, DOWN }

const PULL := 0.42               # metres of knife for a movement as high as the picture
const SIDE := 0.30
const FAST := 0.85                # metres a second: faster than this the hand can't follow
const DROP := 1.25                # and this fast it falls in a chop
const NEAR := 0.05                # this close beside a food the knife still means the food
const HOP := 0.055                # how high it goes between two chops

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
var _sure := false               # pulled down so far that this chop goes through, even if the hand is already on its way up
var _wait := 0.0
var _up := 0.0                   # how fast it rises and falls right now: a hand has to get going first
var _down := 0.0
var _late := 0.0
var _made := 0                   # how many cuts there were when this one began
var _lift := false               # after a cut: up it goes, all the way
var _along := 0.0                # sideways movement that came while the blade was still in the food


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
	if food == null:                                        # just beside it counts too: nobody loses the knife over a near miss
		var near := NEAR
		for it in f.cook.kitchen.items:
			if it is Food and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(hit.position) - it.reach() < near:
				var g: float = it.beside(hit.position)
				if g < near:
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
	var s := p.dot(n)
	var least := 0.0025 if food.beside(p) < 0.004 else minf(0.008, (span.y - span.x) * 0.3)      # missed the end: a slice you can see, not a shaving
	s = clampf(s, zero + span.x + least, zero + span.y - least)
	var c := food.global_transform * (food.lump.middle - food.mid)
	_at = n * s + _blade * c.dot(_blade)


## places the cut and feels for the food there. Beside its thin end there is nothing to feel: then a little further in
func _find_place(food: Food) -> void:
	_place(food, _aim)
	_feel(food)
	var c := food.global_transform * (food.lump.middle - food.mid)
	var n := _blade.cross(Vector3.UP)
	for k in 6:
		if _top > _floor + 0.003:
			break
		_at += n * signf((c - _at).dot(n)) * 0.005
		_feel(food)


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
	var c := (e[0] as Vector3).lerp(e[1], 0.62)                 # towards the tip, so the hand does not cover the food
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
	_find_place(food)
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
		_find_place(on as Food)
		_state = ABOVE
		_sure = false
		_along = 0.0
		_want = _top + 0.004
	else:
		_want = _high


func help() -> Item:
	if not is_instance_valid(_food) or _food.holders or _food.wide() < 0.024:
		return null
	var n := _blade.cross(Vector3.UP)
	var inv := _food.global_basis.inverse()
	var span := _food.lump.along(inv * n)
	var left := _food.global_position.dot(n) - _food.mid.dot(inv * n) + span.x
	if _at.dot(n) - left < 0.045:                             # no room for fingers beside the blade
		_food.steady = Vector3.INF
		return null
	_food.steady = Vector3(_at.x, _food.global_position.y, _at.z)
	_food.steady_way = -n
	return _food


func work_at() -> Vector3:
	return Vector3(_at.x, _floor + 0.02, _at.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_turn(f.turn if _state != IN else 0.0)
	_want -= drag.y * PULL
	_step(dt, drag.x, drag.y)
	return _pose()


func _step(dt: float, side: float, down := 0.0) -> void:
	_last = _now()
	if not is_instance_valid(_food):
		return
	if not (_state == DOWN and _lift):
		_cuts().mean_it()
	var bite: Object = _cuts().bite()
	match _state:
		ABOVE:
			_along += side * SIDE
			var food_top := _top - (_top - _floor) * 0.6
			if _want < food_top and _top > _floor + 0.002:
				_sure = true                                       # a chop: from here on the knife finishes what the hand began
			if _sure:
				_down = minf(_down + 0.024 / maxf(dt, 0.002), DROP)
				_high = maxf(_top - 0.001, _high - _down * minf(dt, 0.03))
			else:
				_down = 0.0
				var by := _along * (1.0 - exp(-28.0 * dt))
				_along -= by
				_at += _blade.cross(Vector3.UP) * by
				_feel(_food)
				_want = minf(_want, _top + HOP)
				_high = lerpf(_high, maxf(_want, _top + 0.0005), 1.0 - exp(-32.0 * dt))
			_stroke = lerpf(_stroke, 0.0, 1.0 - exp(-10.0 * dt))
			if (_sure or _want < _top) and _high < _top + 0.004:
				_state = IN if _top > _floor + 0.002 else DOWN
				_bite_top = _top
				_made = _cuts().made
				_cuts().new_stroke()
				_speed = DROP * 0.6 if _sure else 0.0
				_wait = 0.0
				_lift = false
		IN:
			_along += side * SIDE * (0.0 if _food.traits.saw else 1.0)
			var food: Food = bite.food if bite else _food
			if _want < _bite_top - (_bite_top - _floor) * 0.7 - float(food.traits.hard):
				_sure = true
			if food.traits.saw and absf(side) > absf(down) + 0.0002:       # sawing: the blade works its way down by itself
				_want = minf(_want, _high - 0.012)
			_sink(dt, side + down * 0.8 if food.traits.saw else side, food)      # up and down is a sawing arm too
			if _want > _high and not _sure:
				_high = lerpf(_high, _want, 1.0 - exp(-22.0 * dt))
				if _high > _bite_top:
					_state = ABOVE
					_sure = false
			if _high <= _floor + 0.0004:
				_high = _floor + 0.0004
				_want = maxf(_want, _high - 0.004)
				_state = DOWN
				_up = 0.0
				_down = 0.0
				_knock()
		DOWN:
			_wait += dt
			if _still_falling():
				_up = 0.0
				_high = _floor + 0.0004
				return
			_along += side * SIDE
			_want = maxf(_want, _floor - 0.004)
			_want = minf(_want, _bite_top + HOP)
			_lift = _lift or _want > lerpf(_floor, _bite_top, 0.6) or bool(_food.traits.saw)
			if _lift:
				_want = maxf(_want, _bite_top + 0.012)
			_rise(_want if _lift else _floor + 0.0004, 24.0, dt)
			if _high > lerpf(_floor, _bite_top, 0.75) + 0.003:
				_state = ABOVE
				_sure = false


## is the knife over the place of the cut?
func _here() -> bool:
	return _flat(_edge() - _at - _blade * _stroke).length() < 0.008


## the middle of the real edge
func _edge() -> Vector3:
	var e: Array = _cuts().edge_of(f.hand().held)
	return f.hand().held.global_transform * (e[0] as Vector3).lerp(e[1], 0.62)


## up from the board: quick, but it has to get going first, or the hand would swing through the table
func _rise(to: float, hurry: float, dt: float) -> void:
	_up = minf(_up + 0.012 / maxf(dt, 0.002), 1.6)
	_high += clampf((to - _high) * (1.0 - exp(-hurry * dt)), -_up * dt, _up * dt)


## the hand is a little behind where it should be: the blade has to be down on the board before it may come up
func _still_falling() -> bool:
	if _wait > 0.4:
		return false
	return _cuts().bite() != null or (_cuts().made == _made and _edge().y > _floor + 0.006)


## The blade in the food. You push, the food pushes back, and each food does that in its own way
func _sink(dt: float, side: float, food: Food) -> void:
	var t: Dictionary = food.traits
	var deep := clampf((_bite_top - _high) / maxf(0.004, _bite_top - _floor), 0.0, 1.0)
	var push := maxf(0.0, _high - (minf(_want, _floor - 0.012) if _sure else _want))
	var speed := 0.0
	var tall := smoothstep(0.004, 0.03, _bite_top - _floor)     # thin things give way at once
	if t.saw:                                                   # strokes along the blade
		var s := side * 0.34
		_stroke_v = lerpf(_stroke_v, s / maxf(dt, 0.001), 1.0 - exp(-25.0 * dt))
		_stroke += s
		_stroke = clampf(_stroke, -0.05, 0.05)
		if absf(_stroke) >= 0.05:
			_stroke_v = 0.0
		speed = minf(absf(_stroke_v), 0.8) * 0.30 * clampf(0.65 + push / 0.04, 0.65, 1.3) + (0.045 if push > float(t.hard) else 0.0)
	elif deep >= float(t.snap):                                 # it cracks
		speed = 0.55 + push * 14.0
	else:
		var need := float(t.hard) * tall
		if t.skins > 0:
			var coat := fposmod(deep * float(t.skins), 1.0)
			need *= 0.4 + 2.2 * (1.0 - smoothstep(0.0, 0.45, coat))
		speed = maxf(0.0, push - need) * 20.0 * float(t.glide)
	_speed = lerpf(_speed, speed, 1.0 - exp(-(16.0 if t.saw else 40.0) * dt))
	_high = maxf(_floor, _high - minf(_speed, FAST) * minf(dt, 0.03))


func _knock() -> void:
	if Time.get_ticks_msec() - int(_cuts().last) > 200:          # the blade meets the bare board: a cut makes its own sound
		Sfx.play("chop", Vector3(_at.x, _floor, _at.z), 0.35)
	Sfx.buzz(14)


## a press without a pull is one chop, right here, however long it was held
func end(moved: float, seconds: float) -> void:
	if is_instance_valid(_food):
		_food.steady = Vector3.INF
	var bite: Object = _cuts().bite()
	if (moved < 0.035 and (seconds < 0.28 or _state == ABOVE)) or (_state == IN and bite and bite.deep > 0.5):
		_auto = 0.0
		_late = 0.0
	elif _state != IN:
		_state = ABOVE


func _chop(dt: float) -> Transform3D:
	_auto += dt
	if not is_instance_valid(_food):
		_auto = -1.0
		return _pose()
	if _state == ABOVE and _auto < 1.0 and _late < 0.35 and not _here():      # clicked while the knife was still on its way to the place
		_late += dt
		_auto = 0.0
		return _pose()
	var bite: Object = _cuts().bite()
	var food: Food = bite.food if bite else _food
	if _state == DOWN and _high <= _floor + 0.001 and not _still_falling():              # through: up again, ready for the next one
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
		_rise(_want, 18.0, dt)
		if _auto > 1.0 + 0.16:
			_auto = -1.0
			_state = ABOVE
	return _pose()
