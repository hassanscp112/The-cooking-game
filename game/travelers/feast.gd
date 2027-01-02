class_name Feast
## One big dish for several: a fish on a tray. It stays where it stands, up to four gather round it, kneel down at a low table and pull it
## apart with their fingers. A tray like that says `eaten = {how = "share"}` on its card. What lies on it belongs to another part of the
## kitchen, which has
##   fish_on(tray) -> the food (a Node3D), or null. The food itself has next_bite(from) -> Vector2, a place on it, (-1, -1) if nothing is
##                    left; flat_spot(place) -> Vector3 in its own space; flake_colour(place); left(), 1 whole to 0 only bones;
##                    mouthful(place) -> Node3D if what the fingers bring up is a piece of its own
##   bite(food, place, wide)    called by the host for every handful; that part tells the others by itself
##
## The host decides who comes and where to (guests.gd), every device plays it.

const MOST := 4
const HANDFULS := 6                        # after the first one
const FROM_EDGE := 0.33                    # the middle of whoever kneels there, from the edge of the table
const APART := 0.76                         # elbow to elbow: nobody reaches through anybody
const JUTS := 0.50                         # so far from everybody's middle is a light on a long tip
const STRAIGHT := 0.28                     # and the food lies nearly straight before it
const CLOSER := 0.12                       # a child stands so much nearer, on its own two feet
const SHORT := 0.44                        # arms, metres
const LOW := 0.80                          # a table lower than that is knelt at
const ALONE := 2.5                         # so long nobody's hand has been near it: the cook has finished with it, seconds
const NEAR := 0.42
const WIDE := 0.040                        # a handful of fish, metres from its middle
const GIVES := 0.24                        # so far it leans away when the one beside it leans over to the food, radians: hats are wide

enum {STOPPED, HAD, NOTHING}


static func is_for(it: Item) -> bool:
	return it.card.get("eaten", {}).get("how", "") == "share"


## the piece of the kitchen whose food lies on this tray, or null
static func part(kitchen: Kitchen, tray: Item) -> Node:
	for p in kitchen.parts:
		if p.has_method("fish_on") and is_instance_valid(tray) and p.fish_on(tray):
			return p
	return null


static func food(kitchen: Kitchen, tray: Item) -> Node3D:
	var p := part(kitchen, tray)
	return p.fish_on(tray) if p else null


## it stands there, there is something on it, and most of that isn't raw: a cook also carries a raw fish on a tray
static func ready(kitchen: Kitchen, tray: Item) -> bool:
	if tray.holders or tray.inside or tray.quiet < 0.35 or tray.global_basis.y.y < 0.95:
		return false
	var f := food(kitchen, tray)
	return f != null and f.left() > 0.06 and float(Dish.of(kitchen, tray).get("raw", 0.0)) < 0.5


static func hands_at(kitchen: Kitchen, tray: Item) -> bool:
	for c: Cook in kitchen.cooks.values():
		for h in c.hands:
			if h.global_position.distance_to(tray.global_position) < NEAR:
				return true
	return false


## The best free place round it: {at, yaw, edge: how far the table is before it, low: it kneels, juts}. {}: there is none. `taken`: the places
## of the others, `arm`: how long its arms are, `juts`: see figure.gd
static func place(kitchen: Kitchen, tray: Item, taken: Array, arm := 1.0, juts := 0.0) -> Dictionary:
	var c := Vector2(tray.global_position.x, tray.global_position.z)
	var t := kitchen.table_at(c)
	var q := t.mine(c)
	var fire := Vector2(Clearing.CAMP.x, Clearing.CAMP.z)
	var best := {}
	var least := INF
	for n: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
		var across := Vector2(n.y, n.x).abs()
		var out := t.half.dot(n.abs()) + FROM_EDGE
		var wide := t.half.dot(across) - 0.08
		var two := wide >= APART * 0.5 and wide < APART                                    # two fit there, if the first one isn't in the middle
		var shifts := wide - APART * 0.5                                                   # both as near to the food as the table allows
		var mid := clampf(q.dot(across), -shifts, shifts) if two else 0.0
		for i in range(-4, 7 if two else 5):
			var along := clampf(q.dot(across) + i * 0.17, -wide, wide) if i < 5 else mid + (i - 5.5) * (APART + 0.01)
			var p := t.out(n * out + across * along)
			var far := p.distance_to(c)
			if two and i < 5 and arm > SHORT:
				far += 0.35
			if p.distance_to(fire) < t.at.distance_to(fire) and arm > SHORT:             # there the cook looks after the next fish. But it
				far += 0.30                                                               # is near the food, and some have short arms
			if juts > 0.0 and absf(along - q.dot(across)) > STRAIGHT:      # it would lean over sideways, its light in its neighbour's face
				continue
			if far >= least or p.distance_to(c) > 1.0 or not Paths.open(p, FROM_EDGE - 0.06):
				continue
			var ahead := (t.out(t.mine(p) - n) - p).normalized() + (c - p).normalized()        # half to the table, half to the food
			var here := {at = Vector3(p.x, 0, p.y), yaw = Body.yaw_to(Vector3(ahead.x, 0, ahead.y)), edge = FROM_EDGE, low = t.top < LOW, juts = juts}
			if not taken.all(_beside_it.bind(here)):
				continue
			if kitchen.cooks.values().any(func(k: Cook) -> bool: return Vector2(k.head.x, k.head.z).distance_to(p) < APART):
				continue
			least = far
			best = here
	return best


