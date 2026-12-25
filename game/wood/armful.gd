class_name Armful
extends Item
## Wood on both arms. It is one thing: what it is made of are only shapes in a list, and they become things again when it is laid down.

const MOST := 12                  # pieces
const LOAD := 12.0                # kilograms: two round logs, or eight split ones
const WIDE := 0.36

var parts: Array[Timber] = []
var places: Array[Vector3] = []   # see Packer
var _meshes: Array[Mesh] = []
var _box := CollisionShape3D.new()
var _alone := 0.0                 # seconds since anybody had it
var _late := 0                    # how many are still in the air on their way here


func _dress() -> void:
	card = Cards.all[kind].duplicate(true)
	skin = MeshInstance3D.new()
	skin.material_override = WoodPiece.paint()
	add_child(skin)
	_box.shape = BoxShape3D.new()
	add_child(_box)
	_draw()


func full(t: Timber) -> bool:
	return parts.size() >= MOST or not parts.is_empty() and load_now() + t.weight() > LOAD


func load_now() -> float:
	var w := 0.0
	for t in parts:
		w += t.weight()
	return w


func add(t: Timber, in_air := false) -> int:
	parts.append(t)
	places.append(Packer.drop(places, Packer.radius(t), WIDE))
	_meshes.append(t.mesh(t.middle()))
	if in_air:
		_late += 1
	else:
		_draw()
	return parts.size() - 1


func has_place(i: int) -> bool:
	return i < parts.size()


## the last one that was laid on
func take_last() -> Timber:
	var t: Timber = parts.pop_back()
	places.pop_back()
	_meshes.pop_back()
	_late = mini(_late, parts.size())
	_draw()
	return t


func landed() -> void:
	_late = maxi(0, _late - 1)
	_draw()


## how number `i` lies in here
func place(i: int) -> Transform3D:
	return Packer.place(parts[i], places[i], parts[i].log + i)


func _draw() -> void:
	var n := parts.size() - _late
	skin.mesh = Packer.melt(_meshes.slice(0, n), range(n).map(func(i: int) -> Transform3D: return place(i)))
	var high := 0.05
	for p in places:
		high = maxf(high, p.y + p.z)
	(_box.shape as BoxShape3D).size = Vector3(0.32, high, WIDE)
	_box.position.y = high * 0.5
	mass = maxf(0.5, load_now())
	card.mass = minf(mass, 6.0)
	_wide = 0.17


func one_of_many() -> bool:
	return true


func _physics_process(dt: float) -> void:
	_lost = 0.0
	super(dt)
	if holders or inside or shelved or parts.is_empty() or not mine():
		_alone = 0.0
		return
	_alone += dt                                             # thrown, or put down on a table: it holds together only as long as it flies
	if _alone > 0.12 and (get_contact_count() > 0 or linear_velocity.length() < 0.3):
		_alone = -2.0
		var ids := PackedInt32Array()
		for i in parts.size():
			ids.append(kitchen.new_id())
		kitchen.get_node("Woods").act("spill", [id, global_transform, ids])


## the arms go under it from the front
func grip_for(side: float, _near: Vector3, _arm: Vector3) -> Transform3D:
	return under(side)


func use_grip(side: float, _was: Transform3D, _arm: Vector3) -> Transform3D:
	return under(side)


func easy_grip(side: float, _near: Vector3, _arm: Vector3, _at := global_transform) -> Transform3D:
	return under(side)


## palm up, fingers away from the cook. The cook stands at +Z
func under(side: float) -> Transform3D:
	var b := Basis(Vector3.BACK, PI) * Basis(Vector3.RIGHT, 0.10)
	return Transform3D(b, Vector3(side * 0.105, -0.022, 0.035))


func pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(parts.size())
	for t in parts:
		t.pack(b)
	return b.data_array


func unpack(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	parts.clear()
	places.clear()
	_meshes.clear()
	_late = 0
	var b := StreamPeerBuffer.new()
	b.data_array = data
	for i in b.get_u8():
		add(Timber.unpack(b), true)
	_late = 0
	_draw()
