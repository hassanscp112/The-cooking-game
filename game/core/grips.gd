class_name Grips
## Finds where and how a hand holds a thing. The answer is the hand's place in the thing's own space,
## so it is the same question for a mouse, a finger and a VR controller.
## Hand space: palm centre is zero, fingers point to -Z, the back of the hand is +Y, a right thumb is at -X.


## `near` is where the hand (or the pointer) touches the thing, `arm` points from there back to the shoulder. Both in the thing's space.
static func best(card: Dictionary, side: float, near: Vector3, arm: Vector3) -> Transform3D:
	var win := Transform3D()
	var least := INF
	for g in card.grips:
		var d := _far(g, near)
		if d < least:
			least = d
			win = _place(g, side, near, arm)
	return win


## The same question for picking something up from where it lies: the hand comes from above and the arm stays straight.
## A handle that lies the wrong way round is taken like that first, and the hand shifts to its proper grip on the way up.
## `up` is the way up in the thing's space.
static func easy(card: Dictionary, side: float, near: Vector3, arm: Vector3, up: Vector3) -> Transform3D:
	var win := best(card, side, near, arm)
	var g: Dictionary = card.grips[0]
	for o in card.grips:
		if _far(o, near) < _far(g, near):
			g = o
	if not g.has("bar") or not g.get("any", false) and bend(win, arm) < 1.0:
		return win
	var a := arm.normalized()
	var u := (g.to - g.bar as Vector3).normalized()
	var over := up - u * up.dot(u)
	over = over.normalized() if over.length() > 0.05 else (a - u * a.dot(u)).normalized()
	var out := Vector3(g.bar.x, 0, g.bar.z).normalized()
	var least := INF
	var c := Geometry3D.get_closest_point_to_segment(near, g.bar, g.to)
	for i in 13:
		var y := over.rotated(u, (i - 6) * PI / 12)
		var z := a - y * a.dot(y)
		if z.length() < 0.2:
			continue
		z = z.normalized()
		var cost := pow(asin(clampf(absf(a.dot(y)), 0.0, 1.0)), 2.0) + 0.7 * (1.0 - y.dot(up)) + 6.0 * maxf(0.0, absf(z.dot(u)) - 0.8)
		if g.has("loop"):                                          # not from inside the pot
			cost += 2.0 * maxf(0.0, -z.dot(out))
		if cost < least:
			least = cost
			win = _at(Basis(y.cross(z), y, z), c, Vector3(-0.004 * side, -0.0165 - float(g.r), -0.016))
	return win


## Food in the open hand: it lies upright on the palm, where you can see it. `arm` as above, for the way the thing lies in the hand
static func under(card: Dictionary, side: float, near: Vector3, arm: Vector3) -> Transform3D:
	var flat := Vector3(arm.x, 0, arm.z).normalized()
	var g: Dictionary = card.grips[0]
	if not g.has("bar"):
		var r: float = g.get("r", 0.04)
		var y := (Vector3.DOWN + Vector3.UP.cross(flat) * side * 0.40).normalized()
		var spot := Vector3(-0.010 * side, -0.026, -0.050).lerp(Vector3(-0.004 * side, -0.0175 - r, -0.030), smoothstep(0.016, 0.040, r))
		return _at(Basis(y.cross(flat), y, flat), g.get("ball", Vector3.ZERO), spot)
	var u := (g.to - g.bar as Vector3).normalized()
	var z := flat
	var most := -INF
	for i in 4:                                                    # a long thing lies across the hand at a slant
		var way := (u * (0.64 if i < 2 else -0.64) + Vector3.UP.cross(u).normalized() * (0.77 if i % 2 else -0.77)).normalized()
		if way.dot(flat) > most:
			most = way.dot(flat)
			z = way
	var y := Vector3.DOWN + Vector3.UP.cross(z) * side * 0.40
	y = (y - u * y.dot(u)).normalized()
	z = (z - y * z.dot(y)).normalized()
	return _at(Basis(y.cross(z), y, z), (g.bar + g.to as Vector3) * 0.5, Vector3(-0.004 * side, -0.0165 - float(g.r), -0.030))


