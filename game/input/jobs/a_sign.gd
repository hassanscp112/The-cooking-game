extends RoadJob
## The sign at the front of the open cart is turned over: ROAD, and from now on one can pack; CAMP, and one can set up. Turn it back, and that is over. Nothing of
## all that shows or begins without it. It changes nothing else: nobody leaves and no horse comes before somebody really packs. See travel/sign.gd

const LONG := 0.42               # seconds until it falls over
const STANDS := 0.66             # so far before it you stand

var _here := 0.0
var _road := false               # what it will say
var _did := false


func word() -> String:
	var t_ := _travel()
	if t_ == null:
		return ""
	return ("Pack up the camp" if _road else "Set up the camp" if t_.something_away() else "Stay here") if on or _did else "Pack up the camp" if not t_.packing else "Set up the camp" if t_.something_away() else "Stay here"


func far() -> float:
	return 2.0


func part() -> float:
	return 1.0 if _did else minf(0.95, _here / LONG) if on else 0.0


func why_not() -> String:
	var t_ := _travel()
	return "" if t_ == null or on or _did else t_.sign_waits()


func means(hit: Dictionary) -> bool:
	_did = false
	var t_ := _travel()
	return t_ != null and not Travel.moving and t_.gait == 0 and t_.board != null and not hit.is_empty() and hit.collider == t_.board.body


func allowed() -> bool:
	return true


func starts() -> void:
	_here = 0.0
	_did = false
	_road = not _travel().packing


func works(dt: float) -> void:
	var t_ := _travel()
	if t_.packing == _road:                                   # it is over, or a friend was quicker
		_did = true
		return
	if _here > 0.0 or has_it():
		_here += dt
		t_.board.lifted(smoothstep(0.0, LONG, _here))
	if _here >= LONG:
		_here = LONG
		t_.act("sign", [_road])
		f.done["sign"] = true
		Sfx.buzz(30)


func stops() -> void:
	if _travel():
		_travel().board.falls()


func holds(h: Hand) -> Variant:
	var t_ := _travel()
	if t_ == null or h != f.hand() or not at_it or not faces_it():
		return null
	return h.clasp(t_.board.edge().origin, t_.cart.global_basis.x.normalized(), 0.014)


func pace() -> float:
	return calm(lerpf(0.16, 0.03, smoothstep(0.0, 0.12, _here)))


func spot() -> Variant:
	var t_ := _travel()
	return null if t_ == null else flat(t_.cart.global_transform * (CampSign.AT + Vector3(0, 0, -STANDS)))


func eyes() -> Vector3:
	var t_ := _travel()
	return super() if t_ == null else t_.board.global_position


func eyes_near() -> float:
	return 0.66
