class_name KitchenComes
extends Acts
## The second cart of a journey: the food cart with the straw roof (Hassan's yes on a card, 2026-12-29: "driven into your camp by a traveler").
## A traveler leads it in from the road with its roof lowered, one pays, and from then on hands do the rest: undo the horse, push the old cart aside, pull
## the new one to the middle, put its two poles away under it, lift the roof. Then it is the same counter as in the endless game (`stage` DONE).
##   next_gift() of the journey offers it; led_by(t) and stands_for_sale() bring it; sold() is said by evening/gifts.gd
##   act("hitch", [false])   act("grab", [true])   act("stow", [side, how far])   act("heave", [how much])      what the hands do, input/jobs/a_kitchen_*.gd
## Both carts are told by one number each: how far along their way they are (`s`, `back`). The host counts, everybody else counts along.
## It has its horse in a harness like the travel part, so it answers what travel/harness.gd asks: cart, horse, shaft, hitched, pole() ...

enum { NONE, COMES, WAITS, PAID, FREE, MOVED, IN, DONE }

const FOR_SALE := {bowl = [0.0, 0.0, 0.0], sign = [0.21, 0.0, -0.02], half = [0.09, 0.09], high = 0.09}      # for the gifts: only a bowl and a sign stand there, the cart is ours
const HORSE := Travel.HORSE                  # its middle is so far before the cart's
const LEADS := 2.95                          # and whoever leads it so far before that
const FAST := 2.6
const OUT := 3.07                            # so long are the poles
const WIDE := 0.385                          # so far from the middle each is, outside of the cart's own short shafts. Its end lies in an iron fork there: `holders` in thin.json
const FORK := 0.03                           # and the fork is so far before the counter's edge
const RING := 1.02                           # and there the first of the rings is it goes through
const UNDER := Vector3(-1.29, 0.215, 0.32)   # there its end is when it lies under the floor, in two iron rings: `loops` in thin.json
const SHELF := Vector3(0.09, 0.50, -0.14)    # where the bowl for the coins stands: so far along, so high, and so far out from the counter's edge
const WALL := 0.20                           # from there to the wall it hangs on
const HEAVES := 3                            # so often one lifts until the roof is up: `lifts` in thin.json
const OVER := 0.045                          # so much higher than its notch it has to go each time, or the iron tongue can't fall in. Then it settles on it
const FALLS := 0.84                          # that part of a heave is lifting, then the tongues fall,
const SETTLES := 0.91                        # and from here on the roof goes down on them
const STORE := Vector3(-5.80, 0, -1.70)      # where the first cart stands from then on, its shafts to the road
const STALL := Vector3(-8.40, 0, 0.95)       # and the second horse, beside ours
const SPEEDS: Array[float] = [0.0, 2.6, 3.1, 3.5, 3.8]      # metres a second with so many cooks: one runs with it
const TELL := 0.12
const BRINGS: Array[int] = [1, 8, 9, 10, 6011]         # what comes along: a pot, a basket with two loaves, a board
const NEW := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)      # it goes to -x, like in the endless game

static var led := false                      # somebody else's horse stands at the road, or both carts are on their way: no other horse comes

var journey: Journey
var stage := NONE
var s := 0.0                                 # how far the new cart is on its way
var back := 0.0                              # and the old one on its own
var v := 0.0
var high := 0.0                              # how far the roof is up
var stowed: Array[float] = [0.0, 0.0]        # how far each pole is under the cart
var pulls := {}                              # who has hold of a cart -> their place at it: 0 between the shafts
var cart: Node3D                             # the new one: +x is where it goes
var _parts := {}
var _load: Node3D
var _lids: Node3D                            # roof, posts, lanterns and flags: what slides up and down
var _poles: Array[Node3D] = []
var _hull: StaticBody3D
var _ghosts: Array[Node3D] = []
var _blocks: Array[Vector3] = []
var _store: Table
var _rope: Rope
var _by: WeakRef = weakref(null)             # who leads it
var _paid: Node3D                            # the bowl with all the coins in it, until it is taken along
var _paid_for := 0.0
var _told := 0.0
var _off := 0.0
var _late := false
var _grip := 0.0                             # how long somebody has been between the shafts
var _clank := 1.0
var _undone := 0.0
var _since := 0.0                            # nobody has lifted the roof for so long

# what the harness asks
var wood: Planks
var horse: Horse
var harness: Harness
var shaft := 0.0
var hitched := false
var reins := false
var coil_of := 0
var tight := 0.0


func ready_for_it() -> bool:
	return is_instance_valid(horse) and horse.led.is_valid()


func rein_end(_side: float) -> Vector3:
	return cart.global_position


func driver() -> int:
	return 0


func loaded() -> bool:
	return stage != PAID


func home() -> bool:
	return true


func pole(i: int) -> Transform3D:
	return _poles[i].global_transform * Transform3D(Basis(), Vector3(-FORK, 0, -WIDE * (1.0 if i else -1.0)))


## half of how wide the counter is, whichever cart it is
static func wide() -> float:
	return float(ThinCart.info().half[1])


# ------------------------------------------------------------ the two ways

static var _way: TravelWay
static var _old: TravelWay
static var _at_sale := 0.0
static var _at_end := 0.0
static var _old_from := 0.0
static var _old_to := 0.0


