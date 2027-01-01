class_name Yum
extends Acts
## Sitting on a log, and what everybody sees and hears of it when a cook eats. The motions are input/jobs/yum_bench.gd and yum_eat.gd,
## how a friend's body sits is travelers/runner.gd, how food gets smaller is travelers/ware.gd.
##
## A cook sits anywhere on a log where there is room, not on one of the travelers' own places, and better between two of them than on one.
## Others ask cook_near(place, far): does a cook sit there?

const APART := 0.50              # metres from one cook to the next, or to a traveler,
const SMALL := 0.42              # or to a child or a cat
const REST := 0.25               # from the end of the log
const LONG := 1.2                # shorter ones are no benches
const LOW := 0.22                # the top of the log over the ground: lower is nothing to sit on,
const HIGH := 0.95               # higher nobody gets up to
const FAR := 0.95                # so far it may move you along the log from where you pointed
const DOWN := 0.42               # seconds until you sit
const CAMP := 5.0                # metres round the fire: there one looks into it

const CHEW := 0.38               # seconds after a bite,
const GULP := 1.15               # and then it is down, if no other one follows
const HELD := 0.42               # so long a morsel is between the fingers
const TOAST := 0.80              # so long a cup stays lifted
const LATER := 0.55              # until the face, or the smoke

var seats := {}                  # who -> [number of the log, metres along it, which side the feet are: 1 or -1]
var _come := {}                  # who -> {t: seconds since, from: where from}
var _mouths := {}                # who -> seconds since the last bite
var heard := {}                  # what has happened so far, and how often: for tests
var toasts := {}                 # number of a cup -> [where it is lifted to, seconds]
var _morsels := []               # [what is seen, who, which hand, seconds]
var _soon := []                  # [seconds, what to do]


# ------------------------------------------------------------ places on a log

## [number, metres along] of the log under this place of the world, or []
func log_at(p: Vector3) -> Array:
	var bars: Array = Clearing.camp().bars
	for i in bars.size():
		var on := Clearing._along(bars[i], Vector2(p.x, p.z))
		var b: Dictionary = bars[i]
		var axis := lerpf(b.a[1], b.b[1], on.x)
		if on.y < b.r + 0.06 and p.y > axis - 0.12 and p.y < axis + b.r + 0.10 and long(i) >= LONG:
			var top := axis + float(b.r) - Clearing.high(Vector2(p.x, p.z) + _side(i, 1.0) * (float(b.r) + 0.3))
			if top > LOW and top < HIGH:
				return [i, on.x * long(i)]
	return []


func long(i: int) -> float:
	var b: Dictionary = Clearing.camp().bars[i]
	return Vector2(b.a[0], b.a[2]).distance_to(Vector2(b.b[0], b.b[2]))


func _side(i: int, side: float) -> Vector2:
	var b: Dictionary = Clearing.camp().bars[i]
	return Vector2(b.b[2] - b.a[2], b.a[0] - b.b[0]).normalized() * side


func _on(i: int, along: float) -> Vector3:
	var b: Dictionary = Clearing.camp().bars[i]
	var t := along / long(i)
	return Vector3(lerpf(b.a[0], b.b[0], t), lerpf(b.a[1], b.b[1], t) + float(b.r), lerpf(b.a[2], b.b[2], t))


## The nearest free place on that log for this cook who points there: [number, metres, side], or []
func room(who: int, i: int, along: float) -> Array:
	var taken := _taken(i, who)
	var free := _travelers_seats(i, taken)
	var best := []
	var least := FAR
	for k in range(ceili(REST / 0.05), floori((long(i) - REST) / 0.05) + 1):
		var s := k * 0.05
		if taken.any(func(o: Array) -> bool: return absf(o[0] - s) < o[1]):
			continue
		var far := absf(s - along)
		if far > FAR:
			continue
		if free.any(func(o: float) -> bool: return absf(o - s) < 0.45):      # a traveler could sit there: only if you mean it
			far += 0.22
		if far < least:
			least = far
			best = [i, s]
	if best:
		var p := _on(i, best[1])
		var to := Clearing.CAMP
		if Vector2(p.x - to.x, p.z - to.z).length() > CAMP:
			to = kitchen.cooks[who].head
		best.append(1.0 if _side(i, 1.0).dot(Vector2(to.x - p.x, to.z - p.z)) >= 0.0 else -1.0)
	return best


