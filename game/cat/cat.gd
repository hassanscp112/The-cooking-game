class_name Cat
extends Node3D
## The camp's kitten. It lives on the counter and is always beside a cook: whoever petted or fed it last, or else the host.
## Where a face would be its fur goes in and it is dark, like in the travelers' hoods.
##
## A piece of the kitchen, it comes in through part.gd. The host decides where it goes and when it sleeps and tells everybody.
## Where it looks, its face and its purring every device makes up by itself. Whoever pets or feeds it says so.
## Rule of the house: it is never in the way. It finds a free place, gets up when somebody needs it, and pushes nothing.

const LIKES := ["meat", "lamb", "kebab", "mince", "chicken", "liver", "fish", "carp", "trout", "shrimp", "cream", "cheese"]       # in the name of a thing
const HATES := ["onion", "garlic", "lemon", "chili", "salt"]
const FITS := 0.047              # half as wide as what goes in to it,
const LONG := 0.085              # and half as long
const SMELLS := 1.1              # metres: so near it notices what somebody holds
const TAKES := 0.10              # and so near it takes it
const SIDE := 0.44               # so far beside you it sits,
const FRONT := 0.28              # and never closer in front of you, where you work
const FAR := 0.75                # further away than this, and it comes after you
const NEAR_EDGE := 0.56          # its favourite line along your side of the counter
const START := Vector2(-1.18, -0.63)         # at the end of the counter, between the dough and the tea: on the left the pan, its turner and the eggs would shut it in
const EYES := Cook.TALL          # over the ground
const HIDES := 0.10              # so near to such a line of sight its body or its head is in the way, see _veil
const HIGH := 0.19               # so high up it hides what is behind it

var kitchen: Kitchen
var kit := Kitten.new()
var body: KittenBody
var ways: CatPaths
var fond := 0                    # the number of the cook it likes best at the moment
# the host's part
var _bored := 0.0                # seconds since it last did something
var _patience := 18.0
var _behind := 0.0               # you have been too far away for so long
var _shy := 0.0                  # something has been in its place for so long
var _hides := 0.0                # it has sat between you and something, or behind something, for so long
var _look_again := 0.0
var _busy := 0.0                 # somebody is with it: it stays
# everybody's part
var _sees := [0, ""]              # what it looks at: the number of an object and which part of it, or [place, "spot"]
var _until := 0.0
var _mood := ""
var _mood_t := 0.0
var _purr := 0.0
var _chew := 0.0
var _held_out := 0.0             # somebody really means it
var _tasty: Item
var _smelt := 0.0                # for so long
var _asks := 0.0                 # until it mews again
var _bites := 0.0
var _lean := 0.0                 # into the hand that pets it
var _alone := 0.0                # seconds since its cook was at the counter
var _luck := RandomNumberGenerator.new()
var _t := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(kit)
	body = KittenBody.new(kit)
	kit.add_child(body)
	ways = CatPaths.new(kitchen.get_world_3d())
	kit.ground = ways.ground
	_home()


func _home() -> void:
	kit.put(START, 0.5, "sit")
	kit.position.y = Kitchen.TOP


## the host decides; and you, while the connection is cut
func _leads() -> bool:
	return kitchen.host() or not kitchen.linked()


