class_name Stall
extends Node3D
## One shop: its shelves, the balance on its counter, and who is told about it. Made by Market.open_stall() from the empty nodes in `root`:
##   ware_<id>   how the top one of these lies, on the shelf        price_<id>  where its small slate goes
##   ware_<id>_2, _3 ..    more places where a real one lies, anywhere in the shop; and price_<id>_2, if it has a slate of its own there
##   also_<id>_1, _2 ..    more of the same, only painted: a row of jars. A press there takes the real one nearest to it, so at most a step away
##   tag_<id>    the same for a station: there hangs its wooden tag  rope_<id>   where the station itself hangs, its middle
##   ware_cut, price_cut    only at the butcher's: the best place, for today's cut
##   plank       what turns, round its own z                         tray, bowl  on the plank: goods on one side, coins on the other
##   slate       what all of it costs                                keeper      where it stands, looking at whoever buys       door
##   purse       where the cooks' purse lies while one of them is in the shop, on the counter; without it: beside the tray
##   basket      on the floor near the door: there stands a basket one may borrow. bell: on the counter near the bowl. Without them the shop finds a place
##
## Buying is one motion (see input/jobs/a_market_take.gd and a_market_buy.gd): press on a thing and it is in your basket, hold at the counter and all is paid.
## Goods are things like all others. What is unpaid is not written on them: it is whatever this shop sells and the cooks don't have yet. So nothing can go wrong
## when things change hands.

const ASKS := 6                                              # steps of the physics from one look to the next
const NEAR := 5.0                                            # so near to the shop a cook must be for its shelves to be full
const LEAVES := 25.0                                         # seconds after the last one has gone they are empty again
const SOON := 0.9                                            # and so long until the next one lies on the shelf
const LOOSE := 3                                             # not more of one ware lie about
const OUT := 1.2                                             # so far outside the shop
const SEEN := 6.0                                            # so far from the shop nobody sees what goes on in there
const LOST := 14.0                                           # and not farther than this: a thing hops back
const TRAY := 0.25                                           # half its width
const BOWL := 0.085
const TIPS := deg_to_rad(5.0)
const FEW := 26                                              # coins to be seen in the bowl
const ALL := 40
const NECK := Vector3(0, 0.086, 0)                           # the purse is held there, so thick
const THICK := 0.019
const MOUTH := 0.120
const TIPPED := 2.15                                         # radians
const DOWN := 1.7                                            # seconds, as long as the keeper pulls at the rope
const OVER := 0.12                                           # its mouth so high over the bowl
const COUNTER := 0.34                                        # so near to the line from the tray to the bowl one means the counter
const STAND := 0.60                                          # and so far before that line one stands there, or a bit farther
const LEND := 4                                              # so many baskets the shops lend
const FORGOT := 12.0                                         # seconds until an empty one that nobody wants is taken back
const LEFT := 3.0                                            # and until the keeper takes what is paid off the tray: it is at the cart anyway
const BELL := 0.144                                          # it hangs so high on its stand

var market: Market
var kitchen: Kitchen
var shop := ""
var root: Node3D
var keeper: Object
var open := 1.0
const STIRS := 6.0                                           # seconds after the last one has gone the tray comes to rest
var _stirs := STIRS
var centre := Vector2.ZERO
var wide := 2.0
var wares := {}                                              # place -> how it lies there, in the world. A place is called like its ware, a second one oil_2: see food()
var stock := {}                                              # place -> the number of the one that lies there
var on_tray: Array = []                                      # ids that lie there and nobody has paid
var inside := 0                                              # coins in the bowl
var table := Tray.new()
var _plank: Node3D
var _tray: Node3D
var _bowl: Node3D
var _level := Basis()                                        # the plank when it is straight
var _side := 1.0                                             # the tray is on this side of it
var _tilt := 0.0
var _body := AnimatableBody3D.new()
var _gone := {}
var _alone := 0.0
var _full := false
var _coins := MultiMeshInstance3D.new()
var _fall := []                                              # {from, to, t, long, spin}
var _slates := {}                                            # id -> [picture, texture, what stands on it]
var _in := {}                                                # cooks that are in the shop
var payer := 0                                               # who has the purse in the hand, 0: it lies on the counter
var _pouch := StaticBody3D.new()
var _pouch_k := 0.0                                          # 0 on the counter .. 1 in the hand
var _pouch_t := 0.0                                          # 0 upright .. 1 upside down
var _none := false                                           # it is empty
var _lies := Transform3D()                                   # where it lies
var _have := []                                             # its little tag: picture, texture, what stands on it
var _best := Transform3D()                                   # where today's cut lies
var _cut := ""                                               # and which one it is
var _rests := {}                                             # what lies on the tray -> so long already, -1: it is held fast
var _dish := AnimatableBody3D.new()                          # one can point at the bowl
var _gone_home := {}                                         # station -> it is bought, and the shop shows it so
var _pulls := ""                                            # the station the keeper lets down right now
var _coming := {}                                            # station that is being let down -> see _hang()
var sales := 0                                               # goes up with everything that is sold: whoever pays sees it by that
var took := {}                                               # id -> when somebody here took it off the shelf, so that a second quick press isn't "put it back"
var _toward := Vector3.BACK                                  # from the keeper to whoever buys
var _mid := Vector3.ZERO                                     # the middle between tray and bowl
var _before := Vector2.INF                                   # where one stands to buy
var _basket := Transform3D(Basis(), Vector3.INF)             # where the basket to borrow stands
var _no_basket := 0.0
var _idle := {}                                              # a lent basket nobody wants -> so long already
var _swept := {}                                             # what is paid and lies on the tray -> so long
var _out := []                                               # ids somebody carries and hasn't paid
var _knock := 0.0                                            # the plank tips over: seconds left
var _bell: Node3D
var _cord: MeshInstance3D
var _sway := Vector2.ZERO                                    # radians, and how fast


