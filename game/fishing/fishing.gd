class_name Fishing
extends Node3D
## The pond's part of the kitchen: the rods and their stand, what lives in the water, and what fish and rods tell each other.
## The host thinks for the fish. Whoever holds a rod decides what happens on its line, because only they feel it without a delay.

const RODS := 4
const GROUPS := ["bread", "dough", "green", "meat", "cooked", "other", "fish"]      # its number is sent: new ones go to the end
## how much each fish likes it: small, bunni, carp, the old one, shabbout, the giant. An empty hood is better than nothing for the small ones
const LIKES := {
	"": [1.0, 0.30, 0.12, 0.0, 0.10, 0.0],
	"bread": [1.7, 0.6, 0.6, 0.0, 0.5, 0.0],
	"dough": [0.8, 0.5, 1.8, 0.0, 1.1, 0.0],
	"green": [0.4, 1.8, 0.4, 0.0, 1.7, 0.0],
	"meat": [0.5, 0.4, 1.7, 0.0, 0.7, 0.3],
	"cooked": [0.5, 0.6, 0.7, 1.8, 0.5, 0.0],
	"other": [0.8, 0.8, 0.6, 0.0, 0.5, 0.0],
	"fish": [0.0, 0.0, 0.3, 0.0, 0.3, 1.8],
}
const SORTS := {fish = ["small_fish", "bunni", "carp", "carp_open", "shabbout", "shrimp", "mangar_front", "mangar_middle", "mangar_loin", "mangar_tail"],
	bread = ["bread", "flatbread", "loaf", "samoon", "rice", "noodles", "bulgur", "flour"], dough = ["dough", "minced", "mince"], meat = ["meat", "beef", "lamb", "chicken", "tail_fat", "lamb_ribs", "brisket", "short_ribs", "beef_shank", "lamb_shank", "liver", "turkey", "quail", "venison", "camel", "sausage", "pastirma", "chicken_fillet", "hen_wing", "turkey_drum", "lamb_rack", "tomahawk"],
	green = ["parsley", "spinach", "mint", "dill", "thyme", "wild_garlic", "sorrel", "mushroom", "chanterelle", "penny_bun", "oyster_mushroom", "truffle", "vine_leaf", "berry", "blackberry", "raspberry", "blueberry", "walnut"]}
const HOURS := {morning = 1.25, day = 0.85, evening = 1.25, night = 0.9}      # they bite best at dawn and at dusk
const FIRST := 6900              # numbers of the rods: below everybody's own ones, above what lies on the table

var kitchen: Kitchen
var rods: Array[FishingRod] = []
var shoal: Shoal
var bowl: BaitBowl
var trunk := Vector2.ZERO        # where the old one lives
var level := -INF
var _waters: Array[Node] = []
var _middle := Vector2.ZERO
var _look := 0.0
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
	var j := _jetty()
	trunk = j.to + j.way * 4.9 - j.side * 2.7
	shoal.live_in(line)
	add_child(shoal)
	_stand()
	bowl = kitchen.make("bait_bowl", FIRST + 8, _beside(0.95, 1.10).translated(Vector3(0, 0.397, 0)))
	bowl.shelve(true)
	for i in RODS:
		var r: FishingRod = kitchen.make("rod", FIRST + i, _stands(i))
		r.fishing = self
		r.colour(Catch.HOODS[i])
		r.shelve(true)
		rods.append(r)
	_first.call_deferred()
	var b := Bucket.new()                                    # one that belongs to the pond
	b.setup("bucket", FIRST + 9, _beside(0.75, -1.25), kitchen)
	kitchen.add_item(b)


## where the jetty begins and ends, which way it goes, and what is to its right
func _jetty() -> Dictionary:
	var j: Dictionary = Clearing.camp().jetty
	var a := Vector2(j.from[0], j.from[1])
	var b := Vector2(j.to[0], j.to[1])
	var way := (b - a).normalized()
	return {from = a, to = b, way = way, side = Vector2(-way.y, way.x), half = float(j.width) * 0.5}