## how far the wrist has to bend, in radians. A real one goes about 1.1
static func bend(g: Transform3D, arm: Vector3) -> float:
	return g.basis.z.angle_to(arm)


static func _far(g: Dictionary, p: Vector3) -> float:
	if g.has("bar"):
		return p.distance_to(Geometry3D.get_closest_point_to_segment(p, g.bar, g.to)) - 0.02
	if g.has("edge"):
		var h: Vector2 = g.edge
		return minf(absf(h.x - absf(p.x)), absf(h.y - absf(p.z)))
	return 0.0


static func _place(g: Dictionary, s: float, near: Vector3, arm: Vector3) -> Transform3D:
	var flat := Vector3(arm.x, 0, arm.z).normalized()
	if flat.is_zero_approx():
		flat = Vector3.BACK
	if g.has("bar"):
		var a: Vector3 = g.bar
		var b: Vector3 = g.to
		var c := Geometry3D.get_closest_point_to_segment(near, a, b)
		var u := (b - a).normalized()
		var back: Vector3 = g.get("back", Vector3.RIGHT)
		if g.has("loop"):                                          # a pot handle: from below on this arm's side, over the top on the other side
			var here := signf(a.x)
			var mine := here * flat.cross(Vector3.UP * -s).x > -0.3
			back = Vector3(here * 0.75, -0.5, 0) if mine else Vector3(-here * 0.97, -0.2, 0)
			if u.dot(flat) > 0.0:                                  # the thumb points away from you
				u = -u
		elif s < 0 and not g.has("mug"):
			back.x = -back.x
		var y := (back - u * back.dot(u)).normalized()
		var dg := deg_to_rad(float(g.diag))
		var v := y.cross(u)
		var x := -s * cos(dg) * u - sin(dg) * v
		var z := -sin(dg) * u + s * cos(dg) * v
		return _at(Basis(x, y, z), c, Vector3(-0.004 * s, -0.0165 - float(g.r), -0.016))
	if g.has("rim"):
		var free := flat.cross(Vector3.UP * -s)                    # the side of the thing where this arm is comfortable
		var out := Vector3(near.x, 0, near.z)
		out = (free + out.normalized() * float(g.get("near", 0.45))).normalized() if out.length() > 0.02 else free
		var y := (out + Vector3.DOWN * 0.10).normalized()
		var x := (Vector3.UP * -s)
		x = (x - y * x.dot(y)).normalized()
		return _at(Basis(x, y, x.cross(y)), out * float(g.rim) + Vector3.UP * float(g.y), Vector3(0.004 * s, -0.018, -0.024))
	if g.has("ball"):
		var r: float = g.r
		var y := (Vector3.UP + flat * 0.45).normalized()
		var z := (flat - y * flat.dot(y)).normalized()
		var big := smoothstep(0.018, 0.040, r)
		var spot := Vector3(-0.017 * s, -0.018 - r, -0.054).lerp(Vector3(-0.008 * s, -0.0175 - r, -0.034), big)
		return _at(Basis(y.cross(z), y, z), g.ball, spot)
	# an edge: fingers on top, thumb underneath
	var h: Vector2 = g.edge
	var p := Vector3(clampf(near.x, -h.x, h.x), g.y, clampf(near.z, -h.y, h.y))
	var n := Vector3.ZERO
	var least := INF
	for m: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:      # the nearest edge, better one on your side
		var d := absf(m.x) * h.x + absf(m.z) * h.y - m.dot(p) - 0.12 * m.dot(flat)
		if d < least:
			least = d
			n = m
	if n.x != 0.0:
		p.x = h.x * n.x
		p.z = clampf(p.z, -h.y + 0.04, h.y - 0.04)
	else:
		p.z = h.y * n.z
		p.x = clampf(p.x, -h.x + 0.04, h.x - 0.04)
	var z := (n + flat * 0.5).normalized()
	return _at(Basis(Vector3.UP.cross(z), Vector3.UP, z), p - n * 0.035, Vector3(0, -0.0185, -0.048))


static func _at(b: Basis, c: Vector3, palm_spot: Vector3) -> Transform3D:
	return Transform3D(b, c - b * palm_spot)
