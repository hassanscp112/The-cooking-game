class_name Mould
extends Item
## The falafel maker: a brass cup that opens downwards. Pressed into the mix it comes out with a whole heap hanging in it,
## and every push of the thumb lets one falafel go, until the heap is used up.

const FULL := 6                  # so many falafel in one heap

var count := 0                   # so many are still in it
var mix := {}                    # what it is, see Mortars.mix_of
var thumb := 0.0                 # 1: the lever is all the way down
var _lever: MeshInstance3D
var _heap: MeshInstance3D
var _big := 0.0                  # how many one sees, on its way to `count`


func _dress() -> void:
	super._dress()
	_lever = Paint.part("res://pan/pan.glb", "Mould_Lever")
	_lever.material_override = skin.material_override
	skin.add_child(_lever)
	_heap = Paint.part("res://pan/pan.glb", "Falafel")
	_heap.material_override = Falafel.skin_of(id)
	_heap.visible = false
	skin.add_child(_heap)


## so much of this has come into it
func heap_up(what: Dictionary, n: int) -> void:
	if what.is_empty():
		return
	mix = blend(mix, what, float(count), float(n)) if count > 0 else what.duplicate(true)
	count = mini(FULL, count + n)
	_heap.material_override.set_shader_parameter("colour", mix.colour)
	_heap.material_override.set_shader_parameter("ragged", 1.0 - smoothstep(0.2, 0.7, float(mix.holds)))


static func blend(a: Dictionary, b: Dictionary, na: float, nb: float) -> Dictionary:
	var t := nb / maxf(na + nb, 0.001)
	var out := {mix = {}, colour = (a.colour as Color).lerp(b.colour, t), holds = lerpf(a.holds, b.holds, t), fine = lerpf(a.fine, b.fine, t)}
	for w: Array in [[a.mix, 1.0 - t], [b.mix, t]]:
		var all := 0.0
		for k: String in w[0]:
			all += float(w[0][k])
		for k: String in w[0]:
			out.mix[k] = float(out.mix.get(k, 0.0)) + float(w[0][k]) / maxf(all, 0.01) * float(w[1]) * 100.0
	return out


func _process(dt: float) -> void:
	if _lever == null:
		return
	thumb = maxf(0.0, thumb - dt * 7.0)
	_lever.position.y = -0.0125 * smoothstep(0.0, 0.7, thumb)
	if absf(_big - count) > 0.01 or _heap.visible != (_big > 0.02):
		_big = lerpf(_big, count, 1.0 - exp(-dt * 16.0))
		_heap.visible = _big > 0.02
		_heap.transform = heap_at(_big)


## it hangs out of the cup, the more of it the lower
static func heap_at(n: float) -> Transform3D:
	var s := pow(maxf(n, 0.05), 0.30)
	var wide := s if n > 1.0 else 1.0
	return Transform3D(Basis(Vector3.RIGHT, PI).scaled_local(Vector3(wide, s * (0.95 + 0.06 * n), wide)), Vector3(0, 0.0126, 0))


## how far the heap reaches below the mouth of the cup
func hangs() -> float:
	return maxf(0.0, 0.0199 * pow(maxf(count, 0.05), 0.30) * (0.95 + 0.06 * count) - 0.0126) if count else 0.0


func pack() -> PackedByteArray:
	return var_to_bytes([count, mix])


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data)
	if w is Array and w.size() == 2 and w[0] is int and w[1] is Dictionary:
		count = 0
		heap_up(w[1], w[0])
