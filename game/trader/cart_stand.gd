class_name CartStand
extends Node3D
## The small cart as a shop: the scale on its planks, a slate at every box, the bell, and a basket to borrow on a peg behind. All of that goes along with the cart,
## so nothing appears when it stops. Once it stands the Stall looks after it (market/stall.gd), which finds here the empty nodes it knows from the shops.
## `far` are its ten boxes, {free_1 = "tomato", ...}: for a shop these are boxes for what comes from far away, and here there are no others.

const KEEPER := Vector3(0.735, 0, 0.62)                      # there it stands while it sells
const SCALE := Vector3(0.02, 0.600, 0.620)                   # its foot on the planks,
const TURNS := 0.106                                         # its beam so high over that
const PLATE := 0.190                                         # the plate so far before the middle of it, and the bowl for the coins behind
const BOWL := 0.205
const WIDE := 0.17                                           # half of the plate, see Stall.TRAY
const BOX := GoodsCart.HALF
const SLATE := 0.5
const BASKET := Transform3D(Basis(), Vector3(-0.10, 0.215, 1.190))      # hanging by its handle from a peg

var about := {marks = {keeper = [[0, 0, 0]]}}
var far := {}
var cart: GoodsCart
var _bell := Node3D.new()
var _trug := MeshInstance3D.new()
var _bed := StaticBody3D.new()


func _init(cart_: GoodsCart, goods: Array) -> void:
	name = "CartStand"
	cart = cart_
	for i in goods.size():
		far["free_%d" % (i + 1)] = goods[i]


func _ready() -> void:
	var foot := _mark("foot", SCALE)
	GoodsCart.part("Foot", foot)
	var plank := Node3D.new()                                # its own x is along the beam, towards the plate
	plank.name = "plank"
	plank.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), Vector3(0, TURNS, 0))
	foot.add_child(plank)
	var beam := Node3D.new()
	beam.basis = plank.basis.inverse()
	plank.add_child(beam)
	GoodsCart.part("Scale", beam)
	GoodsCart.part("Brass", beam, "res://trader/art/brass.png")
	_under(beam, "tray", Vector3(0, 0.016, -PLATE))
	_under(beam, "bowl", Vector3(0, 0.014, BOWL))
	_mark("keeper", KEEPER, PI * 0.5)
	_mark("purse", Vector3(-0.285, 0.600, 0.800))
	_mark("bell", Vector3(0.265, 0.600, 0.880))
	_mark("slate", Vector3(-0.432, 0.520, 0.620), -PI * 0.5, -0.12)
	_mark("basket", BASKET.origin)
	for i in cart.size():
		var t := GoodsCart.place(cart.kind, i)
		_mark("free_%d" % (i + 1), Vector3.ZERO).transform = t
		var front := _mark("price_free_%d" % (i + 1), t * Vector3(-BOX.x - 0.018, -0.004, 0), -PI * 0.5, -0.10)
		var id: String = far.get("free_%d" % (i + 1), "")
		if id:
			Stall.slate(front, SLATE, str(Worth.ware(id).price))
	for w: Array in [["Bell_Stand", Vector3.ZERO], ["Bell", Vector3(0, Stall.BELL, 0)]]:
		var m := Paint.part(Market.MODEL, w[0])
		m.material_override = Paint.mat(Market.PAINT)
		m.position = w[1]
		_bell.add_child(m)
	_bell.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0.265, 0.600, 0.880))
	add_child(_bell)
	var g := Gather.model("trug")
	_trug.mesh = g.mesh
	_trug.material_override = g.mat
	_trug.transform = BASKET
	_trug.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_trug)
	var peg := MeshInstance3D.new()
	var round_ := CylinderMesh.new()
	round_.top_radius = 0.011
	round_.bottom_radius = 0.015
	round_.height = 0.30
	round_.radial_segments = 7
	round_.rings = 1
	peg.mesh = round_
	peg.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.35, 1.10, 0.80))
	peg.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.06), Vector3(BASKET.origin.x, BASKET.origin.y + Trug.HANDLE - 0.022, 1.070))
	peg.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(peg)
	_bed.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(0.82, 0.03, 0.72)
	c.position = Vector3(0, 0.585, 0.625)
	_bed.add_child(c)
	add_child(_bed)
	stands(false)


func _mark(what: String, at: Vector3, turn := 0.0, back := 0.0) -> Node3D:
	return _under(self, what, at, turn, back)


func _under(on: Node3D, what: String, at: Vector3, turn := 0.0, back := 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = what
	n.transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, back), at)
	on.add_child(n)
	return n


## The cart stands, and the Stall has hung up its own bell, and made a basket one can take
func stands(yes: bool, basket := true) -> void:
	_bell.visible = not yes
	_trug.visible = not yes and basket
	_bed.collision_layer = 1 if yes else 0


## what is in the boxes, as one sees it while the cart rolls: as much of it as is for sale there
func shows(yes: bool, left := {}) -> void:
	for i in cart.size():
		var id: String = far.get("free_%d" % (i + 1), "")
		cart.load(i, ["ware_" + id] if yes and id else [])
		if yes and id:
			var all := GoodsCart.lies(["ware_" + id], BOX).size()
			var lot := Worth.pieces(id)
			cart.left(i, float(left.get("free_%d" % (i + 1), maxi(all - all % lot, lot))) / maxi(all, 1))