## where goods are put down: whatever part of the counter you point at, you mean the tray
class Tray:
	extends Table

	func _ready() -> void:
		transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0, at.y))

	## its middle
	func spot_on() -> Vector3:
		return Vector3(at.x, top, at.y)


func _ready() -> void:
	_plank = root.find_child("plank", true, false)
	_tray = root.find_child("tray", true, false)
	_bowl = root.find_child("bowl", true, false)
	var spots: Array[Vector2] = []
	for n: Node in root.find_children("*", "Node3D", true, false):
		var id := str(n.name).trim_prefix("ware_").trim_prefix("tag_")
		if str(n.name) == "ware_cut":
			_best = (n as Node3D).global_transform.orthonormalized()
			spots.append(Vector2(_best.origin.x, _best.origin.z))
		elif id != str(n.name) and Worth.WARES.get(food(id), {}).get("shop", "") == shop:
			wares[id] = _top(id, n)
			spots.append(Vector2(wares[id].origin.x, wares[id].origin.z))
		elif str(n.name) in ["door", "keeper", "tray"]:
			spots.append(Vector2(n.global_position.x, n.global_position.z))
	for id: String in Worth.for_sale(shop):
		if not wares.has(id):
			push_warning("the %s has no place for %s" % [shop, id])
	for p in spots:
		centre += p / spots.size()
	for p in spots:
		wide = maxf(wide, p.distance_to(centre) + 0.6)
	if _plank:
		_level = _plank.basis
		_side = signf(_plank.to_local(_tray.global_position).x) if _tray and _plank.to_local(_tray.global_position).x else 1.0
	if _tray and _bowl:
		_mid = (_tray.global_position + _bowl.global_position) * 0.5
		var from := root.find_child("keeper", true, false) as Node3D
		var way := _mid - from.global_position if from else _tray.global_position - _bowl.global_position
		var b := _plank.global_basis.orthonormalized() if _plank else root.global_basis.orthonormalized()
		var best := -INF
		for w: Vector3 in [b.x, -b.x, b.z, -b.z]:            # straight across the counter
			if w.dot(way) > best:
				best = w.dot(way)
				_toward = Vector3(w.x, 0, w.z).normalized()
	if _tray:
		_counter()
	_todays()
	for id: String in wares:
		var at := root.find_child("price_" + id, true, false) as Node3D
		if at:
			_slates[id] = _slate(at, 0.7)
	var top := root.find_child("price_cut", true, false) as Node3D
	if top:
		_slates.cut = _slate(top, 0.8)
	var sum := root.find_child("slate", true, false) as Node3D
	if sum:
		_slates[""] = _slate(sum, 1.0)
	_draw_slates()
	market.bought.connect(func(_id: String) -> void: _draw_slates())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Paint.mesh(Purse.MODEL, "Coin")
	mm.instance_count = ALL
	mm.visible_instance_count = 0
	_coins.multimesh = mm
	_coins.material_override = Paint.mat(Purse.COIN)
	_coins.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_coins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_coins)
	if _bowl:
		_coins.global_position = _bowl.global_position
		mm.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
		_purse()
		_hang_bell()
	open = Market.hours_at(Day.hour)
	_find_basket.call_deferred()
	if is_instance_valid(keeper) and keeper.has_signal("lowers"):
		keeper.lowers.connect(func(id: String, _secs: float) -> void: _pulls = id)


func _counter() -> void:
	table.spot = "shop_" + shop
	table.at = Vector2(_tray.global_position.x, _tray.global_position.z)
	table.half = Vector2(TRAY, TRAY)
	table.top = _tray.global_position.y
	table.turn = _tray.global_basis.get_euler().y
	add_child(table)
	kitchen.tables.append(table)
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.sync_to_physics = false
	_body.physics_material_override = PhysicsMaterial.new()
	_body.physics_material_override.friction = 1.0
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(TRAY * 2.0, 0.03, TRAY * 2.0)
	c.shape = b
	c.position.y = -0.015
	_body.add_child(c)
	add_child(_body)
	_body.global_transform = _tray.global_transform.orthonormalized()


## The cooks' purse. It is there when one of them is, and it knows how many coins they have
func _purse() -> void:
	_dish.collision_layer = 1
	_dish.collision_mask = 0
	_dish.sync_to_physics = false
	var c := CollisionShape3D.new()
	c.shape = CylinderShape3D.new()
	c.shape.radius = BOWL
	c.shape.height = 0.05
	c.position.y = 0.025
	_dish.add_child(c)
	add_child(_dish)
	_dish.global_transform = _bowl.global_transform.orthonormalized()
	var to := _tray.global_position - _bowl.global_position if _tray else _bowl.global_basis.z      # from the keeper to who buys
	var z := Vector3(to.x, 0, to.z).normalized()
	var own := root.find_child("purse", true, false) as Node3D
	var at := own.global_position if own else (_tray if _tray else _bowl).global_position + Vector3.UP.cross(z) * (TRAY + 0.16) + Vector3.DOWN * 0.04
	_lies = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z) * Basis(Vector3.UP, -0.2), at)
	_pouch.collision_layer = 0
	_pouch.collision_mask = 0
	_pouch.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := Paint.part(Market.MODEL, "Pouch")
	m.material_override = Paint.mat(Market.PAINT)
	_pouch.add_child(m)
	var s := CollisionShape3D.new()
	s.shape = CapsuleShape3D.new()
	s.shape.radius = 0.05
	s.shape.height = 0.125
	s.position.y = 0.062
	_pouch.add_child(s)
	var tag := Node3D.new()
	tag.transform = Transform3D(Basis(Vector3.RIGHT, -0.30), Vector3(0.012, 0.034, 0.055))
	_pouch.add_child(tag)
	_have = _slate(tag, 0.52)
	_pouch.visible = false
	add_child(_pouch)
	_pouch.global_transform = _lies