## from the road, past the east side of the camp, and round to the middle
static func way() -> TravelWay:
	if _way == null:
		var p := PackedVector2Array()
		var road: Array = Clearing.camp().road.duplicate()
		road.reverse()
		for q: Array in road:
			if q[0] > 9.1 and q[1] > 16.0 and q[1] < 47.0 and q[0] < 29.0:
				p.append(Vector2(q[0], q[1]))
		for q: Vector2 in [Vector2(8.35, 14.3), Vector2(7.6, 12.4), Vector2(6.9, 10.2), Vector2(6.35, 8.0), Vector2(5.95, 5.8), Vector2(5.7, 4.0)]:
			p.append(q)
		for i in range(1, 7):
			p.append(Vector2(2.3, 3.4) + Vector2.from_angle(PI * 0.5 * i / 6.0 * -1.0) * 3.4)
		p.append(Vector2(-4.0, 0.0))
		_way = TravelWay.through(p)
		_at_sale = along(_way, Vector2(6.75, 9.9))
		_at_end = along(_way, Vector2.ZERO)
		var z := OpenCart.PARKED.origin.z
		var o := PackedVector2Array([Vector2(3.0, z), Vector2(-1.2, z)])
		var c := Vector2(STORE.x + 2.1, STORE.z + 0.35)
		for i in 7:
			o.append(c + Vector2.from_angle(PI * 0.5 + PI * 0.5 * i / 6.0) * 2.1)
		o.append(Vector2(STORE.x, STORE.z - 4.0))
		_old = TravelWay.through(o)
		_old_from = along(_old, Vector2(0, z))
		_old_to = along(_old, Vector2(STORE.x, STORE.z))
	return _way


static func along(w: TravelWay, p: Vector2) -> float:
	var best := 0.0
	var near := INF
	for i in w.line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, w.line[i], w.line[i + 1])
		var far := q.distance_to(p)
		if far < near:
			near = far
			best = (i + w.line[i].distance_to(q) / maxf(0.001, w.line[i].distance_to(w.line[i + 1]))) * TravelWay.STEP
	return best


## how a cart stands with its front wheels here and its back wheels there. Bumps are spread over a metre
static func stood(a: Vector2, b: Vector2) -> Transform3D:
	var d := (a - b).normalized()
	var side := Vector2(-d.y, d.x) * 0.55
	var h := [0.0, 0.0, 0.0, 0.0]
	for i in 5:
		for n in 4:
			h[n] += Clearing.high([a - side, a + side, b - side, b + side][n] + d * (i - 2) * 0.25) * 0.2
	var x := Vector3(a.x - b.x, (h[0] + h[1] - h[2] - h[3]) * 0.5, a.y - b.y).normalized()
	var z := Vector3(side.x * 2, (h[1] + h[3] - h[0] - h[2]) * 0.5, side.y * 2).normalized()
	var y := z.cross(x).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), Vector3((a.x + b.x) * 0.5, (h[0] + h[1] + h[2] + h[3]) * 0.25, (a.y + b.y) * 0.5))


static func new_at(far: float) -> Transform3D:
	var t := stood(way().at(far + 1.0), way().at(far - 1.0))
	return t.interpolate_with(NEW, smoothstep(_at_end - 1.4, _at_end, far))


static func stored() -> Transform3D:
	way()
	var p := Vector2(STORE.x, STORE.z)
	var t := stood(p + Vector2(0, 1.0), p - Vector2(0, 1.0))
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(STORE.x, t.origin.y, STORE.z))


## the old one goes backwards: its shafts look to where it comes from
static func old_at(far: float) -> Transform3D:
	way()
	var u := _old_from + far
	var t := stood(_old.at(u - OpenCart.AXLES), _old.at(u + OpenCart.AXLES))
	t = OpenCart.PARKED.interpolate_with(t, smoothstep(0.0, 1.2, far))
	return t.interpolate_with(stored(), smoothstep(old_long() - 1.2, old_long(), far))


static func old_long() -> float:
	way()
	return _old_to - _old_from


## bowl and sign, at the side where the cooks come from: they ride along on a shelf, so nobody has to wonder where they come from
static func for_sale() -> Transform3D:
	return shelf_at(new_at(at_sale()))


static func shelf_at(cart_: Transform3D) -> Transform3D:
	return cart_ * Transform3D(Basis(Vector3.UP, PI), SHELF - Vector3(0, 0, wide()))


## The shelf, its top at 0 and the bowl over the middle: one board on two brackets, on the wall between the wheels
static func shelf() -> Node3D:
	var n := Node3D.new()
	var g := Joinery.new()
	var back_ := -WALL
	g.box(Vector3(0.085, -0.011, (0.11 + back_) * 0.5), Vector3(0.225, 0.011, (0.11 - back_) * 0.5), 0.33)
	for x: float in [-0.08, 0.25]:
		g.box(Vector3(x, -0.082, back_ + 0.012), Vector3(0.016, 0.060, 0.012), 0.26)
		g.rod(Vector3(x, -0.128, back_ + 0.020), Vector3(x, -0.020, back_ + 0.185), 0.012, 0.28, 6)
	for x: float in [-0.08, 0.25]:
		g.metal.rod(Vector3(x, -0.055, back_ + 0.022), Vector3(x, -0.055, back_ + 0.030), 0.008, 0.9, 6)
	g.show_on(n)
	return n


static func at_sale() -> float:
	way()
	return _at_sale


# ------------------------------------------------------------ what it is made of

