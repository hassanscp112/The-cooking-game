extends HandJob
## The wheel or the knife on a baked pizza. Point at its crust or anywhere outside its middle, and a line shows the cut from there right through the
## middle; near the middle the line goes where you point. The wheel or a second finger turns it freely.
## Keep pressing and pull: the point goes in on the far side, the blade rocks down and is drawn towards you, and what it has passed is cut.
## The wheel is put down before the crust on your side and rolls away from you: nothing lies between your eyes and the cut.
## It goes through everything that lies in the line, also through slices that are cut already. Who just keeps pressing gets one cut after the other,
## until there are six even slices.

const PULL := 1.9                # so many whole cuts for a movement as high as the picture
const CLICK := 0.36              # and a short press does so much of one
const SPEED := 1.9               # whole cuts a second at the most
const INNER := 0.34              # this near to the middle, as a share of the size, the line leaves the middle alone
const WAIT := 0.030              # the edge over the crust while you aim
const NOD := 0.30                # how steep the blade stands when its point goes in
const BREATH := 0.16              # seconds between two cuts while you keep pressing
const LEAN := deg_to_rad(38.0)   # how steep the handle of the wheel stands
const EVEN := deg_to_rad(9.0)    # so near to a third of a half turn the line falls into place: six even slices

var _on: Item                    # what the pointer means
var _aim := Vector3.ZERO
var _mid := Vector3.ZERO         # the middle of the whole pizza, or of a piece that lies alone
var _size := 0.15
var _way := Vector3.ZERO         # flat, away from you: the way the point of the knife looks
var _at := Vector3.ZERO          # a place on the line
var _free := false               # you have turned it yourself
var _from := 0.0                 # the line's near and far end, metres along _way from _at
var _to := 0.0
var _prey: Array[Item] = []
var _k := 0.0                    # how much of the cut is done
var _want := 0.0
var _saw := 0.0                  # the blade is pushed forward so far, metres
var _high := 0.05                # the edge over the table
var _down := false
var _busy := false
var _rest := 0.0                 # after a cut: it comes up first
var _first := true
var _heard := 0.0
var _rolls := false              # it is the wheel
var _last: Dictionary = {}       # what has just been cut: {whole, mid, way}, for the next cut
var _next := 0.0


func title() -> String:
	return "cut"


func motion() -> String:
	return easiest("up" if _rolls else "down")


func alone(_t: float) -> Vector2:
	return Vector2(0, -0.56 if _rolls else 0.36)


func _pizzas() -> Pizzas:
	return f.cook.kitchen.get_node_or_null("Pizzas") as Pizzas


func fits(held: Item, hit: Dictionary) -> Item:
	if _first:                                               # the knife's other job takes whatever food is near: on a pizza this one is asked before it
		_first = false
		_go_ahead.call_deferred()
	if held == null or not (held.kind == "knife" or held is PizzaWheel) or held.cargo or _pizzas() == null:
		return null
	if _busy and is_instance_valid(_on):
		return _on
	if hit.is_empty():
		return null
	var on := _pizzas().to_cut(hit.collider as Item)
	if on == null:
		if _on:
			_leave()
		return null
	_on = on
	_aim = hit.position
	_rolls = held is PizzaWheel
	return on


func _go_ahead() -> void:
	for j in f.jobs:
		if (j.get_script() as Script).resource_path.get_file() == "cut.gd" and f.jobs.find(j) < f.jobs.find(self):
			f.jobs.erase(self)
			f.jobs.insert(f.jobs.find(j), self)
			return


## the knife goes away: the cheese closes again over a cut that was not finished
func _leave() -> void:
	_show(Vector3.ZERO, Vector3.ZERO, false)
	_on = null
	_k = 0.0
	_want = 0.0
	_free = false
	_prey.clear()


# ---------------------------------------------------------------- where the line goes

## The pieces of this pizza that still lie where they were cut, with this one
func _together(o: PizzaSlice) -> Array[PizzaSlice]:
	var out: Array[PizzaSlice] = []
	var c := _middle_of(o)
	for it in f.cook.kitchen.items:
		if it is PizzaSlice and it.whole == o.whole and _pizzas().to_cut(it) and _middle_of(it).distance_to(c) < 0.03 and it.global_basis.x.dot(o.global_basis.x) > 0.98:
			out.append(it)
	return out


