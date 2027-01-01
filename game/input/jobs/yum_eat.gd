extends HandJob
## Eating. With food or a drink in your hand, look up from the table and keep pressing: it comes to your mouth, bite after bite, sip after sip,
## until you let go. A plate stays in the one hand and the fingers of the other go to and fro. Looking round goes on meanwhile.
##
## With a friend beside you: aim at their hood, and they get the bite. You both hold something to drink: the two cups meet.
## With an empty hand on a plate that a friend holds you eat from the same plate; a short click takes the plate, as always.
## A short click with food does what it always does: it is tossed, or put down.
##
## The file is called yum_... so that it is asked last: every other work with the same thing goes first.

const CLICK := 0.20              # seconds: shorter is a click
const BESIDE := 1.45             # metres from head to head to share something
const HOOD := 0.24               # so near to a friend's head you have to point
const TURN := 1.5                # radians for a movement as long as the picture is high
const EACH := {bite = 0.92, chunk = 0.92, pop = 0.75, sip = 1.25, scoop = 1.20, cheers = 1.25}      # seconds
const AT := {bite = 0.36, chunk = 0.36, pop = 0.36, sip = 0.50, scoop = 0.80, cheers = 0.95}        # and when in it something happens
const GRAB := 0.36               # the fingers are in the plate
const SIP := 0.14                 # of a full bowl
const SLICE := 0.026             # metres that a bite takes off a carrot

var _how := ""                   # what it would be, see Yum.way(), or "cheers"
var _eater := 0                  # whose mouth
var _of := -1                    # the food, by its number
var _share := false              # it is in a friend's hand
var _t := 0.0
var _c := 0.0                    # seconds in this bite
var _did := false                # this one has happened
var _picked := false
var _n := 0                      # so many so far
var _over := false
var _yaw := 0.0
var _pitch := 0.0
var _word := ""                  # what it tastes like
var _colour := Color(0.42, 0.28, 0.16)
var _hot := false
var _end := Vector3.ZERO         # a chunk: the way to the end that is bitten, in its own space
var _taken: Item                 # a click on a friend's plate
var _k := 1.0
var _asked := {}                 # number -> [when, how]: while somebody only aims


func title() -> String:
	return "cheers" if _how == "cheers" else "eat"


func glass() -> String:
	return "look"


func lights() -> bool:
	return _share


func _yum() -> Yum:
	return f.cook.kitchen.get_node_or_null("Yum") as Yum


func _way(it: Item) -> String:
	var now := Time.get_ticks_msec()
	if not _asked.has(it.id) or now - _asked[it.id][0] > 250:
		if _asked.size() > 20:
			_asked.clear()
		_asked[it.id] = [now, _yum().way(it)]
	return _asked[it.id][1]


func fits(held: Item, hit: Dictionary) -> Item:
	if _yum() == null:
		return null
	if held == null:
		return _shared(hit)
	var how := _way(held)
	if how == "" or f.cook.hands[0].held == f.cook.hands[1].held or how == "scoop" and f.cook.hands[0].held and f.cook.hands[1].held:
		return null
	if f.second() and not f._pair().is_empty():                 # pickles in the one hand, bread in the other: first they go on it
		return null
	var friend := f._friend(FlatHands.ARM + 0.3)
	var eater := f.cook.peer
	if friend and friend.head.distance_to(f.cook.head) < BESIDE + 0.15:
		if how == "sip" and _drink_of(friend):
			how = "cheers"
		elif _points_at(friend):
			eater = friend.peer
		else:
			return null
	elif friend or not _away(hit) or f._friend(FlatHands.TOSS):
		return null
	elif f.cook.kitchen.has_node("Evening") and f.cook.kitchen.get_node("Evening").goes_to(held) != Vector3.INF:      # it is for whoever wrote that slip
		return null
	elif f.cook.on_log.is_empty():                              # who sits down with it wants to eat, also with the pot before them
		f._see_far(held)
		if f.job == "throw" and f.sure:                          # right into a pot over there
			return null
	_how = how
	_eater = eater
	_share = false
	return held