## out from under the planks, by the shortest way
func beside_jetty(p: Vector3) -> Vector3:
	var j := _jetty()
	var d: Vector2 = Vector2(p.x, p.z) - j.from
	var along := d.dot(j.way)
	var off := d.dot(j.side)
	var wide: float = j.half + 0.25
	var left: float = j.from.distance_to(j.to) + 0.15 - along
	if along < 0.0 or left < 0.0 or absf(off) > wide:
		return p
	var go: Vector2 = j.way * left if left < wide - absf(off) else j.side * (signf(off + 0.001) * wide - off)
	return p + Vector3(go.x, 0, go.y)


## the nearest place on the planks
func onto_jetty(p: Vector2) -> Vector2:
	var j := _jetty()
	var d: Vector2 = p - j.from
	return j.from + j.way * clampf(d.dot(j.way), 0.0, j.from.distance_to(j.to) - 0.36) + j.side * clampf(d.dot(j.side), -j.half + 0.22, j.half - 0.22)


## a place on the planks that far from a friend: where it was wanted, or else along the planks towards the land
func behind_on_jetty(friend: Vector2, want: Vector2, far: float) -> Vector2:
	var p := onto_jetty(want)
	if p.distance_to(friend) >= far - 0.02:
		return p
	var j := _jetty()
	var d := p - friend
	var off: float = d.dot(j.side)
	return onto_jetty(friend + j.side * off - j.way * sqrt(maxf(far * far - off * off, 0.0)))


## where something very big comes down that was pulled out by somebody here: on the grass before the jetty, or behind them
func landing(from: Vector3, cook: Vector2) -> Vector3:
	var j := _jetty()
	var back := (cook - Vector2(from.x, from.z)).normalized()
	var p: Vector2 = j.from - j.way * 2.6 - j.side * 0.5 if on_jetty(cook) else cook + back * 2.4
	if not on_jetty(cook) and water_at(Vector3(cook.x, 0, cook.y)) > -INF:      # they stand in the pond: on the nearest dry ground
		p = shore(cook)
		back = (p - cook).normalized()
	for i in 6:                                              # not into the stand, a tree or the water
		var q := kitchen.room_for(p, p)
		if q.distance_to(p) < 0.05 and water_at(Vector3(p.x, 0, p.y)) == -INF:
			break
		p = (q if q.distance_to(p) > 0.05 else p) + (back if not on_jetty(cook) else -j.way) * 0.5
	return Vector3(p.x, kitchen.floor_at(p, -INF) + 0.3, p.y)


## the nearest dry ground with room for something big, not on the planks
func shore(from: Vector2) -> Vector2:
	for r in range(2, 40):
		for k in 24:
			var way := Vector2.from_angle(k * TAU / 24.0)
			var p := from + way * r * 0.75
			if not [p, p + way * 1.2, p + way.orthogonal() * 0.9, p - way.orthogonal() * 0.9].any(func(q: Vector2) -> bool: return not _dry(q)):
				return p + way * 0.6
	return _jetty().from - _jetty().way * 2.6


func _dry(p: Vector2) -> bool:
	return water_at(Vector3(p.x, 0, p.y)) == -INF and not on_jetty(p) and kitchen.room_for(p, p).distance_to(p) < 0.05


func landwards(p: Vector2) -> Vector3:
	var d: Vector2 = (_jetty().from - p).normalized()
	return Vector3(d.x, 0, d.y)


func on_jetty(p: Vector2) -> bool:
	var j := _jetty()
	var d: Vector2 = p - j.from
	return d.dot(j.way) > -0.1 and d.dot(j.way) < j.from.distance_to(j.to) + 0.05 and absf(d.dot(j.side)) < j.half


## a place on the ground at the jetty's foot: so far back from it and so far to its right
## the same on the ground plan, for whoever brings the rods (evening/gifts.gd): then all of this isn't there yet
static func beside(back: float, right: float) -> Vector2:
	var j: Dictionary = Clearing.camp().jetty
	var a := Vector2(j.from[0], j.from[1])
	var way := (Vector2(j.to[0], j.to[1]) - a).normalized()
	return a - way * back + Vector2(-way.y, way.x) * right


