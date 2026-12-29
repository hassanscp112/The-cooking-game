class_name Grips
## Finds where and how a hand holds a thing. The answer is the hand's place in the thing's own space,
## so it is the same question for a mouse, a finger and a VR controller.
## Hand space: palm centre is zero, fingers point to -Z, the back of the hand is +Y, a right thumb is at -X.
##
## THE FIST. Nearly everything with a handle is held the same way: a fist that closes right round it. A card says only where the handle is,
##   grips = [{bar = one end, to = the other end, r = half its thickness}]
## and the rest follows: which way the thumb points, how the hand is rolled round the handle and how slanted that lies in it. All three are
## chosen so that the wrist stays straight, every frame anew (Hand._fist), so a job only moves the tool and never thinks about the hand.
## A handle that stands out from its thing (a jug, a pot) says with `back` which way that is, so that no knuckles end up inside the thing.
## The thumb points to the end that works (the blade, the spoon), except where a long tool stands down into a pot: there it may point up.
## A glass or a cup is thin enough for the same fist: {rim, y} up to CUP is held like a thick upright handle.

const CUP := 0.047               # as wide as a fist can close, half
const LEAN := 0.55               # a handle may lie so slanted in the fist, radians, thumb end towards the fingertips
const ROOM := 0.043              # half the width of the fist
const INWARDS := 0.80            # radians, see ahead()

const ELBOWS := 0.9              # so far they go out to the sides when both hands lift a pot by its loops

static var _tips := {}


## the handle of this thing that is nearest to a place, as {bar, to, r, ...}, or {} if there is none a fist closes round
static func handle(card: Dictionary, near: Vector3) -> Dictionary:
	var win := {}
	var least := INF
	if card.has("palm"):                                         # food lies in the open hand
		return win
	for g: Dictionary in card.grips:
		var b := _bar(g)
		if b:
			var d := near.distance_to(Geometry3D.get_closest_point_to_segment(near, b.bar, b.to))
			if d < least:
				least = d
				win = b
	if win and card.grips.any(func(g: Dictionary) -> bool: return g.has("edge") and (card.has("ends") or absf(near.y - float(g.y)) < 0.08) and _far(g, near) < least - 0.05):      # a hand at the edge of a board or a tray isn't at its handle
		return {}
	return win


static func _bar(g: Dictionary) -> Dictionary:
	if g.has("bar"):
		return g
	if g.has("rim") and float(g.rim) <= CUP:                     # a glass: round its middle, never over its foot
		var y := clampf(float(g.y), ROOM * 0.8, maxf(ROOM * 0.8, float(g.y) - ROOM * 0.45))
		return {bar = Vector3(0, y - 0.004, 0), to = Vector3(0, y + 0.004, 0), r = float(g.rim), cup = true}
	return {}


## Which end of the handle the thing's work is at: 1 beyond `to`, -1 beyond `bar`, 0 neither
static func tip(card: Dictionary, g: Dictionary) -> float:
	if g.has("mug") or g.has("loop") or g.has("rail") or g.has("cup") or not card.has("solid"):
		return 0.0
	var key := "%s%v" % [card.get("model", ""), g.bar]
	if not _tips.has(key):
		var u := (g.to - g.bar as Vector3).normalized()
		var mid := (g.bar + g.to as Vector3).dot(u) * 0.5
		var a := ShapeMath.far(card.solid, u) - mid
		var b := ShapeMath.far(card.solid, -u) + mid
		_tips[key] = 0.0 if maxf(a, b) < minf(a, b) * 1.5 else 1.0 if a > b else -1.0
	return _tips[key]


## what it costs to hold a tool with the thumb the wrong way. `t`: where the thumb points, `up` is straight up; `end` as above, seen from the thumb
static func wrong(t: Vector3, end: float, up: Vector3) -> float:
	return 0.0 if end >= 0.0 else 1.6 * (1.0 - smoothstep(0.35, 0.75, t.dot(up)))


## How far a tool is turned round when you carry it and when it works: its working end away from you and a good bit inwards, because a fist
## holds a stick across the arm and not along it. `own`: how it is tilted. The answer is to add to where the cook looks; NAN: this has no such end.
## `flat`: laid down, the thumb points there instead. That is the same, except for what was held with the thumb up, like a pestle: its foot comes to lie outwards
static func ahead(card: Dictionary, use: Transform3D, own: Basis, side: float, flat := false) -> float:
	var g := handle(card, use * Fingers.hollow(0.013))
	var end := tip(card, g) if g else 0.0
	var u := (g.to - g.bar as Vector3).normalized() if g else Vector3.ZERO
	if flat and end != 0.0 and absf(use.basis.x.dot(u)) > 0.5:
		end = -signf(use.basis.x.dot(u)) * side
	var way := own * u * end
	if Vector2(way.x, way.z).length() < 0.25:
		return NAN
	return INWARDS * side - atan2(-way.x, -way.z)


