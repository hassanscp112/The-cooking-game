class_name Breads
extends Node
## Everything about flat breads that is more than one bread: the pile on the counter, what friends are told, and what is in one when it is eaten.
## A child of the Bakery, which owns the numbers and what a late friend is sent.

const PILE := Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.12), Vector3(-1.115, Kitchen.TOP, -0.46))      # long side along the counter, where the dough used to lie
const LIES := 5                  # breads in the pile that nobody can take, only the one on top
const AGAIN := 1.2               # seconds until the next one lies on top

var bakery: Bakery
var kitchen: Kitchen
var pile: Pantry.Crate


func set_up(in_bakery: Bakery, first: int) -> void:
	bakery = in_bakery
	kitchen = bakery.kitchen
	name = "Breads"
	pile = Pantry.Crate.new()
	pile.kitchen = kitchen
	pile.kind = "flatbread"
	pile.half = Vector3(Flatbread.HALF.x, 0.03, Flatbread.HALF.y)
	pile.collision_layer = 1
	pile.collision_mask = 0
	pile.transform = PILE
	pile.places.append(PILE * Transform3D(Basis(Vector3.UP, 0.10), Vector3(0.004, LIES * 0.0098 + 0.012, 0.003)))
	pile.ids.append(first)
	pile.gone.append(0.0)
	pile.add_child(_below())
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(Flatbread.HALF.x * 1.9, LIES * 0.0098, Flatbread.HALF.y * 1.9)
	c.position.y = LIES * 0.0098 * 0.5
	pile.add_child(c)
	add_child(pile)
	kitchen.make("flatbread", first, pile.places[0])
	kitchen.thing(first).shelve(true)


## the ones beneath: one still net, so that the whole pile costs one draw
func _below() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var one := Flatbread.make_net(Flatbread.ready_rim())
	for i in LIES:
		st.append_from(one, 0, Transform3D(Basis(Vector3.UP, [0.0, 0.13, -0.09, 0.05, PI + 0.10][i % 5]), Vector3(0.004 * sin(i * 2.3), 0, 0.005 * cos(i * 1.7))))
	var m := MeshInstance3D.new()
	var arr := st.commit().surface_get_arrays(0)
	var n: int = arr[Mesh.ARRAY_VERTEX].size() / LIES
	var high := PackedFloat32Array()
	for i in LIES * n:
		high.append(0.0085 + 0.0098 * (i / n))
	arr[Mesh.ARRAY_CUSTOM0] = high
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://dough/flatbread.gdshader")
	mat.set_shader_parameter("paint", preload("res://dough/dough.png"))
	mat.set_shader_parameter("baked", ImageTexture.create_from_image(Image.create_from_data(Flatbread.MAP, Flatbread.MAP, false, Image.FORMAT_RGBA8, Flatbread.ready_map(1))))
	m.material_override = mat
	m.custom_aabb = AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.1, 0.4))
	return m


func _process(dt: float) -> void:
	var it := kitchen.thing(pile.ids[0])
	if it and it.shelved:
		pile.gone[0] = 0.0
		return
	pile.gone[0] += dt
	if kitchen.host() and pile.gone[0] > AGAIN:
		pile.gone[0] = 0.0
		var id := kitchen.new_id()
		if bakery._friends():
			_say_next.rpc(id)
		_say_next(id)


@rpc("authority", "reliable", "call_remote", 4)
func _say_next(id: int) -> void:
	pile.ids[0] = id
	if kitchen.thing(id) == null:
		kitchen.make("flatbread", id, pile.places[0])
	kitchen.thing(id).shelve(true)


# ---------------------------------------------------------------- what friends are told

func put_in(b: Flatbread, entry: Dictionary) -> void:
	if bakery._friends():
		_hear_fill.rpc(b.id, entry)
	b.take_in(entry)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_fill(id: int, entry: Dictionary) -> void:
	var b := kitchen.thing(id) as Flatbread
	if b and b.filling.size() < 60 and entry.get("place") is Vector3 and var_to_bytes(entry).size() < 6000:
		b.take_in(entry)


# ---------------------------------------------------------------- what is eaten

## the bread itself and everything that was put into it
func eats(it: Item) -> Dictionary:
	var b := it as Flatbread
	var all := Morsels.at(kitchen)
	if b == null or all == null:
		return {}
	var m: Dictionary = all.of(b).bite("flatbread", b.grams, 0.01, all.now)
	m.done = maxf(m.done, 1.0)
	m.brown = maxf(m.brown, 0.3)
	var bites := [m]
	for e in b.filling:
		bites.append_array(e.get("bites", []))
	return {what = "wrap" if b.shut() else "bread", how = "iron", bites = bites}


func pack() -> int:
	var it := kitchen.thing(pile.ids[0])
	return it.id if it and it.shelved else 0


func unpack(id: int) -> void:
	pile.ids[0] = id
	pile.gone[0] = 0.0
	if kitchen.thing(id):
		kitchen.thing(id).shelve(true)
