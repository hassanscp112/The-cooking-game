class_name SideTray
extends RefCounted
## The tray waits in your left hand while the right one takes things off it and lays things on it, one by one. Hassan: "i want the tray to be held in
## the left hand and i can use my right hand to put the ingredients / i dont want to put everything at once / its like a chef add stuff then tasting then
## adding whats needed". A card with `left` is carried this way. FlatHands asks this for where it hangs, what you point at on it, and what goes next.

const SPOT := Vector3(-0.42, -0.46, -0.32)       # low at your left, seen from your eyes: beside what you work at, not before it. It stays there when you look up or down
const LEFT := 0.33                 # so far past its middle you turn your head to it before it comes along, radians, or you could never point at it
const STAYS := 0.35                # when you bend over a pot it doesn't come all the way, or it would come between you and the pot
const CHEST := Vector3(-0.12, -0.33, -0.25)
const BESIDE := 0.045              # so far beside a thing you still mean it
const PALM := Vector3(0.035, 0, 0.055)      # the hand under it: a little to the right of its middle and nearer to you, the arm comes out at its near edge

var f: FlatHands
var yaw := 0.0                     # which way it hangs, in the world
var _saw := 0.0                    # where you looked a frame ago
var _still := 0.0                  # so long you have been looking at one place that is not the tray, seconds
var _past := false                 # you turned further than to it
var _behind := {}                  # what you would point at if it weren't there


## `it` may be gone already, like flour that has just become a dough: a phone's build stops at a typed parameter then
static func is_one(it: Variant) -> bool:
	return is_instance_valid(it) and it is Item and it.card.has("left")


## the one in your hand, or null
func held() -> Item:
	for h in f.cook.hands:
		if is_one(h.held):
			return h.held
	return null


# ---------------------------------------------------------------- how it hangs there

## It waits when you turn your head to it: looking at it doesn't move it. As soon as you walk or look at something else for a moment it is at your left again
func turn(dt: float) -> void:
	var c := f.cook
	var it := held()
	if it == null:                                             # the hand that reaches for one asks how it is going to hang
		yaw = c.yaw
		_saw = c.yaw
		_behind = {}
		return
	var was := yaw
	var off := wrapf(c.yaw - yaw, -PI, PI)
	if off < 0.0:                                            # to the other side it comes along at once
		yaw = c.yaw
	var beside := it.global_position - c.head
	_past = off > absf(wrapf(atan2(-beside.x, -beside.z) - yaw, -PI, PI)) + LEFT or _past and off > 0.05
	hit()
	_makes_way = _in_way or _makes_way and _hides()
	_still = _still + dt if absf(wrapf(c.yaw - _saw, -PI, PI)) < dt * 0.3 and not _meant() else 0.0
	if _past or _makes_way or f.walk != Vector2.ZERO or _still > 0.4:       # you have turned past it, you go somewhere, or you look at something else
		yaw = lerp_angle(yaw, _to_pot if _makes_way else c.yaw, 1.0 - exp(-(12.0 if _makes_way else 7.0 if _past else 1.5 if _meant() else 8.0 if f.walk != Vector2.ZERO else 4.0) * dt))
	var by := Basis(Vector3.UP, wrapf(yaw - was, -PI, PI) - wrapf(c.yaw - _saw, -PI, PI))      # so much it stays behind your eyes
	_saw = c.yaw
	for n in 2:
		if c.hands[n].held == it:
			f._ways[n].turned_by(by)
			if f._rests[n].was != Vector3.INF:
				f._rests[n].was = by * f._rests[n].was


## You looked to the right and come back to the pot, and it hangs right before that: you mean the pot, and it makes way. Is it at the left of the pot, then
## it is in nobody's way, even where one sees its corner before the rim. Asked where the pointer meets it
func _hides() -> bool:
	if f.by_finger or not _behind or not is_instance_valid(_behind.collider):
		return false
	var v := _pot_at(_behind)
	if v == null or v == held() or v.inside == held() or not _cooks(v):
		return false
	var to := v.global_position - f.cook.head
	_to_pot = atan2(-to.x, -to.z)
	return wrapf(_to_pot - yaw, -PI, PI) > (0.03 if _makes_way else 0.12)


## a pot with something in it, not any pan that stands behind the tray when you turn to that
func _cooks(v: Item) -> bool:
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	return l != null and l.brews.has(v.id) and (l.brews[v.id] as Brew).amount() > 200.0


## you want something of it: you point at a thing on it, or at its wood with something in your right hand
func _meant() -> bool:
	return on() and (f.cook.hands[0].held != null or _on.collider != held() or f.working())


func pose() -> Transform3D:
	var b := Basis(Vector3.UP, yaw)
	return Transform3D(b, f.cook.head - f.cook._bend * STAYS + b * SPOT)


