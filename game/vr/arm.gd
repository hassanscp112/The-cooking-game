class_name VrArm
extends RefCounted
## Where your elbow is, which no controller knows, and which solid shapes a hand, its forearm and what it holds have.
## An elbow hangs from the line between shoulder and wrist and only swings on a circle round it: from a little inwards, over hanging down, out to the side.
## Nothing else is human, so nothing else is ever tried, and it goes from one place to the next along that circle.

const IN := -0.45                # radians on that circle: 0 hangs down, this much it goes in front of the belly,
const OUT := 1.75                # and this much out and up
const STEPS := 18
const SLEEVE := 0.034            # half a sleeve
const HASTE := 7.0               # radians a second
const BODY := 0.150              # half as wide as you are, for an elbow
const BENDS := 1.50              # radians
const APART := 0.080             # metres between the middles of two sleeves
const GIVES := 0.10              # metres: so far a shoulder comes along when you reach
const SLIP := 0.004              # metres: a sleeve that touches a post isn't in it
const STAYS := 0.20              # seconds: so long a sleeve stays on its side of a post before it is on the other one at once

const PALM := Vector3(0.036, 0.014, 0.040)
const PALM_AT := Vector3(0, -0.001, 0.010)
const BONES := [[1, 0], [1, 1], [1, 2], [2, 0], [2, 1], [2, 2], [4, 0], [4, 1], [4, 2], [0, 1], [0, 2]]      # these bones of the fingers count: the ring finger is between its neighbours

var side := 1.0
var a := 0.25                    # where it is on its circle
var way := Vector3.BACK          # which way the forearm leaves the wrist, in the world
var elbow := Vector3.ZERO
var wrist := Vector3.ZERO
var shoulder := Vector3.ZERO
var bent := 0.0                  # how far the wrist is bent, radians
var _goal := 0.25
var _next := 0.0
var _new := true
var _seen := Vector3.BACK        # `way`, seen from the hand
var _stays := 0.0
var _thin := CapsuleShape3D.new()
var _rod := CapsuleShape3D.new()
static var _shapes := []         # palm, forearm, bones
static var _upper: CapsuleShape3D
static var _kinds := {}          # a kind of thing -> its shapes


func _init(s: float) -> void:
	side = s
	_rod.radius = SLEEVE
	_rod.height = Hand.FORE - 0.02
	_thin.radius = SLEEVE - SLIP
	_thin.height = 0.24 - SLIP * 2.0


# ---------------------------------------------------------------- the elbow

## one frame. `at`: where the hand is
func frame(cook: Cook, at: Transform3D, dt: float, other: VrArm = null) -> void:
	var w := at * Hand.WRIST
	var s := cook.shoulder(side)
	var far := Hand.FORE + Hand.UPPER - 0.006
	var gap := s.distance_to(w)
	if gap > far:
		s = s.move_toward(w, minf(gap - far, GIVES))
	var line := (s - w).normalized() if gap > 0.01 else Vector3.UP
	var reach := clampf(s.distance_to(w), absf(Hand.UPPER - Hand.FORE) + 0.02, far)
	var along := (Hand.FORE * Hand.FORE - Hand.UPPER * Hand.UPPER + reach * reach) / (2.0 * reach)
	var round_ := sqrt(maxf(Hand.FORE * Hand.FORE - along * along, 0.0))
	var face := cook.facing()
	var down := face * Vector3(side * 0.30, -1.0, 0.20)
	down = down - line * down.dot(line)
	down = down.normalized() if down.length() > 0.02 else face.z
	var out := face.x * side
	out = out - line * out.dot(line) - down * out.dot(down)
	out = out.normalized() if out.length() > 0.02 else line.cross(down) * side
	_next -= dt
	if _next <= 0.0 or _new:
		_next = 0.05
		_goal = _best(cook, at, w, s, line * along, down * round_, out * round_, other)
	var was := at.basis * _seen                                  # so it lay when the hand had moved
	var anew := _new
	if _new:
		a = _goal
		_new = false
	a += clampf((_goal - a) * (1.0 - exp(-dt * 14.0)), -HASTE * dt, HASTE * dt)
	var to := _bend(at, (line * along + (down * cos(a) + out * sin(a)) * round_).normalized())
	way = to
	if not anew:
		way = _past(cook, w, was, to)
		if _stays > 0.0 and _in(cook, w, was):                   # the hand has got somewhere else so quickly that no way leads there
			_goal = _best(cook, at, w, s, line * along, down * round_, out * round_, other)
			to = _bend(at, (line * along + (down * cos(_goal) + out * sin(_goal)) * round_).normalized())
			if not _in(cook, w, to):
				a = _goal
				way = to
	_stays = _stays + dt if way != to else 0.0
	elbow = w + way * Hand.FORE
	bent = at.basis.z.angle_to(way)
	_seen = at.basis.inverse() * way
	wrist = w
	shoulder = s