func leave() -> void:
	kitchen.tables.erase(table)
	for id: String in foods():
		for it: Item in _about(id):
			if market.strange(it) and it.holders.is_empty():
				kitchen.remove_item(it.id)
	for id: String in stock:
		if kitchen.thing(stock[id]) and kitchen.thing(stock[id]).shelved:
			kitchen.remove_item(stock[id])
	stock.clear()


# ------------------------------------------------------------ what costs what

func sum() -> int:
	return on_tray.reduce(func(s: int, id: String) -> int: return s + Market.price(id), 0)


## coins that are still missing
func left() -> int:
	return maxi(0, sum() - inside)


func over_tray(p: Vector3, more := 0.0) -> bool:
	if _tray == null:
		return false
	var q := _tray.global_transform.affine_inverse() * p
	return absf(q.x) < TRAY + 0.03 + more and absf(q.z) < TRAY + 0.03 + more and q.y > -0.06 and q.y < 0.5


## a basket that stands on the tray
func basket() -> Trug:
	for it in kitchen.items:
		if it is Trug and it.worn == 0 and it.holders.is_empty() and over_tray(it.global_position):
			return it
	return null


## A place on the counter, seen by whoever buys: so far to the right of the middle of the tray, and so far towards them
func on_tray_at(x: float, z: float) -> Vector3:
	return Vector3(_tray.global_position.x, table.top, _tray.global_position.z) + Vector3.UP.cross(_toward) * x + _toward * z


## where one stands to buy
func before() -> Vector2:
	if _before == Vector2.INF:
		var m := Vector2(_mid.x, _mid.z)
		var to := Vector2(_toward.x, _toward.z)
		_before = m + to * 0.8
		for i in 16:
			var q := m + to * (STAND + 0.04 * i)
			if table.gap(q) > 0.29 and Clearing.room_for(q, Clearing.high(q), true).distance_to(q) < 0.03:
				_before = q
				break
	return _before


## seconds, as the game counts them
static func now() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


func is_in(c: Cook) -> bool:
	return _in.has(c.peer)


## Does this line of sight mean the counter: its balance, the purse, or the keeper behind it? `far`: up to there one sees
func meant(from: Vector3, way: Vector3, far: float) -> bool:
	if _bowl == null or _tray == null:
		return false
	var end := from + way * (far + 0.12)
	var up := Vector3.UP * 0.05
	if _apart(from, end, _tray.global_position + up, _bowl.global_position + up) < COUNTER or _apart(from, end, _pouch.global_position, _pouch.global_position + Vector3.UP * 0.14) < 0.16:
		return true
	if is_instance_valid(keeper) and keeper is Node3D:
		var p: Vector3 = (keeper as Node3D).global_position
		return _apart(from, end, p + Vector3.UP * 0.9, p + Vector3.UP * 1.55) < 0.30
	return false


static func _apart(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var p := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return p[0].distance_to(p[1])


## what lies at this place: "oil_2" is oil, "bowls_2" is a ware of its own
static func food(place: String) -> String:
	return place if Worth.ware(place) or not "_" in place else place.rsplit("_", true, 1)[0]


## every ware of this shop once, however many places it has
func foods() -> Array:
	return wares.keys().filter(func(place: String) -> bool: return food(place) == place)


## where this one lies on the shelf, "" if it doesn't
func place_of(it: Item) -> String:
	var place: Variant = stock.find_key(it.id)
	return place if place is String and wares.has(place) else ""


## The place this line of sight means: what lies there, the heap it lies on, its small slate, or the station on its ropes. "" if none
func aimed(from: Vector3, way: Vector3, far: float) -> String:
	var best := ""
	var least := 1.0
	for id: String in wares:
		for w: Array in _aims(id):                           # [where, how far around that]
			var along: float = (w[0] - from).dot(way)
			if along < 0.15 or along > far + maxf(w[1], 0.25):     # (the solid of a shelf is a plain box and often sticks out in front of the slate)
				continue
			var off: float = (from + way * along).distance_to(w[0]) / w[1]
			if off < least:
				least = off
				best = id
	return best


func _aims(id: String) -> Array:
	if not _aim.has(id):
		var all := [[(wares[id] as Transform3D).origin + Vector3.UP * 0.02, 0.17]]
		var called := "cut" if Worth.ware(id).has("cut") else id
		var what := "cut" if called == "cut" else food(id)
		for w: Array in [["price_", 0.09], ["rope_", 0.42], ["pile_", 0.20]]:
			var n := root.find_child(w[0] + called, true, false) as Node3D
			if n:
				all.append([n.global_position, w[1]])
		var here: Vector3 = wares[id].origin
		for n: Node3D in root.find_children("also_%s_*" % what, "Node3D", true, false):
			var p := n.global_position                       # it belongs to the nearest place of that food
			var nearer := func(o: String) -> bool: return food(o) == food(id) and p.distance_to(wares[o].origin) < p.distance_to(here)
			if str(n.name).trim_prefix("also_%s_" % what).is_valid_int() and not wares.keys().any(nearer):
				all.append([p, 0.20])
		_aim[id] = all
	return _aim[id]


var _aim := {}


## what this cook has in the hands and in the basket, of this shop and not paid
func carries(c: Cook) -> Array:
	var ids := []
	for h in c.hands:
		if h.held:
			_count(h.held.kind, ids)
	var t := market.gather().trug_of(c.peer) if market.gather() else null
	if t:
		for e: Dictionary in t.things:
			_count(e.kind, ids)
	return ids


## what all of these cost
static func worth(ids: Array) -> int:
	return ids.reduce(func(n: int, id: String) -> int: return n + Market.price(id), 0)


static func together(a: Array, b: Array) -> Array:
	return a + b.filter(func(id: String) -> bool: return id not in a)


func bowl_at() -> Vector3:
	return _bowl.global_position


## what of this shop such a thing is, "" if nothing
func ware_of(kind: String) -> String:
	var id := kind.trim_prefix("ware_")
	return id if (wares.has(id) or Worth.ware(id).has("cut") and Worth.ware(id).shop == shop) and Market.kind_of(id) == kind else ""


# ------------------------------------------------------------ the host looks after it

func _physics_process(_dt: float) -> void:
	var near := kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(centre) < wide + NEAR)
	_stirs = STIRS if near else _stirs - _dt
	if _stirs > 0.0:                                         # what lies on the tray is looked at only while somebody could see or touch it
		_turn_plank()
	_todays()
	var beat := Engine.get_physics_frames() + get_index() * 7
	if beat % 10 == 0:
		var now := []
		for c: Cook in kitchen.cooks.values():
			if is_in(c):
				now = together(now, carries(c))
		if now != _out or beat % 30 == 0:                    # a new cart, a friend's cart: what is theirs changes without anybody paying
			_out = now
			_draw_slates()
	if not kitchen.host() or (Engine.get_physics_frames() + get_index()) % ASKS != 0:
		return
	var dt := ASKS / float(Engine.physics_ticks_per_second)
	_alone = 0.0 if near else _alone + dt
	if near:
		_full = true
		_fill(dt)
		_weigh()
		_sweep(dt)
		_nobody_steals()
		_lend(dt)
	elif _full and _alone > LEAVES:
		_full = false
		_clear_away()