## both have room, also for a light that hangs out over the table on a long tip
static func _beside_it(a: Dictionary, b: Dictionary) -> bool:
	var far: float = a.at.distance_to(b.at)
	if far < APART or far < 1.10 and maxf(a.get("juts", 0.0), b.get("juts", 0.0)) > 0.0:      # on the same side all lean over to the food
		return false
	var tips := [a, b].map(func(o: Dictionary) -> Vector3: return o.at + Body.dir(o.yaw) * float(o.get("juts", 0.0)))
	return Geometry3D.get_closest_point_to_segment(b.at, a.at, tips[0]).distance_to(b.at) > JUTS and Geometry3D.get_closest_point_to_segment(a.at, b.at, tips[1]).distance_to(a.at) > JUTS


# ------------------------------------------------------------ what a traveler does there

static func come(t: Traveler, tray: Item, at: Dictionary, what: Callable) -> void:
	var run := t.new_run()
	t.state = "gathering"
	t.feast = {tray = tray, food = what, edge = at.edge, low = at.low, at = at.at, yaw = at.yaw}
	t.breath = 1.0
	t.lean = Vector3.ZERO
	t.tilt = Vector3.ZERO
	t.shrug = Vector2.ZERO
	t.see(t._at_bowl)
	if t._slept and not await t._startle(run): return
	if t.is_down() and not await t._get_up(run): return
	t.walk(t._to(at.at), at.yaw)
	if not await t._arrived(run): return
	if not await _down(t, run): return
	t.state = "gathered"
	t.gathered.emit()


static func _down(t: Traveler, run: int) -> bool:
	if t.feast.low and t.kneeling < 1.0:
		t.kneel()
		t.lean = Vector3(0.10, 0, 0)
		if not await t.rest(0.35, run): return false
		t.hands[1].go(rests.bind(t, 1), 0.7, Vector3(0, 0.05, 0))
		t.hands[0].go(t.on_thigh.bind(0), 0.9)
		if not await t._until(func() -> bool: return t.kneeling >= 1.0, run): return false
	else:
		t.hands[1].go(rests.bind(t, 1), 0.5, Vector3(0, 0.05, 0))
	t.lean = Vector3.ZERO
	return await t.rest(0.25, run)


## at once, for a friend who comes later
static func there(t: Traveler, tray: Item, at: Dictionary, what: Callable) -> void:
	t.new_run()
	t.feast = {tray = tray, food = what, edge = at.edge, low = at.low, at = at.at, yaw = at.yaw}
	t.how = "share"
	t.ware = Ware.of(tray)
	t.stand_at(at.at, at.yaw)
	t.kneeling = 1.0 if at.low else 0.0
	for s in 2:
		t.hands[s].jump(rests.bind(t, s))


