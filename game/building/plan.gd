class_name HousePlan
extends RefCounted
## The drawing of a house corner: a few numbers, and every rule that follows from them. Players and engineers hand in the same drawing.
## Measures in metres, in the house's own place: y 0 is the top of the stone foot, wall 0 runs along +x, wall 1 along +z, outside is towards -z and -x.
## Everything is counted from the corner that stands still outwards. So a wall that is pulled longer only gets more at its far end, and nothing else moves.

const PITCH := 50.0                                          # a straw roof must be steep, or it rots
const SLOPE := 1.19175                                       # its tangent
const LEAN := 0.64279                                        # and its cosine
const OVER := 0.52                                           # so far the eave hangs over the wall
const VERGE := 0.30                                          # and the straw over the last rafters
const DEEP := 2.4                                            # from the wall to the ridge
const THICK := 0.50                                          # the stone foot
const STRAW := 0.29
const SET := 0.055                                           # the wood stands so far behind the stone's face
const POST := 0.23
const PLATE := 0.18
const SILL := 0.19
const BEAM := 5.0                                            # no beam carries further without a post
const LONG := Vector2(3.1, 9.0)                              # a wall's shortest and longest
const TALL := Vector2(1.8, 3.4)                              # and the wood's height
## turns in the building order
const T := {foot = 10.0, sill = 104.0, post = 112.0, plate = 130.0, brace = 138.0, ridge = 146.0, hip = 152.0, rafter = 156.0, batten = 186.0, straw = 200.0, cap = 262.0, stave = 272.0, rod = 276.0, clay = 300.0, wash = 360.0, all = 420.0}

var long: Array[float] = [4.3, 3.6]
var tall := 2.25
var seed := 7
var open := [0, 1]                                           # so many of the last panels are still being woven and daubed
var ground := func(_x: float, _z: float) -> float: return -0.5
var bumps := FastNoiseLite.new()


func _init() -> void:
	bumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bumps.frequency = 1.0
	bumps.fractal_type = FastNoiseLite.FRACTAL_NONE


func copy() -> HousePlan:
	var p := HousePlan.new()
	p.long = long.duplicate()
	p.tall = tall
	p.seed = seed
	p.open = open.duplicate()
	p.ground = ground
	return p


func luck(a: int, b := 0, c := 0, d := 0) -> float:
	return float(hash(Vector4i(seed * 7919 + a, b, c, d)) & 0xfffff) / 1048575.0


## a wall's own place: along it, up, and out
static func wall(w: int) -> Transform3D:
	return Transform3D(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3.ZERO) if w == 0 else Transform3D(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3.ZERO)


## how free a place lies to the sky. Worked out, not measured: under the eave it gets darker upwards, under the roof it is dim
func sky(p: Vector3, n: Vector3) -> float:
	var inside := minf(p.x, p.z)
	if inside < 0.06:                                          # outside: towards the eave, and a little in the last hand over the ground
		var up := tall - 0.55 - p.y
		var f := lerpf(0.48, 1.0, smoothstep(-0.15, 1.15, up + minf(-inside, 0.0)))
		return f * lerpf(0.72, 1.0, smoothstep(0.0, 0.35, p.y - ground.call(p.x, p.z)))
	var far := minf(long[0] - p.x, long[1] - p.z)              # inside: light comes in where the house is still open
	var deep := clampf(1.0 - far / 4.0, 0.0, 1.0)
	return lerpf(0.40, 0.80, deep * deep) * (1.0 if n.y > -0.5 else 0.8)


## where the posts of a wall stand, from the corner outwards
func posts(w: int) -> PackedFloat32Array:
	var at := PackedFloat32Array([SET + POST * 0.5])
	var s := at[0]
	var end := long[w] - SET - 0.10
	for i in 20:
		s += lerpf(0.98, 1.26, luck(11, w, i))
		if s > end - 0.62:
			break
		at.append(s)
	at.append(end)
	return at


func post_wide(w: int, i: int, last: int) -> float:
	return POST if i == 0 else 0.20 if i == last else lerpf(0.13, 0.17, luck(12, w, i))


## the rails of a panel: how high. Two that meet at one post never lie at one height, or they would make a cross with it
func rails(w: int, i: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if i == 0:
		return out
	var many := 1 if tall < 2.75 else 2
	var room := tall - PLATE - SILL
	for k in many:
		var odd := -1.0 if i % 2 == 0 else 1.0
		out.append(SILL + room * ((k + 0.5) / many) + odd * (0.17 + 0.07 * luck(13, w, i, k)))
	return out


## the roof: how high its boards-to-be (the rafters' upper side) and the straw's upper side lie so far behind the wall's face
func rafter_top(m: float) -> float:
	return tall - 0.03 + m * SLOPE


func straw_under(m: float) -> float:
	return rafter_top(m) + 0.035 / LEAN


func straw_top(m: float) -> float:
	return straw_under(m) + STRAW / LEAN


## how long a wall may be: as far as the plan allows and the ground does
func limit(w: int, l: float) -> float:
	return clampf(l, LONG.x, LONG.y)
