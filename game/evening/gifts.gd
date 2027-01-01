class_name Gifts
extends Node3D
## What travelers bring down the road, tied up with rope. One carries it on its back, sets it down beside the way in and goes on to eat.
## You tip coins out of the jar into the bowl on it, as many as you like and whenever you like. When it is paid you cut the rope, carry it to
## where the little flag stands, and there it is. The price never changes, nobody takes it away again, and two are always waiting.
## Which ones there are and what they cost stands in worth.gd. The host decides, every device plays it by itself.

signal came(id: String)                                      # it is set up; everywhere

const MODEL := "res://evening/art/gifts.glb"
const PAINT := "res://evening/art/gifts.png"
const FIRST := 39640                                         # numbers of bundles one carries; and of what comes out of a crate, see THINGS
const THINGS := 39601
const BY_ROAD := 2                                           # so many wait there that somebody brought
const BOUGHT := [Vector2(4.15, 7.95), Vector2(4.85, 7.75), Vector2(5.55, 7.95), Vector2(6.25, 7.75), Vector2(6.95, 7.95), Vector2(4.75, 8.65), Vector2(5.55, 8.75)]      # and here, beside them, what came from the shops
const APART := 0.62                                          # each so far from the middle of their place
const LATE := 1.5                                            # seconds; if by then nobody has it on its back, it stands there by itself
const BY_TRUNK := Vector3(0.95, 0.0, 0.75)                   # the saws are unpacked beside the trunk they wait on
const THERE := 0.55                                          # so near to its place it is set up
const REACH := 0.17                                          # the jar's mouth over the bowl
const POUR := [16.0, 90.0]                                   # coins a second: first, and after a while

var kitchen: Kitchen
var evening: Evening
var everything := true                                       # a cart to try things out: every way of cooking is there from the start
var owned: Array[String] = []
var slots := [{}, {}, {}, {}, {}, {}, {}, {}, {}]            # {id, paid, how: comes, waits, loose; by: whose note it is}. The first two for travelers, the rest for what was bought in the village
var back := 0                                                # coins that lay on something nobody brings any more: they belong in the jar
var kits := Kits.new()
var _shown := [{}, {}, {}, {}, {}, {}, {}, {}, {}]                                       # what one sees of it: {node, rope, post, img, tex, bowl, body, block}
var _flag: Node3D
var _wave := 0.0
var _hold := 0.0                                             # how long the jar has been tipped
var _some := 0.0                                             # coins on their way that nobody has been told of yet
var _say_in := 0.0
var _ask_in := 0.0                                           # not in every frame
var _asked := 0                                              # coins the host hasn't answered yet

static var _shapes := {}


static func shapes() -> Dictionary:
	if _shapes.is_empty():
		_shapes = (load("res://evening/art/gifts.json") as JSON).data
		_shapes["Kitchen"] = KitchenComes.FOR_SALE           # a whole cart, see journey/kitchen_comes.gd
		_shapes["Roof"] = JourneyRoof.KIT                    # hoops and cloth, see journey/roof.gd
	return _shapes


# ------------------------------------------------------------ what there is

## can it come at all in this version of the game?
static func there(g: Dictionary) -> bool:
	if g.is_empty() or g.has("gone") or g.get("journey", false) and not Journey.on:
		return false
	for p: String in g.get("parts", []):
		if not Plugs.all().any(func(q: RefCounted) -> bool: return str(q.get("title")) == p and q.get("node") and ResourceLoader.exists(q.node)):
			return false
	if g.has("foods") and not g.has("parts"):
		return g.foods.any(func(k: String) -> bool: return Pantry.lines().has(k))
	return true


## a new way of cooking or a new food, and not only one more bowl
static func big(g: Dictionary) -> bool:
	return g.has("parts") or g.has("foods")


## the next thing somebody brings, "" if everything is there. What a shop sells the cooks get themselves
func next_one() -> String:
	if Journey.on:
		return (kitchen.get_node("Journey") as Journey).next_gift(self)
	for g: Dictionary in Worth.gifts():
		if g.has("shop") or _known(g) or g.id in owned or slots.any(func(s: Dictionary) -> bool: return s.get("id", "") == g.id) or everything and big(g):
			continue
		var after: Variant = g.get("after", [])
		if there(g) and (everything or (after if after is Array else [after]).all(func(a: String) -> bool: return a in owned or not there(Worth.gift(a)))):
			return g.id
	return ""


## a sack with nothing in it that isn't here already, or on its way: another one brought it, or a shop had it
func _known(g: Dictionary) -> bool:
	if not g.get("parts", []).is_empty() or not g.has("foods"):
		return false
	var here := []
	for id: String in owned + slots.map(func(s: Dictionary) -> String: return s.get("id", "")):
		here.append_array(Worth.gift(id).get("foods", []))
	return g.foods.all(func(k: String) -> bool: return k in here)


