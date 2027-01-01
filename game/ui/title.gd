class_name Title
extends Node3D
## The start of the game: you lean over the travelers' pot at the camp fire, and the words you can choose swim in the soup, rolled out of dough.
## It is the real soup: the pointer stirs it, the letters drift with it and swim home. Two travelers watch what you point at.
## All one sees here is what stands there in every game: the pot (tripod/camp_tripod.gd), the fire, the logs. Whoever sits there stays and is the first guest,
## see Guests.stay(). So nothing may be put up for this picture alone: it would be gone when the cooking starts (Hassan, 2027-01-01).
## Menu (menu.gd) says where the pointer is and asks which word lies there.

const EYE := Vector3(0.0, 1.30, -0.44)    # from the middle of the travelers' fire: you come from the cart, and it is behind you
const LOOK := Vector3(0.0, 0.93, 0.14)
const FOV := 74.0
const SEATS := {1: ["lantern", "sleeper", "door"], 4: ["nest", "wanderer"]}      # who may sit where, so that both can be seen
const MOODS := {"COOK": ["delighted", "delighted"], "TEACH ME": ["delighted", "pleased"], "I CAN COOK": ["unsure", "delighted"], "GO ON": ["delighted", "delighted"], "NEW CART": ["unsure", "delighted"], "OLD CARTS": ["unsure", "waiting"], "JOURNEY": ["delighted", "delighted"], "ENDLESS": ["waiting", "delighted"], "EMPTY CART": ["unsure", "waiting"], "FULL CART": ["delighted", "delighted"], "BACK": ["waiting", "unsure"], "JOIN": ["waiting", "delighted"], "SETTINGS": ["unsure", "waiting"], "QUIT": ["salty", "unsure"]}
const ONLY_HERE := 900000                # numbers of travelers nobody else sees
const FLY := 1.25                        # seconds from the pot to the cook's eyes
const SMILES := 4.0                      # so long their last look at you stays on their faces after that
const STEP := 0.72                       # how much of the letters' own width they stand apart

class Letter:
	var word := 0
	var node: MeshInstance3D
	var home := Vector2.ZERO             # metres from the middle of the pot, x to the right as you see it, y away from you
	var face := 0.0                      # how it is turned at home
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var turn := 0.0
	var turn_v := 0.0
	var rise := 0.0
	var rise_v := 0.0
	var seed_ := 0.0
	var tall := 0.09
	var wide := 0.05


var cam: Camera3D
var kitchen: Kitchen
var on := false
var words: Array[String] = []
var over := ""                           # the word one points at
var still := false                       # a board is up: nothing here answers
var guests := true                       # somebody sits by the fire
var _letters: Array[Letter] = []
var _mats: Array[ShaderMaterial] = []
var _pointer := Vector2.INF              # on the soup, metres as in Letter.home
var _was := Vector2.INF
var _aside := Vector2.ZERO               # the camera gives way to the pointer a little
var _aside_to := Vector2.ZERO
var _in := 0.0
var _t := 0.0
var _own: Brew                           # the soup of the menu,
var _kept: Brew                          # and the one that is really in there
var _flying := 0.0
var _from := Transform3D()
var _to: Camera3D
var _there := Callable()
var _watch: Array[Traveler] = []
var _sat := []                           # everybody who sits there: [seat, kind]
var _mood_t := 0.0
var _said := ""
var _rng := RandomNumberGenerator.new()
var _next: Array[String] = []            # these come up when the ones that are there have gone under
var _sink := 0.0
const SINK := 0.34


func _soup() -> Liquids:
	return kitchen.get_node_or_null("Liquids")


func _pot() -> Item:
	return kitchen.thing(CampTripod.BIG)


# ------------------------------------------------------------ opening and closing

func open(list: Array[String]) -> void:
	on = true
	still = false
	visible = true
	over = ""
	_in = 0.0
	_flying = 0.0
	_pointer = Vector2.INF
	_was = Vector2.INF
	words = list
	_write()
	_fill()
	if guests:
		_seat()
	cam.fov = FOV
	cam.near = 0.05
	_place_camera(0.0)


