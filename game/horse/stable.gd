class_name Stable
extends Node3D
## Every horse in the camp. Our own pulled the cart here and stands at its shafts for the evening; now and then a traveler brings another.
## A piece of the kitchen, see part.gd. Where a horse looks and what it does with its ears every device makes up by itself;
## what it eats, whom it likes and who comes along the road is told to everybody.

const LIKES := ["carrot", "beetroot", "loaf_1", "loaf_2", "walnut", "parsley"]
const HATES := ["onion", "meat", "chicken", "liver", "sausage", "pastirma", "venison", "mushroom", "garlic", "chili", "dough"]
const SMELLS := 2.3                               # so near its mouth it notices what somebody holds
const BITES := 0.09                               # and with its end so near it can eat it
const HEAD := 0.42                                # nobody's own head is nearer to its head
const CAREFUL := 0.11                             # so far it stays away from what it only smells
const LONELY := 26.0                              # seconds with nobody near until it falls asleep
const NOTICES := 3.1                              # who is that near keeps it awake
const SHARE := 0.34                               # so many travelers bring a horse, as long as its place is free
const THEIRS := ["grey", "dun", "black"]

var kitchen: Kitchen
var ours := Horse.new(1)
var second: Horse                                 # the one that came with the food cart, see journey/kitchen_comes.gd: it is ours too
var visit: Visit                                  # the traveler's horse, if there is one
var next_look := ""                               # the next traveler brings this one, for tests
var _seen := {}                                   # travelers who had their chance to bring one
var _minds := {}                                  # horse -> what goes on in its head
var _luck := RandomNumberGenerator.new()


## what one horse has in mind
class Mind:
	var at := Callable()                          # what it looks at,
	var until := 0.0                              # and for how much longer
	var alone := 0.0
	var smell: Item                               # what somebody holds under its nose
	var held_out := 0.0                           # somebody really means it
	var fond: Cook                                # who petted it last,
	var fondness := 0.0                           # and how long that lasts
	var full := 0.0                               # it is eating
	var paws := 0.8                               # until it scrapes the ground again
	var snorts := 15.0                            # until it says something
	var grazes := 0.0
	var blocks: Array[Vector3] = []


func _ready() -> void:
	_new(ours)
	ours.dress("brown", ["Packs"])
	var place := Places.at("horse")
	ours.stand_at(place.origin, place.basis.get_euler().y)
	ours.add_child(HorseBody.new(ours))
	stays(ours)


## somebody leads another one in, and it may stay
func gets_second(at: Vector3, facing: float) -> Horse:
	if second == null:
		second = Horse.new(2)
		_new(second)
		second.dress("grey", ["Packs"])
		second.stand_at(at, facing)                              # first this, then its body, see _solid()
		second.add_child(HorseBody.new(second))
	return second


func second_goes() -> void:
	if second:
		goes(second)
		_minds.erase(second)
		second.queue_free()
		second = null


func _new(h: Horse) -> void:
	h.ground = func(p: Vector3) -> float: return Clearing.high(Vector2(p.x, p.z))
	add_child(h)
	var m := Mind.new()
	_minds[h] = m
	h.watch = func() -> Variant: return m.at.call() if m.at.is_valid() else null
	h.nose = func() -> Variant: return _nose(h, m)
	h.stepped.connect(func(n: int, hard: float) -> void: _step(h.global_transform * h.bones.sole[n].origin, 0.5 * hard))
	h.bites.connect(func() -> void: _hear("crust", h.mouth(), 0.45))


## nobody walks through a horse that stands still
func stays(h: Horse) -> void:
	for z: float in [-0.45, 0.10, 0.62]:
		var p := h.position + Basis(Vector3.UP, h.yaw) * Vector3(0, 0, z)
		_minds[h].blocks.append(Vector3(p.x, p.z, 0.46))
	kitchen.blocks.append_array(_minds[h].blocks)


## nor puts their own head into its hood, wherever it looks: x, z, how far one keeps away and how high it is, see core/stride.gd
func people() -> PackedVector4Array:
	var out := PackedVector4Array()
	for h: Horse in _minds:
		var p := h.global_transform * h.bones.carried("head", Vector3(0, 1.45, -1.06))
		out.append(Vector4(p.x, p.z, HEAD, p.y + 0.35))
	return out


func goes(h: Horse) -> void:
	for b: Vector3 in _minds[h].blocks:
		kitchen.blocks.erase(b)
	_minds[h].blocks.clear()