## further no wrist goes, and core/hand.gd doesn't draw it either
static func _bend(at: Transform3D, d: Vector3) -> Vector3:
	var b := at.basis.z.angle_to(d)
	return at.basis.z.slerp(d, BENDS / b).normalized() if b > BENDS else d


## would a sleeve that leaves this wrist that way be in a table or a post?
func _in(cook: Cook, w: Vector3, d: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	q.shape = _thin
	q.transform = Transform3D(_along(d), w + d * 0.140)
	return not cook.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## An arm swings round its wrist from one way to another, but not through a post: it stays before it, and if it has to be on the other side it is there at once a little later
func _past(cook: Cook, w: Vector3, from: Vector3, to: Vector3) -> Vector3:
	var far := from.angle_to(to)
	var shut := _in(cook, w, to)
	if far < 0.001 or not shut and (far * 0.28 < SLEEVE or _stays > STAYS):
		return to
	var last := from
	var n := clampi(ceili(far * 0.28 / SLEEVE), 1, 12) * (4 if shut else 1)
	for i in n:
		var d := from.slerp(to, float(i + 1) / n).normalized()
		if _in(cook, w, d):
			return last if i > 0 or not _in(cook, w, from) else to
		last = d
	return to


## how far this arm is from another one, from the middle of a sleeve to the middle of the other
func gap(w: Vector3, e: Vector3, s: Vector3) -> float:
	var least := INF
	for a_: Array in [[w, e], [e, e.lerp(s, 0.75)]]:
		for b_: Array in [[wrist, elbow], [elbow, elbow.lerp(shoulder, 0.75)]]:
			var q := Geometry3D.get_closest_points_between_segments(a_[0], a_[1], b_[0], b_[1])
			least = minf(least, q[0].distance_to(q[1]))
	return least


func start_anew() -> void:
	_new = true


func _best(cook: Cook, at: Transform3D, w: Vector3, s: Vector3, along: Vector3, down: Vector3, out: Vector3, other: VrArm) -> float:
	var all := []
	var beside: bool = other != null and other.elbow != Vector3.ZERO and other.elbow.distance_to((w + s) * 0.5) < 0.75
	var spine := cook.head + cook.gaze() * Vector3(0, -0.07, 0.09)
	for i in STEPS + 1:
		var b := lerpf(IN, OUT, float(i) / STEPS)
		var e := w + along + down * cos(b) + out * sin(b)
		var d := (e - w).normalized()
		var bend := at.basis.z.angle_to(d)
		var cost := 0.45 * pow((b - 0.25) / (1.2 if b > 0.25 else 0.5), 2.0) + 0.10 * absf(b - a)
		cost += pow(maxf(0.0, bend - 0.45) / 0.55, 2.0) + 4.0 * maxf(0.0, bend - 1.25)
		cost += pow(maxf(0.0, e.y - maxf(s.y - 0.10, w.y + 0.05)) / 0.08, 2.0)   # an elbow up in the air is hard work
		if e.y > spine.y - 0.75:
			var near := Vector2(e.x - spine.x, e.z - spine.z).length()
			cost += pow(maxf(0.0, BODY - near) / 0.04, 2.0)
		if beside:                                                                # one arm over the other, not through it
			cost += pow(maxf(0.0, APART - other.gap(w, e, s)) / 0.025, 2.0)
		all.append([cost, b, e, d])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var space := cook.get_world_3d().direct_space_state
	var least := INF
	var win: float = all[0][1]
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.shape = _rod
	for i in mini(all.size(), 11):
		var c: Array = all[i]
		if float(c[0]) >= least:
			break
		var d: Vector3 = c[3]
		q.transform = Transform3D(_along(d), w + d * (Hand.FORE * 0.5 + 0.02))
		var cost: float = c[0] + 3.0 * mini(space.intersect_shape(q, 4).size(), 2)
		q.transform = Transform3D(_along((s - (c[2] as Vector3)).normalized()), (c[2] as Vector3).lerp(s, 0.45))
		cost += 1.5 if space.intersect_shape(q, 1) else 0.0
		if cost < least:
			least = cost
			win = c[1]
	return win


static func _along(y: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, y)) if y.y > -0.999 else Basis(Vector3.RIGHT, PI)


# ---------------------------------------------------------------- the solid shapes

