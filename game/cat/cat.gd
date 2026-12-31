class_name Cat
extends CatSoul
## The camp's kitten. It lives on the counter and is always beside a cook: whoever petted or fed it last, or else the host.
## What it feels, sees and eats is in cat_soul.gd, like with every cat; here is where on the counter it goes.
##
## A piece of the kitchen, it comes in through part.gd.
## Rule of the house: it is never in the way. It finds a free place, gets up when somebody needs it, and pushes nothing.

const SIDE := 0.44               # so far beside you it sits,
const FRONT := 0.28              # and never closer in front of you, where you work. Behind the pot it is welcome: there you see it all the time
const FAR := 0.75                # further away than this, and it comes after you
const FAR_NAP := 1.2             # when it has lain down, it lets you go a little further
const ARM := 1.50                # so far away you can still pet it, FlatHands.REACH and a bit less
static var NEAR_EDGE := Kitchen.TABLE.y - 0.18      # its favourite line along your side of the counter
const START := Vector2(-1.02, 0.24)          # beside the jar of coins, where no bowl is put down: from everywhere at the counter you see it there, and it hides nothing
static var SERVED := Rect2(Places.front("rail") - 0.845, Places.front("bowls") - 0.14, 1.65, Kitchen.TABLE.y - Places.front("bowls") + 0.14)              # here the travelers take their bowls and lay their coins, and behind it are the slips
const PILE := Rect2(0.23, -0.25, 0.22, 0.48)                # from the hot iron plate: here the burgers are piled up
const CHOPS := Rect2(-0.16, 0.17, 0.36, 0.35)               # from every board: here goes what was cut
const BROAD := 0.10              # so far around its middle it takes up room
const EYES := Cook.TALL          # over the ground
const HIDES := 0.10              # so near to such a line of sight its body or its head is in the way, see _veil
const HIGH := 0.19               # so high up it hides what is behind it

var ways: CatPaths
# the host's part
var _patience := 18.0
var _behind := 0.0               # you have been too far away for so long
var _shy := 0.0                  # something has been in its place for so long
var _hides := 0.0                # it has sat between you and something, or behind something, for so long
var _look_again := 0.0
var _on := {}                    # it is not there yet, only as far as one walk or one leap goes: {to, speed, away, legs}
var _new := 0                    # it has just been put where it starts: so many looks until it is known whether that is free
# everybody's part
var rides := false               # its counter rolls, or stands somewhere else: it stays where it sits on it, see ride()
var _alone := 0.0                # seconds since its cook was at the counter


func _ready() -> void:
	super()
	table = Kitchen.TOP + 0.05
	ways = CatPaths.new(kitchen.get_world_3d())
	kit.ground = ways.ground
	_home()


func _home() -> void:
	kit.put(START, 0.1, "sit")
	kit.position.y = Kitchen.TOP
	_on = {}
	_new = 3


## The counter goes away with everything on it, and the kitten sits tight. `pose`: how far the counter was moved from its place, null: it is back.
## In the journey the first cart is pushed aside for good; then it goes home(), to the new counter, when nobody looks
func ride(pose: Variant) -> void:
	if pose == null:
		if rides:
			rides = false
			transform = Transform3D.IDENTITY
			kit.ground = ways.ground
		return
	if not rides:
		rides = true
		_on = {}
		var high := kit.position.y
		kit.ground = func(_p: Vector2) -> float: return high
		var how := "sit" if kit.pose not in ["loaf", "sleep"] else kit.pose
		kit.put(kit.at(), kit.way, how)
		if _leads():                                         # on its way somewhere it is never quite in the same place for everybody
			_say_stays.rpc(kit.at(), kit.way, how)
	transform = pose


@rpc("authority", "reliable")
func _say_stays(at: Vector2, way: float, how: String) -> void:
	_on = {}
	kit.put(at, way, how)


func home() -> void:
	ride(null)
	_home()


func _physics_process(_dt: float) -> void:
	if not _leads() or rides:
		return
	if _new == 0:
		ways.look()
		return
	_new -= 1
	if _new == 0 and not kitchen.cooks.is_empty() and not ways.roomy(kit.at(), 0.02):      # someone keeps something else there: it has been sitting beside it all the time
		ways.look_at_all()
		var to := _place(true)
		if to != Vector2.INF:
			_tell(_say_starts, [to, _facing(to)])


@rpc("authority", "reliable")
func _say_starts(at: Vector2, way: float) -> void:
	kit.put(at, way, "sit")
	_bored = 0.0


func _process(dt: float) -> void:
	_feel(dt)
	if _leads() and not rides and not kitchen.cooks.is_empty():
		_decide(dt)


