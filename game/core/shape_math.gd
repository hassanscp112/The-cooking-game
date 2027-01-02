class_name ShapeMath
## Simple solid shapes, used twice: as the thing's body in the physics, and as a distance
## that lets fingers close until they really touch it.
##
## A shape is a small dictionary:
##   {ball = centre, r}                       a ball
##   {bar = from, to, r}                      a rounded stick
##   {box = centre, half, turn (optional)}    a box
##   {can = from_y, to_y, r}                  an upright cylinder
##   {egg = centre, half}                     a lumpy ball
##   {wall = [[r, y], ...], thick, floor}     a round vessel you can put things into: its inside line, bottom to rim
##                                            (base: where its underside is, squash: how much shorter it is front to back)

const WEDGES := 12
const LEVEL := 0.02               # the engine takes a capsule for lying level when its ends differ in height by less than this, see _leans()

static func distance(shapes: Array, p: Vector3) -> float:
	var d := INF
	for s in shapes:
		d = minf(d, one(s, p))
	return d


static func one(s: Dictionary, p: Vector3) -> float:
	if s.has("ball"):
		return p.distance_to(s.ball) - s.r
	if s.has("bar"):
		var a: Vector3 = s.bar
		var ab: Vector3 = s.to - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		return p.distance_to(a + ab * t) - s.r
	if s.has("box"):
		var q: Vector3 = p - s.box
		if s.has("turn"):
			q = (s.turn as Basis).inverse() * q
		q = q.abs() - s.half
		return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
	if s.has("can"):
		var rr := Vector2(p.x, p.z).length() - float(s.r)
		var yy := maxf(float(s.can) - p.y, p.y - float(s.to_y))
		return Vector2(maxf(rr, 0), maxf(yy, 0)).length() + minf(maxf(rr, yy), 0.0)
	if s.has("egg"):
		var q: Vector3 = (p - s.egg) / s.half
		var k0: float = q.length()
		var k1: float = (q / (s.half as Vector3)).length()
		return k0 * (k0 - 1.0) / maxf(k1, 1e-5)
	if s.has("wall"):
		var q := Vector2(Vector2(p.x, p.z / float(s.get("squash", 1.0))).length(), p.y)
		var w: Array = s.wall
		var half: float = s.thick * 0.5
		var d := INF
		for i in w.size() - 1:
			var a := Vector2(w[i][0] + half, w[i][1])
			var b := Vector2(w[i + 1][0] + half, w[i + 1][1])
			d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) - half)
		var fl := Vector2(maxf(q.x - float(w[0][0]), 0.0), maxf(float(s.get("base", 0.0)) - q.y, q.y - float(s.floor)))
		return minf(d, maxf(fl.x, 0.0) + maxf(fl.y, 0.0) if fl.x > 0.0 or fl.y > 0.0 else fl.y)
	return INF


## how far they reach that way from zero
static func far(shapes: Array, u: Vector3) -> float:
	var d := -INF
	for s: Dictionary in shapes:
		var ring := Vector2(u.x, u.z).length()
		if s.has("ball"):
			d = maxf(d, u.dot(s.ball) + float(s.r))
		elif s.has("bar"):
			d = maxf(d, maxf(u.dot(s.bar), u.dot(s.to)) + float(s.r))
		elif s.has("box"):
			var v := (s.turn as Basis).inverse() * u if s.has("turn") else u
			d = maxf(d, u.dot(s.box) + v.abs().dot(s.half))
		elif s.has("can"):
			d = maxf(d, maxf(u.y * float(s.can), u.y * float(s.to_y)) + ring * float(s.r))
		elif s.has("egg"):
			d = maxf(d, u.dot(s.egg) + (u * (s.half as Vector3)).length())
		elif s.has("wall"):
			for w: Array in s.wall:
				d = maxf(d, u.y * float(w[1]) + ring * (float(w[0]) + float(s.thick)))
	return d