## what a horse keeps off the ground: the hind part, and the chest with the neck and the hood. See past_people() in look/evening.gdshaderinc
func shades() -> PackedVector4Array:
	var out := PackedVector4Array()
	var eye := get_viewport().get_camera_3d()
	for h: Horse in _minds:
		if eye == null or eye.global_position.distance_to(h.position) < 16.0:
			for part: Vector2 in [Vector2(0.42, 1.50), Vector2(-0.38, 1.80)]:
				var p := h.position + Basis(Vector3.UP, h.yaw) * Vector3(0, 0, part.x)
				out.append(Vector4(p.x, Clearing.high(Vector2(p.x, p.z)), p.z, part.y))
	return out


## a hoof on earth, or on the cobbles
func _step(at: Vector3, loud: float) -> void:
	var p := Vector2(at.x, at.z)
	_hear("plank_hoof" if VillageBridges.underfoot(p) else "clop" if on_stones(p) else "hoof", at, loud)


## are there cobbles under this place? In the camp's wood, and all the way through the village
static func on_stones(p: Vector2) -> bool:
	if _cobbles.is_empty():
		var half: float = Clearing.camp().road_half
		for road: Array in [Clearing.camp().road, VillageLand.info().get("road", [])]:
			for i in road.size() - 1:
				var a := Vector2(road[i][0], road[i][1])
				var b := Vector2(road[i + 1][0], road[i + 1][1])
				for k in ceili(a.distance_to(b) / 0.5):
					var q := a.lerp(b, k * 0.5 / a.distance_to(b))
					for x in range(-3, 4):
						for y in range(-3, 4):
							if Vector2(x, y).length() * 0.5 <= half:
								_cobbles[Vector2i((q * 2.0).round()) + Vector2i(x, y)] = true
	return _cobbles.has(Vector2i((p * 2.0).round()))


static var _cobbles := {}


func _hear(what: String, at: Vector3, loud: float) -> void:
	var ears := get_viewport().get_camera_3d()
	if ears and ears.global_position.distance_to(at) < 12.0:
		Sfx.play(what, at, loud)


# ------------------------------------------------------------ what goes on in its head

func _process(dt: float) -> void:
	for h: Horse in _minds:
		_think(h, _minds[h], dt)
	_caught()
	_visits()


func _think(h: Horse, m: Mind, dt: float) -> void:
	m.until -= dt
	m.held_out = maxf(0.0, m.held_out - dt)
	m.full = maxf(0.0, m.full - dt)
	m.fondness = maxf(0.0, m.fondness - dt)
	if h.speed > 0.1:
		m.at = Callable()
		return
	var mouth := h.mouth()
	var near: Cook = null
	for c: Cook in kitchen.cooks.values():
		if near == null or c.head.distance_squared_to(mouth) < near.head.distance_squared_to(mouth):
			near = c
	var far := near.head.distance_to(mouth) if near else INF
	m.alone = 0.0 if far < NOTICES else m.alone + dt
	h.quiet = move_toward(h.quiet, 1.0 if m.alone > LONELY else 0.0, dt * (0.4 if m.alone > LONELY else 2.5))
	h.low = 0.42 * h.quiet
	# a treat in somebody's hand is more important than anything else
	if m.held_out <= 0.0:
		var before := m.smell
		m.smell = _treat(mouth)
		if m.smell and m.full <= 0.0 and h.feels() not in ["yuck", "happy"]:
			h.feel("begging", 0.4)
			if m.smell != before:
				_hear("breath", mouth, 0.6)
				m.paws = 0.8
			m.paws -= dt
			if m.paws < 0.0:                                     # what takes you so long
				m.paws = _luck.randf_range(2.6, 4.5)
				h.paw(_luck.randi_range(1, 3))
	m.snorts -= dt
	if m.snorts < 0.0:
		m.snorts = _luck.randf_range(18.0, 45.0)
		if h.quiet > 0.5:
			_hear("breath", mouth, 0.35)
		elif h.feels() == "calm":
			_hear("snort", mouth, 0.4)
			h.nod()
	m.grazes = m.grazes - dt if h != ours and h != second and far > 3.6 and m.smell == null and m.fondness <= 0.0 else minf(m.grazes, 4.0)
	if m.grazes < -9.0:                                          # a mouthful of grass, a look round, the next
		m.grazes = _luck.randf_range(2.0, 7.0)
	if m.grazes < 0.0 and h != ours and h != second and far > 3.6 and h.quiet < 0.1:
		h.low = 1.75
		m.at = Callable()
		m.until = 0.5
		if h._chew <= 0.0 and h._low.now > 1.4:
			h.chew(1.6)
	if m.smell and is_instance_valid(m.smell):
		m.at = _eyes_on(m.smell, func(o: Item) -> Vector3: return o.global_position)
		m.until = 0.5
	elif m.fondness > 0.0 and is_instance_valid(m.fond):
		m.at = _eyes_on(m.fond, func(o: Cook) -> Vector3: return o.head)
		m.until = 0.5
	elif h.quiet > 0.3:
		m.at = Callable()
	elif m.until <= 0.0:
		m.until = _luck.randf_range(2.5, 7.0)
		m.at = _something(near if far < 5.0 else null)


