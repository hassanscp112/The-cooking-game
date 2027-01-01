class_name CrateHeap
## How a crate looks with this many in it: every single piece has its place, from the lowest up to the one that lies on top. What one sees is what there is.
##   CrateHeap.plan("tomato", half)      as many as go in, heaped up over the rim
## Each comes to rest at the lowest place there still is, as if it had been laid in by hand. Long ones lie along the crate. Always the same for the same food.

const CELL := 0.011              # the ground under a heap is known in squares so large, metres
const STEP := 0.022              # places are tried so far apart
const WALL := 0.016              # the boards
const OVER := 0.060              # so high over the rim lies the middle of the highest one
const SNUG := 0.90               # rounder things sink in between each other a little,
const LEAFY := 0.50              # and bunches of leaves a lot
const MOST := 24
const BIG := 0.06                # half as long as this: the first ones lie along the walls, and not in the middle, where nothing fits beside them


var at: Array[Transform3D] = []          # from the lowest to the one on top, seen from the crate
var under := PackedInt32Array()          # this one is out of sight as soon as so many lie in the crate
var high := PackedFloat32Array()         # how high the middle of the highest one is with so many in it

static var _kept := {}


func size() -> int:
	return at.size()


static func plan(kind: String, half: Vector3, most := MOST) -> CrateHeap:
	var key := "%s %.3f %d" % [kind, half.x, most]
	if not _kept.has(key):
		_kept[key] = _plan(kind, half, most)
	return _kept[key]


## so many of the lowest `left` are to be seen, one after the other into `into`. The one on top isn't among them: it is a real one
func seen(left: int, into: MultiMesh) -> void:
	var n := 0
	for i in mini(left - 1, at.size()):
		if left <= under[i]:
			into.set_instance_transform(n, at[i])
			n += 1
	into.visible_instance_count = n


static func _plan(kind: String, half: Vector3, most: int) -> CrateHeap:
	var out := CrateHeap.new()
	out.high.append(0.014)
	var box := Foods.skin(kind).get_aabb()
	var turned := box.size.z > box.size.x * 1.25
	var long := maxf(box.size.x, box.size.z) * 0.5 if turned or box.size.x > box.size.z * 1.25 else (box.size.x + box.size.z) * 0.25
	var short := minf(box.size.x, box.size.z) * 0.5 if long > minf(box.size.x, box.size.z) * 0.6 else long
	var flat := box.size.y * 0.5
	var round_ := long < short * 1.25
	var room := Vector2(half.x - WALL, half.z - WALL)
	var nx := int(ceil(room.x * 2.0 / CELL))
	var nz := int(ceil(room.y * 2.0 / CELL))
	var ground := PackedFloat32Array()
	ground.resize(nx * nz)
	ground.fill(0.012)
	var whose := PackedInt32Array()                          # which one is seen from above in this square
	whose.resize(nx * nz)
	whose.fill(-1)
	var left_of := PackedInt32Array()                        # so many of its squares are to be seen from above
	var tops := PackedFloat32Array()
	var leafy: bool = Foods.ALL[kind].get("leaves", false)
	var snug := LEAFY if leafy else SNUG
	var pull := 0.012 if long < BIG else -0.012
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind)
	# its outline in squares: dx, dz, how high over its lowest point its underside is there
	var tries := []
	for yaw: float in [0.0, 0.16, -0.16] if not round_ else [0.0]:
		var marks := []
		for ix in range(-int(long / CELL) - 1, int(long / CELL) + 2):
			for iz in range(-int(long / CELL) - 1, int(long / CELL) + 2):
				var q := Vector2(ix, iz).rotated(yaw) * CELL
				var far := Vector2(q.x / long, q.y / short).length()
				if far < 0.97:
					marks.append([ix, iz, flat * (1.0 - sqrt(1.0 - far * far))])
		tries.append([yaw, marks])
	for n in most:
		var best := []
		var least := INF
		for t: Array in tries:
			var reach := Vector2(long * absf(cos(t[0])) + short * absf(sin(t[0])), short * absf(cos(t[0])) + long * absf(sin(t[0])))
			var free := (room - reach * 0.97).max(Vector2.ZERO)
			var kx := int(free.x / STEP)
			var kz := int(free.y / STEP)
			for ix in range(-kx, kx + 1):
				for iz in range(-kz, kz + 1):
					var p := Vector2(free.x * ix / maxf(kx, 1.0), free.y * iz / maxf(kz, 1.0))
					var cx := int((p.x + room.x) / CELL)
					var cz := int((p.y + room.y) / CELL)
					var y := 0.0
					for m: Array in t[1]:
						var c: int = clampi(cx + m[0], 0, nx - 1) + clampi(cz + m[1], 0, nz - 1) * nx
						y = maxf(y, ground[c] - m[2])
					var cost := y + 0.16 * (p / room).length_squared() * maxf(y - half.y, 0.0) + (pull if y < half.y else 0.012) * (p / room).length() + r.randf() * 0.002
					if cost < least:
						least = cost
						best = [p, y, t, cx, cz]
		if best.is_empty() or n > 0 and float(best[1]) + flat > half.y * 2.0 + OVER:
			break
		var y: float = best[1]
		for m: Array in best[2][1]:
			var c: int = clampi(best[3] + m[0], 0, nx - 1) + clampi(best[4] + m[1], 0, nz - 1) * nx
			if whose[c] >= 0 and whose[c] != n:
				left_of[whose[c]] -= 1
				if left_of[whose[c]] == 0 and not leafy and y > tops[whose[c]] + flat * 0.9:      # two layers over it: from the side nobody sees it either
					out.under[whose[c]] = n + 1
			whose[c] = n
			ground[c] = maxf(ground[c], y + flat * 2.0 * snug - m[2])
		left_of.append(whose.count(n))
		tops.append(y + flat)
		out.under.append(1 << 20)
		var turn: float = (r.randf() * TAU if round_ else float(best[2][0]) + r.randf_range(-0.05, 0.05) + (PI if r.randf() < 0.5 else 0.0)) + (PI * 0.5 if turned else 0.0)
		var tip := 0.20 if round_ and y > 0.02 else 0.05 if y > 0.02 else 0.0
		var lies := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, r.randf_range(-tip, tip)) * Basis(Vector3.BACK, r.randf_range(-tip, tip))
		out.at.append(Transform3D(lies, Vector3(best[0].x, y + flat, best[0].y) - lies * box.get_center()))
		out.high.append(maxf(out.high[-1], y + flat))
	return out
