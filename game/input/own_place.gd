class_name OwnPlace
extends RefCounted
## The empty place a thing leaves behind. Point at it again, and a click puts the thing exactly back there, whatever stands round it. Hassan, 2027-01-01:
## "if you accidentally take the bowl of rice and ingredients of the dolma, you hardly put it back because there's something in the way".
## Two places count: where your hand took it from the last time, and where it belongs (Item.home). Over what stands on the line of your look they win
## when you point nearer to the middle of the empty place than to the middle of that. Work with the thing wins over the first, never over the second.

const SLACK := 0.03              # metres round the thing itself that still count
const LEAST := 0.065             # a spoon's place is at least so wide to each side of its middle
const STICKS := 0.03             # and so much more once it is meant: the head moves while one presses
const FAR_ROUND := 1.4           # radians
const TIE := 0.012               # when in doubt, its own place
const WIDE := 0.6                # of its half width: who looks past that means the free table beside it

var f: FlatHands
var to: Variant = null           # Transform3D: meant right now
var asleep := false              # a finger has sent you here for something else: see touch.gd
var back := Vector3.INF          # the same for a full pot over the ground, for the job that pours it out: a short click puts it there (throw_out.gd)
var _of := 0
var _from := {}                  # id of a thing -> {at, round: {what touched it there: its place}}
var _boxes := {}                 # id -> AABB, as it lies in its own directions


## it is about to be taken from here
func leaves(it: Item) -> void:
	if it.shelved or it.inside or it.afloat or it.carrier or it.pace().length() > 0.3:
		_from.erase(it.id)
		return
	if _from.size() > 60:
		_from.clear()
	var at := it.global_transform
	_from[it.id] = {at = at, round = _touching(it, at), low = _low(it, at)}


func _touching(it: Item, at: Transform3D) -> Dictionary:
	var out := {}
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.exclude = [it.get_rid()] + it.cargo.map(func(o: Item) -> RID: return o.get_rid())
	for s: Array in FlatHands._outline(it):
		q.shape = s[0]
		q.transform = Transform3D(at.basis, at.origin + Vector3.UP * 0.006) * (s[1] as Transform3D)
		for hit in f._space().intersect_shape(q, 12):
			out[hit.collider] = (hit.collider as Node3D).global_position
	return out


## Called when all the rest has been looked at. Changes f.job, f.over and f._spot if its own place is meant
func look() -> void:
	var it := f.hand().held
	var was: Variant = to if it and _of == it.id else null
	to = null
	if it == null or not f.state in [FlatHands.CARRY, FlatHands.OUT] or f.by_finger and not f.grip and f.state != FlatHands.OUT or f._touched or f.laying.is_turned():
		return
	if asleep or f.state == FlatHands.OUT and f._fresh:                # it was taken with this very press and is dragged away from there: it goes to where one lets go
		return
	if it is Haul or it is FireLoad or it is RoofPart or it is Animal or it.card.has("hangs") or it.on_the_road:
		return
	if f.over and f.over != it and (f.over == f.other().held or f.over.inside == it) or f.tray.pot:      # also what lies on the tray you carry
		return
	_of = it.id
	back = Vector3.INF
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	var best := INF
	for own in _places(it):
		var at: Transform3D = own.at
		if not f._near(at.origin):
			continue
		var d := _points_at(it, at, a, n, STICKS if was is Transform3D and was.origin.distance_to(at.origin) < 0.01 else 0.0)
		if d >= best or not _wins(it, own, d, a, n):
			continue
		if _free(it, own):
			best = d
			to = at
	if to == null:
		return
	if f.job == "empty":                                     # a full pot over the ground: a click puts it back, holding still pours it out
		back = (to as Transform3D).origin
		return
	f._job = null
	f._with = f.lead
	f.over = null
	f.job = "put"
	f._spot = (to as Transform3D).origin


