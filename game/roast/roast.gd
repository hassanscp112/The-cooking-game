class_name Roast
extends Node3D
## Roasting on a cord. A springy pole beside the camp fire, a cord, an iron hook: any leg, shoulder or side of ribs hangs there, and any bird, raw or half
## done. A flick of the hand sets it turning, the cord winds up, holds, and turns it back, slower every time. The fire only browns the side it sees.
## The pole swings: close to the fire the crust gets dark before the middle is warm, further away it takes its time. The fat drips into the pan below.
##
## Who does what: hook.gd is what the meat hangs on, animals/limb.gd the meat, animals/crust.gd what the fire did to it. The hand's motions are
## input/jobs/roast_*.gd and carve_roast.gd. Every device cooks for itself, the host's crust counts.

const MODEL := "res://roast/roast.glb"
const FOOT := Vector3(-1.225, 0, -0.770)     # the same numbers as in tools/art/roast.py: where the pole stands, seen from the ground under its hook
const TIP := 1.66                            # how high the cord is tied to it
const PEG := Vector3(-0.742, 1.240, -0.590)  # where a string hangs on its peg
const CORD := 0.46
const BOW := -0.109                          # inside of the hook's lower bend, from the hook's own zero
const LOOP := 0.070                          # from there down to the middle of the string round the shank
const STRING := 0.0205                       # and how thick a shank that string was made for
const THICK := 0.036                         # no string goes round more than this: the hook goes through the meat
const SWING := Vector2(0.0, 0.52)            # radians: the hook right beside the flames, and as far away as makes sense
const START := 0.25
const STIFF := 0.075                         # what the cord turns back with, for every radian it is wound
const DRAG := 0.022
const BESIDE := 0.87                         # the pan stands at least so far from the middle of the fire: it has to stay outside of its stones
const HOOK := 39280                          # numbers, see README.md in game/
const PAN := 39281
const LEG := 39282                           # the first raw leg on the peg. Later ones get new numbers from the host
const SOON := 25.0                           # seconds until another one hangs there
const MOST := 5                              # so many legs there may be about
const LEAST := 0.18                          # kilos: what is lighter is no roast
const STEP := 0.12
const TELL := 0.25
const JUDGE := 0.5
const SPEED := 1.5                           # it is thinner than a whole animal, and the fire is close
const FALLS := 0.42                          # seconds from the knife into the pan
const EVEN := 0.45                           # so much of the heat goes up and down in it: its foot must not be coal when its top is golden

var kitchen: Kitchen
var hook: RoastHook
var pan: Item
var hung: Item                               # a Limb or an Animal, or null
var turn := 0.0                              # how far the cord is wound, radians
var spin := 0.0                              # radians a second
var swing := START                           # where the pole stands
var _pole := Node3D.new()                    # all that swings
var _hang := Node3D.new()                    # the cord and what is on it, without its turning
var _end: MeshInstance3D
var _cord: MeshInstance3D
var _loop: MeshInstance3D
var _peg_loop: MeshInstance3D
var _seat: Node3D                            # what a bird hangs on
var _easy := StaticBody3D.new()              # thicker than the hook, so that one can mean it with a leg in hand. Only a look can find it, and only then
var _pole_look := ShaderMaterial.new()
var _cord_look := ShaderMaterial.new()
var _pool: PanPool
var _tumble: Tumble
var _base := 0.0
var _sag := 0.0                              # how far the tip is down
var _sag_v := 0.0
var _lean := Vector2.ZERO
var _lean_v := Vector2.ZERO
var _held := 0.0                             # seconds a hand still has it. Then the cord decides again
var _told := Vector2.INF                     # turn and spin as a friend says who has a hand on it
var _saying := 0.0
var _to_swing := START
var _at := {}                                # number of a food -> how it hangs, where it goes to after a cut
var _leg := -1                               # the number of what hangs on the peg
var _due := 0.0
var _now := 0.0
var _next := 0
var _cooked := {}
var _tell := 0.0
var _say := 0
var _judge := 0.0
var _fat := 0.0
var _looks := 0.0
var _pan_was := Vector3.INF
var _care: LimbCare
var _rng := RandomNumberGenerator.new()