## an empty place by the road, -1 if both are taken
func room() -> int:
	for i in BY_ROAD:
		if slots[i].is_empty():
			return i
	return -1


static func spot(i: int) -> Transform3D:
	if i >= BY_ROAD:
		var p: Vector2 = BOUGHT[i - BY_ROAD]
		return Transform3D(Basis(Vector3.UP, 0.21 + 0.25 * sin(i * 2.3)), Vector3(p.x, Clearing.high(p), p.y))
	var t := Places.at("gifts") * Transform3D(Basis(), Vector3(-APART + 2.0 * APART * i, 0, 0))
	if Journey.on:                                           # there the two carts drive out where they stand otherwise, see travel/way.gd
		t.origin.x -= 2.2
	t.origin.y = Clearing.high(Vector2(t.origin.x, t.origin.z))
	return t


## where the one in this place stands: the roof of the journey right beside its cart
func at(i: int) -> Transform3D:
	match slots[i].get("id", ""):
		"roof": return Journey.roof_stands()
		"kitchen": return KitchenComes.for_sale()
	return spot(i)


## where it is set up, on the ground or on a table
func place(id: String) -> Transform3D:
	var at: String = Worth.gift(id).get("at", "")
	var on := func(x: float, y: float, z: float, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn), Vector3(x, y, z))
	var ground := func(p: Vector2, turn := 0.0) -> Transform3D: return on.call(p.x, Clearing.high(p), p.y, turn)
	var table := func(s: String) -> Transform3D:
		var t := Places.line(s)
		return on.call(t[0].x, Table.HIGH, t[0].y, t[1]) if kitchen.tables.any(func(q: Table) -> bool: return q.spot == s) else ground.call(t[0], t[1])
	var counter := func(what: String) -> Transform3D:        # the table under it may come with this very gift, see Kits.ON
		var c := Places.on_counter(what)
		var t := Places.table_of(what)
		return c if t == "" or kitchen.tables.any(func(q: Table) -> bool: return q.spot == t) else ground.call(Vector2(c.origin.x, c.origin.z))
	match at:
		"tea":
			return on.call(Places.spot("tea").x + 0.12, Kitchen.TOP, 0.0, PI / 2)
		"manqal":
			return Places.at("manqal")
		"pan":
			return counter.call("pan")
		"bowls":
			return Places.on_counter("bowl_2")
		"lanterns", "cloth":
			return on.call(0.0, Kitchen.TOP, Places.front("bowls"))
		"mortar":
			return table.call("back_left")
		"rice":
			return table.call("back_right")
		"flour":
			return table.call("end_left")
		"pantry":
			return table.call(Pantry.SPOT)
		"saj":
			return Places.at("tannour")
		"oven":
			return Places.at("oven")
		"masgouf":
			return ground.call(Places.by_fire("fish_2"))
		"roast":
			return ground.call(Places.by_fire("roast"))
		"rest":
			return ToolRest.stand
		"jug":                                               # on a journey it stands elsewhere on the open cart
			return (kitchen.get_node("Journey") as Journey).place_of(3, Places.on_counter("jug"))
		"tray_stand", "cutting", "stoves":
			return table.call(at)
		"baskets":
			var h := (kitchen.get_node("Gather") as Gather).hung(1).origin
			return ground.call(Vector2(h.x, h.z))
		"saddle":                                            # beside our horse's place, on the side of the cart
			var h := Places.at("horse") * Vector3(1.35, 0, 0.1)
			return ground.call(Vector2(h.x, h.z))
		"barrow":
			return ground.call(Vector2(Woods.PARKED[0], Woods.PARKED[1]))
		"trunk":
			var t := (kitchen.get_node("Woods") as Woods).trunks[0].global_transform * BY_TRUNK
			return ground.call(Vector2(t.x, t.z))
		"pond":
			return ground.call(Fishing.beside(0.95, 2.20))
		"logs":
			var b: Dictionary = Clearing.camp().bars[1]
			return ground.call(Vector2(b.a[0] + b.b[0], b.a[2] + b.b[2]) * 0.5 + Vector2(0.62, -0.42), 0.98)
	var g := Worth.gift(id)                                  # another folder's: it says so itself
	if g.has("station"):                                     # a station of core/places.gd: players may have put something else at its first place
		var s := Places.at(g.station)
		return on.call(s.origin.x, g.stands.y if g.get("stands") is Vector3 else s.origin.y, s.origin.z)
	if g.has("counter"):                                     # a place of COUNTER there
		return counter.call(g.counter)
	if g.get("stands") is Vector3:
		return on.call(g.stands.x, g.stands.y, g.stands.z)
	return on.call(-1.9, Clearing.high(Vector2(-1.9, -1.35)), -1.35)


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


