class_name Cats
extends Node3D
## Six cats that live round the camp. They come and go as they like: warm themselves at the fire, sit with the travelers, climb the logs,
## watch the water, beg from whoever carries meat, and sleep curled up. Each is a CampCat; here is what they know together.
## Only the host thinks (camp_cat.gd); it tells the others where each one goes.

## body and fur: assets/cat/. voice: how high. long: how big its steps are against a grown cat's. quick: how fast it is beside the others. slow: seconds until it
## believes that a cook has something for it. lazy: 0 to 1. home: where it likes to sleep. likes: more than others do, or less, see CampCat._something_else()
const WHO := {
	Smoke = {body = "cat", fur = "smoke", voice = 0.80, long = 1.0, quick = 1.0, slow = 1.6, lazy = 0.5, home = Vector2(-0.6, 6.7), likes = {warm = 1.8, guest = 1.2}},      # the mother
	Pepper = {body = "cat", fur = "pepper", voice = 0.74, long = 1.0, quick = 1.08, slow = 0.8, lazy = 0.3, home = Vector2(-2.9, 1.3), likes = {roam = 1.8, cook = 1.6, hunt = 2.2, warm = 0.7}},
	Sesame = {body = "cat", fur = "sesame", voice = 0.88, long = 1.0, quick = 0.95, slow = 2.4, lazy = 0.7, home = Vector2(6.1, 1.0), likes = {log = 2.6, water = 1.8, cook = 0.6}},
	Cumin = {body = "peg", fur = "cumin", voice = 0.62, long = 1.0, quick = 0.82, slow = 2.0, lazy = 0.85, home = Vector2(3.6, 6.9), likes = {warm = 2.2, guest = 2.0, nap = 1.6, roam = 0.4, log = 0.3, hunt = 0.0}},      # the old one
	Saffron = {body = "kitten", fur = "saffron", voice = 1.06, long = 0.5, quick = 1.35, slow = 1.0, lazy = 0.45, home = Vector2(-0.6, 6.7), likes = {mother = 3.0, hunt = 2.5, log = 0.0, water = 0.4, roam = 0.6}},
	Ash = {body = "kitten", fur = "ash", voice = 1.16, long = 0.5, quick = 1.35, slow = 1.4, lazy = 0.55, home = Vector2(-0.6, 6.7), likes = {mother = 4.0, hunt = 1.6, log = 0.0, water = 0.4, roam = 0.5}},
}
const KITTENS := ["Saffron", "Ash"]
static var FIRE := Vector2(Clearing.CAMP.x, Clearing.CAMP.z)

var kitchen: Kitchen
var cats: Array[CampCat] = []
var ways: CatWays
var feet: Array = []                             # everybody who walks about: [where, how fast, so far ahead a cat minds them]
var banks: Array[Vector2] = []                   # dry places at the water
var _was := {}                                   # who -> [where a moment ago, how fast, for so long it has been standing]
var _crumbs: Array = []                          # what has been lying on the ground for a while
var _turn := 0
var _spots: Array[Dictionary] = []               # on the logs
var _play := {}                                  # the kittens' game
var _next_game := 30.0
var _shades := MultiMeshInstance3D.new()
var _shaded := [[], [], [], [], [], []]          # how each cat was when its shade was last laid
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ways = CatWays.new(kitchen)
	for n: String in WHO:
		var c := CampCat.new(WHO[n])
		c.name = n
		c.kitchen = kitchen
		c.all = self
		c.ways = ways
		cats.append(c)
		add_child(c)
	_find_banks()
	_find_logs()
	_lay_shades()
	_home()


## their dish on the ground, or null: a kitchen may be without it
func dish() -> CatDish:
	return kitchen.get_node_or_null("CatDish") as CatDish


func leads() -> bool:
	return kitchen.host() or not kitchen.linked()


## at the start: the same for everybody
func _home() -> void:
	_play = {}
	var by_fire := func(degrees: float, far: float) -> Vector2: return FIRE + Vector2(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees))) * far
	for w: Array in [["Smoke", 152.0, 1.72, "loaf"], ["Saffron", 139.0, 1.62, "sit"], ["Ash", 163.0, 1.95, "sleep"], ["Cumin", 199.0, 1.85, "sleep"]]:
		var p: Vector2 = by_fire.call(w[1], w[2])
		cat(w[0]).starts(p, CampCat._towards(p, FIRE) + 0.3, w[3])
	cat("Sesame").starts(_spots[0].at, _spots[0].look, "sit", true)
	cat("Pepper").starts(Vector2(-2.3, 1.2), 0.4, "sit")