## For a job that moves a tool over something: where the near end of its handle points, along the ground whose normal is `n`. A fist holds a stick across
## the arm, never in line with it, so this is a good way off from `arm` (from the hand to the shoulder), outwards
static func butt(arm: Vector3, n: Vector3, side: float) -> Vector3:
	var flat := arm - n * arm.dot(n)
	return flat.normalized().rotated(n, INWARDS * side) if flat.length() > 0.001 else n.cross(Vector3(0.3, 0.5, 0.8)).normalized()


## how the hand is turned: the thumb points along `t`, the wrist lies towards `w` (at right angles to it), the handle leans in it by `lean`
static func fist(t: Vector3, w: Vector3, lean: float, side: float) -> Basis:
	var y := t.cross(w) * side
	var z := w * cos(lean) - t * sin(lean)
	return Basis(y.cross(z), y, z)


## the whole hand, with the handle's middle `c` in the fist
static func fist_at(t: Vector3, w: Vector3, lean: float, side: float, c: Vector3, r: float) -> Transform3D:
	var b := fist(t, w, lean, side)
	return Transform3D(b, c - b * Fingers.hollow(r))


## A fist round anything round that is no card's handle, in the world: a rim, a pole, a rope, somebody's sleeve. `d` goes from the hand to its elbow
static func round_it(at: Vector3, along: Vector3, r: float, d: Vector3, side: float, thumb := 0.0) -> Transform3D:
	var u := along.normalized()
	var way := 1.0
	if strain(-u, d, Vector3.UP, side) + thumb * 0.4 < strain(u, d, Vector3.UP, side) - thumb * 0.4:      # thumb: 1 it points along `along` already, -1 against it
		way = -1.0
	var w := d - u * d.dot(u)
	if w.length() < 0.1:
		w += u.cross(Vector3(0.3, 0.8, 0.5)) * 0.1
	return fist_at(u * way, w.normalized(), lean_for(u * way, d), side, at, r)


## is this place on a stick of the thing?
static func on_handle(card: Dictionary, p: Vector3) -> bool:
	return card.get("solid", []).any(func(s: Dictionary) -> bool: return s.has("bar") and p.distance_to(Geometry3D.get_closest_point_to_segment(p, s.bar, s.to)) < 0.015)


## how a second hand holds the same handle there
static func beside(card: Dictionary, on: Vector3, side: float, arm: Vector3) -> Transform3D:
	var g := handle(card, on)
	var u := (g.to - g.bar as Vector3).normalized() * 0.005
	return _held({bar = on - u, to = on + u, r = g.r}, tip(card, g), side, on, arm.normalized(), Vector3.UP)


## how slanted the handle lies best when the arm goes off to `d`
static func lean_for(t: Vector3, d: Vector3) -> float:
	return _lean(acos(clampf(t.dot(d), -1.0, 1.0)) - PI / 2)


static func _lean(a: float) -> float:
	return clampf(a * 0.47, -0.15, LEAN)


## How uncomfortable it is, 0 good .. 1 as far as it goes .. more: impossible. `d`: from the wrist to the elbow, `s`: from the elbow to the shoulder
static func strain(t: Vector3, d: Vector3, s: Vector3, side: float) -> float:
	var c := clampf(t.dot(d), -0.999, 0.999)
	var a := acos(c) - PI / 2
	var off := a - _lean(a)                   # what is left for the wrist, sideways
	var cost := off * off * (1.3 if off > 0.0 else 5.0) + pow(maxf(0.0, off - 0.85) / 0.25, 2.0)
	var up := s - d * s.dot(d)
	if up.length_squared() > 0.0001:
		up = up.normalized()
		var tp := (t - d * c) / sqrt(1.0 - c * c)
		var roll := atan2(d.dot(up.cross(tp)), up.dot(tp)) * side - 0.25      # the forearm turns: 0 thumb up, PI/2 palm down, -PI/2 palm up
		cost += pow(maxf(0.0, absf(roll) - 0.9) / 0.75, 2.0) * (1.0 - c * c)       # along the arm there is nothing to turn
	return cost


## `near` is where the hand (or the pointer) touches the thing, `arm` points from there back to the shoulder. Both in the thing's space.
static func best(card: Dictionary, side: float, near: Vector3, arm: Vector3) -> Transform3D:
	var win := {}
	var least := INF
	for g in card.grips:
		var d := _far(g, near)
		if d < least:
			least = d
			win = g
	var b := _bar(win) if not card.has("palm") else {}
	return _held(b, tip(card, b), side, near, arm.normalized(), Vector3.UP) if b else _place(win, side, near, arm, card.has("ends"))