## where the middle of the whole pizza was, seen from this slice
func _middle_of(o: PizzaSlice) -> Vector3:
	return o.global_transform * Vector3(-o.piece.middle.x, 0, -o.piece.middle.y)


func _line(turned: float) -> void:
	var all: Array[Item] = []
	var lines := []                                          # the cuts there are already, radians in the world
	if _on is PizzaSlice:
		var o := _on as PizzaSlice
		var them := _together(o)
		all.assign(them)
		var alone := them.size() < 2
		_mid = o.global_position if alone else _middle_of(o)
		_size = o.wide() if alone else sqrt(o.whole.area / PI)
		for l: Vector2 in o.whole.lines:                     # which way it went, and how far beside the middle
			var w := o.global_basis * Vector3(cos(l.x), 0, sin(l.x))
			lines.append(Vector2(atan2(w.z, w.x), l.y))
	else:
		all.append(_on)
		_mid = _on.global_position
		_size = (_on as Dough).radius
	var off := (_aim - _mid) * Vector3(1, 0, 1)
	var ahead := f.cook.facing() * Vector3.FORWARD
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	if _way == Vector3.ZERO:
		_way = ahead
	if absf(turned) > 0.0005:
		_free = true
		_way = _way.rotated(Vector3.UP, turned * 1.5)
	var far := off.length()
	var through := far < _size * INNER or _free             # it goes where you point, not through the middle
	if not through:
		_way = off / far
	var a := atan2(_way.z, _way.x)
	if not _free:
		a = _even(a, lines, not through)
		_way = Vector3(cos(a), 0, sin(a))
	if _way.dot(ahead) < 0.0:                                # the point looks away from you
		_way = -_way
	var side := _way.cross(Vector3.UP)
	_at = _mid + side * off.dot(side) if through else _mid
	_at.y = _on.global_position.y
	# what lies in it
	_prey.clear()
	_from = INF
	_to = -INF
	for o in all:
		var e := _ends(o)
		if e:
			_prey.append(o)
			_from = minf(_from, e[0])
			_to = maxf(_to, e[1])


static func _between(a: float, b: float) -> float:
	return absf(wrapf(a - b, -PI / 2.0, PI / 2.0))


## Two cuts square to each other are never made: the line gives way. It likes to fall into place for even slices, or beside another cut for
## even strips. `middle`: it goes through the middle
func _even(a: float, lines: Array, middle: bool) -> float:
	for l: Vector2 in lines:
		if not middle:
			if _between(a, l.x) < EVEN:
				return l.x
			continue
		for third: float in [PI / 3.0, -PI / 3.0]:
			if _between(a, l.x + third) < EVEN * 1.4 and lines.all(func(o: Vector2) -> bool: return _between(l.x + third, o.x) > 0.2):
				return l.x + third
	var most := deg_to_rad(64.0 if lines.size() < 3 else 80.0)
	for i in 45:
		for way: float in [1.0, -1.0]:
			var b := a + way * deg_to_rad(i * 2.0)
			if lines.all(func(l: Vector2) -> bool: return _between(b, l.x) <= most and (not middle or absf(l.y) > 0.02 or _between(b, l.x) > 0.32)):
				return b
	return a


## where the line enters and leaves it, metres along _way from _at, or [] if there is nothing to cut
func _ends(o: Item) -> Array:
	var t := o.global_transform.affine_inverse()
	var q := t * _at
	var n := (t.basis * _way.cross(Vector3.UP)).normalized()
	var c := Vector2(q.x, q.z)
	var dir := Vector2(n.x, n.z)
	var span: PackedFloat32Array
	if o is PizzaSlice:
		c += o.piece.middle
		span = o.piece.through(dir, dir.dot(c))
	else:
		var p := _pizzas().at(o as Dough)
		var lie := dir.orthogonal()
		var rim := func(to: Vector2) -> float:                # from the place on the line out to the rim
			var x := 0.0
			for i in 24:
				if (c + to * (x + 0.01)).length() > p.far((c + to * (x + 0.01)).angle()):
					break
				x += 0.01
			for i in 6:
				var step := 0.005 / (1 << i)
				if (c + to * (x + step)).length() < p.far((c + to * (x + step)).angle()):
					x += step
			return x
		span = PackedFloat32Array([dir.orthogonal().dot(c) - rim.call(-lie), dir.orthogonal().dot(c) + rim.call(lie)])
	if span.is_empty():
		return []
	var along := dir.orthogonal()
	var way := t.basis * _way
	var same := signf(along.dot(Vector2(way.x, way.z)))
	var x0 := (span[0] - along.dot(c)) * same
	var x1 := (span[1] - along.dot(c)) * same
	return [minf(x0, x1), maxf(x0, x1)]


