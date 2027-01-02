class_name Stall
extends Node3D
## One shop: its shelves, the balance on its counter, and who is told about it. Made by Market.open_stall() from the list `stock` in `root.about`, which says for
## every place where each piece lies (see shelf.gd), and from the empty nodes in `root`:
##   price_<id>  where the small slate of a food goes. price_<id>_2: if the same food has a slate of its own in a second place
##   ware_<id>, ware_<id>_2 ..    instead of the list, in a room that hasn't got one yet: how the top one of these lies there
##   also_<id>_1, _2 ..    there: more of the same, only painted. A press there takes of the nearest heap
##   tag_<id>    the same for a station: there hangs its wooden tag  rope_<id>   where the station itself hangs, its middle
##   ware_cut, price_cut    only at the butcher's: the best place, for today's cut
##   plank       what turns, round its own z                         tray, bowl  on the plank: goods on one side, coins on the other
##   slate       what all of it costs                                keeper      where it stands, looking at whoever buys       door
##   purse       where the cooks' purse lies while one of them is in the shop, on the counter; without it: beside the tray
##   basket      on the floor near the door: there stands a basket one may borrow. bell: on the counter near the bowl. Without them the shop finds a place
##
## Buying is one motion (see input/jobs/a_market_take.gd and a_market_buy.gd): press on a heap and a kilo of it is in your basket, press again and it is two, hold
## at the counter and all is paid. R lays a kilo back (a_market_back.gd). What is taken is gone from the shelf, until the trader fills it, see trader.gd.

const ASKS := 6                                              # steps of the physics from one look to the next
const NEAR := 5.0                                            # so near to the shop a cook must be for the host to look after it
const LEAVES := 25.0                                         # seconds after the last one has gone it is tidied up
const SOON := 0.9                                            # and so long until the next basket stands by the door
const DROPPED := 15.0                                        # seconds until what somebody has dropped is back on its shelf
const OUT := 1.2                                             # so far outside the shop
const SEEN := 6.0                                            # so far from the shop nobody sees what goes on in there
const LOST := 14.0                                           # and not farther than this: a thing hops back
const TRAY := 0.25                                           # half its width, where `root` doesn't say another one: WIDE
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
const BEFORE := Vector3(0, -0.113, 0.212)                    # from a free box to its slate
const LEND := 4                                              # so many baskets the shops lend
const FORGOT := 12.0                                         # seconds until an empty one that nobody wants is taken back
const LEFT := 20.0                                           # and until the keeper has brought to the cart what is paid and still lies on the tray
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
var wares := {}                                              # place -> where its heap is, in the world. A place is called like its ware, a second one oil_2: see food()
var shelves := {}                                            # place -> Shelf
var on_tray := {}                                            # what lies there and nobody has paid -> how many
var inside := 0                                              # coins in the bowl
var by_cart := false                                         # the trader's cart at the camp, see trader/stand.gd. What lies about there is the cooks' own
var table := Tray.new()
var half := TRAY
var _plank: Node3D
var _tray: Node3D
var _bowl: Node3D
var _level := Basis()                                        # the plank when it is straight
var _side := 1.0                                             # the tray is on this side of it
var _tilt := 0.0
var _body := AnimatableBody3D.new()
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
var _toward := Vector3.BACK                                  # from the keeper to whoever buys
var _mid := Vector3.ZERO                                     # the middle between tray and bowl
var _before := Vector2.INF                                   # where one stands to buy
var _basket := Transform3D(Basis(), Vector3.INF)             # where the basket to borrow stands
var _no_basket := 0.0
var _idle := {}                                              # a lent basket nobody wants -> so long already
var _swept := {}                                             # what is paid and lies on the tray -> so long
var _out := {}                                               # what the cooks in here carry and haven't paid -> how many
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
	by_cart = root is CartStand
	half = CartStand.WIDE if by_cart else TRAY
	_plank = root.find_child("plank", true, false)
	_tray = root.find_child("tray", true, false)
	_bowl = root.find_child("bowl", true, false)
	var spots: Array[Vector2] = []
	var about: Dictionary = root.get("about") if root.get("about") is Dictionary else {}
	for place: String in about.get("stock", {}):
		_opens(place, null, spots)
	for n: Node in root.find_children("*", "Node3D", true, false):
		var id := str(n.name).trim_prefix("ware_").trim_prefix("tag_")
		if str(n.name) == "ware_cut":
			_best = (n as Node3D).global_transform.orthonormalized()
			spots.append(Vector2(_best.origin.x, _best.origin.z))
		elif id != str(n.name) and not shelves.has(id):
			_opens(id, n, spots)
		elif str(n.name).begins_with("free_"):               # an empty box, for what comes from far away: see will_have()
			_empty[str(n.name)] = (n as Node3D).global_transform.orthonormalized()
		elif str(n.name) in ["door", "keeper", "tray"]:
			spots.append(Vector2(n.global_position.x, n.global_position.z))
	if by_cart:
		for at: Transform3D in _empty.values():
			spots.append(Vector2(at.origin.x, at.origin.z))
	for id: String in Worth.for_sale(shop) if not by_cart else []:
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
	if by_cart:
		will_have(root.far)
	for id: String in wares:
		var at := root.find_child("price_" + id, true, false) as Node3D
		if at:
			_slates[id] = slate(at, 0.7)
	var top := root.find_child("price_cut", true, false) as Node3D
	if top:
		_slates.cut = slate(top, 0.8)
	var sum := root.find_child("slate", true, false) as Node3D
	if sum:
		_slates[""] = slate(sum, 1.0)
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