# ------------------------------------------------------------ somebody brings it

## the host: the next traveler has it on its back
func bring(i: int, id: String) -> void:
	_all(_comes, [i, id])


@rpc("authority", "reliable")
func _comes(i: int, id: String) -> void:
	_take_away(i)
	slots[i] = {id = id, paid = 0, how = "comes", by = "", late = 0.0}
	_show(i)


func slot_of(id: String) -> int:
	for i in slots.size():
		if slots[i].get("id", "") == id:
			return i
	return -1


## It was bought in the village: it stands at the cart, tied up and paid. On the host
func deliver(id: String) -> bool:
	for i in range(BY_ROAD, slots.size()):
		if slots[i].is_empty() and id not in owned and slot_of(id) < 0:
			_all(_delivered, [i, id])
			return true
	return false


@rpc("authority", "reliable")
func _delivered(i: int, id: String) -> void:
	_comes(i, id)
	slots[i].paid = int(Worth.gift(id).get("price", 0))
	lay(id)


## for whoever brings it: the thing itself, its zero on the ground under its middle
func bundle(id: String) -> Node3D:
	var i := slot_of(id)
	if i < 0:
		push_warning("nobody has said that somebody brings %s" % id)
		return Node3D.new()
	return _shown[i].node


func stands(id: String) -> Transform3D:
	return at(maxi(0, slot_of(id)))