static func at(k: Kitchen) -> Roast:
	return k.get_node_or_null("Roast") as Roast if is_instance_valid(k) else null


func _ready() -> void:
	process_priority = -2                                    # before the animals, and they before their parts
	var p := Places.by_fire("roast_pole")
	position = Vector3(p.x, Clearing.high(p), p.y)
	_base = atan2(-FOOT.z, -FOOT.x) - atan2(Clearing.FIRE.z - p.y, Clearing.FIRE.x - p.x)
	kitchen.blocks.append(Vector3(p.x, p.y, 0.12))
	_build()
	hook = kitchen.make("roast_hook", HOOK, Transform3D()) as RoastHook
	hook.roast = self
	hook.skin.material_override = _lit(Tripod.iron())
	hook.settle()
	_loop.reparent(hook, false)
	_loop.position = Vector3(0, BOW, 0)
	pan = kitchen.make("roast_pan", PAN, Transform3D())
	pan.skin.material_override = _lit(Tripod.iron())
	var grip := _put("Grip", _scan(["wood", "wood", "wood"]), pan)
	grip.layers = pan.skin.layers
	_tumble = Tumble.new(pan.card.solid[0].wall, pan.card.solid[0].floor)
	_pool = PanPool.new(_tumble)
	add_child(_pool)
	_care = LimbCare.new(kitchen)
	kitchen.child_entered_tree.connect(func(n: Node) -> void:
		if _alone():
			_care.fresh(n))
	var cuts := kitchen.get_node_or_null("Cuts")
	if cuts:
		cuts.off_body.connect(_came_off)
	_move(0.0)
	pan.global_transform = pan_home()
	pan.home = pan.global_transform
	pan.shelve(true)
	_say_raw(LEG)


func _exit_tree() -> void:
	if is_instance_valid(hung) and is_instance_valid(kitchen) and kitchen.is_inside_tree():
		_off(hung)


## nobody has bought the animals: then the loose pieces are my business
func _alone() -> bool:
	return Animals.at(kitchen) == null


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ------------------------------------------------------------ what stands there

func _build() -> void:
	_pole_look.shader = preload("res://roast/pole.gdshader")
	_pole_look.set_shader_parameter("tile_a", preload("res://assets/scans/wood.png"))
	_pole_look.set_shader_parameter("tile_b", preload("res://assets/scans/bark.png"))
	_pole_look.set_shader_parameter("tint", Color(1.0, 0.76, 0.56))
	_pole_look.set_shader_parameter("foot", FOOT)
	_cord_look.shader = preload("res://roast/cord.gdshader")
	_cord_look.set_shader_parameter("tile_a", preload("res://tripod/rope.png"))
	var string := _lit(_scan(["", "", ""]))
	var stones := Node3D.new()                               # they lie where they lie, the pole turns between them
	stones.rotation.y = _base + START
	add_child(stones)
	_put("Heap", _lit(_scan(["stone", "mud", "moss"])), stones).position = -FOOT
	add_child(_pole)
	_put("Pole", _lit(_pole_look), _pole).position = -FOOT
	_end = _put("Pole_End", _lit(_scan(["log_end", "burned", "moss"])), _pole)
	_pole.add_child(_hang)
	_cord = _put("Cord", _lit(_cord_look), _hang)
	_cord.scale.y = CORD
	_loop = _put("Loop", string, self)
	_loop.visible = false
	_peg_loop = _put("Loop", string, _pole)
	_peg_loop.visible = false
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.shape.radius = 0.17
	c.shape.height = 0.62
	_easy.add_child(c)
	_easy.collision_layer = 0
	_easy.collision_mask = 0
	add_child(_easy)


func _lit(m: ShaderMaterial) -> ShaderMaterial:
	for n in kitchen.get_parent().get_children():
		if n is Clearing and n.night:
			n.night.lit(m)
	return m


