extends EasyJob
## The cloth roof goes onto the open cart. It is brought folded together: four hoops, side by side, and the cloth on them. With it in both hands look at the
## cart and hold the button: you lift it over the end of the cart that is nearer, set it down there, and go along the cart with it. Hoop after hoop drops into
## its place with a knock, and the cloth opens behind them. Let go, and it stays as far as it is: from then on anybody can take hold of it, from either
## side, and two are twice as fast. See journey/roof.gd

const UP := 0.36                 # seconds until it is high enough,
const OVER := 0.66               # over its place,
const DOWN := 0.94               # and down
const EYES := 0.46               # metres
const BEHIND := 0.16             # so far behind the first hoop you walk
const STAND := 0.80              # and so far from the cart's side
const AHEAD := 1.46              # so high is the hand at the first hoop: you see it,
const AFTER := 1.32              # and the other one

var _j: Journey
var _s := 0.0
var _side := 1.0                 # you stand at the road's side: 1, at the camp's: -1
var _end := -1.0                 # the end of the cart where it begins
var _from := Transform3D()
var _lies := Transform3D()
var _put := false


func word() -> String:
	return "Open the roof"


func knocks() -> int:
	return 4


func _journey() -> Journey:
	return f.cook.kitchen.get_node("Journey") as Journey


func part() -> float:
	var j := _journey()
	return 1.0 if j.covered() else JourneyRoof.part(j.pulled, j.hung) if j.hooped() else 0.0


func laden(held: Item, hit: Dictionary) -> bool:
	return held is RoofPart and held.hoop() and not hit.is_empty() and _journey().roof_gap(held, hit.position) == JourneyRoof.HOOD


func means(hit: Dictionary) -> bool:
	var j := _journey()
	if not j.hooped() or j.rolls() or j._roof == null:
		return false
	if not hit.is_empty() and hit.collider is Node and (hit.collider as Node).has_meta("cover"):
		return true
	for s: float in [-1.0, 1.0]:
		var foot := j._roof.trail() + Vector3(0, 0, s * JourneyRoof.FOOT)
		if off(foot, foot + Vector3.UP * 1.1) < 0.40:
			return true
	return false


func far() -> float:
	return 5.0


func starts() -> void:
	_j = _journey()
	_s = 0.0
	_put = _j.hooped()
	_side = 1.0 if f.cook.place.y > JourneyRoof.PARKED.z else -1.0
	_end = -1.0 if f.cook.place.x < JourneyRoof.PARKED.x else 1.0
	if not _put:
		_lies = JourneyRoof.place(JourneyRoof.HOOD, _end)
		if (f.hand().held as RoofPart).turned_to(f.hand().use) != _side:      # the legs you have come down on your side, and no arm goes across the others
			_lies.basis = Basis(Vector3.UP, PI)


func spot() -> Variant:
	var j := _journey()
	var side := _side if on else (1.0 if f.cook.place.y > JourneyRoof.PARKED.z else -1.0)
	var x: float
	if on and not _put:
		x = _lies.origin.x + _end * 0.06
	elif j.hooped() and j._roof:
		x = j._roof.lead().x + j.hung * BEHIND
	else:
		x = JourneyRoof.place(JourneyRoof.HOOD, -1.0 if f.cook.place.x < JourneyRoof.PARKED.x else 1.0).origin.x
	return Vector2(x, JourneyRoof.PARKED.z + side * (OpenCart.HALF.y + STAND + (0.10 if on and not _put else 0.0)))


## from the other end of the cart you go along it, and not through it
func in_between() -> Array:
	return [Transform3D(Basis(), JourneyRoof.PARKED), OpenCart.HALF] if f.cook.place.distance_to(spot()) > 0.8 else []


func works(dt: float) -> void:
	if not _put:
		if _s <= 0.0:
			_from = f.hand().held.global_transform
		_s += dt
		_j.aim(JourneyRoof.HOOD, false)
		if _s >= DOWN + 0.04:
			_put = true
			_s = 0.0
			_j.put(f.hand().held.id, JourneyRoof.HOOD, _end)
			f._bare = true                                       # from here on it is work for empty hands
		return
	_s += dt
	if not _j.hooped():
		if _s > 2.0 or _j.covered():                             # (whoever decides that has not answered)
			_stop()
		return
	var m := tell(dt / JourneyRoof.TAKES, dt, 1.0 - _j.pulled)
	if m > 0.0:
		_j.act("cover", [m])


## up over the end of the cart, and down onto it. Its far legs go high over everything that lies there: it leans back round your hands
func thing(dt: float) -> Transform3D:
	var it := f.hand().held as RoofPart
	if not on or not at_it and _s <= 0.0:
		return it.carried(f.cook, f.hand(), dt)
	if _put:
		return _lies
	var a := smoothstep(0.0, UP, _s)
	var b := smoothstep(UP * 0.5, OVER, _s)
	var c := smoothstep(OVER * 0.92, DOWN, _s)
	var q := _from.basis.get_rotation_quaternion().slerp(_lies.basis.get_rotation_quaternion(), smoothstep(0.0, OVER, _s))
	var o := _from.origin.lerp(_lies.origin, b)
	o.y = lerpf(lerpf(_from.origin.y, _lies.origin.y + 0.16, a), _lies.origin.y, c)
	var t := Transform3D(Basis(q), o)
	var s := it.turned_to(f.hand().use)
	var grip := t * RoofPart._leg(s, RoofPart.LOW)
	var lean := Basis(Vector3.RIGHT, 0.30 * a * (1.0 - c) * _side)
	t = Transform3D(lean * t.basis, grip + lean * (t.origin - grip))
	var ahead := (f.cook.head.z - (t * RoofPart._leg(s, RoofPart.HIGH)).z) * _side
	t.origin.z -= maxf(0.0, EYES - ahead) * _side * (1.0 - c)       # and never so near that your own arm hides everything
	return t


## one hand at the first hoop, higher, the other one at the last of those that still go along
func holds(h: Hand) -> Variant:
	if not _put or not _j.hooped() or _j._roof == null:
		return null
	var way := -_j.hung                                      # 1: towards +x
	var ahead := h.side * _side * way > 0.0                   # is this the hand on the side where you go?
	var p := _j._roof.lead() if ahead else _j._roof.trail()
	var high := (AHEAD if ahead else AFTER) - p.y
	p += RoofPart._leg(_side, high)
	return h.clasp(p, Vector3.UP, JourneyRoof.THICK)


func looks() -> Vector3:
	if not _put:
		return _lies.origin + Vector3(0, 0.62, _side * 0.5)
	var x: float = _j._roof.lead().x if _j._roof else _lies.origin.x
	return Vector3(x + _j.hung * 0.16, 1.60, JourneyRoof.PARKED.z)


func near() -> float:
	return 0.80


func pace() -> float:
	return 0.05 if _put and at_it and t > 0.4 and _s > 0.15 else 0.12
