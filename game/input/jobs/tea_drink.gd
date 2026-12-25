extends HandJob
## A glass of tea for yourself: look up from the table, keep pressing, and you drink it in sips. The left hand holds the saucer.
## Your friends see in your hood whether it is good. Your own face you don't see.

const UP := 0.36                 # seconds until it is at your mouth
const EACH := 0.95               # and from one sip to the next
const SIP := 13.0                # millilitres
const RIM := Vector2(0.0275, 0.0975)      # of the glass
const WAIST := {grips = [{rim = 0.0235, y = 0.040}]}      # held lower than when it is carried, so that one sees into it
const SAUCER := Vector3(-0.085, -0.170, -0.30)      # before your chest, seen from the eyes

var _t := 0.0
var _sips := 0
var _look := Vector3.ZERO
var _dish := {}
var _hot := false
var _was := Transform3D()        # how it was held before


func title() -> String:
	return "drink"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "glass" or hit and f._near(hit.position) or f._friend(FlatHands.ARM):
		return null
	return held if _tea(held) and _tea(held).amount() > 2.5 else null


func _tea(it: Item) -> Brew:
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	return l.brews.get(it.id) if l and it else null


func begin(on: Item, _at: Vector3) -> void:
	_t = 0.0
	_sips = 0
	_dish = Dish.of(f.cook.kitchen, on)
	_hot = _tea(on).heat > 55.0
	_look = f.cook.head - f.cook.gaze().z * 0.5
	var h := f.hand()
	_was = h.use
	var arm := Basis(Vector3.UP, f.cook.yaw).inverse() * (f.cook.shoulder(h.side) - _mouth())
	f.cook.kitchen.shift(h, Grips.best(WAIST, h.side, Vector3(0, WAIST.grips[0].y, 0), arm), 0.26)


func _mouth() -> Vector3:
	return Transform3D(f.cook.gaze(), f.cook.head) * Vector3(0.0, -0.074, -0.105)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	var see := f.cook.facing()
	var level := Basis(Vector3.UP, f.cook.yaw)
	var b := _tea(it)
	if b == null:
		return Transform3D(level, it.global_position)
	var l := f.cook.kitchen.get_node("Liquids") as Liquids
	l.calm(it, 0.25)                                         # it goes into you and not beside the glass
	var c := fposmod(_t - UP, EACH) / EACH
	var most := 0.0
	if _t > UP * 0.6:                                        # until the tea is at the rim, and back a little after every sip
		most = _tip_for(Hollow.of(it), maxf(b.amount() - 1.0, 0.0))
		if _t > UP:
			most -= 0.24 * smoothstep(0.55, 0.80, c) * (1.0 - smoothstep(0.88, 1.0, c))
	if _t > UP + EACH * (_sips + 0.30) and b.amount() > 0.2:
		_sips += 1
		l._send(it.id, -2, b.take(minf(SIP if b.amount() > SIP * 1.4 else b.amount(), b.amount())), b.heat)
		Sfx.play("slurp" if _hot else "gulp", f.cook.head, 0.42, 1.0 + 0.05 * (_sips % 3))
		if _hot and _sips == 1:
			l.puff(f.cook.head - f.cook.gaze().z * 0.42 + Vector3.DOWN * 0.10, 0.05, 0.7, 1.6)
		f.done["drink"] = true
	var back := Basis(see.x, clampf(most, 0.0, 1.45))
	return Transform3D(back * level, _mouth() - back * (see.z * RIM.x + Vector3.UP * RIM.y))


static func _tip_for(h: Hollow, ml: float) -> float:
	var a := 0.0
	var b := 1.45
	for i in 8:
		var m := (a + b) * 0.5
		if h.keeps(m) > ml:
			a = m
		else:
			b = m
	return (a + b) * 0.5


## the left palm under the saucer. tea/glass_look.gd lays the saucer there, for everybody
func left(_dt: float) -> Variant:
	var see := f.cook.facing()
	f.other().mood = "steady"
	var way := see * Vector3(0.62, 0, -0.78)
	var b := Basis(Vector3.DOWN.cross(-way), Vector3.DOWN, -way)
	return Transform3D(b, f.cook.head + see * SAUCER - b * Hand.PALM)


## the head goes back a little with the glass
func work_at() -> Vector3:
	return _look + Vector3.UP * 0.10 * smoothstep(UP, UP + 2.0, _t)


func near() -> float:
	return 0.5


func end(_moved: float, _seconds: float) -> void:
	var it := f.hand().held
	if it == null:
		return
	f.cook.kitchen.shift(f.hand(), _was, 0.30)
	if _sips == 0:
		return
	var t := Tasting.at(f.cook.kitchen)
	if t:
		t.tell(it, f.cook, face_for(_dish))


static func face_for(d: Dictionary) -> String:
	if d.get("what", "") != "tea" or float(d.get("strange", 0.0)) > 0.2:
		return "unsure"
	if float(d.get("harsh", 0.0)) > 0.30:
		return "bitter"
	if float(d.get("strength", 0.0)) < 0.18:
		return "bland"
	return "delighted" if float((d.get("taste", {}) as Dictionary).get("sweet", 0.0)) > 0.8 else "pleased"