func _scan(tiles: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/scan.gdshader")
	for i in 3:
		m.set_shader_parameter("tile_" + "abc"[i], load("res://assets/scans/%s.png" % tiles[i]) if tiles[i] else preload("res://tripod/rope.png"))
	return m


func _put(part: String, m: Material, to: Node3D) -> MeshInstance3D:
	var n := Paint.part(MODEL, part)
	n.material_override = m
	n.layers = 2
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	to.add_child(n)
	return n


# ------------------------------------------------------------ how things hang

## does it hang there well? Nothing in crumbs, nothing tiny, and no whole sheep
func hangable(it: Item) -> bool:
	if it is Animal:
		return not it.card.has("two") and it.kilos() > LEAST
	return it is Limb and it.ops.is_empty() and it.dice == null and it.mass > LEAST and not it.on_body is Animal


## where the string goes round a part: [the place in the whole part, how thick it is there]
func shank(food: Food) -> Array:
	var n := RoastCrust.of(food.kind)
	var top := food.lump.along(Vector3.BACK if n.lies else Vector3.UP).y
	var y := minf(n.ends.y - (0.035 if n.lies else 0.050), top - 0.030)
	var s := n.at_spine((y - n.ends.x) / (n.ends.y - n.ends.x))
	return [Vector3(s.x, s.y, y) if n.lies else Vector3(s.x, y, s.y), s.z * n.thin]


## how it hangs, seen from the place where its string lies in the hook: its weight pulls its middle right under that
func hangs(it: Item) -> Transform3D:
	var top := Vector3.ZERO
	var mid := Vector3.ZERO
	var low := LOOP
	if it is Food:
		var s := shank(it)
		top = it.form * ((s[0] as Vector3) - it.mid)
		mid = it.heart()
		if s[1] > THICK:
			low = 0.0
	else:
		var g: Dictionary = it.card.grips[0]
		top = (g.bar + g.to) * 0.5
	var down := (mid - top).normalized()
	var b := Basis(Vector3.RIGHT, PI) if down.y > 0.9999 else Basis(Quaternion(down, Vector3.DOWN))
	return Transform3D(b, Vector3.DOWN * low - b * top)


## how thick the string's ring has to be for it, or 0: the hook goes through the meat
func _ring(it: Item) -> float:
	if it is Food:
		var r: float = shank(it)[1]
		return r if r <= THICK else 0.0
	return 0.022


func _tie(loop: MeshInstance3D, it: Item) -> void:
	var r := _ring(it) if it else 0.0
	loop.visible = r > 0.0
	if r > 0.0:
		loop.scale = Vector3(r / STRING, 1, r / STRING)


## where the string lies in the hook, in the world
func _bow() -> Transform3D:
	return hook.global_transform * Transform3D(Basis(), Vector3(0, BOW, 0))


func _peg() -> Transform3D:
	var s := Vector2(PEG.x - FOOT.x, PEG.z - FOOT.z).length() / 1.45
	return _pole.global_transform * Transform3D(Basis(Vector3.UP, 0.6), PEG - FOOT + _bend() * s * s)


## where the pan stands: right under the hook, its handle to where the cook comes from
func pan_home() -> Transform3D:
	var p := _pole.global_transform * -FOOT
	var out := Vector2(p.x - Clearing.FIRE.x, p.z - Clearing.FIRE.z)
	out *= maxf(1.0, BESIDE / out.length())
	p = Clearing.FIRE + Vector3(out.x, 0, out.y)
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.y) - 0.35), Vector3(p.x, Clearing.high(Vector2(p.x, p.z)) + 0.004, p.z))


