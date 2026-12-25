class_name Seafood
extends Node3D
## Fish and shrimp: what the fire does to them, the iron rings beside the camp fire, and what the players tell each other about it.
## A piece of the kitchen, see PARTS in core/kitchen.gd.
##
## Playing together: whoever opens, presses, turns or seasons a fish tells the others what they did. Everybody counts out the cooking
## alike, and every few seconds the host sends each fish that is at a fire as it really is.

const TICK := 0.25                           # so often the fire is asked, seconds
const TRUTH := 4.0                           # and so often the host tells how every hot fish is
const TELL := 0.08
const GETS := 0.80                           # so much of the heat a thick wet fish takes on

## Three places beside the camp fire, at the cook's left, see core/places.gd. An iron ring on a pole stands at each
const PLACES: Array[String] = ["fish_1", "fish_2", "fish_3"]
const NEAR := 0.80                           # how close to the middle of the fire it can stand, and how far away, metres
const FAR := 1.22
const STAND := 0.98
const TALL := 0.41                           # how high the middle of the ring is, along its pole
const RIM := 0.178                           # and how wide the ring, half of it
const LEAN := -0.07                          # it leans to the fire a little, radians
const PEEK := 0.42                           # and back when somebody has it in their hands
const GEAR := "res://seafood/art/gear.glb"
const SHEET := "res://seafood/art/gear.png"

var kitchen: Kitchen
var stands: Array[Stand] = []
var fat := Fat.new()
var sauces := Sauces.new()
var garnish := Garnish.new()
var threads := Threads.new()
var still: Still                 # all of it as one shape, for whoever is far away
var table: LowTable
var _t := 0.0
var _truth := 0.0
var haste := 1.0                             # for tests: the fire works so many times faster
var _told := {}                              # when I last told about what: a name -> seconds


## one ring and what is in it
class Stand:
	var angle := 0.0
	var fish: Carp                           # or null
	var id := -1                             # its number
	var far := STAND                         # metres from the middle of the fire
	var turn := 0.0                          # how the ring is turned round its pole, radians: 0 the inside of the fish looks at the fire, PI its skin
	var shown_far := STAND
	var shown_turn := 0.0
	var peek := 0.0                          # 1: somebody has it in their hands
	var shown_lean := LEAN
	var sink := 0.0                          # burnt through, it slides out of its ring: metres
	var falls := false
	var drip := 0.0

	func out() -> Vector3:
		return Vector3(sin(angle), 0, -cos(angle))

	## the ground under the pole; x runs across, y up the pole, z away from the fire
	func foot(r: float, lean: float) -> Transform3D:
		var o := out()
		var p := Clearing.FIRE + o * r
		p.y = Clearing.high(Vector2(p.x, p.z))
		var y := Vector3.UP * cos(lean) + o * sin(lean)
		var z := o * cos(lean) - Vector3.UP * sin(lean)
		return Transform3D(Basis(y.cross(z), y, z), p)

	## the ring, turned round its pole
	func ring(r: float, about: float, lean: float) -> Transform3D:
		return foot(r, lean) * Transform3D(Basis(Vector3.UP, about), Vector3.ZERO)

	## where the fish is: upright in the ring, its tail down
	func place(r: float, about: float, lean: float) -> Transform3D:
		return ring(r, about, lean) * Transform3D(Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN), Vector3(0, TALL - 0.035 - sink, 0.006))

	func shown() -> Transform3D:
		return ring(shown_far, shown_turn, shown_lean)

	## turned so, the inside of the fish looks at somebody who stands there
	func turned_to(p: Vector3) -> float:
		var to := (p - Clearing.FIRE - out() * far) * Vector3(1, 0, 1)
		var t := (-out()).signed_angle_to(to, Vector3.UP)
		return turn + wrapf(t - turn, -PI, PI)

	## A hand round the rim of the ring, for the left (-1) or the right (1) side of a body. When a side of the ring has gone past the
	## body, the hand takes the other one. An arm that would have to reach through the fish holds the ring at its top instead
	func rim_hold(f: FlatHands, side: float) -> Transform3D:
		var g := shown()
		var mid := Vector3(0, TALL - 0.02, 0.012)
		var s := signf((f.cook.facing().inverse() * g.basis.x).x) * side
		var arm := (g.affine_inverse() * f.cook.shoulder(side) - mid - Vector3(s * RIM, 0, 0)).normalized()
		var up := deg_to_rad(68.0) * smoothstep(0.80, 0.50, absf(arm.z)) * smoothstep(0.05, 0.35, -s * arm.x)
		var on := Vector3(s * cos(up), sin(up), 0)
		return f.cook.hands[0 if side > 0.0 else 1].clasp(g * (mid + on * RIM), g.basis * Vector3(-s * on.y, absf(on.x), 0), 0.011)