## The one that is really there is the topmost of a painted heap, and lies in it as the heap wants it, see shops/README.md
func _top(id: String, spot: Node3D) -> Transform3D:
	var tops: Dictionary = root.about.get("tops", {}) if "about" in root else {}
	if not tops.has(id):
		return spot.global_transform.orthonormalized()
	var t: Array = tops[id]
	return (root.global_transform * Transform3D(Vector3(t[0], t[1], t[2]), Vector3(t[3], t[4], t[5]), Vector3(t[6], t[7], t[8]), Vector3(t[9], t[10], t[11]))).orthonormalized()


## A new day, a new piece on the best place. Every device does that by itself
func _todays() -> void:
	var c := Worth.cut_of(Day.number) if _best != Transform3D() else ""
	if c == _cut:
		return
	if kitchen.thing(stock.get(_cut, -1)) and kitchen.thing(stock[_cut]).shelved:
		kitchen.remove_item(stock[_cut])
	stock.erase(_cut)
	wares.erase(_cut)
	_cut = c
	if c:
		wares[c] = _best * lying(c)
	_draw_slates()


## its middle over the middle of the place, its long side along it
static func lying(id: String) -> Transform3D:
	var card: Dictionary = Cards.all[id]
	var b := Basis.from_euler(card.get("lay", Vector3.ZERO) * PI / 180.0)
	var box := Foods.skin(id).get_aabb()
	var now := Transform3D(b, Vector3.ZERO) * box
	if now.size.z > now.size.x:
		b = Basis(Vector3.UP, PI * 0.5) * b
		now = Transform3D(b, Vector3.ZERO) * box
	return Transform3D(b, -Vector3(now.get_center().x, now.position.y, now.get_center().z))


func _fill(dt: float) -> void:
	for id: String in wares:
		if id == _cut and id != market.cut():                # it is sold: come back tomorrow
			continue
		var it := kitchen.thing(stock.get(id, -1))
		if Worth.ware(id).has("gift") and market.has(id):    # there was only one of it, and it stands at the cart
			if it and it.shelved:
				kitchen.vanish(it, true)
			continue
		if it and it.shelved:
			_gone[id] = 0.0
			continue
		_gone[id] = _gone.get(id, SOON) + dt
		if _gone[id] >= SOON and _about(food(id)).size() < (LOOSE if id != _cut else 1):
			_gone[id] = 0.0
			market.all(market.puts, [shop, id, market.number()])


## those of one ware that somebody has taken from the shelf
func _about(id: String) -> Array:
	var kind := Market.kind_of(id)
	return kitchen.items.filter(func(it: Item) -> bool: return (it.kind == kind and not it.shelved or id == _cut and it is Trug and it.things.any(func(e: Dictionary) -> bool: return e.kind == kind)) and Vector2(it.global_position.x, it.global_position.z).distance_to(centre) < wide + LOST)


func _weigh() -> void:
	var ids := []
	for it in kitchen.items:
		if not it.holders.is_empty() or it.inside or not over_tray(it.global_position):
			continue
		if it is Trug:
			if it.worn == 0:
				for e: Dictionary in it.things:
					_count(e.kind, ids)
		else:
			_count(it.kind, ids)
	ids.sort()
	if ids != on_tray:
		market.all(market.lies, [shop, ids])
	if inside > sum():                                       # somebody took it back, and has its coins again
		market.all(market.paid, [shop, sum() - inside, sum(), market.evening().coins + inside - sum()])
	elif sum() > 0 and inside == sum():
		_sell()


## What is paid and still lies on the tray the keeper takes after a moment: its crate at the cart is full now, and the tray is free for the next
func _sweep(dt: float) -> void:
	var here := {}
	for it: Item in kitchen.items.duplicate():
		if it is Trug or not it.holders.is_empty() or it.inside or it.shelved or not over_tray(it.global_position) or ware_of(it.kind) == "" or not market.has(ware_of(it.kind)):
			continue
		here[it.id] = _swept.get(it.id, 0.0) + dt
		if here[it.id] > LEFT:
			here.erase(it.id)
			kitchen.vanish(it, true)
	_swept = here