func cat(n: String) -> CampCat:
	return get_node(n)


func _physics_process(_dt: float) -> void:
	if leads() and not kitchen.cooks.is_empty():
		ways.look()


func _process(dt: float) -> void:
	_who_looks()
	_move_shades()
	if not leads() or kitchen.cooks.is_empty():
		return
	_who_walks(dt)
	_find_crumbs()
	_games(dt)


## what this player sees of each cat
func _who_looks() -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var from := eye.global_position
	var ahead := -eye.global_basis.z
	for c in cats:
		var to := c.kit.position + Vector3.UP * 0.12 - from
		var far := to.length()
		c.seen(far, far < 1.2 or to.dot(ahead) > far * 0.35)


# ------------------------------------------------------------ what the host's cats know

func _who_walks(dt: float) -> void:
	feet.clear()
	var now := {}
	for c: Cook in kitchen.cooks.values():
		now[c.get_instance_id()] = [c.place, 0.52]
	for t: Node3D in guests(false):
		now[t.get_instance_id()] = [Vector2(t.global_position.x, t.global_position.z), 0.9]
	for id: int in now:
		var p: Vector2 = now[id][0]
		var w: Array = _was.get(id, [p, Vector2.ZERO, 0.0])
		var v: Vector2 = w[1].lerp((p - w[0]) / maxf(dt, 0.001), 1.0 - exp(-12.0 * dt))
		_was[id] = [p, v, w[2] + dt if v.length() < 0.25 else 0.0]
		feet.append([p, v, now[id][1]])
	for part: Node in (get_parent() as Kitchen).who("treads") if get_parent() is Kitchen else []:      # carts that are pushed
		feet.append_array(part.treads())
	for id: int in _was.keys():
		if not now.has(id):
			_was.erase(id)


## for so long this cook has been standing there
func stands(c: Cook) -> float:
	return _was[c.get_instance_id()][2] if _was.has(c.get_instance_id()) else 0.0


## the travelers; `sitting`: only those who sit by the fire
func guests(sitting := true) -> Array:
	var g := kitchen.get_node_or_null("Guests")
	if g == null:
		return []
	return g.who.values().filter(func(t: Variant) -> bool: return is_instance_valid(t) and t.visible and (not sitting or t.sitting > 0.5))


func guest_for(c: CampCat) -> Traveler:
	var many := guests()
	return many[_luck.randi() % many.size()] if many else null


func count(plan: String) -> int:
	return cats.filter(func(c: CampCat) -> bool: return c.plan == plan).size()


func mother(of_: CampCat) -> CampCat:
	return cat("Smoke") if of_.name in KITTENS else null


## a dry place's nearest water, if there is some close by
func water_by(p: Vector2) -> Vector2:
	for r: float in [0.3, 0.55]:
		for i in 12:
			var q := p + Vector2.from_angle(TAU * i / 12.0) * r
			if Clearing.water_at(q) > -INF:
				return p + (q - p) * 1.7 if Clearing.water_at(p + (q - p) * 1.7) > -INF else q
	return Vector2.INF


func _find_banks() -> void:
	for i in ways._land:
		var p := ways.grid.get_point_position(ways._at(i))
		if absf(p.x) < 7.5 and water_by(p) != Vector2.INF:
			banks.append(p)


## on the two logs by the fire, where no traveler sits
func _find_logs() -> void:
	var c := Clearing.camp()
	for n in 2:
		var b: Dictionary = c.bars[n]
		var a := Vector2(b.a[0], b.a[2])
		var e := Vector2(b.b[0], b.b[2])
		var taken: Array = c.seats.filter(func(s: Dictionary) -> bool: return int(s.log) == n).map(func(s: Dictionary) -> float: return Clearing._along(b, Vector2(s.at[0], s.at[2])).x)
		for i in range(1, 20):
			var t := i / 20.0
			var p := a.lerp(e, t)
			var long := a.distance_to(e)
			if minf(t, 1.0 - t) * long < 0.13 or taken.any(func(s: float) -> bool: return absf(s - t) * long < 0.40) or _spots.any(func(s: Dictionary) -> bool: return s.at.distance_to(p) < 0.5):
				continue
			var out := (p - FIRE).normalized()
			var side := (e - a).orthogonal().normalized()
			side *= signf(side.dot(out))
			_spots.append({at = p, look = CampCat._towards(p, FIRE), out = [p + side * 0.52, p - side * 0.52]})