## it belongs here when somebody who carries it points there
func home_for(it: Item, hit: Dictionary) -> Variant:
	if hit.is_empty():
		return null
	var p: Vector3 = hit.position
	if it == pan:
		var to := pan_home()
		return to if Vector2(p.x - to.origin.x, p.z - to.origin.z).length() < 0.34 and p.y < to.origin.y + 0.45 else null
	if not hangable(it):
		return null
	if hung == null and (hit.collider == _easy or hit.collider == hook):
		return _bow() * hangs(it)
	if _leg < 0 and it is Limb and p.distance_to(_peg().origin) < 0.30:
		return _peg() * hangs(it)
	return null


## a hand has let go of it: at my hook, or at my peg?
func put_down(it: Item) -> bool:
	if not hangable(it):
		return false
	if hung == null and it.global_position.distance_to((_bow() * hangs(it)).origin) < 0.12:
		if _friends():
			_say_on.rpc(it.id)
		_on(it)
		return true
	if _leg < 0 and it is Limb and it.global_position.distance_to((_peg() * hangs(it)).origin) < 0.08:
		if _friends():
			_say_peg.rpc(it.id)
		_say_peg(it.id)
		return true
	return false


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_on(id: int) -> void:
	var it := kitchen.thing(id)
	if it and hangable(it):
		_on(it)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_peg(id: int) -> void:
	var l := kitchen.thing(id) as Limb
	if l and hangable(l) and l != hung:
		_leg = id
		l.shelve(true)
		_tie(_peg_loop, l)


func _on(it: Item) -> void:
	if hung == it:
		return
	if is_instance_valid(hung):                              # two of us at the same moment: the later one falls into the pan
		_off(hung)
	hung = it
	_hold_it()
	_lean_v += Vector2(_rng.randf_range(-0.10, 0.10), _rng.randf_range(-0.10, 0.10))
	Sfx.play("creak", hook.global_position, 0.6, 0.8)
	Sfx.play("wood", hook.global_position, 0.4, 0.7)


func _hold_it() -> void:
	if hung is Animal:
		_seat = Node3D.new()
		_seat.transform = Transform3D(Basis(), Vector3(0, BOW, 0)) * hangs(hung)
		hook.add_child(_seat)
		hung.seat_on = _seat
		hung.shelve(false)
		hung.settle()
	else:
		(hung as Food).sit_on(hook, Transform3D(Basis(), Vector3(0, BOW, 0)) * hangs(hung))
	_tie(_loop, hung)


## somebody has it in the hand
func taken(it: Item) -> void:
	if it == hung:
		_off(it)
	elif it.id == _leg:
		_leg = -1
		_due = SOON
		_peg_loop.visible = false


func _off(it: Item) -> void:
	hung = null
	_loop.visible = false
	if it is Animal:
		it.seat_on = null
		if is_instance_valid(_seat):
			_seat.queue_free()
		for l in it.limbs:
			if is_instance_valid(l):
				l.set_fire(0.0)
		it.settle()
	elif it is Food:
		if it is Limb:
			it.set_fire(0.0)
		it.sit_on(null)


## a new raw leg on the peg
@rpc("authority", "reliable", "call_remote", 4)
func _say_raw(id: int) -> void:
	if kitchen.thing(id) or _leg >= 0:
		return
	var l := kitchen.make("lamb_leg", id, _peg()) as Limb
	l.global_transform = _peg() * hangs(l)
	l.home = l.global_transform
	_leg = id
	l.shelve(true)
	_tie(_peg_loop, l)


# ------------------------------------------------------------ the hand

## a flick: radians a second, and how hard it was bumped
func flick(speed: float, bump := Vector2.ZERO) -> void:
	spin = clampf(spin + speed, -11.0, 11.0)
	_lean_v += bump
	_sag_v -= absf(speed) * 0.012


## a hand lies on it and turns it by this much; the cord lets it
func hold(by: float, dt: float) -> void:
	_held = 0.1
	turn += by
	spin = by / maxf(dt, 0.001)
	_tell_turn(false)


## the hand is gone: it runs on
func let_go(speed: float) -> void:
	_held = 0.0
	spin = 0.0
	flick(speed * 1.15, Vector2(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.05, 0.05)) + Vector2(0.0, 0.004 * absf(speed)))
	_tell_turn(true)