static func add_bodies(shapes: Array, body: CollisionObject3D) -> void:
	for s in shapes:
		if s.has("ball"):
			var b := SphereShape3D.new()
			b.radius = s.r
			_put(body, b, Transform3D(Basis(), s.ball))
		elif s.has("bar"):
			var ab: Vector3 = s.to - s.bar
			if _leans(ab.length(), s.r) > 0.002:
				for end: Vector3 in [s.bar, s.to]:
					var b := SphereShape3D.new()
					b.radius = s.r
					_put(body, b, Transform3D(Basis(), end))
			var c := CapsuleShape3D.new()
			c.radius = s.r
			c.height = ab.length() + 2.0 * float(s.r)
			_put(body, c, Transform3D(Basis(Quaternion(Vector3.UP, ab.normalized())), (s.bar + s.to) * 0.5))
		elif s.has("box"):
			var b := BoxShape3D.new()
			b.size = s.half * 2.0
			_put(body, b, Transform3D(s.get("turn", Basis()), s.box))
		elif s.has("can"):
			var c := CylinderShape3D.new()
			c.radius = s.r
			c.height = float(s.to_y) - float(s.can)
			_put(body, c, Transform3D(Basis(), Vector3(0, (float(s.to_y) + float(s.can)) * 0.5, 0)))
		elif s.has("egg"):
			var h := ConvexPolygonShape3D.new()
			var pts := PackedVector3Array()
			for i in 40:                                    # points spread evenly over the egg
				var y := 1.0 - 2.0 * (i + 0.5) / 40.0
				var a := i * 2.39996
				pts.append(s.egg + Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * s.half)
			h.points = pts
			_put(body, h, Transform3D())
		elif s.has("wall"):
			_vessel(s, body)


## How deep a capsule sinks into the table while it leans or stands. Half level, the engine holds it by its side instead of by its round end.
## A long one hardly notices, a boiled egg that stands goes down to its middle. So a short one gets a ball at each end, which is always held right
static func _leans(long: float, r: float) -> float:
	var tilt := minf(LEVEL / maxf(long, 0.0001), 1.0)
	return r * (1.0 - sqrt(1.0 - tilt * tilt))


## walls made of wedges, so things can really lie inside and be tipped out
static func _vessel(s: Dictionary, body: CollisionObject3D) -> void:
	var w: Array = s.wall
	var squash: float = s.get("squash", 1.0)
	var base: float = s.get("base", 0.0)
	var fl := ConvexPolygonShape3D.new()
	var ring := PackedVector3Array()
	for k in WEDGES:
		var a := TAU * k / WEDGES
		for y in [base, float(s.floor)]:
			ring.append(Vector3(cos(a) * (float(w[0][0]) + float(s.thick)), y, sin(a) * (float(w[0][0]) + float(s.thick)) * squash))
	fl.points = ring
	_put(body, fl, Transform3D())
	var spread := PI / WEDGES
	var out := 1.0 / cos(spread)
	# the rim of a plate lies nearly flat: with its thickness only towards the side it would be as thin as paper, and a pile of plates pushed through itself
	var under: float = s.thick if float(w[-1][1]) - float(w[0][1]) < (float(w[-1][0]) - float(w[0][0])) * 0.6 else 0.0
	for i in w.size() - 1:
		for k in WEDGES:
			var pts := PackedVector3Array()
			for e in 2:
				var a := TAU * k / WEDGES + (spread if e else -spread)
				var dir := Vector3(cos(a), 0, sin(a) * squash) * out
				for row in [w[i], w[i + 1]]:
					pts.append(dir * float(row[0]) + Vector3(0, row[1], 0))
					pts.append(dir * (float(row[0]) + float(s.thick)) + Vector3(0, row[1], 0))
					if under:
						pts.append(dir * float(row[0]) + Vector3(0, maxf(float(row[1]) - under, base), 0))
			var h := ConvexPolygonShape3D.new()
			h.points = pts
			_put(body, h, Transform3D())


static func _put(body: CollisionObject3D, shape: Shape3D, at: Transform3D) -> void:
	shape.margin = 0.002
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = at
	body.add_child(c)


## how far a body reaches in one direction when it is turned and placed like this
static func reach(shape: Shape3D, t: Transform3D, dir: Vector3) -> float:
	var at := t.origin.dot(dir)
	var y := absf(t.basis.y.dot(dir))
	if shape is SphereShape3D:
		return at + shape.radius
	if shape is CapsuleShape3D:
		return at + y * (shape.height * 0.5 - shape.radius) + shape.radius
	if shape is CylinderShape3D:
		return at + y * shape.height * 0.5 + sqrt(maxf(0.0, 1.0 - y * y)) * shape.radius
	if shape is BoxShape3D:
		return at + (absf(t.basis.x.dot(dir)) * shape.size.x + y * shape.size.y + absf(t.basis.z.dot(dir)) * shape.size.z) * 0.5
	var far := -INF
	for p: Vector3 in (shape as ConvexPolygonShape3D).points:
		far = maxf(far, (t * p).dot(dir))
	return far