func _ready() -> void:
	Acts.bring_sounds("res://seafood/sound/")
	table = LowTable.here()
	kitchen.add_child(table)
	kitchen.tables.append(table)
	sauces.name = "Sauces"
	sauces.kitchen = kitchen
	sauces.sea = self
	garnish.name = "Garnish"
	garnish.kitchen = kitchen
	garnish.sea = self
	threads.name = "Threads"
	threads.kitchen = kitchen
	for a in PLACES:
		var s := Stand.new()
		s.angle = deg_to_rad(Places.FIRE[a][0])
		stands.append(s)
	_build()


## a cart that hasn't got its fish set yet: the low table goes too, everything else is taken away by the kitchen
func _exit_tree() -> void:
	tidy()
	kitchen.tables.erase(table)
	if is_instance_valid(table):
		table.queue_free()


# ------------------------------------------------------------ what stands around

var _rings := MultiMeshInstance3D.new()


func _build() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh("Ring")
	mm.instance_count = stands.size()
	_rings.multimesh = mm
	_rings.material_override = Paint.mat(SHEET)
	_rings.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rings.custom_aabb = AABB(Clearing.FIRE - Vector3(1.6, 0.4, 1.6), Vector3(3.2, 1.4, 3.2))
	add_child(_rings)
	for i in stands.size():
		mm.set_instance_transform(i, stands[i].shown())
	add_child(fat)
	add_child(sauces)
	add_child(garnish)
	add_child(threads)
	still = Still.new()
	still.kitchen = kitchen
	still.paint = Paint.mat(SHEET)
	still.middle = Vector3(table.at.x, table.top, table.at.y)
	add_child(still)


## a cook has moved the low table, see moves/
## the jar with the narrow irons can be moved on the cart's table (moves/on_cart.gd). It is as wide as they lean out of it
func counter_pieces() -> Dictionary:
	return {irons = {at = threads.jar.global_transform, round = 0.088, high = 0.150, body = threads.jar}} if threads.jar else {}


func counter_piece_at(_piece: String, to: Transform3D) -> void:
	threads.jar.global_transform = to


func station_moved(station: String, _by: Transform3D) -> void:
	if station == "low":
		still.middle = Vector3(table.at.x, table.top, table.at.y)


## sauce out of a ladle, see liquid/liquids.gd
func takes_pour(from: Item, place: Vector3, ml: float, hue: Color) -> bool:
	return sauces.takes_pour(from, place, ml, hue)


## Salt or powder falls on a fish, see strew/strew.gd: it stays where it fell. With 0 grams the question is only whether it may
func strewn(on: Item, what: String, grams: float, place: Vector3) -> bool:
	if on is ThinSkewer and threads.has(on) and not Garnish.KINDS.has(what):
		if grams > 0.0:
			threads.season(on, what, grams, place)
		return true
	if Garnish.KINDS.has(what):
		if not garnish.takes(on, what):
			return false
		if grams > 0.0:
			garnish.strewn(on, what, grams, place)
		return true
	var c := on as Carp
	if c == null or not c.opened():
		return false
	if grams <= 0.0:
		return true
	match what:
		"salt":
			strew(c, "salt", place, grams * 1.1, 0.036)
		"turmeric":
			strew(c, "turmeric", place, grams * 4.5, 0.045)
		"lemon":
			pass                                              # it only gets wet, see _squeeze
		_:
			strew(c, "herbs", place, grams * 1.2, 0.040)
	if Morsels.at(kitchen):
		Morsels.at(kitchen).season(c, Flavour.of(what, grams))
	return true


# ------------------------------------------------------------ a lemon

const JUICE := 0.42                         # grams in a millilitre of lemon
const SLICE := 0.2                          # less than this part of a whole one is no piece to squeeze: it goes into the soup as it is