## A jug that came from where its handle looked the other way: the hand would have to go all the way round with it. So it is put back as it is held,
## if there is room for that
func as_held(it: Item) -> Transform3D:
	var at: Transform3D = to
	if not it.is_vessel() or it.card.has("two") or at.basis.y.y < 0.95:
		return at
	var z := it.global_basis.z
	var was := at.basis.z
	var by := wrapf(atan2(z.x, z.z) - atan2(was.x, was.z), -PI, PI)
	if absf(by) < FAR_ROUND or Vector2(z.x, z.z).length() < 0.5:
		return at
	var turned := Transform3D(Basis(Vector3.UP, by) * at.basis, at.origin)
	return turned if _touching(it, turned).keys().all(func(o: Node3D) -> bool: return not o is Item) else at


func _places(it: Item) -> Array:
	var out := []
	if it.id in _from:
		var at: Transform3D = _from[it.id].at
		at.origin.y += maxf(0.0, _from[it.id].low - _low(it, at))      # what rose or swelled since doesn't begin inside the board under it
		out.append({at = at, round = _from[it.id].round, home = false})
	if it.one_of_many() or it.id >= 7000 and it.id < 35000 or it.id >= 36200 and it.id < 37000 or it is Food:      # made while you play: see Homeward.place()
		return out
	var home := ToolRest.home_of(it) if ToolRest.belongs(it) else it.home
	if out and out[0].at.origin.distance_to(home.origin) < 0.03:
		out[0].home = true
	else:
		out.append({at = home, round = {}, home = true})
	return out


## how far the look passes its middle, or INF when it passes outside
func _points_at(it: Item, at: Transform3D, a: Vector3, n: Vector3, more: float) -> float:
	var box := _box(it).grow(SLACK + more)
	var c := box.get_center()
	var half := box.size * 0.5
	var up := (at.basis.inverse() * Vector3.UP).abs()
	for i in 3:                                              # not upwards: behind it the table is free
		if up[i] < 0.7:
			half[i] = maxf(half[i], LEAST + more)
	box = AABB(c - half, half * 2.0)
	var inv := at.affine_inverse()
	if box.intersects_ray(inv * a, inv.basis * n) == null:
		return INF
	var by := _by(at * _box(it).get_center(), at.origin.y, a, n)
	var stick := _stick(it)
	if stick:                                                # a ladle leans: the box round it is mostly air
		var one := at * (stick[0] as Vector3)
		var two := at * (stick[1] as Vector3)
		var foot := at.origin.y
		var past := minf(_past(one, two, a, n), _past(Vector3(one.x, foot, one.z), Vector3(two.x, foot, two.z), a, n))      # one looks at the table under it, too
		return by if past < maxf(float(stick[2]) + SLACK, LEAST) + more else INF
	var wide := 0.0
	for i in 3:
		if up[i] < 0.7:
			wide = maxf(wide, _box(it).size[i] * 0.5)
	return by if by < maxf(wide * WIDE, LEAST) + more else INF


## [end, other end, how thick] of what is little more than a long stick, like a ladle, or []
static func _stick(it: Item) -> Array:
	for s: Dictionary in it.card.get("solid", []):
		if s.has("bar") and (s.bar as Vector3).distance_to(s.to) > 0.3 and not it.card.solid[0].has("tray"):
			return [(s.bar as Vector3).lerp(s.to, -0.1), s.to, s.r]
	return []


## from the look to the line between these two
static func _past(from: Vector3, end: Vector3, a: Vector3, n: Vector3) -> float:
	var l := Geometry3D.get_closest_points_between_segments(a, a + n * 3.0, from, end)
	return l[0].distance_to(l[1])


## from the look to the upright line through this middle, sideways
static func _by(mid: Vector3, foot: float, a: Vector3, n: Vector3) -> float:
	var high := mid.y * 2.0 - foot
	var l := Geometry3D.get_closest_points_between_segments(a, a + n * 3.0, Vector3(mid.x, minf(foot, high), mid.z), Vector3(mid.x, maxf(foot, high) + 0.001, mid.z))
	return l[0].distance_to(l[1])


## its lowest point there
func _low(it: Item, at: Transform3D) -> float:
	return (at * _box(it)).position.y