## the first handful, and what it thinks of it
static func tastes(t: Traveler, what: String, eats: String, minds: bool) -> void:
	var run := t.new_run()
	t.why = what
	t.eats = eats
	t.minds = minds
	t.how = "share"
	t.sipped = 0
	t.ware = Ware.of(t.feast.tray)
	if t.spot.distance_to(t.feast.at) > 0.25:                                 # the news was quicker than its feet,
		if t._slept and not await t._startle(run): return
		if t.is_down() and not await t._get_up(run): return
		t.walk(t._to(t.feast.at), t.feast.yaw)
		if not await t._arrived(run): return
	if not await _down(t, run): return                                    # or its knees
	t.state = "sharing"
	t.see(t._at_bowl)
	t.lean = Vector3(0.16, 0, 0)                                              # smells it
	t.tilt = Vector3(-0.20, 0, 0)
	if not await t.rest(0.70, run): return
	t.lean = Vector3.ZERO
	t.tilt = Vector3.ZERO
	if await _handful(t, run) == STOPPED: return
	t.see(null)
	if not await t.rest(0.45, run): return
	t._show(what)
	t.thinks.emit(what)
	if not await Moods.react(t, what, run): return
	if minds and not await Moods.minds(t, run): return
	if eats == "spits":
		if not await Moods.spit(t, run): return
		t.state = "done"
		t.finished.emit(what)
		return
	await goes_on(t)


static func goes_on(t: Traveler) -> void:
	var run := t.new_run()
	t.state = "sharing"
	for i in range(t.sipped, HANDFULS):
		if t.eats == "half" and i == HANDFULS / 2:
			t.state = "done"
			if not await Moods.ends(t, "half", t.why, run): return
			t.finished.emit("half")
			return
		t.see([t._at_bowl, t.cook, t.fire][t._luck.randi() % 3])                # at the food, at the cook, into the fire
		if not await t.rest(t._luck.randf_range(t.ware.pause.x, t.ware.pause.y) * (0.6 if t.eats == "bounce" else 1.0), run): return
		var got: int = await _handful(t, run)
		if got == STOPPED:
			return
		if got == NOTHING:
			break
		t.sipped = i + 1
		if i == 1:
			t._dark()
	t.state = "done"
	if not await Moods.ends(t, t.eats, t.why, run): return
	t.finished.emit("empty")


## Nobody else has a hand over that food right now. They take turns, as one does: whoever leans over to the last pieces would reach through
## the one across who leans over too
static func _its_turn(t: Traveler) -> bool:
	for o: Node in t.get_parent().get_children():
		if o is Traveler and o != t and o.reaching and not o.feast.is_empty() and is_same(o.feast.tray, t.feast.tray):
			return false
	return true


## how far it leans to its right now, to make room for the one beside it who leans over to the food on its side
static func gives_way(t: Traveler) -> float:
	if t.reaching or t.walking():
		return 0.0
	for o: Node in t.get_parent().get_children():
		if o is Traveler and o != t and o.reaching and not o.feast.is_empty() and is_same(o.feast.tray, t.feast.tray):
			var there: Vector3 = t.global_transform.affine_inverse() * o.global_position
			var me: Vector3 = o.global_transform.affine_inverse() * t.global_position
			if there.length() < 1.0 and absf(there.x) > 0.4 and me.x * o.lean.z > 0.03:
				return -signf(there.x) * GIVES
	return 0.0


## Reaches over, pulls a piece off, and up into the hood with it
static func _handful(t: Traveler, run: int) -> int:
	t.reaching = false                                                          # (it may have been called away with its hand out)
	if not await t._until(_its_turn.bind(t), run):
		return STOPPED
	var f: Node3D = t.feast.food.call()
	if f == null or f.left() < 0.03:
		return NOTHING
	var mine := t.global_transform * Vector3(0.08, _top(t), -t.feast.edge - 0.12)      # everybody eats from their own side, as one should
	var p: Vector2 = f.next_bite(mine)
	if p.x <= -1.0:
		return NOTHING
	var there := f.global_transform * (f.flat_spot(p) as Vector3)
	t.see(there)
	t.lean = _over_to(t, there)
	t.reaching = true
	t.close = Vector2(0.10, t.close.y)
	t.hands[0].go(_at.bind(t, there, 0.0), 0.42, Vector3(0, 0.07, 0))
	if not await t.rest(0.44, run): return STOPPED
	t.close = Vector2(0.72, t.close.y)
	if not await t.rest(0.12, run): return STOPPED
	t.tilt = Vector3(0, 0, 0.06)
	for k: float in [0.022, 0.006, 0.030]:                                       # it doesn't come off at once
		t.hands[0].go(_at.bind(t, there, k), 0.09)
		if not await t.rest(0.10, run): return STOPPED
	t._lump = f.mouthful(p) if is_instance_valid(f) and f.has_method("mouthful") else null      # a roll comes up as it is
	if t._lump == null:
		t._lump = t._lump_of(f.flake_colour(p) if is_instance_valid(f) else t.ware.lump)
		t._lump.scale = Vector3(1.5, 0.9, 1.2)
	t._lump.top_level = true
	t.add_child(t._lump)
	t.pulls.emit(p)
	t.reaching = false
	t.lean = Vector3.ZERO
	t._bare = true
	t.hands[0].go(t._fingers_in, 0.45, Vector3(0.02, 0, -0.04))
	t.tilt = Vector3(-0.10, 0, 0)
	if not await t.rest(0.46, run): return STOPPED
	t._bits_gone(true)
	if not await t.rest(0.10, run): return STOPPED
	t.hands[0].go(rests.bind(t, 0), 0.45)
	t._bare = false
	return HAD if await t._chew(4, run) else STOPPED