func _tell(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


func _hear(what: String, at: Vector3, loud: float, pitch := 1.0) -> void:
	Sfx.play(what, at, loud, pitch)


func _physics_process(_dt: float) -> void:
	if _leads():
		ways.look()


func _process(dt: float) -> void:
	_t += dt
	_feel(dt)
	if _leads() and not kitchen.cooks.is_empty():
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
	if again:
		_shy = _shy + 0.2 if _in_the_way() else 0.0
	if _shy > 0.15 and _busy <= 0.0:
		_shy = 0.0
		_move(true)
		return
	var c := friend()
	if c == null or _busy > 0.0:
		return
	var there := _beside(c)
	_behind = _behind + dt if absf(there - kit.position.x) > FAR else 0.0
	if again:
		_hides = _hides + 0.2 if kit.pose != "sleep" and c.stride.v.length() < 0.3 and (_covers(c) or _hidden(c, kit.at())) else 0.0
	if _hides > 0.8:
		_hides = -12.0                                       # not again and again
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


## can this cook not see it there, because of the pot or the jugs?
func _hidden(c: Cook, p: Vector2) -> bool:
	return ways.hidden(p, Vector3(c.place.x, EYES, c.place.y))


## to the best free place near its friend. `quick`: away from here, now
func _move(quick: bool) -> void:
	var c := friend()
	if c == null:
		return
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
	var cost := func(p: Vector2) -> float:
		var off := absf(p.x - x) - SIDE
		var much := maxf(off * 2.0, -off) + 0.7 * absf(p.y - mine * NEAR_EDGE) + 0.35 * p.distance_to(from)
		if absf(p.x - x) < FRONT:                               # where you work
			much += 1.2
		if p.y > 0.13 and p.x > -0.92 and p.x < 0.72:         # where the travelers take their bowls
			much += 2.0
		much += minf(0.5 * veiled.get(ways.cell(p), 0), 1.0)
		for q in hands:
			much += maxf(0.0, 0.34 - p.distance_to(q)) * 6.0
		return INF if quick and p.distance_to(from) < 0.12 else much
	var unseen := func(p: Vector2) -> float: return 1.2 if _hidden(c, p) else 0.0
	var to := ways.best(cost, unseen)
	if to == Vector2.INF:
		return
	var far := to.distance_to(from)
	if not quick and (far < 0.2 or cost.call(to) + unseen.call(to) > cost.call(from) + unseen.call(from) - 0.25):      # not worth getting up for
		return
	_go_to(to, "sit", 2.3 if quick else 3.0 if far > 1.0 else 2.0 if far > 0.45 else 1.5, quick)


func _go_to(to: Vector2, then: String, speed: float, away := false) -> void:
	var p := ways.way(kit.at(), to)
	if p.is_empty():                                         # shut in: it hops out, over whatever stands there
		var over := ways.hop(kit.at(), to, away)
		if not over.is_finite():                             # too far for one leap: first as near as it gets
			p = ways.way(kit.at(), to, true)
			if p and p[-1].distance_to(to) < kit.at().distance_to(to) - 0.2:
				_tell(_say_go, [p, "idle", _facing(p[-1]), speed, kit.position])
				_bored = 0.0
				return
			over = ways.hop(kit.at(), to, true)
		if over.is_finite():
			_tell(_say_hop, [Vector2(over.x, over.z), over.y, then, _facing(Vector2(over.x, over.z)), kit.position])
			_bored = 0.0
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
	match kit.pose:
		"idle":
			_tell(_say_be, ["sit"])
		"sit":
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


@rpc("authority", "reliable")
func _say_go(path: PackedVector2Array, then: String, look: float, speed: float, from: Vector3) -> void:
	if not _leads():
		var off := from - kit.position                       # a friend's kitten may be a step behind
		if off.length() > 0.25:
			kit.put(Vector2(from.x, from.z), kit.way, "idle")
	kit.go(path, then, look, speed)


@rpc("authority", "reliable")
func _say_hop(to: Vector2, high: float, then: String, look: float, from: Vector3) -> void:
	if not _leads() and from.distance_to(kit.position) > 0.10:
		kit.put(Vector2(from.x, from.z), kit.way, "idle")
	kit.hop(to, high, then, look)
	_hear("mew", kit.mouth(), 0.4, 1.1)


@rpc("authority", "reliable")
func _say_be(what: String) -> void:
	kit.be(what)


# ------------------------------------------------------------ everybody: what one sees and hears of it

func _feel(dt: float) -> void:
	_until -= dt
	_mood_t = maxf(0.0, _mood_t - dt)
	_held_out = maxf(0.0, _held_out - dt)
	_purr = maxf(0.0, _purr - dt)
	_asks = maxf(0.0, _asks - dt)
	if _chew > 0.0:
		_chew = maxf(0.0, _chew - dt)
		_bites -= dt
		if _bites <= 0.0:
			_bites = _luck.randf_range(0.24, 0.36)
			_hear("nibble", kit.mouth(), 0.45, 1.15)
	_greet(dt)
	var f := kitchen.flat
	var held: Item = f.hand().held if f else null
	body.collision_layer = Item.CARRIED if held == null or tasty(held) else 0
	_smell(dt)
	var awake := kit.pose != "sleep" and kit.wanted != "sleep"
	if _until <= 0.0 and _held_out <= 0.0:
		_until = _luck.randf_range(2.2, 6.5)
		_sees = _something()
	var g := kit.gaze
	g.at = _seen()
	g.how = 0.0 if not awake else 0.25 if kit.walking() else 0.75 if kit.pose == "loaf" else 1.0
	g.nod = 0.10 * sin(_t * 21.0) if _chew > 0.0 else 0.0
	g.tilt = 0.0 if _mood_t <= 0.0 else 0.30 * sin(_t * 0.9) if _mood == "begs" else _lean if _mood == "happy" else 0.0
	kit.face.say(_mood if _mood_t > 0.0 else "asleep" if not awake else "drowsy" if kit.pose == "loaf" and _until > 1.0 and g.at == null else "looks")
	if _purr > 0.0:
		Sfx.hold("cat", "purr", kit.position + Vector3.UP * 0.08, 0.55 * minf(1.0, _purr), 0.7)


func feel(what: String, secs: float) -> void:
	_mood = what
	_mood_t = secs


func tasty(it: Item) -> bool:
	return LIKES.any(func(s: String) -> bool: return it.kind.contains(s))


func _awful(it: Item) -> bool:
	return HATES.any(func(s: String) -> bool: return it.kind.contains(s))


## what the cooks have in their hands
func _smell(dt: float) -> void:
	if _held_out > 0.0 or _chew > 0.0:
		return
	_tasty = null
	var least := SMELLS
	for c: Cook in kitchen.cooks.values():
		for h in c.hands:
			if h.held == null:
				continue
			var d := h.held.global_position.distance_to(kit.mouth())
			if tasty(h.held) and d < least:
				least = d
				_tasty = h.held
			elif _awful(h.held) and d < 0.27 and kit.pose != "sleep" and _mood != "snubs":
				feel("snubs", 1.6)
				_look([kit.mouth() + (kit.mouth() - h.held.global_position).normalized() * 0.5, "spot"], 1.6)
	_smelt = _smelt + dt if _tasty else 0.0
	if _tasty:
		if _smelt > 0.9 and kit.settled() and kit.pose in ["sleep", "loaf"] and _leads():
			_tell(_say_be, ["sit"])
			_bored = 0.0
		_look([_tasty.get_instance_id(), "thing"], 0.4)
		if kit.pose != "sleep" and _mood_t < 0.2:
			feel("hunts" if least > 0.55 else "begs", 0.6)
		if _asks <= 0.0 and least < 0.8 and kit.pose != "sleep":
			_asks = _luck.randf_range(5.0, 9.0)
			_hear("mew", kit.mouth(), 0.5)


func _look(what: Array, secs: float) -> void:
	_sees = what
	_until = secs


## where that is now, or null: things and travelers come and go
func _seen() -> Variant:
	if _sees[1] == "spot":
		return _sees[0]
	if _sees[1] == "" or not is_instance_id_valid(_sees[0]):
		return null
	var o := instance_from_id(_sees[0])
	match _sees[1]:
		"head": return (o as Cook).head
		"hand": return (o as Cook).hands[0].shown.origin
		"thing": return (o as Node3D).global_position
	return (o as Node3D).global_position + Vector3.UP * 1.3      # a traveler


## mostly up at a cook; or at a hand, at what lies there, at a traveler, at the fire, at nothing
func _something() -> Array:
	var many := [[0, ""], [0, ""], [Clearing.FIRE + Vector3.UP * 0.7, "spot"]]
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


# ------------------------------------------------------------ being petted: input/jobs/cat_pet.gd

func stroke() -> void:
	_tell(_stroked, [kitchen.me()])


@rpc("any_peer", "reliable")
func _stroked(who: int) -> void:
	fond = who
	if _purr <= 0.0:
		_hear("trill", kit.mouth(), 0.5, 1.15)
	feel("happy", 2.4)
	_purr = 7.0
	var c: Cook = kitchen.cooks.get(who)
	if c:
		var by := kit.to_local(c.hands[0].shown.origin).x        # its right is +X
		_lean = -0.22 * signf(by) if kit.pose != "sleep" else 0.0
		_look([c.get_instance_id(), "head"], 3.0)
	if _leads():
		_busy = 3.0
		_bored = 0.0
		if kit.walking():
			_tell(_say_go, [PackedVector2Array(), "sit", kit.way, 1.0, kit.position])
		elif kit.pose == "sleep":
			_tell(_say_be, ["loaf"])


# ------------------------------------------------------------ eating out of a hand: input/jobs/cat_feed.gd

func tempt(it: Item) -> void:
	_held_out = 0.3
	feel("begs", 0.6)
	_look([it.get_instance_id(), "thing"], 0.5)
	if _leads():
		_busy = 1.0


func reaches(it: Item) -> bool:
	return it.global_position.distance_to(kit.mouth()) < TAKES + 0.6 * it.wide()


## a slice goes in edge first, a whole piece of beef doesn't
func fits(it: Item) -> bool:
	if it is Food:
		var h := [it._half.x, it._half.y, it._half.z]
		h.sort()
		return h[1] < FITS and h[2] < LONG
	return it.wide() < FITS


## what is too big only knocks against it. Cut it smaller
func offer(it: Item) -> bool:
	var small := fits(it)
	_tell(_eaten if small else _too_big, [it.id, kitchen.me()])
	return small


## only who has a thing may give it away
func _his(it: Item) -> bool:
	var from := multiplayer.get_remote_sender_id()
	return it != null and (from == 0 or from == 1 or it.boss == from)


@rpc("any_peer", "reliable")
func _eaten(id: int, who: int) -> void:
	var it := kitchen.thing(id)
	if not _his(it):
		return
	var bite := it.skin                                      # into the dark with it
	var at := bite.global_transform
	it.remove_child(bite)
	add_child(bite)
	bite.global_transform = at
	bite.material_overlay = null
	kitchen.remove_item(id)
	var t := bite.create_tween().set_parallel()
	t.tween_method(func(k: float) -> void: bite.global_position = at.origin.lerp(kit.face.global_transform * Vector3(0, 0, -0.03), k), 0.0, 1.0, 0.16)
	t.tween_property(bite, "scale", bite.scale * 0.3, 0.10).set_delay(0.08)
	t.chain().tween_callback(bite.queue_free)
	fond = who
	_tasty = null
	_held_out = 0.0
	_chew = 2.2
	feel("eats", 2.2)
	get_tree().create_timer(2.2).timeout.connect(func() -> void:
		feel("happy", 3.5)
		_purr = 9.0)
	if _leads():
		_busy = 5.0
		_bored = 0.0


@rpc("any_peer", "reliable")
func _too_big(id: int, _who: int) -> void:
	if not _his(kitchen.thing(id)):
		return
	_hear("nibble", kit.mouth(), 0.5, 1.1)
	feel("begs", 2.5)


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
