class_name EasyJob
extends HandJob
## Everything that is not cooking: the camp, the first fire, the carts, the horses. Hassan, 2026-12-30: "make the camp set up and campfire and horse
## riding more easy and gamified, only the cooking part needs to be deeply immersive". So all of it is done in one way:
##   look at it, and a ring comes up round the point you aim with, with a word or two under it
##   hold the button: you walk there by yourself, the hands do it, quickly but so that one sees it, and the ring fills up, knock by knock
##   let go: it stays as far as it is. A short press goes on until the next knock
##   a friend who does the same makes it faster
## Nothing begins without you, and nothing flies. No hold takes longer than about 5 seconds.
##
## A file of its own in input/jobs/ says: word, means, spot, part, knocks, why_not, works, holds. It is done with two empty hands, or, with laden(),
## with something that both hold. What it does is told to everybody by whoever owns the thing: part() reads it there, so all see the same ring.
## The ring itself is drawn by ui/hud.gd.

const PRESS := 0.30              # shorter is a short press
const REACH_IT := 0.26           # seconds until the hands are there
const LET_GO := 0.22             # and until they are back from it

var t := 0.0                     # seconds since the button went down
var on := false                  # still at it
var over := 0.0                  # seconds since the hands let go
var at_it := false               # you stand there, and it goes on
var _to := INF                   # a short press: go on until part() is here
var _began := 0.0                # part() when it began
var _much := 0.0                 # what works() has not told yet
var _told := 0.0
var _back := false               # the hands still put something back
var _was := [Transform3D(), Transform3D()]


# ------------------------------------------------------------ what a job says about itself. All but works() and holds() are asked in the endless game, too

## two or three words under the ring, like "Raise the roof"
func word() -> String:
	return ""


## the ring comes in so many pieces, one for each knock. 1: it fills evenly
func knocks() -> int:
	return 1


## how far it is, for everybody, 0..1
func part() -> float:
	return 0.0


## It can't go on right now, and why, in a few words ("The horses aren't ready"). The ring is grey then. "": it can
func why_not() -> String:
	return ""


## Does the player mean this, looking there with empty hands? `hit` may be empty: then only f.cook.head and f.cook.gaze() say where. Is only asked on a journey
func means(_hit: Dictionary) -> bool:
	return false


## Or, with something in both hands: is this the thing for it?
func laden(_held: Item, _hit: Dictionary) -> bool:
	return false


## The thing for laden() is in one hand, and the other one is empty and does the work
func one() -> bool:
	return false


## Seconds in which the hands still put something back after it is over; leaves() says where they are then, and gone() that it is done
func after() -> float:
	return 0.0


func leaves(_h: Hand, _k: float) -> Variant:
	return null


func gone() -> void:
	pass


## where you stand for it (x and z in the world), or null: right where you are
func spot() -> Variant:
	return null


## do you stand there?
func there() -> bool:
	var s: Variant = spot()
	return s == null or f.cook.place.distance_to(s) < (0.45 if at_it else 0.22)


## May it be done at all now? Is asked before it shows, and all the time while it goes on: as soon as it may not, it stops
func allowed() -> bool:
	return true


## This loose thing belongs to the job itself. Everything else that you point at you mean, even if it lies inside an outline, or before a line that means() looks for
func its_own(it: Item) -> bool:
	return it is RoofPart


## you are taken there from so far away, metres
func far() -> float:
	return 4.5


## Something big between you and that place, which you walk round: [its place in the world, half of it along its x and z], or []
func in_between() -> Array:
	return []


## the button went down
func starts() -> void:
	pass


## You stand there and hold: do it. Told to everybody with tell(), or as you like
func works(_dt: float) -> void:
	pass


## it is over: done, let go, or walked away
func stops() -> void:
	pass


## where this hand is while it goes on, in the world (mostly h.clasp(place, along, thickness)), or null: it hangs down
func holds(_h: Hand) -> Variant:
	return null


## where what you hold in both hands is, for laden()
func thing(_dt: float) -> Transform3D:
	return f.hand().held.global_transform


## where you look
func looks() -> Vector3:
	return f.cook.head - f.cook.gaze().z