## a friend's plate, with an empty hand
func _shared(hit: Dictionary) -> Item:
	if hit.is_empty() or not hit.collider is Item or f.other().held and f.hand().held:
		return null
	var it: Item = hit.collider
	if it.inside and it.inside.holders:
		it = it.inside
	elif it.carrier and it.carrier.holders:
		it = it.carrier
	if it.holders.is_empty() or it.holders[0].cook == f.cook or it.is_vessel() == false and it.cargo.is_empty() and not Ware.can(it) or _way(it) != "scoop":
		return null
	_how = "scoop"
	_eater = f.cook.peer
	_share = true
	return it


func _drink_of(friend: Cook) -> Item:
	for h in friend.hands:
		if h.held and _way(h.held) == "sip":
			return h.held
	return null


func _points_at(friend: Cook) -> bool:
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	return Geometry3D.get_closest_point_to_segment(friend.head, a, a + n * 3.0).distance_to(friend.head) < HOOD


## nothing to put it on, and nothing to take, where you look
func _away(hit: Dictionary) -> bool:
	if hit.is_empty() or f.cook.on_log:                         # nor for whoever sits: what is before them is the fire
		return true
	if hit.collider is Item or hit.collider is Pantry.Crate:
		return not f._near(hit.position)
	var p: Vector3 = hit.position
	return not f._near(p) or f.cook.kitchen.table_gap(Vector2(p.x, p.z)) > 0.35


func begin(on: Item, _at: Vector3) -> void:
	_of = on.id
	_t = 0.0
	_c = 0.0
	_n = 0
	_did = false
	_picked = false
	_over = false
	_taken = null
	_yaw = f.cook.yaw
	_pitch = f.cook.pitch
	_k = 1.0
	_end = Vector3.ZERO
	_word = ""
	if _how == "cheers":
		var o := _mate()
		if o:
			var cup := _drink_of(o)
			var at := _yum().between(f.cook, o, on, cup)
			_yum().act("toast", [on.id, at[0], cup.id, at[1]])
		return
	var d := Dish.of(f.cook.kitchen, on)
	if d:
		_word = "disgusted" if d.bad == "raw" else Tasting.face_for(d)
		if _how == "sip" and on.kind == "glass":
			_word = preload("res://input/jobs/tea_drink.gd").face_for(d)
		_hot = d.get("heat", 0.0) > 62.0
		if _hot and _word in ["pleased", "delighted"]:
			_word = "hot"
		_colour = d.get("colour", _colour)
	if _word in ["", "bland"] and _company():                    # plain bread, but not alone
		_word = "pleased"
	if _how == "bite":
		var s := Ware.shape(on)
		var b := _lie(s.to - s.from, s.up, _out(), _sky())
		var side := f.hand().side
		var k := f.cook.kitchen
		if on.card.has("palm"):                                    # the fingers go across before the mouth, so that the elbow hangs down
			if not _feeds():
				k.shift(f.hand(), on.use_grip(side, f.hand().use, b.inverse() * (f.cook.gaze() * Vector3(side, -0.45, -0.25))), 0.25)
		elif s.from.distance_to(s.to) > 0.13:                      # by the end that is not eaten first
			k.shift(f.hand(), on.grip_for(side, (s.to as Vector3).lerp(s.from, 0.22), b.inverse() * f._arm(_mouth(), side)), 0.25)


## somebody gives it to them, or sits beside them on the log
func _company() -> bool:
	if _feeds():
		return true
	var k := f.cook.kitchen
	return f.cook.on_log and k.cooks.values().any(func(o: Cook) -> bool: return o != f.cook and o.on_log and o.head.distance_to(f.cook.head) < BESIDE)


func _food() -> Item:
	return f.cook.kitchen.thing(_of)


func _who() -> Cook:
	return f.cook.kitchen.cooks.get(_eater)


func _feeds() -> bool:
	return _eater != f.cook.peer


