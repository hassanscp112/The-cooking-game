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


## beside the camp fire: from the side, stronger low down and near
static func camp(place: Vector3, facing := Vector3.ZERO) -> float:
	var d := place - Clearing.FIRE
	var far := Vector2(d.x, d.z).length()
	if far > FAR or d.y > 2.2 or d.y < -0.3:
		return 0.0
	var close := 1.0 - smoothstep(NEAR, FAR, far)
	var low := 1.0 - smoothstep(0.35, 1.45, d.y) * lerpf(0.8, 0.35, close)
	return close * low * Clearing.fire_power() * seen(facing, Vector3(-d.x, 0.30 - d.y, -d.z))


## how much of a fire in this direction a surface sees that looks this way
static func seen(facing: Vector3, towards: Vector3) -> float:
	if facing == Vector3.ZERO:
		return 1.0
	return clampf(facing.normalized().dot(towards.normalized()) * 0.8 + 0.25, 0.04, 1.0)
