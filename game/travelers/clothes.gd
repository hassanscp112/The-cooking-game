class_name Clothes
extends RefCounted
## Everything on a traveler that hangs: the cloak on its back, the skirt of the tunic, the tip of the hood and the bag. The cloak is nine
## points on strings that fall in the world and stay out of the body, the log and the ground; the rest follows with a little delay.
## Bones it knows: cloak_COLUMN_ROW, hem_R/L, tail, tip, bag, and whatever dangles: `lantern`, `hang_...`. A figure without one of them goes without.

const ROWS := 3
const COLUMNS := 3
const SITS := 0.58                      # the cloth of somebody who sits lies no further behind its feet (`room`)
const DRAG := 2.6                      # how much the air holds the cloth back

var body: Body
var p: Puppet
var _cloak := false
var _short := false                       # ends above the hips: legs, log and ground are none of its business
var _now := PackedVector3Array()       # in the world, column by column, three points below each fixed one
var _old := PackedVector3Array()
var _long: Array[float] = [0.0, 0.0, 0.0]
var _apart: Array[float] = [0.0, 0.0, 0.0]
var _dangling := {}                    # bone -> [where its weight is in the world, where it was]
var _tip := Soft.new(Vector2.ZERO, 1.6, 0.35)
var _bag := Soft.new(Vector2.ZERO, 1.4, 0.3)
var _was := Vector3.ZERO
var _ran := Vector3.ZERO
var _back := 0.185
var _wide := 0.205
var _thigh := 0.150
var lets := 0.12                        # so far the cloth gets in one step. On a galloping horse that has to be more, or it is dragged along like a board
var room := Vector2(INF, INF)           # so far to its side and so far behind it the cloth may fly, metres from the middle: others walk there
var fresh := true                       # it was put somewhere else, the cloth has to fall anew
var unseen := false                     # where nobody sees it: then it has time to fall while it walks


func _init(who: Body) -> void:
	body = who
	p = who.puppet
	for n: String in p.at:
		if Puppet.hangs(n):
			_dangling[p.at[n]] = []
	_cloak = p.at.has("cloak_0_0")
	if _cloak:
		for r in ROWS:
			var a: Vector3 = p.rest[p.at["cloak_1_%d" % r]]
			var b: Vector3 = p.rest[p.at["cloak_1_%d" % (r + 1)]] if r < ROWS - 1 else a + Vector3(0, -0.33, 0.03)
			_long[r] = a.distance_to(b)
			_apart[r] = absf(p.rest[p.at["cloak_0_0"]].x) * (1.0 + 0.10 * r)
		_short = p.rest[p.at["cloak_1_%d" % (ROWS - 1)]].y - _long[ROWS - 1] > p.rest[p.at.hips].y - 0.10
		_now.resize(COLUMNS * ROWS)
		_old.resize(COLUMNS * ROWS)


## how far the cloak stays off the back, the skirt and the thighs
func fit(back: float, skirt: float, thigh: float) -> void:
	_back = back
	_wide = skirt
	_thigh = thigh


## after the limbs are where they belong
func follow(dt: float) -> void:
	var g := body.transform
	var inv := g.affine_inverse()
	var moved := body.position - _was
	if fresh or moved.length_squared() > 0.25 or dt <= 0.0:
		_was = body.position
		moved = Vector3.ZERO
		_settle(g)
		for w: Array in _dangling.values():                       # and a lantern hangs still, or it would be flung up by the jump
			w.clear()
		fresh = false
	_was = body.position
	var ran := inv.basis * (moved / maxf(dt, 0.001))
	_ran = _ran.lerp(ran, 1.0 - exp(-8.0 * dt)) if dt > 0.0 else Vector3.ZERO
	_skirt()
	_small(dt)
	_dangle(dt, g, inv)
	if _cloak:
		_fall(dt, g, inv)
		_hang(inv)


func _skirt() -> void:
	var sit := body.sitting
	var yaw := Basis(Vector3.UP, p.hips.basis.get_euler().y)
	if p.at.has("hem_R"):
		for s in 2:
			var i: int = p.at["hem_" + Puppet.SIDES[s]]
			var th: int = p.at["thigh_" + Puppet.SIDES[s]]
			p.place[i] = p.place[th] + p.turn[th] * (p.rest[i] - p.rest[th])
			var shin := p.turn[p.at["knee_" + Puppet.SIDES[s]]]
			var stands := Basis(p.turn[th].get_rotation_quaternion().slerp(yaw.get_rotation_quaternion(), 0.75))
			var sits := Basis(yaw.get_rotation_quaternion().slerp(shin.get_rotation_quaternion(), 0.35)) * Basis(Vector3.UP, Puppet.SIGN[s] * -0.10)
			p.turn[i] = Basis(stands.get_rotation_quaternion().slerp(sits.get_rotation_quaternion(), sit))
	if p.at.has("tail"):
		var i: int = p.at.tail
		var under := smoothstep(0.35, 0.95, sit)                       # goes along under the thighs when it sits down
		var back := clampf(-_ran.z, -1.0, 1.5) * 0.10
		p.turn[i] = p.hips.basis * Basis(Vector3.RIGHT, lerpf(-back, 1.60, under))
		p.bones.set_bone_pose_scale(i, Vector3(lerpf(1.0, 0.86, under), lerpf(1.0, 0.46, under), lerpf(1.0, 0.42, under)))