# ---------------------------------------------------------------- the knife over it

func _edge() -> Array:
	return f.cook.kitchen.get_node("Cuts").edge_of(f.hand().held)


## Up to here it is cut: metres along _way from _at. The knife begins on the far side, the wheel on yours
func _front() -> float:
	return lerpf(_from, _to + 0.004, _k) if _rolls else lerpf(_to, _from - 0.004, _k)


## The disc stands on its edge, and its front is where the crust opens. Before the cut it waits beside the crust
func _pose_wheel() -> Transform3D:
	var mid := lerpf(_from - 0.040, _to - 0.018, smoothstep(0.0, 0.06, _k) * 0.06 + _k * 0.94)
	var lean := LEAN + 0.16 * _k
	var z := -_way * cos(lean) + Vector3.UP * sin(lean)
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), _at + _way * mid + Vector3.UP * (_high + PizzaWheel.R))


func _pose() -> Transform3D:
	if _rolls:
		return _pose_wheel()
	var knife := f.hand().held
	var e := _edge()
	var long := (e[1] as Vector3).distance_to(e[0])
	var tip: float
	var nod: float
	if _down or _k > 0.0:                                    # the point stays on the far side while the blade rocks down, then all of it is drawn back
		tip = minf(_to + 0.012, _front() + long)
		nod = NOD * (1.0 - smoothstep(0.0, 1.0, clampf((tip - _front()) / long, 0.0, 1.0))) + 0.05 * absf(sin(_k * 9.0)) * (1.0 - _k)
	else:
		tip = _to + 0.012
		nod = NOD * 0.8
	var z := -(_way * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	return Transform3D(b, _at + _way * (tip + _saw) + Vector3.UP * _high - b * (e[1] as Vector3))


func _show(a: Vector3, b: Vector3, cutting: bool) -> void:
	_pizzas().mark(_prey, a, b, cutting)


func hover(dt: float) -> Variant:
	if not is_instance_valid(_on) or f.hand().held == null:
		return null
	if _busy:                                                # a short press goes on by itself
		return _run(dt, Vector2.ZERO)
	_rest = maxf(0.0, _rest - dt)
	if _k <= 0.0 or _turned_away():
		_k = 0.0
		_want = 0.0
		_line(f.turn)
	if _on is Dough:
		_pizzas().get_ready(_on)
	if _prey.is_empty():
		_show(Vector3.ZERO, Vector3.ZERO, false)
		return null
	_high = lerpf(_high, WAIT + 0.012, 1.0 - exp(-14.0 * dt))
	_saw *= exp(-10.0 * dt)
	_marks()
	return _pose()


func _marks() -> void:
	_show(_at + _way * (_from - 0.006), _at + _way * (_to + 0.006), false)
	if _k > 0.0:
		_pizzas().slit(_prey, _at + _way * (_from - 0.01 if _rolls else _to + 0.01), _at + _way * _front())


## you point somewhere else: what was half cut is left
func _turned_away() -> bool:
	var off := (_aim - _mid) * Vector3(1, 0, 1)
	return off.length() > _size * INNER and absf(wrapf(atan2(off.z, off.x) - atan2(_way.z, _way.x), -PI / 2.0, PI / 2.0)) > 0.4


func begin(_item: Item, at: Vector3) -> void:
	_aim = at
	if _busy:
		_want = minf(1.0, _want + CLICK)
		return
	_last = {}
	if _k <= 0.0:
		_line(0.0)
	_busy = not _prey.is_empty()
	_down = true
	_want = maxf(_want, _k + 0.04)
	for o in _prey:
		f.cook.kitchen.claim(o)


func work_at() -> Vector3:
	return _mid + Vector3.UP * 0.02


func near() -> float:
	return 0.24


func low() -> float:
	return 0.14


func frame(dt: float, drag: Vector2) -> Transform3D:
	if not _busy and _last and f.grip and helped() and drag.length() < 0.02:
		_next += dt
		if _next > BREATH:
			_one_more()
	return _run(dt, drag)


## You still press: the next cut, a third of a half turn further round, as long as it makes even slices of a whole pizza
func _one_more() -> void:
	var was := _last
	_last = {}
	var cuts := PackedFloat32Array()                         # every half that was cut wrote down the same line again
	for l: Vector2 in was.whole.lines:
		if absf(l.y) > 0.03:                                 # strips, or off the middle: what comes next is up to you
			return
		if Array(cuts).all(func(a: float) -> bool: return _between(a, l.x) > 0.05):
			cuts.append(l.x)
	if cuts.size() > 2:
		return
	for it in f.cook.kitchen.items:
		if it is PizzaSlice and it.whole == was.whole and _pizzas().to_cut(it) and _middle_of(it).distance_to(was.mid) < 0.03:
			_on = it
			_free = false
			_way = was.way.rotated(Vector3.UP, PI / 3.0)
			_aim = was.mid + _way * _size * 0.8
			_line(0.0)
			if _prey.size() < 2:
				return
			_busy = true
			_down = true
			_want = 0.04
			for o in _prey:
				f.cook.kitchen.claim(o)
			return


func _run(dt: float, drag: Vector2) -> Transform3D:
	if not _busy or _prey.any(func(o: Variant) -> bool: return not is_instance_valid(o)):
		_busy = false
		_high = lerpf(_high, WAIT + 0.012, 1.0 - exp(-10.0 * dt))
		return _pose() if _on or _last else f.hand().held.global_transform
	if _on is Dough:
		_pizzas().get_ready(_on)
	var much := drag.length()
	_want = minf(1.0, _want + much * PULL)
	var pull := f.cook.facing() * Vector3(drag.x, 0, drag.y)
	_saw = clampf(_saw * exp(-5.0 * dt) + pull.dot(_way) * 0.10, -0.018, 0.018)
	# first down through the crust, then along
	var floor_ := 0.0006
	_high = move_toward(_high, floor_, dt * 0.55)
	if _high > floor_ + 0.004:
		_marks()
		return _pose()
	var was := _k
	_k = minf(_want, _k + SPEED * dt * clampf((_want - _k) * 9.0, 0.12, 1.0))
	if _k > was + 0.0005:
		_sounds(was, dt)
	_marks()
	if _k >= 1.0:
		_done()
	elif not _down and _k >= _want - 0.002:
		_busy = false                                        # so far a short press goes
	return _pose()


func _sounds(was: float, _dt: float) -> void:
	var p := _at + _way * _front()
	if was <= 0.0 or was < 0.9 and _k >= 0.9:                # the crust breaks on both sides
		Sfx.play("crust", p, 0.55, randf_range(0.85, 1.0))
		Sfx.buzz(16)
	_heard += _k - was
	if _heard > 0.12:
		_heard = 0.0
		Sfx.play("knife_saw", p, 0.30, randf_range(1.1, 1.35))


func _done() -> void:
	_show(Vector3.ZERO, Vector3.ZERO, false)
	var two := _way.cross(Vector3.UP)
	var things := _prey.duplicate()
	f.over = null
	var n := _pizzas().cut(things, _at, _way)
	for it in f.cook.kitchen.items if n > 0 else []:
		if it is PizzaSlice and _middle_of(it).distance_to(_mid) < 0.03:
			_last = {whole = it.whole, mid = _mid, way = _way}
			_next = 0.0
			break
	if n > 0:
		Sfx.play("knife_soft", _at, 0.35)
		Sfx.buzz(22)
	_busy = false
	_k = 0.0
	_want = 0.0
	_saw = 0.0
	_prey.clear()
	_on = null
	_way = (_way + two * 0.0001).normalized()
	f.done["cut"] = true


func end(_moved: float, seconds: float) -> void:
	_down = false
	if _busy and seconds < 0.30 and _moved < 0.05:
		_want = minf(1.0, _k + CLICK)
	else:
		_want = _k if _want < 0.97 else 1.0
	if not _busy:
		_down = false


func busy() -> bool:
	return _busy
