extends HandJob
## Picking, never one by one: press on a plant and the hand takes it and those around it, one after the other, for as long as you hold.
## Move, and it goes along. With a basket on your arm they hop in there; without one a click puts one into your hand.

const ROUND := 0.50              # what grows this near to where you point comes along, metres
const FAR := 1.3
const CLOSE := 0.045
const TUG := 0.085               # seconds a stem holds before it gives
const TUFT := 0.23               # what stands so near to it comes along in the same grip
const FULL := 5                  # and so many fit in one hand
const SCRAPE := 0.20             # seconds for one clod of dry earth. Moving the hand makes it quicker

var _g: Gather
var _aim := Vector3.ZERO
var _one := [-1, -1]
var _pull := 0.0
var _t := 0.0
var _got := 0
var _left := false
var _over := false
var _trug: Trug
var _way := Vector3.FORWARD
var _out := Transform3D()
var _dug := 0
var _more: Array[Array] = []     # what the hand has torn loose with it, on its way into the basket one after the other
var _next := 0.0
var _claw := 0.0


func title() -> String:
	return "take"


func fits(held: Item, hit: Dictionary) -> Item:
	if held:
		return null
	_g = f.cook.kitchen.get_node_or_null("Gather")
	if _g == null or hit and hit.collider is Item:
		return null
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var on := _g.plant_at(a, n, a.distance_to(hit.position) if hit else 3.0, f.cook.place)
	if on[0] < 0:
		return null
	_one = on
	_g.show_knob(on[0], on[1])
	return _g.knob


func begin(_on: Item, _at: Vector3) -> void:
	_aim = _g.patches[_one[0]].stem(_one[1])
	_t = 0.0
	_pull = 0.0
	_got = 0
	_dug = 0
	_claw = 0.0
	_more.clear()
	_left = false
	_over = false
	_trug = _g.trug_of(f.cook.kitchen.me())
	if _trug and not _trug.room(_g.patches[_one[0]].kind):
		_trug = null
	_out = f.hand().aim


func work_at() -> Vector3:
	return _aim + Vector3.UP * 0.02


func near() -> float:
	return 0.52


func low() -> float:
	return 0.26 * smoothstep(0.7, 0.2, _aim.y - Clearing.high(Vector2(_aim.x, _aim.z)))


## the hand with the stem between its fingers
func _pose(stem: Vector3, back: float) -> Transform3D:
	var from := f.cook.shoulder(1.0)
	var way := stem - from
	var flat := Vector3(way.x, 0, way.z).normalized()
	_way = _way.slerp(flat, 0.3).normalized() if _way.dot(flat) > -0.9 else flat
	var steep := clampf(atan2(-way.y, Vector2(way.x, way.z).length()), 0.0, 1.0)
	var b := Basis(_way.cross(Vector3.UP), Vector3.UP, -_way) * Basis(Vector3.RIGHT, -steep * 0.9) * Basis(Vector3.BACK, 0.75)
	return Transform3D(b, stem - b * Vector3(0.0, -0.020, -0.082) + (Vector3.UP * 0.75 - _way * 0.65) * back)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if h.held or _over:
		_over = true
		h.mood = "rest"
		return f.cook.global_frame() * f._r.x
	_aim += f.cook.facing() * Vector3(drag.x, 0, drag.y) * 0.9
	_next -= dt
	if _more and _next <= 0.0:
		_next = 0.045
		var m: Array = _more.pop_front()
		if _g._still(m[0], m[1]) and _trug and _trug.room(_g.patches[m[0]].kind):
			_g.act("pick", [m[0], m[1], _trug.id, _g.day])
	if _one[0] < 0 or not _g._still(_one[0], _one[1]):
		_g.let_go_plant()
		_pull = 0.0
		_one = [-1, -1]
		if _more:                                            # the hand waits a blink until they are all gone
			h.mood = "fist"
			return _pose(_aim + Vector3.UP * 0.05, 0.05)
		if _left and _got > 0:
			_over = true
		else:
			_one = _g.plant_near(_aim, ROUND, f.cook.place)
			if _one[0] < 0:                                  # nothing left here: on to the next clump within reach
				_one = _g.plant_near(_aim, FAR, f.cook.place)
				if _one[0] >= 0:
					_aim = _g.patches[_one[0]].stem(_one[1])
			if _one[0] >= 0 and _trug and not _trug.room(_g.patches[_one[0]].kind):
				_over = true                                 # full
				Sfx.play("wicker", _trug.global_position, 0.8, 0.8)
		if _one[0] < 0 or _over:
			_over = _over or _left
			h.mood = "steady"
			var rest := _pose(_aim + Vector3.UP * 0.05, 0.05)
			return rest
	var p := _g.patches[_one[0]]
	var stem := p.stem(_one[1])
	if p.closed(_one[1]):
		return _dig(p, dt, drag)
	_g.stir(h.aim * Vector3(0, -0.02, -0.08))
	h.reach_to = null
	if _pull <= 0.0:
		h.mood = "steady"
		var there := _pose(stem, 0.0)
		if h.aim.origin.distance_to(there.origin) > (CLOSE if _got == 0 else 0.09) and _t < 1.2:
			return there
		_t = 0.0
	_pull += dt / TUG
	h.mood = "fist"
	var s := clampf(_pull, 0.0, 1.0)
	var pose := _pose(stem, 0.045 * s)
	_g.pull(_one[0], _one[1], s, stem.lerp(pose * Vector3(0, -0.020, -0.082), 1.0) + Vector3.UP * 0.02)
	if _pull >= 1.0:
		_t = 0.0
		_got += 1
		var k := f.cook.kitchen
		if _trug:
			_g.act("pick", [_one[0], _one[1], _trug.id, _g.day])
			Sfx.buzz(12)
			_aim = Vector3(stem.x, _aim.y, stem.z).lerp(_aim, 0.5)
			for i in p.plants.size():
				if p.there[i] and not p.closed(i) and _more.size() < FULL - 1 and p.stem(i).distance_to(stem) < TUFT:
					_more.append([_one[0], i])
		else:
			var id := k.new_id()
			_g.act("pluck", [_one[0], _one[1], id, _g.day])
			var it := k.thing(id)
			if it:
				f._spot = it.global_position
				f._choose_grip(h, it)
				k.grab(h, it, h.grip)
			_over = true
		_pull = 0.0
		_one = [-1, -1]
	return pose


## dry earth over a truffle: the fingers rake it away, clod after clod
func _dig(p: WildPatch, dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	var mid := p.plants[_one[1]].origin + Vector3.UP * 0.045
	var base := _pose(mid, 0.0)
	h.mood = "steady"
	if _dug == 0 and _claw == 0.0 and h.aim.origin.distance_to(base.origin) > 0.07 and _t < 0.8:
		return base
	_t = 0.0
	if _left and _dug >= 3:                                  # a click does three
		_over = true
		return base
	_claw += dt / SCRAPE + drag.length() * 5.0
	var s := fposmod(_claw, 1.0)
	if _claw >= 1.0:
		_claw = s
		_dug += 1
		_g.act("dig", [_one[0], _one[1], _g.day])
		Sfx.buzz(8)
	base.origin += (_way * (0.055 - 0.11 * s) + _way.cross(Vector3.UP) * 0.035 * sin(_dug * 2.4)) + Vector3.UP * 0.035 * maxf(0.0, cos(s * TAU))
	return base


func end(_moved: float, _seconds: float) -> void:
	_left = true


func busy() -> bool:
	if _over or _t > 1.4:
		_g.let_go_plant()
		return false
	return true