func _build() -> void:
	if cart:
		return
	process_priority = -5                                    # before the cooks who have hold of it
	var land := journey.land()
	wood = Planks.new(land.night if land else null)
	cart = Node3D.new()
	cart.name = "Kitchen_Cart"
	cart.add_to_group("passes")
	cart.transform = new_at(at_sale())                       # never in the middle, not for one step: there stands the other one, and its hull would knock all off it
	add_child(cart)
	var turned := Node3D.new()                               # inside of it everything has the places it has in the endless game
	turned.name = "Turned"
	turned.transform = NEW
	cart.add_child(turned)
	_lids = Node3D.new()
	_lids.name = "Lids"
	turned.add_child(_lids)
	_parts = ThinCart.pieces()
	for n: String in _parts:
		(_lids if n in ["Cart_Roof", "Cart_Posts", "Cart_Flags"] else turned).add_child(_parts[n])
	(_parts.Wheel_Chocks as Node3D).visible = false
	var look := ThinCart.look()
	for m in look:
		if m == look[0]:
			m.free()
			continue
		_lids.add_child(m)
		if m == look[2] and land and land.has_node("Lantern_Glow"):      # they burn on the road as they do in the camp, by the hour
			m.material_override = (land.get_node("Lantern_Glow") as MeshInstance3D).material_override
	var feet := Node3D.new()                                 # the posts are shod with iron: so there is no gap under them while the roof is lifted over its last notch
	feet.name = "Feet"
	_lids.add_child(feet)
	var g := Joinery.new()
	for p: Array in ThinCart.info().posts:
		g.metal.box(Vector3(p[0], float(ThinCart.info().top) - 0.024, p[1]), Vector3(0.052, 0.026, 0.052), 0.8)
	g.box(Vector3(0, 1.2, 0), Vector3(0.001, 0.001, 0.001), 0.1)      # (a mesh without a triangle is an error)
	g.show_on(feet)
	var shafts := Node3D.new()
	shafts.name = "Shafts"
	shafts.position = Vector3(OpenCart.HALF.x, 0.80, 0)
	cart.add_child(shafts)
	_poles.clear()
	for i in 2:
		var one := Node3D.new()
		one.name = "Pole_%d" % i
		var k := 1.0 if i else -1.0
		one.position = Vector3(FORK, 0, WIDE * k)
		var q := Joinery.new()
		var bow := _bow()
		for n in bow.size() - 1:
			q.rod(bow[n] * Vector3(1, 1, k), bow[n + 1] * Vector3(1, 1, k), 0.034 - 0.0025 * n, 0.33, 8, 0.034 - 0.0025 * (n + 1))
		q.metal.rod(Vector3(-0.02, 0, 0), Vector3(0.06, 0, 0), 0.038, 0.9, 9)
		q.show_on(one)
		shafts.add_child(one)
		_poles.append(one)
	_hull = StaticBody3D.new()
	_hull.name = "Solid_Kitchen_Cart"
	_hull.collision_layer = 1
	_hull.collision_mask = 0
	_hull.set_meta("kitchen_cart", true)
	for b: Array in [[Vector3(0, 0.68, 0), Vector3(1.72, 0.32, wide())], [Vector3(3.2, 0.72, WIDE), Vector3(1.55, 0.10, 0.07)], [Vector3(3.2, 0.72, -WIDE), Vector3(1.55, 0.10, 0.07)], [Vector3(0, 1.75, 0), Vector3(2.28, 0.55, 1.05)]]:
		var c := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = b[1] * 2.0
		c.shape = x
		c.position = b[0]
		_hull.add_child(c)
	cart.add_child(_hull)
	_load = Node3D.new()
	_load.name = "Load"
	turned.add_child(_load)
	_load_up()


## what comes along: [kind, number, where it lies on the counter]. In the endless game that board is on the cutting table, here it lies where the first one does there
static func brings(laid: Array) -> Array[Array]:
	var out: Array[Array] = []
	for p: Array in laid:
		if p[1] in BRINGS:
			out.append([p[0], p[1], Places.on_counter("board") * Places.on_counter("board_2").affine_inverse() * p[2] if p[0] == "board" else p[2]])
	return out + ToolRest.brought(Places.on_counter("rest"))


## what comes along on it, only to look at: the things themselves are there as soon as it stands
func _load_up() -> void:
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	if soup and journey._firsts.has("pot"):
		_copy(soup.embers.beds[0], journey._firsts.pot)
	for p: Array in brings(journey._laid):
		if kitchen.thing(p[1]) == null:
			var it := kitchen.make(p[0], p[1], p[2])
			_copy(it.skin, p[2])
			if soup and p[0] == "pot":                          # its water is in it from the start
				_water(soup, it, p[2])
			kitchen.remove_item(p[1])
	var counter := journey._pieces()
	if counter.here("rest_2"):                               # the rest under its knives
		var rest := counter.line("rest_2")
		var to := Places.on_counter("rest") * (rest.at as Transform3D).affine_inverse()
		var node: Node3D = rest.body.get_parent()
		_copy(node, to * node.global_transform)
	var g := kitchen.get_node_or_null("Gather")
	for i in range(2, journey._hung.size()):                 # two baskets on its posts
		_copy(g.hooks[i], journey._hung[i - 2], _lids)
		for t: Trug in g.trugs():
			if t.id == g.TRUGS[i]:
				_copy(t.skin, journey._hung[i - 2] * Transform3D(Basis(), Vector3(0, 0.021 - Trug.HANDLE, g.PEG)), _lids)
	var slate := kitchen.get_node_or_null("Slate") as Node3D      # it has its own slate and book
	if slate:
		_copy(slate, journey._slate, _lids)
	for n: Node3D in kitchen.find_children("*", "HungBook", true, false):
		_copy(n, journey.stand.affine_inverse() * n.global_transform, _lids)
	var rail := Paint.part(Papers.MODEL, "Rail")
	rail.material_override = Paint.mat("res://evening/art/rail.png")
	rail.position = Vector3(Places.FRONT.rail, Kitchen.TOP, Places.FRONT.slips - 0.047)
	_load.add_child(rail)


func _water(soup: Liquids, pot: Item, at: Transform3D) -> void:
	var b := Brew.new(Liquids.START.pot[0], Liquids.START.pot[1])
	var top := Surface.new(true)
	top.mat.set_shader_parameter("pot", Liquids.LOOK.pot)
	_load.add_child(top)
	pot.global_transform = at
	top.place(pot, Hollow.of(pot), b.amount(), 0.0)
	top.show_brew(b, 0.0)
	var there := top.global_transform                        # (all this is where it stands in the end, and it rides along from now on)
	top.top_level = false
	top.transform = there
	top.visible = true


func _copy(from: Node3D, at: Transform3D, to: Node3D = _load) -> void:
	var all := from.find_children("*", "MeshInstance3D", true, false)
	if from is MeshInstance3D:
		all.append(from)
	var inv := from.global_transform.affine_inverse()
	for m: MeshInstance3D in all:
		if m.mesh == null or not m.visible and m != from:
			continue
		var c := MeshInstance3D.new()
		c.mesh = m.mesh
		c.material_override = m.material_override
		c.layers = m.layers
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.get_surface_override_material_count():
			c.set_surface_override_material(i, m.get_surface_override_material(i))
		c.transform = at * inv * m.global_transform
		c.set_meta("copy", true)
		to.add_child(c)