func log_free(s: Dictionary, for_: CampCat) -> bool:
	if kitchen.who("cook_near").any(func(p: Node) -> bool: return p.cook_near(Vector3(s.at.x, 0, s.at.y), 0.40)):      # a cook sits there
		return false
	return cats.all(func(c: CampCat) -> bool: return c == for_ or c.kit.goal().distance_to(s.at) > 0.42)


## a free place on a log, and from where to jump up
func log_for(c: CampCat) -> Dictionary:
	if c.aloft:
		return {}
	var many := _spots.duplicate()
	many.shuffle()
	for s: Dictionary in many:
		if log_free(s, c):
			for p: Vector2 in s.out:
				if ways.clear(p) and ways.way(c.kit.at(), p):
					return {at = s.at, look = s.look + _luck.randf_range(-0.6, 0.6), from = p}
	return {}


# ------------------------------------------------------------ what has been dropped

## a few things in every frame, so everything has its turn within a second
func _find_crumbs() -> void:
	var items := kitchen.items
	for i in mini(6, items.size()):
		_turn = (_turn + 1) % items.size()
		if lies_about(items[_turn]) and items[_turn] not in _crumbs:
			_crumbs.append(items[_turn])
	if _crumbs and not (is_instance_valid(_crumbs[0]) and lies_about(_crumbs[0])):
		_crumbs.pop_front()


## a small tasty thing on the bare ground, and nobody has picked it up again
func lies_about(it: Item) -> bool:
	return it.holders.is_empty() and it.inside == null and it.quiet > 2.5 and cats[0].tasty(it) and cats[0].fits(it) and not (dish() and dish().holds(it)) \
		and it.global_position.y < Clearing.high(Vector2(it.global_position.x, it.global_position.z)) + 0.12


func crumb_for(c: CampCat) -> Item:
	for it: Variant in _crumbs:
		if is_instance_valid(it) and lies_about(it) and it.global_position.distance_to(c.kit.position) < 6.0 \
				and not cats.any(func(o: CampCat) -> bool: return o != c and o.plan == "eat" and o._crumb == it.id):
			return it
	return null


# ------------------------------------------------------------ the kittens chase each other

func _games(dt: float) -> void:
	if _play:
		_goes_on(dt)
		return
	_next_game -= dt
	if _next_game > 0.0:
		return
	var a := cat(KITTENS[0])
	var b := cat(KITTENS[1])
	if a.kit.at().distance_to(b.kit.at()) > 2.6 or not _plays(a) or not _plays(b):
		_next_game = 4.0
		return
	if _luck.randf() < 0.5:
		var c := a
		a = b
		b = c
	_play = {hunter = a, prey = b, left = _luck.randi_range(2, 5), step = "runs", t = 0.0}
	a.plan = "play"
	b.plan = "play"
	a.feel("hunts", 2.0)


func _plays(c: CampCat) -> bool:
	return not c.kit.walking() and c._busy <= 0.0 and c.plan not in ["beg", "dish", "bone"] and (c.kit.pose != "sleep" or c._bored > 20.0) and not c._on.is_valid() and not c._then.is_valid()