func _beside(back: float, right: float) -> Transform3D:
	var j := _jetty()
	var p: Vector2 = j.from - j.way * back + j.side * right
	return Transform3D(Basis(Vector3.UP, atan2(-j.way.x, -j.way.y)), Vector3(p.x, kitchen.floor_at(p, -INF) + 0.004, p.y))


## they lean at the foot of the jetty, side by side, each in its forked branch
func _stands(i: int) -> Transform3D:
	var t := _beside(0.45, 1.72 + i * 0.30)
	return Transform3D(t.basis * Basis(Vector3.BACK, 0.05 * (i - 1.5)) * Basis(Vector3.RIGHT, 1.32), t.origin + Vector3.UP * 0.42)


## Forks, stump and trunk are one mesh: they never move
func _stand() -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(what: String, at: Transform3D) -> void:
		var n := Paint.part("res://fishing/art/tackle.glb", what)
		s.append_from(n.mesh, 0, at)
		n.free()
	for i in RODS:
		var t := _stands(i)
		var g := _beside(0.45, 1.72 + i * 0.30)
		var foot := g * Vector3(0, 0, -0.045)
		put.call("Fork", Transform3D(g.basis * Basis(Vector3.UP, [0.2, -0.3, 0.1, -0.15][i]).scaled(Vector3.ONE * [1.0, 0.95, 1.04, 0.97][i]), foot))
	put.call("Stump", _beside(0.95, 1.10))
	var j := _jetty()
	put.call("Trunk", Transform3D(Basis(Vector3.UP, atan2(-j.way.x, -j.way.y) + 1.15), Vector3(trunk.x, level - 0.07, trunk.y)))
	var m := MeshInstance3D.new()
	m.mesh = s.commit()
	m.material_override = Paint.mat("res://fishing/art/tackle.png")
	m.name = "Stand"
	add_child(m)
	var twin := m.duplicate() as MeshInstance3D              # and what the water shows of it
	twin.mesh = Mirror.above(m.mesh, level)
	twin.layers = Mirror.LAYER
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(twin)


## Where hazel grows (whatever is in the group "hazel"), the first rod is there from the start and the others are made by hand.
## In a forest without it all four stand there
func _first() -> void:
	if not is_inside_tree():                                 # a new cart has no rods yet: they went before this picture was over
		return
	if get_tree().get_nodes_in_group("hazel").is_empty():
		return
	for i in range(1, RODS):
		if rods[i].wound >= 1.0 and not rods[i].own_made:
			rods[i].make(-1.0)


## the fork somebody looks at, if it is one that `fits`
func fork_at(eye: Vector3, way: Vector3, fits: Callable) -> FishingRod:
	var best: FishingRod = null
	var near := 0.22
	for r in rods:
		if not fits.call(r):
			continue
		var a: Vector3 = r.home.origin
		var p := Geometry3D.get_closest_points_between_segments(eye, eye + way * 2.6, a, r.home * Vector3(0, 0, -1.2))
		if p[0].distance_to(p[1]) < near:
			near = p[0].distance_to(p[1])
			best = r
	return best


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
	if a.is_empty() or not a[0] is int or not kitchen.knows():
		return
	var who := multiplayer.get_remote_sender_id()
	var it := kitchen.thing(a[0])
	if who == 1 or it and (it.boss == who or not it.holders.is_empty() and it.holders[0].cook.peer == who) or what in FREE:
		_step(what, a)


signal step(what: String, a: Array)      # after each of them; for the tests, and for whoever wants to know what was caught

const FREE := ["stick", "wind", "unhood", "slap", "bait", "hug", "tugs"]      # steps anybody may tell about a thing that isn't theirs


