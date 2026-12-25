class_name Slop
extends RefCounted
## Hassan: "make it spill if its full and you violently spin". A full pot stirred like mad, or a full bowl in the hands of a
## cook who whirls around, loses it in waves until there is room enough. Calm hands never lose a drop, and a vessel that is
## not full can't: whoever looks round quickly or stirs a normal soup must not have to think of this.

const STIR := Vector2(4.9, 6.0)        # how fast the whole pot turns, radians a second. A good stir, once round in a second, makes 4
const LASH := Vector2(2.9, 3.6)        # the ladle whipped to and fro: its speed, in vessel widths a second. A good stir makes 2.3
const SPIN := Vector2(6.8, 11.0)       # how fast the cook turns, for a while: looking behind oneself once is less
const KEEPS := 0.72                    # so full it stays at the very worst
var _lash := {}                        # vessel id -> how the ladle was moved lately
var _spin := {}                        # vessel id -> [the cook's last yaw, how fast it was turned lately]
var _wait := {}                        # vessel id -> seconds until the next wave
var _rng := RandomNumberGenerator.new()


func forget(id: int) -> void:
	for m: Dictionary in [_lash, _spin, _wait]:
		m.erase(id)


## `full`: what stands in it, millilitres. Gives back the wave that goes over now, or nothing: [millilitres, where to, seen from its middle, its speed]
func wave(v: Item, h: Hollow, f: Flow, full: float, dt: float) -> Array:
	_wait[v.id] = maxf(0.0, float(_wait.get(v.id, 0.0)) - dt)
	var stirred := 0.0
	if f:
		var there := f.spoon.x < 5.0
		_lash[v.id] = lerpf(_lash.get(v.id, 0.0), Vector2(f.spoon.z, f.spoon.w).length() if there else 0.0, 1.0 - exp(-dt * 3.0))
		stirred = maxf(smoothstep(STIR.x, STIR.y, absf(f.turn) * sqrt(Surface.whirl_in(h.brim.x))), smoothstep(LASH.x, LASH.y, _lash[v.id]))
	var spun := 0.0
	var pace := 0.0
	var c: Cook = v.holders[0].cook if v.holders else null
	if c:
		var was: Array = _spin.get(v.id, [c.yaw, 0.0])
		pace = clampf(angle_difference(was[0], c.yaw) / maxf(dt, 0.001), -25.0, 25.0)
		_spin[v.id] = [c.yaw, lerpf(was[1], absf(pace), 1.0 - exp(-dt * 2.9))]
		spun = smoothstep(SPIN.x, SPIN.y, _spin[v.id][1])
	else:
		_spin.erase(v.id)
	var wild := maxf(stirred, spun)
	var over := full - h.room * lerpf(1.0, KEEPS, wild)
	if wild <= 0.0 or over < 6.0 or _wait[v.id] > 0.0:
		return []
	_wait[v.id] = lerpf(0.44, 0.25, wild) * _rng.randf_range(0.8, 1.25)
	var ml := clampf(over * 0.28, 6.0, 36.0 * sqrt(h.room / 800.0)) * _rng.randf_range(0.75, 1.15)
	if stirred >= spun:
		var way := ahead(f).rotated(_rng.randfn(0.0, 0.18))
		return [ml, Vector3(way.x, 0, way.y), Vector3(f.spoon.z, 0, f.spoon.w) * h.brim.x * 0.6]
	var out := v.global_position - Vector3(c.place.x, 0, c.place.y)
	out.y = 0.0
	var goes := Vector3.UP.cross(out) * pace                 # it flies on where the bowl was going, and outwards
	var way := (out.normalized() + goes.normalized() * 0.8).rotated(Vector3.UP, _rng.randfn(0.0, 0.25)).normalized()
	return [ml * 1.5, way, goes * 0.7 + out.normalized() * 0.5 + Vector3.UP * 0.7]


## where the wave runs that the ladle pushes along the wall
static func ahead(f: Flow) -> Vector2:
	var s := Vector2(f.spoon.x, f.spoon.y) if f.spoon.x < 5.0 else Vector2.RIGHT
	s += Vector2(f.spoon.z, f.spoon.w) * 0.12
	return s.normalized() if s.length() > 0.05 else Vector2.RIGHT