## it has set it down: the bowl for the coins comes out from under the rope, and the sign
func lay(id: String) -> void:
	var i := slot_of(id)
	if i < 0 or slots[i].how != "comes":
		return
	var at := at(i)
	slots[i].how = "waits"
	if id == "kitchen":
		_cart().stands_for_sale()
	_shown[i].node.visible = true
	_shown[i].node.global_transform = at
	_stands_there(i)
	Sfx.play("thud", at.origin, 0.8)
	Sfx.play("soft", at.origin, 0.9)
	for k: String in ["bowl", "post"]:
		var n: Node3D = _shown[i].get(k)
		if n == null:
			continue
		n.scale = Vector3.ONE * 0.01
		var t := n.create_tween()
		t.tween_interval(0.35 if k == "bowl" else 0.55)
		t.tween_property(n, "scale", Vector3.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		if k == "bowl":
			t.tween_callback(func() -> void: Sfx.play("clay", at.origin, 0.5))


func _process(dt: float) -> void:
	_wave += dt
	_ask_in -= dt
	for i in slots.size():
		if slots[i].is_empty():
			continue
		if slots[i].id == "kitchen":
			_on_its_shelf(i)
		match slots[i].how:
			"comes":
				_on_its_back(i, dt)
			"loose":
				_carried(i)
	_tip(dt)
	_fly_flag()


## whoever has it on its back moves it, see Traveler.carry. Nobody may ever wait for something that doesn't come
func _on_its_back(i: int, dt: float) -> void:
	var s: Dictionary = slots[i]
	var g := evening.guests()
	for t: Traveler in g.who.values() if g else []:
		if t.gift == s.id:
			s.by = t.kind
			s.late = 0.0
			return
	s.late += dt
	if s.late > LATE:
		lay(s.id)


## bowl and sign ride on a small shelf at the side of the kitchen cart, from the moment one sees it come
func _on_its_shelf(i: int) -> void:
	var c := _cart()
	_shown[i].node.visible = c != null and c.cart != null
	if _shown[i].node.visible:
		_shown[i].node.global_transform = KitchenComes.shelf_at(c.cart.global_transform)


# ------------------------------------------------------------ what one sees

func look_of(i: int) -> String:
	var look: String = Worth.gift(slots[i].id).get("look", "Crate")
	return look if shapes().has(look) else "Crate"


func _show(i: int) -> void:
	var look := look_of(i)
	var n := Node3D.new()
	add_child(n)
	n.global_transform = at(i)
	n.visible = slots[i].how != "comes"
	if look == "Kitchen":                                    # the cart is there already, only bowl and sign are ours, and the shelf they stand on
		_shown[i] = {node = n, skin = KitchenComes.shelf(), rope = Node3D.new()}
		n.add_child(_shown[i].skin)
		n.add_child(_shown[i].rope)
		if slots[i].how == "waits" and _cart():                # (a saved evening: it hears of it from the journey as well)
			_cart().stands_for_sale()
		_bowl_and_sign(i)
		_on_its_shelf(i)
		return
	if look == "Roof":
		n.set_meta("straight", true)                         # so wide that it is set down as it hangs on the back, see Traveler._deliver()
	var m := JourneyRoof.kit() if look == "Roof" else Paint.part(MODEL, look)
	if look != "Roof":
		m.material_override = Paint.mat(PAINT)
	n.add_child(m)
	var rope := JourneyRoof.kit_rope() if look == "Roof" else Paint.part(MODEL, look + "_Rope")
	if look != "Roof":
		rope.material_override = Paint.mat("res://assets/scans/rope.png", 0.0, Color(1.5, 1.3, 1.0))
	n.add_child(rope)
	_shown[i] = {node = n, skin = m, rope = rope}


func _bowl_and_sign(i: int) -> void:
	var look := look_of(i)
	var n: Node3D = _shown[i].node
	var b: Array = shapes()[look].bowl
	var bowl := Paint.part(Cards.KIT, "Soup_Bowl")
	bowl.material_override = Paint.mat(Cards.KIT_PAINT)
	bowl.position = Vector3(b[0], b[1], b[2])
	if i < BY_ROAD:
		n.add_child(bowl)
	else:                                                    # paid in the shop: here nobody puts coins in
		bowl.free()
		bowl = null
	var post := Paint.part(MODEL, "Post")
	post.material_override = Paint.mat(PAINT)
	post.position = _sign_at(look)
	n.add_child(post)
	var board := Paint.part(MODEL, "Sign")
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://look/world.gdshader")
	var img := Image.create(Purse.TAG.x, Purse.TAG.y, false, Image.FORMAT_RGB8)
	Purse.brand(img, _left_text(i))
	var tex := ImageTexture.create_from_image(img)
	mat.set_shader_parameter("paint", tex)
	board.material_override = mat
	post.add_child(board)
	for m: GeometryInstance3D in [bowl, post, board].filter(func(x: Variant) -> bool: return x != null):        # from the cart one sees a bundle, and not what it costs
		m.visibility_range_end = 11.0 if look != "Kitchen" else 40.0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shown[i].merge({post = post, img = img, tex = tex}, true)
	if bowl:
		_shown[i].bowl = bowl


## the sign stands beside the bowl, on the bundle or in the ground
static func _sign_at(look: String) -> Vector3:
	var s: Dictionary = shapes()[look]
	if s.has("sign"):
		return Vector3(s.sign[0], s.sign[1], s.sign[2])
	if s.bowl[1] < 0.02:
		return Vector3(s.bowl[0] + 0.02, 0.0, s.bowl[2] + 0.13)
	return Vector3(s.bowl[0] + 0.02, s.bowl[1] - 0.01, s.bowl[2] + 0.125)


func _left_text(i: int) -> String:
	var left := left(i)
	return str(left) if left > 0 else "0" if slots[i].id == "kitchen" else ""      # nothing: a knife is burned in, for its rope. A cart has none


## coins that are still missing
func left(i: int) -> int:
	return maxi(0, int(Worth.gift(slots[i].id).get("price", 0)) - int(slots[i].paid)) if slots[i] else 0


## from now on one can bump into it and point at it
func _stands_there(i: int) -> void:
	if not _shown[i].has("post"):
		_bowl_and_sign(i)
	var v: Dictionary = _shown[i]
	var s: Dictionary = shapes()[look_of(i)]
	var b := Parcel.new()
	b.slot = i
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(s.half[0] * 2.0, s.high, s.half[1] * 2.0)
	c.shape = box
	c.position.y = s.high * 0.5
	b.add_child(c)
	if s.bowl[1] < 0.02:
		var c2 := CollisionShape3D.new()
		var can := CylinderShape3D.new()
		can.radius = 0.09
		can.height = 0.09
		c2.shape = can
		c2.position = Vector3(s.bowl[0], 0.045, s.bowl[2])
		b.add_child(c2)
	v.node.add_child(b)
	v.body = b
	v.block = Vector3(v.node.global_position.x, v.node.global_position.z, 0.44)
	kitchen.blocks.append(v.block)


class Parcel:
	extends StaticBody3D
	var slot := 0


func bowl_at(i: int) -> Vector3:
	return _shown[i].bowl.global_position if _shown[i].has("bowl") else at(i).origin


func middle(i: int) -> Vector3:
	var s: Dictionary = shapes()[look_of(i)]
	var it := kitchen.thing(FIRST + i) if slots[i].how == "loose" else null
	return (it.global_position if it else _shown[i].node.global_position) + Vector3.UP * s.high * 0.5


## which one waits under this hit of the pointer, or -1
func at_hit(hit: Dictionary) -> int:
	if hit.is_empty():
		return -1
	if hit.collider is Parcel and slots[hit.collider.slot].get("how", "") == "waits":
		return hit.collider.slot
	return -1


func _tell_bowls() -> void:
	var out := []
	for i in slots.size():
		if _shown[i].has("bowl") and slots[i].get("paid", 0) > 0:
			out.append([bowl_at(i), slots[i].paid])
	evening.purse.bowls = out
	evening.purse._dirty = true


func _take_away(i: int) -> void:
	var v: Dictionary = _shown[i]
	if v.has("block"):
		kitchen.blocks.erase(v.block)
	if v.has("node"):
		v.node.queue_free()
	_shown[i] = {}
	slots[i] = {}
	_tell_bowls()


# ------------------------------------------------------------ paying

## The jar in your hand is tipped over a bowl: coins run out of it, slowly at first. However it got tipped, by a job of the flat hands or by a real hand
func _tip(dt: float) -> void:
	_say_in -= dt
	var jar := evening.purse.jar
	var i := -1
	if is_instance_valid(jar) and jar.mine() and jar.holders and jar.global_basis.y.y < 0.25 and evening.coins - _asked > 0:
		var m := evening.purse.mouth()
		for k in slots.size():
			if slots[k].get("how", "") == "waits" and left(k) - _asked > 0:
				var b := bowl_at(k)
				if Vector2(m.x - b.x, m.z - b.z).length() < REACH and m.y > b.y and m.y < b.y + 0.7:
					i = k
	if i < 0:
		_hold = 0.0
		_some = 0.0
		return
	_hold += dt
	_some += lerpf(POUR[0], POUR[1], smoothstep(0.2, 1.6, _hold)) * dt
	if _some >= 1.0 and _say_in <= 0.0:
		_say_in = 0.09
		var n := mini(int(_some), mini(evening.coins, left(i)) - _asked)
		_some -= int(_some)
		if n <= 0:
			return
		if kitchen.host():
			_in_bowl(i, n)
		elif kitchen.linked():
			_asked += n
			_ask_pay.rpc_id(1, i, n)


@rpc("any_peer", "reliable")
func _ask_pay(i: int, n: int) -> void:
	var who := multiplayer.get_remote_sender_id()
	if kitchen.host() and kitchen.cooks.has(who):
		if i < 0 or i >= slots.size() or n <= 0 or not _in_bowl(i, n):
			_no.rpc_id(who)
		_heard.rpc_id(who, n)


@rpc("authority", "reliable")
func _no() -> void:
	evening.purse.tell(evening.coins)


@rpc("authority", "reliable")
func _heard(n: int) -> void:
	_asked = maxi(0, _asked - n)


func _in_bowl(i: int, n: int) -> bool:
	if slots[i].get("how", "") != "waits":
		return false
	n = mini(n, mini(evening.coins, left(i)))
	if n <= 0:
		return false
	_all(_paid, [i, int(slots[i].paid) + n, evening.coins - n, n])
	return true


@rpc("authority", "reliable")
func _paid(i: int, all: int, jar: int, n: int) -> void:
	if slots[i].is_empty():
		return
	slots[i].paid = all
	evening.coins = jar
	evening.purse.pay(n, bowl_at(i) + Vector3.UP * 0.03, jar)
	_write(i)
	_tell_bowls()
	if left(i) == 0 and slots[i].id == "kitchen":            # it has no rope to cut: from now on it is ours
		var node: Node3D = _shown[i].node
		kitchen.blocks.erase(_shown[i].get("block"))
		_give_away(i, "kitchen")
		_cart().sold(node)                                    # with the coins in it, until the trader has taken it along
		node.tree_exited.connect(func() -> void:
			if is_inside_tree():
				_tell_bowls())


func _cart() -> KitchenComes:
	return (kitchen.get_node("Journey") as Journey).kitchen_cart


func _write(i: int) -> void:
	if _shown[i].has("img"):
		Purse.brand(_shown[i].img, _left_text(i))
		_shown[i].tex.update(_shown[i].img)


# ------------------------------------------------------------ the rope

func paid(i: int) -> bool:
	return slots[i].get("how", "") == "waits" and left(i) == 0


## a cook's hand or knife went through the knot
func cut(i: int) -> void:
	if kitchen.host():
		_untie(i)
	elif kitchen.linked():
		_ask_cut.rpc_id(1, i)


@rpc("any_peer", "reliable")
func _ask_cut(i: int) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()) and i >= 0 and i < slots.size():
		_untie(i)


