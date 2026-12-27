class_name Counter
extends Node3D
## The second set of the cart's own table, so that friends can cook different things at the same time (Hassan: "add another pot in the table so we
## can cook multiple stuff"): a board, a pot over coals of its own (liquid/embers.gd), a ladle in each pot. And the wooden tray that keeps salt,
## butter and the tasting spoon together. It is part of the cart, no thing.

const FILE := "res://counter/counter.glb"
const FIRST := 6011                          # board, pot, and the two ladles after them. See "Numbers" in the README
## Where the long handle of a ladle points that lies across its pot: to the cook's right, both the same way, over what is low there. Not towards the
## fire: standing up in the pot the two were the first thing one saw of the guests. And never towards each other, or they cross
const POINTS := {pot = Vector3(-1, 0, 0), pot_2 = Vector3(-0.944, 0, -0.33)}
const BACK := 0.045                          # so far behind the middle of the pot, for whoever reaches into it

static var away := false                     # for tests that need the cart as it was before

var kitchen: Kitchen
var tray: Node3D
var _ladles := []                            # {it, held, t: on its way down 0 to 1, pot, from, to}
var _ladles_of := -1


func _ready() -> void:
	if away:
		return
	var skin := Paint.part(FILE, "Tray")
	skin.material_override = Paint.mat(Cards.KIT_PAINT)
	tray = Node3D.new()
	add_child(tray)
	tray.global_transform = Places.on_counter("tray")
	tray.add_child(skin)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	for b: Array in [[Vector3(0, Places.TRAY_FLOOR * 0.5, 0), Vector3(0.372, Places.TRAY_FLOOR, 0.214)], [Vector3(0, 0.010, -0.101), Vector3(0.372, 0.020, 0.012)], [Vector3(0, 0.010, 0.101), Vector3(0.372, 0.020, 0.012)]]:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = b[1]
		c.position = b[0]
		body.add_child(c)
	tray.add_child(body)
	_lay("board", FIRST, Places.on_counter("board_2", 0.002))
	_lay("pot", FIRST + 1, Places.on_counter("pot_2", Embers.TALL + 0.002))
	for i in 2:
		var spot: String = POINTS.keys()[i]
		var l := _lay("ladle", FIRST + 2 + i, Places.on_counter(spot, Embers.TALL + 0.002) * across(Places.on_counter(spot).basis.inverse() * POINTS[spot]))
		l.skin.material_override = Tripod.iron("res://assets/scans/wood.png")


## it can be moved, see moves/on_cart.gd
func counter_pieces() -> Dictionary:
	return {tray = {at = tray.global_transform, half = Vector2(0.186, 0.107), high = 0.020, body = tray.get_node("Body")}} if tray else {}


func counter_piece_at(_piece: String, to: Transform3D) -> void:
	tray.global_transform = to


func _lay(kind: String, id: int, at: Transform3D) -> Item:
	if kitchen.by_id.has(id):
		return kitchen.by_id[id]
	kitchen._laid.append([kind, id, at])
	return kitchen.make(kind, id, at)


## A ladle that waits on its pot: it lies across it, the bowl on the far rim and the handle on the near one, flat over the soup. In the pot's own
## space. `arm`: where the handle points
static func across(arm: Vector3) -> Transform3D:
	var ladle: Dictionary = Cards.all.ladle
	var wall: Array = Cards.all.pot.solid[0].wall[-1]
	var rim := Vector2(wall[0], wall[1])
	var bar: Vector3 = ladle.solid[1].bar
	var stick: Vector3 = (ladle.solid[1].to - bar).normalized()
	arm = arm.normalized()
	var beside := arm.cross(Vector3.UP)
	beside *= BACK * (1.0 if beside.dot(Vector3.BACK) > 0.0 else -1.0)
	var half := sqrt(rim.x * rim.x - BACK * BACK)
	var level := Basis(Vector3.UP, atan2(arm.x, arm.z))
	var low := beside - arm * (half - 0.008) + Vector3.UP * (rim.y + 0.051)
	var rest := beside + arm * (half + 0.006) + Vector3.UP * (rim.y + 0.012)
	var b := level
	for i in 6:                                              # the handle does not start in the middle of the bowl
		b = Basis(Quaternion(level * stick, (rest - (low + b * bar)).normalized())) * level
	return Transform3D(b, low)


## Whoever lets go of a ladle over a pot finds it lying across again
func _physics_process(dt: float) -> void:
	if _ladles_of != kitchen.items.size():
		_ladles_of = kitchen.items.size()
		_ladles.clear()
		for it in kitchen.items:
			if it.kind == "ladle":
				_ladles.append({it = it, held = false, t = -1.0})
	for l: Dictionary in _ladles:
		var there: Variant = l.it
		if not is_instance_valid(there):                     # one ladle gone and one new in the same moment
			_ladles_of = -1
			continue
		var it: Item = there
		if it.holders:
			l.held = true
			l.t = -1.0
		elif l.held:
			l.held = false
			var v := kitchen.vessel_at(it.global_position, it) if it.mine() and it.inside == null else null
			if v and v.kind == "pot" and v.holders.is_empty() and it.global_position.y < kitchen.rim_of(v) + 0.16:
				l.t = 0.0
				l.pot = v
				l.from = v.global_transform.affine_inverse() * it.global_transform
				l.to = across(_way(v))
		if l.t < 0.0:
			continue
		if not it.mine() or not is_instance_valid(l.pot) or l.pot.holders:
			l.t = -1.0
			it.settle()
			continue
		l.t += dt / 0.28
		var k := smoothstep(0.0, 1.0, l.t)
		var from: Transform3D = l.from
		var to: Transform3D = l.to
		it.freeze = true
		it.global_transform = l.pot.global_transform * Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), from.origin.lerp(to.origin, k) + Vector3.UP * 0.05 * sin(PI * k))
		if l.t >= 1.0:
			l.t = -1.0
			it.settle()
			kitchen.knock(it, l.pot.card.sound, 0.25)


## where the handle points: on the cart's two pots as it was laid out, elsewhere to the right of who let it go
func _way(pot: Item) -> Vector3:
	var turn := pot.global_basis.inverse()
	if pot.id == 1 or pot.id == FIRST + 1:
		var spot := "pot" if pot.id == 1 else "pot_2"
		if pot.global_position.distance_to(Places.on_counter(spot).origin) < 0.15:
			return turn * (POINTS[spot] as Vector3)
	var c := kitchen.my_cook()
	return turn * (c.global_basis.x if c else Vector3.LEFT)
