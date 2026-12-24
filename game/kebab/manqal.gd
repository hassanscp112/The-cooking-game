class_name Manqal
extends Node3D
## Kebab, the Iraqi way: the meat bowl, the skewers and the long trough of coals they lie across.
## A piece of the kitchen that brings itself, see core/plugs.gd. Everything about kebab that travels between friends goes through here.

const FIRST := 36000             # numbers nobody else gives away: under those of the crates, over those of the four seats
const HANDFUL := 165.0           # grams

var kitchen: Kitchen
var _balls := {}                 # cook -> the handful they carry to the skewer


func _ready() -> void:
	var t := func(x: float, z: float, turn := 0.0, y := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, Kitchen.TOP + 0.002 + y, z))
	var basin: Basin = kitchen.make("basin", FIRST, t.call(0.46, -0.36))
	basin.mix = Mix.new({lamb = 900.0, tail_fat = 260.0, onion = 130.0, parsley = 40.0}, 1.0, 1.0)
	basin.redraw()
	for it in kitchen.items:                                 # TODO its real place
		if it.kind in ["bowl", "walnut"] and it.home.origin.z < -0.1:
			it.home.origin += Vector3(0.0, 0.0, 0.30)
			it.global_transform = it.home
	for i in 4:
		kitchen.make("skewer", FIRST + 1 + i, t.call(0.20 + 0.05 * i, -0.62, 90.0 if i % 2 else 90.0, 0.004))


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


# ------------------------------------------------------------ squeezing

## a handful out of the bowl and on to the iron
func load_up(s: Skewer, b: Basin, at: float) -> void:
	_load(s.id, b.id, at)
	if _friends():
		_say_load.rpc(s.id, b.id, at)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_load(s: int, b: int, at: float) -> void:
	if is_finite(at):
		_load(s, b, at)


func _load(s: int, b: int, at: float) -> void:
	var k := kitchen.thing(s) as Skewer
	var from := kitchen.thing(b) as Basin
	if k == null or from == null:
		return
	k.meat.put(from.take(minf(HANDFUL, k.room())), at)
	Sfx.play("squish", k.global_transform * Vector3(0, 0, -at), 0.6, 0.9)


## some steps of a squeeze: [place along the iron, how hard, how far it moved], and marks: [place, side]
func squeeze(s: Skewer, steps: PackedFloat32Array, marks: PackedFloat32Array) -> void:
	_squeeze(s.id, steps, marks)
	if _friends():
		_say_squeeze.rpc(s.id, steps, marks)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_squeeze(s: int, steps: PackedFloat32Array, marks: PackedFloat32Array) -> void:
	if steps.size() > 60 or marks.size() > 8:
		return
	for x in steps + marks:
		if not is_finite(x) or absf(x) > 2.0:
			return
	_squeeze(s, steps, marks)


func _squeeze(s: int, steps: PackedFloat32Array, marks: PackedFloat32Array) -> void:
	var k := kitchen.thing(s) as Skewer
	if k == null:
		return
	for i in range(0, steps.size() - 2, 3):
		k.meat.squeeze(steps[i], clampf(steps[i + 1], 0.0, 1.0), steps[i + 2])
	for i in range(0, marks.size() - 1, 2):
		k.meat.mark(marks[i], signf(marks[i + 1]))
		Sfx.play("squish", k.global_transform * Vector3(0, 0, -marks[i]), 0.45)