func _step(what: String, a: Array) -> void:
	step.emit(what, a)
	var r := rod(a[0])
	var c := kitchen.thing(a[0]) as Catch
	match what:
		"stick":
			if r.wound < 0.0:
				r.own_made = true
				r.shelve(true)
				r.make(0.0)
			kitchen.remove_item(a[1])
			Sfx.play("wood", r.home.origin, 0.6, 1.2)
		"wind":
			if r.wound >= 0.0 and r.wound < 1.0:
				r.make(minf(1.0, r.wound + clampf(a[1], 0.0, 0.4)))
				Sfx.play("soft", r.home * Vector3(0, 0, -0.8), 0.25, 1.5)
				if r.wound >= 1.0:                                # its float and its hood drop down on the line
					r.line.push(Vector3.UP * 1.5)
					Sfx.play("puff", r.home * Vector3(0, 0, -1.9), 0.6, 1.3)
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
			_lift(r, a[1], a[2], a[3], a[4], a[5] if a.size() > 5 else [])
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
		"bait":
			if a[1] in GROUPS:
				bowl.put(a[1], a[2], a[3])
				Sfx.play("soft", bowl.global_position, 0.6)
				Sfx.play("wood", bowl.global_position, 0.3, 1.2)
		"tugs":
			if c is Giant:
				c.pulls(a[2], a[1])
			elif c and not (a[2] == kitchen.me()):
				c.tug(a[1], c.global_position)
		"hug":
			if c is Giant:
				c.hugged(a[1], a[2])
		"flop":
			if c is Giant:
				c.on_flop(a[1], a[2])
		"snatch":
			_snatched(r, a[1])
		"unhood":
			if c is Giant:
				_unhood_giant(c, a[1], a[2])
			elif c:
				_unhood(c, a[1], a[2])
		"slap":
			if c:
				c._burst = 0.7
				c.life = minf(1.0, c.life + 0.05)
				Sfx.play("flop", c.global_position, 1.3)
				Sfx.play("slap", c.global_position, 0.6, 1.1)
				if float(c.card.long) > 0.5 and kitchen.cooks.has(a[1]) and not (kitchen.cooks[a[1]] as Cook).sits.is_valid():      # with one of the long ones nobody stays on their feet
					(kitchen.cooks[a[1]] as Cook).sit(1.3)
		"crew":
			r.on_crew(a[1])


## Plop: the front comes off with the hood, and a clean fish is left for the knife. `ids`: numbers for that, and one for the hood
func _unhood(c: Catch, ids: Array, v: Vector3) -> void:
	var at := c.global_transform
	var who := c.boss
	var many := ids.size() - 1
	for i in many:
		var t := at.translated_local(Vector3(0, 0, (i - (many - 1) * 0.5) * 0.30)) if many > 1 else at
		t = t * Transform3D(Basis(Vector3.BACK, 1.35), Vector3.ZERO)      # it lies down on its side
		var n := kitchen.make(Catch.FOODS[c.kind], ids[i], t)
		n.set_boss(who)
		n.home = Transform3D(Basis(), Places.on_counter("tray_1", 0.1).origin + Vector3(-0.15 + 0.25 * i, 0, 0))
	var h := kitchen.make("used_helmet" if c.kind == "catch_old" else "used_hood", ids[-1], c.global_transform * Transform3D(Basis(), Vector3(0, 0, -c.long * 0.5 - 0.05)))
	h.set_boss(who)
	(h as UsedHood).wear(c.hue)
	if h.mine():
		h.fly(v, Vector3(4, 7, -5))
	var p := c.global_position
	kitchen.remove_item(c.id)
	Sfx.play("plop", p, 1.2, 0.7)
	Sfx.play("squish", p, 0.6, 1.2)


## A big shadow has taken what was on your line, and now that is on it. Its kettle hangs in the cord
func _snatched(r: FishingRod, i: int) -> void:
	var was := r.number
	if r.state != FishingRod.FISH:                           # the little one was out already
		if kitchen.host():
			shoal._leave(shoal.fish[i], false)
		return
	r.on_snatch(i)
	if kitchen.host():
		if was >= 0:
			shoal._leave(shoal.fish[was], true)
		var s := shoal.fish[i]
		s.mode = Shoal.HOOKED
		s.rod = r.id
		s.t = 0.0