func _untie(i: int) -> void:
	if paid(i):
		_all(_loosen, [i])


@rpc("authority", "reliable")
func _loosen(i: int) -> void:
	if slots[i].is_empty() or not _shown[i].has("node"):
		return
	lay(slots[i].id)                                         # here it is still on its way, and somebody else has already paid it and cut the rope
	slots[i].how = "loose"
	var v: Dictionary = _shown[i]
	var at: Transform3D = v.node.global_transform
	kitchen.blocks.erase(v.get("block"))
	if v.has("body"):
		v.body.queue_free()
	v.skin.queue_free()
	var roof: bool = slots[i].id == "roof"                   # that falls apart, and every piece is put on the cart by hand, see journey/roof_part.gd
	if roof:
		_give_away(i, "roof")
		(kitchen.get_node("Journey") as Journey).comes_loose(at)
	else:
		_bundle(i, at).shelve(true)
	Sfx.play("rope", at.origin + Vector3.UP * 0.3, 0.8)
	var r: Node3D = v.rope                                   # it falls round the bundle and lies there for a while
	var t := r.create_tween()
	t.tween_property(r, "scale", Vector3(1.22, 0.05, 1.22), 0.30).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_interval(2.5)
	t.tween_property(r, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
	var b: Node3D = v.get("bowl")                            # the bowl with the coins waits beside it until somebody comes for it
	if b:
		var to := at * Vector3(b.position.x + 0.05, 0, -0.42)
		to.y = Clearing.high(Vector2(to.x, to.z)) + 0.002
		var t2 := b.create_tween()
		t2.tween_method(func(k: float) -> void:
			b.global_position = (at * b.position if k < 0.0 else b.global_position.lerp(to, k))
			_tell_bowls(), 0.0, 1.0, 0.45)
		t2.tween_callback(func() -> void: Sfx.play("clay", to, 0.6))
		if roof:
			t2.tween_interval(3.0)
			t2.tween_property(b, "scale", Vector3.ONE * 0.01, 0.3)
	var p: Node3D = v.post
	var t3 := p.create_tween()
	t3.tween_property(p, "rotation:x", -1.5, 0.35).set_ease(Tween.EASE_IN)
	t3.tween_property(p, "scale", Vector3.ONE * 0.01, 0.3)
	if roof:
		get_tree().create_timer(5.0).timeout.connect(v.node.queue_free)


## it is theirs, and its place by the road is free again. What is still seen of it goes by itself
func _give_away(i: int, id: String) -> void:
	_shown[i] = {}
	slots[i] = {}
	if id not in owned:
		owned.append(id)


## the bundle as a thing one carries
func _bundle(i: int, at: Transform3D) -> Item:
	var kind := "bundle_" + look_of(i).to_lower()
	var it := kitchen.thing(FIRST + i)
	if it and it.kind != kind:
		kitchen.remove_item(it.id)
		it = null
	if it == null:
		it = kitchen.make(kind, FIRST + i, at)
	it.holds_what = Names.gift(slots[i].id)
	return it


# ------------------------------------------------------------ and where it goes

## It stays where one puts it down, also on the ground. Near its flag it is set up
func _carried(i: int) -> void:
	var it := kitchen.thing(FIRST + i)
	if it == null:
		return
	if it.holders:
		return
	if it.mine() and not it.shelved and it.quiet > 0.15 and it.carrier == null and it.inside == null:
		it.shelve(true)
	if it.mine() and (it.shelved or it.quiet > 0.1) and _by_flag(i, it, THERE):      # only whoever put it down knows that it lies still
		if kitchen.host():
			_all(_set_up, [i, place(slots[i].id), _numbers(slots[i].id)])
		elif kitchen.linked() and _ask_in <= 0.0:
			_ask_in = 0.5
			_ask_set_up.rpc_id(1, i)


func _by_flag(i: int, it: Item, far: float) -> bool:
	var p := place(slots[i].id).origin
	return Vector2(p.x - it.global_position.x, p.z - it.global_position.z).length() < far


@rpc("any_peer", "reliable")
func _ask_set_up(i: int) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()) and i >= 0 and i < slots.size() and slots[i].get("how", "") == "loose":
		var it := kitchen.thing(FIRST + i)
		if it and it.holders.is_empty() and _by_flag(i, it, THERE + 0.3):
			_all(_set_up, [i, place(slots[i].id), _numbers(slots[i].id)])


