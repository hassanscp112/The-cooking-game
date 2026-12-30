extends Node3D
## Does the gear maker's barn answer? Feet walk through it by numbers, nothing is drawn:
##   godot --headless --fixed-fps 60 res://village/gear/tests/react.tscn

const STEP := 1.0 / 60.0
var bad := 0


func _says(ok: bool, what: String, more: Variant = "") -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what, "  ", more)


## from a to b at a run, or standing where a is
func _feet(b: GearBarn, a: Vector2, c: Vector2, t: float) -> void:
	for i in int(t / STEP):
		b.moves([[a.lerp(c, i * STEP / t), (c - a) / t]], STEP)


func _wide(b: GearBarn, row: int) -> float:
	var most := 0.0
	for h: Dictionary in b._hung:
		if h.row == row:
			most = maxf(most, (h.a as Vector2).length())
	return most


func _ready() -> void:
	var shop := Shops.make("gear")
	add_child(shop)
	var b := GearBarn.new()
	b.shop = shop
	add_child(b)
	b.set_process(false)
	for i in 300:
		b.moves([], STEP)
	_says(_wide(b, 0) < 0.001 and _wide(b, 1) < 0.001 and b._heat < 0.01, "nobody there: nothing moves", [_wide(b, 0), _wide(b, 1), b._heat])
	_feet(b, Vector2(0.1, 6.5), Vector2(0.1, 2.0), 1.0)
	var most := _wide(b, 0)
	_says(most > 0.12 and most < 0.8, "somebody runs in: what hangs over the gate swings", most)
	for i in 60 * 14:
		b.moves([], STEP)
	_says(_wide(b, 0) < 0.03, "and hangs still again after 14 s", _wide(b, 0))
	var at := Vector2(b._pedal.position.x, b._pedal.position.z)
	_feet(b, at + Vector2(0, 0.6), at + Vector2(0, 0.6), 1.0)
	_says(b._press > 0.99 and b._full < 0.1 and b._heat > 0.6, "somebody stands on the board: the bellows are empty, the embers flare", [b._press, b._full, b._heat])
	_says(b._sparks._s.size() > 5, "sparks fly", b._sparks._s.size())
	for i in 60 * 3:
		b.moves([], STEP)
	_says(b._press < 0.01 and b._full > 0.99, "the board comes up, the bellows fill", [b._press, b._full])
	for id: String in b._sway:
		var p: Vector3 = shop.marks["rope_" + id].position
		b._sway[id].a = Vector2.ZERO
		_feet(b, Vector2(p.x + 0.9, p.z - 1.4), Vector2(p.x + 0.9, p.z + 1.4), 0.6)
		var a: float = (b._sway[id].a as Vector2).length()
		_says(a > 0.004 and a < 0.07, "%s sways on its ropes when one passes" % id, a)
	var home: Transform3D = shop.marks.rope_manqal.transform
	shop.lower("manqal", 1.0)
	shop.sways("manqal", Vector2(0.05, 0.0))
	_says(absf(shop.hung.manqal.position.x - home.origin.x) < 0.02, "a station that has been let down stands still", shop.hung.manqal.position.x - home.origin.x)
	print("all good" if bad == 0 else "%d BAD" % bad)
	get_tree().quit(bad)