## does this shop sell it: one of its own wares, or what the farmer has brought from far away?
func sells(id: String) -> bool:
	return Worth.ware(id).get("shop", "") == shop or _far.values().has(id)


## a place for one of its wares. What nobody sells here, or has a model yet, is left out
func _opens(place: String, spot: Node3D, spots: Array[Vector2]) -> void:
	var id := food(place)
	if Worth.ware(id).get("shop", "") != shop or not Cards.all.has("ware_" + id) or not Worth.ware(id).has("gift") and not Worth.ware(id).has("station") and not Pantry.lines().has(id):
		return
	var s := Shelf.make(place, id, root, spot.global_transform.orthonormalized() if spot else Transform3D(), _top(place, spot) if spot else Transform3D())
	shelves[place] = s
	add_child(s)
	wares[place] = Transform3D(s.pile[-1].basis, s.middle())
	spots.append(Vector2(wares[place].origin.x, wares[place].origin.z))


func _counter() -> void:
	table.spot = "shop_" + shop
	table.at = Vector2(_tray.global_position.x, _tray.global_position.z)
	table.half = Vector2(half, half)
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
	b.size = Vector3(half * 2.0, 0.03, half * 2.0)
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
	var at := own.global_position if own else (_tray if _tray else _bowl).global_position + Vector3.UP.cross(z) * (half + 0.16) + Vector3.DOWN * 0.04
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
	_have = slate(tag, 0.52)
	_pouch.visible = false
	add_child(_pouch)
	_pouch.global_transform = _lies


func leave() -> void:
	kitchen.tables.erase(table)
	for it: Item in kitchen.items.duplicate():
		if ware_of(it.kind) and it.holders.is_empty():
			kitchen.remove_item(it.id)


# ------------------------------------------------------------ what costs what

func sum() -> int:
	return worth(on_tray)


## coins that are still missing
func left() -> int:
	return maxi(0, sum() - inside)


func over_tray(p: Vector3, more := 0.0) -> bool:
	if _tray == null:
		return false
	var q := _tray.global_transform.affine_inverse() * p
	return absf(q.x) < half + 0.03 + more and absf(q.z) < half + 0.03 + more and q.y > -0.06 and q.y < 0.5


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


## what belongs to this place by its name: "oil_2" is oil, "bowls_2" is a ware of its own. In a free box lies now this and now that: shelves[place].id
static func food(place: String) -> String:
	return place if Worth.ware(place) or not "_" in place else place.rsplit("_", true, 1)[0]


## every ware of this shop once, however many places it has
func foods() -> Array:
	var out := []
	for place: String in shelves:
		if shelves[place].id not in out:
			out.append(shelves[place].id)
	return out


## The place this line of sight means: what lies there, the heap it lies on, its small slate, or the station on its ropes. "" if none
func aimed(from: Vector3, way: Vector3, far: float) -> String:
	var best := ""
	var least := 1.0
	for id: String in wares:
		for w: Array in _aims(id) + _pieces(id, from, way):     # [where, how far around that]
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


