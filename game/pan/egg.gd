class_name Egg
extends Item
## An egg out of its shell. As long as it is raw it is a puddle that runs to the low side of the pan; its thin edge sets first, then the
## white closes in on the yolk, its rim gets brown lace, and at last the yolk goes firm. Set, it is one flat thing that slides and flies.
## The same thing is an omelette: then white and yolk are one and there may be more of it. And with flour and milk in it, it is a pancake, or whatever
## else somebody mixed: see batter.gd. It lies thicker then, takes longer and has its own colour.
##
## Everybody works it out alone from what they see of the pan. Only a yolk that breaks is told, and how it all is to a friend who comes later.

const RAYS := 32
const FINE := 72                 # corners round its cloth: more than rays, so that its rim is round
const FLAT := 0.0038             # so thick a raw white is when it has spread
const SETS := Vector2(4.5, 11.0)      # seconds in a good hot pan until its edge and its middle are set
const FIRMS := Vector2(42.0, 13.0)    # and until the yolk is hard: from below only, and with a lid on it or turned over
const WHITE := 36.0
const YOLK := 18.0

static var _cloth: ArrayMesh
static var _dome: ArrayMesh

var white := WHITE               # millilitres
var yolk := YOLK
var flour := 0.0                 # grams
var more := 0.0                  # millilitres of everything else in it, see Batter.told()
var tone := Color(0.93, 0.82, 0.60)      # what colour that gives it
var plain := 0.0                 # and how much that counts. 0: it is nothing but egg
var rays := PackedVector4Array() # how far it reaches, how set, how far it hangs down, how brown, for each direction
var mid := 0.0                   # how set its middle is
var firm := 0.0                  # and its yolk
var under := 0.0                 # how brown its underside is, and its top
var top := 0.0
var beaten := 0.0
var broken := false
var ran := 0.0                   # how far a broken yolk has run out
var turned := false              # it lies on its yolk
var wet := true                  # still a puddle: it goes where the pan is and nothing pushes it
var landed := false
var high := 0.019                # of the white, metres
var yolk_at := Vector2.ZERO
var hot := 0.0
var on_sauce := 0.0              # so high over the iron the sauce under it carries it, once it has set. Until then the pan puts it there, see Frying._puddle
var bound := 0.0                 # 1: opened into deep sauce, that holds its white together, as in water
var calm := 0.0                  # 1: it lies in sauce
var below := Color(0.20, 0.14, 0.09)      # and what one sees through its thin parts
var _over := 0.0
var _share := 0.0                # eaten
var _wild := PackedFloat32Array()     # no egg is round
var _full := 1.0
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _squash := Vector2.ZERO      # how flat the yolk is pressed, and how fast that changes
var _film: MeshInstance3D
var _ball: MeshInstance3D
var _dirty := true


## a fried egg is simply that. With flour in it or beaten it is called something else
func idea() -> String:
	return "pancake" if Batter.floury(self) > 0.5 else "omelette" if beaten > 0.6 or white + yolk > (WHITE + YOLK) * 2.4 else ""


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	var r := RandomNumberGenerator.new()
	r.seed = id * 7919 + 13
	var a := r.randf() * TAU
	var b := r.randf() * TAU
	var c := r.randf() * TAU
	for i in RAYS:
		var t := TAU * i / RAYS
		_wild.append(1.0 + 0.13 * sin(t * 2.0 + a) + 0.10 * sin(t * 3.0 + b) + 0.075 * sin(t * 5.0 + c) + 0.05 * sin(t * 9.0 + a) + r.randf_range(-0.03, 0.03))
		rays.append(Vector4(0.017, 0, 0, 0))
	skin = MeshInstance3D.new()
	skin.mesh = cloth()
	skin.material_override = _mat(preload("res://pan/egg.gdshader"))
	_film = MeshInstance3D.new()
	_film.mesh = cloth()
	_film.material_override = _mat(preload("res://pan/egg_film.gdshader"))
	_film.material_override.render_priority = 101
	_film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball = MeshInstance3D.new()
	_ball.mesh = dome()
	_ball.material_override = _mat(preload("res://pan/yolk.gdshader"))
	for m: MeshInstance3D in [skin, _film, _ball]:
		(m.material_override as ShaderMaterial).set_shader_parameter("own", fposmod(id * 0.6180340, 1.0))
	add_child(skin)
	skin.add_child(_film)
	skin.add_child(_ball)
	_wide = 0.05
	_paint()


