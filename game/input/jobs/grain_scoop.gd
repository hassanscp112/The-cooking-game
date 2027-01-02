extends HandJob
## Scooping: press over rice (or anything that lies loose) with a scoop, a bowl or a cup in your hand and move. It goes in with its mouth
## towards where you move, fills, and comes out level. A short click does one whole scoop by itself.

const MOUSE := 0.42              # metres for a movement as high as the picture
const STROKE := 0.42             # seconds a click's scoop takes

var _on: Item
var _g: Grains
var _at := Vector2.ZERO          # where the scoop is in the vessel, seen from the cook: right, towards you
var _shown := Vector2.ZERO
var _v := Vector2.ZERO
var _way := Vector2(0, -1)       # where its mouth goes
var _lean := 0.0
var _deep := 0.0
var _t := 0.0
var _own := 0.0                  # what is left of the stroke that goes by itself, seconds
var _longer := 0.0               # and so much longer at most, if it isn't full by then
var _due := 0.0                  # millilitres it should have by now and hasn't told yet
var _wait := 0.0
var _heard := 0.0


func title() -> String:
	return "scoop"


func motion() -> String:
	return "side"


func alone(t: float) -> Vector2:
	return rounds(t, 0.38)


func fits(held: Item, hit: Dictionary) -> Item:
	_g = Grains.at(f.cook.kitchen)
	if _g == null or held == null or hit.is_empty() or held.kind == "ladle":
		return null
	if Grains.inside(held).is_empty() or held.card.has("two"):
		return null
	for h in f.cook.hands:                                   # a plate in one hand and the turner in the other: then it is the turner that goes into the pot
		if h.held and h.held != held and h.held.card.has("scoops") and not held.card.has("scoops"):
			return null
	var v: Item = hit.collider if hit.collider is Item and hit.collider.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or v.holders or v.round_part() < held.round_part() * 1.2 or _g.ml(v) < 25.0:
		return null
	if _has_a_meal(held):                                     # meat in the pan, stew in the bowl: that goes over the rice, nobody digs in it with those
		return null
	if held.card.get("turns", false) and _sets(_g, v):        # rice that has set is loosened first, see grain_turn.gd
		return null
	return v if _g.ml(held) < _full(held, v) * 0.30 else null


func _has_a_meal(held: Item) -> bool:
	var k := f.cook.kitchen
	var fry := k.get_node_or_null("Frying") as Frying
	var soups := k.get_node_or_null("Liquids") as Liquids
	return fry and fry.pans.has(held.id) and not fry.pans[held.id].bits.is_empty() or soups and soups.brews.has(held.id) and soups.brews[held.id].amount() > 60.0 \
			or held.cargo.any(func(o: Item) -> bool: return is_instance_valid(o) and o is Food)


func _full(held: Item, v: Item) -> float:
	var l := _g.lot(v)
	return _g.room(held, l.done if l else 0.0)


## cooked rice that is still one block in its pot
static func _sets(g: Grains, v: Item) -> bool:
	var l := g.lot(v)
	return l != null and l.done > 0.5 and l.stands < 0.05 and v.card.get("packs", false) and l.set_hard()


func help() -> Item:
	return _on


func begin(on: Item, at: Vector3) -> void:
	_on = on
	var q := f.cook.facing().inverse() * (at - on.global_position)
	_at = Vector2(q.x, q.z).limit_length(_room())
	_shown = _at
	_v = Vector2.ZERO
	_way = Vector2(0, -1)
	_lean = 0.5
	_deep = 0.0
	_t = 0.0
	_own = 0.0
	_due = 0.0
	_heard = 40.0


func _room() -> float:
	return maxf(0.005, float(Grains.inside(_on)[-1][0]) - f.hand().held.round_part() - 0.006)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var it := f.hand().held
	_t += dt
	var full := clampf(_g.ml(it) / (_full(it, _on) * 0.80), 0.0, 1.0)
	if _own > 0.0:                                           # a click: once through the heap, away from you
		_own -= dt
		if _own <= 0.02 and full < 1.0 and _longer > 0.0:
			_own = 0.02
			_longer -= dt
		_at.y = move_toward(_at.y, -_room() * 0.8, dt * 0.30)
		_shown = _shown.lerp(_at, 1.0 - exp(-dt * 16.0))
		_v = Vector2(0, -0.25)
	else:
		_at = (_at + drag * MOUSE).limit_length(_room())
		var a := Glide.ease_to(_shown.x, _v.x, _at.x, 0.13, dt)
		var b := Glide.ease_to(_shown.y, _v.y, _at.y, 0.13, dt)
		_shown = Vector2(a.x, b.x)
		_v = Vector2(a.y, b.y)
	var fast := _v.length()
	if fast > 0.05:
		_way = _way.lerp(_v / fast, 1.0 - exp(-dt * 12.0)).normalized()
	var inside := smoothstep(0.10, 0.24, _t)
	_lean = lerpf(_lean, (0.95 * smoothstep(0.02, 0.12, fast) + 0.25) * (1.0 - full) * inside, 1.0 - exp(-dt * 11.0))
	_deep = lerpf(_deep, inside * (1.0 - 0.9 * smoothstep(0.75, 1.0, full)), 1.0 - exp(-dt * 12.0))
	_g.calm(it, 0.35)
	_take(it, fast, dt)
	return _pose(it)