## Every single thing that lies there counts for itself: flasks, pots and bowls stand close together on one board
func _pieces(id: String, from: Vector3, way: Vector3) -> Array:
	var s: Shelf = shelves[id]
	if s.pile.size() < 2:
		return []
	var mid: Vector3 = wares[id].origin
	if (from + way * (mid - from).dot(way)).distance_to(mid) > s.wide() + 0.14:
		return []
	var out := []
	for i in s.seen():
		out.append([s.pile[i].origin + Vector3.UP * 0.03, 0.14])
	return out


## what this cook has in the hands and in the basket, of this shop and not paid -> how many
func carries(c: Cook) -> Dictionary:
	var ids := {}
	for h in c.hands:
		if h.held and not (h.number == 1 and h.held == c.hands[0].held):
			_count(h.held.kind, ids)
	var t := market.gather().trug_of(c.peer) if market.gather() else null
	if t:
		for e: Dictionary in t.things:
			_count(e.kind, ids)
	return ids


## what all of these cost
static func worth(ids: Dictionary) -> int:
	return ids.keys().reduce(func(n: int, id: String) -> int: return n + Worth.cost(id, ids[id]), 0)


static func together(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for id: String in b:
		out[id] = out.get(id, 0) + b[id]
	return out


func bowl_at() -> Vector3:
	return _bowl.global_position


## what of this shop such a thing is, "" if nothing
func ware_of(kind: String) -> String:
	return kind.trim_prefix("ware_") if kind.begins_with("ware_") and sells(kind.trim_prefix("ware_")) else ""


## how many lie on every place
func counts() -> Dictionary:
	var out := {}
	for place: String in shelves:
		if not Worth.ware(shelves[place].id).has("cut") and not Worth.ware(shelves[place].id).has("gift"):
			out[place] = (shelves[place] as Shelf).left
	return out


## somebody has taken something, or laid it back
func changed() -> void:
	_draw_slates()


# ------------------------------------------------------------ the host looks after it

func _physics_process(_dt: float) -> void:
	var near := kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(centre) < wide + NEAR)
	_stirs = STIRS if near else _stirs - _dt
	if _stirs > 0.0:                                         # what lies on the tray is looked at only while somebody could see or touch it
		_turn_plank()
	_todays()
	var beat := Engine.get_physics_frames() + get_index() * 7
	if beat % 10 == 0:
		var now := {}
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
		_tags()
		_weigh()
		_sweep(dt)
		_nobody_steals()
		_dropped(dt)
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
	if shelves.has(_cut):
		shelves[_cut].queue_free()
	shelves.erase(_cut)
	wares.erase(_cut)
	_aim.erase(_cut)
	_cut = c
	if c:
		var at := _best * lying(c)
		var s := Shelf.make(c, c, root, at, at)
		s.left = 1 if market.cut() == c else 0
		shelves[c] = s
		add_child(s)
		wares[c] = at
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


## Of a station there is one, and its tag is gone for good when it stands at the cart. A new cart finds it here again
func _tags() -> void:
	var fills := {}
	for place: String in shelves:
		var s: Shelf = shelves[place]
		if not Worth.ware(s.id).has("gift"):
			continue
		var n := 0 if market.has(s.id) or _about(s.kind) else 1
		if s.left != n:
			fills[place] = n - s.left
	if fills:
		market.all(market.fills, [shop, fills])


## Is one of these somewhere in the shop, in a hand, in a basket, on the tray?
func _about(kind: String) -> bool:
	return kitchen.items.any(func(it: Item) -> bool: return it.kind == kind or it is Trug and it.things.any(func(e: Dictionary) -> bool: return e.kind == kind))


func _weigh() -> void:
	var ids := {}
	for it in kitchen.items:
		if not it.holders.is_empty() or it.inside or not over_tray(it.global_position):
			continue
		if it is Trug:
			if it.worn == 0:
				for e: Dictionary in it.things:
					_count(e.kind, ids)
		else:
			_count(it.kind, ids)
	if ids != on_tray:
		market.all(market.lies, [shop, ids])
	if inside > sum():                                       # somebody took it back, and has its coins again
		market.all(market.paid, [shop, sum() - inside, sum(), market.evening().coins + inside - sum()])
	elif sum() > 0 and inside == sum():
		_sell()