func close() -> void:
	if not on:
		return
	on = false
	visible = false
	_unfill()
	for l in _letters:
		l.node.queue_free()
	_letters.clear()
	for t in _watch:
		if is_instance_valid(t) and t.state == "waiting":    # in a saved game it may be eating already
			t.see(null)
			t.wait_here()
			t.get_tree().create_timer(SMILES).timeout.connect(_plain.bind(t, t.face.shown))
	_watch.clear()


## the last face they made at the words stays a little, and then they wait as everybody does
static func _plain(t: Variant, was: String) -> void:
	if is_instance_valid(t) and t.state == "waiting" and t.face.shown == was:
		t.face.say("")


## a thinner soup with only some pieces, in the colour of what is really in the pot, so that the letters have room
func _fill() -> void:
	var soup := _soup()
	var pot := _pot()
	if soup == null or pot == null or not soup.brews.has(pot.id):
		return
	_kept = soup.brews[pot.id]
	var what := _kept.parts.duplicate()
	if _kept.amount() < 9000.0:
		what["broth"] = float(what.get("broth", 0.0)) + 16000.0 - _kept.amount()
	for k: String in Bits.KINDS:
		what[k] = {"#carrot": 9, "#potato": 5, "#meat": 4, "#green": 12}[k]
	_own = Brew.new(what, 88.0)
	soup.brews[pot.id] = _own
	soup.really[pot.id] = _kept


func _unfill() -> void:
	var soup := _soup()
	var pot := _pot()
	if _own and soup and pot:
		if soup.brews.get(pot.id) == _own:
			soup.brews[pot.id] = _kept
		soup.really.erase(pot.id)
	_own = null
	_kept = null


## who was there when one stopped cooking, as Guests.pack() tells it: parents before their children
func _from_before() -> Array:
	var w := Saved.read()
	return w.get("whole", {}).get("parts", {}).get("Guests", {}).get("who", []) if w.get("game", "") == Saved.game() else []


## Somebody is always there already: whoever sat there when one stopped, and two who wait for the first soup. They stay when the cooking starts,
## with these numbers, see Guests.unpack()
func _seat() -> void:
	var g: Guests = kitchen.get_node_or_null("Guests")
	_watch.clear()
	_sat.clear()
	if g == null:
		return
	g.early.clear()
	for l: Array in _from_before():
		g.counted(l[0])
		if g.who.has(l[0]) or not l[5] or l[2] in ["free", "leaving", "away"]:
			continue
		if l[17] and g.who.has(l[17][0]):
			_sits(g, g._new_child(l[0], l[17][0], l[9], l[17][1], l[17][2]))
		elif not l[17] and l[1] >= 0 and l[1] < g.seats.size() and _on(g, l[1]) == null:
			_sits(g, g._new(l[0], l[1], l[9]))
	for s: int in SEATS:
		if _on(g, s) == null:
			var kinds: Array = SEATS[s].filter(func(k: String) -> bool: return not g.who.values().any(func(t: Traveler) -> bool: return t.kind == k))
			_sits(g, g._new(g.counted(), s, kinds.pick_random() if kinds else SEATS[s][0]))
	for t: Traveler in g.who.values():
		if t.state != "waiting" or t.sitting < 0.9:
			continue
		g.early[t.number] = true
		if t.seat_no not in SEATS:
			t.wait_here()
			continue
		_sat.append([t.seat_no, t.kind])
		t.new_run()                                          # from now on we say where it looks
		t.lean = Vector3.ZERO
		t.tilt = Vector3.ZERO
		t.hands_free(0.5)
		t.face.say("waiting")
		_watch.append(t)
	_said = ""


func _on(g: Guests, seat: int) -> Traveler:
	for t: Traveler in g.who.values():
		if t.seat_no == seat:
			return t
	return null


func _sits(_g: Guests, t: Traveler) -> void:
	t.skip_to(t.seat_spot.at, t.seat_spot.face, true, "waiting")
	t.state = "waiting"


## another cart was taken out of the old ones: other travelers sit at that one. The slate is still before one's eyes
func sit_anew() -> void:
	var g: Guests = kitchen.get_node_or_null("Guests")
	if not on or not guests or g == null:
		return
	for n: int in g.early.keys():
		if g.who.has(n):
			g._on_gone(n)
	g.early.clear()
	_seat()


