class_name Heat
## How hot it is somewhere in the kitchen, 0 to 1: 0.3 warms and dries, 0.5 browns slowly, 0.8 is a good fire, 1 burns in no time.
## Every bigger piece of the kitchen (see PARTS in core/kitchen.gd) can be a fire: it has heat_at(place, facing) -> 0 to 1.
## The camp fire is here already.

const NEAR := 0.42               # metres from the middle of the camp fire: in the flames
const FAR := 1.55                # and here one only feels it


## `place` in the world. `facing`: which way that bit of surface looks; what looks away from a fire gets little of it.
## Without it (zero) the heat comes from everywhere, as for a pot
static func at(kitchen: Kitchen, place: Vector3, facing := Vector3.ZERO) -> float:
	var sum := camp(place, facing)
	for p in kitchen.parts:
		if p.has_method("heat_at"):
			sum += p.heat_at(place, facing)
	return clampf(sum, 0.0, 1.0)


## what burns in the camp fire: x flames, which heat what is beside and above them, y embers, which heat what is close over them.
## Both 0 to 1. The wood decides this one day
static func in_camp() -> Vector2:
	return Vector2.ONE * Clearing.fire_power()


## beside the camp fire: from the side, stronger low down and near. Over it: from below
static func camp(place: Vector3, facing := Vector3.ZERO) -> float:
	var d := place - Clearing.FIRE
	var far := Vector2(d.x, d.z).length()
	if far > FAR or d.y > 2.2 or d.y < -0.3:
		return 0.0
	var fire := in_camp()
	var close := 1.0 - smoothstep(NEAR, FAR, far)
	var low := 1.0 - smoothstep(0.35, 1.45, d.y) * lerpf(0.8, 0.35, close)
	var flames := close * low * fire.x * seen(facing, Vector3(-d.x, 0.30 - d.y, -d.z))
	var embers := (1.0 - smoothstep(0.25, 0.80, far)) * (1.0 - smoothstep(0.25, 0.90, d.y)) * fire.y * seen(facing, Vector3(-d.x, 0.05 - d.y, -d.z))
	return clampf(flames * 0.92 + embers * 0.45, 0.0, 1.0)


## how much of a fire in this direction a surface sees that looks this way
static func seen(facing: Vector3, towards: Vector3) -> float:
	if facing == Vector3.ZERO:
		return 1.0
	return clampf(facing.normalized().dot(towards.normalized()) * 0.8 + 0.25, 0.04, 1.0)