## what comes in follows from how deep and how fast it goes
func _take(it: Item, fast: float, dt: float) -> void:
	var wide: float = Grains.inside(it)[-1][0]
	var there := _in_vessel(_shown)
	var l := _g.lot(_on)
	if l == null or l.empty():
		return
	var depth := minf(l.heap.deep_at(there.x, there.y), wide * 1.1)
	_due += maxf(fast, 0.02) * wide * 2.0 * depth * _deep * 1e6 * dt * 0.75
	_wait -= dt
	if _wait <= 0.0 and _due > 4.0:
		_wait = 0.05
		var got := _g.scoop(_on, it, there + _in_vessel(_way) * wide * 0.4, wide * 1.15, minf(_due, _full(it, _on) * 0.25), Vector2.ZERO)
		_due = 0.0
		_heard += got
		if _heard > 45.0:
			_heard = 0.0
			Sfx.play("grain_dig", it.global_position, 0.8)
			Sfx.buzz(8)


func _in_vessel(q: Vector2) -> Vector2:
	var p := _on.global_basis.inverse() * (f.cook.facing() * Vector3(q.x, 0, q.y))
	return Vector2(p.x, p.z)


func _pose(it: Item) -> Transform3D:
	var see := f.cook.facing()
	var level := f._turned(_on.global_position, true)
	var way := see * Vector3(_way.x, 0, _way.y)
	var b := Basis(Vector3.UP.cross(way).normalized(), _lean) * level
	var w := Grains.inside(it)
	var brim := Vector2(w[-1][0], w[-1][1])
	var p := _on.global_position + see * Vector3(_shown.x, 0, _shown.y)
	var there := _in_vessel(_shown)
	var l := _g.lot(_on)
	var top := _on.global_position.y + (l.heap.high_at(there.x, there.y) if l and not l.empty() else float(Grains.inside(_on)[0][1]))
	var floor_y := _on.global_position.y + float(Grains.inside(_on)[0][1]) + 0.004
	# the leading lip cuts under the surface; it never goes through the bottom
	var lip := b * (level.inverse() * way * brim.x + Vector3.UP * brim.y)
	var y := top - lip.y - brim.x * 0.42 * _deep + 0.05 * (1.0 - smoothstep(0.0, 0.22, _t))
	var low := b * (level.inverse() * way * brim.x * 0.55)                # its lowest point
	y = maxf(y, floor_y - minf(low.y, 0.0))
	return Transform3D(b, Vector3(p.x, y, p.z))


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * (float(Grains.inside(_on)[-1][1]) * 0.8) if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.52


func end(moved: float, seconds: float) -> void:
	if moved < 0.03 and seconds < 0.30:
		_own = STROKE
		_longer = 0.25
		_at = _where_it_lies(_at)


## A click goes through where the most lies, as near as it can to where you looked: nobody has to look for the rest of the heap
func _where_it_lies(q: Vector2) -> Vector2:
	var l := _g.lot(_on)
	if l == null or l.empty():
		return q
	var best := q
	var most := -1.0
	var r := _room()
	for i in 49:
		var p := Vector2(i % 7 - 3, i / 7 - 3) / 3.0 * r
		if p.length() > r:
			continue
		var much := 0.0
		for k in 3:                                          # the way it goes from there
			var on := _in_vessel(Vector2(p.x, maxf(p.y - 0.035 * k, -r)))
			much += l.heap.deep_at(on.x, on.y)
		much -= p.distance_to(q) * 0.10
		if much > most:
			most = much
			best = p
	return best


func busy() -> bool:
	var it := f.hand().held
	return _own > 0.0 and it != null and is_instance_valid(_on) and _g.ml(it) < _full(it, _on) * 0.78
