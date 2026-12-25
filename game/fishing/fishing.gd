class_name Fishing
extends Node3D
## The pond's part of the kitchen: the rods and their stand, what lives in the water, and what fish and rods tell each other.
## The host thinks for the fish. Whoever holds a rod decides what happens on its line, because only they feel it without a delay.

const RODS := 4
const FIRST := 6900              # numbers of the rods: below everybody's own ones, above what lies on the table

var kitchen: Kitchen
var rods: Array[FishingRod] = []
var shoal: Shoal
var level := -INF
var _waters: Array[Node] = []
var _middle := Vector2.ZERO
var _next := 0.0                 # seconds until the friends hear about the fish again
var _was := {}                   # cook -> how high they were over the ground, and seconds until their noise counts again


func _ready() -> void:
	var pond: Dictionary = Clearing.camp().get("pond", {})
	if pond.is_empty():                                      # no pond yet in this forest
		return
	level = pond.level
	_middle = Vector2(pond.middle[0], pond.middle[1])
	var line := PackedVector2Array()
	for p: Array in pond.outline:
		line.append(Vector2(p[0], p[1]))
	shoal = Shoal.new()
	shoal.fishing = self
	shoal.live_in(line)
	add_child(shoal)
	for i in RODS:
		var r: FishingRod = kitchen.make("rod", FIRST + i, _stands(i))
		r.fishing = self
		r.shelve(true)
		rods.append(r)
	var b := Bucket.new()                                    # one that belongs to the pond
	b.setup("bucket", FIRST + 9, _beside(0.75, -1.25), kitchen)
	kitchen.add_item(b)


## they lean at the foot of the jetty, side by side
func _stands(i: int) -> Transform3D:
	var j: Dictionary = Clearing.camp().jetty
	var a := Vector2(j.from[0], j.from[1])
	var way := (Vector2(j.to[0], j.to[1]) - a).normalized()
	var side := Vector2(-way.y, way.x)
	var p := a - way * 0.55 + side * (float(j.width) * 0.5 + 0.30 + i * 0.16)
	var b := Basis(Vector3.UP, atan2(-way.x, -way.y)) * Basis(Vector3.BACK, 0.05 * (i - 1.5)) * Basis(Vector3.RIGHT, 1.32)
	return Transform3D(b, Vector3(p.x, kitchen.floor_at(p, -INF) + 0.42, p.y))


## a place on the ground at the jetty's foot: so far back from it and so far to its right
func _beside(back: float, right: float) -> Transform3D:
	var j: Dictionary = Clearing.camp().jetty
	var a := Vector2(j.from[0], j.from[1])
	var way := (Vector2(j.to[0], j.to[1]) - a).normalized()
	var p := a - way * back + Vector2(-way.y, way.x) * right
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.y)), Vector3(p.x, kitchen.floor_at(p, -INF) + 0.004, p.y))


func rod(id: int) -> FishingRod:
	var i := id - FIRST
	return rods[i] if i >= 0 and i < rods.size() else null


# ---------------------------------------------------------------- the water

func water_at(p: Vector3) -> float:
	if _waters.is_empty():
		_waters = get_tree().get_nodes_in_group("water")
	var best := -INF
	for w in _waters:
		best = maxf(best, w.water_at(p))
	return best


## what a string or a fish comes to lie on there
func low_at(p: Vector3) -> float:
	var w := water_at(p)
	return w if w > -INF else kitchen.floor_at(Vector2(p.x, p.z), -INF)


## the nearest way into the water from here, INF away: nothing
func to_water(p: Vector3, most := 5.0) -> Vector3:
	for r: float in [0.5, 1.0, 1.6, 2.4, 3.4, 4.6]:
		if r > most:
			break
		for k in 16:
			var d := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
			if water_at(p + d * r) > -INF:
				return d
	return Vector3.ZERO


## is anybody near enough to see it? If not, the pond sleeps
func awake() -> bool:
	return kitchen.cooks.values().any(func(c: Cook) -> bool: return _middle.distance_to(c.place) < 38.0) or rods.any(func(r: FishingRod) -> bool: return r.state != FishingRod.AIR)


func touch(p: Vector3, strong: float) -> void:
	for w in _waters:
		w.touched(p, strong)


# ---------------------------------------------------------------- everybody hears the same

## One step of the fishing, for everybody. The same function runs here and at every friend's, so nobody sees something else
func tell(what: String, a: Array) -> void:
	_step(what, a)
	if kitchen.linked() and multiplayer.get_peers():
		_hear.rpc(what, a)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear(what: String, a: Array) -> void:
	if a.is_empty() or not a[0] is int:
		return
	var who := multiplayer.get_remote_sender_id()
	var it := kitchen.thing(a[0])
	if who == 1 or it and (it.boss == who or not it.holders.is_empty() and it.holders[0].cook.peer == who) or what in FREE:
		_step(what, a)


const FREE := []                 # steps anybody may tell about a thing that isn't theirs