## how much is left in it, grams. What ran out stands in its Morsel (gave), so a cut divides it and a soup doesn't get it twice
func juice(l: Food) -> float:
	if l.lump.volume < Foods.whole(l.kind).volume * SLICE:
		return 0.0
	return l.volume() * 1e6 * JUICE * (1.0 - _gave(l)) if _gave(l) < 0.98 else 0.0


func _gave(l: Food) -> float:
	var m := Morsels.at(kitchen)
	return m.of(l).gave if m else 0.0


## So much runs out of it over there; seen by everybody, tasted once. All that a piece tastes of is in its juice
func squeeze(l: Food, on: Item, at: Vector3, grams: float) -> void:
	grams = minf(grams, juice(l))
	if grams <= 0.0:
		return
	_squeeze(l, at, grams)
	if _friends():
		_say_squeeze.rpc(l.id, at, grams)
	var s := kitchen.get_node_or_null("Strew") as Strew
	if s:
		s._lands(on, "lemon", grams / JUICE, at)


## the emptier, the smaller
func _wrung(l: Food) -> void:
	l.skin.scale = Vector3.ONE * lerpf(1.0, 0.86, _gave(l))


func _squeeze(l: Food, at: Vector3, grams: float) -> void:
	if Morsels.at(kitchen):
		Morsels.at(kitchen).tell(l, {gave = minf(1.0, _gave(l) + grams / maxf(l.volume() * 1e6 * JUICE, 0.1))})
	_wrung(l)
	var c := sauces.under(at)
	if c:
		c.moisten(c.flat_place(at), 0.045)
	var pots := kitchen.get_node_or_null("Liquids") as Liquids
	if pots:
		var from := l.global_transform * l.heart()
		for i in clampi(ceili(grams * 5.0), 1, 6):
			pots.drops.drop(from + (at - from).normalized() * 0.022 + Vector3(randfn(0, 0.007), 0, randfn(0, 0.007)), Vector3((at.x - from.x) * 2.0 + randfn(0, 0.04), randf_range(-0.5, -0.1), (at.z - from.z) * 2.0 + randfn(0, 0.04)), randf_range(0.0022, 0.0038), Color(0.93, 0.87, 0.58))


@rpc("any_peer", "unreliable", "call_remote", 1)
func _say_squeeze(id: int, at: Vector3, grams: float) -> void:
	var l := kitchen.thing(id) as Food
	if l and l.kind == "lemon" and at.is_finite() and is_finite(grams):
		_squeeze(l, at, clampf(grams, 0.0, 3.0))


## those pieces I draw myself where they lie, so the falling ones needn't stay
func keeps(on: Item, what: String) -> bool:
	return garnish.takes(on, what)


static func _mesh(part: String) -> Mesh:
	var m := Paint.part(GEAR, part)
	var out := m.mesh
	m.free()
	return out


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	var smoking := []
	for i in stands.size():
		_keep(stands[i], dt)
		_drip(stands[i], dt, smoking)
		if stands[i].fish or stands[i].peek > 0.0 or stands[i].shown_lean != LEAN:
			_rings.multimesh.set_instance_transform(i, stands[i].shown())
	_keep_lying()
	_sizzle(dt, smoking)
	fat.frame(dt, smoking)
	_t += dt
	if _t >= TICK:
		_warm(_t * haste)
		_t = 0.0
		for it in kitchen.items:                                 # a friend squeezed it, or it was cut since
			if it.kind == "lemon" and _gave(it) > 0.0:
				_wrung(it)
	_truth += dt
	if _truth > TRUTH and kitchen.host():
		_truth = 0.0
		_book()
		if _friends():
			for it in kitchen.items:
				if it is Carp and it.opened() and it.hot > 0.05:
					_say_fish.rpc(it.id, it.state())


