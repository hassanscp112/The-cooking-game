class_name Toss
extends Node3D
## Things on a short way from a hand's place to another: out of a heap into a basket, out of the basket into a crate. Only for the eye, what counts is done by
## whoever calls it. They go one after the other, in low arcs, close to the hand that does it.
##   Toss.at(k).go("tomato", from, func() -> Transform3D: return there, 0.05, landed)

var _all: Array[Dictionary] = []


static func at(k: Kitchen) -> Toss:
	var t := k.get_node_or_null("Toss") as Toss
	if t == null:
		t = Toss.new()
		t.name = "Toss"
		k.add_child(t)
	return t


## `to`: asked in every picture, for a basket hangs on an arm. `wait`: so many seconds it still lies where it is
func go(kind: String, from: Transform3D, to: Callable, wait := 0.0, landed := Callable()) -> void:
	var g := Gather.model(kind)
	var n := MeshInstance3D.new()
	n.mesh = g.mesh
	n.material_override = g.mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	n.global_transform = from
	_all.append({n = n, from = from.orthonormalized(), to = to, t = -wait, long = 0.0, landed = landed})


func _process(dt: float) -> void:
	for a: Dictionary in _all.duplicate():
		a.t += dt
		if a.t < 0.0:
			continue
		var goal: Variant = a.to.call() if a.to.is_valid() else null
		if goal == null:
			_ends(a)
			continue
		if a.long == 0.0:
			a.long = clampf(0.16 + a.from.origin.distance_to(goal.origin) * 0.16, 0.20, 0.42)
		var s: float = minf(a.t / a.long, 1.0)
		var g: Transform3D = (a.from as Transform3D).interpolate_with(goal, smoothstep(0.0, 1.0, s))
		g.origin.y += (0.05 + 0.10 * a.from.origin.distance_to(goal.origin)) * 4.0 * s * (1.0 - s)
		a.n.global_transform = g
		if s >= 1.0:
			_ends(a)


func _ends(a: Dictionary) -> void:
	_all.erase(a)
	a.n.queue_free()
	if a.landed.is_valid():
		a.landed.call()
