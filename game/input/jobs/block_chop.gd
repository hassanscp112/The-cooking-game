extends HandJob
## Making mince on the butcher's block: aim at slices or at a heap with the knife in your hand and keep pressing. The knife rocks up and down
## by itself, your left hand rides on its back, and your movement moves it about. What it meets falls to crumbs and lies in one heap.
##
## A big piece is cut into slices first, that is cut.gd's work. This comes before it in the alphabet, so that the block is asked first.

const BEAT := 0.165              # seconds from chop to chop
const MOUSE := 0.42              # metres for a movement as high as the picture
const FINGER := 0.60
const WALKS := 0.034             # and it walks across the meat and back by itself, so that nothing is missed
const RISES := 0.40              # radians the knife opens before it comes down
const ABOUT := 0.065             # so far beside a piece still means it
const BACK := -0.12              # further back on the block one puts the knife down
const HALF := 0.115              # half of the edge

var _at := Vector3.ZERO          # on the block, under the middle of the edge
var _want := Vector3.ZERO
var _v := Vector3.ZERO
var _way := Vector3.FORWARD      # from the heel to the tip
var _swing := 0.0                # the knife walks round its tip a little, chop by chop
var _phase := 0.0                # 0..1 one chop: up, down, and a moment on the wood
var _n := 0
var _down := false
var _warm := 0.0                 # 0..1 it begins to walk only after the first chops
var _stop := false
var _led := 0.0                  # seconds since you moved it yourself
var _on: Item
var _cut: HandJob


func _part() -> Manqal:
	return f.cook.kitchen.get_node_or_null("Manqal")


func title() -> String:
	return "chop"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or held.cargo or hit.is_empty() or _part() == null:
		return null
	if _cut == null:
		for j in f.jobs:
			if (j.get_script() as Script).resource_path.ends_with("/cut.gd"):
				_cut = j
	if _cut and _cut._busy():                                 # a slice on its way comes off first
		return null
	var b := _part().butcher
	var p: Vector3 = hit.position
	var on: Item = null
	if hit.collider is Mince:
		on = hit.collider
	elif hit.collider is Food:
		if b.choppable(hit.collider) and _small(hit.collider):
			on = hit.collider
	elif b.on_block(p) or hit.collider is Item and b.on_block(hit.collider.global_position):
		if b.mine(Vector2(p.x, p.z)).y < BACK:
			return null
		on = b.pile_at(p, 0.015)
		var near := ABOUT
		for it in f.cook.kitchen.items if on == null else []:
			if b.choppable(it) and _small(it) and it.beside(p) < near:
				near = it.beside(p)
				on = it
	if on and on.holders.is_empty() and on.inside == null:
		_want = p
		return on
	return null


## Once it is cut in two it is for chopping here. Who wants neat slices or cubes has the board on the cart
func _small(it: Food) -> bool:
	return f.cook.kitchen.get_node("Cuts").heap.slice(it) or it.cuts + int(it.root != it.id) > 0


func _ahead() -> Vector3:
	return (f.cook.facing() * Vector3(-0.34, 0, -1.0)).normalized()


## The tip stays down on the wood, the hand goes up and down. `open`: how far, radians
func _pose(open: float, high := 0.0) -> Transform3D:
	var e: Array = f.cook.kitchen.get_node("Cuts").edge_of(f.hand().held)
	var way := _way.rotated(Vector3.UP, sin(_n * 0.9) * 0.16 + _swing)
	var z := -(way * cos(open) + Vector3.DOWN * sin(open))
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z) * Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var tip := _spot() + way * HALF * 0.9 + Vector3.UP * high
	return Transform3D(b, tip - b * (e[1] as Vector3))


func _spot() -> Vector3:
	var over := _at + _way.cross(Vector3.UP) * sin((_n + _phase) * 0.62) * WALKS * _warm
	var q := _part().butcher.table.nearest(Vector2(over.x, over.z), 0.02)
	return Vector3(q.x, over.y, q.y)


## the nearest piece that is still whole
func _next() -> Vector3:
	var best := Vector3.INF
	var far := 0.20
	for it in f.cook.kitchen.items:
		if it is Food and _part().butcher.choppable(it) and _small(it):
			var d := Vector2(it.global_position.x - _at.x, it.global_position.z - _at.z).length() + (0.0 if it.volume() > Butcher.BIT else 0.08)      # crumbs last
			if d < far:
				far = d
				best = Vector3(it.global_position.x, _at.y, it.global_position.z)
	if best == Vector3.INF:                                   # only the heap is left
		var p := _part().butcher.pile_at(_at, 0.06)
		if p:
			best = p.global_position + Vector3(sin(_n * 0.05), 0, cos(_n * 0.05)) * p.wide() * 0.45
	return best


func hover(_dt: float) -> Variant:
	_way = _ahead()
	_place(_want)
	_at = _want
	_v = Vector3.ZERO
	_warm = 0.0
	return _pose(0.30, 0.050)


func _place(p: Vector3) -> void:
	var t := _part().butcher.table
	var q := t.nearest(Vector2(p.x, p.z), 0.03)
	_want = Vector3(q.x, t.top + 0.0012, q.y)


func begin(on: Item, _at_: Vector3) -> void:
	_on = on
	_phase = 0.35
	_down = false
	_stop = false
	_n = 0
	_swing = 0.0
	_at = _want
	_v = Vector3.ZERO


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 0.34


func low() -> float:
	return 0.14


