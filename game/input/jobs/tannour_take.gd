extends HandJob
## The baker's cushion on a dough: press, and go round in circles. The dough gets wide and thin under it and sticks to its round face; let go and it
## comes up with it. A click does all of that by itself. Of a big lump it takes as much as one bread needs.

const ENOUGH := 420.0            # grams: more than this is a lump that one takes some of
const ONE := 290.0
const THIN := 0.0032             # metres
const MOST := 0.160              # and no wider than this
const EVERY := 0.05
const ROUND := 0.030             # metres it goes about

enum { DOWN, WORK, UP }

var _d: Dough
var _old: Flatbread              # or one that is a raw sheet already
var _part := DOWN
var _t := 0.0
var _all := 0.0
var _at := Vector3.ZERO          # the middle of the dough on the table
var _from := Vector3.ZERO        # a piece of a big lump goes from here to there first
var _off := Vector2.ZERO
var _turn := 0.0
var _did := 0.0                  # how far it was worked, 0 to 1
var _wait := 0.0
var _busy := false
var _click := false
var _high := 0.0


func _tannour() -> Tannour:
	return Tannour.at(f.cook.kitchen)


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node_or_null("Bakery") as Bakery


func title() -> String:
	return "stretch"


func motion() -> String:
	return "round"


func alone(t: float) -> Vector2:
	return rounds(t, 0.45, 1.4)


func either() -> bool:
	return false


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy:
		return held if held is TannourCushion else null
	var c := held as TannourCushion
	if c == null or c.bread or hit.is_empty() or _tannour() == null or _bakery() == null:
		return null
	var on := _good(hit.collider as Item)
	if on == null and hit.collider != _tannour():             # a bite was taken out of the lump there, or one looks just beside it
		var near := 0.03
		for d: Dough in f.cook.kitchen.every(Dough):
			var way: Vector3 = d.global_transform.affine_inverse() * hit.position
			if absf(way.y) > 0.08 or Vector2(way.x, way.z).length() > 0.25:
				continue
			var gap := Vector2(way.x, way.z).length() - d.radius
			if gap < near and _good(d):
				near = gap
				on = d
	return on


## that can be stretched: a dough lying there, or a sheet that isn't baked yet
func _good(it: Item) -> Item:
	var d := it as Dough
	if d and d.lies() and not d.taken() and d.bend.is_empty() and d.pull.is_empty() and d.carrier == null:
		return d
	var b := it as Flatbread
	if b and b.mix and b.how == "flat" and b.holders.is_empty() and b.inside == null and not b.shelved and b.filling.is_empty() and b.baking and b.baking.mean(b.baking.done, 1) < 0.15:
		return b
	return null


func _pose(p: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, f.cook.yaw), p + Vector3.UP * TannourCushion.FACE)


func hover(_dt: float) -> Variant:
	var o := f.over
	if not o is Dough and not o is Flatbread:
		return null
	var p := o.global_position if not o is Dough or o.grams() < ENOUGH else f._spot
	return _pose(Vector3(p.x, o.global_position.y + (o.tall if o is Dough else 0.01) + 0.055, p.z))