func _step(what: String, a: Array) -> void:
	var r := rod(a[0])
	var c := kitchen.thing(a[0]) as Catch
	match what:
		"cast":
			r.on_cast(a[1], a[2])
		"tug":
			r.on_tug()
			if kitchen.host():
				r.lonely += 1.5
				for s in shoal.fish:
					if s.rod == r.id and s.mode == Shoal.ROUND:
						s.t += 0.7
		"back":
			r.on_back()
			if a[1] and kitchen.host():                        # torn away under its nose
				shoal.scare(Vector2(r.float_at.x, r.float_at.z), 1.6)
		"nose", "bite", "eaten":
			r.heard(what, a[1], a[2])
		"hook":
			r.on_hook(a[1])
			if kitchen.host():
				var s := shoal.fish[a[1]]
				if s.rod == r.id and s.mode in [Shoal.NOSE, Shoal.BITE]:
					s.mode = Shoal.HOOKED
					s.t = 0.0
				else:                                             # it had just gone
					tell("lose", [r.id])
		"lose":
			var i := r.number
			r.on_lose()
			if kitchen.host() and i >= 0 and shoal.fish[i].rod == r.id:
				shoal._leave(shoal.fish[i], true)
		"lift":
			_lift(r, a[1], a[2], a[3], a[4])
		"drop":
			r.on_drop(a[1], a[2], kitchen.thing(a[3]) if a[3] >= 0 else null)
		"loose":
			r.on_loose(a[1])
		"in":
			var v := kitchen.thing(a[1])
			if c and v:
				c.stand_in(v, a[2])
				Sfx.play("splash" if kitchen.ask("wet", v) else "soft", v.global_position, 0.7)
				Sfx.play("wood", v.global_position, 0.4, 0.8)
		"out":
			if c:
				c.fall_out(a[1])
		"swam":
			if c:
				_swam(c)


func _lift(r: FishingRod, id: int, size: int, at: Vector3, v: Vector3) -> void:
	var i := r.number
	var c: Catch = kitchen.make(Shoal.SIZES[size], id, Transform3D(Basis(), at))
	c.fishing = self
	c.set_boss(r.boss)
	r.on_lift(c, v)
	if v != Vector3.ZERO and c.mine():
		c.fly(v, Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9)))
	if kitchen.host() and i >= 0:
		var s := shoal.fish[i]
		s.mode = Shoal.GONE
		s.rod = -1
		s.t = 0.0


## how hard it pulls, from whoever holds the rod
func stream(b: PackedByteArray) -> void:
	if multiplayer.get_peers():
		_hear_rod.rpc(b)


@rpc("any_peer", "unreliable_ordered", "call_remote", 5)
func _hear_rod(b: PackedByteArray) -> void:
	if b.size() == FishingRod.NEWS and b.decode_u8(0) < rods.size():
		var r := rods[b.decode_u8(0)]
		if r.boss == multiplayer.get_remote_sender_id():
			r.hear_news(b)


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _hear_shoal(b: PackedByteArray) -> void:
	if shoal:
		shoal.hear(b)


# ---------------------------------------------------------------- fish and rods

## how much a fish of this size likes what is in the hood, about 0 to 1.5
func likes(_size: int, _bait: String) -> float:
	return 1.0


func _process(dt: float) -> void:
	if shoal == null:
		return
	var up := awake()
	shoal.visible = up
	if not up:
		return
	if kitchen.host():
		_noise(dt)
		shoal.think(minf(dt, 0.05))
		_next -= dt
		if _next <= 0.0 and kitchen.linked() and multiplayer.get_peers():
			_next = 0.2
			_hear_shoal.rpc(shoal.news())
	shoal.show_all(dt)


## somebody jumps on the jetty, or runs through the shallow water
func _noise(dt: float) -> void:
	for c: Cook in kitchen.cooks.values():
		var w: Array = _was.get_or_add(c.peer, [0.0, 0.0, c.place])
		var fast: float = c.place.distance_to(w[2]) / maxf(dt, 0.001)
		var fell: bool = w[0] > 0.10 and c.air < 0.03
		w[1] = maxf(0.0, w[1] - dt)
		if w[1] <= 0.0 and (fell or fast > 4.6) and to_water(Vector3(c.place.x, 0, c.place.y), 1.7) != Vector3.ZERO:
			w[1] = 0.6
			shoal.scare(c.place, 6.0 if fell else 3.0)
		w[0] = c.air
		w[2] = c.place


## the host to everybody: what goes on at this hood
func say(r: FishingRod, what: String, i: int, x: float) -> void:
	tell(what, [r.id, i, x])


## the float lies on the water, everybody notices that themselves
func landed(r: FishingRod) -> void:
	if kitchen.host():
		r.lonely = 0.0
		shoal.scare(Vector2(r.float_at.x, r.float_at.z), 0.9)


# ---------------------------------------------------------------- fish on land

const PLACES := 7                # so many tails fit into one bucket

func takes_fish(v: Item) -> bool:
	return v is Bucket and _in(v).size() < PLACES


func _in(v: Item) -> Array[Item]:
	return kitchen.items.filter(func(o: Item) -> bool: return o is Catch and o.pail == v)


func put_in(c: Catch, v: Item) -> void:
	var used := _in(v).map(func(o: Catch) -> int: return o.place)
	var n := 0
	while n in used:
		n += 1
	tell("in", [c.id, v.id, n])


func swam_off(c: Catch) -> void:
	tell("swam", [c.id])


func _swam(c: Catch) -> void:
	var p := c.global_position
	touch(p, 1.0)
	Sfx.play("splash", p, 0.9)
	var size := Shoal.SIZES.find(c.kind)
	kitchen.remove_item(c.id)
	if not kitchen.host():
		return
	for s in shoal.fish:
		if s.mode == Shoal.GONE and s.size == size:
			s.at = Vector2(p.x, p.z)
			shoal._leave(s, true)
			s.seen = 0.5
			break


# ---------------------------------------------------------------- friends who come later

func pack() -> Dictionary:
	return {fish = shoal.news()} if shoal else {}


func unpack(w: Dictionary) -> void:
	if shoal and w.has("fish"):
		shoal.hear(w.fish, true)
	for o in kitchen.items:
		if o is Catch:
			o.fishing = self