## fat gathers at the lower edge and lets go, and what is hot smokes: a little when it cooks, thick and dark when it burns
func _drip(s: Stand, dt: float, smoking: Array) -> void:
	var c := s.fish
	if c == null or c.hot < 0.05:
		return
	var done := c.how_done()
	smoking.append([c.at(0.05, 0.5), 0.07, clampf(c.hot * smoothstep(0.1, 0.5, done) * 0.55 + c.black * 1.2, 0.0, 1.3)])
	s.drip -= dt * c.hot * smoothstep(0.25, 0.8, done) * (1.0 - smoothstep(0.5, 0.9, c.black)) * 2.6
	if s.drip <= 0.0:
		s.drip = randf_range(0.5, 1.5)
		if done > 0.25:
			var side := randf_range(-1.0, 1.0)                   # from its tail, or from the lower edge of its sides
			var p := c.at(1.0 - 0.45 * side * side, 0.5 + 0.5 * side)
			fat.drip(p, Clearing.high(Vector2(p.x, p.z)), Vector2(p.x - Clearing.FIRE.x, p.z - Clearing.FIRE.z).length() < Fat.HOT)


var _crack := 0.0                            # seconds until the skin crackles again

## One hears how it goes: a fish at the fire simmers, one on the embers fries, and its skin crackles once it gets crisp
func _sizzle(dt: float, smoking: Array) -> void:
	for it in kitchen.items:
		var c := it as Carp
		if c == null or not c.opened() or c.hot < 0.04 or c.root != c.id:
			continue
		var done := c.how_done()
		if c == lying:
			var skin := c.mean(c.brown[Carp.SKIN])
			Sfx.hold("fry %d" % c.id, "fish_fry", c.global_position, 0.25 + 0.75 * smoothstep(0.05, 0.4, c.hot), 1.5)
			var burnt := smoothstep(0.75, 1.0, skin)
			smoking.append([c.at(0.2, 0.92), 0.05, 0.25 + 0.9 * burnt])
			smoking.append([c.at(0.8, 0.10), 0.05, 0.20 + 0.7 * burnt])
			_crack -= dt * (0.4 + 1.6 * smoothstep(0.15, 0.5, skin))
			if _crack <= 0.0:
				_crack = randf_range(0.35, 1.3)
				Sfx.play("fish_crisp", c.global_position, randf_range(0.25, 0.75), randf_range(0.9, 1.25))
		else:
			Sfx.hold("fry %d" % c.id, "fish_sizzle", c.global_position, 0.55 * smoothstep(0.10, 0.5, c.hot) * smoothstep(0.10, 0.6, done), 1.0)


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


func _carp(id: int) -> Carp:
	return kitchen.thing(id) as Carp


## true if this may be told again: not more often than TELL
func _again(what: String) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_told.get(what, -9.0)) < TELL:
		return false
	_told[what] = now
	return true


# ------------------------------------------------------------ opening and pressing

func open_to(c: Carp, much: float) -> void:
	c.open_to(much)
	if _friends() and _again("slit"):
		_say_slit.rpc(c.id, much)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _say_slit(id: int, much: float) -> void:
	if _carp(id) and not _carp(id).opened():
		_carp(id).open_to(clampf(much, 0.0, Carp.OPEN))