## One stands ready by the door, and what somebody has left lying about empty comes back
func _lend(dt: float) -> void:
	if _basket.origin == Vector3.INF or market.gather() == null:
		return
	var lent := market.lent()
	for t: Trug in lent:
		var p := Vector2(t.global_position.x, t.global_position.z)
		var idle := t.worn == 0 and t.holders.is_empty() and t.things.is_empty() and p.distance_to(centre) < wide + LOST and t.global_position.distance_to(_basket.origin) > 0.4
		if not idle or kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(p) < 3.0):
			_idle.erase(t.id)
			continue
		_idle[t.id] = _idle.get(t.id, 0.0) + dt
		if _idle[t.id] > FORGOT:
			_idle.erase(t.id)
			market.takes_back(t)
	if lent.any(func(t: Trug) -> bool: return t.worn == 0 and t.global_position.distance_to(_basket.origin) < 0.4):
		_no_basket = 0.0
	elif lent.size() < LEND:
		_no_basket += dt
		if _no_basket > SOON:
			_no_basket = 0.0
			market.all(market.lends, [market.number(), _basket])


func _count(kind: String, ids: Array) -> void:
	var id := ware_of(kind)
	if id and id not in ids and not market.has(id):
		ids.append(id)


## coins from somebody's purse
func take(n: int) -> void:
	n = mini(n, mini(left(), market.evening().coins))
	if n > 0:
		market.all(market.paid, [shop, n, inside + n, market.evening().coins - n])


func _sell() -> void:
	var ids := on_tray.duplicate()
	for id: String in ids:
		if Worth.ware(id).has("gift"):
			market.gifts().deliver(Worth.ware(id).gift)
	market.all(market.sold, [shop, ids])
	for it: Item in kitchen.items.duplicate():               # the keeper takes tags and jars: what they stand for is at the cart
		if it.holders.is_empty() and it.kind.begins_with("ware_") and ware_of(it.kind) in ids and over_tray(it.global_position):
			if Worth.ware(ware_of(it.kind)).has("cut"):
				market.all(market.hands_over, [ware_of(it.kind), kitchen.new_id(), it.global_transform])
			kitchen.vanish(it, true)


var _outside := {}                                          # id -> for how many looks it has been out there


func _nobody_steals() -> void:
	var was := _outside
	_outside = {}
	for it: Item in kitchen.items.duplicate():
		var p := Vector2(it.global_position.x, it.global_position.z)
		var far := p.distance_to(centre) - wide
		if far < OUT or far > LOST:
			continue
		_outside[it.id] = was.get(it.id, 0) + 1
		if _outside[it.id] < 4:                                # where a friend is one sees a moment late: they reach for the shelf already, and here they are still in the street
			continue
		if it is Trug:
			var kinds := []
			for e: Dictionary in it.things:
				var id := ware_of(e.kind)
				if id and e.kind not in kinds and not market.has(id):
					kinds.append(e.kind)
			if kinds:
				market.all(market.back, [shop, it.id, kinds])
		elif not it.shelved and ware_of(it.kind) and not market.has(ware_of(it.kind)):
			market.all(market.back, [shop, -1, []])
			kitchen.vanish(it)


## Nobody is here any more: what lies about goes, and the shelves are only for the eye
func _clear_away() -> void:
	for it: Item in kitchen.items.duplicate():               # what is paid and forgotten is brought to the cart
		if it is Food and it.kind.begins_with("cut_") and it.holders.is_empty() and it.inside == null and Vector2(it.global_position.x, it.global_position.z).distance_to(centre) < wide + LOST:
			market.brings_home(it)
	for t: Trug in market.lent():
		if t.worn == 0 and Vector2(t.global_position.x, t.global_position.z).distance_to(centre) < wide + LOST:
			market.takes_back(t)
	for id: String in foods():
		for it: Item in _about(id):
			if it.holders.is_empty() and not it is Trug:
				kitchen.vanish(it)
	for id: String in wares:
		if kitchen.thing(stock.get(id, -1)):
			kitchen.vanish(kitchen.thing(stock[id]))


# ------------------------------------------------------------ on every device

