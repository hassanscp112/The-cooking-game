class_name Stowed
extends RefCounted
## Things that sit fast on another one and go wherever it goes: tomatoes on a skewer, everything that lies in a closed bread.
## They bump into nothing, the pointer means what they sit on, and friends only have to hear when one comes on and when it leaves.

const HOP := 0.16                # seconds a piece takes to its place
const CORNER := 0.0145           # half a small piece from corner to corner

var base: Item
var all: Array[Dictionary] = []  # {id, it: the thing or null, seat, from, t: 0..1, long: how much of the iron it takes}


func _init(on: Item) -> void:
	base = on


func empty() -> bool:
	return all.is_empty()


func things() -> Array[Item]:
	var out: Array[Item] = []
	for e in all:
		if is_instance_valid(e.it):
			out.append(e.it)
	return out


func has(id: int) -> bool:
	return all.any(func(e: Dictionary) -> bool: return e.id == id)


## `seat`: where it sits in the space of the one that carries it. It gets there from where it is now
func add(it: Item, seat: Transform3D, long := 0.0) -> void:
	for e in all:
		if e.id == it.id:                                      # it only moves to another place
			e.from = base.global_transform.affine_inverse() * it.global_transform
			e.seat = seat
			e.t = 0.0
			return
	_bind(it)
	all.append({id = it.id, it = it, seat = seat, from = base.global_transform.affine_inverse() * it.global_transform, t = 0.0, long = long})


func _bind(it: Item) -> void:
	it.ride(null)
	it.inside = base
	it.afloat = true                                       # somebody else moves it, everywhere alike
	it.by_spoon = true                                     # a hand means what it sits on
	it.settle()


## it is a loose thing again, right where it is
func drop(id: int) -> Item:
	for i in all.size():
		if all[i].id == id:
			var it: Variant = all[i].it
			all.remove_at(i)
			if is_instance_valid(it) and it.inside == base:
				it.inside = null
				it.afloat = false
				it.by_spoon = false
				it.settle()
				it.reset_physics_interpolation()
				return it
			return null
	return null


func clear() -> void:
	for e in all.duplicate():
		drop(e.id)


## one drawn frame. `at`: where the one that carries them is drawn. `press`: so far are they
## pressed together to a roll along Z, `core` wide and high
func carry(dt: float, at: Transform3D, press := 0.0, core := Vector2.ZERO) -> void:
	for i in range(all.size() - 1, -1, -1):
		var e := all[i]
		if not is_instance_valid(e.it):
			e.it = base.kitchen.thing(e.id)                    # a friend who came late: it may not be there yet
			if e.it == null:
				e.miss = e.get("miss", 0.0) + dt
				if e.miss > 3.0:
					all.remove_at(i)
				continue
			_bind(e.it)
		var it: Item = e.it
		if it.inside != base:                                  # somebody else has it now
			all.remove_at(i)
			continue
		var seat: Transform3D = e.seat
		if e.t < 1.0:
			e.t = minf(1.0, e.t + dt / HOP)
			seat = (e.from as Transform3D).interpolate_with(seat, smoothstep(0.0, 1.0, e.t))
		if press > 0.0 and not it is Kebab:
			seat.origin = seat.origin.lerp(_pressed(seat.origin, core), press)
		it.global_transform = (at * seat).orthonormalized()


## the place in the roll nearest to this one: flat above and below, round at both sides
static func _pressed(p: Vector3, core: Vector2) -> Vector3:
	var r := core.y * 0.5
	var x := clampf(p.x, r - core.x * 0.5, core.x * 0.5 - r) if core.x > core.y else 0.0
	var d := Vector2(p.x - x, p.y - r).limit_length(maxf(r - CORNER, 0.001))
	return Vector3(x + d.x, r + d.y, p.z)


func pack() -> Array:
	return all.map(func(e: Dictionary) -> Array: return [e.id, e.seat, e.long])


func unpack(w: Array) -> void:
	clear()
	for n: Array in w:
		all.append({id = n[0], it = null, seat = n[1], from = n[1], t = 1.0, long = n[2]})
