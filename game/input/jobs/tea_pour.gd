extends HandJob
## The long pour, out of anything with a spout. Keep pressing and it runs, by itself as fast as it should. Move up and the pot rises
## high over the glass, the stream grows long and thin and the tea foams; move down and it comes near again. Move sideways and
## the stream goes on to the next glass without stopping.

const LOW := 0.045               # how high the spout is over the rim, metres
const TALL := 0.48
const START := 0.13
const NEXT := 0.19               # glasses so near each other belong together
const ROUND := 0.06              # only small openings are taken in a row

var _on: Item
var _row: Array[Item] = []       # the glasses, in the order in which the stream goes over them
var _loop := false               # and from the last one on to the first
var _along := 0.0                # where on that way, 1 is the next glass
var _sign := 1.0
var _shown := Vector2.ZERO
var _high := START
var _high_now := Vector2(START, 0.0)
var _tip := Vector2.ZERO
var _t := 0.0


func title() -> String:
	return "raise"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or not held.card.has("spout") or not f.cook.kitchen.ask("pours", held):
		return null
	var it: Item = hit.collider if hit.collider is Item else null
	if it == null or it == held:
		return null
	var v := it if it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null and it.card.has("tray"):                    # beside the glass, on the tray: the nearest one is meant
		var near := 0.075
		for o in f.cook.kitchen.items:
			if o.is_vessel() and Hollow.of(o) and o != held:
				var d := Vector2(o.global_position.x - hit.position.x, o.global_position.z - hit.position.z).length()
				if d < near:
					near = d
					v = o
	if v == null or v == held or Hollow.of(v) == null or v.has_meta("shut"):
		return null
	if str(held.card.get("covers", "")) == v.kind:           # it sits on that one like a lid
		return null
	return v


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_tip = Vector2.ZERO
	_high = START
	_high_now = Vector2(START, 0.0)
	_line_up()
	_along = _row.find(on)
	_shown = Vector2(_along, 0.0)


## the glasses that stand together, in a ring or in a row
func _line_up() -> void:
	_row = [_on]
	_loop = false
	if Hollow.of(_on).brim.x > ROUND:
		return
	var i := 0
	while i < _row.size():
		for o in f.cook.kitchen.items:
			if not o in _row and o != f.hand().held and o.kind == _on.kind and o.is_vessel() and o.global_position.distance_to(_row[i].global_position) < NEXT:
				_row.append(o)
		i += 1
	if _row.size() < 2:
		return
	var mid := Vector3.ZERO
	for o in _row:
		mid += o.global_position / _row.size()
	var right := f.cook.facing().x
	var flat := 0.0                                          # how far they are from all standing in one line
	var far := 0.0
	for o in _row:
		var d := o.global_position - mid
		if d.length() > far:
			far = d.length()
	for a in _row:
		for b in _row:
			var u := (a.global_position - mid).cross(b.global_position - mid).length()
			flat = maxf(flat, u / maxf(far * far, 0.0001))
	if _row.size() > 2 and flat > 0.5:
		_row.sort_custom(func(a: Item, b: Item) -> bool: return _angle(a, mid) < _angle(b, mid))
		_loop = _row.size() > 3
	else:
		_row.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.dot(right) < b.global_position.dot(right))
	# to the right with the hand is to the right with the stream, at least at first
	var k := _row.find(_on)
	var after := _spot(k + 1) - _spot(k)
	var before := _spot(k - 1) - _spot(k)
	_sign = 1.0 if after.dot(right) >= before.dot(right) else -1.0


static func _angle(a: Item, mid: Vector3) -> float:
	return atan2(a.global_position.z - mid.z, a.global_position.x - mid.x)


## the middle of glass number `k`
func _spot(k: int) -> Vector3:
	var o := _row[posmod(k, _row.size())] if _loop else _row[clampi(k, 0, _row.size() - 1)]
	return o.global_position + Vector3.UP * float(o.card.solid[0].wall[-1][1]) if is_instance_valid(o) else _on.global_position


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	_high = clampf(_high - drag.y * 1.05, LOW, TALL)
	_along += drag.x * _sign * 6.0
	if not _loop:
		_along = clampf(_along, 0.0, _row.size() - 1.0)
	if absf(drag.x) < 0.002:                                 # left alone it stays with the nearest one
		_along = move_toward(_along, roundf(_along), dt * 2.2)
	_high_now = Glide.ease_to(_high_now.x, _high_now.y, _high, 0.30, dt)
	# it stays over a glass until the hand has really gone on, and then it goes quickly
	var k := floorf(_along)
	_shown = Glide.ease_to(_shown.x, _shown.y, k + smoothstep(0.38, 0.62, _along - k), 0.22, dt)
	var a := floori(_shown.x)
	var over := _spot(a).lerp(_spot(a + 1), _shown.x - a)
	var near := posmod(roundi(_shown.x), _row.size()) if _loop else clampi(roundi(_shown.x), 0, _row.size() - 1)
	if is_instance_valid(_row[near]):
		_on = _row[near]
	# as far over as it takes for a steady stream
	var h := Hollow.of(it)
	var b: Brew = f.cook.kitchen.get_node("Liquids").brews[it.id]
	var most := float(it.card.most)
	var goal := 0.0
	if _t > 0.16:
		goal = _tip_for(h, b.amount() - most * 0.205)
		if absf(_shown.x - roundf(_shown.x)) > 0.12:         # between two glasses it nearly stops
			goal = minf(goal, _tip_for(h, b.amount() - most * 0.04))
	_tip = Glide.ease_to(_tip.x, _tip.y, goal, 0.16, dt)
	var level := Basis(Vector3.UP, f.cook.yaw - 0.42)
	var to := level * Vector3(h.spout.x, 0, h.spout.z).normalized()
	var turn := Basis(Vector3.UP.cross(to).normalized(), _tip.x) * level
	# it shoots out a little: the pot is held back by so much that it falls right into the glass
	var lip: Array = f.cook.kitchen.get_node("Liquids").lip_of(it, 0.95)
	var out: Vector3 = lip[1]
	var fall := _high_now.x + 0.045
	var secs := (out.y + sqrt(maxf(out.y * out.y + 19.6 * fall, 0.0))) / 9.8
	var place := over + Vector3.UP * _high_now.x - Vector3(out.x, 0, out.z) * secs
	return Transform3D(turn, place - turn * h.spout)


## the least it must be tipped so that no more than this stays in it
static func _tip_for(h: Hollow, ml: float) -> float:
	var a := 0.0
	var b := 1.75
	if ml <= 0.0:
		return b
	for i in 8:
		var m := (a + b) * 0.5
		if h.keeps(m) > ml:
			a = m
		else:
			b = m
	return (a + b) * 0.5


## the head goes up with the pot, so that one sees both its spout and the glass
func work_at() -> Vector3:
	if not is_instance_valid(_on):
		return f.hand().held.global_position
	return _on.global_position + Vector3.UP * (0.075 + _high_now.x * 0.52)


func near() -> float:
	return 0.42 + _high_now.x * 0.70


func low() -> float:
	return 0.26


func end(_moved: float, _seconds: float) -> void:
	_row.clear()