static func _load() -> void:
	var palm := BoxShape3D.new()
	palm.size = PALM * 2.0
	palm.margin = 0.004
	var arm := CapsuleShape3D.new()
	arm.radius = SLEEVE
	arm.height = 0.24
	_shapes = [palm, arm]
	_upper = CapsuleShape3D.new()
	_upper.radius = SLEEVE + 0.004
	_upper.height = 0.26
	var f := Fingers.new(1.0)
	for b: Array in BONES:
		var c := CapsuleShape3D.new()
		c.radius = (float(Fingers._radii[b[0]][b[1]]) + float(Fingers._radii[b[0]][b[1] + 1])) * 0.5 - 0.001
		c.height = f.joint(b[0], b[1]).distance_to(f.joint(b[0], b[1] + 1)) + c.radius * 2.0
		_shapes.append(c)


## a hand as it is closed right now, and the forearm behind it, seen from the hand. `grips`: it is closed round a handle, the thumb lies on its own fingers
func hand(h: Hand, at: Transform3D, grips: bool) -> Array:
	if _shapes.is_empty():
		_load()
	var out := [[_shapes[0], Transform3D(Basis(), PALM_AT), VrSolid.HAND]]
	var d := (at.basis.inverse() * way).normalized()
	out.append([_shapes[1], Transform3D(_along(d), Hand.WRIST + d * 0.140), VrSolid.ARM])
	var was := -1
	var p := []
	for i in BONES.size():
		var f: int = BONES[i][0]
		if grips and f == 0:
			continue
		if f != was:
			p = joints(h.fingers, f)
			was = f
		var k: int = BONES[i][1]
		var from: Vector3 = p[k]
		var to: Vector3 = p[k + 1]
		out.append([_shapes[2 + i], Transform3D(_along((to - from).normalized()), (from + to) * 0.5), VrSolid.HAND])
	return out


## The upper arm, seen from the hand. Only the other hand meets it: it itself has nothing to look for on a table
func upper(at: Transform3D) -> Array:
	var up := (shoulder - elbow).normalized()
	return [[_upper, at.affine_inverse() * Transform3D(_along(up), elbow + up * 0.11), VrSolid.ARM]]


## the four joints of a finger as it is bent now: the same turns as Fingers.update() gives its bones
static func joints(g: Fingers, f: int) -> Array:
	var ax := g.axis(f)
	if f > 0:
		ax = ax.rotated(Vector3.UP, g.slant)
	var b := Basis()
	var p := [g.joint(f, 0)]
	for k in 3:
		var q := Quaternion(ax, g.now[f * 3 + k])
		if k == 0:
			q = Quaternion(Vector3.UP, g._fan(f, g.spread)) * q
		if f == 0 and g.thumb[k].length_squared() > 0.000001:
			q = q * Quaternion(g.thumb[k].normalized(), g.thumb[k].length())
		b = b * Basis(q)
		p.append(p[k] + b * (g.joint(f, k + 1) - g.joint(f, k)))
	return p


## A thing, seen from itself: [as it goes about, as the other hand meets it]. A vessel goes about as one closed lump, which is much quicker,
## but one can reach into it with the other hand
static func thing(it: Item) -> Array:
	var fine := []
	for c in it.get_children():
		if c is CollisionShape3D and c.shape and not c.disabled:
			fine.append([c.shape, c.transform, VrSolid.THING])
	if not (it.card.solid as Array).any(func(s: Dictionary) -> bool: return s.has("wall")):
		return [fine, fine]
	if not _kinds.has(it.kind):
		var rough := []
		for s: Dictionary in it.card.solid:
			if s.has("wall"):
				rough.append_array(_lumps(s))
			else:
				var b := StaticBody3D.new()
				ShapeMath.add_bodies([s], b)
				for c: CollisionShape3D in b.get_children():
					rough.append([c.shape, c.transform, VrSolid.THING])
				b.free()
		_kinds[it.kind] = rough
	return [_kinds[it.kind], fine]


## the outside of a vessel, one lump from each bend of its wall to the next
static func _lumps(s: Dictionary) -> Array:
	var rows := [[float(s.wall[0][0]) + float(s.thick), float(s.get("base", 0.0))]]
	for w: Array in s.wall:
		if float(w[1]) > float(rows[-1][1]) + 0.002:
			rows.append([float(w[0]) + float(s.thick), float(w[1])])
	var out := []
	for i in rows.size() - 1:
		var pts := PackedVector3Array()
		for k in 14:
			var a_ := TAU * k / 14.0
			for r: Array in [rows[i], rows[i + 1]]:
				pts.append(Vector3(cos(a_) * float(r[0]), r[1], sin(a_) * float(r[0]) * float(s.get("squash", 1.0))))
		var c := ConvexPolygonShape3D.new()
		c.points = pts
		c.margin = 0.002
		out.append([c, Transform3D(), VrSolid.THING])
	return out