## one runs, the other runs after it and leaps; then the other way round
func _goes_on(dt: float) -> void:
	var a: CampCat = _play.hunter
	var b: CampCat = _play.prey
	_play.t += dt
	if a.plan != "play" or b.plan != "play" or a._busy > 0.0 or b._busy > 0.0 or _play.t > 12.0:
		_ends()
		return
	match _play.step:
		"runs":
			var from := a.kit.at()
			var p := b._place(b.kit.at(), 0.7, 1.7, func(q: Vector2) -> float: return -0.5 * q.distance_to(from), 0.2)
			if p == Vector2.INF or not b._walk(p, "idle", CampCat._towards(from, p), CampCat.RUNS):
				_ends()
				return
			_play.step = "after"
			_play.t = 0.0
		"after":
			if _play.t > 0.35:
				var to := b.kit.goal()
				var way := to - a.kit.at()
				if way.length() > 0.6:
					a._walk(to - way.normalized() * 0.45, "idle", CampCat._towards(a.kit.at(), to), CampCat.RUNS)
				_play.step = "leaps"
		"leaps":
			if not a.kit.walking() and not b.kit.walking():
				var to := b.kit.at()
				var from := (a.kit.at() - to).normalized().rotated(_luck.randf_range(-0.6, 0.6)) * 0.17
				var land := Vector2.INF
				for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:      # not into the log behind the other one
					if ways.clear(to + from.rotated(turn)) and is_finite(a._turned(to + from.rotated(turn), 0.0, NAN)):
						land = to + from.rotated(turn)
						break
				if land == Vector2.INF:
					_ends()
					return
				a._tell(a._say_jump, [land, 0.13, "idle", CampCat._towards(land, to), a.kit.position, false])
				a.feel("happy", 2.0)
				_play.step = "lands"
				_play.t = 0.0
		"lands":
			if not a.kit.walking() and _play.t > 1.3:
				b._tell(b._says, ["mew", 1.1])
				_play.left -= 1
				if _play.left <= 0:
					_ends()
					return
				_play.hunter = b
				_play.prey = a
				_play.step = "runs"
				_play.t = 0.0


func _ends() -> void:
	for c: CampCat in [_play.hunter, _play.prey]:
		if c.plan == "play":
			c.plan = ""
			c.stays = _luck.randf_range(6.0, 25.0)
			if not c.kit.walking():
				c.sits_down()
			c._wait("sit")
	_play = {}
	_next_game = _luck.randf_range(25.0, 70.0)


# ------------------------------------------------------------ their shades: soft dark spots under them, all of them one thing to draw

func _lay_shades() -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = PlaneMesh.new()
	(m.mesh as PlaneMesh).size = Vector2.ONE
	m.instance_count = cats.size()
	_shades.multimesh = m
	var s := ShaderMaterial.new()
	s.shader = preload("res://cats/shade.gdshader")
	_shades.material_override = s
	_shades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shades.custom_aabb = AABB(Vector3(-12, -3, -9), Vector3(24, 6, 24))
	add_child(_shades)


func _move_shades() -> void:
	for i in cats.size():
		var k := cats[i].kit
		var now := [k.position, k.way, k.pose, cats[i].visible]
		if now == _shaded[i]:
			continue
		_shaded[i] = now
		var p := k.at()
		var low := cats[i]._ground(p)
		var lies: bool = k.pose in ["loaf", "sleep"]
		var up := clampf((k.position.y - low) * 3.0, 0.0, 0.7)          # smaller under one that leaps
		var wide: float = (0.40 if k.pose == "sleep" else 0.34 if lies else 0.26) * lerpf(0.55, 1.0, cats[i].who.long) * (1.0 - up)
		var long: float = (0.40 if k.pose == "sleep" else 0.44 if lies else 0.56) * lerpf(0.30, 1.0, cats[i].who.long) * (1.0 - up)
		var nx := Clearing.high(p - Vector2(0.15, 0)) - Clearing.high(p + Vector2(0.15, 0))
		var nz := Clearing.high(p - Vector2(0, 0.15)) - Clearing.high(p + Vector2(0, 0.15))
		var y := Vector3.UP if cats[i].aloft else Vector3(nx / 0.3, 1.0, nz / 0.3).normalized()
		var z := (Vector3(sin(k.way), 0, cos(k.way)) - y * y.dot(Vector3(sin(k.way), 0, cos(k.way)))).normalized()
		_shades.multimesh.set_instance_transform(i, Transform3D(Basis(y.cross(z) * wide, y, z * long), Vector3(p.x, low + 0.012, p.y)) if cats[i].visible else Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


# ------------------------------------------------------------ friends who come later, and starting over

func pack() -> Array:
	return cats.map(func(c: CampCat) -> Array: return c.pack())


func unpack(w: Array) -> void:
	for i in mini(w.size(), cats.size()):
		cats[i].unpack(w[i])


func tidy() -> void:
	_say_home()
	if kitchen.linked() and multiplayer.get_peers():
		_say_home.rpc()


@rpc("authority", "reliable")
func _say_home() -> void:
	_home()