func frame(dt: float, drag: Vector2) -> Transform3D:
	_swing += f.turn * 1.6
	_place(_want + f.cook.facing() * Vector3(drag.x, 0, drag.y) * (FINGER if f.by_finger else MOUSE))
	_led = maxf(0.0, _led - dt) if drag.length() < 0.004 else 0.35
	if _led <= 0.0 and _warm >= 1.0:                          # nobody leads it: it goes to the next piece by itself
		var next := _next()
		if next != Vector3.INF:
			_place(_want + (next - _want).limit_length(0.24 * dt))
	_want = _at + (_want - _at).limit_length(0.09)
	var a := Glide.ease_to(_at.x, _v.x, _want.x, 0.12, dt)
	var c := Glide.ease_to(_at.z, _v.z, _want.z, 0.12, dt)
	_at = Vector3(a.x, _want.y, c.x)
	_v = Vector3(a.y, 0, c.y)
	_phase += dt / BEAT
	_warm = minf(1.0, _warm + dt * 2.5)
	if _phase >= 1.0:
		if not _down:                                         # a slow phone went past it
			_strike()
		_phase = fmod(_phase, 1.0)
		_n += 1
		_down = false
	f.cook.kitchen.get_node("Cuts").mean_it([] as Array[Food])        # here the beat cuts, not the touch of the blade
	# up quickly, a moment there, and down with all its weight
	var open := smoothstep(0.0, 0.38, _phase) * (1.0 - smoothstep(0.50, 0.80, _phase))
	if _phase > 0.78 and not _down:
		_down = true
		_strike()
	return _pose(open * RISES + 0.004)


func _edge() -> Array:
	var e: Array = f.cook.kitchen.get_node("Cuts").edge_of(f.hand().held)
	var t := _pose(0.004)
	return [t * (e[0] as Vector3), t * (e[1] as Vector3)]


## what lies under the edge, up to this many cubic metres, or bigger than that
func _under(big: bool) -> Array[Food]:
	var out: Array[Food] = []
	var e := _edge()
	for i in 14:                                               # also a thin slice that lies on top of the heap
		var y := 0.003 + 0.0055 * i
		for it: Food in f.cook.kitchen.get_node("Cuts")._under(e[0] + Vector3.UP * y, e[1] + Vector3.UP * y):
			if not it in out and _part().butcher.choppable(it) and (it.volume() > Butcher.BITE) == big:
				out.append(it)
	return out


func _strike() -> void:
	var b := _part().butcher
	var eats := PackedInt32Array()
	var on := _edge()
	var side: Vector3 = Vector3.UP.cross(on[1] - on[0]).normalized()
	for it in _under(true).slice(0, 3):                       # too big to fall to crumbs: this one cuts it in two
		f.cook.kitchen.claim(it)
		var o: Food = f.cook.kitchen.get_node("Cuts").part(it, side, (on[0] + on[1]) * 0.5)
		if o:
			Sfx.play("cut", _spot(), 0.3)
	for it in _under(false):
		eats.append(it.id)
	var at := _spot()
	var p := b.pile_at(at, Butcher.REACH)
	if p or eats:                                             # and the bits that lie about in the heap
		var c := p.global_position if p else at
		var r := p.wide() + 0.012 if p else 0.05
		for it in f.cook.kitchen.items:
			if it is Food and not it.id in eats and it.volume() < Butcher.BIT and b.choppable(it) and Vector2(it.global_position.x - c.x, it.global_position.z - c.z).length() < r and eats.size() < 30:
				eats.append(it.id)
			if p and it is Mince and it != p and it.holders.is_empty() and it.inside == null and Vector2(it.global_position.x - c.x, it.global_position.z - c.z).length() < p.wide() + it.wide() * 0.8:
				eats.append(it.id)
		var e := _edge()
		var w: Vector3 = (e[1] - e[0]).normalized()
		b.chop(at, Vector2(w.x, w.z), eats)
		_shove(eats, c)
	Sfx.buzz(9 if p or eats else 5)
	if not p and eats.is_empty():
		Sfx.play("chop", _at, 0.18)


## the flat of the blade brings what lies about back to the heap, so nothing is pushed off the block
func _shove(but: PackedInt32Array, to: Vector3) -> void:
	for it in f.cook.kitchen.items:
		if it is Food and not it.id in but and _part().butcher.choppable(it):
			var d := Vector3(to.x - it.global_position.x, 0, to.z - it.global_position.z)
			if d.length() > 0.045 and d.length() < 0.24:
				f.cook.kitchen.claim(it)
				it.sleeping = false
				it.linear_velocity = d.normalized() * minf(0.42, d.length() * 4.0) + Vector3.UP * 0.10


## the other hand lies on the back of the knife, near its tip
func left(_dt: float) -> Variant:
	var o := f.other()
	o.mood = "press"
	o.push = 0.25
	o.reach_to = null
	var t := f.hand().held.global_transform if f.hand().held else _pose(0.0)
	var box := f.hand().held.skin.mesh.get_aabb() if f.hand().held else AABB()
	var on := t * Vector3(0, box.end.y - 0.012, box.position.z + 0.075)
	var arm := f._arm(on, -1.0)
	var z := Vector3(arm.x, 0, arm.z).normalized()
	z = (z + f.cook.facing() * Vector3(-0.8, 0.30, 0.0)).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	return [Transform3D(Basis(y.cross(z), y, z), on + y * 0.017 + z * 0.052), 0.0]


func end(_moved: float, _seconds: float) -> void:
	_stop = true


## a chop that has begun comes down
func busy() -> bool:
	return not (_down and _phase > 0.9) and _phase > 0.30


func motion() -> String:
	return "still"