## before the lips: your own under the eyes, a friend's at the edge of the hood
func _mouth() -> Vector3:
	var c := _who()
	if c == f.cook or c == null:
		return Transform3D(f.cook.gaze(), f.cook.head) * Vector3(0.0, -0.105, -0.115)
	return Transform3D(c.gaze(), c.head) * Vector3(0.0, -0.085, -0.185)


## which way the rest of the food points, away from the mouth
func _out() -> Vector3:
	var side := f.hand().side
	if not _feeds():
		return f.cook.gaze() * Vector3(0.38 * side, -0.42, -0.85).normalized()
	var c := _who()
	var to := (f.cook.head + Vector3.DOWN * 0.30 - _mouth()).normalized()
	return (to + (-c.gaze().z if c else Vector3.ZERO) * 0.5).normalized()


## its upper side is turned to your own eyes, wherever you look
func _sky() -> Vector3:
	return Vector3.UP if _feeds() else f.cook.gaze() * Vector3(0, 0.80, 0.60)


## turned so that `along` in the thing goes out from the mouth and `up` looks up
static func _lie(along: Vector3, up: Vector3, out: Vector3, sky := Vector3.UP) -> Basis:
	var a := along.normalized()
	var u := (up - a * up.dot(a)).normalized()
	var w := (sky - out * out.dot(sky)).normalized()
	return Basis(out, w, out.cross(w)) * Basis(a, u, a.cross(u)).transposed()


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_c += dt
	_yaw -= drag.x * TURN
	_pitch = clampf(_pitch - drag.y * TURN, -1.2, 1.0)
	var h := f.hand()
	var stays := f.cook.global_frame() * f._r.x
	var it := _food()
	if it == null or _who() == null or not _share and h.held != it or _share and (it.holders.is_empty() or not f._near(it.global_position)) \
			or _feeds() and _who().head.distance_to(f.cook.head) > BESIDE + 0.5:
		_stop()
	if _over:
		return stays if h.held else h.aim
	if _c >= EACH[_how]:
		_c = 0.0
		_did = false
		_picked = false
		if _how == "cheers" or f._ending or _yum().way(it) != _how:
			_stop()
			return stays if h.held else h.aim
	if not _did and _c >= AT[_how]:
		_did = true
		_now(it)
		f.done[title()] = true
		if h.held == null and not _share:
			_stop()
			return h.aim
	match _how:
		"sip":
			return _sipping(it)
		"scoop":
			if _share:
				return _fingers(it, h)
			var p := f.cook.head + f.cook.facing() * Vector3(0.09 * h.side, -0.33, -0.40)
			return Transform3D(f._turned(p, true, h), p)
		"cheers":
			return _cheering(it)
		"chunk":
			return _biting(it, _chunk_end(it as Food), _end, Vector3.UP if absf(_end.y) < 0.8 else Vector3.RIGHT)
		"pop":
			return _biting(it, it.shapes_middle(), Vector3.BACK, Vector3.UP)
	var s := Ware.shape(it)
	return _biting(it, (s.from as Vector3).lerp(s.to, Ware.eaten(it)), s.to - s.from, s.up)


## to the mouth, a bite, and away again so that one sees what is left
func _biting(it: Item, end: Vector3, along: Vector3, up: Vector3) -> Transform3D:
	var out := _out()
	var b := _lie(along, up, out, _sky())
	var away := 1.0 - smoothstep(0.04, AT[_how] - 0.04, _c) + smoothstep(AT[_how] + 0.06, AT[_how] + 0.34, _c)
	var show := Vector3.ZERO if _feeds() else f.cook.gaze() * Vector3(0.02 * f.hand().side, 0.02, -0.20)
	if it.card.has("palm") and it.wide() > 0.12:                  # a big soft bread hangs down over the hand
		show += f.cook.gaze() * Vector3(0, 0.08, -0.04) if not _feeds() else Vector3.ZERO
	return Transform3D(b, _mouth() + (show if not _feeds() else out * 0.14) * away - b * end)