func loose(it: Item) -> int:
	return it.id - FIRST if it and it.id >= FIRST and it.id < FIRST + slots.size() and slots[it.id - FIRST].get("how", "") == "loose" else -1


## numbers for the things in a crate: always the same, so that nobody has to be asked
func _numbers(id: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := THINGS
	for g: Dictionary in Worth.GIFTS:
		for t: Array in g.get("things", []):
			if g.id == id:
				out.append(n)
			n += 1
	return out


@rpc("authority", "reliable")
func _set_up(i: int, at: Transform3D, ids: PackedInt32Array) -> void:
	if slots[i].is_empty():
		return
	var id: String = slots[i].id
	var g := Worth.gift(id)
	if kitchen.thing(FIRST + i):
		kitchen.thing(FIRST + i).collision_layer = 0         # it is there until the end of this frame, and what was in it needs the place
	kitchen.remove_item(FIRST + i)
	_take_away(i)
	if id not in owned:
		owned.append(id)
	_unwrap(at, g.get("look", "Crate"))
	if i < BY_ROAD and g.has("brought"):                     # an older cart: a traveler had it with everything
		_as_brought(g)
		g = g.merged({foods = g.get("foods", []) + g.brought}, true)
	var had := kits.there()
	give(g, ids)
	if kitchen.host():
		kits.finds_room.call_deferred(had)                   # when the friends have heard of it
	came.emit(id)


func _as_brought(g: Dictionary) -> void:
	for k: String in g.get("brought", []):
		if Worth.BOUGHT + k not in owned:
			owned.append(Worth.BOUGHT + k)


## what it is, from now on part of the cart
func give(g: Dictionary, ids: PackedInt32Array) -> void:
	if g.has("gone"):
		return
	kits.table_for(g.get("id", ""))                          # first the table, then what stands on it
	for p: String in g.get("parts", []):
		kitchen.bring_part(p)
	if g.has("foods") and kitchen.host() and kitchen.has_node("Pantry"):
		(kitchen.get_node("Pantry") as Pantry).bring(g.foods, str(g.get("id", "")).begins_with(Worth.BOUGHT))      # what one buys comes home in the basket
	kits.give(g.get("id", ""))
	var things: Array = g.get("things", [])
	for k in mini(things.size(), ids.size()):
		if kitchen.thing(ids[k]) == null:
			var t: Array = things[k]
			var lies := Basis.from_euler(Cards.all[t[0]].get("lay", Vector3.ZERO) * PI / 180.0)
			if t[0] == "knife":                              # on its side
				lies = Basis(Vector3.BACK, PI / 2)
			kitchen.make(t[0], ids[k], Transform3D(Basis(Vector3.UP, deg_to_rad(t[3])) * lies, Vector3(t[1], Kitchen.TOP + (0.016 if t[0] == "knife" else 0.004) + (t[4] if t.size() > 4 else 0.0), t[2])))


## the cloth sinks down round what was in it, and the wind takes it
func _unwrap(at: Transform3D, look: String) -> void:
	var m := Paint.part(MODEL, look)
	m.material_override = Paint.mat(PAINT)
	add_child(m)
	m.global_transform = at
	Sfx.play("puff", at.origin + Vector3.UP * 0.2, 0.7)
	Sfx.play("thud", at.origin, 0.7)
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3(1.25, 0.06, 1.25), 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_method(func(k: float) -> void:
		m.global_position = at.origin + Vector3(1.5 * k * k, 0.03 + 0.55 * k - 0.25 * k * k, 1.3 * k * k)
		m.rotation = Vector3(0.5 * sin(k * 7.0), at.basis.get_euler().y + k * 2.2, 0.4 * sin(k * 5.0))
		m.scale = Vector3(1.25 - 0.4 * k, 0.06 + 0.10 * sin(k * 9.0) * sin(k * 9.0), 1.25 - 0.4 * k) * (1.0 - smoothstep(0.8, 1.0, k) * 0.98), 0.0, 1.0, 1.3)
	t.tween_callback(m.queue_free)


## a rag on a stick marks the place while a bundle is on its way
func _fly_flag() -> void:
	var i := -1
	for k in slots.size():
		var it := kitchen.thing(FIRST + k) if slots[k].get("how", "") == "loose" else null
		if it and (i < 0 or it.holders):
			i = k
	if i < 0:
		if _flag:
			_flag.queue_free()
			_flag = null
		return
	if _flag == null:
		_flag = Paint.part(MODEL, "Pole")
		_flag.material_override = Paint.mat(PAINT)
		var rag := Paint.part(MODEL, "Rag")
		rag.material_override = Paint.mat(PAINT)
		_flag.add_child(rag)
		add_child(_flag)
	var at := place(slots[i].id)
	_flag.global_position = at.origin
	_flag.rotation = Vector3(0.05 * sin(_wave * 2.1), 0.4 + 0.18 * sin(_wave * 1.3), 0.04)
	_flag.get_child(0).rotation = Vector3(0.10 * sin(_wave * 6.0), 0.35 * sin(_wave * 4.3), 0)


# ------------------------------------------------------------ beginning, saving, friends

## on the host, when the real game begins: `c` is what keep() gave last time, or {}; `laid`: the table is as it was, bundles and all
func begin(c: Dictionary, laid: bool, journey := false) -> void:
	if not laid:
		clear()
		everything = c.get("everything", Saved.everything)
		owned.assign(c.get("owned", []))
		if not c.has("shops"):                               # from before there were shops: it keeps all it has
			for id: String in owned.duplicate():
				_as_brought(Worth.gift(id))
		if everything or not c.is_empty() and not c.has("kits"):
			_has_kits()
		if everything:                                       # and a full cart has all they sell, its bowls too
			for g: Dictionary in Worth.gifts():
				if g.has("shop") and not big(g) and g.id not in owned and not c.get("slots", []).any(func(s: Array) -> bool: return s and s[0] == g.id):
					owned.append(g.id)
		var titles := kitchen_titles()
		kitchen.only_parts(titles)
		kits.begin(owned, journey, true)
		if c.is_empty() and not everything and not journey:
			kits.plain_water()
		var pantry := kitchen.get_node_or_null("Pantry") as Pantry
		if pantry and everything:
			pantry.only(Pantry.lines().keys())
		elif pantry:
			var kinds: Array = Pantry.MORNING.duplicate()
			for id in owned:
				kinds.append_array(Worth.gift(id).get("foods", []))
			pantry.only(kinds)
			if not kinds.any(func(k: String) -> bool: return Pantry.lines().get(k, {}).has("rack")) and not kitchen._uses.get(Pantry.SPOT, []).any(func(t: String) -> bool: return t != "Pantry"):
				kitchen.take_table(Pantry.SPOT)
		for id in owned:
			give(Worth.gift(id).merged({parts = [], foods = []}, true) if everything else Worth.gift(id), _numbers(id))
		_put_back(c.get("slots", []))
		_tell_all()


## from before a new cart began with so little, or a full one: all of the first kitchen is there, and the foods it began with
func _has_kits() -> void:
	for id: String in Kits.ids() + [Worth.BOUGHT + "mushroom"]:
		if id not in owned:
			owned.append(id)


## somebody came to help: nobody has to wait for a knife
func _a_knife() -> void:
	if kitchen.host() and evening.on:
		for number: int in kits.knives():
			_all(_lay, [number])


@rpc("authority", "reliable")
func _lay(number: int) -> void:
	if number in Kits.KNIVES:
		kits.lay(number)


func _tell_all() -> void:
	evening.cozy.only(owned)
	for id in owned:
		came.emit(id)


## the pieces of the kitchen this cart has: all, but not what somebody still has to bring
func kitchen_titles() -> Array:
	var out := []
	for p in Plugs.all():
		if p.get("node"):
			out.append(str(p.title))
	if not everything:
		for g: Dictionary in Worth.gifts():
			if g.id not in owned:
				for t: String in g.get("parts", []):
					out.erase(t)
		for id in owned:                                     # two may bring the same piece
			for t: String in Worth.gift(id).get("parts", []):
				if t not in out:
					out.append(t)
	return out


## `coming`: with those that are still on somebody's back; when the cart begins again without its travelers they stand by the road
func keep(coming := false) -> Dictionary:
	return {everything = everything, shops = true, kits = true, owned = Array(owned.duplicate()), slots = slots.map(func(s: Dictionary) -> Array: return [s.id, s.paid, "waits" if s.how == "comes" and not coming else s.how, s.by] if s else [])}


func _put_back(list: Array) -> void:
	back = 0
	for i in mini(list.size(), slots.size()):
		if list[i] and Worth.gift(list[i][0]).has("gone"):
			back += int(list[i][1])
		if list[i].is_empty() or list[i][0] in owned or Worth.gift(list[i][0]).is_empty() or not there(Worth.gift(list[i][0])):
			continue
		slots[i] = {id = list[i][0], paid = list[i][1], how = list[i][2], by = list[i][3], late = 0.0}
		_show(i)
		if list[i][2] == "comes":
			continue
		if list[i][2] == "loose":
			for k: String in ["skin", "rope"]:
				_shown[i][k].queue_free()
				_shown[i].erase(k)
			_bundle(i, at(i)).shelve(true)
		else:
			_stands_there(i)
	_tell_bowls()


func clear() -> void:
	for i in slots.size():
		if slots[i].get("how", "") == "loose" and kitchen.thing(FIRST + i):
			kitchen.remove_item(FIRST + i)
		_take_away(i)
	owned.clear()
	evening.cozy.only(owned)
	_asked = 0


func pack() -> Dictionary:
	return keep(true).merged({road = Journey.on})


## before all pieces of the kitchen hear where they stand, see Kitchen.become()
func unpack_first(w: Dictionary) -> void:
	kits.shows(Kits.ids() if w.everything else w.owned, w.get("road", false))


## the bundles one carries are things on the table: they are there already
func unpack(w: Dictionary) -> void:
	for i in slots.size():
		_take_away(i)
	_asked = 0
	everything = w.everything
	owned.assign(w.owned)
	if not w.has("kits"):
		_has_kits()
	kits.begin(Kits.ids() if everything else owned, Journey.on, false)
	_put_back(w.slots)
	_tell_all()