func begin(on: Item, at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_part = DOWN
	_t = 0.0
	_all = 0.0
	_did = 0.0
	_wait = 0.0
	_off = Vector2.ZERO
	_click = false
	_d = on as Dough
	_old = on as Flatbread
	var k := f.cook.kitchen
	k.claim(on)
	_at = on.global_position
	_from = _at
	if _d and _d.grams() > ENOUGH:
		var mine := Vector3(f.cook.place.x, _at.y, f.cook.place.y)
		_from = at
		_d = _bakery().piece(_d, ONE, at.lerp(mine, 0.2))
		if _d == null:
			_stop()
			return
		_from = _d.global_position
		_at = _free(on as Dough, mine)
		Sfx.play("dough_tear", _from, 0.5)
	_high = _d.tall if _d else 0.004


## where a piece of a big lump has room on the table, beside that lump
func _free(big: Dough, mine: Vector3) -> Vector3:
	var t := f.cook.kitchen.table_at(Vector2(_from.x, _from.z))
	var room := (t.half - Vector2(0.16, 0.16)).max(Vector2.ZERO)
	var best := _from
	var least := INF
	for i in 40:
		var a := i * 2.39996
		var q := t.mine(Vector2(big.global_position.x, big.global_position.z)) + Vector2.from_angle(a) * (big.radius + 0.17 + 0.004 * i)
		var out := t.out(q.clamp(-room, room))
		var p := Vector3(out.x, _from.y, out.y)
		var bad := maxf(0.0, big.radius + 0.15 - p.distance_to(big.global_position)) * 6.0 + p.distance_to(mine) + _crowd(p)
		if bad < least:
			least = bad
			best = p
	return best


## what stands about there
func _crowd(p: Vector3) -> float:
	var s := 0.0
	for it in f.cook.kitchen.items:
		if it != _d and it.holders.is_empty() and it.global_position.distance_squared_to(p) < 0.09 and it.kind != "flour":
			s += 0.5
	return s


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 0.55


func sure() -> bool:
	return true


func pace() -> float:
	return 0.12 if _busy and _part == WORK else 0.20


func frame(dt: float, drag: Vector2) -> Transform3D:
	var c := f.hand().held as TannourCushion
	if c == null or not is_instance_valid(_d) and not is_instance_valid(_old):
		_stop()
		return f.hand().aim
	_t += dt
	_all += dt
	match _part:
		DOWN:
			var go := smoothstep(0.10, 0.42, _t) if _from != _at else 1.0
			var p := _from.lerp(_at, go)
			if _d and _from != _at:
				_d.global_position = p
				_d.reset_physics_interpolation()
			if _t > (0.46 if _from != _at else 0.14):
				_part = WORK
				_t = 0.0
				if _old:
					_did = 1.0
			return _pose(p + Vector3.UP * lerpf(_high + 0.03, _high * 0.9, smoothstep(0.0, 0.14, _t)))
		WORK:
			var goes := drag.length() * 1.1 + (dt * 1.7 if _click else 0.0)      # a click works by itself
			_turn += dt * 11.0 if _click else 0.0
			if _click:
				_off = Vector2.from_angle(_turn) * ROUND
			else:
				_off = (_off * exp(-1.5 * dt) + drag * 0.35).limit_length(ROUND)
			if _d:
				_wait -= dt
				_did += goes
				var low := maxf(THIN, _d.amount() / (PI * MOST * MOST))
				if _wait <= 0.0 and goes > 0.002:
					_wait = EVERY
					_bakery().act(_d, "flat", [snappedf(low, 0.0001), 0.16 if _click else 0.14])
					Sfx.buzz(5)
				_high = maxf(_d.height(0.0, 0.0), 0.003)
				if not f.grip and not _click and _did > 0.7:
					_lift(c)
				elif _click and (_high < low * 1.12 or _t > 0.9):
					_lift(c)
				elif not f.grip and not _click:
					_click = true                              # let go halfway: the rest goes by itself
			elif not f.grip or _t > 0.2:
				_lift(c)
			var see := f.cook.facing() * Vector3(_off.x, 0, _off.y)
			return _pose(_at + see + Vector3.UP * maxf(_high - 0.002, 0.002))
		UP:
			if _t > 0.24:
				_stop()
			return _pose(_at + Vector3.UP * (0.004 + 0.13 * smoothstep(0.0, 0.24, _t)))
	return c.global_transform


func _lift(c: TannourCushion) -> void:
	_part = UP
	_t = 0.0
	if _d:
		_bakery().done(_d)
		_tannour().take_up(_d, c)
	else:
		_tannour().take_sheet(_old, c)
	Sfx.play("dough_pull", _at, 0.45, 1.2)
	Sfx.buzz(14)


func _stop() -> void:
	_busy = false


func end(moved: float, seconds: float) -> void:
	if seconds < 0.30 and moved < 0.05:
		_click = true


func busy() -> bool:
	return _busy