## The same question for picking something up from where it lies: the hand comes from above and the arm stays straight.
## `up` is the way up in the thing's space.
## `keep`: where the thumb points now, if it had better stay there
static func easy(card: Dictionary, side: float, near: Vector3, arm: Vector3, up: Vector3, keep := Vector3.ZERO) -> Transform3D:
	var g := handle(card, near)
	if g.is_empty() or _far_any(card, near) < _far(g, near) - 0.001:
		if not card.has("palm") or not card.grips[0].has("bar"):
			return best(card, side, near, arm)
		g = card.grips[0]
	var a := arm.normalized()
	var u := (g.to - g.bar as Vector3).normalized()
	var over := up - u * up.dot(u)
	if g.has("cup") or g.has("loop") or over.length() < 0.35:                       # it stands: just as it is held
		return _held(g, tip(card, g), side, near, a, up)
	over = over.normalized()
	var end := tip(card, g)
	var least := INF
	var win := Transform3D()
	var c := Geometry3D.get_closest_point_to_segment(near, g.bar, g.to)
	var over_it: bool = g.has("thin") and absf(u.cross(stands_out(g)).dot(up)) > 0.7      # a saw lies flat: a hand may come over its blade too
	for one: float in [1.0, -1.0]:
		var t := u * one
		var w0 := over.cross(t) * side                             # the back of the hand straight up
		for i in 11:
			var w := w0.rotated(t, (i - 5) * PI / 12)
			var y := t.cross(w) * side
			var lean := lean_for(t, a)
			var z := w * cos(lean) - t * sin(lean)
			var cost := pow(z.angle_to(a), 2.0) + 0.9 * (1.0 - y.dot(up))
			cost += 0.0 if over_it else 2.5 * keep_out(g, t, w, side).angle_to(w)          # not from inside the pot
			cost += 0.6 * wrong(t, end * one, up) + (2.5 if t.dot(keep) < -0.3 else 0.0)
			if cost < least:
				least = cost
				win = fist_at(t, w, lean, side, c, float(g.r))
	return win


## A fist where `g` has it, with the thumb along the handle (1) or against it (-1), which way that is, and what it means for `wrong`. `up` is the way up in the thing's space.
## Nothing if there is no plain handle: then there is no choice
static func thumbed(card: Dictionary, g: Transform3D, side: float, arm: Vector3, up: Vector3, one: float) -> Array:
	var on := g * Fingers.hollow(0.013)
	var h := handle(card, on)
	if h.is_empty() or h.has("mug") or h.has("loop") or h.has("cup"):
		return []
	var a := arm.normalized()
	var end := tip(card, h)
	return [_held(h, end, side, on, a, up, one), (h.to - h.bar as Vector3).normalized() * one, end * one]


## held as it is used, with the arm straight behind it
static func _held(g: Dictionary, end: float, side: float, near: Vector3, a: Vector3, up: Vector3, one := 0.0) -> Transform3D:
	var c := Geometry3D.get_closest_point_to_segment(near, g.bar, g.to)
	var u := (g.to - g.bar as Vector3).normalized()
	if g.has("loop"):                                          # with a hand on each side of a pot the elbows are out
		a = (a + stands_out(g) * ELBOWS).normalized()
	var s := up - a * 0.3
	if one == 0.0:
		one = -1.0 if strain(-u, a, s, side) + wrong(-u, -end, up) < strain(u, a, s, side) + wrong(u, end, up) - 0.05 else 1.0
	var t := u * one
	var w := a - t * a.dot(t)
	w = w.normalized() if w.length() > 0.05 else t.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	w = keep_out(g, t, w, side)
	return fist_at(t, w, lean_for(t, a), side, c, float(g.r))


## which way a jug's or a pot's handle stands out
static func stands_out(g: Dictionary) -> Vector3:
	var m: Vector3 = (g.bar + g.to) * 0.5
	return Vector3(m.x, 0, m.z).normalized() if g.has("mug") or g.has("loop") or g.has("rail") else Vector3.ZERO


## Rolled round the handle no further than its thing lets the hand: the arm comes from outside, the fingers go through between the two
static func keep_out(g: Dictionary, t: Vector3, w: Vector3, side: float) -> Vector3:
	var out := stands_out(g)
	if out == Vector3.ZERO:
		return w
	out = (out - t * out.dot(t)).normalized()
	var off := atan2(t.dot(out.cross(w)), out.dot(w)) * side       # 0: the arm goes straight away from it. -PI/2: the back of the hand is outside, PI/2: it would be between handle and jug
	if g.has("rail"):                                              # beside a tray: only fingers fit between handle and wood
		return out.rotated(t, clampf(off, -1.75, 0.35) * side)
	if g.has("loop"):                                              # a pot is lifted from below, its hands lie under the loops with the palms up
		return out.rotated(t, clampf(off, -0.5, 0.6) * side)
	return out.rotated(t, clampf(off, -1.9, 0.5) * side)


