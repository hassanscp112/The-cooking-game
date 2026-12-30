class_name Sun
## The way the sun takes over the camp, and the moon after it: up behind the stream, down to the right of the road, where the cook looks into the last light.
## tests/bake_sun.tscn looks at the forest from STEPS places along this way and keeps what it sees in assets/place/sun.png:
## how near to the light the first leaf, trunk or roof stands. So the shaders know what lies in the shade, and nothing is drawn twice for it.

const STEPS := 16
const SIDE := 4                                              # so many pictures side by side in sun.png
const DOTS := Vector2i(512, 512)                             # each this wide and high
const HIGHEST := 57.0                                        # degrees over the ground at noon
const DOWN := Vector3(-0.866, 0.0, 0.50)                     # where it goes down, seen from the camp
const NOON := Vector3(-0.50, 0.0, -0.866)                    # and where it stands highest
const MIDDLE := Vector3(0.0, 0.0, 0.0)                       # of what the pictures cover
const REACH := Vector2(17.0, 17.0)                           # and how far from there along x and along z, in metres
const TALL := 8.0
const GAP := 0.32                                            # nothing shades itself: so much nearer to the light the shade must be


## from the camp to the light. `way` 0: it comes up, 0.5: highest, 1: it goes down
static func to(way: float) -> Vector3:
	var a := PI * way
	var up := sin(a) * deg_to_rad(HIGHEST)
	return ((DOWN * -cos(a) + NOON * sin(a)).normalized() * cos(up) + Vector3.UP * sin(up)).normalized()


## where on the way picture `i` was taken
static func way_of(i: int) -> float:
	return lerpf(0.045, 0.955, float(i) / (STEPS - 1))


## the two pictures around this place on the way, and how far one is from the first to the second
static func between(way: float) -> Vector3:
	var f := clampf(inverse_lerp(way_of(0), way_of(STEPS - 1), way) * (STEPS - 1), 0.0, STEPS - 1.001)
	return Vector3(floorf(f), floorf(f) + 1.0, fposmod(f, 1.0))


static func side_of(d: Vector3) -> Basis:
	var right := Vector3.UP.cross(d).normalized()
	return Basis(right, d.cross(right), d)                   # columns: right, up and towards the light


## what picture `i` covers: x0, x1, y0, y1 across the light, z0, z1 towards it
## `spot`: another place that has pictures of its own, with its middle, reach and tall, see village/village.gd
static func box_of(i: int, spot := {}) -> Array:
	var reach: Vector2 = spot.get("reach", REACH)
	var tall: float = spot.get("tall", TALL)
	var d := to(way_of(i))
	var up := asin(d.y)
	var flat := Vector2(d.x, d.z).normalized().abs()
	var wide := flat.y * reach.x + flat.x * reach.y            # across the light, and along it on the ground
	var long := flat.x * reach.x + flat.y * reach.y
	return [-wide, wide, -long * sin(up) - cos(up), long * sin(up) + tall * cos(up), -long * cos(up) - 1.0, long * cos(up) + tall * sin(up)]


## a place in the world to a place in picture `i`: x and y 0 to 1, z how near to the light, 0 to 1, with the GAP taken off
static func into(i: int, spot := {}) -> Transform3D:
	var b := side_of(to(way_of(i))).transposed()             # world to across, up, towards
	var k := box_of(i, spot)
	var size := Vector3(k[1] - k[0], k[3] - k[2], k[5] - k[4])
	var from := Vector3(k[0], k[2], k[4] - GAP)
	return Transform3D(Basis.from_scale(Vector3.ONE / size), -from / size) * Transform3D(b, b * -(spot.get("middle", MIDDLE) as Vector3))


static func cell(i: int) -> Vector2:
	return Vector2(i % SIDE, i / SIDE)
