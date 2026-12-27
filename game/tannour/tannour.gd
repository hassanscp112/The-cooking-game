class_name Tannour
extends Node3D
## The tannour: a clay jar as high as your waist, open at the top, with embers glowing at its bottom. Flat dough is stretched over a round cushion and
## slapped against the hot wall inside. It sticks there, blisters, blows up, and is peeled off with the hook or with the hand. Left too long it lets go
## and falls into the embers.
##
## Who does what: cushion.gd and hook.gd are the two tools and know what they carry, the bread is dough/flatbread.gd (`cling` gives it the shape of the
## cushion and of the wall), the hand's motions are input/jobs/tannour_*.gd. Every device bakes for itself, the host's crust counts.
## The jar's own space: zero is the ground in its middle, +Z looks to the cook. A place on the wall is an angle (0 is the far side) and a height.

const MODEL := "res://tannour/tannour.glb"
const FLOOR := 0.08                          # the same numbers as in tools/art/tannour.py
const TOP := 0.82
const IN := Vector2(0.17, 0.275)             # how wide it is inside, at the floor and at the rim
const OUT := 0.38
const PEGS := [-58.0, 58.0]                  # degrees from +Z: the hook's, the cushion's
const PEG_HIGH := 0.684                      # their upper side there
const PEG_OUT := 0.405
const OPENS := (IN.y - IN.x) / (TOP - FLOOR)
const CUSHION := 39855                       # numbers, see README.md in game/
const HOOK := 39856
const REACH := 1.75                          # radians to both sides of the far wall: as far round as one gets
const LOW := 0.36                            # a bread's middle, between these two
const HIGH := 0.60
const APART := 0.90                          # of the two half widths: so close two breads may be, they touch then
const HOLDS := Vector2(6.0, 62.0)            # seconds it stays on the wall: hardly touched, and slapped on with a will
const LETS_GO := 0.7                         # seconds from its first loose corner until it lies in the embers
const BEAT := 0.2
const GOLDEN := 0.98                         # so much more of the heat gets between the blisters than on an iron
const TELL := 4.0
const ASHES := 0.205                         # so high it lies on them

class Stuck:
	var bread: Flatbread
	var at := 0.0                            # angle
	var high := 0.5
	var tilt := 0.0                          # it hangs crooked
	var good := 1.0                          # how well it sticks, 0 to 1
	var secs := 0.0
	var falls := -1.0                        # seconds since it let go, -1: it sticks
	var tell := 0.0
	var from := Transform3D()                # where it was when it hit the wall
	var way := 0.0                           # which way it falls

static var haste := 1.0

var kitchen: Kitchen
var hearth: Hearth
var hot := 0.8                               # what the clay has stored, 0 to 1
var on: Array[Stuck] = []
var cushion: TannourCushion
var hook: TannourHook
var body := StaticBody3D.new()
var _clay := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _block := Vector3.ZERO
var _t := 0.0
var _beat := 0.0
var _steam := Wisps.new()
var _smoke := Wisps.new()


static func at(k: Kitchen) -> Tannour:
	return k.get_node_or_null("Tannour") as Tannour if is_instance_valid(k) else null


func _ready() -> void:
	transform = Places.at("tannour")
	Stations.bring_post(kitchen)
	_clay.shader = preload("res://tannour/clay.gdshader")
	_clay.set_shader_parameter("paint", preload("res://tannour/clay.png"))
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night:
			n.night.lit(_clay)
	var jar := Paint.part(MODEL, "Jar")
	jar.material_override = _clay
	jar.layers = 2
	jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jar.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(jar)
	hearth = Fire.light(kitchen, "tannour", self, Transform3D(Basis(), Vector3(0, FLOOR, 0)))
	hearth.well = TOP - FLOOR
	hearth.housed = true
	_light.light_color = Color("ff8a3c")                      # on the breads, on what goes in there, and up into the cook's hood
	_light.omni_range = 1.25
	_light.omni_attenuation = 1.1
	_light.light_cull_mask = 1
	_light.position = Vector3(0, 0.22, 0.03)
	add_child(_light)
	_block = Vector3(position.x, position.z, OUT + 0.16)        # so that a cook's belly isn't in it
	kitchen.blocks.append(_block)
	body.collision_layer = 1
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = jar.mesh.create_trimesh_shape()
	(c.shape as ConcavePolygonShape3D).backface_collision = true
	body.add_child(c)
	add_child(body)
	cushion = kitchen.make("tannour_cushion", CUSHION, _peg(1)) as TannourCushion
	hook = kitchen.make("tannour_hook", HOOK, _peg(0)) as TannourHook
	for it: Item in [cushion, hook]:
		it.shelve(true)
	add_child(_steam)
	var m: ShaderMaterial = _smoke.material_override
	m.shader = preload("res://pan/smoke.gdshader")
	m.set_shader_parameter("lamp", Color(0.50, 0.53, 0.58))
	add_child(_smoke)