## is this something from a shop that is paid, and not in its crate yet?
func _is_paid(it: Item) -> bool:
	return it.kind.begins_with("bag_") or it is Food and it.cuts == 0 and it.root == it.id and sells(it.kind)


## What is paid and still lies on the tray is brought to the cart after a while: the tray has to be free for the next
func _sweep(dt: float) -> void:
	var here := {}
	for it: Item in kitchen.items.duplicate():
		if it is Trug or not it.holders.is_empty() or it.inside or not over_tray(it.global_position) or not _is_paid(it):
			continue
		here[it.id] = _swept.get(it.id, 0.0) + dt
		if here[it.id] > LEFT:
			here.erase(it.id)
			market.carried_home(it)
	_swept = here


## One stands ready by the door, and what somebody has left lying about empty comes back
func _lend(dt: float) -> void:
	if _basket.origin == Vector3.INF or market.gather() == null:
		return
	var lent := market.lent()
	var enough := LEND
	if by_cart:                                              # it has one
		enough = mini(lent.size(), LEND) + 1 if kitchen.thing(_visit().get("lent", -1)) == null else 0
	for t: Trug in lent:
		var p := Vector2(t.global_position.x, t.global_position.z)
		var idle := t.worn == 0 and not t.hooked and t.holders.is_empty() and t.things.is_empty() and p.distance_to(centre) < wide + LOST and t.global_position.distance_to(_basket.origin) > 0.4
		if not idle or kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(p) < 3.0):
			_idle.erase(t.id)
			continue
		_idle[t.id] = _idle.get(t.id, 0.0) + dt
		if _idle[t.id] > FORGOT:
			_idle.erase(t.id)
			market.takes_back(t)
	if lent.any(func(t: Trug) -> bool: return t.worn == 0 and t.global_position.distance_to(_basket.origin) < 0.4):
		_no_basket = 0.0
	elif lent.size() < enough:
		_no_basket += dt
		if _no_basket > SOON or by_cart:
			_no_basket = 0.0
			var id := market.number()
			if by_cart:
				_visit().lent = id
			market.all(market.lends, [id, _basket])


## what is known of the trader's visit today, see trader/rounds.gd
func _visit() -> Dictionary:
	var r := kitchen.get_node_or_null("Trader") as Rounds
	return r.today.camp if r else {}


func _count(kind: String, ids: Dictionary) -> void:
	var id := ware_of(kind)
	if id:
		ids[id] = ids.get(id, 0) + 1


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
		elif Worth.tagged(id):
			Stock.at(kitchen).gets(id, ids[id] * float(Worth.ware(id).lot))
	market.all(market.sold, [shop, ids, ids.keys().filter(func(id: String) -> bool: return not market.has(id))])
	for it: Item in kitchen.items.duplicate():               # the keeper takes the tags, and hands the rest over: now it is yours
		if it.holders.is_empty() and not it.inside and ware_of(it.kind) in ids and over_tray(it.global_position):
			var kind := Market.paid_kind(ware_of(it.kind))
			if kind:
				market.all(market.hands_over, [kind, kitchen.new_id(), it.global_transform])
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
		_goes_back(it)


## whatever of it isn't paid lies on its shelf again
func _goes_back(it: Item) -> void:
	var ids := {}
	if it is Trug:
		for e: Dictionary in it.things:
			_count(e.kind, ids)
	else:
		_count(it.kind, ids)
	if ids.is_empty():
		return
	var n := {}
	for id: String in ids:
		for i: int in ids[id]:
			var best := ""
			for place: String in shelves:                    # where most of it is missing
				var s: Shelf = shelves[place]
				if s.id == id and (best == "" or s.most - s.left - n.get(place, 0) > shelves[best].most - shelves[best].left - n.get(best, 0)):
					best = place
			if best:
				n[best] = n.get(best, 0) + 1
	market.all(market.back, [shop, it.id if it is Trug else -1, ids.keys().map(func(id: String) -> String: return "ware_" + id), n])
	if not it is Trug:
		kitchen.vanish(it)