func press_to(c: Carp, much: float, surely := false) -> void:
	c.pressed = clampf(maxf(c.pressed, much), 0.0, 1.0)
	if not _friends():
		return
	if surely:
		_say_pressed.rpc(c.id, c.pressed)
	elif _again("press"):
		_say_press.rpc(c.id, c.pressed)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _say_press(id: int, much: float) -> void:
	if _carp(id):
		_carp(id).pressed = clampf(maxf(_carp(id).pressed, much), 0.0, 1.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_pressed(id: int, much: float) -> void:
	_say_press(id, much)


# ------------------------------------------------------------ in the ring

## the free ring nearest to a place on the ground, or null
func free_stand(p: Vector3, reach := 0.55) -> Stand:
	var best: Stand = null
	for s in stands:
		if s.fish == null:
			var q := Clearing.FIRE + s.out() * clampf(Vector2(p.x - Clearing.FIRE.x, p.z - Clearing.FIRE.z).length(), NEAR, FAR)
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < reach:
				reach = d
				best = s
	return best


func stand_of(c: Item) -> Stand:
	for s in stands:
		if s.fish == c and c != null:
			return s
	return null


## it slides into its ring
func put_on(c: Carp, s: Stand, far: float, turn: float) -> void:
	_put_on(c, s, far, turn)
	if _friends():
		_say_on.rpc(stands.find(s), c.id, far, turn)


func _put_on(c: Carp, s: Stand, far: float, turn: float) -> void:
	s.fish = c
	s.id = c.id
	s.far = clampf(far, NEAR, FAR)
	s.turn = turn
	s.peek = 0.0
	s.shown_far = s.far
	s.shown_turn = turn
	s.shown_lean = LEAN
	c.shelve(true)
	_keep(s, 0.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_on(n: int, id: int, far: float, turn: float) -> void:
	if n < 0 or n >= stands.size() or _carp(id) == null or not is_finite(far + turn):
		return
	_on_later(n, id, far, turn)


## the news that it was let go of may come a moment later than this
func _on_later(n: int, id: int, far: float, turn: float) -> void:
	for i in 40:
		var c := _carp(id)
		if c == null:
			return
		if c.holders.is_empty():
			_put_on(c, stands[n], far, turn)
			return
		await get_tree().process_frame


# ------------------------------------------------------------ on the embers

var lying: Carp                              # the fish on the raked embers, skin down, or null
var _lies := -1
var _lies_turn := 0.0


static func on_embers(turn: float) -> Transform3D:
	var p := Fire.PATCH
	p.y = Clearing.high(Vector2(p.x, p.z)) + 0.046
	return Transform3D(Basis(Vector3.UP, turn), p)


func lay_on(c: Carp, turn: float) -> void:
	_lay_on(c, turn)
	if _friends():
		_say_lies.rpc(c.id, turn)


func _lay_on(c: Carp, turn: float) -> void:
	lying = c
	_lies = c.id
	_lies_turn = turn
	c.shelve(true)
	c.global_transform = on_embers(turn)
	c.reset_physics_interpolation()
	Sfx.play("fish_crisp", c.global_position, 0.9)
	fat.puff(c.global_position + Vector3.UP * 0.02, 0.16, 0.9, 1.4)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_lies(id: int, turn: float) -> void:
	if _carp(id) == null or not is_finite(turn):
		return
	for i in 40:                                             # the news that it was let go of may come a moment later
		var c := _carp(id)
		if c == null:
			return
		if c.holders.is_empty():
			_lay_on(c, turn)
			return
		await get_tree().process_frame


func _keep_lying() -> void:
	if lying == null:
		return
	if not is_instance_valid(lying) or lying.holders or not lying.shelved:
		lying = null
		_lies = -1
		return
	lying.global_transform = on_embers(_lies_turn)


## closer, farther, or turned round
func tend(s: Stand, far: float, turn: float, peek: float, surely := false) -> void:
	s.far = clampf(far, NEAR, FAR)
	s.turn = turn
	s.peek = peek
	if not _friends():
		return
	if surely:
		_say_tended.rpc(stands.find(s), s.far, s.turn, s.peek)
	elif _again("tend"):
		_say_tend.rpc(stands.find(s), s.far, s.turn, s.peek)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _say_tend(n: int, far: float, turn: float, peek: float) -> void:
	if n >= 0 and n < stands.size() and is_finite(far + turn + peek):
		stands[n].far = clampf(far, NEAR, FAR)
		stands[n].turn = turn
		stands[n].peek = clampf(peek, 0.0, 1.0)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_tended(n: int, far: float, turn: float, peek: float) -> void:
	_say_tend(n, far, turn, peek)


func _keep(s: Stand, dt: float) -> void:
	if s.fish and (not is_instance_valid(s.fish) or not s.fish.shelved or kitchen.thing(s.id) != s.fish):      # somebody took it
		s.fish = null
		s.id = -1
		s.sink = 0.0
		s.falls = false
		s.peek = 0.0
	if s.falls:
		s.sink += dt * lerpf(0.06, 0.55, clampf(s.sink * 5.0, 0.0, 1.0))
		if s.fish == null or s.sink > TALL - 0.13:
			_ash(s)
	var k := 1.0 - exp(-12.0 * dt)
	var far := lerpf(s.shown_far, s.far, k)
	var turn := lerpf(s.shown_turn, s.turn, k)
	var lean := lerpf(s.shown_lean, lerpf(LEAN, PEEK, s.peek), k * 0.7)
	if absf(lean - LEAN) < 0.0005 and s.peek <= 0.0:
		lean = LEAN
	if dt > 0.0 and absf(far - s.shown_far) < 0.00002 and absf(turn - s.shown_turn) < 0.0001 and absf(lean - s.shown_lean) < 0.0001 and not s.falls:
		return
	s.shown_far = far
	s.shown_turn = turn
	s.shown_lean = lean
	if s.fish:
		s.fish.global_transform = s.place(far, turn, lean)
		s.fish.reset_physics_interpolation()
		s.fish.down = _down(s.fish)


## Burnt to coal it doesn't hold any longer: out of the ring and into the ash
func _ash(s: Stand) -> void:
	var c := s.fish
	s.fish = null
	s.id = -1
	s.falls = false
	s.sink = 0.0
	if c == null:
		return
	Sfx.play("ember", c.global_position, 0.9, 0.8)
	Sfx.play("soft", c.global_position, 0.8, 0.7)
	for i in 3:
		fat.puff(c.at(0.2 + 0.3 * i, 0.5), 0.12, 1.2, 1.4)
	if kitchen.host():
		kitchen.vanish(c)


@rpc("authority", "reliable", "call_local", 4)
func _say_falls(n: int) -> void:
	if n >= 0 and n < stands.size() and stands[n].fish:
		stands[n].falls = true


## which way fat runs over its inside, on its picture: u along the fish, v across
func _down(c: Carp) -> Vector2:
	var d := c.global_basis.inverse() * Vector3.DOWN
	var v := Vector2(d.z, d.x)
	return v.normalized() if v.length() > 0.05 else Vector2(0, 1)


# ------------------------------------------------------------ the fire

func _warm(dt: float) -> void:
	for it in kitchen.items:
		if it is Carp and (it.opened()):
			var p: Vector3 = it.global_position
			var up: Vector3 = it.global_basis.y
			if maxf(Heat.at(kitchen, p, up), Heat.at(kitchen, p, -up)) > 0.02:
				it.cook(dt, func(q: Vector3, way: Vector3) -> float: return Heat.at(kitchen, q, way) * GETS)
				it.down = _down(it)
			elif it.hot > 0.0:
				it.hot = move_toward(it.hot, 0.0, dt * 0.3)
	if kitchen.host():
		for n in stands.size():
			if stands[n].fish and not stands[n].falls and stands[n].fish.black > 0.66:
				_say_falls.rpc(n) if _friends() else _say_falls(n)


## what the judges read, see cooking/morsels.gd. Only the host
func _book() -> void:
	var m := Morsels.at(kitchen)
	if m == null:
		return
	for it in kitchen.items:
		if it is Carp and it.opened() and it.hot > 0.02:
			m.tell(it, it.told())


@rpc("authority", "reliable", "call_remote", 4)
func _say_fish(id: int, data: PackedByteArray) -> void:
	if _carp(id):
		_carp(id).unpack(data)


# ------------------------------------------------------------ seasoning

## a brush or a spoon goes over it
func hear_stroke(p: Vector3, wet: bool) -> void:
	Sfx.play("fish_brush", p, 0.35 if wet else 0.18, randf_range(0.92, 1.12))


func strew(c: Carp, what: String, at: Vector3, much: float, r: float) -> void:
	c.strew(what, at, much, r)
	if _friends():
		_say_strew.rpc(c.id, what, c.global_transform.affine_inverse() * at, much, r)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_strew(id: int, what: String, at: Vector3, much: float, r: float) -> void:
	if _carp(id) and what in ["turmeric", "tamarind", "salt", "herbs"] and at.is_finite() and is_finite(much + r):
		_carp(id).strew(what, _carp(id).global_transform * at, clampf(much, 0.0, 1.0), clampf(r, 0.005, 0.2))


# ------------------------------------------------------------ eating together

var _flakes := {}                            # number of the bread or "cook PEER" -> the flake on it, or in that hand


## Somebody takes a bite of it: `p` in metres on the open fish, see Carp.next_bite(). `by`: bread in a hand, and `at`: where on it the flake
## sticks, or `who`: a cook who takes it with the fingers. Everybody sees the hole it leaves.
## For travelers: Seafood.bite(fish, fish.next_bite(hand), 0.03), called by the host; the colour of their flake is fish.flake_colour(p)
func bite(c: Carp, p: Vector2, r := 0.030, by: Item = null, at := Vector3.ZERO, who := 0) -> void:
	_bite(c, p, r, by, at, who)
	if _friends():
		_say_bite.rpc(c.id, p, r, by.id if by else -1, at, who)


func _bite(c: Carp, p: Vector2, r: float, by: Item, at: Vector3, who: int) -> void:
	var hue := c.flake_colour(p)
	Sfx.play("fish_flake", c.global_transform * c.flat_spot(p), 0.8)
	garnish.bitten(c, p, r)
	c.bite(p, r)
	if by == null and not kitchen.cooks.has(who):
		return
	var key: Variant = by.id if by else "cook %d" % who
	_gone(key)
	var m := MeshInstance3D.new()
	m.mesh = _mesh("Flake")
	m.material_override = Paint.mat(SHEET, 0.0, hue)
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var size := Basis.from_scale(Vector3.ONE * r / 0.022)
	if by:
		by.add_child(m)
		var out := (at - by.shapes_middle()).normalized()
		var x := out.cross(Vector3.BACK if absf(out.z) < 0.8 else Vector3.UP).normalized()
		m.transform = Transform3D(Basis(x, out, x.cross(out)) * size, at - out * 0.004)
	else:
		(kitchen.cooks[who] as Cook).hands[0].add_child(m)
		m.transform = Transform3D(Basis(Vector3.RIGHT, 0.5) * size, Vector3(0, -0.052, -0.098))
	_flakes[key] = m


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_bite(id: int, p: Vector2, r: float, by: int, at: Vector3, who: int) -> void:
	if _carp(id) and _carp(id).opened() and p.is_finite() and is_finite(r) and at.is_finite() and at.length() < 0.5:
		_bite(_carp(id), p.clamp(Vector2(-0.2, 0.0), Vector2(0.2, Carp.LONG)), clampf(r, 0.005, 0.06), kitchen.thing(by), at, who)


## and it is gone in a mouth. The same `by` or `who` as before
func swallow(by: Item = null, who := 0) -> void:
	_swallow(by.id if by else -1, who)
	if _friends():
		_say_swallow.rpc(by.id if by else -1, who)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_swallow(by: int, who: int) -> void:
	_swallow(by, who)


func _swallow(by: int, who: int) -> void:
	var key: Variant = by if by >= 0 else "cook %d" % who
	if _flakes.has(key) and is_instance_valid(_flakes[key]):
		Sfx.play("crust" if by >= 0 else "fish_flake", _flakes[key].global_position, 0.45, 0.9)
	_gone(key)


func _gone(key: Variant) -> void:
	if _flakes.has(key) and is_instance_valid(_flakes[key]):
		_flakes[key].queue_free()
	_flakes.erase(key)


## the open fish that lies on this tray, or null
func fish_on(tray: Item) -> Carp:
	for o in kitchen.riders(tray):
		if o is Carp and (o as Carp).opened():
			return o
	return null


## a full iron, for whoever judges it: see cooking/dish.gd
func eats(thing: Item) -> Dictionary:
	return threads.eats(thing) if thing is ThinSkewer else {}


## an empty iron belongs into its jar
func home_for(it: Item, hit: Dictionary) -> Variant:
	return threads.home_for(it, hit)


# ------------------------------------------------------------ friends who come later, and starting over

func pack() -> Array:
	return stands.map(func(s: Stand) -> Array: return [s.id if s.fish else -1, s.far, s.turn]) + [[_lies if lying else -1, 0.0, _lies_turn], threads.pack(), garnish.pack()]


func unpack(w: Array) -> void:
	for n in mini(w.size(), stands.size()):
		stands[n].fish = null
		stands[n].id = -1
		if int(w[n][0]) >= 0:
			_on_later(n, int(w[n][0]), float(w[n][1]), float(w[n][2]))
	if w.size() > stands.size() + 1:
		if int(w[stands.size()][0]) >= 0:
			_say_lies(int(w[stands.size()][0]), float(w[stands.size()][2]))
		garnish.unpack(w[-1])
		if w[-2] is Dictionary:
			threads.unpack(w[-2])


func tidy() -> void:
	garnish.tidy()
	threads.tidy()
	if lying and is_instance_valid(lying):
		lying.shelve(false)
	lying = null
	_lies = -1
	for s in stands:
		if s.fish and is_instance_valid(s.fish):
			s.fish.shelve(false)
		s.fish = null
		s.id = -1
		s.sink = 0.0
		s.falls = false
