extends HandJob
## Half a lemon, or any piece of one, squeezed over whatever you point at: a fish, a pot, a plate. Keep pressing and it runs, let go and it
## stops; move and the juice goes along. It works where one can strew (strew/strew.gd), so the taste goes the same ways. A whole lemon has to be cut first.

const HIGH := 0.15
const A_SECOND := 5.5            # grams. Over a whole pot of soup twice that, as with salt

var _on: Item
var _start := Vector3.ZERO
var _went := 0.0                 # so far the pointer has moved
var _off := Vector2.ZERO
var _room := 0.0
var _t := 0.0
var _press := 0.0
var _due := 0.0
var _fast := 1.0
var _done := false


func title() -> String:
	return "squeeze"


func motion() -> String:
	return "side"


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


func fits(held: Item, hit: Dictionary) -> Item:
	var l := held as Food
	if l == null or l.kind != "lemon" or l.lump == Foods.whole(l.kind) or hit.is_empty() or _sea() == null or _sea().juice(l) <= 0.0:
		return null
	var k := f.cook.kitchen
	var it: Item = hit.collider as Item
	if it == null or it == held:
		return null
	if not Garnish.is_tray(it):
		if Strew.welcome(k, it, {dry = "lemon"}) and not (it is Food and it.kind == "lemon"):
			return it
		it = k.vessel_at(hit.position, held)
		return it if it and Strew.welcome(k, it, {dry = "lemon"}) else null
	return null


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_t = 0.0
	_press = 0.0
	_off = Vector2.ZERO
	_went = 0.0
	_done = false
	_start = at
	_room = 0.20
	var soups := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	_fast = 2.0 if soups and soups.brews.has(on.id) and soups.brews[on.id].amount() > 1500.0 else 1.0
	if on.is_vessel() and Hollow.of(on):
		_start = Vector3(on.global_position.x, on.global_transform.origin.y + Hollow.of(on).brim.y, on.global_position.z)
		_room = maxf(0.0, Hollow.of(on).brim.x - 0.03)


func work_at() -> Vector3:
	return _start + f.cook.facing() * Vector3(_off.x, 0, _off.y) * 0.4 + Vector3.UP * 0.03


func near() -> float:
	return 0.46


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as Food
	if it == null or not is_instance_valid(_on):
		return f.hand().aim
	_went += drag.length()
	var under: Variant = under_finger(Plane(Vector3.UP, _start)) if _went > 0.02 else null
	if under:
		var o: Vector3 = f.cook.facing().inverse() * (under - _start)
		_off = _off.lerp(Vector2(o.x, o.z), 1.0 - exp(-14.0 * dt)).limit_length(_room)
	else:
		_off = (_off + drag * 0.55).limit_length(_room)
	var on := _start + f.cook.facing() * Vector3(_off.x, 0, _off.y)
	var going := _t > 0.22 and not (_done and _t > 0.7)
	_press = move_toward(_press, (0.72 + 0.28 * sin(_t * 7.0)) if going else 0.0, dt * 6.0)
	f.hand().mood = "squeeze"
	f.hand().push = _press
	if going and _press > 0.45:
		_due += dt * A_SECOND * _fast * _press
		if _due > 0.45:
			_sea().squeeze(it, _on, on, _due)
			_due = 0.0
			Sfx.buzz(5)
	# its cut face looks down
	var face := cut_face(it)
	var g: Vector3 = it.global_basis.orthonormalized() * face
	var b := Basis(Quaternion(g, (Vector3.DOWN + f.cook.facing() * Vector3(-0.85, 0, -0.25)).normalized())) * it.global_basis.orthonormalized()
	return Transform3D(b, on + f.cook.facing() * Vector3(0.070, 0, 0.018) + Vector3.UP * (HIGH - 0.012 * _press + 0.004 * sin(_t * 23.0) * _press) - b * it.heart())


## the biggest cut face of a piece, which way it looks
static func cut_face(it: Food) -> Vector3:
	var l := it.lump
	var best := Vector3.DOWN
	var most := 0.0
	var all := {}
	for i in range(0, l.t.size(), 3):
		if l.uv[l.t[i]].x < -0.5:
			var n := l.n[l.t[i]].snapped(Vector3.ONE * 0.02)
			all[n] = all.get(n, 0.0) + (l.p[l.t[i + 1]] - l.p[l.t[i]]).cross(l.p[l.t[i + 2]] - l.p[l.t[i]]).length()
			if all[n] > most:
				most = all[n]
				best = l.n[l.t[i]]
	return (it.form * best).normalized()


func end(_moved: float, _seconds: float) -> void:
	_done = true
	f.hand().push = 0.0
	f.hand().mood = "rest"


func busy() -> bool:
	return _done and _t < 0.7
