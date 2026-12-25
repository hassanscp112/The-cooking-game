class_name WoodStack
extends StaticBody3D
## Wood that waits: split pieces between two stakes, or round logs. What lies here are only shapes, drawn as one thing.

var what := "stack"                # "stack": split wood, "rounds": logs for the block
var wide := 1.1
var most := 40
var parts: Array[Timber] = []
var places: Array[Vector3] = []
var number := 0                    # which stack this is
var _meshes: Array[Mesh] = []
var _skin := MeshInstance3D.new()
var _box := CollisionShape3D.new()
var _late := 0
var _fresh := PackedByteArray()
var _dirty := false
var kitchen: Kitchen
var knob: Item                     # what a hand aims at: this stack as a thing. It is in no list and never moves


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_skin.material_override = WoodPiece.paint()
	add_child(_skin)
	_box.shape = BoxShape3D.new()
	add_child(_box)
	knob = Woods.knob(self, _skin)
	add_child(knob)
	_draw()


func full() -> bool:
	return parts.size() >= most


func takes(t: Timber) -> bool:
	return not full() and (what == "rounds") == (t.how.count(0) == t.how.size() and not t.twig)


func add(t: Timber, in_air := false) -> int:
	parts.append(t)
	places.append(Packer.drop(places, Packer.radius(t), wide))
	_meshes.append(t.mesh(t.middle()))
	if in_air:
		_late += 1
	else:
		_dirty = true
	return parts.size() - 1


func has_place(i: int) -> bool:
	return i < parts.size()


func take_last() -> Timber:
	var t: Timber = parts.pop_back()
	places.pop_back()
	_meshes.pop_back()
	_late = mini(_late, parts.size())
	_dirty = true
	return t


func landed() -> void:
	_late = maxi(0, _late - 1)
	_dirty = true


func place(i: int) -> Transform3D:
	return Packer.place(parts[i], places[i], parts[i].log + i)


## where the next one would lie, in the world
func top() -> Vector3:
	var high := 0.0
	for p in places:
		high = maxf(high, p.y + p.z)
	return global_transform * Vector3(0, high, 0)


func _process(_dt: float) -> void:
	if _dirty:                                                # however many came in this frame: drawn once
		_dirty = false
		_draw()


func _draw() -> void:
	var n := parts.size() - _late
	_skin.mesh = Packer.melt(_meshes.slice(0, n), range(n).map(func(i: int) -> Transform3D: return place(i)))
	var high := 0.10
	var side := 0.12
	for p in places:
		high = maxf(high, p.y + p.z)
		side = maxf(side, absf(p.x) + p.z)
	(_box.shape as BoxShape3D).size = Vector3(0.34, high, side * 2.0)
	_box.position.y = high * 0.5
	knob.position.y = high


## for a friend who comes late. Nothing, while it lies there as it did at the start
func pack() -> PackedByteArray:
	var all := _packed()
	return PackedByteArray() if all == _fresh else all


## as it lies now is how it lies at the start of every game
func is_fresh() -> void:
	_fresh = _packed()


func _packed() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(parts.size())
	for t in parts:
		t.pack(b)
	return b.data_array


func unpack(data: PackedByteArray) -> void:
	parts.clear()
	places.clear()
	_meshes.clear()
	_late = 0
	var b := StreamPeerBuffer.new()
	b.data_array = data if data else _fresh
	for i in b.get_u8():
		add(Timber.unpack(b))
