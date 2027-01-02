class_name Around
## What is drawn in one go (steam, drops, a stream, crumbs) lies anywhere in the world, and the renderer leaves it out when it thinks
## the place is out of view. So it has to be told where: a fixed box round the cart made all of it vanish at the far pots.

const WORLD := AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)


## all of it lies between these two corners right now
static func box(n: GeometryInstance3D, low: Vector3, high: Vector3, spare := 0.3) -> void:
	if high.x < low.x:
		return
	var is_ := n.custom_aabb
	var want := AABB(low, high - low)
	if not is_.encloses(want) or is_.size.length() > want.size.length() + spare * 8.0:
		n.custom_aabb = want.grow(spare)