func _mat(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_meta("plain", true)
	return m


## a round cloth: all its places are worked out by the picture card, see egg.gdshaderinc
static func cloth() -> ArrayMesh:
	if _cloth:
		return _cloth
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for side: Array in [[1.0, [0.14, 0.28, 0.40, 0.50, 0.59, 0.67, 0.74, 0.80, 0.86, 0.91, 0.95, 0.98, 1.0]], [0.0, [0.25, 0.5, 0.75, 0.9, 1.0]]]:
		var from := v.size()
		var steps: Array = side[1]
		v.append(Vector3.ZERO)
		uv.append(Vector2.ZERO)
		uv2.append(Vector2(side[0], 0))
		n.append(Vector3.UP * (side[0] * 2.0 - 1.0))
		for q: float in steps:
			for i in FINE + 1:
				var a := TAU * i / FINE
				v.append(Vector3(cos(a) * q * 0.055, 0.007 * side[0], sin(a) * q * 0.055))
				uv.append(Vector2(q, float(i) / FINE))
				uv2.append(Vector2(side[0], 0))
				n.append(Vector3.UP * (side[0] * 2.0 - 1.0))
		for i in FINE:
			idx.append_array([from, from + 1 + i, from + 2 + i] if side[0] > 0.5 else [from, from + 2 + i, from + 1 + i])
			for k in steps.size() - 1:
				var p := from + 1 + k * (FINE + 1) + i
				var o := p + FINE + 1
				idx.append_array([p, o, p + 1, p + 1, o, o + 1] if side[0] > 0.5 else [p, p + 1, o, p + 1, o + 1, o])
	_cloth = _net(v, n, uv, uv2, idx)
	return _cloth


static func dome() -> ArrayMesh:
	if _dome:
		return _dome
	var v := PackedVector3Array([Vector3.UP])
	var idx := PackedInt32Array()
	for k in 5:
		var e := PI * 0.5 * (k + 1) / 5.0
		for i in 18:
			var a := TAU * i / 18.0
			v.append(Vector3(cos(a) * sin(e), cos(e), sin(a) * sin(e)))
	for i in 18:
		idx.append_array([0, 1 + i, 1 + (i + 1) % 18])
		for k in 4:
			var p := 1 + k * 18 + i
			var q := 1 + k * 18 + (i + 1) % 18
			idx.append_array([p, p + 18, q, q, p + 18, q + 18])
	_dome = _net(v, v.duplicate(), PackedVector2Array(), PackedVector2Array(), idx)
	_dome.custom_aabb = AABB(Vector3(-0.06, -0.02, -0.06), Vector3(0.12, 0.05, 0.12))
	return _dome


static func _net(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_NORMAL] = n
	if uv:
		m[Mesh.ARRAY_TEX_UV] = uv
		m[Mesh.ARRAY_TEX_UV2] = uv2
	m[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	return out


# ---------------------------------------------------------------- what it is like

## how far it reaches on average
func broad() -> float:
	var s := 0.0
	for r in rays:
		s += r.x
	return s / RAYS


func area() -> float:
	var s := 0.0
	for i in RAYS:
		s += rays[i].x * rays[(i + 1) % RAYS].x
	return s * 0.5 * sin(TAU / RAYS)


## how set its edge is
func edge() -> float:
	var s := 0.0
	for r in rays:
		s += r.y
	return s / RAYS


func brown() -> float:
	var s := 0.0
	for r in rays:
		s += r.w
	return s / RAYS


## For whoever eats it: below 0.6 its white is still slimy, 0.8 is a set white and a yolk that runs, 1 is firm all through
func doneness() -> float:
	var w := minf(1.0, mid * 0.75 + edge() * 0.25)
	if beaten > 0.5:
		return w + maxf(0.0, firm - 1.0)
	return 0.80 * w + 0.20 * minf(firm, 1.0) * w + maxf(0.0, firm - 1.0) * 0.8


func in_pan_box() -> Array:
	var r := broad()
	var h := maxf(0.0042, tall() * 0.5) if flour > 1.0 else 0.0042
	return [Vector3(r, h, r), Transform3D(Basis(), Vector3(0, h, 0))]


## how thick it is now: what has flour in it rises while it sets
func tall() -> float:
	return high * (1.0 + Batter.LEAVENS * Batter.floury(self) * smoothstep(0.3, 1.0, mid))


## what is in it, grams. What else was stirred in the Morsel knows, as what it has drunk
func mix() -> Dictionary:
	var out := {}
	for x: Array in [["egg_white", white], ["egg_yolk", yolk], ["flour", flour]]:
		if x[1] > 0.01:
			out[x[0]] = x[1]
	return out


## more of it runs in: what Batter.told() says
func pour_in(got: Dictionary) -> void:
	var was := Batter.room(self)
	var new := Batter.room(got)
	var t := new / maxf(was + new, 0.001)
	tone = tone.lerp(got.tone, t)
	plain = lerpf(plain, got.plain, t)
	white += got.white
	yolk += got.yolk
	flour += got.flour
	more += got.more
	mass = (white + yolk + flour + more) * 0.001
	_dirty = true


# ---------------------------------------------------------------- in the pan

## It runs. `down`: which way is down and how steep, seen from the egg. `room`: how far it may reach in each direction
func run(dt: float, down: Vector2, room: PackedFloat32Array) -> void:
	var all := Batter.room(self) if beaten > 0.5 else white
	var goal := all * 1e-6 / (Batter.lies(self) * 0.86) / (1.0 + 0.85 * bound)
	var r0 := sqrt(goal / PI)
	var cake := Batter.floury(self)                           # thick things run round
	var a := area()
	_full = clampf(_full * (1.0 + (goal / maxf(a, 0.0001) - 1.0) * minf(1.0, dt * 3.0)), 0.7, 2.6) if a > goal * 0.55 else _full
	var quick := lerpf(3.2, 10.0, smoothstep(goal * 0.9, goal * 0.3, a))
	for i in RAYS:
		var r := rays[i]
		var way := Vector2.from_angle(TAU * i / RAYS)
		var free := 1.0 - smoothstep(0.12, 0.50, r.y)
		var to := r0 * lerpf(_wild[i], 1.0, cake * 0.72) * _full * (1.0 + clampf(down.dot(way) * 1.9, -0.6, 1.5))
		to = clampf(to, 0.014, room[i] * minf(1.0, 0.80 + 0.17 * _wild[i]) if beaten > 0.5 else room[i])
		r.x += (to - r.x) * (1.0 - exp(-dt * quick * free))
		r.x = minf(r.x, maxf(room[i], 0.012)) if free > 0.0 else r.x
		rays[i] = r
	if cake > 0.5 and area() > goal * 0.5:
		high = lerpf(high, clampf(all * 1e-6 / maxf(area() * 0.86, 0.0001), 0.0012, 0.034), minf(1.0, dt * 8.0))
	else:
		high = clampf(all * 1e-6 / maxf(area() * 0.86, 0.0001), 0.0012, maxf(0.02 if a < goal * 0.3 else 0.0058 + 0.0016 * bound, 0.034 * Batter.floury(self)))
	var loose := 1.0 - smoothstep(0.35, 0.8, mid)
	var most := broad() * 0.34
	yolk_at = (yolk_at + down * dt * 0.10 * loose).limit_length(most)
	_dirty = true


## `h`: how hot the iron is, 0 to 1. `fat`: how well it is greased. `warm`: heat from above too, under a lid. `on`: it touches the iron
func cook(dt: float, h: float, fat: float, warm: float, on: bool) -> void:
	hot = lerpf(hot, smoothstep(0.42, 0.7, h) * (1.0 if on else 0.0) * (1.0 - smoothstep(0.7, 1.3, brown())), minf(1.0, dt * 4.0))
	if not on:
		return
	var k := smoothstep(0.20, 0.58, h) * (1.0 + 0.5 * smoothstep(0.6, 0.9, h))
	var cake := Batter.floury(self)
	var slow := clampf(high / FLAT, 1.0, lerpf(1.4, 5.0, cake))
	if k > 0.0:
		var lace := smoothstep(0.42, 0.78, h) * (0.35 + 0.65 * fat) * dt / 26.0
		for i in RAYS:
			var r := rays[i]
			r.y = minf(1.0, r.y + dt * k / SETS.x * (0.6 + 0.4 * _wild[i]) / slow / lerpf(1.0, 2.2, cake))
			if r.y > 0.75 and not turned:
				r.w = minf(1.0, r.w + lace * _wild[i] * _wild[i] * (1.0 - 0.72 * smoothstep(0.38, 0.62, r.w)))       # golden for a long while, then it burns
			rays[i] = r
		mid = minf(1.0, mid + dt * k / SETS.y / slow * (1.0 + 0.7 * warm) * (1.6 if turned else 1.0))
		firm = minf(2.0, firm + dt * k * (1.0 - 0.6 * cake) * smoothstep(0.2, 0.7, mid) / lerpf(FIRMS.x, FIRMS.y, maxf(warm, 1.0 if turned or broken or beaten > 0.5 else 0.0)))
		var tan_ := smoothstep(0.45, 0.85, h) * smoothstep(0.5, 0.9, edge()) * dt / lerpf(26.0, 11.0, cake)
		if turned:
			top = minf(1.0, top + tan_ * 0.8)
		else:
			under = minf(1.0, under + tan_ * (1.0 - 0.5 * smoothstep(0.4, 0.6, under)))
	_dirty = true


## what it lies in, a moment later it looks like that. `soft_`: 1 in a sauce, 0 on iron
func lies_in(c: Color, soft_: float, dt: float) -> void:
	if absf(soft_ - calm) < 0.01 and (soft_ < 0.01 or below.is_equal_approx(c)):
		return
	calm = move_toward(calm, soft_, dt * 2.0)
	below = below.lerp(c, minf(1.0, dt * 5.0))
	_dirty = true


## opened over a dough: it is as wide there as it gets
func pours_out() -> void:
	var room := PackedFloat32Array()
	room.resize(RAYS)
	room.fill(0.062)
	for i in 60:
		run(0.05, Vector2.ZERO, room)
	wet = false
	landed = true


## In the oven it gets done from all sides at once: how set and how brown it is there. The yolk takes longest
func bakes(set_: float, tan_: float) -> void:
	for i in RAYS:
		var r := rays[i]
		r.y = maxf(r.y, minf(1.0, set_ * (0.9 + 0.2 * _wild[i])))
		r.w = maxf(r.w, tan_ * 0.8 * _wild[i])
		rays[i] = r
	mid = maxf(mid, set_)
	firm = maxf(firm, 0.75 * smoothstep(0.6, 1.0, set_) + maxf(0.0, tan_ - 0.4) * 1.5)
	top = maxf(top, tan_ * 0.35)
	_dirty = true


## in hot water, in a dry pot, in a dish in the oven: wherever no pan looks after it, see Morsels
func set_cooked(done: float) -> void:
	if inside == null or not inside.card.has("pool"):
		bakes(minf(done, 1.0), 0.0)


func set_brown(sides: PackedFloat32Array) -> void:
	if inside == null or not inside.card.has("pool"):
		bakes(0.0, sides[0])


## Its shape in plain corners, for a knife that goes through the pizza it lies on: [places, normals, uv, numbers]. uv.x: 0 white, 1 yolk; uv.y: how brown
func solid() -> Array:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var h := tall()
	var yellow := beaten if beaten > 0.4 else 0.0
	var rings := [[0.0, 1.05], [0.45, 1.05], [0.76, 1.0], [0.90, 0.5], [0.99, 0.28], [1.0, 0.0]]
	for q: Array in rings:
		for i in RAYS:
			var way := Vector2.from_angle(TAU * i / RAYS)
			v.append(Vector3(way.x * rays[i].x * q[0], h * q[1], way.y * rays[i].x * q[0]))
			uv.append(Vector2(yellow, maxf(top * 0.5, rays[i].w * smoothstep(0.6, 1.0, q[0]))))
	v.append(Vector3.ZERO)
	uv.append(Vector2(yellow, under))
	for k in rings.size() - 1:
		for i in RAYS:
			var a := k * RAYS + i
			var b := k * RAYS + (i + 1) % RAYS
			if k > 0:
				idx.append_array([a, a + RAYS, b])
			idx.append_array([b, a + RAYS, b + RAYS])
	var foot := (rings.size() - 1) * RAYS
	for i in RAYS:
		idx.append_array([v.size() - 1, foot + (i + 1) % RAYS, foot + i])
	if beaten < 0.45:
		var out := 1.0 - (1.0 - ran) * (1.0 - ran)
		var r := lerpf(0.0185, 0.031, out) * (yolk / YOLK)
		var tall_ := lerpf(0.0155, 0.0052, out)
		var from := v.size()
		for k in 5:
			for i in 16:
				var w := Vector2.from_angle(TAU * i / 16.0) * cos(PI * 0.5 * k / 5.0) * r + yolk_at
				v.append(Vector3(w.x, h * 0.55 + tall_ * sin(PI * 0.5 * k / 5.0), w.y))
				uv.append(Vector2(1.0, firm * 0.1))
		v.append(Vector3(yolk_at.x, h * 0.55 + tall_, yolk_at.y))
		uv.append(Vector2(1.0, firm * 0.1))
		v.append(Vector3(yolk_at.x, h * 0.55, yolk_at.y))
		uv.append(Vector2(1.0, 0.0))
		for i in 16:
			var j := (i + 1) % 16
			for k in 4:
				idx.append_array([from + k * 16 + i, from + k * 16 + 16 + i, from + k * 16 + j, from + k * 16 + j, from + k * 16 + 16 + i, from + k * 16 + 16 + j])
			idx.append_array([from + 64 + i, v.size() - 2, from + 64 + j, from + i, from + j, v.size() - 1])
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in range(0, idx.size(), 3):
		var f := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		for c in 3:
			n[idx[t + c]] += f
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 1e-16 else Vector3.UP
	return [v, n, uv, idx]


## it has set enough to be lifted
func holds() -> bool:
	return edge() > 0.85 and mid > (0.55 if beaten > 0.5 else 0.50)


## something goes through it, so many metres: white and yolk run into each other
func stir(far: float) -> void:
	if mid > 0.75:
		return
	if firm < 0.7:
		broken = true
	beaten = minf(1.0, beaten + far / 0.55)
	_dirty = true


## stirred and half set: it falls apart into soft lumps
func crumbles() -> bool:
	return beaten > 0.5 and edge() > 0.45 and mid > 0.16


func lands(hard: float) -> void:
	landed = true
	_squash.y += clampf(hard * 9.0, 0.0, 14.0)


func break_yolk() -> void:
	if beaten < 0.5 and firm < 0.7:
		broken = true
	_dirty = true


func set_turned(on: bool) -> void:
	turned = on


## the yolk wobbles. `push`: how it is being shaken, metres a second squared, seen from the egg
func wobble(dt: float, push: Vector3) -> void:
	var stiff := 24.0 + 22.0 * minf(firm, 1.0)
	for i in 2:
		var h := dt * 0.5
		_sway_v += (-_sway * stiff * stiff - _sway_v * (4.5 + 14.0 * firm) - Vector2(push.x, push.z).limit_length(30.0) * 0.55) * h
		_sway += _sway_v * h
		_squash.y += (-_squash.x * stiff * stiff - _squash.y * (5.0 + 14.0 * firm) + clampf(push.y, -30.0, 30.0) * 9.0) * h
		_squash.x += _squash.y * h
	_sway = _sway.limit_length(0.008 * (1.0 - 0.8 * minf(firm, 1.0)))
	_squash.x = clampf(_squash.x, -0.35, 0.8)
	if _sway.length() > 0.00005 or absf(_squash.x) > 0.01:
		_dirty = true


const LIMP := 0.021               # its edge hangs down at most so far, metres
var _hangs := PackedFloat32Array()       # where its edge is going to
var _asked := Transform3D(Basis(), Vector3.INF)

## Out of the pan it is limp: where nothing is under its edge it hangs down, over a bread, a blade or a narrow plate, and in a bowl it leans up
## against the wall. Asked a few times a second, looks only when it lies somewhere else than before
func drape() -> void:
	var at := drawn()
	if at.origin.distance_to(_asked.origin) < 0.002 and at.basis.y.dot(_asked.basis.y) > 0.999 or not is_inside_tree():
		return
	_asked = at
	var space := get_world_3d().direct_space_state
	var up := signf(at.basis.y.y) if absf(at.basis.y.y) > 0.5 else 0.0
	_hangs.resize(RAYS)
	var ask := PhysicsRayQueryParameters3D.new()
	ask.collision_mask = 1 | LAYER | CARRIED
	ask.exclude = [get_rid()]
	var foot := 0.0005 if up > 0.0 else -high                 # turned over it lies on what was its top
	for i in RAYS:
		if up == 0.0:
			_hangs[i] = 0.0
			continue
		var a := TAU * i / RAYS
		var p := at * Vector3(cos(a) * rays[i].x * 0.86, foot * up, sin(a) * rays[i].x * 0.86)
		ask.from = p + Vector3.UP * 0.018
		ask.to = p + Vector3.DOWN * (LIMP + 0.004)
		var hit := space.intersect_ray(ask)
		var deep: float = p.y - hit.position.y - 0.001 if hit else LIMP
		_hangs[i] = clampf(deep, -0.012, LIMP) * up * (1.0 if absf(deep) > 0.0015 else 0.0)
	_limp = 1.0


var _limp := 0.0


func _hang_on(dt: float) -> void:
	_limp -= dt
	for i in RAYS:
		var r := rays[i]
		var side := (_hangs[(i + 1) % RAYS] + _hangs[(i + RAYS - 1) % RAYS] + _hangs[i] * 2.0) * 0.25      # it can't fold sharply
		r.z = lerpf(r.z, side, 1.0 - exp(-dt * 9.0))
		rays[i] = r
	_dirty = true


## back on hot iron it lies flat again
func flat() -> void:
	_asked = Transform3D(Basis(), Vector3.INF)
	if _hangs and Array(_hangs).any(func(d: float) -> bool: return d != 0.0):
		_hangs.fill(0.0)
		_limp = 1.0


## how the fire treats it where it is no pan: in the oven, over embers. A pan does that by itself, see cook()
func look(_done: float, sides: Variant) -> void:
	if wet or Frying.lies_in(self) or sides is Array and sides.is_empty():
		return
	var sum := 0.0
	for b: float in sides:
		sum += b / sides.size()
	if sum > top:
		top = minf(1.0, sum)
		_dirty = true


func eaten_to(share: float) -> void:
	_share = share
	_dirty = true


## how much of it has been eaten
func gone() -> float:
	return _share


func _process(dt: float) -> void:
	if broken and ran < 1.0:
		ran = minf(1.0, ran + dt / lerpf(0.55, 6.0, minf(1.0, firm * 1.5)))
		_dirty = true
	if _limp > 0.0:
		_hang_on(dt)
	if absf(_over - float(turned)) > 0.01:
		_over = move_toward(_over, float(turned), dt * 5.0)
		_dirty = true
	if _dirty and is_visible_in_tree():
		_dirty = false
		_paint()


func _paint() -> void:
	var out := 1.0 - (1.0 - ran) * (1.0 - ran)
	var y := Vector4(lerpf(0.0185, 0.031, out) * (yolk / YOLK), lerpf(0.0155, 0.0052, out), firm, out)
	var veil := smoothstep(0.1, 0.8, firm) * (1.0 if turned else 0.0)
	for m: ShaderMaterial in [skin.material_override, _film.material_override, _ball.material_override]:
		m.set_shader_parameter("ray", rays)
		m.set_shader_parameter("high", tall())
		m.set_shader_parameter("mid", mid)
		m.set_shader_parameter("yolk_at", yolk_at)
		m.set_shader_parameter("yolk", y)
		m.set_shader_parameter("over", _over)
		m.set_shader_parameter("beaten", beaten)
		m.set_shader_parameter("curl", 1.0)
		m.set_shader_parameter("calm", calm)
	var w: ShaderMaterial = skin.material_override
	w.set_shader_parameter("under_brown", under)
	w.set_shader_parameter("top_brown", top)
	w.set_shader_parameter("hot", hot)
	w.set_shader_parameter("gone", _share)
	w.set_shader_parameter("below", below)
	for m: ShaderMaterial in [w, _film.material_override]:
		m.set_shader_parameter("tone", tone)
		m.set_shader_parameter("plain", plain)
	_film.material_override.set_shader_parameter("below", below)
	var b: ShaderMaterial = _ball.material_override
	b.set_shader_parameter("sway", _sway)
	b.set_shader_parameter("squash", _squash.x)
	b.set_shader_parameter("veil", veil)
	b.set_shader_parameter("gone", _share)
	_ball.visible = beaten < 0.45
	_film.visible = mid < 0.9 or edge() < 0.9


# ---------------------------------------------------------------- friends

func pack() -> PackedByteArray:
	return var_to_bytes([white, yolk, rays, mid, firm, under, top, beaten, broken, turned, wet, landed, yolk_at, high, flour, more, tone, plain])


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data)
	if not w is Array or not w.size() in [14, 18] or not w[2] is PackedVector4Array or w[2].size() != RAYS:
		return
	white = w[0]
	yolk = w[1]
	rays = w[2]
	mid = w[3]
	firm = w[4]
	under = w[5]
	top = w[6]
	beaten = w[7]
	broken = w[8]
	ran = 1.0 if broken else 0.0
	turned = w[9]
	wet = w[10]
	landed = w[11]
	yolk_at = w[12]
	high = w[13]
	if w.size() == 18:
		flour = w[14]
		more = w[15]
		tone = w[16]
		plain = w[17]
	_over = float(turned)
	_dirty = true
