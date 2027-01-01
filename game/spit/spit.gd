class_name Spit
extends Turner
## The long spit: a bar over a long bed of embers, and a heavy wooden wheel at the cook's left end. What may hang on it and how to turn it: turner.gd.
## A wide load hangs higher, then a stone goes under each end of the bar.
##
## Zero is on the ground under the middle of the bar, which runs along X. You work from +Z.

const FILE := "res://spit/spit.glb"
const STONE := ["stone", "burned", "moss"]
const LOW := 0.70                            # so high the bar lies; the same numbers are in tools/art/spit.py
const HIGH := 0.84
const FREE := 0.90                           # half of what fits between the piers
const WHEEL := Vector3(-1.30, 0.0, 0.0)      # from the middle of the bar
const WHEEL_ID := 35590
const IRON_ID := 35592
const BED := 0.236                           # where the ember bed's zero is

var high := LOW
var _block: Array[MeshInstance3D] = []


func _ready() -> void:
	transform = Places.at("spit") * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)       # you work from its -z there, over it you see the fire
	still(FILE, "Hearth", self, Transform3D(), STONE)
	frame.basis = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	add_child(frame)
	frame.add_child(axle)
	still(FILE, "Turning", axle, Transform3D(frame.basis.inverse() * Basis(Vector3.UP, PI), Vector3.ZERO))
	for x in [-1.0, 1.0]:
		var b := still(FILE, "Block", self, Transform3D(Basis(), Vector3(x * 1.085, LOW + 0.045, 0)), STONE)
		b.visible = false
		_block.append(b)
	for x in [-1.0, 1.0]:
		var c := Coals.new()
		c.position = Vector3(x * Coals.HALF.x, BED, 0.0)
		c.rotation.y = PI if x > 0.0 else 0.0                     # its gentle end lies at the outside
		c.sound = "spit_coals" if x < 0.0 else ""
		add_child(c)
		c.settled()
		c._light.light_cull_mask = 3
		c._light.omni_range = 0.95
		beds.append(c)
	solid([[Vector3(0, 0.17, 0.288), Vector3(0.95, 0.175, 0.080)], [Vector3(0, 0.17, -0.288), Vector3(0.95, 0.175, 0.080)], [Vector3(0, 0.14, 0), Vector3(0.80, 0.14, 0.22)],
			[Vector3(1.085, 0.34, 0), Vector3(0.12, 0.34, 0.20)], [Vector3(-1.085, 0.34, 0), Vector3(0.12, 0.34, 0.20)]])
	_loaded()
	for x in [-0.9, -0.3, 0.3, 0.9]:
		var p := to_global(Vector3(x, 0, 0))
		kitchen.blocks.append(Vector3(p.x, p.z, 0.42))
	wheel = kitchen.make("spit_wheel", WHEEL_ID, _wheel_at())
	wheel.spit = self
	wheel.shelve(true)
	# Nearly along the bar: across it, somebody behind the fire saw its handle stand up behind the bar, and the two looked like a cross
	lay_iron("fire_iron", IRON_ID, Vector3(0.950, 0.490, 0.380), Vector3(0.470, 0.350, 0.180))


func _loaded() -> void:
	var w: float = load_.wide() if load_ and load_.has_method("wide") else 0.1
	high = HIGH if w > 0.17 else LOW
	frame.position = Vector3(0, high, 0)
	for b in _block:
		b.visible = high > LOW
	if wheel:
		wheel.home = _wheel_at()
		wheel.global_transform = wheel.home


func _wheel_at() -> Transform3D:
	return frame.global_transform * Transform3D(Basis(), Vector3(0, 0, WHEEL.x))


## how much heat rises from the embers at this place of the bed, 0..1. `p` in my own space
func rises(p: Vector3) -> float:
	var b := beds[0] if p.x < 0.0 else beds[1]
	var q := b.transform.affine_inverse() * p
	var out := maxf(absf(p.x) - Coals.HALF.x * 2.0, absf(q.z) - Coals.HALF.y)
	return minf(1.0, from_bed(b, q.x, q.z, q.y)) * (1.0 - smoothstep(-0.02, 0.14, out))


func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	return rises(to_local(place)) * Heat.seen(facing, Vector3.DOWN) if here else 0.0


## it falls into the embers, and they flare up
func drip(place: Vector3, _grams := 1.0) -> void:
	var p := to_local(place)
	if absf(p.x) < Coals.HALF.x * 2.0 and absf(p.z) < Coals.HALF.y:
		var b := beds[0] if p.x < 0.0 else beds[1]
		b.speck(1, b.transform.affine_inverse() * p, Vector3.ZERO, 1.5, 0.0045)