func _get_horse() -> void:
	var stable := kitchen.get_node_or_null("Stable") as Stable
	if stable == null or is_instance_valid(horse):
		return
	horse = stable.gets_second(STALL, deg_to_rad(-75.0))
	harness = Harness.new(self, journey.land().night if journey.land() else null)
	add_child(harness)
	for b: Node3D in harness._bands:                         # they go with their own pole
		b.reparent(_poles[1 if b.position.z > 0.0 else 0])


func clear() -> void:
	led = false
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	if is_instance_valid(horse):
		horse.led = Callable()
		(kitchen.get_node("Stable") as Stable).second_goes()
	horse = null
	_paid = null                                             # (it goes with the cart)
	for n: Node in [harness, cart, _rope, _store] + _ghosts:
		if is_instance_valid(n):
			n.queue_free()
	kitchen.tables.erase(_store)
	harness = null
	cart = null
	_rope = null
	_store = null
	_ghosts.clear()
	_poles.clear()
	pulls.clear()
	stage = NONE


# ------------------------------------------------------------ it comes, and waits for somebody who buys it

## on every device: this traveler walks before it. See Traveler._lead()
func led_by(t: Traveler) -> void:
	_build()
	_get_horse()
	stage = COMES
	led = true
	_by = weakref(t)
	hitched = true
	shaft = 1.0
	s = minf(along(way(), Vector2(t.spot.x, t.spot.z)) - HORSE - LEADS, at_sale())
	v = 0.0
	_harnessed()
	t.leads = {way = func(from: Vector3) -> Array: return _before(from), there = func() -> bool: return stage != COMES or s > at_sale() - 0.03,
		leave = _let_go, horse = func() -> Variant: return horse.mouth() if is_instance_valid(horse) else null}
	if _rope == null and horse:
		_rope = Rope.new()
		_rope.long = Visit.ROPE
		_rope.ground = horse.ground
		_rope.tied = func() -> Vector3: return horse.global_transform * horse.bones.place[horse.bones.at.cord]
		add_child(_rope)
	if _rope:
		var its := _by
		_rope.take(func() -> Vector3: return its.get_ref().global_transform * its.get_ref().puppet.joint("hand_R") if its.get_ref() else _rope.tied.call())
	t.close = Vector2(0.95, 0.35)
	t.hands[0].go(func() -> Transform3D:
		var h := t.hang(0)
		return Transform3D(h.basis, h.origin + Vector3(0.02, 0.09, 0.08)), 0.4)


## the rest of the way for whoever leads it, from here
func _before(from: Vector3) -> Array:
	var out := []
	var u := along(way(), Vector2(from.x, from.z)) + 1.0
	var to := at_sale() + HORSE + LEADS
	while u < to - 0.5:
		out.append(_point(u))
		u += 1.6
	return out + [_point(to)]


static func _point(u: float) -> Vector3:
	var p := way().at(u)
	return Vector3(p.x, 0, p.y)


func _let_go() -> void:
	if _rope:
		_rope.let_go()
	var t: Variant = _by.get_ref()
	if t:
		t.close = Vector2(0.35, 0.35)


## it is there: for whoever saw it come, and for whoever comes later
func stands_for_sale() -> void:
	if stage >= WAITS:
		return
	_build()
	_get_horse()
	stage = WAITS
	led = true
	hitched = true
	shaft = 1.0
	s = at_sale()
	v = 0.0
	_harnessed()
	_let_go()
	_place()


## all of it is paid. `sign`: the bowl and the price, they go
func sold(sign_: Node3D) -> void:
	stage = PAID
	Sfx.play("coins", sign_.global_position, 0.6)
	for b in sign_.find_children("*", "StaticBody3D", true, false):
		b.queue_free()
	sign_.reparent(cart)
	_paid = sign_
	_paid_for = 0.0
	if is_instance_valid(horse):
		horse.nod()
	say("The cart is yours, and its horse stays with you. Undo its harness.")


## The trader takes shelf, bowl and coins along: nothing shrinks or vanishes before anybody's eyes, it is only gone when one looks there again
func _takes_the_coins(dt: float) -> void:
	_paid_for += dt
	var cam := get_viewport().get_camera_3d()
	var seen := cam != null and cam.global_position.distance_to(_paid.global_position) < 30.0 and cam.is_position_in_frustum(_paid.global_position)
	if _paid_for > 1.5 and not seen or stage >= IN:
		_paid.queue_free()
		_paid = null


func say(what: String) -> void:
	if "hud" in kitchen.get_parent():
		kitchen.get_parent().hud.toast(what, 6.0)


# ------------------------------------------------------------ the horse

func _harnessed() -> void:
	if not is_instance_valid(horse):
		return
	horse.led = _lead
	horse.pace = 1.25
	if not horse.is_in_group("passes"):
		horse.add_to_group("passes")
	_lead(0.0)
	horse.stand_at(horse.position, horse.yaw)
	if harness:
		harness.jump()


func _yaw(far: float) -> float:
	var a := way().at(far + 1.0)
	var b := way().at(far - 1.0)
	var d := way().at(far + HORSE) - ((a + b) * 0.5 + (a - b).normalized() * OpenCart.HALF.x)
	return Horse.yaw_to(Vector3(d.x, 0, d.y))


func _lead(_dt: float) -> void:
	var p := way().at(s + HORSE)
	horse.speed = v
	horse.yaw = _yaw(s)
	horse._turning = angle_difference(horse.yaw, _yaw(s + v * 0.2)) / 0.2 if v > 0.05 else 0.0
	horse.position.x = p.x
	horse.position.z = p.y