## what else the ring shows: `beat` 1..0, a second ring that closes round it, for a stroke in time
func also() -> Dictionary:
	return {}


# ------------------------------------------------------------ helpers

## So much more is done. Gives back what is to be told now, 0: nothing yet. All goes to the others in bits, not in every picture. `left`: so much is still
## to do, the last bit is told at once
func tell(more: float, dt: float, left := 1.0 - part()) -> float:
	_much += more
	_told += dt
	if _much <= 0.0 or _told < 0.07 and _much < left:
		return 0.0
	var m := _much
	_much = 0.0
	_told = 0.0
	return m


## How near this line comes to where you look, metres: for what is thinner than one can aim, too far away to be hit, or has no body
func off(a: Vector3, b: Vector3) -> float:
	var from := f.cook.camera.project_ray_origin(f.at)
	var p := Geometry3D.get_closest_points_between_segments(from, from + f.cook.camera.project_ray_normal(f.at) * 7.0, a, b)
	return p[0].distance_to(p[1])


## the ring, for the picture: see Hud.ring()
func ring() -> Dictionary:
	var no := why_not()
	var r := {what = title() + word(), word = no if no else word(), part = clampf(part(), 0.0, 1.0), knocks = maxi(1, knocks()), grey = no != "", busy = f.state == FlatHands.WORK}
	r.merge(also())
	return r


# ------------------------------------------------------------ and how all of them are done

func title() -> String:
	return "hold"


func either() -> bool:
	return true


func before(_it: Item) -> bool:
	return true


func walks() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or f.cook.sits.is_valid() or not allowed():
		return false
	if held:
		return f.other().held == (null if one() else held) and laden(held, hit) and part() < 1.0 and _near_enough()
	return f.other().held == null and not _a_thing(hit) and means(hit) and part() < 1.0 and _near_enough()


## With empty hands you point at something one can take: then that is what you want. A cutting board that lies over the hook for the cauldron was taken for the hook
## (Hassan, 2027-01-01: "I need to exactly aim at the cutting board so I don't unpack")
func _a_thing(hit: Dictionary) -> bool:
	var it: Variant = hit.get("collider")
	return it is Pantry.Crate or it is Item and not its_own(it)


func _near_enough() -> bool:
	var s: Variant = spot()
	return s == null or f.cook.place.distance_to(s) < far()


func begin(_it: Item, _p: Vector3) -> void:
	t = 0.0
	over = 0.0
	at_it = false
	_much = 0.0
	_told = 0.0
	_to = INF
	_began = part()
	on = why_not() == ""
	for h: Hand in [f.hand(), f.other()]:
		_was[h.number] = h.aim
	if on:
		starts()


func _stop() -> void:
	if on:
		on = false
		at_it = false
		over = 0.0
		_back = after() > 0.0
		stops()


## it is done, and the hands are back: whoever still holds the button looks around again
func lost() -> bool:
	return not on and over > after() + LET_GO and t > 0.1


func frame(dt: float, _drag: Vector2) -> Transform3D:
	t += dt
	if on and (part() >= 1.0 or not allowed() or why_not() != "" or part() >= _to - 0.0001 or _to < INF and t > 6.0):
		_stop()
	if not on:
		over += dt
		if _back and over >= after():
			_back = false
			gone()
	else:
		at_it = t > REACH_IT and there()
		if at_it:
			works(dt)
	if f.hand().held:
		return thing(dt)
	return _hand(f.hand())


func left(_dt: float) -> Variant:
	return [_hand(f.other()), pace()]


func _hand(h: Hand) -> Transform3D:
	var g: Variant = holds(h) if on else null
	if g != null:
		_was[h.number] = h.aim
		return g
	if not on and over < after():
		var l: Variant = leaves(h, over / after())
		if l != null:
			_was[h.number] = h.aim
			return l
	if on or over > after() + LET_GO:
		h.push = 0.0
		h.mood = "rest"
		return f.cook.rest_place(h.number)
	h.push = 0.0                                             # an open hand goes straight back from what it held, before it hangs down again
	h.mood = "busy"
	var w: Transform3D = _was[h.number]
	return Transform3D(w.basis, w.origin + w.basis.y.normalized() * 0.11 * smoothstep(0.0, LET_GO, over - after()))