## mostly the cook, for that is where the food is; or a traveler, or the pot on the fire, or nothing at all
func _something(near: Cook) -> Callable:
	var many: Array[Callable] = []
	if near:
		for i in 4:
			many.append(_eyes_on(near, func(o: Cook) -> Vector3: return o.head))
		many.append(_eyes_on(near, func(o: Cook) -> Vector3: return o.hands[0].shown.origin))
	var g := kitchen.get_node_or_null("Guests")
	if g:
		for t: Node3D in g.who.values():
			many.append(_eyes_on(t, func(o: Node3D) -> Vector3: return o.global_position + Vector3.UP * 1.4))
	many.append(func() -> Variant: return Clearing.CAMP + Vector3.UP * 0.7)
	many.append(Callable())
	return many.pick_random()


## where that is, for as long as it is there: a traveler goes home, a carrot gets eaten
func _eyes_on(what: Node3D, place: Callable) -> Callable:
	var it: WeakRef = weakref(what)
	return func() -> Variant:
		var o: Variant = it.get_ref()
		return place.call(o) if o else null


func _treat(mouth: Vector3) -> Item:
	for c: Cook in kitchen.cooks.values():
		for h in c.hands:
			if h.held and h.held.kind in LIKES and h.held.global_position.distance_to(mouth) < SMELLS:
				return h.held
	return null


func _nose(h: Horse, m: Mind) -> Variant:
	if m.smell and is_instance_valid(m.smell) and (m.held_out > 0.0 or m.smell.global_position.distance_to(h.mouth()) < 0.75):
		return near_end(m.smell, h.mouth()) if m.smell.kind in LIKES else _short_of(h, near_end(m.smell, h.mouth()))
	return null


# ------------------------------------------------------------ eating out of a hand: input/jobs/feed.gd

func tempt(h: Horse, it: Item) -> void:
	var m: Mind = _minds[h]
	if m.held_out <= 0.0:
		_hear("breath", h.mouth(), 0.7)
		h.feel("sniffing" if it.kind not in LIKES else "begging", 1.2)
	m.smell = it
	m.held_out = 0.3
	m.alone = 0.0


func reaches(h: Horse, it: Item) -> bool:
	return near_end(it, h.mouth()).distance_to(h.mouth()) < BITES


## the place on a thing that is nearest to there: a nose goes to the end of a ladle, not through it to its middle
static func near_end(it: Item, to: Vector3) -> Vector3:
	var best := it.global_position
	for c in it.get_children():
		if c is CollisionShape3D:
			var t := it.global_transform * (c.transform as Transform3D)
			var box: AABB = c.shape.get_debug_mesh().get_aabb()
			var p := t * (t.affine_inverse() * to).clamp(box.position, box.end)
			if p.distance_squared_to(to) < best.distance_squared_to(to):
				best = p
	return best


## what it doesn't eat it only smells: it keeps its hood off it
func _short_of(h: Horse, p: Vector3) -> Vector3:
	var out := h.global_basis * Vector3(0, 0, 1)
	return p + out * CAREFUL


func offer(h: Horse, it: Item) -> void:
	var good := it.kind in LIKES
	_all(_eat if good else _refuse, [_name(h), it.id])


## what flies past its nose
func _caught() -> void:
	for it in kitchen.moving_ones():
		if it.kind in LIKES and it.holders.is_empty() and it.inside == null and it.mine() and it.quiet < 0.1 and it.linear_velocity.length_squared() > 2.0:
			for h: Horse in _minds:
				if it.global_position.distance_to(h.mouth()) < 0.34:
					offer(h, it)
					return


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


func _name(h: Horse) -> int:
	return 0 if h == ours else 2 if h == second else 1


func _horse(n: int) -> Horse:
	return ours if n == 0 else second if n == 2 else visit.horse if visit else null


# ------------------------------------------------------------ travelers who come with a horse

func _traveler(n: int) -> Traveler:
	var g := kitchen.get_node_or_null("Guests")
	return g.who.get(n) if g else null