## Plop, and everybody who pulled sits down. The kettle flies off, and what is left is an animal like the ones on the straw cart: for the spit, the bench and
## the cleaver. In a kitchen that has none of these yet it comes apart by itself
func _unhood_giant(g: Giant, ids: Array, v: Vector3) -> void:
	if ids.size() < 6:
		return
	var at := g.global_transform.orthonormalized()
	for who: int in g.pulling:
		var c: Cook = kitchen.cooks.get(who)
		if c and g.pulling[who] > 0.05:
			c.sit(1.3)
			if c.local:
				c.stride.v += Vector2(v.x, v.z).normalized() * 1.8
	var h := kitchen.make("used_cauldron", ids[5], at * Transform3D(Basis(), Vector3(0, 0, -Giant.FRONT - 0.04)))
	h.set_boss(g.boss)
	if h.mine():
		h.fly(v + Vector3.UP * 1.4, Vector3(3, 5, -4))
	var boss := g.boss
	var p := h.global_position
	g.gone()
	kitchen.remove_item(g.id)
	var part := Animals.at(kitchen)
	if part:
		part._bring("mangar", ids.slice(0, 5), at).set_boss(boss)
	else:
		var plan := Animals.plan("mangar")
		for i in 4:
			var l := kitchen.make(plan[i].kind, ids[i + 1], at * plan[i].at)
			l.set_boss(boss)
	Sfx.play("plop", p, 1.4, 0.5)
	Sfx.play("squish", p, 0.9, 0.7)
	Sfx.play("iron", p, 0.9, 0.6)


func _lift(r: FishingRod, id: int, size: int, at: Vector3, v: Vector3, more: Array) -> void:
	var i := r.number
	if kitchen.host() and i >= 0 and shoal.fish[i].size != size:      # the giant had just taken it, and holds nothing now
		shoal._leave(shoal.fish[i], true)
		i = -1
	var c: Catch = kitchen.make(Shoal.SIZES[size], id, Transform3D(Basis(), at))
	c.fishing = self
	c.set_boss(r.boss)
	c.wear(r.id - FIRST)
	r.on_lift(c, v)
	if v != Vector3.ZERO and c.mine():
		c.flung = 0.55 if size < Shoal.GIANT else 1.0
		c.fly(v, Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9)) if size < Shoal.GIANT else Vector3(1.2, randf_range(-2, 2), 4.0))
	if c is Giant:
		c.make_ends(more)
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


## take hold of whoever is last in the row that pulls at this rod, or let go. Whoever holds the rod says who stands behind whom
func hold_on(r: FishingRod, on: bool) -> void:
	if r.mine():
		r.line_up(kitchen.me(), on)
	elif kitchen.linked():
		_ask_hold_on.rpc_id(r.boss, r.id, on)


@rpc("any_peer", "reliable", "call_remote", 4)
func _ask_hold_on(id: int, on: bool) -> void:
	var r := rod(id)
	if r and r.mine():
		r.line_up(multiplayer.get_remote_sender_id(), on)


## a friend pulls along with whoever holds this rod
func pull_along(r: FishingRod, much: float) -> void:
	if r.mine():
		r.pulls[kitchen.me()] = much
	elif Time.get_ticks_msec() - _pulled > 70 and kitchen.linked():
		_pulled = Time.get_ticks_msec()
		_hear_pull.rpc_id(r.boss, r.id, much)


var _pulled := 0


@rpc("any_peer", "unreliable_ordered", "call_remote", 5)
func _hear_pull(id: int, much: float) -> void:
	var r := rod(id)
	var who := multiplayer.get_remote_sender_id()
	if r and r.mine() and who in r.crew:
		r.pulls[who] = clampf(much, 0.0, 1.0)


@rpc("authority", "unreliable_ordered", "call_remote", 5)
func _hear_shoal(b: PackedByteArray) -> void:
	if shoal:
		shoal.hear(b)


# ---------------------------------------------------------------- fish and rods