# ------------------------------------------------------------ the host: where it goes

func _decide(dt: float) -> void:
	_bored += dt
	_busy = maxf(0.0, _busy - dt)
	_look_again -= dt
	var again := _look_again <= 0.0
	if again:
		_look_again = 0.2
	if kit.walking():
		if again and kit.path and not ways.open(kit.path, kit.at()):      # something was put down in its way
			_go_to(kit.path[-1], kit.wanted, kit.hurry)
		return
	if _on:
		var on := _on
		_on = {}
		if kit.at().distance_to(on.to) > 0.1 and ways.roomy(on.to):
			_go_to(on.to, on.then, on.speed, on.away, on.legs - 1)
			return
	if again:
		_shy = _shy + 0.2 if _in_the_way() else 0.0
	if _shy > 0.15 and _busy <= 0.0:
		_move(true)
		_shy = 0.0 if kit.walking() else -1.6                # nowhere to go on a full table: it stays, and doesn't search all of it again at once
		return
	var c := friend()
	if c == null or _busy > 0.0:
		return
	var there := _beside(c)
	_behind = _behind + dt if absf(there - kit.position.x) > (FAR_NAP if kit.wanted in ["loaf", "sleep"] else FAR) else 0.0
	if again:
		_hides = _hides + 0.2 if kit.pose != "sleep" and c.stride.v.length() < 0.3 and (_covers(c) or _hidden(c, kit.at())) else 0.0
	if _hides > 0.8:
		_hides = -6.0                                        # not again and again
		_move(false)
		return
	if _behind > (1.8 if kit.pose == "sleep" else 0.5) and c.stride.v.length() < 1.0:
		_behind = 0.0
		_move(false)
	elif _bored > _patience:
		_something_else(c)


## whom it stays with: its friend, unless that one is somewhere else and another cook stands at the counter
func friend() -> Cook:
	var best: Cook = null
	var least := INF
	for c: Cook in kitchen.cooks.values():
		var far := maxf(0.0, _gap(c) - 0.9) * 2.0 + (0.0 if c.peer == fond else 0.6) + (0.0 if c.peer == 1 else 0.3)
		if far < least:
			least = far
			best = c
	return best


func _gap(c: Cook) -> float:
	return (c.place.abs() - Kitchen.TABLE).max(Vector2.ZERO).length()


## where along the counter this cook is
func _beside(c: Cook) -> float:
	return clampf(c.place.x, -1.2, 1.2)


## is something here that wasn't when it sat down, or does a hand want to put something here?
func _in_the_way() -> bool:
	if not ways.roomy(kit.at(), 0.045):
		return true
	for c: Cook in kitchen.cooks.values():
		for h in c.hands:
			if h.held and not tasty(h.held):
				var p := h.held.global_position
				if p.y < Kitchen.TOP + 0.30 and Vector2(p.x, p.z).distance_to(kit.at()) < 0.10 + minf(0.12, h.held.wide()):
					return true
	return false


## from where it would hide this thing from a cook who stands here: a line from the thing towards the eyes, as the cook stands and not as it bends.
## Nothing for what is far away
func _veil(cook: Vector2, it: Item) -> PackedVector2Array:
	var p := it.global_position
	var a := Vector2(p.x, p.z)
	var to := cook - a
	if absf(p.y - Kitchen.TOP) > 0.3 or to.length_squared() > 1.96:       # first what costs nothing: there are hundreds of things
		return PackedVector2Array()
	if it.holders or it.inside or not it.is_visible_in_tree():      # what lies in a bowl counts with its bowl
		return PackedVector2Array()
	var top := (it.skin.global_transform * it.skin.get_aabb()).end.y * 0.7 + p.y * 0.3      # where one looks to take it
	var low := HIGH + Kitchen.TOP - top
	if low < 0.0 or EYES < top + low + 0.05:
		return PackedVector2Array()
	return PackedVector2Array([a, a + to * (low / (EYES - top))])


