extends HandJob
## In a shop, R or the small button that puts things away: a kilo of what you look at goes out of your basket back onto its heap, or the thing in your hand back
## onto its shelf. Press again for the next one. Is asked by FlatHands for that button only, see HandJob.fits_back

const Take := preload("res://input/jobs/a_market_take.gd")

enum { OUT, LAY, OVER }

const LONG := 0.46

var _find: Take
var _what := OVER
var _t := 0.0
var _p := 0.0
var _done := false
var _has := 0                    # so many of these are in the basket
var _it: Item


func title() -> String:
	return "put"


func fits_back(held: Item, hit: Dictionary) -> bool:
	if _find == null:
		_find = Take.new()
	_find.f = f
	if not _find.finds(hit):
		return false
	_it = null
	for h in f.cook.hands:
		if h.held and h.held.kind == _find._shelf.kind:
			_it = h.held
			return true
	var t := _find._g.trug_of(f.cook.peer) if _find._g else null
	_has = t.things.filter(func(e: Dictionary) -> bool: return e.kind == _find._shelf.kind).size() if t else 0
	return _has > 0 and held == null


func word() -> String:
	return "Put it back" if _it or _find._shelf.lot == 1 else "Put %s back" % ["a kilo" if "kilo" in _find.says() else "some"]


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_p = 0.0
	_done = false
	_what = LAY if _it else OUT
	if _it:
		f._lead_with(0 if f.cook.hands[0].held == _it else 1)
	else:
		f._lead_with(0)
	f._bare = _it == null


func work_at() -> Vector3:
	return _find.work_at()


func near() -> float:
	return 0.75


func stands() -> Variant:
	if _what == OVER or not is_instance_valid(_find._shelf) or f.cook.place.distance_to(_find._there()) < Take.CLOSE:
		return null
	var to := _find._there()
	var q := to + (f.cook.place - to).limit_length(Take.CLOSE - 0.15)
	return Clearing.room_for(q, Clearing.high(f.cook.place), true)


func lost() -> bool:
	return _what == OVER and _p > 0.06 or not is_instance_valid(_find._shelf)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	_p += dt
	var h := f.hand()
	var s := _find._shelf
	if _what != OVER and f.cook.place.distance_to(_find._there()) > Take.CLOSE and _t < 1.6:
		_p = 0.0
		return f._in_hand(dt, h) if h.held else _rest(h)
	match _what:
		LAY:
			if not is_instance_valid(_it) or h.held != _it:
				_ends()
				return _rest(h)
			var to: Transform3D = s.spots(1)[0]
			if _it.global_position.distance_to(to.origin) < 0.05 or _p > 0.6:
				var id := _it.id
				f._let_go_left()
				f.cook.kitchen.release(h)
				_find._m.act("lays_back", [_find._s.shop, _find._at, id])
				Sfx.play("soft", to.origin, 0.5)
				_ends()
				return h.aim
			return to.translated(Vector3.UP * 0.10 * (1.0 - smoothstep(0.1, 0.35, _p)))
		OUT:
			var t := _find._g.trug_of(f.cook.peer)
			if t == null:
				_ends()
				return _rest(h)
			t.fill_t = 0.45
			var rim := t.global_position + t.global_basis.y * 0.20
			if _p > 0.14 and not _done:
				_done = true
				_find._m.act("puts_back", [_find._s.shop, _find._at, t.id, mini(s.lot, _has)])
				Sfx.play("grab", rim, 0.5, 0.9)
				Sfx.buzz(12)
			if _p > LONG:
				_ends()
			h.mood = "steady"
			h.reach_to = null
			var k := smoothstep(0.14, 0.34, _p)
			var p := rim.lerp(s.top(), k * 0.8) + Vector3.UP * (0.03 + 0.10 * sin(k * PI))
			var b := Basis(Vector3.UP, f.cook.yaw - 0.3 * h.side) * Basis(Vector3.RIGHT, -0.55) * Basis(Vector3.BACK, -0.8 * k * h.side)
			return Transform3D(b, p - b * Vector3(0, -0.020, -0.085))
	return f._in_hand(dt, h) if h.held else _rest(h)


func _ends() -> void:
	_what = OVER
	_p = 0.0


func _rest(h: Hand) -> Transform3D:
	h.mood = "rest"
	h.push = 0.0
	return f.cook.rest_place(h.number)


func pace() -> float:
	return 0.11 if _what == OUT else 0.16 if _what == LAY else 0.25


func busy() -> bool:
	return _what != OVER and _t < 3.0


func forget() -> void:
	_what = OVER
