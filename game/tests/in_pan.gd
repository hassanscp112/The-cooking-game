class_name InPan
## For the tests: food that is already cut and lies in the frying pan, without chopping it by hand first


static func pan(k: Kitchen) -> Item:
	for it in k.items:
		if it.kind == Frying.PAN:
			return it
	return null


## whole ones on the table, not those in the crates
static func whole(k: Kitchen, kind: String) -> Array[Food]:
	var out: Array[Food] = []
	for it in k.items:
		if it is Food and it.kind == kind and it.cuts == 0 and it.root == it.id and it.id < Pantry.FIRST:
			out.append(it)
	return out


## cuts one into slices this thick, and those into halves once or twice. Gives back all pieces
static func cut(k: Kitchen, f: Food, thick: float, halves := 0) -> Array[Food]:
	var cuts := k.get_node("Cuts")
	var spine: Vector3 = Vector3.UP if f.traits.axis == 1 else Vector3.BACK
	var all: Array[Food] = [f]
	var ends: Vector2 = f.lump.along(spine)
	var d := ends.y - thick
	while d > ends.x + thick * 0.4:
		var p: Food = cuts._split(f, spine, d, k.new_id(), false, 1)
		if p:
			all.append(p)
		d -= thick
	for h in halves:
		var across := Vector3.RIGHT if h % 2 == 0 else spine.cross(Vector3.RIGHT)
		for o: Food in all.duplicate():
			var e: Vector2 = o.lump.along(across)
			var p: Food = cuts._split(o, across, (e.x + e.y) * 0.5, k.new_id(), true, 1)
			if p:
				all.append(p)
	return all


## slices of it, chopped into chips so far apart (metres), as the knife does it
static func chopped(k: Kitchen, f: Food, thick: float, grid: float) -> Array[Food]:
	var some := cut(k, f, thick)
	var mincer: Node = k.get_node("Cuts").mincer
	for o in some:
		var box := o.box()
		var h: Vector3 = box[0]
		var ways: Array[int] = [0, 1, 2]
		ways.erase(h.min_axis_index())
		for w in ways:
			var n: Vector3 = o.global_basis * (box[1] as Basis)[w].normalized()
			var d := -h[w] + grid * 0.5
			while d < h[w]:
				mincer.chop([o] as Array[Food], n, o.global_transform * o.heart() + n * d)
				d += grid
		mincer.loosen([o] as Array[Food], 1.15)
	mincer.finish()
	return some


## lets them fall into the pan, one after the other in a heap
static func fill(k: Kitchen, some: Array[Food]) -> void:
	var p := pan(k)
	var n := 0
	for o in some:
		var a := n * 2.4
		var r := 0.085 * sqrt(float(n % 13) / 13.0)
		o.set_boss(k.me())
		o.global_transform = Transform3D(Basis.from_euler(Vector3(n * 1.3, n * 0.7, n * 2.1)), p.global_position + Vector3(cos(a) * r, 0.10 + 0.012 * n, sin(a) * r))
		o.reset_physics_interpolation()
		o.fly(Vector3.ZERO, Vector3.ZERO)
		n += 1


## a pan full of this and that
static func dinner(k: Kitchen, much := 1.0) -> Array[Food]:
	var all: Array[Food] = []
	var onions := whole(k, "onion")
	var shrooms := whole(k, "mushroom")
	if onions:
		all += cut(k, onions[0], 0.014, 1)
	for i in mini(shrooms.size(), 1 + int(much)):
		all += cut(k, shrooms[i], 0.013)
	fill(k, all)
	return all


static func lies(t: Tumble) -> String:
	return " ".join(t.bits.map(func(b: Tumble.Bit) -> String: return "%.0f,%.0f,%.0f" % [(t.now.affine_inverse() * b.at.origin).x * 1000, (t.now.affine_inverse() * b.at.origin).y * 1000, (t.now.affine_inverse() * b.at.origin).z * 1000]))
