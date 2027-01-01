extends "res://input/jobs/dough_cut.gd"
## The knife on a folded sheet: hold and move, and it rocks along the pack by itself and slices noodles off it. Slowly they get thin, fast they get wide.
## It begins at the end where the knife's hand is and goes towards the other hand, which holds the pack. A click only cuts the pack in two, as with any other dough.

const EVERY := 0.125             # seconds for one stroke
const PER := 0.15                # metres the knife goes for a movement as high as the picture
const LEAST := 0.0026            # nobody cuts thinner than this
const WIDEST := 0.013
const AHEAD := 0.035             # so far it still goes on after you have stopped
const LIFTS := 0.007             # so high it comes out over the dough
const BEGINS := 0.018            # moved so far, and it is no click any more

var _s: Ribbons
var _slicing := false
var _ready := false              # the knife has arrived at the end of the pack
var _moved := 0.0
var _x := 0.0                    # where the knife is, along the strips' x
var _goal := 0.0
var _beat := 0.0                 # 0 up, 0.5 down on the board, 1 up again
var _claw := Transform3D()


func title() -> String:
	return "slice"


func motion() -> String:
	return "side"


func alone(_t: float) -> Vector2:
	return Vector2(0.25, 0)


func fits(held: Item, hit: Dictionary) -> Item:
	if _slicing:
		return _d if is_instance_valid(_d) else null
	var it := super(held, hit)
	return it if it is Dough and it.folded() and Noodles.at(f.cook.kitchen) and _square(it) else null


## does the pack lie so that the knife can go across it?
func _square(d: Dough) -> bool:
	var w := d.global_basis * Vector3(d.ply_way.x, 0, d.ply_way.y)
	return absf(w.normalized().dot(f.cook.facing().z)) > 0.75


func _look(d: Dough) -> void:
	_d = d
	var w := d.global_basis * Vector3(d.ply_way.x, 0, d.ply_way.y)
	_blade = (w * -signf(w.dot(f.cook.facing().z))).normalized()


func _turn() -> void:
	pass


func begin(on: Item, at: Vector3) -> void:
	super(on, at)
	_owes = false
	_slicing = false
	_ready = false
	_moved = 0.0
	_s = null


func frame(dt: float, drag: Vector2) -> Transform3D:
	_moved += drag.length()
	if not _slicing:
		if _moved > BEGINS and is_instance_valid(_d) and _d.folded():
			_set_up()
		elif _owes or _state != OVER:
			return super(dt, Vector2.ZERO)
		return _pose()
	if not is_instance_valid(_s) or not is_instance_valid(_d) or not _d.lies():
		return _pose()
	_goal = minf(_goal + drag.length() * PER, _x + AHEAD)
	var end_ := _length()
	if not _ready:                                           # over to the end of the pack first
		var to := _place(0.0, _high)
		_at = _at.lerp(Vector3(to.x, _at.y, to.z), 1.0 - exp(-14.0 * dt))
		if Vector2(_at.x - to.x, _at.z - to.z).length() < 0.004:
			_ready = true
			_goal = maxf(_goal, 0.004)
		return _pose()
	var going := _goal - _x > LEAST * 0.5 and _x < end_ - 0.0005
	if going or _beat > 0.0:
		_beat += dt / EVERY
	var was := _down
	var fall := sin(clampf(_beat, 0.0, 1.0) * PI)
	if _beat < 0.5:                                          # on its way down it slides on
		var step := clampf(_goal - _s_at(), 0.0, WIDEST)
		var left_ := end_ - _s_at()
		var least := maxf(LEAST, left_ / maxf(Ribbons.MOST - 1 - _s.cuts.size(), 1.0))
		if step < least:
			step = 0.0 if _beat < 0.12 else least
			if _beat < 0.12:
				_beat = 0.0
		if left_ - step < 0.003:
			step = left_
		_x = _s_at() + step * smoothstep(0.0, 0.42, _beat)
		_down = false
	elif not was:
		_down = true
		_cut_here()
	if _beat >= 1.0:
		_beat = 0.0
	var top := float(_s.at_x(_s.start() + _s.way * _x)[2]) + LIFTS
	_high = lerpf(top, 0.0006, fall)
	var p := _place(_x, 0.0)
	_at = Vector3(p.x, _at.y, p.z)
	return _pose()


var _down := false


## how much has been cut, metres from where it began
func _s_at() -> float:
	return absf(_s.now_at() - _s.start())


func _length() -> float:
	return _s.to - _s.from


func _place(x: float, up: float) -> Vector3:
	var r := _s.at_x(_s.start() + _s.way * maxf(x, 0.002))
	return _s.global_transform * Vector3(_s.start() + _s.way * x, up, (float(r[0]) + float(r[1])) * 0.5)


func _set_up() -> void:
	var all := NoodleCuts.at(f.cook.kitchen)
	var across := f.cook.facing().x * -f.hand().side
	var w := _d.ply_way.normalized()
	var u := _d.global_basis * Vector3(w.y, 0, -w.x)
	_s = all.begin(_d, 1.0 if u.dot(across) > 0.0 else -1.0)
	_slicing = true
	_ready = false
	_x = 0.0
	_goal = 0.0
	_beat = 0.0
	_down = false


func _cut_here() -> void:
	NoodleCuts.at(f.cook.kitchen).slice(_s, _s.start() + _s.way * _x)
	Sfx.play("knife_soft", _at, 0.45, randf_range(0.95, 1.12))
	Sfx.buzz(8)


## the other hand lies on what is still whole, its knuckles towards the blade
func left(_dt: float) -> Variant:
	if not _slicing or not is_instance_valid(_s) or not is_instance_valid(_d):
		return null
	var o := f.other()
	o.mood = "press"
	o.push = 0.35
	o.reach_to = null
	var rest := _length() - _x
	var x := _x + minf(0.075, rest + 0.05)
	var r := _s.at_x(_s.start() + _s.way * minf(x, _length() - 0.002))
	var p := _s.global_transform * Vector3(_s.start() + _s.way * x, float(r[2]) * smoothstep(0.0, 0.02, rest - 0.02), lerpf(float(r[0]), float(r[1]), 0.5))
	var arm := f._arm(p, o.side)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	var y := (Vector3.UP + z * 0.10).normalized()
	z = (z - y * z.dot(y)).normalized()
	_claw = Transform3D(Basis(y.cross(z), y, z), p + z * 0.030 + Vector3.UP * 0.0165)
	return _claw


func near() -> float:
	return 0.52


func end(moved: float, seconds: float) -> void:
	if not _slicing:                                         # a click: straight through, in two
		_owes = true
	elif is_instance_valid(_s):
		NoodleCuts.at(f.cook.kitchen).finish(_s)
	_slicing = false
	super(moved, seconds)