## and what somebody has dropped on the floor, after a while
func _dropped(dt: float) -> void:
	var here := {}
	for it: Item in kitchen.items.duplicate():
		if ware_of(it.kind) == "" or not it.holders.is_empty() or it.inside or over_tray(it.global_position):
			continue
		here[it.id] = _lost.get(it.id, 0.0) + dt
		if here[it.id] > DROPPED:
			_goes_back(it)
	_lost = here


var _lost := {}


## Nobody is here any more: what lies about goes back, and what is paid and forgotten is brought to the cart
func _clear_away() -> void:
	for it: Item in kitchen.items.duplicate():
		var near: bool = it.holders.is_empty() and it.inside == null and Vector2(it.global_position.x, it.global_position.z).distance_to(centre) < wide + LOST
		if not near:
			continue
		if it is Trug:
			if it.worn == 0:
				_goes_back(it)
				if it in market.lent():
					market.takes_back(it)
		elif ware_of(it.kind):
			_goes_back(it)
		elif _is_paid(it) and (not by_cart or over_tray(it.global_position)):
			market.carried_home(it)


## The trader has to go now, and somebody still has something in the basket, or stopped in the middle of paying: as if they had never begun. The host does it
func gives_up() -> void:
	if inside > 0:
		market.all(market.paid, [shop, -inside, 0, market.evening().coins + inside])
	for it: Item in kitchen.items.duplicate():
		if is_instance_valid(it) and not it.is_queued_for_deletion():
			if _is_paid(it) and it.holders.is_empty() and not it is Trug and over_tray(it.global_position):
				market.carried_home(it)
			else:
				_goes_back(it)


## is it on its peg? Then it goes along
func basket_back() -> bool:
	for t: Trug in market.lent():
		if t.worn == 0 and t.things.is_empty() and t.global_position.distance_to(_basket.origin) < 0.4:
			market.takes_back(t)
			return true
	return false


# ------------------------------------------------------------ on every device

func on_lies(ids: Dictionary) -> void:
	var more := ids.values().reduce(func(a: int, b: int) -> int: return a + b, 0) > on_tray.values().reduce(func(a: int, b: int) -> int: return a + b, 0) as int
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


func on_sold(ids: Dictionary) -> void:
	on_tray = {}
	inside = 0
	sales += 1
	_knock = 0.55
	for it in kitchen.items:                                 # out of the basket too
		if it is Trug and it.worn == 0 and over_tray(it.global_position):
			for e: Dictionary in it.things.duplicate():      # everything stays where it lies, and is yours
				if ware_of(e.kind) in ids:
					e.kind = Market.paid_kind(ware_of(e.kind))
					if e.kind == "":
						it.things.erase(e)
			it._dirty = true
	_draw_slates()
	Sfx.play("coins", bowl_at(), 0.6)
	tell("paid")
	for id: String in ids:
		if Worth.ware(id).has("gift"):
			if root.find_child("rope_" + id, true, false):    # bowls don't hang: they are just gone
				tell("lets_down", [id])
				_coming[id] = [-3.5 * _coming.size(), 0.0]    # several of them come down one after the other


func on_back(at: Vector3, n: Dictionary) -> void:
	for place: String in n:
		if shelves.has(place):
			shelves[place].by(n[place])
	_draw_slates()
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


var _hung := 0.0


## The stations hang from the beams until they are bought. The keeper lets one down hand over hand, and from then on it stands on the carved camp instead
func _hang(dt: float) -> void:
	_hung += dt
	if _coming.is_empty() and _hung < 0.25:                  # nobody waits for one
		return
	dt = _hung
	_hung = 0.0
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
	_cord.visible = false                                    # until somebody is in the shop: only then it is told where it hangs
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


# ------------------------------------------------------------ what comes from far away, and the farmer

var _empty := {}                                             # "free_1" -> where that box stands
var _far := {}                                               # "free_1" -> what is in it now


## its shelves for food, not today's cut and not the stations
func spots_of_all() -> Dictionary:
	var out := {}
	for place: String in counts():
		if not place in _far.keys():
			out[place] = shelves[place].middle()
	for spot: String in _empty:
		out[spot] = (_empty[spot] as Transform3D).origin
	return out


func at_place(place: String) -> Shelf:
	return shelves.get(place)


func free_spots() -> Array:
	return _empty.keys()


## would one look for this here? The butcher has meat, and nobody else has
func suits(id: String) -> bool:
	return Worth.meat(id) == (shop == "butcher")