## At a friend's cart sit other travelers. Whoever sat here at a place that is free there gets up, nods and goes down the road
func _see_off() -> void:
	var g: Guests = kitchen.get_node_or_null("Guests")
	if _sat.is_empty() or g == null or kitchen.host():
		return
	for s: Array in _sat:
		if _on(g, s[0]) == null:
			var t := g._new(ONLY_HERE + int(s[0]), s[0], s[1])
			t.skip_to(t.seat_spot.at, t.seat_spot.face, true, "delighted")
			t.leave(Paths.way_out())
	_sat.clear()


# ------------------------------------------------------------ the letters

## the words go under, and others come up
func turn_over(list: Array[String]) -> void:
	_next = list
	_sink = SINK
	over = ""
	for l in _letters:
		l.rise_v = -0.25 - _rng.randf() * 0.20
	var top := _top()
	if top:
		Sfx.play("plop", top.global_position, 0.7, 0.75)


## they are on their way down or up: nothing to point at yet
func turning() -> bool:
	return _sink > 0.0


## where each word swims: [middle, size of a letter, how strongly the line is bent round the pot]
func _lines() -> Dictionary:
	if "ENDLESS" in words:
		return {"JOURNEY": [Vector2(-0.004, 0.112), 0.084, 0.0], "ENDLESS": [Vector2(-0.004, -0.034), 0.080, 0.0], "BACK": [Vector2(-0.020, -0.160), 0.058, 0.0]}
	if "TEACH ME" in words:
		return {"TEACH ME": [Vector2(-0.004, 0.104), 0.082, 0.0], "I CAN COOK": [Vector2(-0.004, -0.030), 0.064, 0.0], "BACK": [Vector2(-0.020, -0.160), 0.058, 0.0]}
	if "FULL CART" in words:
		return {"EMPTY CART": [Vector2(-0.004, 0.096), 0.064, 0.0], "FULL CART": [Vector2(-0.004, -0.026), 0.074, 0.0], "BACK": [Vector2(-0.020, -0.160), 0.058, 0.0]}
	if "OLD CARTS" in words:
		return {"GO ON": [Vector2(-0.004, 0.126), 0.098, 0.0], "NEW CART": [Vector2(-0.004, 0.016), 0.066, 0.0], "OLD CARTS": [Vector2(-0.006, -0.080), 0.056, 0.0], "BACK": [Vector2(-0.020, -0.170), 0.049, 0.0]}
	if "NEW CART" in words:
		return {"GO ON": [Vector2(-0.004, 0.100), 0.116, 0.0], "NEW CART": [Vector2(-0.004, -0.044), 0.076, 0.0], "BACK": [Vector2(-0.020, -0.160), 0.058, 0.0]}
	if "QUIT" in words:
		return {"COOK": [Vector2(-0.004, 0.106), 0.122, 0.0], "JOIN": [Vector2(-0.122, -0.030), 0.078, 0.0], "QUIT": [Vector2(0.118, -0.030), 0.078, 0.0], "SETTINGS": [Vector2(-0.030, -0.166), 0.065, 0.30]}
	return {"COOK": [Vector2(-0.004, 0.106), 0.122, 0.0], "JOIN": [Vector2(-0.004, -0.030), 0.088, 0.0], "SETTINGS": [Vector2(-0.030, -0.166), 0.065, 0.30]}


func _write() -> void:
	for l in _letters:
		l.node.queue_free()
	_letters.clear()
	_mats.clear()
	var lines := _lines()
	for i in words.size():
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/letter.gdshader")
		m.set_shader_parameter("skin", preload("res://dough/dough.png"))
		_mats.append(m)
		var line: Array = lines[words[i]]
		var tall: float = line[1]
		var along := 0.0
		var spots := []
		for c in words[i]:
			var w := Letters.wide(c) * tall * STEP
			spots.append(along + w * 0.5)
			along += w + tall * 0.10
		along -= tall * 0.10
		for k in words[i].length():
			if words[i][k] == " ":
				continue
			var l := Letter.new()
			l.word = i
			l.tall = tall
			l.wide = Letters.wide(words[i][k]) * tall * STEP
			l.node = MeshInstance3D.new()
			l.node.mesh = Letters.of(words[i][k])
			l.node.material_override = m
			l.node.layers = 2 | 4                            # as the pieces in the soup, see bits.gd
			l.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			l.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			l.node.top_level = true
			add_child(l.node)
			var x: float = spots[k] - along * 0.5
			var r: float = line[2]
			if r > 0.0:                                      # along the near side of the pot
				var a := x / r
				l.home = Vector2(line[0].x + sin(a) * r, line[0].y + r - cos(a) * r)
				l.face = a
			else:
				l.home = line[0] + Vector2(x, 0)
			l.seed_ = _rng.randf() * TAU
			l.p = l.home + Vector2.from_angle(_rng.randf() * TAU) * 0.03
			l.turn = l.face + _rng.randf_range(-0.5, 0.5)
			_letters.append(l)