## who sits on that log or is on the way to it: [metres along, how much room they need]
func _taken(i: int, but: int) -> Array:
	var out := []
	for who: int in seats:
		if who != but and seats[who][0] == i:
			out.append([seats[who][1], APART])
	var b: Dictionary = Clearing.camp().bars[i]
	var g := kitchen.get_node_or_null("Guests") as Guests
	if g:
		for t: Traveler in g.who.values():
			if t.state in ["leaving", "away"]:
				continue
			var own: Variant = t.get("seat_spot")                # a child sits beside a numbered place
			var small: bool = own is Dictionary and own.has("on")
			var at: Vector3 = own.on if small else g.seats[t.seat_no].at if t.seat_no >= 0 and t.seat_no < g.seats.size() else Vector3.INF
			var on := Clearing._along(b, Vector2(at.x, at.z)) if at != Vector3.INF else Vector2(0, 9)
			if on.y < b.r + 0.55:
				out.append([on.x * long(i), SMALL if small else APART])
	var cats := kitchen.get_node_or_null("Cats")
	if cats:
		for c: Node in cats.cats:
			var p: Vector2 = c.kit.goal()
			var on := Clearing._along(b, p)
			if on.y < 0.1:
				out.append([on.x * long(i), SMALL * 0.75])
	return out


func _travelers_seats(i: int, taken: Array) -> Array:
	var b: Dictionary = Clearing.camp().bars[i]
	var out := []
	for s: Dictionary in Clearing.camp().seats:
		if int(s.log) == i:
			var on := Clearing._along(b, Vector2(s.at[0], s.at[2])).x * long(i)
			if not taken.any(func(o: Array) -> bool: return absf(o[0] - on) < 0.1):
				out.append(on)
	return out


## does a cook sit so near to this place?
func cook_near(place: Vector3, far: float) -> bool:
	for who: int in seats:
		var p := _on(seats[who][0], seats[who][1])
		if Vector2(p.x - place.x, p.z - place.z).length() < far:
			return true
	return false


# ------------------------------------------------------------ sitting

## what this cook sits on, in the world: on the bark, looking ahead
func place_of(who: int) -> Transform3D:
	var to := final_place(who)
	var c: Dictionary = _come.get(who, {})
	if c.is_empty() or c.t >= DOWN:
		return to
	var e := smoothstep(0.0, 1.0, c.t / DOWN)
	to.origin = (c.from as Vector3).lerp(to.origin, e) + Vector3.UP * 0.05 * sin(PI * e)
	return to


func final_place(who: int) -> Transform3D:
	var s: Array = seats[who]
	var p := _on(s[0], s[1])
	var out := _side(s[0], s[2])
	var fire := Vector2(Clearing.CAMP.x - p.x, Clearing.CAMP.z - p.z)
	if fire.length() < CAMP:
		out = (out + fire.normalized() * 0.5).normalized()
	return Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.y)), p)


func _may_sit(who: int, i: int, along: float, side: float) -> bool:
	return i >= 0 and i < Clearing.camp().bars.size() and absf(side) == 1.0 and along >= REST - 0.01 and along <= long(i) - REST + 0.01 \
			and not _taken(i, who).any(func(o: Array) -> bool: return absf(o[0] - along) < o[1] - 0.03)


func _do_sit(who: int, i: int, along: float, side: float) -> void:
	if not kitchen.cooks.has(who) or not _may_sit(who, i, along, side):
		return
	var c: Cook = kitchen.cooks[who]
	seats[who] = [i, along, side]
	_come[who] = {t = 0.0, from = c.head - Vector3(0, Cook.SITS + Cook.ON_LOG, 0), knocked = false}
	_seat(who)


func _seat(who: int) -> void:
	var c: Cook = kitchen.cooks.get(who)
	if c:
		c.sits = place_of.bind(who)
		c.on_log = Clearing.camp().bars[seats[who][0]]
		c.gets_out = Callable()                                # not while the step that brought you here still goes on