## A knife is at work on it: nothing swings or turns. Say it again every frame. Gives back whether it hangs still by now
func still(dt: float) -> bool:
	_held = 0.1
	turn += spin * dt
	spin *= exp(-9.0 * dt)
	_lean *= exp(-9.0 * dt)
	_lean_v *= exp(-14.0 * dt)
	_tell_turn(false)
	return absf(spin) < 0.05 and _lean_v.length() < 0.05


func _tell_turn(now: bool) -> void:
	if _friends() and (now or _now - _saying > 0.08):
		_saying = _now
		if now:
			_say_turn.rpc(turn, spin)
		else:
			_say_hand.rpc(turn, spin)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_turn(t: float, s: float) -> void:
	if is_finite(t) and is_finite(s):
		turn = t
		spin = clampf(s, -11.0, 11.0)
		_told = Vector2.INF
		_held = 0.0


@rpc("any_peer", "unreliable_ordered", "call_remote", 5)
func _say_hand(t: float, s: float) -> void:
	if is_finite(t) and is_finite(s):
		_told = Vector2(t, clampf(s, -20.0, 20.0))
		_held = 0.4


## the pole is moved, by a hand
func push(by: float) -> void:
	_to_swing = clampf(_to_swing + by, SWING.x, SWING.y)
	if _friends() and _now - _saying > 0.08:
		_saying = _now
		_say_swing.rpc(_to_swing)


func pushed() -> void:
	if _friends():
		_say_swung.rpc(_to_swing)


@rpc("any_peer", "unreliable_ordered", "call_remote", 5)
func _say_swing(x: float) -> void:
	_say_swung(x)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_swung(x: float) -> void:
	if is_finite(x):
		_to_swing = clampf(x, SWING.x, SWING.y)


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_now += dt
	if hung != null and (not is_instance_valid(hung) or hung.is_queued_for_deletion()):
		hung = null
		_loop.visible = false
	_move(dt)
	if hung and dt > 0.0:
		_ease(dt)
		_roast(dt)
	_wet_pan(dt)
	_keep_pan()
	_looks -= dt
	if _looks < 0.0:
		_looks = 0.2
		_look_about()
	if kitchen.host() and _leg < 0:
		_due -= dt
		if _due <= 0.0:
			_due = 5.0
			_new_leg()


func _physics_process(dt: float) -> void:
	if _alone():
		_care.move(dt)


func _bend() -> Vector3:
	return Vector3(0, _sag, 0)


## how much hangs there, kilos
func load_() -> float:
	return hung.kilos() if hung is Animal else hung.mass if hung else 0.0


func _move(dt: float) -> void:
	var heavy := load_()
	var rest := -0.018 - 0.020 * heavy                        # it bows under what hangs on it
	var slow := clampf(heavy / 2.4, 0.45, 1.6) if hung else 0.25
	_held = maxf(0.0, _held - dt)
	for i in 4:
		var h := dt / 4.0
		if _held <= 0.0:
			_told = Vector2.INF
			spin += (-turn * STIFF / slow - spin * DRAG / slow - signf(spin) * 0.012) * h
			turn += spin * h
			if hung == null:
				spin *= exp(-1.5 * h)
		elif _told != Vector2.INF:
			_told.x += _told.y * h
			turn = lerpf(turn, _told.x, 1.0 - exp(-18.0 * h))
			spin = _told.y
		_lean_v += (-_lean * 9.8 / 1.05 - _lean_v * 0.35) * h
		_lean += _lean_v * h
		_sag_v += (-(_sag - rest) * 90.0 - _sag_v * 2.6) * h
		_sag += _sag_v * h
	if dt == 0.0:
		_sag = rest
	var was := swing
	swing = lerpf(swing, _to_swing, 1.0 - exp(-9.0 * dt))
	if absf(swing - was) > 0.00001 or dt == 0.0:
		var v := (swing - was) / maxf(dt, 0.001)
		_lean_v += Vector2(0.10, 0.0) * v * dt * 6.0
		_pole.rotation.y = _base + swing
	var bow := _bend()
	_pole_look.set_shader_parameter("bow", bow)
	_end.position = bow - FOOT
	_cord_look.set_shader_parameter("twist", 24.0 + turn / CORD)
	_hang.position = Vector3(0, TIP - 0.022, 0) + bow - FOOT
	_hang.basis = Basis.from_euler(Vector3(-_lean.y, 0, _lean.x))
	hook.global_transform = _hang.global_transform * Transform3D(Basis(Vector3.UP, turn), Vector3(0, -CORD + 0.012, 0))
	hook.home = hook.global_transform
	_easy.global_position = hook.global_position + Vector3.DOWN * 0.22
	var l := kitchen.thing(_leg) as Limb if _leg >= 0 else null
	if _leg >= 0 and l == null:
		_leg = -1
		_peg_loop.visible = false
	elif l and l.holders.is_empty():
		var peg := _peg()
		_peg_loop.global_transform = peg * Transform3D(Basis.from_scale(_peg_loop.scale), Vector3.ZERO)
		var to := peg * hangs(l)
		if not l.global_transform.is_equal_approx(to):
			l.global_transform = to
			l.home = to