# ------------------------------------------------------------ the pointer

## where the pointer is in the small picture, INF: nowhere
func point(at: Vector2) -> void:
	if at == Vector2.INF or not on or still:
		_pointer = Vector2.INF
		_aside_to = Vector2.ZERO
		return
	var room := Vector2(cam.get_viewport().get_visible_rect().size)
	_aside_to = ((at / room) * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
	_pointer = _on_soup(at)


func _on_soup(at: Vector2) -> Vector2:
	var top := _top()
	if top == null:
		return Vector2.INF
	var hit: Variant = Plane(Vector3.UP, top.high).intersects_ray(cam.project_ray_origin(at), cam.project_ray_normal(at))
	if hit == null:
		return Vector2.INF
	return _page(hit, top)


## from the ground plan to the page the words are written on, and back: x to your right, y away from you. You look from the counter to the road
static func _over(p: Vector2) -> Vector2:
	return Vector2(-p.x, p.y)


func _page(p: Vector3, top: Surface) -> Vector2:
	return _over(Vector2(p.x - top.global_position.x, p.z - top.global_position.z))


func _top() -> Surface:
	var soup := _soup()
	var pot := _pot()
	return soup.tops.get(pot.id) if soup and pot else null


## which word lies there, "" for none
func word_at(at: Vector2) -> String:
	if not on or still or _flying > 0.0 or _sink > 0.0:
		return ""
	var p := _on_soup(at)
	if p == Vector2.INF:
		return ""
	var best := ""
	var near := 1.0
	for l in _letters:
		for q: Vector2 in [l.home, l.p]:
			var d := ((p - q) / Vector2(l.wide * 0.5 + 0.012, l.tall * 0.5 + 0.010)).length() / 1.25
			if d < near:
				near = d
				best = words[l.word]
	if best == "":                                           # between two letters, and between two words that belong together
		for i in _letters.size() - 1:
			var a := _letters[i]
			var b := _letters[i + 1]
			if a.word == b.word and Geometry2D.get_closest_point_to_segment(p, a.p, b.p).distance_to(p) < a.tall * 0.5:
				return words[a.word]
	return best


## the pointer has found a word: it comes up, and one hears the soup let go of it
func lift(_word: String) -> void:
	var top := _top()
	if top and not still:
		Sfx.play("drip", top.global_position, 0.5, 0.8)


## the pot answers: the word goes under with a plop
func dunk(word: String) -> void:
	var top := _top()
	for l in _letters:
		if words[l.word] == word:
			l.rise_v = -0.42
			if top:
				top.ring(_over(l.p) / top.wide, 0.05)
	if top:
		Sfx.play("plop", top.global_position, 1.0, 0.9)
	var pot := _pot()
	if pot is Hung:
		pot.nudge(Vector2(0.0, 0.03))


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if not on:
		return
	dt = minf(dt, 0.05)
	_t += dt
	_in = minf(_in + dt / 1.6, 1.0)
	_place_camera(dt)
	if _sink > 0.0:
		_sink -= dt
		if _sink <= 0.0:
			words = _next
			_write()
			for l in _letters:
				l.rise = -0.03 - _rng.randf() * 0.06             # not all at once
			var top := _top()
			if top:
				Sfx.play("drip", top.global_position, 0.7, 0.7)
				top.ring(Vector2.ZERO, 0.05)
	_swim(dt)
	if _flying > 0.0:
		_see_off()
	_react(dt)
	Sfx.hold("fire", "fire", Clearing.CAMP + Vector3(0, 0.3, 0), 0.8, 2.6)
	Sfx.hold("wind", "wind", cam.global_position + Vector3(0, 1.5, 0), 0.8)


func _place_camera(dt: float) -> void:
	_aside = _aside.lerp(_aside_to, 1.0 - exp(-3.0 * dt))
	var e := 1.0 - pow(1.0 - _in, 3.0)                       # it comes down to the pot
	var eye := Clearing.CAMP + EYE + Vector3(-_aside.x * 0.035 + sin(_t * 0.31) * 0.012, -_aside.y * 0.018 + sin(_t * 0.43) * 0.008, 0.0) + Vector3(0.0, 0.16, -0.20) * (1.0 - e)
	var at := Clearing.CAMP + LOOK + Vector3(-_aside.x * 0.050, -_aside.y * 0.020, 0.0)
	var here := Transform3D(Basis(), eye).looking_at(at)
	if _flying > 0.0:
		_flying = maxf(_flying - dt, 0.0)
		var k := 1.0 - _flying / FLY
		k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
		if is_instance_valid(_to):
			var there := _to.global_transform
			here = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), k)), _from.origin.lerp(there.origin, k) + Vector3.UP * 0.16 * sin(PI * k))
			cam.fov = lerpf(FOV, _to.fov, k)
		if _flying == 0.0:
			var done := _there
			_there = Callable()
			close()
			if done.is_valid():
				done.call()
			return
	cam.global_transform = here