## a cook has moved it, see moves/
func station_moved(station: String, _by: Transform3D) -> void:
	if station == "tannour":
		_block = Vector3(position.x, position.z, OUT)


func _exit_tree() -> void:
	if is_instance_valid(kitchen):
		kitchen.blocks.erase(_block)
	for s in on:
		if is_instance_valid(s.bread) and s.bread.shelved:
			s.bread.cling(0.0, 0.0)
			s.bread.shelve(false)
	on.clear()


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ---------------------------------------------------------------- places

## how one of the two tools hangs at its peg, in the world: the cushion by its loop, the round side to the clay, and the hook by its bend
func _peg(n: int) -> Transform3D:
	var a := deg_to_rad(PEGS[n])
	var out := Vector3(sin(a), 0, cos(a))
	if n == 1:
		return global_transform * Transform3D(Basis(out.cross(Vector3.UP), out, Vector3.UP), out * 0.481 + Vector3.UP * 0.532)
	var b := Basis(out, Vector3.DOWN.cross(out), Vector3.DOWN)
	return global_transform * Transform3D(b, out * PEG_OUT + Vector3.UP * (PEG_HIGH - 0.497) - b.y * 0.023)


static func round_at(high: float) -> float:
	return lerpf(IN.x, IN.y, (high - FLOOR) / (TOP - FLOOR))


## A bread that sticks there: +Y looks into the jar, -Z up along the wall. `off`: so far away from the clay. In the jar's own space
static func on_wall(angle: float, high: float, tilt := 0.0, off := 0.0) -> Transform3D:
	var out := Vector3(sin(angle), 0, -cos(angle))
	var y := (Vector3.UP * OPENS - out).normalized()
	var z := -(Vector3.UP + out * OPENS).normalized()
	return Transform3D(Basis(y.cross(z), y, z) * Basis(Vector3.UP, tilt), out * round_at(high) + Vector3.UP * high + y * off)


## which place on the wall somebody points at, in the world: [angle, height], or [] if the pointer is not in the jar
func pointed(hit: Dictionary, head: Vector3) -> Array:
	if hit.is_empty() or hit.collider != body and not (hit.collider is Flatbread and _of(hit.collider)):
		return []
	var p := to_local(hit.position)
	var r := Vector2(p.x, p.z).length()
	if r > IN.y + 0.045 or p.y > TOP + 0.03 or p.y < FLOOR - 0.03:
		return []
	if r > round_at(p.y) + 0.03 or p.y > TOP - 0.03 and p.z > 0.0:   # the rim: what one would see behind it
		var way := (p - to_local(head)).normalized() * 0.01
		var in_ := false
		for i in 90:
			p += way
			var wide := Vector2(p.x, p.z).length() - round_at(p.y)
			if p.y < FLOOR + 0.05 or in_ and wide > 0.0:
				break
			in_ = in_ or wide < -0.01 and p.y < TOP
		if not in_:
			return []
	return [atan2(p.x, -p.z), p.y]


## looks somebody at the jar at all, its outside too?
func meant(hit: Dictionary) -> bool:
	return not hit.is_empty() and (hit.collider == body or hit.collider is Flatbread and _of(hit.collider) != null)


func _of(b: Item) -> Stuck:
	for s in on:
		if s.bread == b:
			return s
	return null


## the bread that sticks at this place on the wall
func bread_at(place: Array) -> Stuck:
	var best: Stuck = null
	var least := 0.05
	for s in on:
		if not is_instance_valid(s.bread) or s.falls >= 0.0 and s.falls < LETS_GO:
			continue
		var d := Vector2(wrapf(place[0] - s.at, -PI, PI) * round_at(s.high), place[1] - s.high) if s.falls < 0.0 else Vector2(0.0, place[1] - 0.22)
		var far := d.length() - maxf(s.bread.half.x, s.bread.half.y)
		if s.falls >= 0.0:
			far = d.y                                        # anywhere low down in there
		if far < least:
			least = far
			best = s
	return best