## what was carved off leaves it hanging a little askew: it settles, softly
func _ease(dt: float) -> void:
	var to := Transform3D(Basis(), Vector3(0, BOW, 0)) * hangs(hung)
	var k := 1.0 - exp(-5.0 * dt)
	if hung is Limb:
		if not hung.on_at.is_equal_approx(to):
			hung.on_at = hung.on_at.interpolate_with(to, k)


## with a leg in my hand the hook is easy to find
func _look_about() -> void:
	var one := false
	for h in kitchen.my_cook().hands if kitchen.my_cook() else []:
		one = one or h.held != null and hangable(h.held)
	_easy.collision_layer = Item.CARRIED if one and hung == null else 0


# ------------------------------------------------------------ over the fire

## all the parts of what hangs there
func parts() -> Array[Limb]:
	var out: Array[Limb] = []
	if hung is Limb:
		out.append(hung)
	elif hung is Animal:
		for l in hung.limbs:
			if is_instance_valid(l) and l.on_body == hung:
				out.append(l)
	return out


## one part after the other
func _roast(dt: float) -> void:
	var all := parts()
	if all.is_empty():
		return
	_next = (_next + 1) % all.size()
	var l := all[_next]
	var secs: float = _now - _cooked.get(l.id, _now)
	if secs >= STEP or not _cooked.has(l.id):
		_cooked[l.id] = _now
		_cook(l, minf(secs, 1.0) * SPEED)
	if not kitchen.host():
		return
	_tell += dt
	if _tell > TELL and _friends():
		_tell = 0.0
		_say = (_say + 1) % all.size()
		if all[_say].crust.touched:
			_say_crust.rpc(all[_say].id, all[_say].crust.pack(), all[_say].seared)
	_judge += dt
	if _judge > JUDGE / all.size():
		_judge = 0.0
		if l.crust.touched:
			l.judged()


func _cook(l: Limb, secs: float) -> void:
	var n := l.net
	var at_ := l.global_transform * Transform3D(Basis(), -(l.form * l.mid))
	var mid := l.global_transform * l.heart()
	var to := Clearing.FIRE + Vector3.UP * minf(mid.y - Clearing.FIRE.y, 0.45) - mid
	var down := (to * at_.basis).normalized()
	var heats := PackedFloat32Array()
	heats.resize(RoastCrust.ALONG)
	var mean := 0.0
	for j in RoastCrust.ALONG:
		heats[j] = Heat.camp(at_ * n.edge(j, down))
		mean += heats[j] / RoastCrust.ALONG
	for j in RoastCrust.ALONG:
		heats[j] = lerpf(heats[j], mean, EVEN)
	var whole := l.on_body as Animal
	l.crust.cook(n, secs, heats, down, func(i: int) -> bool: return whole == null or not is_instance_valid(whole.limbs[i]) or whole.limbs[i].on_body != whole)
	l.crust.show()
	l.sear(secs * RoastCrust.haste, at_, Heat.camp)
	l.set_fire(l.crust.hot * 0.6)
	# fat that has gone clear runs down and drips off where it hangs lowest
	_fat += l.crust.hot * secs * 0.75 * smoothstep(0.06, 0.32, l.crust.brown_all())
	if _fat > 0.6:
		_fat = _rng.randf_range(-0.3, 0.1)
		_drip()


