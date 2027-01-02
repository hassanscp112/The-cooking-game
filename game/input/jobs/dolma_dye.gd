extends "res://input/jobs/pour_soup.gd"
## Saffron water over cooked rice: press, and it runs out in a thin stream wherever you draw with it. A click draws a few rounds by itself.

const MOUSE := 0.30              # metres for the height of the picture
const ALONE := 1.0
const FULL := 70.0               # millilitres in the cup
const LONG := 2.4                # seconds until it is empty

var _g: Grains
var _at := Vector2.ZERO          # where it falls, seen from the cook: x to the right, y towards them
var _seen := Vector4.ZERO        # the same as one sees it, and how fast it goes
var _own := -1.0


func into(_held: Item, _v: Item, _ever: bool) -> bool:
	return false


func title() -> String:
	return "draw"


func motion() -> String:
	return "round"


func click_takes() -> bool:
	return false


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or held.kind != "saffron_cup" or not f.cook.kitchen.ask("pours", held):
		return null
	_g = Grains.at(f.cook.kitchen)
	var v: Item = hit.collider if hit.collider is Item and hit.collider.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if _g == null or v == null or v == held or v.holders or Hollow.of(v) == null or not _g.takes(v) or _g.shut(v):
		return null
	return v


func begin(on: Item, at: Vector3) -> void:
	super.begin(on, at)
	var p := f.cook.facing().inverse() * (at - on.global_position)
	_at = Vector2(p.x, p.z).limit_length(_room())
	_seen = Vector4(_at.x, 0.0, _at.y, 0.0)
	_own = -1.0


func _room() -> float:
	var l := _g.lot(_on)
	return (l.round if l.stands > 0.3 else l.heap.rim.x * 0.8) * 0.80


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var r := _room()
	if _own >= 0.0:
		_own += dt
		var a := _own / ALONE
		_at = Vector2(cos(a * 13.0), sin(a * 13.0)) * r * lerpf(0.95, 0.15, a)
	else:
		_at = (_at + drag * MOUSE).limit_length(r)
	var x := Glide.ease_to(_seen.x, _seen.y, _at.x, 0.10, dt)
	var z := Glide.ease_to(_seen.z, _seen.w, _at.y, 0.10, dt)
	_seen = Vector4(x.x, x.y, z.x, z.y)
	_shown = Glide.ease_to(_shown.x, _shown.y, _steep(), 0.10, dt)
	return _over(_shown.x, _under() + Vector3.UP * 0.050)


## so far it has to be tipped that it runs evenly and is empty at the end
func _steep() -> float:
	var it := f.hand().held
	var h := Hollow.of(it)
	var stays := FULL * (1.0 - clampf((_t - 0.12) / (LONG if _own < 0.0 else ALONE - 0.15), 0.0, 1.0))
	var a := 0.0
	var b := 2.0
	for i in 9:
		var m := (a + b) * 0.5
		if h.keeps(m, h.way(it)) > stays:
			a = m
		else:
			b = m
	return b


## the place on the rice
func _under() -> Vector3:
	var p := f.cook.facing() * Vector3(_seen.x, 0, _seen.z)
	var q := _on.global_basis.inverse() * p
	var l := _g.lot(_on)
	return _on.global_position + p + Vector3.UP * (l.heap.high_at(q.x, q.z) if l else 0.02)


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.05 if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.46


func end(moved: float, seconds: float) -> void:
	if moved < 0.03 and seconds < 0.30:
		_own = 0.0
		_t = 0.1


func busy() -> bool:
	return _own >= 0.0 and _own < ALONE