## the free place nearest to that one for a bread so wide, or [] when the wall is full
func free_at(place: Array, wide: float) -> Array:
	var h := clampf(place[1], LOW, HIGH)
	var need := func(s: Stuck) -> float: return (wide + s.bread.half.x) * APART / round_at((h + s.high) * 0.5)
	var best := []
	var least := INF
	var tries := [place[0], 0.0]
	for s in on:
		if is_instance_valid(s.bread) and s.falls < 0.0:
			tries.append_array([s.at + need.call(s) + 0.001, s.at - need.call(s) - 0.001])
	for a: float in tries:
		a = clampf(wrapf(a, -PI, PI), -REACH, REACH)
		var ok := true
		for s in on:
			if is_instance_valid(s.bread) and s.falls < 0.0 and absf(a - s.at) < need.call(s):
				ok = false
		if ok and absf(a - place[0]) < least:
			least = absf(a - place[0])
			best = [a, h]
	return best


# ---------------------------------------------------------------- how hot it is

## the clay inside at this height
func clay(high: float) -> float:
	return clampf(hot * lerpf(0.75, 0.63, clampf((high - 0.2) / 0.5, 0.0, 1.0)), 0.0, 1.0)


## what comes up from the embers and the flames, for something that looks that way (own space)
func _glow(p: Vector3, facing: Vector3) -> float:
	var to := Vector3(0, 0.12, 0) - p
	return (hearth.flame * 0.35 + hearth.embers * 0.45) * Heat.seen(facing, to) * 0.10 / (0.10 + maxf(0.0, to.length_squared() - 0.02))


## for whatever anybody holds in there or over it, see cooking/heat.gd. A bread on the wall is my own business
func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	var p := to_local(place)
	var r := Vector2(p.x, p.z).length()
	if p.y < FLOOR - 0.02 or p.y > TOP + 0.35 or r > IN.y + 0.02:
		return 0.0
	var look := global_basis.inverse() * facing
	var up := smoothstep(TOP + 0.35, TOP - 0.05, p.y)
	return clampf((clay(p.y) * 0.75 + _glow(p, look)) * up, 0.0, 1.0)


# ---------------------------------------------------------------- on the cushion, on the wall, and off again. Everybody hears of it

## this dough lies on the cushion from now on, as the bread it is to become
func take_up(d: Dough, c: TannourCushion) -> void:
	var was := Breads.as_bread(d)
	var id := kitchen.new_id()
	if _friends():
		_hear_up.rpc(d.id, id, c.id, was)
	_take_up(d, id, c, was)
	kitchen.claim(c.bread)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_up(dough: int, id: int, c: int, was: Dictionary) -> void:
	if kitchen.thing(dough) is Dough and kitchen.thing(c) is TannourCushion and kitchen.thing(id) == null and was.get("rim") is PackedByteArray and was.rim.size() == 72:
		_take_up(kitchen.thing(dough), id, kitchen.thing(c), was)
		kitchen.thing(id).set_boss(multiplayer.get_remote_sender_id())


func _take_up(d: Dough, id: int, c: TannourCushion, was: Dictionary) -> void:
	var at_ := d.global_transform.orthonormalized()
	kitchen.remove_item(d.id)
	var b := kitchen.make("flatbread", id, at_) as Flatbread
	b.becomes(was)
	c.lay(b)


## a sheet that is a raw bread already
func take_sheet(b: Flatbread, c: TannourCushion) -> void:
	if _friends():
		_hear_sheet.rpc(b.id, c.id)
	c.lay(b)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_sheet(id: int, c: int) -> void:
	if kitchen.thing(id) is Flatbread and kitchen.thing(c) is TannourCushion:
		kitchen.thing(c).lay(kitchen.thing(id))


## the cushion hits the wall
func slap(c: TannourCushion, angle: float, high: float, tilt: float, good: float) -> void:
	var w := [snappedf(angle, 0.001), snappedf(high, 0.001), snappedf(tilt, 0.001), snappedf(good, 0.01)]
	var id := c.bread.id
	if _friends():
		_hear_slap.rpc(c.id, id, w)
	_slap(c, id, w)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_slap(c: int, id: int, w: Array) -> void:
	if kitchen.thing(c) is TannourCushion and kitchen.thing(id) is Flatbread and w.size() == 4 and w.all(func(f: Variant) -> bool: return f is float and is_finite(f)):
		_slap(kitchen.thing(c), id, [clampf(w[0], -PI, PI), clampf(w[1], 0.2, 0.7), clampf(w[2], -1.0, 1.0), clampf(w[3], 0.0, 1.0)])