func _box(it: Item) -> AABB:
	if it.id not in _boxes or it is Food:                    # food changes its shape
		if _boxes.size() > 60:
			_boxes.clear()
		_boxes[it.id] = it.skin.mesh.get_aabb() if it.skin and it.skin.mesh and not it.skin.top_level else AABB(Vector3(-0.08, 0, -0.08), Vector3(0.16, 0.04, 0.16))      # a cloth is drawn in the world's directions
	return _boxes[it.id]


## against what the click would do otherwise
func _wins(it: Item, own: Dictionary, d: float, a: Vector3, n: Vector3) -> bool:
	if d == INF:
		return false
	if it.kind == "pot" and f.job == "put":                  # right beside its coals there is a second place: half over them, where a soup only simmers
		var beside := f.cook.kitchen.seat_for(it, f._spot) - (own.at as Transform3D).origin
		if absf(Vector2(beside.x, beside.z).length() - Embers.ASIDE) < 0.03:
			return false
	if f.job in ["", "put", "throw", "offer", "empty"]:
		return true
	var on := f.over
	if f.by_finger and not own.home and f.job in ["drop", "pour", "cover"]:      # no word under the dot says before a tap what it will do: on a pot it means the pot
		return false
	if on == it:                                             # a sack that would be emptied there. Dough is pulled and rolled over its own place as anywhere, a saw waits at the very trunk it cuts
		return not (it is Food or it is Dough or it is NoodleBundle or it is WoodTool)
	if on and own.home and on.is_vessel() and it.kind == "ladle" and Vector2(own.at.origin.x - on.global_position.x, own.at.origin.z - on.global_position.z).length() < on.round_part() + 0.04:
		return false                                         # a ladle that belongs into this very pot: held in there it stirs, and a click leaves it there anyway
	if on == null or f._job and not own.home:                # you have just laid the rolling pin down on the dough: taken up again it is for rolling
		return own.home and not it is Food
	if f.job == "take" and on.kind == it.kind and on in own.round:      # the next bowl of the pile
		return false
	if f.job == "pour" and it.kind.ends_with("_sack") and on.kind.ends_with("_sack"):      # nobody means to mix two sacks that stand side by side
		return true
	var p := on.global_transform * _box(on).get_center()
	var by := _by(p, on.global_position.y, a, n)
	var stick := _stick(on)
	if stick:                                                # one takes a ladle by its end, far from its middle
		by = minf(by, _past(on.global_transform * (stick[0] as Vector3), on.global_transform * (stick[1] as Vector3), a, n))
	return d < by + (-TIE if f.by_finger else TIE)           # a finger taps what it sees through the empty place


## Nothing has come to stand there since. What touched it there before may do so again
func _free(it: Item, own: Dictionary) -> bool:
	var t := f.cook.kitchen.table_at(Vector2(own.at.origin.x, own.at.origin.z))
	var now := _touching(it, own.at)
	for o: Node3D in now:
		if o == f.other().held or o is Item and o.holders:
			continue
		if o in own.round and o.global_position.distance_to(own.round[o]) < 0.015 and absf(o.global_position.y - own.round[o].y) < 0.004:
			continue
		if own.home and (not o is Item and not _deep(it, own.at, o) or o is Item and o.global_position.distance_to(o.home.origin) < 0.04):
			continue
		if not o is Item and own.at.origin.y > t.top - 0.02:
			continue
		return false
	return _carried(it, own.at)


## inside something that never used to be there, like a table somebody has carried over its place. A knife stands deep in its block, that is right
func _deep(it: Item, at: Transform3D, o: Node3D) -> bool:
	return not ToolRest.belongs(it) and o in _touching(it, at.translated(Vector3.UP * 0.03))


## the table it stood on may be gone by now
func _carried(it: Item, at: Transform3D) -> bool:
	var c := at * _box(it).get_center()
	var out := f._own()
	var hit := f._space().intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 0.45, 1 | Item.LAYER, out))
	if hit:
		return true
	hit = f._space().intersect_ray(PhysicsRayQueryParameters3D.create(at.origin + Vector3.UP * 0.05, at.origin + Vector3.DOWN * 0.45, 1 | Item.LAYER, out))
	return not hit.is_empty()