func _do_up(who: int) -> void:
	if not seats.has(who):
		return
	var at := final_place(who)
	seats.erase(who)
	_come.erase(who)
	var c: Cook = kitchen.cooks.get(who)
	if c == null or c.on_log.is_empty():
		return
	c.on_log = {}
	if not _mine(c):                                         # somebody wheels it about by now
		return
	c.sits = Callable()
	c.gets_out = Callable()
	if c.local:                                                # on its feet before the log, and the eyes come up from where they are
		var was := c.head
		var p := at.origin - at.basis.z * 0.52
		c.place = kitchen.room_for(c.place, Vector2(p.x, p.z), Clearing.high(Vector2(p.x, p.z)))
		c.stride.feet = Clearing.high(c.place)
		c.stride.standing = true
		c._bend = was - Vector3(c.place.x, Cook.TALL + c.stride.feet, c.place.y)
		c._bend_v = Vector3.ZERO
		if kitchen.flat:
			kitchen.flat._bend_was = c._bend


func _mine(c: Cook) -> bool:
	return c.sits.is_valid() and c.sits.get_object() == self


func sits_here(c: Cook) -> bool:
	return seats.has(c.peer) and _mine(c)


func _look_after(dt: float) -> void:
	for who: int in seats.keys():
		var c: Cook = kitchen.cooks.get(who)
		if c == null:
			seats.erase(who)
			_come.erase(who)
			continue
		if not c.sits.is_valid():                              # came in with a late friend's news
			_come[who] = {t = DOWN, from = c.head, knocked = true}
			_seat(who)
		elif not _mine(c):
			if c.local:
				act("up", [])
			continue
		var s: Dictionary = _come[who]
		s.t += dt
		if s.t > DOWN * 0.8 and not s.knocked:
			s.knocked = true
			Sfx.play("leather", place_of(who).origin, 0.9)
			Sfx.play("wood", place_of(who).origin, 0.25, 0.7)
		if c.local and not c.gets_out.is_valid() and s.t > DOWN and (kitchen.flat == null or kitchen.flat.walk.length() < 0.3):
			c.gets_out = func() -> void: act("up", [])


func _exit_tree() -> void:
	for who: int in seats:
		var c: Variant = kitchen.cooks.get(who)
		if is_instance_valid(c) and _mine(c):
			c.sits = Callable()
			c.gets_out = Callable()
			c.on_log = {}


func pack() -> Dictionary:
	return {seats = seats.duplicate(true)}


func unpack(w: Dictionary) -> void:
	for who: int in seats.keys():
		if w.seats.get(who, []) != seats[who]:
			_do_up(who)
	for who: int in w.seats:
		seats[who] = w.seats[who]


# ------------------------------------------------------------ eating

## Is there something to eat in it? Gives how: "bite", "sip", "scoop", "pop" (all at once), "chunk" (a raw or roasted piece that is bitten off), or ""
func way(it: Item) -> String:
	if it == null or it.shelved or it.card.has("two"):
		return ""
	if it is Food:
		if it.on_body or it.kind in HARD:
			return ""
		return "pop" if small(it) else "chunk"
	if it.kind in POPS:
		return "pop"
	if not Ware.can(it) or Feast.is_for(it):
		return ""
	var how: String = Ware.of(it).how
	if how == "bite":
		return "bite" if Ware.eaten(it) < 0.98 else ""
	var g := kitchen.get_node_or_null("Guests") as Guests
	if g == null or it.has_meta("shut"):
		return ""
	if how == "sip" and wet(it):
		return "sip"
	return "scoop" if not g.food_in(it).is_empty() else ""


const HARD := ["bone", "chicken_bone", "pomegranate_rind"]
const POPS := ["walnut", "soft_egg"]      # small foods that are never cut


func small(it: Food) -> bool:
	return not it.ops.is_empty() or it.volume() < 1.6e-5 or 2.0 * (it.box()[0] as Vector3)[(it.box()[0] as Vector3).max_axis_index()] < 0.045