## gets up again, its place is free. Then it pays, or stays, or goes: see _what_now in guests.gd
static func ends(t: Traveler) -> void:
	var run := t.new_run()
	t._bits_gone(false)
	t.reaching = false
	t.state = "rising"
	t.see(null)
	t.lean = Vector3.ZERO
	t.tilt = Vector3.ZERO
	if t.is_down() and not await t._get_up(run): return
	t.feast = {}
	t.hands_free(0.5)
	t.state = "gave"


## leans over as far as its arm is short of the food, to that side
static func _over_to(t: Traveler, there: Vector3) -> Vector3:
	var q := t.global_transform.affine_inverse() * there + Vector3(0.03, 0.09, 0.06) - t.puppet.joint("arm_R")
	var short := q.length() - t.puppet.arm_length() * 0.86
	if short <= 0.0:
		return Vector3.ZERO
	var side := Vector2(q.x, -q.z).normalized() * minf(short / 0.27, 0.66)
	return Vector3(maxf(side.y, 0.0), 0.0, side.x)


static func _top(t: Traveler) -> float:
	var tray: Variant = t.feast.tray
	return (tray.global_position.y if is_instance_valid(tray) else t.global_position.y + 0.62) - t.global_position.y


## the right hand over the food, fingertips on it. `up`: so much higher, and nearer to itself
static func _at(t: Traveler, there: Vector3, up: float) -> Transform3D:
	var p := t.global_transform.affine_inverse() * there
	return t.grip(0, p + Vector3(0.030, 0.085, 0.060) * t.puppet.small + Vector3(0, up, up), Vector3(-0.22, -0.95, -0.42), Vector3(-0.35, -0.30, 1.0))


## between two handfuls: the left hand on the edge of the table, the right one on its thigh, or on the edge too if it stands
static func rests(t: Traveler, s: int) -> Transform3D:
	if t.feast.is_empty():
		return t.hang(s)
	if s == 0 and t.feast.low:
		return t.on_thigh(0)
	var k: float = Puppet.SIGN[s]
	var at := Vector3(k * 0.20 * t.puppet.small, _top(t) + 0.030 * t.puppet.small, -t.feast.edge + 0.055 * t.puppet.small)
	if not _room(t, s, at):
		return t.on_thigh(s) if t.feast.low else t.hang(s)
	return t.grip(s, at, Vector3(-k * 0.30, -0.10, -1.0), Vector3(-k * 0.1, -1.0, 0.1))


## nothing stands where that hand wants to lie: nobody leans on somebody else's plate. Looked at twice a second
static func _room(t: Traveler, s: int, at: Vector3) -> bool:
	var seen: Array = t.feast.get_or_add("room", [[-1000, true], [-1000, true]])[s]
	var now := Time.get_ticks_msec()
	if now - int(seen[0]) > 500:
		seen[0] = now
		seen[1] = true
		var p := t.global_transform * at
		for it: Item in (t.feast.tray as Item).kitchen.items if is_instance_valid(t.feast.tray) else []:
			if it != t.feast.tray and it.holders.is_empty() and absf(it.global_position.y - p.y) < 0.20 and Vector2(it.global_position.x - p.x, it.global_position.z - p.z).length() < it.round_part() + 0.055:
				seen[1] = false
				break
	return seen[1]