func _small(dt: float) -> void:
	if p.at.has("tip"):
		var i: int = p.at.tip
		var v := p.neck.get_euler()
		var t: Vector2 = _tip.follow(Vector2(v.x, v.y), dt)
		p.place[i] = p.carried("head", p.rest[i])
		p.turn[i] = p.neck * Basis.from_euler(Vector3(clampf((t.x - v.x) * 0.55, -0.35, 0.35) - 0.05 * clampf(-_ran.z, 0.0, 1.0), clampf((t.y - v.y) * 0.55, -0.35, 0.35), 0))
	if p.at.has("bag"):
		var i: int = p.at.bag
		var sit := smoothstep(0.3, 1.0, body.sitting)
		var h := p.hips.basis.get_euler()
		var s: Vector2 = _bag.follow(Vector2(h.x + 0.25 * clampf(-_ran.z, -1.0, 1.0), h.z), dt)
		p.turn[i] = Basis(Vector3.UP, h.y) * Basis.from_euler(Vector3(h.x - s.x, 0, h.z - s.y).limit_length(0.5) + Vector3(0.30, 0, 0.16) * sit)
		var q: int = p.up[i]
		p.bones.set_bone_pose_position(i, p.rest[i] - p.rest[q] + Vector3(0.085, 0.045, 0.085) * sit)


const STRING := 0.16                    # a lantern's weight is so far under its hook
const FREE := 0.35                      # so far (radians) it swings freely

func _dangle(dt: float, g: Transform3D, inv: Transform3D) -> void:
	for i: int in _dangling:
		var q: int = p.up[i]
		p.place[i] = p.place[q] + p.turn[q] * (p.rest[i] - p.rest[q])
		var hook := g * p.place[i]
		var w: Array = _dangling[i]
		if w.is_empty() or dt <= 0.0 or hook.distance_to(w[0]) > 0.6:
			w.assign([hook + Vector3(0, -STRING, 0), hook + Vector3(0, -STRING, 0)])
		var at: Vector3 = w[0]
		var v: Vector3 = (at - (w[1] as Vector3)) * exp(-1.6 * dt)
		w[1] = at
		at += v.limit_length(0.08) + Vector3(0, -9.0 * dt * dt, 0)
		at = hook + (at - hook).normalized() * STRING
		var tips := (at - hook).angle_to(Vector3.DOWN)
		if tips > FREE:                                                # the ring binds in its hook: the further, the harder it is held back
			at = hook + (at - hook).slerp(Vector3.DOWN * STRING, (tips - FREE) * (1.0 - exp(-16.0 * dt)) / tips)
		w[0] = at
		var down := (inv.basis * (at - hook)).normalized()
		if down.y < 0.9:
			p.turn[i] = Basis(Quaternion(Vector3.DOWN, down)) * Basis(Vector3.UP, p.turn[q].get_euler().y)


# ------------------------------------------------------------ the cloak

func _root(c: int, g: Transform3D) -> Vector3:
	return g * p.carried("chest", p.rest[p.at["cloak_%d_0" % c]])


func _settle(g: Transform3D) -> void:
	if not _cloak:
		return
	for c in COLUMNS:
		var a := _root(c, g)
		for r in ROWS:
			a += g.basis * Vector3(0, -1, 0.06).normalized() * _long[r]
			_now[c * ROWS + r] = a
	_old = _now.duplicate()
	for i in 0 if unseen else 40:
		_fall(1.0 / 60.0, g, g.affine_inverse())