func _drip() -> void:
	var p := Vector3.INF
	for l in parts():
		var t := l.global_transform
		for q in l._pts:
			var w := t * q
			if w.y < p.y:
				p = w
	var ml := _rng.randf_range(1.6, 3.4)
	var liquids := kitchen.get_node_or_null("Liquids") as Liquids
	if liquids == null or p == Vector3.INF:
		return
	liquids.drops.drop(p, Vector3.ZERO, 0.0016 + 0.0010 * ml, Color(0.86, 0.62, 0.26))
	if kitchen.host() and under(p):
		liquids.fill(pan, {dihn = ml}, 90.0)


## does the pan stand under this place?
func under(p: Vector3) -> bool:
	var q := pan.to_local(p)
	return pan.global_basis.y.y > 0.9 and pan.holders.is_empty() and Vector2(q.x, q.z).length() < _tumble.brim.x and q.y > 0.0


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _say_crust(id: int, b: PackedByteArray, cuts: PackedFloat32Array) -> void:
	var l := kitchen.thing(id) as Limb
	if l:
		l.crust.unpack(b)
		l.take_seared(cuts)


# ------------------------------------------------------------ the pan

## it stands under the hook and comes along when the pole moves, with all that lies in it
func _keep_pan() -> void:
	if not is_instance_valid(pan) or pan.holders or pan.inside or pan.carrier:
		_pan_was = Vector3.INF
		return
	var to := pan_home()
	if not pan.shelved:
		if pan.global_position.distance_to(to.origin) < 0.02:
			pan.shelve(true)
			pan.global_transform = to
			pan.home = to
			_pan_was = to.origin
		return
	if pan.global_transform.is_equal_approx(to):
		return
	var by := to * pan.global_transform.affine_inverse()
	for o in kitchen.riders(pan):
		if o.mine() and not o.freeze:
			o.global_transform = by * o.global_transform
			o.reset_physics_interpolation()
			o.sleeping = false
	pan.global_transform = to
	pan.home = to
	pan.reset_physics_interpolation()


func _wet_pan(dt: float) -> void:
	var liquids := kitchen.get_node_or_null("Liquids") as Liquids
	if liquids == null or not is_instance_valid(pan):
		return
	var b: Brew = liquids.brews.get(pan.id)
	var ml := b.amount() if b else 0.0
	_tumble.now = pan.drawn()
	_pool.frame(_tumble.now, ml, Vector3.ZERO, dt)
	if _pool.visible:
		_pool.look(b.colour(), 0.12, 0.35 if _pan_near() else 0.0, [] as Array[Vector4], 0.0, 0.25)


func _pan_near() -> bool:
	return pan.shelved and Heat.camp(pan.global_position + Vector3.UP * 0.1) > 0.35


# ------------------------------------------------------------ cut on the cord

## Does what came off this bird fall into my pan? If not, somebody else has to catch it
func falls(a: Animal, piece: Food) -> bool:
	return a == hung


func _came_off(body: Item, part: Food, piece: Food) -> void:
	if body != hook and body != hung or not part is Limb:
		return
	(piece as Limb).set_fire(0.0)
	if _alone():
		_care.loose.append(piece)
	if piece == part and body == hook:                           # all of it
		hung = null
		_loop.visible = false
	elif body == hook:
		_tie(_loop, hung)
	if kitchen.host():
		_care.later.call_deferred(part, piece)
	if piece.mine():
		_drop_in.call_deferred(piece)