func on_put(ware: String, id: int) -> void:
	if not wares.has(ware) or kitchen.thing(id):
		return
	var it := kitchen.make(Market.kind_of(food(ware)), id, wares[ware])
	it.shelve(true)
	stock[ware] = id
	var full := it.skin.scale                                # a sack isn't drawn as large as it was made
	it.skin.scale = full * 0.6
	it.create_tween().tween_property(it.skin, "scale", full, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func on_lies(ids: Array) -> void:
	var more := ids.size() > on_tray.size()
	on_tray = ids
	_draw_slates()
	if more:
		tell("weighs")


func on_paid(n: int, all: int) -> void:
	inside = all
	_draw_slates()
	if n < 0:
		Sfx.play("coins", bowl_at(), 0.5)
		return
	for i in mini(n, 6):
		var from := mouth() + Vector3(randf_range(-0.012, 0.012), 0, randf_range(-0.012, 0.012))
		var to := bowl_at() + Vector3(randf_range(-0.03, 0.03), 0.02, randf_range(-0.03, 0.03))
		_fall.append({from = from, to = to, t = -0.015 * i, long = sqrt(2.0 * maxf(0.02, from.y - to.y) / 9.8), spin = randf_range(8.0, 15.0)})
	tell("coin")


func on_sold(ids: Array) -> void:
	on_tray = []
	inside = 0
	sales += 1
	_knock = 0.55
	for it in kitchen.items:                                 # out of the basket too
		if it is Trug and it.worn == 0 and over_tray(it.global_position):
			for id: String in ids:
				while Market.kind_of(id).begins_with("ware_") and it.pop(Market.kind_of(id)):
					if Worth.ware(id).has("cut"):
						it.add(id)
	_draw_slates()
	Sfx.play("coins", bowl_at(), 0.6)
	tell("paid")
	for id: String in ids:
		if Worth.ware(id).has("gift"):
			if root.find_child("rope_" + id, true, false):    # bowls don't hang: they are just gone
				tell("lets_down", [id])
				_coming[id] = [-3.5 * _coming.size(), 0.0]    # several of them come down one after the other


func on_back(at: Vector3) -> void:
	if at != Vector3.INF:
		Sfx.play("puff", at, 0.5)
	tell("back")


## what the keeper is told: came_in(cook), weighs(), coin(), paid(), short(), back(), lets_down(id), shut(), open()
func tell(what: String, args := []) -> void:
	if is_instance_valid(keeper) and keeper.has_method(what):
		keeper.callv(what, args)


func _process(dt: float) -> void:
	for c: Cook in kitchen.cooks.values():
		var here := c.place.distance_to(centre) < wide
		if here and not _in.has(c.peer):
			tell("came_in", [c])
		if here:
			_in[c.peer] = true
		else:
			_in.erase(c.peer)
	for who: int in _in.keys():
		if not kitchen.cooks.has(who):
			_in.erase(who)
	_hang(dt)
	var was := open
	open = move_toward(open, 1.0 if _in else Market.hours_at(Day.hour), dt * 0.8)      # nobody is shut in
	if was > 0.5 and open <= 0.5:
		tell("shut")
	elif was <= 0.5 and open > 0.5:
		tell("open")
	_draw_coins(dt)
	_move_purse(dt)
	_swing_bell(dt)
	if payer == kitchen.me() and kitchen.flat and not kitchen.flat.working():      # whoever walked away has put it down
		market.lift(self, false)


## The stations hang from the beams until they are bought. The keeper lets one down hand over hand, and from then on it stands on the carved camp instead
func _hang(dt: float) -> void:
	for id: String in wares:
		if not Worth.ware(id).has("gift"):
			continue
		if _coming.has(id):                                  # [seconds since it was paid, seconds since the keeper began to pull]
			var w: Array = _coming[id]
			w[0] += dt
			if w[1] > 0.0 or w[0] > 9.0 or not is_instance_valid(keeper) or not keeper.has_signal("lowers") or _pulls == id:
				w[1] += dt / DOWN
			if root.has_method("lower"):
				root.lower(id, minf(1.0, w[1]))
			if w[1] < 1.15:                                  # a moment on the straw
				continue
			if root.has_node("Mini_" + id):                  # on the carved camp one sees where it will stand
				(root.get_node("Mini_" + id) as Node3D).visible = true
			if w[0] < 600.0 and kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(centre) < wide + SEEN):
				continue                                     # and it goes to the cart when nobody looks: nothing vanishes before your eyes
			_coming.erase(id)
		var yes := market.has(id)
		if _gone_home.get(id) == yes:
			continue
		_gone_home[id] = yes
		if root.has_method("owned"):
			root.owned(id, yes)
		elif yes and root.has_method("sold"):
			root.sold(id)


## Down on the side of the goods, up with every coin, and over when it is paid
func _turn_plank() -> void:
	if _plank == null or _tray == null:
		return
	var goal := 0.35
	if sum() > 0:
		goal = lerpf(-1.0, 0.9, inside / float(sum()))
	elif _knock > 0.0:                                       # paid: over it goes, and pulls at the cord of the bell
		_knock -= get_physics_process_delta_time()
		goal = 1.0
	_tilt = lerpf(_tilt, goal, 0.12)
	var was := _tray.global_transform.orthonormalized()
	_plank.basis = _level * Basis(Vector3.BACK, _tilt * TIPS * _side)
	_body.global_transform = _tray.global_transform.orthonormalized()
	table.top = _tray.global_position.y
	if _bowl:
		_dish.global_transform = _bowl.global_transform.orthonormalized()
	for it in kitchen.items:
		if it is Trug and it.worn == 0 and not it.hooked and over_tray(it.global_position):      # it stands wherever it was put, so it is taken along
			it.ride_on(was, _body.global_transform)
	_keep_still(was)


## What lies on the tray stays where it was put, a round leg of lamb too, and goes up and down with it. Whoever has the thing sees to it, the others hear where it is
func _keep_still(was: Transform3D) -> void:
	var by := _body.global_transform * was.affine_inverse()
	var here := {}
	for it in kitchen.items:
		if it is Trug or not it.holders.is_empty() or it.inside or it.carrier or it.shelved or not it.mine() or not over_tray(it.global_position):
			continue
		here[it] = _rests.get(it, 0.0)
		if here[it] < 0.0:
			it.global_transform = (by * it.global_transform).orthonormalized()
		elif it.linear_velocity.length() < 0.4:
			var low: float = ((was.affine_inverse() * it.global_transform) * it.skin.get_aabb()).position.y
			here[it] += get_physics_process_delta_time() * (4.0 if low < 0.025 else 1.0)
			if here[it] > 0.4:
				here[it] = -1.0
				it.freeze = true
	if _rests.keys().any(func(it: Variant) -> bool: return not here.has(it)):                   # one was taken: what lay on top of it may fall
		for it: Item in here:
			if here[it] < 0.0:
				here[it] = 0.0
				it.settle()
	_rests = here


func _draw_coins(dt: float) -> void:
	var mm := _coins.multimesh
	if _bowl == null or inside == 0 and _fall.is_empty() and mm.visible_instance_count == 0:
		return
	var home := _coins.global_transform.affine_inverse()
	var k := 0
	for i in mini(inside, FEW):
		var a := i * 2.4
		var r := minf(0.055, 0.0115 * sqrt(float(i) + 0.3)) * (1.0 - 0.012 * i)
		mm.set_instance_transform(k, home * Transform3D(Basis(Vector3(cos(a * 1.7), 0, sin(a * 1.7)), 0.22) * Basis(Vector3.UP, a), bowl_at() + Vector3(cos(a) * r, 0.020 + 0.0016 * i + 0.10 * r, sin(a) * r)))
		k += 1
	for w: Dictionary in _fall.duplicate():
		w.t += dt / maxf(0.05, w.long)
		if w.t >= 1.0:
			_fall.erase(w)
			Sfx.play("coin", w.to, 0.5)
		elif w.t >= 0.0 and k < ALL:
			var p: Vector3 = (w.from as Vector3).lerp(w.to, w.t)
			p.y = lerpf(w.from.y, w.to.y, w.t * w.t)
			mm.set_instance_transform(k, home * Transform3D(Basis(Vector3(0.3, 0.2, 1).normalized(), w.t * w.spin), p))
			k += 1
	mm.visible_instance_count = k


