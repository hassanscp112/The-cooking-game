class_name TannourHook
extends Item
## The long iron hook. It loosens a bread from the wall of the tannour by its upper edge, and up to MOST of them hang over its rod like cloths until
## they are laid on a pile.

const MOST := 4
const TIP := Vector3(0, 0.030, -0.496)   # the inside of its bend
const ROD := Vector2(-0.10, -0.44)       # from here to here breads hang on it, along its own Z
const THICK := 0.006

var breads: Array[Flatbread] = []


## one more hangs on it from now on, on every device
func lay(b: Flatbread) -> void:
	if b in breads:
		return
	breads.append(b)
	b.shelve(false)
	if holders and mine():
		piled = true
		fill([b] as Array[Item])
	else:
		b.ride(self)
	_seat(b, breads.size() - 1)
	b.global_transform = (global_transform * b.seat).orthonormalized()


func _seat(b: Flatbread, n: int) -> void:
	# its zero lies on the rod, its Z along it, its inside up. Every next one lies over the ones before
	b.seat = Transform3D(Basis(Vector3.UP, 0.03 * (n % 3 - 1)), Vector3(0.0, THICK + 0.007 * n, (ROD.x + ROD.y) * 0.5 - 0.012 * n))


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


func hold_changed() -> void:
	var had: Array[Flatbread] = []
	if holders and mine():
		for b in breads:
			if is_instance_valid(b) and not b in cargo:
				had.append(b)
	super()
	if had:
		breads.clear()
		for b in had:
			lay(b)


func _physics_process(dt: float) -> void:
	if mine() and not freeze and global_position.y < 0.6:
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


## they hang over the rod like cloths
func _process(_dt: float) -> void:
	if breads.is_empty():
		return
	for n in breads.size():
		var b := breads[n]
		if not is_instance_valid(b) or b.holders:
			breads.remove_at(n)
			for k in breads.size():
				_seat(breads[k], k)
			return
		var long := minf(b.half.y, 0.15)
		b.hang(Vector3(0, -THICK, -long), Vector3(0, -THICK, long), THICK + 0.007 * n)