func wet(it: Item) -> bool:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	return l != null and l.brews.has(it.id) and l.brews[it.id].amount() > 4.0


## so much of it is gone. The one who holds it lets it vanish when that is all
func _do_bite(_who: int, id: int, share: float) -> void:
	var it := kitchen.thing(id)
	if it == null or not Ware.can(it):
		return
	Ware.bite_off(it, clampf(share, 0.0, 1.0))
	if share >= 1.0:
		it.skin.visible = false


## it is in somebody's mouth
func _do_gone(_who: int, id: int) -> void:
	if kitchen.thing(id):
		kitchen.thing(id).skin.visible = false


func _do_sip(_who: int, id: int, part: float) -> void:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	var it := kitchen.thing(id)
	if kitchen.host() and l and it:                             # it tells the others by itself
		l.drink(it, clampf(part, 0.0, 1.0))


## Fingers take some of what lies on a plate: these pieces, or so much of the heap
func _do_pinch(who: int, hand: int, id: int, ids: PackedInt32Array, share: float) -> void:
	var it := kitchen.thing(id)
	if it == null or not kitchen.cooks.has(who):
		return
	var seen := Node3D.new()
	if ids:
		var n := 0
		for one in ids:
			var o := kitchen.thing(one)
			if o == null or o.inside != it and o.carrier != it and kitchen.vessel_at(o.global_position, o) != it:
				continue
			var m := MeshInstance3D.new()
			m.mesh = o.skin.mesh
			m.material_override = o.skin.material_override
			m.basis = o.global_basis
			m.position = Vector3(cos(n * 2.4), 0.4 * n, sin(n * 2.4)) * 0.012 * minf(n, 3) - o.global_basis * o.shapes_middle()
			seen.add_child(m)
			o.skin.visible = false
			n += 1
			if kitchen.host():
				kitchen.vanish(o)
	else:
		seen.add_child(_handful(it))
		Ware.less(it, clampf(share, 0.0, 1.0))
	add_child(seen)
	_morsels.append([seen, who, clampi(hand, 0, 1), 0.0])
	Sfx.play("grab", it.global_position, 0.35)


func _handful(it: Item) -> Node3D:
	for p in kitchen.parts:
		var some: Node3D = p.handful(it) if p.has_method("handful") else null
		if some:
			return some
	return lump(Ware.lump_of(it, Ware.of(it, "scoop").lump))