## the end of a carrot that is bitten: it stays the same one, however short it gets
func _chunk_end(it: Food) -> Vector3:
	if _end == Vector3.ZERO:
		var box := it.box()
		var half: Vector3 = box[0]
		var a: Vector3 = (box[1] as Basis)[half.max_axis_index()].normalized()
		if (it.global_basis * a).dot(f.cook.head - it.global_position) > 0.0:
			a = -a                                              # from the end at the mouth into the food
		_end = a
	return it.shapes_middle() + _end * _span(it).x


## from where to where it goes along _end, seen from its middle
func _span(it: Food) -> Vector2:
	var m := it.shapes_middle()
	var low := INF
	var high := -INF
	for p in it._pts:
		var d := (p - m).dot(_end)
		low = minf(low, d)
		high = maxf(high, d)
	return Vector2(low, high) if low < high else Vector2(-0.02, 0.02)


func _now(it: Item) -> void:
	var y := _yum()
	var k := f.cook.kitchen
	var word := _word if _n == 0 else ""
	_n += 1
	Sfx.buzz(10)
	match _how:
		"bite":
			var w := Ware.of(it)
			var part := float(w.first if _n == 1 and Ware.eaten(it) == 0.0 else w.sips[0])
			var share := Ware.eaten(it) + part
			if share > 0.94:
				share = 1.0
			y.act("munch", [_eater, w.sound, w.loud, word, _colour])
			y.act("bite", [it.id, share])
			if share >= 1.0:
				k.vanish(it)
		"pop":
			y.act("munch", [_eater, "bite", 0.6, word, _colour])
			y.act("gone", [it.id])
			k.vanish(it)
		"chunk":
			y.act("munch", [_eater, "bite", 0.8, word, _colour])
			var piece: Food = null
			var span := _span(it as Food)
			var slice := maxf(SLICE, (span.y - span.x) * 0.2)
			if _n == 1 and (span.y - span.x) > 0.12:                # a thin tip: a bit more of it
				slice *= 1.3
			if span.y - span.x > slice * 2.2:
				var at := it.global_transform * (it.shapes_middle() + _end * (span.x + slice))
				var was := (it as Food).volume()
				var way := it.global_basis * (_end.rotated(_end.cross(Vector3.UP if absf(_end.y) < 0.8 else Vector3.RIGHT).normalized(), 0.30 if _n % 2 else -0.24))      # no mouth bites straight
				piece = k.get_node("Cuts").part(it as Food, way, at)
				for more in 3:                                        # only the thin tail of a fish, the tip of an onion: that is no bite yet
					if piece == null or (it as Food).volume() < was * 0.93:
						break
					y.act("gone", [piece.id])
					k.vanish(piece)
					at += it.global_basis * _end * slice * 0.6
					piece = k.get_node("Cuts").part(it as Food, way, at)
			var gone: Item = piece if piece else it
			y.act("gone", [gone.id])
			k.vanish(gone)
		"sip":
			var w := Ware.of(it)
			y.act("munch", [_eater, "slurp" if _n % 2 else "gulp", 0.5, word, _colour])
			y.act("sip", [it.id, SIP])
		"scoop":
			var w := Ware.of(it, "scoop")
			y.act("munch", [_eater, "grab", w.loud, word, _colour])
		"cheers":                                             # nobody lifted theirs
			pass


# ------------------------------------------------------------ from a bowl

## the near rim at the lips, tipped until what is in it is there too
func _sipping(it: Item) -> Transform3D:
	var c := _who()
	var see := c.facing()                                       # -Z is away from the one who drinks
	var w := Ware.of(it)
	var l := f.cook.kitchen.get_node("Liquids") as Liquids
	l.calm(it, 0.3)
	var ml: float = l.brews[it.id].amount() if l.brews.has(it.id) else 0.0
	var up := smoothstep(0.14, 0.42, _c) * (1.0 - smoothstep(0.86, 1.10, _c))
	var tip := minf(_tip_for(Hollow.of(it), maxf(ml - 1.0, 0.0)) + 0.06, 1.35) * lerpf(0.35, 1.0, up)
	var level := Basis(Vector3.UP, c.yaw)
	var lips := _mouth() + (Vector3.UP * 0.018 if not _feeds() else Vector3.ZERO)
	lips += (see * Vector3(0, -0.055, -0.075)) * (1.0 - smoothstep(0.02, 0.40, _c) if _n == 0 else 0.5 * (1.0 - up))
	var back := Basis(see.x, tip)
	return Transform3D(back * level, lips - back * (see.z * float(w.wide) + Vector3.UP * float(w.high)))