## What the right hand carries goes over it, not into its edge, when you look at the tray: so much higher. `t`: where the thing is, `use`: the hand on it
func lifts(o: Item, t: Transform3D, use: Transform3D) -> float:
	var it := held()
	if it == null or o == it:
		return 0.0
	var inv := it.global_transform.affine_inverse()
	var mid := t * o.shapes_middle()
	var hand := t * use * Hand.PALM
	var up := 0.0
	for a: Array in [[mid, minf(o.round_part(), 0.06), 0.03], [hand, 0.04, 0.05], [mid * 2.0 - hand, 0.02, 0.03]]:      # its middle, the hand, and its other end
		var p: Vector3 = inv * (a[0] as Vector3)
		var out := Vector2(maxf(0.0, absf(p.x) - 0.250), maxf(0.0, absf(p.z) - 0.190)).length() - float(a[1])
		var top := 0.044
		for on in it.cargo:                                    # and over what lies there
			var d := Vector2(on.seat.origin.x - p.x, on.seat.origin.z - p.z).length() - on.round_part() - float(a[1])
			top = maxf(top, (on.seat * on.shapes_middle()).y + on.wide() * 0.5) if d < 0.02 else top
		up = maxf(up, (top + float(a[2]) - p.y) * (1.0 - smoothstep(0.0, 0.09, out)))
	return up


## how it lies there: straight, whichever of its sides is the nearest to you
static func lies(use: Transform3D, facing: Basis) -> Basis:
	return facing * Basis(Vector3.UP, -_quarter(-use.basis.z))


## the hand under it, once it is off the table. `arm`: from there to the shoulder, seen from the tray
static func hold(arm: Vector3) -> Transform3D:
	var q := _quarter(-arm)                                    # its side that lies towards the arm
	var out := Basis(Vector3.UP, q)
	return Grips.borne(out * PALM, (out * Vector3(-0.18, 0, 1.0)).normalized())


## where it is taken hold of: in the middle of the side that is nearest to you. There is a handle or the rim
static func rim(arm: Vector3) -> Vector3:
	var out := Basis(Vector3.UP, _quarter(-arm)) * Vector3.BACK
	return out * (0.236 if absf(out.x) > 0.5 else 0.186) + Vector3.UP * 0.03


## On the way from its rim to under it, or back: round the edge, never through the wood. The tray is level all the time, and the hand is quick
static func round_edge(a: Transform3D, b: Transform3D, e: float) -> Transform3D:
	var under := b if b.basis.y.y < 0.0 else a                # the back of the hand is down
	var over := a if b.basis.y.y < 0.0 else b
	var turn := smoothstep(0.15, 0.85, e)
	var q := Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), turn))
	var from := a * Hand.PALM
	var to := b * Hand.PALM
	var p := from.lerp(to, e)
	if under.basis.y.y < 0.0 and over.basis.y.y > 0.0:
		var out := Basis(Vector3.UP, _quarter(-under.basis.z)) * Vector3.BACK
		var mid := out * ((0.250 if absf(out.x) > 0.5 else 0.190) + 0.12) + out.cross(Vector3.UP) * (from + to).dot(out.cross(Vector3.UP)) * 0.5
		var c := mid * 2.0 - (from + to) * 0.5
		p = from.lerp(c, e).lerp(c.lerp(to, e), e)
	return Transform3D(q, p - q * Hand.PALM)


## the nearest quarter of a turn to where this points
static func _quarter(v: Vector3) -> float:
	return roundf(atan2(-v.x, -v.z) / (PI / 2.0)) * PI / 2.0


# ---------------------------------------------------------------- what you point at on it

var _on := {}                      # what the pointer finds on it, or {}
var _on_for := -1
var _in_way := false               # it is there, but you mean the pot behind it
var _makes_way := false            # and goes on until it is at the left of that
var _to_pot := 0.0                 # where that is, radians


## do you point at it?
func on() -> bool:
	return not hit().is_empty()


