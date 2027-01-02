extends HandJob
## Bread over a salad or an empty bowl: both hands tear it to pieces, and they rain into the bowl. A click tears a handful, more than that for as
## long as you go on pulling. A flat bread is just one handful, of a loaf the rest stays in your hand.

const COMES := 0.26
const HANDFUL := 95.0            # grams
const RIPS := 4                  # so many times for one handful
const LONG := 0.15               # how far one rip is pulled, in heights of the picture
const ITSELF := 0.30             # seconds a rip takes by itself
const HIGH := 0.105              # over the rim

var _v: Item
var _b: Item
var _t := 0.0
var _pull := 0.0                 # 0 to 1: so far this piece is torn
var _gone := false               # it is off already, the hand goes back for the next one
var _done := 0
var _self := false
var _over := true
var _fingers := HoldOn.new()


func _part() -> Mortars:
	return f.cook.kitchen.get_node_or_null("Mortars") as Mortars


func title() -> String:
	return "tear"


func motion() -> String:
	return "out"


func alone(_t: float) -> Vector2:
	return Vector2(0.14, 0)


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or _part() == null:
		return null
	if f.working() and is_instance_valid(_v):
		return _v
	if hit.is_empty():
		return null
	var it := hit.collider as Item
	var v := it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	return v if v and _part().tears(held, v) else null


func begin(on: Item, _p: Vector3) -> void:
	_v = on
	_b = f.hand().held
	_t = 0.0
	_pull = 0.0
	_gone = false
	_done = 0
	_self = false
	_over = false
	_fingers = HoldOn.new()
	var h := f.hand()
	var t := _pose()
	if _b is Flatbread:                                      # at the end that is torn last
		var far := Vector3(0, -0.0033, (_b as Flatbread).half.y)
		f.cook.kitchen.shift(h, Grips.best(_b.card, h.side, far, t.basis.inverse() * f._arm(t * far, h.side)), COMES)
		_part().stretch(_b)
	else:                                                    # a loaf lies in the open hand, however it was turned before
		f.cook.kitchen.shift(h, _b.use_grip(h.side, h.use, t.basis.inverse() * f._arm(t.origin, h.side)), COMES)


func work_at() -> Vector3:
	return _v.global_position + Vector3.UP * 0.10 if is_instance_valid(_v) else f._spot


func near() -> float:
	return 0.40


func pace() -> float:
	return 0.12


## the end that is torn over the middle of the bowl, the other one in your hand
func _pose() -> Transform3D:
	var side := f.hand().side
	var z := (f.cook.facing() * Vector3(side * 0.94, 0.10, 0.34)).normalized()
	var at := _v.global_position
	at.y = f.cook.kitchen.rim_of(_v) + HIGH
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	var shake := _pull * (1.0 - _pull) * 4.0 if not _gone else 0.0
	at += z * (0.030 + 0.020 * shake)
	if _b is Flatbread:
		return Transform3D(b, at - b * (_b as Flatbread).over_it(Vector3(0, 0, (_b as Flatbread).edge())).origin)
	var s := Ware.shape(_b)
	var own := Basis((s.up as Vector3).cross((s.to - s.from).normalized()), s.up, (s.to - s.from).normalized())
	b = b * own.inverse()
	return Transform3D(b, at - b * (s.from as Vector3).lerp(s.to, Ware.eaten(_b)))


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not is_instance_valid(_b) or not is_instance_valid(_v) or f.hand().held != _b or _b.is_queued_for_deletion():
		_over = true
		return f.hand().aim
	if _t < COMES:
		return _pose()
	if _gone:
		_pull = maxf(0.0, _pull - dt / 0.13)
		if _pull == 0.0:
			_gone = false
			if _self and _done >= RIPS:
				_over = true
		return _pose()
	_pull += (absf(drag.x) + absf(drag.y) * 0.6) / LONG + (dt / ITSELF if _self else 0.0)
	if _pull >= 1.0:
		_pull = 1.0
		_gone = true
		_done += 1
		var one := HANDFUL / RIPS / Mortars.whole(_b)
		var share := Ware.eaten(_b) + one
		if share > 1.0 - one * 0.5:                          # no crumb stays in the hand
			share = 1.0
		_over = share == 1.0
		Sfx.buzz(14)
		_part().tear(_b, _v, share)
	return _pose()


## the other hand tears at the free end
func left(_dt: float) -> Variant:
	if _over or not is_instance_valid(_b) or _b.is_queued_for_deletion() or f.other().held:
		return null
	var fresh := _fingers.fresh(_done)
	var e := Mortars.torn_at(_b)
	var way := f.cook.facing() * Vector3(-f.hand().side * 0.80, -0.35, 0.30)
	var far := (0.055 * _pull * _pull) if not _gone else 0.055 * _pull
	return [_fingers.at(f.other(), e.origin + way * far, e.basis.x, 0.007 if _b is Flatbread else 0.022), maxf(maxf(0.05, COMES - _t), _pull * 0.13 if _gone else 0.0), fresh]


func end(moved: float, _seconds: float) -> void:
	_self = moved < 0.05 or _done > 0 and _done < RIPS
	if not _self:
		_over = true


func busy() -> bool:
	return not _over and _self