# ------------------------------------------------------------ the purse

func on_lifted(who: int, empty: bool) -> void:
	if who and not payer:
		Sfx.play("coins" if not empty else "soft", _pouch.global_position, 0.35)
	payer = who
	_none = empty
	if empty and who:
		tell("short")


## how far it is: coins run out of it
func runs() -> bool:
	return payer != 0 and _pouch_k > 0.9 and _pouch_t > 0.62


func mouth() -> Vector3:
	return _pouch.global_transform * Vector3(0, MOUTH, 0) if _pouch.visible else bowl_at() + Vector3.UP * 0.15


## How it is held over the bowl by this cook: it is tipped to the left, so one sees the coins fall. `high`: where the mouth of the thing is, `k`: how far it is tipped
func over_it(c: Cook, high: float, k: float) -> Transform3D:
	var side := -c.facing().x
	side = Vector3(side.x, 0, side.z).normalized()
	var b := Basis(Vector3.UP.cross(side).normalized(), TIPPED * k) * Basis(Vector3.UP, c.yaw)
	return Transform3D(b, bowl_at() + Vector3.UP * (OVER + 0.05 * (1.0 - k)) - side * 0.02 - b.y * high)


func _move_purse(dt: float) -> void:
	if _bowl == null:
		return
	var here := not _in.is_empty()
	if here != _pouch.visible:
		_pouch.visible = here
		_pouch.collision_layer = 1 if here else 0
	if not here:
		return
	if payer and not kitchen.cooks.has(payer):
		payer = 0
	var c: Cook = kitchen.cooks.get(payer)
	_pouch_t = move_toward(_pouch_t, 1.0 if c and _pouch_k > 0.75 else 0.0, dt * (3.4 if c else 5.0))
	_pouch_k = move_toward(_pouch_k, 1.0 if c or _pouch_t > 0.3 else 0.0, dt * 3.6)
	if c:
		var k := smoothstep(0.0, 1.0, _pouch_t)
		if _none and k > 0.9:                                # nothing comes: it is shaken
			k += 0.10 * sin(Time.get_ticks_msec() * 0.03)
		_up = over_it(c, MOUTH, k)
	elif _pouch_t > 0.0:
		_up = _up.interpolate_with(Transform3D(_lies.basis, _up.origin), 1.0 - exp(-12.0 * dt))
	var g := smoothstep(0.0, 1.0, _pouch_k)
	var at := _lies.interpolate_with(_up, g) if g > 0.0 else _lies
	at.origin.y += 0.07 * sin(PI * g)
	_pouch.global_transform = at
	var have := str(market.purse())
	if _have and _have[2] != have:
		_have[2] = have
		Purse.brand(_have[0], have)
		_have[1].update(_have[0])


var _up := Transform3D()


## for the hand that has it
func neck() -> Array:
	return [_pouch.global_transform * NECK, _pouch.global_basis.y]


# ------------------------------------------------------------ the bell: the plank pulls at its cord when it tips over

func _hang_bell() -> void:
	var own := root.find_child("bell", true, false) as Node3D
	var at := Transform3D(Basis(Vector3.UP.cross(_toward), Vector3.UP, _toward), bowl_at())
	if own:
		at.origin = own.global_position
	else:                                                    # beside the bowl, on the wood
		var away := _bowl.global_position - _tray.global_position if _tray else Vector3.ZERO
		at.origin += Vector3(away.x, 0, away.z).normalized() * 0.20 - _toward * 0.12
		at.origin.y = _lies.origin.y
	var stand := Paint.part(Market.MODEL, "Bell_Stand")
	stand.material_override = Paint.mat(Market.PAINT)
	add_child(stand)
	stand.global_transform = at
	_bell = Node3D.new()
	_bell.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_bell)
	_bell.global_transform = at * Transform3D(Basis(), Vector3(0, BELL, 0))
	var m := Paint.part(Market.MODEL, "Bell")
	m.material_override = Paint.mat(Market.PAINT)
	_bell.add_child(m)
	_cord = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0022
	c.bottom_radius = 0.0022
	c.height = 1.0
	c.radial_segments = 4
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	_cord.mesh = c
	_cord.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.25, 1.10, 0.80))
	_cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cord.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cord.visible = false                                     # it has no place before somebody has been in here
	add_child(_cord)
	for n: MeshInstance3D in [stand, m, _cord]:
		n.visibility_range_end = 12.0


func rings() -> void:
	Sfx.play("shop_bell", _bell.global_position, 0.8)
	_sway.y += 9.0
	if kitchen.my_cook() and is_in(kitchen.my_cook()):
		Sfx.buzz(20)