func _slap(c: TannourCushion, id: int, w: Array) -> void:
	c.lose()
	_stick(id, w)


## a dough, or a raw sheet, out of a bare hand: input/jobs/bake_on_wall.gd
func by_hand(it: Item, angle: float, high: float, good: float) -> void:
	var w := [snappedf(angle, 0.001), snappedf(high, 0.001), 0.0, snappedf(good, 0.01)]
	var was := Breads.as_bread(it) if it is Dough else {}
	var id := kitchen.new_id() if it is Dough else it.id
	if _friends():
		_hear_hand.rpc(it.id, id, was, w)
	_by_hand(it, id, was, w)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_hand(it: int, id: int, was: Dictionary, w: Array) -> void:
	var o := kitchen.thing(it)
	if w.size() != 4 or not w.all(func(f: Variant) -> bool: return f is float and is_finite(f)):
		return
	if o is Flatbread and it == id or o is Dough and kitchen.thing(id) == null and was.get("rim") is PackedByteArray and was.rim.size() == 72:
		_by_hand(o, id, was, [clampf(w[0], -PI, PI), clampf(w[1], 0.2, 0.7), clampf(w[2], -1.0, 1.0), clampf(w[3], 0.0, 1.0)])


func _by_hand(it: Item, id: int, was: Dictionary, w: Array) -> void:
	if it is Dough:
		var at_ := it.global_transform.orthonormalized()
		kitchen.remove_item(it.id)
		(kitchen.make("flatbread", id, at_) as Flatbread).becomes(was)
	_stick(id, w)


## this bread hangs on the wall from now on
func _stick(id: int, w: Array) -> void:
	var b := kitchen.thing(id) as Flatbread
	if b == null or _of(b):
		return
	var s := Stuck.new()
	s.bread = b
	s.at = w[0]
	s.high = w[1]
	s.tilt = w[2]
	s.good = w[3]
	s.way = signf(w[2]) if w[2] else 1.0
	s.from = global_transform.affine_inverse() * b.global_transform
	on.append(s)
	b.ride(null)
	b.set_boss(1)
	b.shelve(true)
	b.baked_in = "tannour"
	b.cling(0.0, 1.0, round_at(s.high), OPENS, s.tilt)
	_put(s)
	var p := b.global_position
	Sfx.play("flop", p, lerpf(0.4, 1.0, s.good), lerpf(0.85, 1.1, s.good))
	if s.good > 0.5:
		Sfx.play("sear", p, 0.3, 1.25)


