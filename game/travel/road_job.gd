class_name RoadJob
extends EasyJob
## What all jobs of the road have in common (input/jobs/a_travel_*.gd): on a longer way to the place you look where you run, there you look at what the hands
## do, and afterwards straight ahead again. A job says eyes(), eyes_near() and eyes_low() for the place itself.


func _travel() -> Travel:
	var t_ := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t_ if t_ and t_.cart else null


## is it done to get away, or to stay?
func packs_up() -> bool:
	return true


## The sign on the cart says so, see sign.gd
func allowed() -> bool:
	var t_ := _travel()
	return t_ != null and t_.packing == packs_up()


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## what the hands work on
func eyes() -> Vector3:
	return f.cook.head - f.cook.gaze().z


func eyes_near() -> float:
	return 0.70


## the same for something further off, while you stand upright: any nearer and you would bend down to it, any further and you would lean back
func upright() -> float:
	return Vector3(f.cook.place.x, Cook.TALL + f.cook.stride.feet, f.cook.place.y).distance_to(eyes())


## how far you go down on your knees
func eyes_low() -> float:
	return 0.0


## What you keep your eyes on while you run there, or null: then you look where you run. For a way round something big: with your eyes on it you never spin about
func watches() -> Variant:
	return null


## you are still running there
func on_the_way() -> bool:
	var s: Variant = spot()
	return s != null and f.cook.place.distance_to(s) > 1.1


func stands() -> Variant:
	return past_kitchen(super())


## the same way, but round the kitchen when that is in between: you may come from its other side
func past_kitchen(to: Variant) -> Variant:
	var t_ := _travel()
	if to == null or t_ == null or not t_.train.there() or t_.train.rolled():
		return to
	return _round(KitchenComes.NEW, OUTSIDE, to)


const OUTSIDE := Vector2(1.95, 0.92)                            # half of it, so that you can walk 30 cm outside of that


func looks() -> Vector3:
	var way := Vector3(-f.cook.gaze().z.x, 0, -f.cook.gaze().z.z)
	var far_ := _ahead()
	if on:
		if not on_the_way():
			return eyes()
		var it: Variant = watches()
		if it != null:
			return it
		var to: Variant = stands()
		if to != null:
			way = Vector3(to.x - f.cook.place.x, 0, to.y - f.cook.place.y)
	return Vector3(f.cook.place.x, f.cook.head.y - 0.42, f.cook.place.y) + way.normalized() * far_


func _ahead() -> float:
	return 3.0 if on else 1.2


## (as far as looks() is away, or you would bend, or take steps back)
func near() -> float:
	if on and on_the_way() and watches() != null:
		return maxf(0.3, f.cook.head.distance_to(watches()) - 0.05)
	return eyes_near() if on and not on_the_way() else _ahead()


func low() -> float:
	return eyes_low() if on and not on_the_way() else 0.0


# ------------------------------------------------------------ the hands

## you have turned to it: before that no hand goes there, or it would be flung round with you
func faces_it() -> bool:
	var to := flat(eyes()) - f.cook.place
	return to.length() < 0.15 or absf(to.angle_to(-flat(f.cook.facing().z))) < 0.5


var _away := {}                  # hand -> how far it still is from where it should be, metres,
var _goes := {}                  # and whether there is something for it to hold


func _hand(h: Hand) -> Transform3D:
	var to := super(h)
	_away[h.number] = h.shown.origin.distance_to(to.origin)
	_goes[h.number] = h.mood != "rest"
	return to


## both hands have it, or one has it and the other one hangs where it should
func has_it(close := 0.05) -> bool:
	return _goes.values().has(true) and _away.values().all(func(d: float) -> bool: return d < close)


## A long way takes a hand longer than a short one: never faster than one would really reach out. But not without end: a hand that is still being swung round
## with you when it gets all the time in the world only comes to a stop metres away
func calm(usual: float, most := LONGEST) -> float:
	return clampf(_away.values().reduce(func(a: float, b: float) -> float: return maxf(a, b), 0.0) * 0.55, usual, maxf(usual, most))


const LONGEST := 0.42