## up from the pot and into the eyes of the cook behind the counter
func fly(to: Camera3D, there: Callable) -> void:
	_from = cam.global_transform
	_to = to
	_there = there
	_flying = FLY
	still = true


func flying() -> bool:
	return _flying > 0.0


func _swim(dt: float) -> void:
	var top := _top()
	if top == null or top.flow == null:
		return
	var f := top.flow
	var w := maxf(top.wide, 0.05)
	# the pointer is a spoon
	var stirs := _pointer != Vector2.INF and _pointer.length() < w * 0.95 and not still
	if stirs and _was != Vector2.INF and dt > 0.0:
		var go := (_pointer - _was) / dt
		if go.length() > 0.02:
			f.push(_over(_pointer) / w, _over(go) / w * 0.55, dt)
			Sfx.hold("menu stir", "stir", top.global_position, clampf(go.length() * 0.8, 0.0, 0.55))
		else:
			f.leave()
	elif _was != Vector2.INF:
		f.leave()
	_was = _pointer if stirs else Vector2.INF
	for m in _mats:
		m.set_shader_parameter("level", top.high)
		m.set_shader_parameter("broth", Vector3(f.shown.r, f.shown.g, f.shown.b))
	for l in _letters:
		var mine := words[l.word] == over and not still
		var pull := 26.0 if mine else 9.0
		var q := _over(l.p) / w
		var with := _over(f.at(q, true, 0.35) * w).limit_length(0.16)
		var off := l.home - l.p
		pull *= 1.0 + pow(off.length() / 0.022, 2.0)          # the farther from home, the more it wants back: one can always read it
		l.v += (off * pull + (with * (0.35 if mine else 0.85) - l.v) * 5.0) * dt
		l.p += l.v * dt
		if l.p.length() > w - l.tall * 0.45:
			l.p = l.p.limit_length(w - l.tall * 0.45)
		var wants := l.face + 0.05 * sin(_t * 0.9 + l.seed_)
		l.turn_v += (wrapf(wants - l.turn, -PI, PI) * minf(pull, 40.0) - l.turn_v * 4.5 + with.x * with.y * 60.0 * (0.0 if mine else 1.0) + (with.x - l.v.x) * 8.0) * dt
		l.turn = clampf(l.turn + l.turn_v * dt, l.face - 0.7, l.face + 0.7)
		var up := -0.09 if _sink > 0.0 else 0.016 if mine else (-0.0012 if over else 0.0)      # the others duck a little
		l.rise_v += ((up - l.rise) * 130.0 - l.rise_v * 11.0) * dt
		l.rise += l.rise_v * dt
		var thick := Letters.R * l.tall * 0.72
		var y := top.high + top.high_at(q, f) * w + thick * 0.76 + l.rise + sin(_t * 1.7 + l.seed_) * 0.0008
		var tip := clampf(l.rise / 0.016, 0.0, 1.2) * 0.42      # it lifts its top towards you
		var flat := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)      # the page: x to your right, y away from you, z up
		var b := Basis(Vector3.RIGHT, -tip) * Basis(Vector3.UP, l.turn) * flat
		b = Basis(Vector3.RIGHT, 0.05 * sin(_t * 1.3 + l.seed_ * 2.0)) * Basis(Vector3.BACK, 0.05 * sin(_t * 1.1 + l.seed_)) * b
		var wide_ := l.tall * STEP
		l.node.global_transform = Transform3D(b * Basis.from_scale(Vector3(wide_, l.tall, l.tall)), Vector3(top.global_position.x - l.p.x, y + tip * l.tall * 0.2, top.global_position.z + l.p.y))
	for i in _mats.size():
		var lit: float = _mats[i].get_shader_parameter("lit") if _mats[i].get_shader_parameter("lit") != null else 0.0
		_mats[i].set_shader_parameter("lit", move_toward(lit, 1.0 if words[i] == over and not still else 0.0, dt * 6.0))
	_make_room(w)


