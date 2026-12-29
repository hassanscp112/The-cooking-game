class_name FirePiece
extends Item
## One stone, one handful of dry leaves, one stick, one log for the first fire, and the two flints. Real things: they lie round the camp, one takes them
## one by one, a stone with both hands, and lays them where they belong. Hassan, 2026-12-29: "the carrying of stuff must be real, not them flying into
## my hands, i take rocks one by one". Which is which follows from the number, see CampFire.PIECES. How they are laid: input/jobs/journey_lay.gd

const FIRST := 39870
const MODEL := "res://journey/fire.glb"

static var _mat: ShaderMaterial
var wide_ := 1.0                             # how much wider a stone is made for the gap it goes into


## number `i` in CampFire.scatter()
func number() -> int:
	return id - FIRST


func what() -> String:
	return kind.trim_prefix("fire_")


static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://journey/fire.gdshader")
		_mat.set_shader_parameter("paint", load("res://journey/fire.png"))
	return _mat


## how number `i` looks: {mesh, mat}
static func look(i: int) -> Dictionary:
	var k: String = CampFire.scatter()[i].kind
	var n: int = CampFire.scatter()[i].nth
	if k in ["stick", "log"]:
		var t := CampFire.timber(i)
		return {mesh = t.mesh(t.middle()), mat = WoodPiece.paint()}
	return {mesh = Paint.mesh(MODEL, {stone = "Stone_%d", leaf = "Leaves_%d", flint = "Flint_%d"}[k] % n), mat = mat()}


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	var l := look(number())
	skin = MeshInstance3D.new()
	skin.mesh = l.mesh
	skin.material_override = l.mat
	add_child(skin)
	var b := skin.mesh.get_aabb()
	if what() in ["stone", "flint"]:                         # as big as it is, a little rounder than a box
		var h := ConvexPolygonShape3D.new()
		h.points = (skin.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		h.margin = 0.004
		var c := CollisionShape3D.new()
		c.shape = h
		add_child(c)
		card.solid = [{egg = b.get_center(), half = b.size * 0.5}]
		if what() == "flint":
			card.grips = [{ball = b.get_center(), r = b.size.y * 0.5}]
	elif what() in ["stick", "log"]:
		var t := CampFire.timber(number())
		var r := t.slim() * 0.5
		card.solid = [{bar = Vector3(0, -t.half + r, 0), to = Vector3(0, t.half - r, 0), r = r}]
		card.grips = [{bar = Vector3(0, -0.06, 0), to = Vector3(0, 0.06, 0), r = clampf(r, 0.014, 0.034), diag = 0.0, any = true}]
		ShapeMath.add_bodies(card.solid, self)
	else:
		ShapeMath.add_bodies(card.solid, self)
	_wide = maxf(b.size.x, b.size.z) * 0.5


## A hand at each end of a stone. `under`: its weight lies in the hands, 0 while they come from the sides
func _at_end(side: float, under: float) -> Transform3D:
	var b := skin.mesh.get_aabb()
	var mid := b.get_center()
	var out := Vector3(side * cos(under), -sin(under), 0)
	var y := out
	var z := Vector3(side * 0.18, 0.10, 1.0)                 # the fingers point away from the cook and a little inwards
	z = (z - y * z.dot(y)).normalized()
	var on := 0.0
	for p: Vector3 in (skin.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(p.z - mid.z) < 0.05:
			on = maxf(on, (p - mid).dot(out))
	return Transform3D(Basis(y.cross(z), y, z), mid + out * (on + 0.016) + z * 0.020)


func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	return _at_end(side, 0.0) if what() == "stone" else super(side, near, arm, at)


func use_grip(side: float, was: Transform3D, arm: Vector3) -> Transform3D:
	return _at_end(side, 0.62) if what() == "stone" else super(side, was, arm)


func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return _at_end(side, 0.62) if what() == "stone" else super(side, near, arm)


## It stays where it was put or fell. Only out of the water and out of the ground it comes back
func stays() -> float:
	var s := super()
	return s if s < 3.0 else INF


## a wider gap: the stone fills it
func widen(k: float) -> void:
	wide_ = k
	skin.scale = Vector3(k, 1.0, 1.0)
