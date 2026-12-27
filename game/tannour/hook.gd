class_name TannourHook
extends Item
## The long iron hook. It loosens a bread from the wall of the tannour by its upper edge, and up to MOST of them hang over its rod like cloths until
## they are laid on a pile.

const MOST := 4
const TIP := Vector3(0, 0.030, -0.496)   # the inside of its bend
const ROD := Vector2(-0.10, -0.44)       # from here to here breads hang on it, along its own Z
const THICK := 0.006
const FALLS := 0.22                      # seconds from the hook to the pile

var breads: Array[Flatbread] = []


## one more hangs on it from now on, on every device
func lay(b: Flatbread) -> void:
	if b in breads:
		return
	breads.append(b)
	var was := b.global_transform.orthonormalized()
	b.shelve(false)
	if holders and mine():
		piled = true
		b.ride(null)
		fill([b] as Array[Item])
	else:
		b.ride(self)
	b.seat = (global_transform.affine_inverse() * was).orthonormalized()
	b.global_transform = was


## its zero lies on the rod, its Z along it, its inside up. Every next one lies over the ones before
static func _seat(n: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.03 * (n % 3 - 1)), Vector3(0.0, THICK + 0.007 * n, (ROD.x + ROD.y) * 0.5 - 0.012 * n))


## They slide off and lie there, one on the other. Only on the device of the cook who does it, the others see the breads move
func pile(at: Vector3, yaw: float) -> void:
	for b in lose():
		var i := _lands.size()
		b.shelve(true)
		b.flat()
		_lands.append([b, b.global_transform.orthonormalized(), Transform3D(Basis(Vector3.UP, yaw + 0.5 * sin(b.id * 2.3)), at + Vector3(0.008 * sin(b.id * 1.7), b.thick + 0.001 + (b.thick + 0.002) * i, 0.008 * cos(b.id * 1.1))), -0.05 * i])


var _lands := []                         # [bread, from, to, seconds]


func _land(dt: float) -> void:
	for l: Array in _lands.duplicate():
		var b: Flatbread = l[0] if is_instance_valid(l[0]) else null
		l[3] += dt
		if b == null or b.holders or b.inside or b.carrier:
			_lands.erase(l)
			continue
		var k := smoothstep(0.0, FALLS, l[3])
		var to: Transform3D = l[1].interpolate_with(l[2], k)
		to.origin.y = lerpf(l[1].origin.y, l[2].origin.y, k * k)
		b.global_transform = to
		b._awake = 0.4
		if l[3] >= FALLS:
			_lands.erase(l)
			b.shelve(false)
			Sfx.play("flop", to.origin, 0.4, 1.1)


## all of them come off: whoever calls this knows where they go
func lose() -> Array[Flatbread]:
	var out := breads.duplicate()
	breads.clear()
	piled = false
	for b in out:
		if is_instance_valid(b):
			cargo.erase(b)
			b.inside = null
			b.ride(null)
			b.settle()
	return out


func empty_out() -> void:
	super()
	breads.clear()
	piled = false


## it goes from hand to hand with all that hangs over it, on every device
func hold_changed() -> void:
	var had := breads.filter(is_instance_valid) if holders else []
	super()
	if had and not (mine() and had.all(func(b: Flatbread) -> bool: return b in cargo)):
		breads.clear()
		for b: Flatbread in had:
			if mine() and b in cargo:
				breads.append(b)
			else:
				lay(b)


func _physics_process(dt: float) -> void:
	if mine() and not freeze and Clearing.over(global_position) < 0.6:
		_lost += dt
		if _lost > 1.6:
			_lost = 0.0
			hang_up()
		return
	super(dt)


func hang_up() -> void:
	global_transform = home
	shelve(true)
	reset_physics_interpolation()
	kitchen._still[id] = false


## they hang over the rod like cloths, and slip into their place on it
func _process(dt: float) -> void:
	if _lands:
		_land(dt)
	if breads.is_empty():
		return
	for n in breads.size():
		var b := breads[n]
		if not is_instance_valid(b) or b.holders or b.inside != self and b.carrier != self:
			breads.remove_at(n)
			return
		b.seat = b.seat.interpolate_with(_seat(n), 1.0 - exp(-dt * 14.0))
		var long := minf(b.half.y, 0.15)
		b.hang(Vector3(0, -THICK, -long), Vector3(0, -THICK, long), THICK + 0.007 * n)


# for a friend who comes late: the kitchen lets them ride again by itself, see Kitchen.become

func pack() -> PackedByteArray:
	return PackedInt32Array(breads.filter(is_instance_valid).map(func(b: Flatbread) -> int: return b.id)).to_byte_array()


func unpack(data: PackedByteArray) -> void:
	breads.clear()
	for i in data.to_int32_array():
		if kitchen.thing(i) is Flatbread:
			kitchen.thing(i).shelve(false)
			breads.append(kitchen.thing(i))