## out of the harness it walks to where the other horse stands, by itself
func _horse_free() -> void:
	horse.led = Callable()
	horse.pace = 1.7
	var a := _point(s + HORSE + 2.0)
	horse.walk([a, Vector3(4.6, 0, 2.6), Vector3(1.2, 0, 2.2), Vector3(-3.6, 0, 2.3), Vector3(-6.4, 0, 1.7), STALL], deg_to_rad(-75.0))
	_goes_home = true


var _goes_home := false


func _horse_home(at_once := false) -> void:
	_goes_home = false
	if at_once:
		horse.led = Callable()
		horse.stand_at(STALL, deg_to_rad(-75.0))
	horse.remove_from_group("passes")
	(kitchen.get_node("Stable") as Stable).stays(horse)
	if _rope:
		_rope.queue_free()
		_rope = null


# ------------------------------------------------------------ what hands do

func _may_lift(_who: int, _much: float) -> bool:
	return stage == PAID


func _do_lift(_who: int, _much: float) -> void:
	pass


func _may_hitch(_who: int, done: bool) -> bool:
	return stage == PAID and hitched and not done


func _do_hitch(_who: int, done: bool) -> void:
	if done or stage != PAID:
		return
	hitched = false
	stage = FREE
	_undone = 0.0
	Sfx.play("chain", harness.ring_at(1.0) if harness else cart.position, 0.6, 1.1)
	Sfx.play("leather", cart.global_position, 0.4)
	if is_instance_valid(horse):
		_horse_free()
	say("Now make room: take the wedge from the wheel of your old cart, and push it back." if _travel() and _travel().wedged() else "Now make room: push your old cart back.")


func _travel() -> Travel:
	var t := kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


## which cart is to be moved now, null: none
func to_move() -> Node3D:
	return journey.cart if stage == FREE else cart if stage == MOVED else null


## its two poles still stick out before it
func poles_out() -> bool:
	return stage == IN and (stowed[0] < 1.0 or stowed[1] < 1.0)


## why nobody can move it yet, "": now
func held_up() -> String:
	var t := _travel()
	if t == null or to_move() == null:
		return "no"
	if stage == FREE and t.wedged():
		return "Take the wedge from its wheel first."
	if not t.nobody_eats():
		return "Somebody is still here to eat."
	if stage == FREE and (not t.home() or not t.seats.is_empty() or t.poles.where == "cart" or t.pot.where == "cart"):
		return "Not while it is packed."
	return ""


func _may_grab(who: int, on: bool) -> bool:
	return not on or not pulls.has(who) and pulls.size() < 4 and held_up() == ""


func _do_grab(who: int, on: bool) -> void:
	if not on:
		pulls.erase(who)
	elif not pulls.has(who):
		var n := 0
		while n in pulls.values():
			n += 1
		pulls[who] = n


## where this cook stands at the cart, seen from it, and where their hands are: [feet, right hand, left hand]
func at_cart(who: int) -> Array:
	var n: int = pulls.get(who, 0)
	var old := stage == FREE
	if n == 0:                                               # between the shafts: before it, or, with the old one, looking at it
		return [Vector3(OpenCart.HALF.x + 2.72, 0, 0), Vector3(OpenCart.HALF.x + 2.12, 0.80, -0.362), Vector3(OpenCart.HALF.x + 2.12, 0.80, 0.362)] if old \
			else [Vector3(OpenCart.HALF.x + 1.95, 0, 0), Vector3(OpenCart.HALF.x + 2.52, 0.80, WIDE), Vector3(OpenCart.HALF.x + 2.52, 0.80, -WIDE)]
	var z: float = [0.0, -0.42, 0.42, 0.0][n]
	if old:                                                  # they pull at the back board
		var x := -OpenCart.HALF.x - 0.40
		return [Vector3(x - 0.66, 0, z), Vector3(x - 0.02, 0.98, z + 0.16), Vector3(x - 0.02, 0.98, z - 0.16)]
	return [Vector3(-OpenCart.HALF.x - 0.74, 0, z), Vector3(-OpenCart.HALF.x - 0.03, 0.90, z + 0.17), Vector3(-OpenCart.HALF.x - 0.03, 0.90, z - 0.17)]


func _may_rests(who: int, _at_stage: int) -> bool:
	return who == 1


## a cart is where it belongs
func _do_rests(_who: int, was: int) -> void:
	if was != stage:
		return
	v = 0.0
	_off = 0.0
	pulls.clear()
	Sfx.play("wood_knock", to_move().global_position, 0.7, 0.7)
	Sfx.play("creak", to_move().global_position, 0.5)
	Sfx.buzz(40)
	if stage == FREE:
		back = old_long()
		_put_aside(true)
		stage = MOVED
		say("There is room now. Pull the new cart in.")
	else:
		s = _at_end
		stage = IN
		_in_the_middle()
		_mend()
		say("Push its two poles away under it, and lift the roof.")


@rpc("authority", "unreliable_ordered")
func _where(at_stage: int, far: float, fast: float, who: Dictionary) -> void:
	if at_stage != stage:
		return
	pulls = who                                              # two who take hold at the same moment: the host says who is where
	_off = far + fast * 0.05 - (back if stage == FREE else s)
	v = fast