static func _far_any(card: Dictionary, near: Vector3) -> float:
	var least := INF
	for g in card.grips:
		least = minf(least, _far(g, near))
	return least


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
	var z := (u * 0.64 + Vector3.UP.cross(u).normalized() * 0.77 * side).normalized()      # a long thing lies across the hand at a slant,
	if z.dot(flat) < 0.0:                                          # and so it lies on the board afterwards: then the knife goes across it as a fist holds it
		z = -z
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


## `asked`: at just that edge, because the other hand is at the one across from it
static func _place(g: Dictionary, s: float, near: Vector3, arm: Vector3, asked := false) -> Transform3D:
	var flat := Vector3(arm.x, 0, arm.z).normalized()
	if flat.is_zero_approx():
		flat = Vector3.BACK
	if g.has("bar"):
		var a: Vector3 = g.bar
		var b: Vector3 = g.to
		var c := Geometry3D.get_closest_point_to_segment(near, a, b)
		var u := (b - a).normalized()
		var back: Vector3 = g.get("back", Vector3.RIGHT)
		if s < 0:
			back.x = -back.x
		var y := (back - u * back.dot(u)).normalized()
		var dg := deg_to_rad(float(g.get("diag", -16.0)))
		var v := y.cross(u)
		var x := -s * cos(dg) * u - sin(dg) * v
		var z := -sin(dg) * u + s * cos(dg) * v
		return _at(Basis(x, y, z), c, Vector3(-0.004 * s, -0.0165 - float(g.r), -0.016))
	if g.has("rim"):
		var free := flat.cross(Vector3.UP * -s)                    # the side of the thing where this arm is comfortable
		var out := Vector3(near.x, 0, near.z)
		out = out.normalized() if out.length() > 0.02 else Vector3.ZERO
		out -= flat * minf(0.0, out.dot(flat))                     # never round to its far side, wherever you point
		out = (free + out * float(g.get("near", 0.45)) + flat * 0.20).normalized()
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
		if m.dot(flat) < -0.35 and not asked:                      # not the far one
			continue
		var d := absf(m.x) * h.x + absf(m.z) * h.y - m.dot(p) - (0.0 if asked else 0.12 * m.dot(flat))
		if d < least:
			least = d
			n = m
	if n.x != 0.0:
		p.x = h.x * n.x
		p.z = clampf(p.z, -h.y + 0.04, h.y - 0.04)
	else:
		p.z = h.y * n.z
		p.x = clampf(p.x, -h.x + 0.04, h.x - 0.04)
	var z := (n + flat * 0.75).normalized()
	return _at(Basis(Vector3.UP.cross(z), Vector3.UP, z), p - n * 0.035, Vector3(0, -0.0185, -0.048))


## Flat under the edge that is nearest: the palm looks up, the fingers point to the middle. The other hold is for lifting it off a table
static func beneath(card: Dictionary, side: float, near: Vector3, arm: Vector3) -> Transform3D:
	var h: Vector2 = card.ends
	var n := Vector3(signf(near.x), 0, 0) if absf(near.x) / h.x > absf(near.z) / h.y else Vector3(0, 0, signf(near.z))
	var c := Vector3(n.x * (card.grips[-1].edge as Vector2).x, 0, clampf(near.z, -0.05, 0.05)) if n.x != 0.0 else Vector3(clampf(near.x, -0.05, 0.05), 0, n.z * h.y)
	var z := (n + Vector3(arm.x, 0, arm.z).normalized() * 0.4).normalized()
	return _at(Basis(Vector3.DOWN.cross(z), Vector3.DOWN, z), c - n * 0.045, Vector3(0, -0.020, -0.030))


## Flat under one of its sides, near the corner towards you, and the arm comes straight from you. `out`: from the middle to that side, `back`: to the end
## that is nearer to you, `arm`: from there to you
static func borne(card: Dictionary, out: Vector3, back: Vector3, arm: Vector3) -> Transform3D:
	var h: Vector2 = card.ends
	var wide := absf(out.x) * h.x + absf(out.z) * h.y
	var z := (arm + out * 0.25).normalized()
	return _at(Basis(Vector3.DOWN.cross(z), Vector3.DOWN, z), out * (wide - 0.050) + back * 0.13, Vector3(0, -0.020, -0.030))


static func _at(b: Basis, c: Vector3, palm_spot: Vector3) -> Transform3D:
	return Transform3D(b, c - b * palm_spot)
