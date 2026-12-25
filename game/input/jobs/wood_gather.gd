extends HandJob
## Wood onto your arms, never piece by piece: press on one and those around it come along, one after the other, for as long as you hold.
## A click takes what lies close together. The same at the stack.

const EVERY := 0.095             # seconds between two
const ROUND := 0.62              # what lies this near to where you point comes along, metres
const CLICK := 4                 # so many come from the stack with one click

var _on: Item
var _stack: Node3D                # a stack, or the wheelbarrow
var _aim := Vector3.ZERO
var _grip := Transform3D()
var _t := 0.0
var _wait := 0.0
var _got := 0
var _left := false               # let go: it finishes by itself
var _over := false
var _full := false               # nothing more fits on your arms. Then a press here must not drop it all


func _woods() -> Woods:
	return f.cook.kitchen.get_node_or_null("Woods")


func title() -> String:
	return "" if _full else "take"


func glass() -> String:
	return "look" if _full else "hand"


func fits(held: Item, hit: Dictionary) -> Item:
	_full = false
	if hit.is_empty() or held and not held is Armful:
		return null
	var o: Object = hit.collider
	if o is WoodPiece and o.holders.is_empty() and not (held and o.stands):
		_stack = null
		_full = held != null and (held as Armful).full(o.shape)
		return held if _full else o
	if held == null and (o is WoodStack or o is Barrow) and not o.parts.is_empty():
		_stack = o
		return o.knob
	if not o is Item:                                        # sticks on the forest floor
		var tw := _woods().twigs
		var i := tw.near(hit.position, 0.24, f.cook.place)
		if i >= 0:
			_stack = null
			_full = held != null and (held as Armful).full(tw.shape(i))
			if _full:
				return held
			tw.show_knob(i)
			return tw.knob
	return null


func begin(on: Item, at: Vector3) -> void:
	_on = on
	f.over = null                                            # it is gone as soon as it lies on your arms
	_aim = at
	_t = 0.0
	_wait = 0.0
	_got = 0
	_left = false
	_over = false
	if _full:
		Sfx.play("wood_knock", f.hand().held.global_position, 0.35)
	if f.hand().held == null:
		f._spot = at
		f._choose_grip(f.hand(), on)
		_grip = f.hand().grip


func work_at() -> Vector3:
	return Vector3(_aim.x, maxf(_aim.y, 0.12), _aim.z)


func near() -> float:
	return 0.62


## where the arms wait: before your body, over what you gather
func _pose() -> Transform3D:
	var c := f.cook
	var way := Vector3(_aim.x - c.place.x, 0, _aim.z - c.place.y)
	way = way.normalized() if way.length() > 0.1 else -c.facing().z
	var p := Vector3(c.head.x, maxf(_aim.y + 0.34, c.head.y - 0.62), c.head.z) + way * 0.50
	return Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), p)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if _full:                                                # only a heave: it is all you can carry
		_over = _t > 0.22
		return _pose().translated(Vector3.UP * 0.07 * sin(minf(_t / 0.22, 1.0) * PI))
	_aim += f.cook.facing() * Vector3(drag.x, 0, drag.y) * 0.9
	if h.held == null:
		if _got > 0 or not is_instance_valid(_on):
			_over = true
			return h.aim
		var there := _on.global_transform * _grip
		var close := h.aim.origin.distance_to(there.origin)
		h.mood = "reach"
		h.reach_to = _on
		h.near = smoothstep(0.15, 0.02, close)
		if close > 0.05 and _t < 0.24:
			return there
		_open()
		if h.held == null:
			_over = true
			return h.aim
	_wait -= dt
	if _wait <= 0.0 and not _over:
		_wait = EVERY
		_next()
	return _pose()


func _open() -> void:
	var h := f.hand()
	var k := f.cook.kitchen
	h.reach_to = null
	var g := k.get_node_or_null("Gather") as Gather
	if g:
		g.hands_free()
	var id := k.new_id()
	var at := _pose()
	at.origin = h.aim.origin.lerp(at.origin, 0.4)
	_woods().act("open", [id, at])
	var a := k.thing(id) as Armful
	for x in [h, f.other()]:
		k.grab(x, a, a.under(x.side))


func _next() -> void:
	var w := _woods()
	var a := f.hand().held as Armful
	if a == null:
		_over = true
		return
	if _stack:
		if _stack.parts.is_empty() or a.full(_stack.parts[-1]) or _left and _got >= CLICK:
			_over = true
			return
		w.act("unstack", [a.id, _stack.number])
		_got += 1
		return
	var best: WoodPiece = null
	var least := ROUND * (1.35 if _left and _got > 0 else 1.0)
	for p in w.pieces():
		if (Woods.loose(p) or p == _on) and p.holders.is_empty() and not a.full(p.shape):
			var d := Vector2(p.global_position.x - _aim.x, p.global_position.z - _aim.z).length()
			if p == _on:
				d = 0.0
			if d < least and absf(p.global_position.y - _aim.y) < 0.8:
				least = d
				best = p
	if best == null:
		var i := w.twigs.near(_aim, ROUND * (1.35 if _left and _got > 0 else 1.0), f.cook.place)
		if i >= 0 and not a.full(w.twigs.shape(i)):
			_got += 1
			w.act("twig", [a.id, i, w.twigs.day])
			return
		_over = _left or _got == 0
		return
	_got += 1
	w.act("gather", [a.id, best.id])


func end(_moved: float, _seconds: float) -> void:
	_left = true


func busy() -> bool:
	return not _over and _t < 2.4
