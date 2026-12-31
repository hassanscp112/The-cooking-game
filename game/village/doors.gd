class_name VillageDoors
extends Node3D
## The village's doors. They swing open by themselves for whoever walks up to them, away from that person, and fall shut again behind them. Nobody has to press
## anything and nothing is sent: every device sees the same people walk. Each leaf comes from tools/art/village/build.py ("leaves" in village.json).

const NEAR := 1.75                                           # metres from the middle of the leaf: here it begins to open
const FAR := 2.3                                             # and here it falls shut again
const WIDE := 1.75                                           # radians it opens
const LOOK := 26.0                                           # metres from the eye: further away no door moves
var _all := []                                               # [the node, which way it lies when it is shut, its middle, half as wide, 1 or -1: the hinge's side, how far it is open, where it goes, how fast it goes, stands open by day]
var _paint: Material


func hang(info: Dictionary, meshes: Dictionary, paint: Material) -> void:
	name = "Doors"
	_paint = paint
	for l: Dictionary in info.get("leaves", []):
		if not meshes.has("Leaf_" + l.name):
			continue
		var n := MeshInstance3D.new()
		n.name = l.name
		n.mesh = meshes["Leaf_" + l.name]
		n.material_override = paint
		n.layers = 2
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 60.0
		var basis_ := Basis(Vector3.UP, deg_to_rad(l.turn))
		n.transform = Transform3D(basis_, Vector3(l.at[0], l.at[1], l.at[2]))
		add_child(n)
		_all.append([n, basis_, n.position + basis_.x * (l.side * l.wide * 0.5), l.wide * 0.5, float(l.side), 0.0, 0.0, 0.0, l.stands == "open"])


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var at := eye.global_position
	for d: Array in _all:
		if at.distance_squared_to(d[2]) > LOOK * LOOK:
			if d[8]:                                             # nobody sees it move from here, but from afar too one sees whether a shop is open
				var stays: float = -d[4] * WIDE * 1.55 * Market.hours_at(Day.hour)
				if absf(stays - d[5]) > 0.02:
					d[5] = stays
					d[6] = stays
					d[7] = 0.0
					(d[0] as Node3D).basis = (d[1] as Basis) * Basis(Vector3.UP, stays)
			continue
		var goes := _wants(d)
		if is_zero_approx(goes - d[5]) and absf(d[7]) < 0.001:
			continue
		if absf(goes - d[6]) > 0.3:                              # it sets off
			if absf(goes) > absf(d[6]) or absf(d[5]) > 0.5:
				Sfx.play("creak", d[2], 0.35 if absf(goes) > 0.1 else 0.2)
			d[6] = goes
		var steps := maxi(1, ceili(dt / 0.02))
		for i in steps:                                          # like a heavy thing on a spring: it swings a little past and comes to rest
			d[7] += ((goes - d[5]) * 26.0 - d[7] * 7.5) * dt / steps
			d[5] += d[7] * dt / steps
		if goes == 0.0 and absf(d[5]) < 0.012 and absf(d[7]) < 0.05:
			d[5] = 0.0
			d[7] = 0.0
			Sfx.play("wood", d[2], 0.25)
		(d[0] as Node3D).basis = (d[1] as Basis) * Basis(Vector3.UP, d[5])


## how far a leaf should be open just now: by day the shops' doors stand open to the street
func _wants(d: Array) -> float:
	var rest: float = -d[4] * WIDE * 1.55 * Market.hours_at(Day.hour) if d[8] else 0.0
	var best := FAR if absf(d[5]) > 0.2 else NEAR
	var side := 0.0
	for p: Vector4 in Night.people:
		var off: Vector3 = Vector3(p.x, p.y, p.z) - d[2]
		if absf(off.y) < 1.6:
			var l := Vector2(off.x, off.z).length()
			if l < best:
				best = l
				side = signf(off.dot((d[1] as Basis).z))
	for v: Villager in Villager.everybody:
		if v.is_inside_tree():
			var off: Vector3 = v.global_position - d[2]
			if absf(off.y) < 1.6 and Vector2(off.x, off.z).length() < best:
				best = Vector2(off.x, off.z).length()
				side = signf(off.dot((d[1] as Basis).z))
	if side == 0.0 or d[8] and absf(rest) > 0.5:
		return rest
	if absf(d[6]) > 0.3 and not d[8]:                            # once it opens one way it stays so until everybody is through
		return d[6]
	return side * d[4] * WIDE