## {collider = a thing on it or the tray itself, position, normal}, or {}
func hit() -> Dictionary:
	if _on_for == Engine.get_process_frames() and not f.by_finger:
		return _on
	_on_for = Engine.get_process_frames()
	_on = {}
	var it := held()
	_in_way = false
	if it == null:
		return _on
	var c := f.cook
	var a := c.camera.project_ray_origin(f.at)
	var n := c.camera.project_ray_normal(f.at)
	var inv := it.global_transform.affine_inverse()
	var p := inv * a
	var d := inv.basis * n
	var t: Vector3 = it.card.tray
	if d.y > -0.05:
		return _on
	var wood := p + d * ((t.y - p.y) / d.y)
	var inside := absf(wood.x) < t.x + 0.02 and absf(wood.z) < t.z + 0.02
	var least := f.fat if inside else 0.004
	var first := INF
	var win: Item = null
	for o in it.cargo:                                        # what lies right on the line you look along, the first of it. Else the nearest beside it
		var back := o.global_transform.affine_inverse()
		var from := back * a
		var way := back.basis * n
		var along := (o.shapes_middle() - from).dot(way)
		var r := o.wide()
		var near := INF
		var at := along
		for i in 13:
			var far := along + r * (i / 6.0 - 1.0)
			var gap := ShapeMath.distance(o.card.solid, from + way * far)
			if gap < near - 0.0005 and near > 0.004:
				near = gap
				at = far
		near = maxf(near, 0.004)
		if near < least - 0.0005 or near <= least and at < first:
			least = near
			first = at
			win = o
	if win:
		_on = {collider = win, position = win.global_position, normal = Vector3.UP}
	elif inside:
		_on = {collider = it, position = it.global_transform * wood, normal = Vector3.UP}
	if _on and _hides():
		_in_way = true
		_on = {}
	return _on


## What pressing means now that the tray is in your hand: on the tray itself, or over a pot with nothing in your right hand. False: the tray has no say in it
func see() -> bool:
	next = null
	var it := held()
	if it == null or f.state == FlatHands.HURL:
		return false
	var right := f.cook.hands[0].held
	_behind = f._hit
	_on_for = -1
	var h := hit()
	if h.is_empty():
		return right == null and _see_pot(it)
	var o: Item = h.collider
	var was := f._hit
	f._hit = h
	f._job = null
	if right == null:
		if o == it:                                            # the bare wood: what lies close beside that. Else you mean what is behind it: there the tray is set down
			o = _nearest(h.position)
			if o and h.position.distance_to(o.global_position) > BESIDE + o.round_part():
				o = null
		if o == null:
			f._hit = was
			return false
		_means("take", o, h.position)
		return true
	f._with = 0
	for j in f.jobs:                                          # the knife with what was cut, a handful. Salt, soup from a ladle, a taste: for what lies there
		var for_it := j.fits(right, h) if j.on_tray() else null
		if for_it == right and f.grip:                         # you have seen enough of what the spoon tastes of, and lay it down here
			j.forget()
		elif for_it:
			_means(j.title(), for_it, h.position)
			f._job = j
			return true
	if o != it and f._see_vessel(right, o, h.position):
		return true
	if _fits(right):
		_means("put", it, h.position)
		return true
	f._with = f.lead
	f._hit = was
	return false


func _nearest(p: Vector3) -> Item:
	var best: Item = null
	for o in held().cargo:
		if best == null or o.global_position.distance_to(p) < best.global_position.distance_to(p):
			best = o
	return best


func _means(what: String, with: Item, at: Vector3) -> void:
	f.job = what
	f.over = with
	f._spot = at


# ---------------------------------------------------------------- off it, one by one

var next: Item:                    # what goes into the pot when you press. Null when it is gone by now
	get:
		return next if is_instance_valid(next) else null
var pot: Item:                     # it goes on as long as you press
	get:
		return pot if is_instance_valid(pot) else null
var _kind := ""                    # what you took last: the next one is of that kind too
var _wheel := 0.0
var _many := 0


## Over a pot, with nothing in your right hand: a press brings the next piece from the tray, one. Hold it, and one after the other goes in
func _see_pot(it: Item) -> bool:
	var h := f._hit
	var v := _pot_at(h)
	if v == null or v == it or v.inside == it:
		return false
	if f._could_take(v) and Vector2(h.position.x - v.global_position.x, h.position.z - v.global_position.z).length() > v.round_part() * 0.8 or f._could_take(v) and v.card.grips.all(func(g: Dictionary) -> bool: return not g.has("bar")):
		return false                                            # a bowl, or a pan by its handle: that you take
	next = _next(it, v)
	if next == null:
		return false
	_means("add", v, v.global_position)
	return true


## the pot in reach that a hit means, or null
func _pot_at(h: Dictionary) -> Item:
	if h.is_empty() or not f._near(h.position):
		return null
	var v := h.collider as Item
	if v == null or not v.is_vessel():
		if v and not v is Food and f._could_take(v) and h.position.y > f.cook.kitchen.rim_of(v):      # the ladle that leans there
			return null
		v = f.cook.kitchen.vessel_at(h.position, held())
	return v if v and Heap.pot(v) else null