func _swing_bell(dt: float) -> void:
	if _bell == null or _in.is_empty():
		return
	dt = minf(dt, 0.05)
	if _knock > 0.0 and _knock < 0.40 and not _rung:         # the plank is down
		_rung = true
		rings()
	elif _knock <= 0.0:
		_rung = false
	for i in 2:
		_sway.y += (-_sway.x * 120.0 - _sway.y * 2.6) * dt * 0.5
		_sway.x += _sway.y * dt * 0.5
	var g := _bell.global_transform
	_bell.basis = Basis(Vector3.UP.cross(_toward), clampf(_sway.x, -0.6, 0.6)) * Basis(Vector3.UP.cross(_toward), Vector3.UP, _toward)
	var a := g * Vector3(0, -0.045, 0.0)                     # from its rim down to the end of the plank
	var b := _bowl.global_transform.origin + (_bell.global_position - _bowl.global_position) * Vector3(1, 0, 1) * 0.42
	var d := a - b
	var y := d.normalized()
	var x := y.cross(Vector3(0.3, 0.1, 0.9)).normalized()
	_cord.visible = true
	_cord.global_transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), (a + b) * 0.5)


var _rung := false


## where the basket to borrow stands: by the door, where nobody has to walk round it
func _find_basket() -> void:
	var own := root.find_child("basket", true, false) as Node3D
	if own:
		_basket = Transform3D(Basis(Vector3.UP, own.global_basis.get_euler().y), own.global_position)
		return
	var door := root.find_child("door", true, false) as Node3D
	if door == null:
		return
	var from := Vector2(door.global_position.x, door.global_position.z)
	var in_ := (centre - from).normalized()
	var best := INF
	for i in 60:
		var q := from + in_.rotated((1 if i % 2 else -1) * (0.45 + 0.20 * (i / 2 % 6))) * (0.8 + 0.22 * (i / 12))
		var far := Clearing.room_for(q, Clearing.high(q), true).distance_to(q)
		if far > 0.02:
			continue
		var bad := q.distance_to(from) + 0.6 * absf(absf(in_.angle_to(q - from)) - 0.9)
		for id: String in wares:
			bad += 2.0 * maxf(0.0, 0.7 - q.distance_to(Vector2(wares[id].origin.x, wares[id].origin.z)))
		if bad < best:
			best = bad
			_basket = Transform3D(Basis(Vector3.UP, atan2(in_.x, in_.y) + 0.4), Vector3(q.x, Clearing.high(q), q.y))


# ------------------------------------------------------------ the small slates

func _slate(at: Node3D, big: float) -> Array:
	var m := Paint.part(Market.MODEL, "Slate")
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/world.gdshader")
	var img := Image.create(Purse.TAG.x, Purse.TAG.y, false, Image.FORMAT_RGB8)
	var tex := ImageTexture.create_from_image(img)
	mat.set_shader_parameter("paint", tex)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 9.0
	m.scale = Vector3.ONE * big
	at.add_child(m)
	return [img, tex, null]


func _draw_slates() -> void:
	for id: String in _slates:
		var s: Array = _slates[id]
		var ware: String = _cut if id == "cut" else food(id)
		var say := str(Market.price(ware)) if id else ""
		if id == "":                                         # on the counter: all that somebody has off the shelves
			var due := worth(together(on_tray, _out)) - inside
			say = str(due) if due > 0 else ""
		elif id == "cut" and market.cut() == "":
			say = ""
		elif market.has(ware):
			say = "have"
		elif ware in _out or ware in on_tray:
			say += "b"
		if s[2] == say:
			continue
		s[2] = say
		chalk(s[0], say)
		s[1].update(s[0])


const COIN := ".###.,#####,#####,#####,.###."
const BASKET := "...###...,..#...#..,.#.....#.,#########,#.##.##.#,.##.##.#.,..#####.."      # somebody has it with them
const HAVE := "......#,.....##,#...##.,##.##..,.###...,..#....."                    # it is yours already


## chalk on slate: a number and a coin beside it, or a tick
static func chalk(img: Image, say: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var size := img.get_size()
	for y in size.y:
		for x in size.x:
			var edge := minf(minf(x, size.x - 1 - x), minf(y, size.y - 1 - y))
			img.set_pixel(x, y, (Color(0.36, 0.25, 0.16) if edge < 3.0 else Color(0.13, 0.145, 0.15)) * (1.0 + r.randf_range(-0.10, 0.10)))
	if say == "have":
		_draw(img, HAVE, Vector2i((size.x - 21) / 2, (size.y - 18) / 2), 3, Color(0.62, 0.72, 0.52))
	elif say:
		var with := say.ends_with("b")
		say = say.trim_suffix("b")
		var big := 4 if say.length() < 3 else 3              # as large as it goes: it is read across the shop
		var coin := say.length() < 3 or with                 # for three digits and a coin there is no room
		var long := say.length() * 4 * big + (10 if coin else -big)
		for i in say.length():
			_draw(img, ",".join(PackedStringArray(Slate.DIGITS[int(say[i])].split(","))), Vector2i((size.x - long) / 2 + i * 4 * big, (size.y - 5 * big) / 2), big, Color(0.82, 0.80, 0.72))
		if not coin:
			pass
		elif with:
			_draw(img, BASKET, Vector2i((size.x + long) / 2 - 13, (size.y - 14) / 2), 2, Color(0.62, 0.72, 0.52))
		else:
			_draw(img, COIN, Vector2i((size.x + long) / 2 - 10, (size.y - 10) / 2), 2, Color(0.78, 0.50, 0.26))


static func _draw(img: Image, rows: String, at: Vector2i, big: int, ink: Color) -> void:
	var y := 0
	for row in rows.split(","):
		for x in row.length():
			if row[x] == "#":
				for q in big * big:
					var p := at + Vector2i(x * big + q % big, y * big + q / big)
					if Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
						img.set_pixelv(p, ink)
		y += 1


# ------------------------------------------------------------ friends who come later

func pack() -> Array:
	return [stock, on_tray, inside]


func unpack(w: Array) -> void:
	stock = w[0]
	on_tray = w[1]
	inside = w[2]
	for id: String in stock:
		var it := kitchen.thing(stock[id])
		if it and wares.has(id) and it.holders.is_empty() and it.global_position.distance_to(wares[id].origin) < 0.02:
			it.shelve(true)
	_draw_slates()