func _fall(dt: float, g: Transform3D, inv: Transform3D) -> void:
	dt = clampf(dt, 0.0, 0.04)
	if dt <= 0.0:
		return
	var keep := exp(-DRAG * dt)
	var fall := Vector3(0, -9.0 * dt * dt, 0)
	for i in _now.size():
		var v := (_now[i] - _old[i]) * keep
		_old[i] = _now[i]
		_now[i] += v.limit_length(lets) + fall
	var wind := clampf(_ran.length() / 6.0 - 0.25, 0.0, 1.0)              # fast enough, and it flaps
	if wind > 0.0:
		for i in _now.size():
			var r := i % ROWS
			_now[i].y += sin(body._t * 20.0 - r * 1.3 + (i / ROWS) * 0.9) * (0.5 + r) * 0.18 * dt * wind
			_now[i] += g.basis * _ran * (DRAG * 0.6 * wind * dt * dt)                  # some of the air goes along, or it stands out like a board
	# what it can't go through, in the traveler's own space: the back, the bottom, the thighs, the log
	var hips := p.place[p.at.hips]
	var chest := p.place[p.at.chest]
	var knees: Array[Vector3] = [p.place[p.at.knee_R], p.place[p.at.knee_L]]
	var feet: Array[Vector3] = [p.place[p.at.foot_R], p.place[p.at.foot_L]]
	var skirt := hips + (p.turn[p.at.tail] if p.at.has("tail") else p.hips.basis) * Vector3(0, -0.50, 0.0)
	var sit := body.sitting
	var log_r := body.seat * 0.5
	var log_at := g * Vector3(0, log_r, body.behind)
	var log_way := g.basis.x
	if body.log_under:                                                    # nobody sits quite straight on it
		var l: Dictionary = body.log_under
		log_at = Vector3(l.a[0], l.a[1], l.a[2])
		log_way = (Vector3(l.b[0], l.b[1], l.b[2]) - log_at).normalized()
		log_r = l.r
	var low := body.position.y + 0.025
	var side := g.basis * (Basis(Vector3.UP, body.twist) * Vector3.RIGHT)
	var round_ := Transform3D(Basis(Vector3.UP, body.twist), hips - Basis(Vector3.UP, body.twist) * hips)      # as the back is turned
	var square := round_.affine_inverse()
	var bust := square * chest
	for turn in 2:
		for c in COLUMNS:
			var a := _root(c, g)
			for r in ROWS:
				var i := c * ROWS + r
				var d := _now[i] - a
				var l := d.length()
				if l > 0.001:
					if r == 0:
						_now[i] = a + d * (_long[r] / l)
					else:
						var off := d * (0.5 * (l - _long[r]) / l)
						_now[i] -= off
						_now[i - 1] += off
				a = _now[i]
		for r in ROWS:                                                    # as wide as it is cut
			for s in 2:
				var i := (0 if s == 0 else 2) * ROWS + r
				var m := ROWS + r
				var d := _now[i] - _now[m]
				var want := side * (_apart[r] * (-1.0 if s == 0 else 1.0))
				var e := (d - want) * 0.22
				_now[i] -= e * Vector3(1, 0.4, 1)
				_now[m] += e * 0.4 * Vector3(1, 0.4, 1)
		for i in _now.size():
			var q := inv * _now[i]
			q = round_ * _out_of(square * q, hips + Vector3(0, -0.02, 0.0), bust, _back)
			if _short:
				_now[i] = g * q
				continue
			if sit < 0.4:
				q = _out_of(q, hips, skirt, _wide)
			for s in 2:
				q = _out_of(q, hips + Vector3(Puppet.SIGN[s] * body.wide * 0.8, 0, 0), knees[s], _thigh)
				q = _out_of(q, knees[s], feet[s], _thigh * 0.77)
			if room.y < INF:
				q = _within(q, minf(room.y, SITS) if sit > 0.4 else room.y)
			_now[i] = g * q
			if sit > 0.6:
				_now[i] += _off_log(_now[i], log_at, log_way, log_r + 0.035)
				if i % ROWS > 0:                                          # and half way to the one above, or the log looks out between them
					var off := _off_log((_now[i] + _now[i - 1]) * 0.5, log_at, log_way, log_r + 0.03)
					_now[i] += off
					_now[i - 1] += off
			if _now[i].y < low:
				_now[i].y = low
				_old[i] = _old[i].lerp(_now[i], 0.5)


## what flies out too far is held back, and hangs the lower for it
func _within(q: Vector3, back: float) -> Vector3:
	if q.z <= 0.0:
		q.x = clampf(q.x, -room.x, room.x)
		return q
	var l := Vector2(q.x / room.x, q.z / back).length()
	return q if l <= 1.0 else Vector3(q.x / l, q.y, q.z / l)


static func _off_log(q: Vector3, at: Vector3, way: Vector3, r: float) -> Vector3:
	var rim := q - at
	rim -= way * rim.dot(way)
	var far := rim.length()
	return rim * (r / far - 1.0) if far < r and far > 0.001 else Vector3.ZERO


static func _out_of(q: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab := b - a
	var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d := q - a - ab * t
	var l := d.length()
	if l >= r:
		return q
	if l < 0.001:
		return q + Vector3(0, 0, r)
	d.z = maxf(d.z, 0.35 * l)                                             # out at the back, never through to the front
	return a + ab * t + d.normalized() * r


func _hang(inv: Transform3D) -> void:
	var chest := p.turn[p.at.chest]
	for c in COLUMNS:
		var a := p.carried("chest", p.rest[p.at["cloak_%d_0" % c]])
		var top := chest
		for r in ROWS:
			var i: int = p.at["cloak_%d_%d" % [c, r]]
			var b := inv * _now[c * ROWS + r]
			var was := Vector3(0, -1, 0.06).normalized()
			if r < ROWS - 1:
				was = (p.rest[p.at["cloak_%d_%d" % [c, r + 1]]] - p.rest[i]).normalized()
			var d := (b - a).normalized()
			var now := top * was
			top = Basis(Quaternion(now, d)) * top if now.dot(d) > -0.99 else top
			p.place[i] = a
			p.turn[i] = top
			if r > 0:
				var q: int = p.up[i]
				p.bones.set_bone_pose_position(i, p.turn[q].transposed() * (a - p.place[q]))
			a = b