func _haul(dt: float) -> void:
	var led_ := 0 in pulls.values()
	for who: int in pulls.keys():
		if not kitchen.cooks.has(who):
			pulls.erase(who)
	_grip = minf(_grip + dt, 1.0) if led_ else 0.0
	var lift := move_toward(shaft if stage == MOVED else _travel().shaft if _travel() else 0.0, 1.0 if led_ else 0.0, dt / 0.25)
	if stage == MOVED:
		shaft = lift
	elif _travel():
		_travel().shaft = lift
		_travel()._lifted = 0.0
		if _undone > 0.8:                                      # whoever undid the horse has let go of its poles
			shaft = move_toward(shaft, 0.0, dt / 0.55)
		_undone += dt
	var left := (old_long() - back) if stage == FREE else _at_end - s
	var want: float = SPEEDS[mini(pulls.size(), 4)] if led_ and _grip > 0.30 else 0.0
	want = minf(want, sqrt(2.0 * 1.7 * maxf(0.0, left)) + 0.03)
	if kitchen.host():
		v = move_toward(v, want, dt * (2.4 if want > v else 3.0))
	var step := minf(v * dt, left)
	if not kitchen.host():
		var e := _off * (1.0 - exp(-4.0 * dt))
		_off -= e
		step += e
	if stage == FREE:
		back = clampf(back + step, 0.0, old_long())
	else:
		s = clampf(s + step, at_sale(), _at_end)
	if kitchen.host():
		_told += dt
		if _told > TELL and (v > 0.0 or pulls) and kitchen.linked() and multiplayer.get_peers():
			_told = 0.0
			_where.rpc(stage, back if stage == FREE else s, v, pulls)
		if left - step < 0.004 and led_:
			act("rests", [stage])


## for the head and the feet: how fast the cart goes now, over the ground
func runs() -> Vector3:
	var t := to_move()
	return (t.global_basis.x * v * (-1.0 if stage == FREE else 1.0)) if t else Vector3.ZERO


func _may_stow(_who: int, i: int, _k: float) -> bool:
	return stage == IN and i in [0, 1]


func _do_stow(_who: int, i: int, k: float) -> void:
	if stage != IN or k <= stowed[i]:
		return
	if stowed[i] < 0.18 and k >= 0.18:
		Sfx.play("wood_tap", _poles[i].global_position, 0.6)
	stowed[i] = minf(k, 1.0)
	if stowed[i] >= 1.0:
		Sfx.play("wood_knock", _poles[i].global_position, 0.6, 1.2)
		_ready_yet()


func _may_heave(_who: int, _much: float) -> bool:
	return stage == IN


func _do_heave(_who: int, much: float) -> void:
	if stage != IN or caught(high):
		return
	_since = 0.0
	high = minf(high + clampf(much, 0.0, 0.4), (floorf(high * HEAVES + 0.001) + FALLS - 0.002) / HEAVES)
	if in_heave(high) > FALLS - 0.003 and kitchen.host():
		act("caught", [int(high * HEAVES + 0.001)])


## high enough: the host says so, and it is so for everybody, however far the roof was for them
func _may_caught(who: int, _n: int) -> bool:
	return stage == IN and who == 1


func _do_caught(_who: int, n: int) -> void:
	if stage != IN or high * HEAVES > n + FALLS - 0.001:
		return
	high = (n + FALLS) / HEAVES
	Sfx.play("iron", cart.global_position + Vector3.UP * 1.1, 0.7, 1.25)
	Sfx.buzz(30)


## Nobody has to do the rest: the tongues fall into the next notch and the roof settles on them. And if nobody holds it, it slips back to where it caught last
func _settle(dt: float) -> void:
	_since += dt
	var done := floorf(high * HEAVES + 0.001)
	if caught(high):
		high = minf((done + 1.0) / HEAVES, high + dt * 0.30)
		if not caught(high):
			high = (done + 1.0) / HEAVES                         # and not a hair less, or the kitchen is never ready
			Sfx.play("wood_knock", cart.global_position + Vector3.UP * 1.5, 0.8, 1.0 + 0.12 * done)
			if high >= 1.0:
				Sfx.play("creak", cart.global_position + Vector3.UP * 2.0, 0.6)
				_ready_yet()
	elif _since > 0.35:
		high = move_toward(high, done / HEAVES, dt * 0.8)


## how far this heave is, 0 to 1
static func in_heave(h: float) -> float:
	return maxf(0.0, h * HEAVES - floorf(h * HEAVES + 0.001))


## high enough for the tongues to fall in: from then on it can't slip back
static func caught(h: float) -> bool:
	return in_heave(h) > FALLS - 0.0005


## how far the roof is above where it lies on the road: over the notch, and down on the tongues
static func raised(h: float) -> float:
	var one := float(ThinCart.info().sink) / HEAVES
	var p := in_heave(h)
	var over := lerpf(0.0, one + OVER, p / FALLS) if p < FALLS else one + OVER * (1.0 - smoothstep(SETTLES, 1.0, p))
	return one * floorf(h * HEAVES + 0.001) + over


## How far the iron tongues are tipped: the slope of the notch pushes them out, they slide along the post, and fall into the next notch. The numbers were
## measured on the model (tongue against post, both as they are); the last heave has the thicker head and foot of the post going by
static func tongue(h: float) -> float:
	var p := in_heave(h)
	var up := raised(h) - float(ThinCart.info().sink) / HEAVES * floorf(h * HEAVES + 0.001)
	var out := 0.64 * smoothstep(0.005, 0.095, up)
	if h * HEAVES > HEAVES - 1.0:
		out += 0.25 * smoothstep(0.185, 0.215, up)
	if p < FALLS:
		return out
	var rests := 0.27 * smoothstep(0.31, 0.335, up)            # above the notch's middle it lies on the slope
	return lerpf(out, rests, clampf((p - FALLS) / (SETTLES - FALLS), 0.0, 1.0) ** 2.0)


func _may_kitten(who: int) -> bool:
	return who == 1


func _do_kitten(_who: int) -> void:
	if stage == DONE and journey.kitten():
		journey.kitten().home()


func _nobody_sees() -> bool:
	for p: Vector3 in [journey.kitten().kit.global_position, Vector3(Cat.START.x, Kitchen.TOP, Cat.START.y)]:
		for c: Cook in kitchen.cooks.values():
			if (-c.gaze().z).angle_to(p - c.head) < 1.05:
				return false
	return true


## what rolls, for the cats round the camp: [where, how fast, how far ahead they mind it]
func treads() -> Array:
	var out := []
	var it := cart if stage == COMES else to_move()
	if it and v > 0.1:
		var way_ := it.global_basis.x * (-1.0 if stage == FREE else 1.0)
		for x: float in [1.0, 1.9]:
			for z: float in [-0.75, -0.25, 0.25, 0.75]:
				var p := it.global_position + way_ * x + it.global_basis.z * z
				out.append([Vector2(p.x, p.z), Vector2(way_.x, way_.z) * maxf(v, 0.6), 1.3])
	return out