static func lump(c: Color, big := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Traveler._bit_mesh()
	var p := StandardMaterial3D.new()
	p.albedo_color = c
	p.roughness = 1.0
	p.metallic_specular = 0.0
	m.material_override = p
	m.scale = Vector3.ONE * big
	return m


## A bite, a sip: what one hears, how the head nods, and at the first one what it tastes like. `word`: one of Face.FACES or "".
func _do_munch(_who: int, eater: int, sound: String, loud: float, word: String, colour: Color) -> void:
	var c: Cook = kitchen.cooks.get(eater)
	if c == null or not sound in ["bite", "crust", "grab", "slurp", "gulp", "soft"]:
		return
	heard[sound] = heard.get(sound, 0) + 1
	Sfx.play(sound, c.head, clampf(loud, 0.0, 1.0))
	c.chews = 0.0 if sound in ["slurp", "gulp"] else 0.75
	_mouths[eater] = 0.0 if c.chews > 0.0 else CHEW + 0.01
	if word in Face.FACES:
		_soon.append([LATER, _thinks.bind(eater, word, colour)])


func _thinks(eater: int, word: String, colour: Color) -> void:
	var c: Cook = kitchen.cooks.get(eater)
	if c == null:
		return
	if Tasting.at(kitchen):
		Tasting.at(kitchen)._tell(-1, eater, word, PackedStringArray())
	var out := -c.gaze().z
	var from := c.head + out * 0.20 + Vector3.DOWN * 0.10
	match word:
		"spicy", "burnt", "hot":
			add_child(Puff.new(from, out, word != "hot"))
			Sfx.play("puff", from, 0.8)
		"disgusted", "salty":                                    # out with it
			Sfx.play("puff", from, 1.0, 1.15)
			var l := kitchen.get_node_or_null("Liquids") as Liquids
			for i in 9 if l else 0:
				var wide := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * 0.30
				l.drops.drop(from, (out + wide) * randf_range(1.0, 2.0) + Vector3.UP * 0.6, randf_range(0.004, 0.009), colour)


## Two cups are lifted to each other. Whoever holds the other one lifts it too, as long as that hand has nothing else to do: yum_eat.gd, hover()
func _do_toast(_who: int, a: int, a_at: Vector3, b: int, b_at: Vector3) -> void:
	toasts[a] = [a_at, 0.0]
	toasts[b] = [b_at, 0.0]


## Where they meet: between the two of them and before both, so that no arm goes through anybody. [for the first cup, for the second]
func between(c: Cook, o: Cook, a: Item, b: Item) -> Array:
	var ahead := c.facing() * Vector3.FORWARD + Basis(Vector3.UP, final_place(o.peer).basis.get_euler().y if seats.has(o.peer) else o.yaw) * Vector3.FORWARD
	if seats.has(c.peer):                                       # your eyes are on them, but your lap is still before you
		ahead = final_place(c.peer).basis * Vector3.FORWARD * 2.0
	var way := o.head - c.head
	way.y = 0.0
	way = way.normalized()
	ahead -= way * ahead.dot(way)
	var m := (c.head + o.head) * 0.5 + ahead.limit_length(1.0) * 0.40 + Vector3.DOWN * 0.24
	var wa := Ware.of(a)
	var wb := Ware.of(b)
	return [m - way * (float(wa.get("wide", 0.04)) + 0.002) - Vector3.UP * float(wa.get("high", 0.07)), m + way * (float(wb.get("wide", 0.04)) + 0.002) - Vector3.UP * float(wb.get("high", 0.07))]


## two cups meet
func _do_clink(who: int, a: int, b: int) -> void:
	var one := kitchen.thing(a)
	var two := kitchen.thing(b)
	if one == null or two == null:
		return
	heard.clink = heard.get("clink", 0) + 1
	var at := (one.global_position + two.global_position) * 0.5 + Vector3.UP * 0.05
	Sfx.play("wood" if one.card.get("sound", "") == "wood" else "clay", at, 1.0, 1.35)
	Sfx.play("drip", at, 0.6)
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	for it: Item in [one, two]:
		if l and l.brews.has(it.id):
			l.drops.splash(it.global_position + Vector3.UP * (float(Ware.of(it).get("high", 0.07)) + 0.005), l.brews[it.id].colour(), 0.75, 0.02, 0.8)
		for h in it.holders:
			if Tasting.at(kitchen):
				Tasting.at(kitchen)._tell(-1, h.cook.peer, "delighted", PackedStringArray())
	if kitchen.cooks.has(who):
		Sfx.buzz(20)


func _process(dt: float) -> void:
	_look_after(dt)
	for c: Cook in kitchen.cooks.values():
		c.chews = maxf(0.0, c.chews - dt)
	for who: int in _mouths.keys():
		if not kitchen.cooks.has(who):
			_mouths.erase(who)
			continue
		var was: float = _mouths[who]
		_mouths[who] += dt
		if was < CHEW and _mouths[who] >= CHEW:
			Sfx.play("chew", kitchen.cooks[who].head, 0.7)
		if _mouths[who] >= GULP:
			Sfx.play("gulp", kitchen.cooks[who].head, 0.7)
			_mouths.erase(who)
	for id: int in toasts.keys():
		toasts[id][1] += dt
		if toasts[id][1] > TOAST:
			toasts.erase(id)
	for m: Array in _morsels.duplicate():
		m[3] += dt
		var c: Cook = kitchen.cooks.get(m[1])
		if c == null or m[3] > HELD:
			m[0].queue_free()
			_morsels.erase(m)
			continue
		m[0].global_position = c.hands[m[2]].shown * PINCH
	for s: Array in _soon.duplicate():
		s[0] -= dt
		if s[0] <= 0.0:
			_soon.erase(s)
			(s[1] as Callable).call()


const PINCH := Vector3(0, -0.055, -0.105)      # between the fingertips of a hand that squeezes something small