## From today on this lies in its empty boxes: {free_1 = "aubergine"}. What was there and isn't named any more is gone
func will_have(what: Dictionary) -> void:
	for spot: String in _empty:
		var id: String = what.get(spot, "")
		if _far.get(spot, "") == id:
			continue
		if shelves.has(spot):
			shelves[spot].queue_free()
			shelves.erase(spot)
			wares.erase(spot)
		_far.erase(spot)
		_aim.erase(spot)
		if id == "" or not Cards.all.has("ware_" + id):
			continue
		var s := Shelf.in_box(spot, id, _empty[spot], CartStand.BOX if by_cart else Shelf.BOX)
		_far[spot] = id
		shelves[spot] = s
		add_child(s)
		wares[spot] = Transform3D(s.pile[-1].basis, s.middle())
	for spot: String in _empty:
		if not _slates.has(spot):
			var at := root.find_child("price_" + spot, true, false) as Node3D
			if at == null:                                   # the room has none there: on the edge of the board before the box
				at = Node3D.new()
				at.name = "price_" + spot
				add_child(at)
				at.global_transform = (_empty[spot] as Transform3D).orthonormalized() * Transform3D(Basis(), BEFORE)
			_slates[spot] = slate(at, CartStand.SLATE if by_cart else 0.7)
	_draw_slates()


## What lies there changes by so many. `stop`: the farmer puts it there from that place (see trader/farmer_way.gd), and who sees that sees it land
func on_filled(n: Dictionary, stop := -1) -> void:
	var r := kitchen.get_node_or_null("Trader") as Rounds
	var by_hand := stop >= 0 and r != null and r.farmer != null and r.farmer.brings(shop, stop)
	var list := []
	for place: String in n:
		if not shelves.has(place):
			continue
		var s: Shelf = shelves[place]
		if by_hand and int(n[place]) > 0:
			list.append([s, s.spots(int(n[place]))])
			s.coming += int(n[place])
		s.by(int(n[place]))
	if list:
		r.farmer.puts_in(list)
	_draw_slates()


## and this is how much lies there, for whoever comes in the middle of it
func sets(n: Dictionary) -> void:
	for place: String in n:
		if shelves.has(place):
			shelves[place].by(int(n[place]) - shelves[place].left)
	_draw_slates()


## where the basket to borrow stands: by the door, where nobody has to walk round it
func _find_basket() -> void:
	var own := root.find_child("basket", true, false) as Node3D
	if own:
		_basket = own.global_transform.orthonormalized() if by_cart else Transform3D(Basis(Vector3.UP, own.global_basis.get_euler().y), own.global_position)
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

## [picture, texture, what stands on it]. A place has only one: what hangs there already stays. `say`: a number, see chalk()
static func slate(at: Node3D, big: float, say: Variant = null) -> Array:
	if at.has_meta("slate"):
		return at.get_meta("slate")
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
	if say != null:
		chalk(img, say)
		tex.update(img)
	var out := [img, tex, say]
	at.set_meta("slate", out)
	return out


func _draw_slates() -> void:
	var all := together(on_tray, _out)
	for id: String in _slates:
		var s: Array = _slates[id]
		var ware: String = _cut if id == "cut" else _far.get(id, "") if _empty.has(id) else food(id)
		var say := str(Worth.ware(ware).get("price", 0)) if id and ware else ""
		if id == "":                                         # on the counter: all that somebody has off the shelves
			var due := worth(all) - inside
			say = str(due) if due > 0 else ""
		elif market.gratis(ware) or Worth.ware(ware).has("gift") and market.has(ware):
			say = "have"
		elif all.get(ware, 0) > 0:                           # what it costs as much as somebody has of it
			say = str(Worth.cost(ware, all[ware])) + "b"
		elif id == "cut" and market.cut() == "":
			say = ""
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
	var n := {}
	for place: String in shelves:
		n[place] = (shelves[place] as Shelf).left
	return [n, on_tray, inside]


func unpack(w: Array) -> void:
	on_tray = w[1]
	inside = w[2]
	for s: Shelf in shelves.values():
		if not w[0].has(s.place):
			s.by((s.most if not Worth.ware(s.id).has("cut") or market.cut() == s.id else 0) - s.left)
	sets(w[0])