func _ready_yet() -> void:
	if high >= 1.0 and stowed[0] >= 1.0 and stowed[1] >= 1.0:
		stage = DONE
		_place()                                               # once more: from now on it stays as it is
		_opens()
		Sfx.play("whoosh", Vector3(0, 1.8, 0), 0.5, 0.8)
		say("Your kitchen stands. The first cart is your storage now.")


# ------------------------------------------------------------ what changes in the camp

## The old cart stands in its new place for good. `all`: also what lies on it goes there now, not only what is fixed to it
func _put_aside(all: bool) -> void:
	journey.put_aside(stored() * OpenCart.PARKED.affine_inverse(), all)
	_store = Table.new()
	_store.spot = "store"
	_store.name = "Table_store"
	_store.half = OpenCart.HALF
	_store.top = OpenCart.TOP
	_store.at = Vector2(STORE.x, STORE.z)
	_store.turn = -PI * 0.5
	kitchen.add_child(_store)
	kitchen.tables.append(_store)
	var t := kitchen.tables[0]                               # there is no counter in the middle for now
	t.at = Vector2(900, 900)


func _in_the_middle() -> void:
	var t := kitchen.tables[0]
	t.at = Vector2.ZERO
	t.half = Kitchen.TABLE


## the roof is up: from now on it is the counter of the endless game
func _opens() -> void:
	led = false
	journey.has_kitchen()
	_mend()


## what there is to see at this stage
func _mend() -> void:
	var done := stage == DONE
	if cart:
		for n: Node3D in cart.get_children():
			n.visible = not done or n in _poles
		_hull.process_mode = Node.PROCESS_MODE_DISABLED if done else Node.PROCESS_MODE_INHERIT
		_hull.collision_layer = 0 if done else 1
		if done and is_instance_valid(harness):
			harness.queue_free()
			harness = null
	for i in 2:
		if stage >= IN and _poles.size() == 2 and _poles[i].get_parent() != cart:
			_poles[i].reparent(cart)


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if not Journey.on or stage == NONE:
		return
	if _late:
		_place()
	if _paid:
		_takes_the_coins(dt)
	match stage:
		IN:
			_settle(dt)
		COMES:
			var t: Variant = _by.get_ref()
			if t:
				var ahead := along(way(), Vector2(t.spot.x, t.spot.z)) - s
				var want := clampf(t.speed + (ahead - HORSE - LEADS) * 1.1, 0.0, FAST)
				want = minf(want, sqrt(2.0 * 0.5 * maxf(0.0, at_sale() - s)) + 0.04)
				v = move_toward(v, want, dt * 1.3)
				s = minf(s + v * dt, at_sale())
		WAITS, PAID:
			v = 0.0
		FREE, MOVED:
			_haul(dt)
	if stage < DONE:
		_place()
	elif kitchen.host() and journey.kitten() and journey.kitten().rides and _nobody_sees():
		act("kitten", [])
	if _goes_home and is_instance_valid(horse) and not horse.walking():
		_horse_home()
	_stand_in_the_way()
	_show_where()
	_sounds(dt)


func _place() -> void:
	cart.global_transform = new_at(s)
	_lids.position.y = raised(high) - float(ThinCart.info().sink)
	for n: String in _parts:
		if n.begins_with("Catch_"):                           # an iron tongue on the counter at the foot of each post
			(_parts[n] as Node3D).rotation.x = -signf((_parts[n] as Node3D).position.z) * tongue(high)
		elif n.begins_with("Wheel_") and n != "Wheel_Chocks":
			var w: Node3D = _parts[n]
			w.rotation.z = (s - _at_end) / w.position.y
	if stage == FREE and back > 0.0:
		journey.carry(old_at(back) * OpenCart.PARKED.affine_inverse(), _late)
		_late = false
		for w in journey.cart.wheels:
			w.rotation.z = back / OpenCart.WHEEL
	if stage >= IN:
		for i in 2:
			_poles[i].transform = pole_at(i, stowed[i])


## how a pole is bent, from its end in the fork to the horse's collar
static func _bow() -> Array[Vector3]:
	return [Vector3.ZERO, Vector3(1.17, -0.012, 0.0), Vector3(2.17, 0.0, -0.004), Vector3(2.67, 0.025, -0.009), Vector3(OpenCart.TIP.x - FORK, OpenCart.TIP.y, OpenCart.TIP.z - WIDE), Vector3(OUT, 0.075, 0.0)]


## so far it is beside a straight line there
static func bent(along_: float) -> float:
	var b := _bow()
	for n in b.size() - 1:
		if along_ <= b[n + 1].x:
			return lerpf(b[n].y, b[n + 1].y, clampf(inverse_lerp(b[n].x, b[n + 1].x, along_), 0.0, 1.0))
	return b[-1].y


## A pole on its way from the front of the cart to under its floor, seen from the cart. 0: it hangs at its hinge and lies with its end on the ground
static func pole_at(i: int, k: float) -> Transform3D:
	var z := 1.0 if i else -1.0
	var x0 := OpenCart.HALF.x + FORK
	var from := Vector3(x0, 0.80, WIDE * z)
	var to := Vector3(x0 + OUT * cos(OpenCart.LIES), 0.80 - OUT * sin(OpenCart.LIES), WIDE * z)
	var out := smoothstep(0.0, 0.05, k)                      # up out of its iron fork, a step back,
	var step := smoothstep(0.04, 0.10, k)
	var down := smoothstep(0.08, 0.20, k)                    # down before the cart, and in
	var into := clampf((k - 0.20) / 0.80, 0.0, 1.0)
	var far := lerpf(x0 + 0.10, UNDER.x, into)
	var held := lerpf(0.58, UNDER.y, sin(minf(1.0, into / 0.86) * PI * 0.5))      # whoever pushes bends down with it. It turns in the first ring, and is level before it comes to the second
	var past := maxf(0.0, RING - far)
	var a := (from + Vector3(0.10 * step, 0.07 * out, 0)).lerp(Vector3(far, UNDER.y - (held - UNDER.y) * past / (OUT - past), UNDER.z * z), down)
	var b := (to + Vector3(0.10 * step, 0, 0)).lerp(Vector3(far + OUT, held, UNDER.z * z), down)
	var x := (b - a).normalized()
	var side := Vector3(0, 0, 1)
	var y := side.cross(x).normalized()
	var lies := smoothstep(0.02, 0.25, k) * PI * 0.5 * z      # its bend lies on its side, away from the wheel
	return Transform3D(Basis(x, y, x.cross(y)) * Basis(Vector3.RIGHT, -lies), a)