## how far a place is from such a line
func _off(veil: PackedVector2Array, p: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(p, veil[0], veil[1]).distance_to(p)


## does it sit between this cook and something one can take?
func _covers(c: Cook) -> bool:
	for it in kitchen.items:
		var v := _veil(c.place, it)
		if v and _off(v, kit.at()) < HIDES:
			return true
	return false


## can this cook not see it there, because of the pot or the jugs? `lying`: not when it lies down
func _hidden(c: Cook, p: Vector2, lying := false) -> bool:
	return ways.hidden(p, Vector3(c.place.x, EYES, c.place.y), lying) > (0.3 if lying else 0.5)


## where it would be in the way of your work, also while nothing lies there yet
func _kept_free() -> Array[Rect2]:
	var out: Array[Rect2] = [SERVED]
	for one: Array in [["iron_plate", PILE], ["board", CHOPS]]:
		for it: Item in kitchen.of(one[0]):
			if it.holders.is_empty() and it.inside == null and absf(it.global_position.y - Kitchen.TOP) < 0.25:
				var p := Vector2(it.global_position.x, it.global_position.z)
				if absf(p.x) < Kitchen.TABLE.x and absf(p.y) < Kitchen.TABLE.y:
					out.append(Rect2(p + one[1].position, one[1].size))
	return out


## to the best free place near its friend. `quick`: away from here, now
func _move(quick: bool) -> void:
	var to := _place(quick)
	if to == Vector2.INF:
		return
	var far := to.distance_to(kit.at())
	_go_to(to, "sit", 2.3 if quick else 3.0 if far > 1.0 else 2.0 if far > 0.45 else 1.5, quick)


## that place. INF: nowhere, or not worth getting up for. `nap`: it wants to lie there
func _place(quick: bool, nap := false) -> Vector2:
	var c := friend()
	if c == null:
		return Vector2.INF
	var x := _beside(c)
	var mine := -1.0 if c.place.y < 0.0 else 1.0               # which side of the counter
	var from := kit.at()
	var hands: Array[Vector2] = []
	for o: Cook in kitchen.cooks.values():
		for h in o.hands:
			if h.held and h.held.global_position.y < Kitchen.TOP + 0.4:
				hands.append(Vector2(h.held.global_position.x, h.held.global_position.z))
	var heaps: Array[Vector2] = []                           # what lies close together counts as one thing
	var marked := {}
	var veiled := {}                                         # cells of the counter: how many things it would hide there
	for it in kitchen.items:
		var here := Vector2(it.global_position.x, it.global_position.z)
		for cook: Vector2 in [c.place, Vector2(here.x, c.place.y)]:           # where the cook is, and where it will stand to take this
			var v := _veil(cook, it)
			if v.is_empty():
				continue
			var heap := heaps.find_custom(func(a: Vector2) -> bool: return a.distance_to(v[0]) < 0.08)
			if heap < 0:
				heap = heaps.size()
				heaps.append(v[0])
			var wide := Vector2.ONE * (HIDES + 0.01)
			var one := ways.cell(v[0].min(v[1]) - wide)
			var two := ways.cell(v[0].max(v[1]) + wide)
			for cy in range(one.y, two.y + 1):
				for cx in range(one.x, two.x + 1):
					var cell := Vector2i(cx, cy)
					var mark := Vector3i(cx, cy, heap)
					if ways.grid.is_in_boundsv(cell) and not marked.has(mark) and _off(v, ways.grid.get_point_position(cell)) < HIDES + 0.01:
						marked[mark] = true
						veiled[cell] = veiled.get(cell, 0) + 1
	var keep := _kept_free()
	var cost := func(p: Vector2) -> float:
		var off := absf(p.x - x) - SIDE
		var much := maxf(off * 2.0, -off * 0.6) + 0.7 * absf(p.y - mine * NEAR_EDGE) + 0.2 * p.distance_to(from)
		if not nap:
			much += maxf(0.0, off + SIDE - FAR) * 3.0 + maxf(0.0, p.distance_to(c.place) - ARM) * 5.0
		if absf(p.x - x) < FRONT and p.y * mine > -0.05:
			much += 1.2
		var near := BROAD
		for free: Rect2 in keep:
			near = minf(near, p.distance_to(p.clamp(free.position, free.end)))
		much += 2.0 * (1.0 - near / BROAD)
		much += minf(0.5 * veiled.get(ways.cell(p), 0), 1.0)
		for q in hands:
			much += maxf(0.0, 0.34 - p.distance_to(q)) * 6.0
		return INF if quick and p.distance_to(from) < 0.12 else much
	var eyes := Vector3(c.place.x, EYES, c.place.y)
	var unseen := func(p: Vector2) -> float: return 5.0 * ways.hidden_round(p, eyes, true) if nap else 3.0 * ways.hidden_round(p, eyes) + 0.2 * ways.hidden(p, eyes, true)
	var to := ways.best(cost, unseen)
	if to != Vector2.INF and not quick and (to.distance_to(from) < 0.2 or cost.call(to) + unseen.call(to) > cost.call(from) + unseen.call(from) - 0.25):
		return Vector2.INF
	return to


func _go_to(to: Vector2, then: String, speed: float, away := false, legs := 3) -> void:
	_on = {}
	var p := ways.way(kit.at(), to)
	if p.is_empty():                                         # shut in: it hops out, over whatever stands there
		var over := ways.hop(kit.at(), to, away)
		if not over.is_finite():                             # too far for one leap: first as near as it gets
			p = ways.way(kit.at(), to, true)
			if p and p[-1].distance_to(to) < kit.at().distance_to(to) - 0.08:
				_tell(_say_go, [p, "idle", _facing(p[-1]), speed, kit.position])
				_bored = 0.0
				if legs > 0:
					_on = {to = to, then = then, speed = speed, away = false, legs = legs}
				return
			over = ways.hop(kit.at(), to, true)
			if not over.is_finite() and not kit.walking():
				over = ways.hop(kit.at(), to, true, true)
		if over.is_finite():
			_tell(_say_hop, [Vector2(over.x, over.z), over.y, then, _facing(Vector2(over.x, over.z)), kit.position])
			_bored = 0.0
			if legs > 0:
				_on = {to = to, then = then, speed = speed, away = false, legs = legs}
		elif kit.walking():                                  # not even that: it waits until somebody makes room
			_tell(_say_go, [PackedVector2Array(), then, kit.way, 1.0, kit.position])
		return
	_tell(_say_go, [p, then, _facing(to), speed, kit.position])
	_bored = 0.0
	_patience = _luck.randf_range(16.0, 34.0)


## how it sits there: more or less towards its friend
func _facing(at: Vector2) -> float:
	var c := friend()
	return (atan2(at.x - c.place.x, at.y - c.place.y) if c else kit.way) + _luck.randf_range(-0.35, 0.35)


## it has sat like this long enough
func _something_else(c: Cook) -> void:
	_bored = 0.0
	_patience = _luck.randf_range(22.0, 45.0)
	var with_you := _gap(c) < 0.9
	if kit.wanted != kit.pose:                               # it is just lying down
		_patience = 2.0
		return
	match kit.pose:
		"idle":
			_tell(_say_be, ["sit"])
		"sit":
			if with_you and _hidden(c, kit.at(), true):            # behind the pot only its head looks out: it doesn't lie down where you can't see it
				var to := _place(false, true)
				if to == Vector2.INF or _hidden(c, to, true):
					_tell(_say_be, ["idle"])
					_patience = 4.0
				else:
					_go_to(to, "loaf", 1.2)
				return
			if with_you and _luck.randf() < 0.35:
				_move(false)
			if not kit.walking():
				_tell(_say_be, ["loaf"])
		"loaf":
			if not with_you or _luck.randf() < 0.6:
				_tell(_say_be, ["sleep"])
				_patience = _luck.randf_range(50.0, 110.0)
			else:
				_tell(_say_be, ["sit"])
		"sleep":
			if with_you:
				_tell(_say_be, ["loaf"])
				_patience = 9.0


# ------------------------------------------------------------ everybody: what it looks at

## mostly up at a cook; or at a hand, at what lies there, at a traveler, at the fire, at nothing
func _something() -> Array:
	var many := [[0, ""], [0, ""], [Clearing.CAMP + Vector3.UP * 0.7, "spot"]]
	var c := friend()
	if c and c.head.distance_to(kit.position) < 3.0:
		for i in 5:
			many.append([c.get_instance_id(), "head"])
		for i in 2:
			many.append([c.get_instance_id(), "hand"])
	var g := kitchen.get_node_or_null("Guests")
	if g:
		for t: Node3D in g.who.values():
			many.append([t.get_instance_id(), "traveler"])
	return many.pick_random()


## you were away for a while: it is glad
func _greet(dt: float) -> void:
	var c: Cook = kitchen.my_cook()
	if c == null or _gap(c) > 1.6:
		_alone += dt
	elif _alone > 0.0 and absf(c.place.x - kit.position.x) < 1.3 and _gap(c) < 0.8:
		if _alone > 14.0 and kit.pose != "sleep":
			feel("happy", 2.0)
			_look([c.get_instance_id(), "head"], 3.0)
			_hear("trill", kit.mouth(), 0.55, 1.15)
		_alone = 0.0


# ------------------------------------------------------------ friends who come later, and starting over

func pack() -> Array:
	return [kit.goal(), kit.facing, kit.wanted, fond]


func unpack(w: Array) -> void:
	kit.put(w[0], w[1], w[2])
	fond = w[3]


func tidy() -> void:
	_tell(_say_home, [])


@rpc("authority", "reliable")
func _say_home() -> void:
	_home()
	_bored = 0.0