## somebody's hand or hook has it
func peel(b: Flatbread) -> void:
	if _friends():
		_hear_peel.rpc(b.id)
	_peel(b.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_peel(id: int) -> void:
	_peel(id)


func _peel(id: int) -> void:
	for s in on.duplicate():
		if is_instance_valid(s.bread) and s.bread.id == id:
			on.erase(s)
			s.bread.blows = 0.0
			s.bread.cling(0.0, 0.0)
			if s.bread.turning > 0.0:
				s.bread.turn_over(s.bread.way, false)
			s.bread.shelve(false)
			if kitchen.host():
				_breads()._say_baked(s.bread)


## it hangs over the hook now
func hook_up(b: Flatbread, h: TannourHook) -> void:
	kitchen.claim(b)
	if _friends():
		_hear_hook.rpc(b.id, h.id)
	h.lay(b)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_hook(id: int, h: int) -> void:
	if kitchen.thing(id) is Flatbread and kitchen.thing(h) is TannourHook:
		kitchen.thing(h).lay(kitchen.thing(id))


## all that hangs over the hook comes off it and lies in a pile there
func pile_up(h: TannourHook, at_: Vector3, yaw: float) -> void:
	if _friends():
		_hear_pile.rpc(h.id)
	h.pile(at_, yaw)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_pile(h: int) -> void:
	if kitchen.thing(h) is TannourHook:
		kitchen.thing(h).lose()


@rpc("authority", "reliable", "call_remote", 4)
func _say_falls(id: int) -> void:
	for s in on:
		if is_instance_valid(s.bread) and s.bread.id == id and s.falls < 0.0:
			_falls(s)


func _falls(s: Stuck) -> void:
	s.falls = 0.0
	s.bread.blows = 0.0
	Sfx.play("dough_pull", s.bread.global_position, 0.4, 0.8)


func _breads() -> Breads:
	return kitchen.get_node_or_null("Bakery/Breads") as Breads


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	_t += dt
	var fire := clampf((hearth.flame * 0.55 + hearth.embers * 0.45 - 0.30) / 0.70, 0.0, 1.0)
	hot = move_toward(hot, lerpf(0.62, 1.0, fire), dt * haste * 0.006)
	var f := 0.88 + 0.08 * sin(_t * 7.0) + 0.06 * sin(_t * 17.0)
	_light.light_energy = (0.35 * hot + 0.25 * hearth.embers + 0.55 * hearth.flame) * f
	_clay.set_shader_parameter("hot", clampf((hot - 0.55) / 0.45, 0.0, 1.0))
	_clay.set_shader_parameter("power", Vector2(hearth.flame, hearth.embers))
	for s in on.duplicate():
		if not is_instance_valid(s.bread) or s.bread.holders or s.bread.inside or s.bread.carrier:       # somebody has it, however they did it
			if is_instance_valid(s.bread):
				s.bread.cling(0.0, 0.0)
				s.bread.blows = 0.0
			on.erase(s)
			continue
		s.secs += dt * haste
		if s.falls >= 0.0:
			s.falls += dt
		elif kitchen.host() and s.bread.turning < 0.02 and s.secs > lerpf(HOLDS.x, HOLDS.y, s.good):
			if _friends():
				_say_falls.rpc(s.bread.id)
			_falls(s)
		_put(s)
	for it: Variant in [cushion, hook]:                      # put back at its peg
		if is_instance_valid(it) and not it.shelved and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(it.home.origin) < 0.03 and not (it == cushion and cushion.bread) and not (it == hook and hook.breads):
			it.call("hang_up")
	_beat += dt
	if _beat >= BEAT:
		for s in on:
			_bake(s, _beat * haste)
		_beat = 0.0
	_vapour(dt)


## where it is now: from the cushion to the wall, on it, or on its way down
func _put(s: Stuck) -> void:
	var b := s.bread
	var to := on_wall(s.at, s.high, s.tilt, b.thick + 0.0015)
	if s.secs < 0.10 * haste:
		to = s.from.interpolate_with(to, smoothstep(0.0, 0.06, s.secs / haste))
	if s.falls >= 0.0:
		# its upper edge comes loose first, it folds over that and slides down into the fire
		var k := clampf(s.falls / LETS_GO, 0.0, 1.0)
		var low := Transform3D(Basis(Vector3.UP, s.at + s.way * 0.6) * Basis(Vector3.RIGHT, 0.10), Vector3(sin(s.at) * 0.035, ASHES, -cos(s.at) * 0.035))
		if k < 0.45:
			b.turn_by(Vector2(0, 1), 0.34 * smoothstep(0.0, 0.45, k))
		else:
			b._falls = true
			b.cling(0.0, 0.0)
			var q := smoothstep(0.45, 1.0, k)
			to = Transform3D(to.basis.get_rotation_quaternion().slerp(low.basis.get_rotation_quaternion(), q), to.origin.lerp(low.origin, q * q))
			b._awake = 0.5
	b.global_transform = (global_transform * to).orthonormalized()
	if s.secs < 1.0 or s.falls >= 0.0 and s.falls < 2.0:
		b.reset_physics_interpolation()


func _bake(s: Stuck, dt: float) -> void:
	var b := s.bread
	var o := b.own_baking()
	var wall := PackedFloat32Array()
	var air := PackedFloat32Array()
	wall.resize(Baking.CELLS)
	air.resize(Baking.CELLS)
	var lies := s.falls >= LETS_GO
	var part := lerpf(0.65, 1.0, s.good) if s.falls < 0.0 else 0.2       # one that hardly sticks bakes only here and there
	var in_ := Basis(Vector3.UP, s.tilt)
	for i in Baking.CELLS:
		var q := Baking.middle(i)
		var d := in_ * Vector3(q.x, 0, q.y)
		var h := s.high - d.z
		if lies:
			wall[i] = 0.55 + 0.45 * hearth.embers + 0.10 * sin(i * 2.4)
			air[i] = clay(0.3) * 0.75
		else:
			wall[i] = clay(h) * 0.83 * part * (1.0 + 0.18 * sin(i * 2.4) * sin(i * 0.7 + 1.0)) * (1.0 - b.blow * 0.10)
			air[i] = clay(h) * 0.41 + (hearth.flame * 0.4 + hearth.embers * 0.5) * 0.40 * clampf(0.98 - (h - 0.12) * 0.55, 0.2, 1.0)
	var less := [air.duplicate(), wall.duplicate()]          # the whole face sees the fire here, not only the blisters: it goes golden all over
	o.step(1, wall, dt)
	o.step(0, air, dt)
	for side in 2:
		for i in Baking.CELLS:
			less[side][i] *= GOLDEN if o.inside[i] else 0.0
		Browning.step(o.ground[side], (o.wet[side] as PackedFloat32Array).duplicate(), less[side], dt)
	b.show_baking()
	var set_ := minf(o.mean(o.done, 0), o.mean(o.done, 1))
	if s.falls < 0.0 and b.turning < 0.02:
		b.blows = 0.62 * smoothstep(0.42, 0.72, set_) * smoothstep(0.011, 0.006, b.thick)
	b._awake = maxf(b._awake, 0.5)
	if kitchen.host():
		var sum := o.sum_up()
		Morsels.at(kitchen).tell(b, _breads()._known(b, sum, 60.0 + 110.0 * clay(s.high)))
		s.tell += dt
		if s.tell > TELL:
			s.tell = 0.0
			_breads()._say_baked(b)


## steam from what is still wet, smoke from what burns, and a soft hiss
func _vapour(dt: float) -> void:
	var white := []
	var blue := []
	for s in on:
		var o := s.bread.own_baking()
		var p := global_transform * (on_wall(s.at, s.high + 0.10, 0.0, 0.06).origin if s.falls < 0.0 else Vector3(0, 0.22, 0))
		var wet := o.mean(o.wet, 1) * 0.8 + o.mean(o.wet, 0) * 0.4
		if wet > 0.10:
			white.append([p, 0.09, minf(wet, 1.0) * 0.8, 6])
			Sfx.hold("tannour %d" % s.bread.id, "sizzle", p, 0.05 + 0.14 * wet)
		var burns := smoothstep(0.85, 1.15, o.mean(o.spot, 1))
		if burns > 0.03:
			blue.append([p, 0.09, burns, 7])
	_steam.frame(white, dt)
	_smoke.frame(blue, dt)


# ---------------------------------------------------------------- putting the tools back, a friend who comes late, starting over

## it belongs here when somebody who carries it points at the jar with nothing on it
func home_for(it: Item, hit: Dictionary) -> Variant:
	if it != cushion and it != hook or hit.is_empty() or hit.collider != body or it == cushion and cushion.bread or it == hook and hook.breads:
		return null
	return it.home


func pack() -> Dictionary:
	return {hot = hot, on = on.filter(func(s: Stuck) -> bool: return is_instance_valid(s.bread)).map(func(s: Stuck) -> Array: return [s.bread.id, s.at, s.high, s.tilt, s.good, s.secs, s.falls])}


func unpack(w: Dictionary) -> void:
	hot = clampf(w.get("hot", 0.8), 0.0, 1.0)
	on.clear()
	for a: Array in w.get("on", []):
		var b := kitchen.thing(a[0]) as Flatbread
		if b == null:
			continue
		var s := Stuck.new()
		s.bread = b
		s.at = a[1]
		s.high = a[2]
		s.tilt = a[3]
		s.good = a[4]
		s.secs = maxf(a[5], 0.2)
		s.falls = a[6]
		on.append(s)
		b.shelve(true)
		b.baked_in = "tannour"
		if s.falls < 0.0:
			b.cling(0.0, 1.0, round_at(s.high), OPENS, s.tilt)
		_put(s)


func tidy() -> void:
	for s in on.duplicate():
		if is_instance_valid(s.bread):
			kitchen.vanish(s.bread)
	on.clear()
	for it: Variant in [cushion, hook]:
		if is_instance_valid(it) and it.holders.is_empty():
			it.global_transform = it.home
			it.shelve(true)
			it.reset_physics_interpolation()
			kitchen._still[it.id] = false