## the pieces of food give way to the letters
func _make_room(w: float) -> void:
	var soup := _soup()
	for b: Bits.Bit in soup.bits._in.get(_pot().id, []):
		var q := _over(b.p) * w
		for l in _letters:
			var d: Vector2 = q - l.p
			var room: float = l.tall * 0.50 + b.size
			var far := d.length()
			if far < room:
				b.p += _over(d) / maxf(far, 0.001) * (room - far) / w * 0.25


# ------------------------------------------------------------ who sits there

func _react(dt: float) -> void:
	_mood_t += dt
	for i in range(_watch.size() - 1, -1, -1):
		if not is_instance_valid(_watch[i]) or _watch[i].state != "waiting":
			_watch.remove_at(i)
	var say := over if not still else ""
	if say != _said:
		_said = say
		_mood_t = 0.0
		for i in _watch.size():
			_watch[i].face.say(MOODS[say][i % 2] if MOODS.has(say) else "waiting")
			_watch[i].shrug = Vector2(0.05, 0.05) if say in ["COOK", "GO ON", "NEW CART", "FULL CART", "JOURNEY", "TEACH ME"] else Vector2.ZERO
	for i in _watch.size():
		var t := _watch[i]
		var other := _watch[1 - i] if _watch.size() == 2 else null
		match _said:
			"COOK", "GO ON", "FULL CART", "JOURNEY", "TEACH ME":                                 # food!
				t.see(cam.global_position)
				t.lean = Vector3(0.06, 0, 0.10 * sin(_mood_t * 9.0 + i * 1.5))
				t.tilt = Vector3(0.05, 0, -0.20 * sin(_mood_t * 9.0 + i * 1.5))
			"JOIN", "NEW CART", "EMPTY CART", "ENDLESS", "I CAN COOK":                              # we know each other
				t.see(other.global_position + Vector3(0, 0.95, 0) if other else cam.global_position)
				t.lean = Vector3(0.05, 0, 0)
				t.tilt = Vector3(0.02, 0, 0.10 * sin(_mood_t * 3.0))
			"SETTINGS", "OLD CARTS":
				t.see(_in_world(_pointer))
				t.lean = Vector3.ZERO
				t.tilt = Vector3(0, 0, 0.28 if i == 0 else -0.28)
			"QUIT":                                          # already?
				t.see(cam.global_position)
				t.lean = Vector3(0.16, 0, 0)
				t.tilt = Vector3(-0.10, 0.22 * sin(minf(_mood_t, 1.4) * 9.0), 0.05)
			_:
				var turn := fmod(_t * 0.11 + i * 0.5, 1.0)
				t.lean = Vector3(0.05, 0, 0)
				t.tilt = Vector3.ZERO
				if _pointer != Vector2.INF and _pointer.length() < 0.6:
					t.see(_in_world(_pointer))
				elif turn < 0.45:
					t.see(Clearing.CAMP + Vector3(0, 0.9, 0))
				elif turn < 0.7:
					t.see(cam.global_position)
				else:
					t.see(null)
					t.tilt = Vector3(-0.25, 0, 0.06)


func _in_world(p: Vector2) -> Vector3:
	if p == Vector2.INF:
		return Clearing.CAMP + Vector3(0, 0.9, 0)
	return Clearing.CAMP + Vector3(-p.x, 0.85, p.y)