static func _tip_for(h: Hollow, ml: float) -> float:
	var a := 0.0
	var b := 1.40
	for i in 8:
		var m := (a + b) * 0.5
		if h.keeps(m) > ml:
			a = m
		else:
			b = m
	return (a + b) * 0.5


# ------------------------------------------------------------ from a plate

func _next(it: Item) -> Array:
	var there := (it.cargo if it.cargo else f.cook.kitchen.riders(it)).filter(func(o: Variant) -> bool: return is_instance_valid(o) and o.skin.visible and (o is Food and not o.by_bites() or not Ware.shrinks(o)))
	there.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.y > b.global_position.y)
	return there


## down to the plate, up to the mouth. A hand that belongs to one side comes in from that side
func _fingers(it: Item, h: Hand) -> Transform3D:
	h.mood = "squeeze"
	h.reach_to = null
	h.squeeze = 0.0
	h.push = 0.10 + 0.75 * smoothstep(GRAB - 0.10, GRAB, _c) * (1.0 - smoothstep(AT.scoop, AT.scoop + 0.08, _c))
	if not _picked and _c >= GRAB:
		_picked = true
		var ids := PackedInt32Array()
		var all := _next(it)
		var w := Ware.of(it, "scoop")
		for o: Item in all.slice(0, clampi(roundi(all.size() * 0.15), 1, 4)):
			ids.append(o.id)
		var share := Ware.eaten(it) + float(w.first if Ware.eaten(it) == 0.0 else w.sips[0])
		_yum().act("pinch", [h.number, it.id, ids, 1.0 if share > 0.93 else share])
	var w := Ware.of(it, "scoop")
	var see := f.cook.facing()
	var a := _n * 2.1 + 0.6
	var food := it.global_transform * Vector3(cos(a) * float(w.wide) * 0.3, float(w.high) + 0.004, sin(a) * float(w.wide) * 0.3)
	var arm := f._arm(food, h.side)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + Vector3.UP * 0.42).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var down := Basis(y.cross(z), y, z)
	var low := Transform3D(down, food + Vector3.UP * 0.05 * (1.0 - smoothstep(0.16, GRAB, _c)) - down * Yum.PINCH)
	var mouth := _mouth()
	var eye := f.cook.gaze()
	var tips := Vector3(-0.72 * h.side, 0.34, 0.60).normalized()  # from below and outside to the lips, the back of the hand to the front
	var rear := (Vector3(0, 0.45, -0.89) - tips * tips.dot(Vector3(0, 0.45, -0.89))).normalized()
	var b := eye * Basis(rear.cross(-tips), rear, -tips)
	if _feeds():                                                # straight out to them, the palm up
		var to := (mouth - f.cook.shoulder(h.side)).normalized()
		var x := to.cross(Vector3.UP).normalized()
		b = Basis(x, x.cross(to).normalized(), -to) * Basis(Vector3.BACK, 0.9 * h.side)
	var high := Transform3D(b, mouth + Vector3.DOWN * 0.012 - b * Yum.PINCH)
	var e := smoothstep(GRAB + 0.08, AT.scoop - 0.06, _c) * (1.0 - smoothstep(AT.scoop + 0.08, EACH.scoop, _c))
	var out := low.interpolate_with(high, e)
	out.origin -= see.z * 0.05 * sin(PI * e)                      # round in front of the chest
	return out


# ------------------------------------------------------------ cups

func _their_cup() -> Item:
	return _drink_of(_mate()) if _mate() else null


func _mate() -> Cook:
	var best: Cook = null
	for o: Cook in f.cook.kitchen.cooks.values():
		if o != f.cook and _drink_of(o) and (best == null or o.head.distance_to(f.cook.head) < best.head.distance_to(f.cook.head)):
			best = o
	return best