func _stand_in_the_way() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	if stage in [COMES, WAITS, PAID, FREE, MOVED] and cart:
		for x: float in [-1.35, -0.68, 0.0, 0.68, 1.35]:
			_block(cart.global_transform * Vector3(x, 0, 0), wide() + 0.18)
	if stage == FREE and journey.rolls():
		for x: float in [-1.32, -0.66, 0.0, 0.66, 1.32]:
			_block(journey.cart.global_transform * Vector3(x, 0, 0), 0.88)
	if stage in [COMES, WAITS, PAID] and is_instance_valid(horse):
		for x: float in [-0.55, 0.05, 0.60]:
			_block(horse.global_transform * Vector3(0, 0, x), 0.46)
	kitchen.blocks.append_array(_blocks)
	if stage == FREE:                                        # while it rolls there is no table there
		kitchen.tables[0].at = Vector2(900, 900) if journey.rolls() else Vector2(OpenCart.PARKED.origin.x, OpenCart.PARKED.origin.z)
		journey._tail.at = Vector2(900, 900) if journey.rolls() else Journey.TAIL_AT


func _block(p: Vector3, r: float) -> void:
	_blocks.append(Vector3(p.x, p.z, r + 0.0001 * _blocks.size() + 0.00005))


## while somebody can move a cart one sees where it goes
func _show_where() -> void:
	if _ghosts.is_empty() and stage in [FREE, MOVED]:
		for old: bool in [true, false]:                         # the cart itself, as one sees through it
			var n := Node3D.new()
			add_child(n)
			n.global_transform = stored() if old else NEW
			_ghosts.append(n)
			var all: Array = journey.cart.find_children("*", "MeshInstance3D", true, false) if old else ["Cart_Body", "Cart_Counter", "Wheel_Big_Front", "Wheel_Big_Back", "Wheel_Small_Front", "Wheel_Small_Back"].map(func(p: String) -> Node: return _parts.get(p))
			var from := (journey.cart if old else cart).global_transform.affine_inverse()
			for m: MeshInstance3D in all:
				if m == null or m.mesh == null or not m.is_visible_in_tree() or m == journey._rail:
					continue
				var c := MeshInstance3D.new()
				c.mesh = m.mesh
				c.layers = 2
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(c)
				c.transform = from * m.global_transform
	for i in _ghosts.size():
		_ghosts[i].visible = stage == [FREE, MOVED][i] and to_move().global_position.distance_to(_ghosts[i].global_position) > 0.7
		for c: MeshInstance3D in _ghosts[i].get_children():
			c.material_override = CampFire._here if pulls else CampFire._meant


func _sounds(dt: float) -> void:
	if v < 0.05 or not stage in [COMES, FREE, MOVED]:
		return
	var at: Node3D = to_move() if to_move() else cart
	Sfx.hold("kitchen_wheels", "barrow_roll", at.global_position + Vector3.UP * 0.2, 0.30 + 0.25 * v, 2.4)
	_clank -= dt * v
	if _clank < 0.0:
		_clank = randf_range(1.6, 4.0)
		Sfx.play(["creak", "wood", "copper", "leather"].pick_random(), at.global_position + Vector3.UP * 0.8, 0.22, 0.9)


# ------------------------------------------------------------ a late friend, a saved evening

func pack() -> Dictionary:
	return {stage = stage, s = s, back = back, high = high, stowed = stowed.duplicate(), pulls = pulls.duplicate(), v = v}


## `all`: a saved evening, everything still lies where it lay on the first morning. A late friend hears of each thing by itself
func unpack(w: Dictionary, all := false) -> void:
	var to: int = w.get("stage", NONE)
	if stage != NONE:
		if to == stage:                                        # only a deed of ours that came too late
			high = w.get("high", high)
			stowed.assign(w.get("stowed", stowed))
			pulls = w.get("pulls", pulls).duplicate()
			return
		journey.comes_back()
		clear()
	if to == COMES and all:                                  # nobody leads it any more: it stands there
		to = WAITS
	if to == NONE:
		return
	_build()
	high = w.get("high", 0.0)
	stowed.assign(w.get("stowed", [0.0, 0.0]))
	if to < FREE:
		stands_for_sale()                                      # whoever leads it is told afterwards, see Guests._go_on()
		s = w.get("s", s) if to == COMES else s
		stage = to
		_harnessed()
		return
	led = to < DONE
	_get_horse()
	_horse_home(true)
	stage = to
	s = at_sale() if to == FREE else w.get("s", at_sale())
	back = w.get("back", 0.0)
	pulls = w.get("pulls", {}).duplicate()
	v = w.get("v", 0.0)
	if all:
		pulls.clear()
		v = 0.0
	_late = not all and back > 0.0 and to == FREE
	if to >= MOVED:
		_put_aside(all)
	if to >= IN:
		s = _at_end
		_in_the_middle()
	_mend()
	if to == DONE:
		_opens()
		if journey.kitten():
			journey.kitten().home()
	_off = 0.0
	if not _late:                                            # the old cart is under way: only when all that lies on it is where the host said, see _place()
		_place()