func _visits() -> void:
	var g := kitchen.get_node_or_null("Guests")
	if g and kitchen.host():
		for n: int in g.who:
			if _seen.has(n):
				continue
			_seen[n] = true
			if visit == null and not KitchenComes.led and g.who[n].state == "coming" and (next_look or _luck.randf() < SHARE):
				_all(_bring, [n, next_look if next_look else THEIRS.pick_random()])
				next_look = ""
	if visit == null:
		return
	var t := _traveler(visit.who)
	var was := visit.stage
	if was in ["coming", "here"] and (t == null or t.state == "leaving"):
		goes(visit.horse)
		visit.go()
		visit.horse.low = 0.0
	visit.frame(t)
	if visit.stage == "here" and was == "coming":
		stays(visit.horse)
	elif visit.stage == "over":
		_away()


@rpc("authority", "reliable")
func _bring(n: int, look: String) -> void:
	var t := _traveler(n)
	if t:
		_arrives(n, look)
		visit.come(t)
		_solid()


func _arrives(n: int, look: String) -> void:
	_away()
	var h := Horse.new(n + 1)
	_new(h)
	h.add_to_group("passes")                                 # the gates of the road wait for it, see travelers/guests.gd
	h.dress(look if Horse.LOOKS.has(look) else "grey", ["Collar", "Blanket"])
	visit = Visit.new(h, n, look)
	add_child(visit.rope)


## only once it stands where it belongs: anything solid that jumps there from the middle of the kitchen takes the pot along
func _solid() -> void:
	visit.horse.add_child(HorseBody.new(visit.horse))


func _away() -> void:
	if visit:
		goes(visit.horse)
		_minds.erase(visit.horse)
		visit.horse.queue_free()
		visit.rope.queue_free()
		visit = null


## a friend who comes later finds it where it is
func pack() -> Array:
	return [visit.who, visit.look, visit.stage, visit.horse.position, visit.horse.yaw] if visit and visit.stage != "leaving" else []


func unpack(v: Array) -> void:
	_away()
	if v.is_empty():
		return
	_arrives(v[0], v[1])
	if v[2] == "coming":
		visit.horse.stand_at(v[3], v[4])
		visit.come(_traveler(v[0]), v[3])
	else:
		visit.park()
		stays(visit.horse)
	_solid()


## only who has a thing may give it away
func _his(it: Item) -> bool:
	var from := multiplayer.get_remote_sender_id()
	return it != null and (from == 0 or from == 1 or it.boss == from)


@rpc("any_peer", "reliable")
func _eat(n: int, id: int) -> void:
	var h := _horse(n)
	var it := kitchen.thing(id)
	if h == null or not _his(it):
		return
	var m: Mind = _minds[h]
	var skin := it.skin                                      # into the dark with it
	var at := skin.global_transform
	it.remove_child(skin)
	h.add_child(skin)
	skin.global_transform = at
	skin.material_overlay = null
	kitchen.remove_item(id)
	var t := skin.create_tween().set_parallel()
	t.tween_method(func(k: float) -> void: skin.global_position = at.origin.lerp(h.mouth() + h.global_basis * h.bones.head * Vector3(0, 0.05, 0.10), k), 0.0, 1.0, 0.22)
	t.tween_property(skin, "scale", skin.scale * 0.35, 0.14).set_delay(0.12)
	t.chain().tween_callback(skin.queue_free)
	_hear("snap", at.origin, 0.8)
	m.smell = null
	m.held_out = 0.0
	m.full = 3.0
	h.feel("happy", 3.4)
	h.chew(2.6)
	h.nod()
	h.swish()


@rpc("any_peer", "reliable")
func _refuse(n: int, id: int) -> void:
	var h := _horse(n)
	var it := kitchen.thing(id)
	if h == null or not _his(it):
		return
	var m: Mind = _minds[h]
	m.smell = null
	m.held_out = 0.0
	if it.kind in HATES:
		h.feel("yuck", 2.2)
		h.shake()
		_hear("snort", h.mouth(), 0.9)
	else:                                                    # a pot is no food, but no reason to be rude
		h.feel("calm", 0.5)
	var away := h.global_transform * Vector3(-0.9 if _luck.randf() < 0.5 else 0.9, 1.5, -2.0)
	m.at = func() -> Variant: return away
	m.until = 1.4


# ------------------------------------------------------------ being petted: input/jobs/pet.gd

func stroke(h: Horse) -> void:
	_all(_stroked, [_name(h), kitchen.me()])


@rpc("any_peer", "unreliable")
func _stroked(n: int, who: int) -> void:
	var h := _horse(n)
	if h == null:
		return
	var m: Mind = _minds[h]
	m.alone = 0.0
	m.fond = kitchen.cooks.get(who)
	m.fondness = 4.0
	if h.feels() != "yuck":
		h.feel("happy", 2.6)
	if _luck.randf() < 0.3:
		h.swish()