func _cheering(it: Item) -> Transform3D:
	var o := _their_cup()
	var from := f.cook.head + f.cook.facing() * Vector3(0.16 * f.hand().side, -0.22, -0.42)
	(f.cook.kitchen.get_node("Liquids") as Liquids).calm(it, 0.3)
	if _c > 0.30 and not _did and o and o.global_position.distance_to(it.global_position) < _round(o) + _round(it) + 0.05:
		_did = true                                              # there they meet
		f.done.cheers = true
		_c = AT.cheers
		_yum().act("clink", [it.id, o.id])
	var at: Vector3 = _yum().toasts[it.id][0] if _yum().toasts.has(it.id) and not _did else from
	return Transform3D(f._turned(at, true), at)


## a friend lifts a cup to yours: then yours goes there too
func hover(_dt: float) -> Variant:
	var it := f.hand().held
	if it == null or not _yum().toasts.has(it.id):
		return null
	(f.cook.kitchen.get_node("Liquids") as Liquids).calm(it, 0.3)
	var at: Vector3 = _yum().toasts[it.id][0]
	if at.distance_to(f.cook.shoulder(f.hand().side)) > 0.95:
		return null
	return Transform3D(f._turned(at, true), at)


static func _round(it: Item) -> float:
	return float(Ware.of(it).get("wide", 0.04))


# ------------------------------------------------------------ the other hand, the eyes, and the end

func left(_dt: float) -> Variant:
	if _over or _share:
		return null
	var it := _food()
	var o := f.other()
	if it == null or o.held:
		return null
	if _how == "scoop":
		return _fingers(it, o)
	if _how == "sip" and it.kind != "glass" and not _feeds():      # the palm under the bowl
		o.mood = "steady"
		o.push = 0.0
		var see := f.cook.facing()
		var way := see * Vector3(-0.62 * o.side, 0, -0.78)
		var b := it.global_basis * Basis(Vector3.UP, f.cook.yaw).inverse() * Basis(Vector3.DOWN.cross(-way), Vector3.DOWN, -way)
		return Transform3D(b, it.global_transform * Vector3(0, -it.deep() - 0.004, 0) + it.global_basis * Basis(Vector3.UP, f.cook.yaw).inverse() * see * Vector3(0.03 * o.side, 0, 0) - b * Hand.PALM)
	return null


func pace() -> float:
	return 0.16


func work_at() -> Vector3:
	if _how == "cheers" and _mate():
		var it := _food()
		var there: Vector3 = _yum().toasts[it.id][0] if it and _yum().toasts.has(it.id) else _mate().head
		return (_mate().head + Vector3.DOWN * 0.12).lerp(there, 0.55)
	if _feeds() and _who():
		return _who().head + Vector3.DOWN * 0.06
	var look := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Vector3.FORWARD
	return f.cook.head + look * 0.5


func near() -> float:
	return 0.80 if _feeds() or _how == "cheers" else 0.5


func end(_moved: float, seconds: float) -> void:
	if seconds >= CLICK or _n > 0 or _over or _how == "cheers":
		return
	_stop()
	if _share:
		_taken = _food()
	elif f.hand().held and not _feeds():
		if f._hit and not f._hit.collider is Item and f._near(f._hit.position):      # there, on the ground
			f.lay_at = f._hit.position
			return
		f._see_far(f.hand().held)
		if f.job == "throw":
			f._throw()
		elif f.job == "put":
			f.lay_at = f._spot


## the bite that is on its way is still eaten
func busy() -> bool:
	return not _over and (not _did or _c < AT[_how] + 0.12)


func grabs() -> Item:
	return _taken


func _stop() -> void:
	if _over:
		return
	_over = true
	for h in f.cook.hands:
		if h.mood == "squeeze":
			h.mood = "rest"
			h.push = 0.0
	var h := f.hand()
	if h.held and _how == "bite":
		f.cook.kitchen.shift(h, h.held.use_grip(h.side, h.use, h.held.global_basis.inverse() * f._arm(h.held.global_position, h.side)), 0.3)
	_asked.clear()
