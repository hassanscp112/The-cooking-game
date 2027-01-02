extends Pantry.Crate
## Cheese that is cut already: a little board beside the burgers' iron with slices of one and the same block on it. The uppermost is a real one, a slice of
## cheese_block like those one cuts oneself, so it melts, burns and tastes the same. On a journey a whole block out of the pantry makes a dozen of them.

const CUTS := preload("res://cutting/cuts.gd")
const THICK := 0.0062
const BOARD := Vector3(0.064, 0.008, 0.060)      # half its size
const PILE := 7                                  # so many one sees under it
const KIND := "cheese_block"


func build() -> void:
	of = KIND
	gets_of = 12
	half = Vector3(BOARD.x, 0.03, BOARD.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	Pantry._board(st, r, Vector3(0, BOARD.y, 0), BOARD, 0)
	var wood := MeshInstance3D.new()
	wood.mesh = st.commit()
	wood.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.05, 0.86, 0.66))
	add_child(wood)
	var l: Lump = CUTS.slab(KIND, THICK)
	var m := l.to_mesh(l.middle)
	for i in PILE:
		var o := MeshInstance3D.new()
		o.mesh = m
		o.material_override = Foods.look(KIND).duplicate()
		o.material_override.set_shader_parameter("middle", l.middle)
		o.transform = _lies(i, r)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(o)
	places.append(transform * _lies(PILE, r))
	ids.append(-1)
	gone.append(0.0)
	var high := _high(PILE)
	var s := BoxShape3D.new()
	s.size = Vector3(BOARD.x * 2.0, BOARD.y * 2.0, BOARD.z * 2.0)
	_body(s, BOARD.y)
	s = BoxShape3D.new()
	s.size = Vector3(0.092, high - BOARD.y * 2.0, 0.092)
	_body(s, (high + BOARD.y * 2.0) * 0.5)


func _body(s: Shape3D, y: float) -> void:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = y
	add_child(c)


static func _high(i: int) -> float:
	return BOARD.y * 2.0 + i * (THICK + 0.0003)


## flat on its side, none of them quite straight
static func _lies(i: int, r: RandomNumberGenerator) -> Transform3D:
	var flat := Basis(Vector3.UP, r.randf_range(-0.10, 0.10)) * Basis(Vector3.RIGHT, -PI * 0.5)
	return Transform3D(flat, Vector3(r.randf_range(-0.004, 0.004), _high(i) + THICK * 0.5, r.randf_range(-0.003, 0.003)))


func makes(id: int, at: Transform3D) -> Item:
	return kitchen.get_node("Cuts").ready_slice(KIND, id, at, THICK)


## flat on the others, and nowhere else: from the wood it would slide down behind them
func takes_back(_it: Item, _p: Vector3) -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, _high(PILE + 1) + 0.012, 0))


func likes() -> String:
	return KIND


## one of these again, as it was
func accepts(it: Item) -> bool:
	return it is Food and it.kind == KIND and it.cuts == 1 and it.root == it.id and it.mass < 0.1 and not _warm(it)


func _warm(it: Item) -> bool:
	var b := kitchen.get_node_or_null("Burger") as Burgers
	return b != null and b.melts.has(it.id)
