extends HandJob
## Breads that hang over the hook: point at a table, or at the breads that lie there, and press. They slide off on a pile.

var _at := Vector3.ZERO
var _t := 0.0
var _busy := false
var _done := false


func title() -> String:
	return "pile"


func either() -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if _busy:
		return held
	var h := held as TannourHook
	if h == null or h.breads.is_empty() or hit.is_empty() or not f._near(hit.position):
		return null
	var b := hit.collider as Flatbread
	var p: Vector3 = hit.position
	if b and b.holders.is_empty() and b.inside == null and not b.shelved and b.how == "flat":
		p = Vector3(b.global_position.x, b.global_position.y + 0.001, b.global_position.z)
	elif hit.collider is Item or hit.normal.y < 0.9:
		return null
	var k := f.cook.kitchen
	var t := k.table_at(Vector2(p.x, p.z))
	if p.y > t.top + 0.12 or p.y < t.top - 0.02:
		return null
	if b == null:                                            # the whole bread on the table, not only its middle
		var room := (t.half - Vector2(0.13, 0.13)).max(Vector2.ZERO)
		var out := t.out(t.mine(Vector2(p.x, p.z)).clamp(-room, room))
		p = Vector3(out.x, t.top, out.y)
	_at = p
	return held


func _pose(up: float, back: float) -> Transform3D:
	var h := f.hand()
	var way := f.cook.shoulder(h.side) - _at
	way = Vector3(way.x, 0, way.z).normalized()
	var z := (way + Vector3.UP * 0.35).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	return Transform3D(b, _at + Vector3.UP * up + way * back - b * Vector3(0, 0, (TannourHook.ROD.x + TannourHook.ROD.y) * 0.5))


func hover(_dt: float) -> Variant:
	return null


func begin(_on: Item, _at_: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_done = false
	_t = 0.0


func work_at() -> Vector3:
	return _at + Vector3.UP * 0.05


func near() -> float:
	return 0.70


func pace() -> float:
	return 0.12


func frame(dt: float, _drag: Vector2) -> Transform3D:
	var h := f.hand().held as TannourHook
	if h == null:
		_busy = false
		return f.hand().aim
	_t += dt
	if not _done and _t > 0.24:
		_done = true
		Tannour.at(f.cook.kitchen).pile_up(h, _at, f.cook.yaw)
	if _t > 0.62:
		_busy = false
	return _pose(0.19 + 0.05 * smoothstep(0.24, 0.5, _t), 0.20 * smoothstep(0.26, 0.6, _t))


func busy() -> bool:
	return _busy