## the one that goes in next: of the kind you took last, and of those the one that lies on top and nearest. The wheel goes on to another kind
func _next(it: Item, v: Item) -> Item:
	var bowls := it.cargo.filter(func(o: Item) -> bool: return o.is_vessel())      # what lies in a bowl belongs there
	var all := it.cargo.filter(func(o: Item) -> bool: return _goes(o, v) and not bowls.any(func(b: Item) -> bool: return b != o and f.cook.kitchen._lies_in(b, o)))
	if all.is_empty():
		return null
	var kinds := []
	for o: Item in all:
		if not kind(o) in kinds:
			kinds.append(kind(o))
	_wheel += f.turn
	if absf(_wheel) > 0.10:
		_kind = kinds[posmod(kinds.find(_kind) + int(signf(_wheel)), kinds.size())]
		_wheel = 0.0
	if not _kind in kinds:
		_kind = kinds[0]
	var to := it.global_transform.affine_inverse() * v.global_position
	var least := INF
	var win: Item = null
	for o: Item in all:
		if kind(o) == _kind:
			var cost := Vector2(o.seat.origin.x - to.x, o.seat.origin.z - to.z).length() - o.seat.origin.y * 4.0
			if cost < least:
				least = cost
				win = o
	return win


static func kind(o: Item) -> String:
	return o.kind


static func _goes(o: Item, v: Item) -> bool:
	return o.card.has("goes_in") and minf(o.wide(), o.round_part()) < v.round_part() * 0.85


## from now on its kind is what goes in next
func took(o: Item) -> void:
	_kind = kind(o)


## a piece is in your right hand: over the pot with it. Where it falls in
func start(v: Item) -> void:
	pot = v
	_many = 0


func place_in() -> Transform3D:
	var o := f.cook.hands[0].held
	var room := maxf(0.0, pot.round_part() - minf(o.wide(), 0.12) - 0.05)
	var me := Vector3(f.cook.head.x - pot.global_position.x, 0, f.cook.head.z - pot.global_position.z).normalized()
	var p := pot.global_position + (me * 0.35).rotated(Vector3.UP, 1.1 * sin(_many * 2.4)) * room      # each one a little beside the last, on your side: no arm lies on the rim
	p.y = f.cook.kitchen.rim_of(pot) + 0.09
	_many += 1
	return Transform3D(f._turned(p, true, f.cook.hands[0]), p)


## the button is still down, you still look into that pot, and there is something left
func goes_on() -> bool:
	return pot != null and f.grip and f.job == "add" and f.over == pot and next != null


## The last one is in. The hand comes up out of the pot first and then home, over the poles of a tripod and not through them
func enough() -> void:
	_rises = 1.0 if pot and pot.card.has("hangs") else 0.35
	pot = null


## where the empty hand goes now: before your chest, the way it came, and then to its place
func up_and_out(home: Vector3, dt: float) -> Vector3:
	_rises = maxf(0.0, _rises - dt / 0.55)
	var c := f.cook
	return home.lerp(c.head + Basis(Vector3.UP, c.yaw) * CHEST, smoothstep(0.0, 0.7, _rises))


var _rises := 0.0


## the more of them, the quicker: seconds of one way, 1 at first
func haste() -> float:
	return lerpf(1.0, 0.6, clampf((_many - 1) / 4.0, 0.0, 1.0)) if pot else 1.0


# ---------------------------------------------------------------- and onto it

func _heap() -> Heap:
	return f.cook.kitchen.get_node("Cuts").heap if f.cook.kitchen.has_node("Cuts") else null


## You keep pressing on the piece you have just taken: the next one of its kind for a handful, the nearest to the hand. Or null
func more(right: Item) -> Food:
	var h := _heap()
	var it := held()
	if h == null or it == null or not right is Food or not h.bit(right) or h.is_full(right):
		return null
	var best: Food = null
	var least := INF
	for o in it.cargo:
		if o is Food and kind(o) == kind(right) and h.bit(o):
			var d := o.global_position.distance_to(right.global_position)
			if d < least:
				least = d
				best = o
	return best


## is there a place for this on a tray? Not for what is longer than the tray, and not for a full jug of a pot
static func _fits(o: Item) -> bool:
	return not (o.card.has("two") or o.card.has("tray") or o.card.has("hangs") or o is Dough or o is Animal or o is Haul) and o.wide() < 0.24 and o.round_part() < 0.16


## is the thing in your right hand going down on the tray?
func gets(o: Variant) -> bool:
	return f.job == "put" and SideTray.is_one(f.over) and o == f.cook.hands[0].held


## Where it lies then, seen from the tray: near to `p` (in the world), where there is room. On other things only if there is none
func seat_for(o: Item, p: Vector3) -> Transform3D:
	var it := held()
	return Heap.seat_on(it, o, it.global_basis.inverse() * f._turned(p, true, f.cook.hands[0]), p)
