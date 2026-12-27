class_name PotFlip
extends RefCounted
## The big tray lies upside down on a pot, and both are turned over together. While that goes on nobody holds them: this says where they are,
## on every player's PC, and only the few numbers in here travel.

const TOP := 0.34                # metres it can be lifted
const ASIDE := 0.40              # and how far to the right of the turning cook it is then

var pot := 0
var tray := 0
var base := Transform3D()        # where the pot stood, upright
var axis := Vector3.RIGHT        # it turns about this line through its middle: the turning cook's right
var high := 0.145                # the pot's rim over its zero
var goal := 0.0                  # radians it should be turned
var a := 0.0                     # and is
var v := 0.0
var turned := false              # it has been all the way round: the pot stands on its head, what was in it is on the tray
var up := 0.0                    # metres the pot has been lifted off the tray
var goal_up := 0.0
var fast := 0.0                  # the fastest it was lifted, metres a second
var who := 0                     # who has their hands on it, 0 nobody
var heard := 9.0                 # seconds since they said so
var helper := 0                  # a second one who holds the other side: then it comes off straight, even in a hurry
var helped := 9.0                # seconds since they said so
var knocks := 0
var opened := false              # what was in the pot has been seen, and does what it does
var shake := 0.0


func middle() -> Vector3:
	return base.origin + Vector3.UP * high * 0.5


## once it is well clear of the food the pot goes to the side while it is still lifted, so nothing hides what was under it
func aside() -> float:
	return ASIDE * smoothstep(0.17, TOP, up) if turned else 0.0


## the pot, and the tray on it
func places() -> Array[Transform3D]:
	var turn := Basis(axis, a)
	var lift := 0.215 * sin(clampf(a, 0.0, PI)) + 0.0075 * smoothstep(2.8, PI, a)
	var c := middle() + Vector3.UP * lift
	var p := Transform3D(turn * base.basis, c + turn * (base.origin - middle()))
	var b := turn * Basis(axis, PI).inverse() * base.basis
	var t := Transform3D(b, c + turn * Vector3(0, high * 0.5 + 0.0055, 0))
	p.origin += Vector3.UP * (up + shake) - axis * aside()
	return [p, t]


func frame(dt: float) -> void:
	heard += dt
	if heard > 1.5:
		who = 0
	helped += dt
	if helped > 0.8:
		helper = 0
	if turned:
		up = lerpf(up, goal_up, 1.0 - exp(-dt * 22.0)) if who else maxf(0.0, up - dt * 0.5)
		if who == 0:
			goal_up = up
		shake = lerpf(shake, 0.0, 1.0 - exp(-dt * 18.0))
		return
	if a > 1.85 or who == 0:                                 # past the middle the weight takes over, before it the weight takes it back
		var pull := 16.0 * (1.0 if a > PI / 2.0 else -1.0) * maxf(absf(cos(a)), 0.25)
		v = clampf(v + pull * dt, -5.0, 6.5)
		a = clampf(a + v * dt, 0.0, PI)
		goal = a
	else:
		var was := a
		a = lerpf(a, goal, 1.0 - exp(-dt * 14.0))
		a = clampf(a, was - 7.0 * dt, was + 7.0 * dt)
		v = (a - was) / maxf(dt, 0.001)


func pack() -> Array:
	return [pot, tray, base, axis, high, a, turned, up, opened]


static func from(w: Array) -> PotFlip:
	var o := PotFlip.new()
	o.pot = w[0]
	o.tray = w[1]
	o.base = w[2]
	o.axis = w[3]
	o.high = w[4]
	o.a = w[5]
	o.goal = o.a
	o.turned = w[6]
	o.up = w[7]
	o.goal_up = o.up
	o.opened = w[8]
	return o
