class_name CatSoul
extends Node3D
## What every cat of the camp has in it, wherever it lives: what it looks at, its face, purring, being petted and fed.
## Where a face would be its fur goes in and it is dark, like in the travelers' hoods.
##
## The host decides where a cat goes and when it sleeps and tells everybody. Where it looks, its face and its purring every device makes up
## by itself. Whoever pets or feeds it says so. `Cat` is the kitten on the counter, `CampCat` (cats/camp_cat.gd) one of those round the camp.

const LIKES := ["meat", "lamb", "kebab", "mince", "chicken", "liver", "beef", "brisket", "ribs", "turkey", "quail", "wing", "venison", "camel", "tomahawk", "sausage", "pastirma", "fish", "carp", "trout", "bunni", "shabbout", "mangar", "prawn", "shrimp", "cream", "cheese"]       # in the name of a thing
const HATES := ["onion", "garlic", "lemon", "chili", "salt"]
const FITS := 0.047              # half as wide as what goes in to it,
const LONG := 0.085              # and half as long
const TAKES := 0.10              # so near it takes something

var kitchen: Kitchen
var kit: Kitten
var body: KittenBody
var voice := 1.0                 # how high it speaks
var smells := 1.1                # metres: so near it notices what somebody holds
var table := -INF                # what it is fed with is never held lower than this
var fond := 0                    # the number of the cook it likes best at the moment
# the host's part
var _bored := 0.0                # seconds since it last did something
var _busy := 0.0                 # somebody is with it: it stays
# everybody's part
var _sees := [0, ""]             # what it looks at: the number of an object and which part of it, or [place, "spot"]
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
var _luck := RandomNumberGenerator.new()
var _t := 0.0


func _init(shape := "kitten", paint := "kitten") -> void:
	kit = Kitten.new(shape, paint)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(kit)
	body = KittenBody.new(self)
	kit.add_child(body)


## the host decides; and you, while the connection is cut
func _leads() -> bool:
	return kitchen.host() or not kitchen.linked()


func _tell(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


func _hear(what: String, at: Vector3, loud: float, pitch := 1.0) -> void:
	Sfx.play(what, at, loud, pitch * voice)


# ------------------------------------------------------------ what the host tells the others

@rpc("authority", "reliable")
func _say_go(path: PackedVector2Array, then: String, look: float, speed: float, from: Vector3) -> void:
	_catch_up(from, 0.25)
	kit.go(path, then, look, speed)


@rpc("authority", "reliable")
func _say_hop(to: Vector2, high: float, then: String, look: float, from: Vector3) -> void:
	_catch_up(from, 0.10)
	kit.hop(to, high, then, look)
	_hear("mew", kit.mouth(), 0.4, 1.1)


@rpc("authority", "reliable")
func _say_be(what: String) -> void:
	kit.be(what)


## a friend's cat may be a step behind
func _catch_up(from: Vector3, most: float) -> void:
	if not _leads() and from.distance_to(kit.position) > most:
		kit.put(Vector2(from.x, from.z), kit.way, "idle")


# ------------------------------------------------------------ everybody: what one sees and hears of it

func _feel(dt: float) -> void:
	_t += dt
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
	body.follow()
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
	var eats := kit.pose == "eat"                            # its nose stays in the dish, see tools/cats/eats.py
	g.how = 0.0 if not awake or eats else 0.25 if kit.walking() else 0.75 if kit.pose == "loaf" else 1.0
	g.nod = 0.10 * sin(_t * 21.0) if _chew > 0.0 and not eats else 0.0
	g.tilt = 0.0 if _mood_t <= 0.0 else 0.30 * sin(_t * 0.9) if _mood == "begs" else _lean if _mood == "happy" else 0.0
	kit.face.say(_mood if _mood_t > 0.0 else "asleep" if not awake else "drowsy" if kit.pose == "loaf" and _until > 1.0 and g.at == null else "looks")
	if _purr > 0.0:
		Sfx.hold("purr of " + name, "purr", kit.position + Vector3.UP * 0.08, 0.55 * minf(1.0, _purr), 0.7)


func feel(what: String, secs: float) -> void:
	_mood = what
	_mood_t = secs


func tasty(it: Item) -> bool:
	return LIKES.any(func(s: String) -> bool: return it.kind.contains(s))


func _awful(it: Item) -> bool:
	return HATES.any(func(s: String) -> bool: return it.kind.contains(s))


## what the cooks have in their hands
func _smell(dt: float) -> void:
	if _held_out > 0.0 or _chew > 0.0 or kit.pose == "eat":
		return
	_tasty = null
	var least := smells
	for c: Cook in kitchen.cooks.values():
		for h in c.hands:
			if h.held == null:
				continue
			var d := h.held.global_position.distance_to(kit.mouth())
			if d > maxf(least, 0.27):
				continue
			if tasty(h.held) and d < least:
				least = d
				_tasty = h.held
			elif d < 0.27 and _awful(h.held) and kit.pose != "sleep" and _mood != "snubs":
				feel("snubs", 1.6)
				_look([kit.mouth() + (kit.mouth() - h.held.global_position).normalized() * 0.5, "spot"], 1.6)
	_smelt = _smelt + dt if _tasty else 0.0
	if _tasty:
		if _smelt > 0.9 and kit.settled() and kit.pose in ["sleep", "loaf"] and _leads():
			_tell(_say_be, ["sit"])
			_bored = 0.0
		_look([_tasty.get_instance_id(), "thing"], 0.4)
		if kit.pose != "sleep" and _mood_t < 0.2:
			feel("hunts" if least > smells * 0.5 else "begs", 0.6)
		if _asks <= 0.0 and least < smells * 0.73 and kit.pose != "sleep":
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
		"cat": return (o as Kitten).head().origin
	return (o as Node3D).global_position + Vector3.UP * 1.3      # a traveler


# ------------------------------------------------------------ what a cat has of its own

## what it looks at next, see _seen()
func _something() -> Array:
	return [0, ""]


## somebody it knows comes back
func _greet(_dt: float) -> void:
	pass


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
	_gone_in(it)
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


## into the dark with it
func _gone_in(it: Item) -> void:
	var bite := it.skin
	var at := bite.global_transform
	it.remove_child(bite)
	add_child(bite)
	bite.global_transform = at
	bite.material_overlay = null
	kitchen.remove_item(it.id)
	var t := bite.create_tween().set_parallel()
	t.tween_method(func(k: float) -> void: bite.global_position = at.origin.lerp(kit.face.global_transform * Vector3(0, 0, -0.03), k), 0.0, 1.0, 0.16)
	t.tween_property(bite, "scale", bite.scale * 0.3, 0.10).set_delay(0.08)
	t.chain().tween_callback(bite.queue_free)


@rpc("any_peer", "reliable")
func _too_big(id: int, _who: int) -> void:
	if not _his(kitchen.thing(id)):
		return
	_hear("nibble", kit.mouth(), 0.5, 1.1)
	feel("begs", 2.5)