## into the pan, or onto the plate somebody holds under it: it never lands in the ashes
func _drop_in(piece: Limb) -> void:
	if not is_instance_valid(piece) or piece.holders:
		return
	piece.let_go()
	var to := _room(piece)
	var out := piece.global_transform * piece.heart() - hook.global_position
	out = Vector3(out.x, 0, out.z).normalized()
	piece.home = Transform3D(Basis(Quaternion(out, Vector3.UP)) * piece.global_basis if out else piece.global_basis, to)
	piece.fly(Vector3.ZERO, out.cross(Vector3.UP) * PI * 0.5 / FALLS * 1.12)      # it turns over on the way and lands with its crust up
	piece.leap(to, FALLS, Vector3.ZERO, 0.03)


func _room(piece: Limb) -> Vector3:
	var v: Item = pan if under(piece.global_position + Vector3.UP * 0.1) else null
	var plate := kitchen.vessel_at(piece.global_position, piece)
	if plate and plate != pan and plate.global_position.y > pan.global_position.y + 0.1:
		v = plate
	if v == null:
		v = pan
	var best := v.global_position + Vector3.UP * 0.05
	var most := -1.0
	var r := v.round_part() * 0.45
	for k in 7:
		var p := v.global_position + (Vector3(cos(k * TAU / 6.0), 0, sin(k * TAU / 6.0)) * r if k else Vector3.ZERO)
		var room := 0.12 + (0.01 if k == 0 else 0.0)
		var y := v.global_position.y + 0.03
		for o in kitchen.items:
			if o != piece and o is Food and o.on_body == null:
				var q: Vector3 = o.goal() if o is Limb else o.global_position
				if absf(q.x - p.x) < 0.2 and absf(q.z - p.z) < 0.2 and q.y < v.global_position.y + 0.25:
					var d := Vector2(q.x - p.x, q.z - p.z).length()
					room = minf(room, d)
					if d < 0.05:
						y = maxf(y, q.y + 0.03)
		if room > most:
			most = room
			best = Vector3(p.x, y, p.z)
	return best


# ------------------------------------------------------------ the next leg, friends who come later, and the start

func _new_leg() -> void:
	if kitchen.items.reduce(func(n: int, it: Item) -> int: return n + int(it is Limb and it.kind == "lamb_leg" and it.root == it.id and not it.on_body is Animal), 0) >= MOST:
		return
	var id := kitchen.new_id()
	if _friends():
		_say_raw.rpc(id)
	_say_raw(id)


func pack() -> Dictionary:
	return {hung = hung.id if is_instance_valid(hung) else -1, turn = turn, spin = spin, swing = _to_swing, leg = _leg, crusts = _care.pack() if _alone() else []}


func unpack(w: Dictionary) -> void:
	if is_instance_valid(hung):
		_off(hung)
	_to_swing = w.swing
	swing = w.swing
	_pole.rotation.y = _base + swing
	turn = w.turn
	spin = w.spin
	var old := kitchen.thing(_leg) if _leg >= 0 else null
	if old and _leg != w.leg:
		old.shelve(false)
	_leg = -1
	_peg_loop.visible = false
	if w.leg >= 0:
		_say_peg(w.leg)
	var it := kitchen.thing(w.hung) if w.hung >= 0 else null
	if it:
		hung = it
		_hold_it()
	_care.unpack(w.crusts)
	_move(0.0)


## starting over: nothing hangs there but a raw leg on its peg. Only the host is asked
func tidy() -> void:
	if is_instance_valid(hung):
		if hung is Limb:
			kitchen.vanish(hung)
		hung = null
	push(START - _to_swing)
	pushed()
	var l := kitchen.thing(_leg) as Limb if _leg >= 0 else null
	if l == null or l.crust.touched or l.cuts > 0 or l.kind != "lamb_leg":
		if l:
			kitchen.vanish(l)
		_leg = -1
		_due = 0.5