## how much a fish of this size likes what is in the hood now, 0 to about 2
func likes(size: int, bait: String) -> float:
	var day := kitchen.get_node_or_null("Day")
	return LIKES[bait][size] * (HOURS.get(day.call("part"), 1.0) if day else 1.0)


## what sort of bait it is. Food somebody has cooked well is a sort of its own, whatever it was
static func sort_of(kitchen_: Kitchen, it: Item) -> String:
	var done := 0.0
	var m := kitchen_.get_node_or_null("Morsels")
	if m:
		done = m.call("of", it).done
	else:
		done = kitchen_.get_node("Liquids")._given.get(it.id, 0.0)
	if done > 0.85 and done < 1.5:
		return "cooked"
	for g: String in SORTS:
		if it.kind in SORTS[g]:
			return g
	return "other"


static func is_food(it: Item) -> bool:
	return it is Food or it is Dough or it.card.get("food", false)


func colour_of(it: Item) -> Color:
	if it is Dough:
		return Color("e6d3ae")
	return (Foods.ALL[it.kind].out as Color).lightened(0.25) if Foods.ALL.has(it.kind) else it.card.get("tint", Color("d8b27c"))


func _on_bowl(o: Item) -> bool:
	var d := o.global_transform * o.shapes_middle() - bowl.global_position
	return Vector2(d.x, d.z).length() < 0.12 and d.y > -0.02 and d.y < 0.22


## the host looks into the bowl: what lies in there is crumbs a moment later
func _feed() -> void:
	for o in kitchen.items:
		if not o.shelved and o.position.distance_squared_to(bowl.global_position) < 0.25 and o != bowl and o.holders.is_empty() and o.inside == null and not o.shelved and is_food(o) and not o is Dough and o.quiet > 0.05 and _on_bowl(o):
			tell("bait", [bowl.id, sort_of(kitchen, o), BaitBowl.MOST, colour_of(o)])
			kitchen.vanish(o, true)
			return


func _process(dt: float) -> void:
	if shoal == null:
		return
	var up := awake()
	shoal.visible = up
	if not up:
		return
	if kitchen.host():
		_noise(dt)
		_look -= dt
		if _look <= 0.0:
			_look = 0.4
			_feed()
		shoal.think(minf(dt, 0.05))
		_next -= dt
		if _next <= 0.0 and kitchen.linked() and multiplayer.get_peers():
			_next = 0.2
			_hear_shoal.rpc(shoal.news())
	shoal.show_all(dt)


## somebody jumps on the jetty, runs along the water, or wades among them
func _noise(dt: float) -> void:
	for c: Cook in kitchen.cooks.values():
		var w: Array = _was.get_or_add(c.peer, [0.0, 0.0, c.place])
		var fast: float = c.place.distance_to(w[2]) / maxf(dt, 0.001)
		var fell: bool = w[0] > 0.10 and c.air < 0.03
		w[1] = maxf(0.0, w[1] - dt)
		if w[1] <= 0.0 and (fell or fast > 4.6) and to_water(Vector3(c.place.x, 0, c.place.y), 1.7) != Vector3.ZERO:
			w[1] = 0.6
			shoal.scare(c.place, 6.0 if fell else 3.0)
		elif w[1] <= 0.0 and fast > 0.4 and Clearing.wet(c.place, c.head.y - Cook.TALL) > 0.15:
			w[1] = 0.6
			shoal.scare(c.place, 2.4)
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

func takes_fish(v: Item, c: Catch) -> bool:
	return v is Bucket and c != null and c.long < 0.55 and _in(v).size() < PLACES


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
	Sfx.play("dive", p, 0.8)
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
	return {fish = shoal.news(), rods = rods.map(func(r: FishingRod) -> Array: return [r.wound, r.own_made])} if shoal else {}


func unpack(w: Dictionary) -> void:
	if shoal and w.has("fish"):
		shoal.hear(w.fish, true)
	if shoal and w.has("rods"):
		for i in rods.size():
			rods[i].own_made = w.rods[i][1]
			rods[i].make(w.rods[i][0])
	for o in kitchen.items:
		if o is Catch:
			o.fishing = self
