class_name TannourCushion
extends Item
## The baker's round cushion, stuffed with straw, a roll of cloth on its back to hold it by. A flat dough lies over its round face, which looks
## down (-Y). It carries one, and takes it along wherever it goes until it is slapped against the wall of the tannour.

const FACE := 0.108                      # from the handle to the middle of the round face

var bread: Flatbread


## one lies on it from now on, on every device
func lay(b: Flatbread) -> void:
	if bread:
		lose()
	bread = b
	b.shelve(false)
	b.cling(1.0, 0.0)
	b.baked_in = "tannour"
	var to := Transform3D(Basis(Vector3.UP, (global_basis.inverse() * b.global_basis).get_euler().y), Vector3(0, -FACE - 0.001, 0))
	if holders and mine():
		piled = true
		b.ride(null)
		fill([b] as Array[Item])
	else:
		b.ride(self)
	b.seat = to
	b.global_transform = (global_transform * to).orthonormalized()


## and not any more: whoever calls this knows where it goes
func lose() -> void:
	var b := bread
	bread = null
	piled = false
	if b == null or not is_instance_valid(b):
		return
	cargo.erase(b)
	b.inside = null
	b.ride(null)
	b.settle()


func empty_out() -> void:
	if bread and is_instance_valid(bread):
		bread.cling(0.0, 0.0)
	super()
	bread = null
	piled = false


## it goes from hand to hand with the bread on it, on every device
func hold_changed() -> void:
	var had := bread if holders and is_instance_valid(bread) else null
	super()
	if had and not (mine() and had in cargo):
		bread = null
		lay(had)


func _physics_process(dt: float) -> void:
	if mine() and not freeze and Clearing.over(global_position) < 0.6:    # fell to the ground: back to its peg
		_lost += dt
		if _lost > 1.6:
			_lost = 0.0
			hang_up()
		return
	super(dt)


## it hangs at the jar again
func hang_up() -> void:
	global_transform = home
	shelve(true)
	reset_physics_interpolation()
	kitchen._still[id] = false


func _process(_dt: float) -> void:
	if bread and not is_instance_valid(bread):
		bread = null


# for a friend who comes late: the kitchen lets it ride again by itself, see Kitchen.become

func pack() -> PackedByteArray:
	return var_to_bytes(bread.id if bread and is_instance_valid(bread) else -1)


func unpack(data: PackedByteArray) -> void:
	var id_: Variant = bytes_to_var(data) if data else -1
	bread = kitchen.thing(id_) as Flatbread if id_ is int else null
	if bread:
		bread.shelve(false)
		bread.cling(1.0, 0.0)