func pace() -> float:
	return lerpf(0.20, 0.05, smoothstep(0.12, 0.40, t))


func stands() -> Variant:
	var s: Variant = spot() if on else null
	return s if s == null or in_between().is_empty() else _round(in_between()[0], in_between()[1], s)


## the next corner on the way there, or the place itself
func _round(box: Transform3D, half: Vector2, to: Vector2) -> Vector2:
	var inv := box.affine_inverse()
	var a := inv * Vector3(f.cook.place.x, box.origin.y, f.cook.place.y)
	var b := inv * Vector3(to.x, box.origin.y, to.y)
	var me := Vector2(a.x, a.z)
	var goal := Vector2(b.x, b.z)
	var wide := half + Vector2(0.30, 0.30)
	if not _through(me, goal, wide):
		return to
	var best := goal
	var least := INF
	for k in 4:                                              # by way of one corner, or of two
		var c := (half + Vector2(0.45, 0.45)) * Vector2(1.0 if k % 2 else -1.0, 1.0 if k > 1 else -1.0)
		if _through(me, c, wide):
			continue
		var far := me.distance_to(c) + c.distance_to(goal) + (3.0 if _through(c, goal, wide) else 0.0)
		if far < least and me.distance_to(c) > 0.12:
			least = far
			best = c
	var w := box * Vector3(best.x, 0, best.y)
	return Vector2(w.x, w.z)


## nothing stands there
func _free(p: Vector2) -> bool:
	return f.cook.kitchen.way_for(p, p, 0.0).distance_to(p) < 0.03


## The place `far` from this middle that you stand at for something in this direction: right behind it, or, if something stands there, a little to one side.
## `most`: no further to the side than this, radians
func _stand_by(mid: Vector2, dir: Vector2, far: float, most := 0.66) -> Vector2:
	for i in 21:
		var p := mid + dir.rotated(most * ceilf(i / 2.0) / 10.0 * (1.0 if i % 2 else -1.0)) * far
		if _free(p):
			return p
	return mid + dir * far


## How far one turns round this middle to get there, radians: the shorter way, or the other one if something stands in it
func _turns(mid: Vector2, far: float, to: Vector2) -> float:
	var me := f.cook.place - mid
	var a := me.angle_to(to - mid)
	for turn: float in [a, a - signf(a) * TAU]:
		if _open(mid, far, me.normalized(), turn):
			return turn
	return a


func _open(mid: Vector2, far: float, out: Vector2, turn: float) -> bool:
	return range(1, 9).all(func(i: int) -> bool: return _free(mid + out.rotated(turn * i / 9.0) * far))


## The next step to there, not across this middle but round it
func _about(mid: Vector2, far: float, to: Vector2) -> Vector2:
	if absf((f.cook.place - mid).angle_to(to - mid)) < 0.40 or Geometry2D.get_closest_point_to_segment(mid, f.cook.place, to).distance_to(mid) > far * 0.86:
		return to
	return mid + (f.cook.place - mid).normalized().rotated(clampf(_turns(mid, far, to), -0.45, 0.45)) * far


static func _through(a: Vector2, b: Vector2, half: Vector2) -> bool:
	for i in range(1, 16):                                   # (not where it begins: one may stand close to it)
		var p := a.lerp(b, i / 16.0)
		if absf(p.x) < half.x and absf(p.y) < half.y:
			return true
	return false


func work_at() -> Vector3:
	return looks()


func sure() -> bool:
	return true


func knows_its_way() -> bool:
	return true


func end(_moved: float, seconds: float) -> void:
	if on and seconds < PRESS:
		_to = minf(1.0, (floorf(_began * knocks() + 0.001) + 1.0) / knocks()) if knocks() > 1 else minf(1.0, _began + 0.25)
	else:
		_stop()


func busy() -> bool:
	return on or over < after() + LET_GO


func forget() -> void:
	_stop()
	if _back:                                                # no time left for that
		_back = false
		gone()
	for h: Hand in [f.hand(), f.other()]:
		if h.held == null:
			h.push = 0.0
