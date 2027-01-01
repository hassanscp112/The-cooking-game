extends HandJob
## With the reins in your hands the keys drive (travel/travel.gd, _drive). The button only plays with the reins: up, and they snap; to you, and they tighten.
## Asked before all others (a_), or a click would pet the horse. The view stays where you look.

const FLICK := 0.05              # how far it has to go, 1 = the height of the picture

var _way := 0.0
var _did := false


func title() -> String:
	var t := _travel()
	return "" if t == null else "reins_free" if t.stuck() else "reins"


func motion() -> String:
	var t := _travel()
	return "drive_back" if t and t.stuck() else "drive"


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func glass() -> String:
	return "pull"


func fits_place(held: Item, hit: Dictionary) -> bool:
	var t := _travel()
	if t == null:
		return false
	if held or t.driver() != f.cook.peer or not f.cook.gets_out.is_valid() or hit and t.is_cart(hit.collider) and t.seat_near(hit.position, f.cook.peer) > 0:
		return false
	return angle_difference(f.cook.yaw, t.seat_at(0).basis.get_euler().y) < 1.2


func begin(_on: Item, _at: Vector3) -> void:
	_way = 0.0
	_did = false


func frame(_dt: float, drag: Vector2) -> Transform3D:
	_way = clampf(_way + drag.y, -0.2, 0.2)
	var t := _travel()
	var p := t.rein_place(f.hand().side)
	if not _did and _way < -FLICK:
		_snaps()
	p.origin += t.seat_at(0).basis.z * (clampf(_way, 0.0, 0.14) * 1.4) + Vector3.UP * clampf(-_way, 0.0, 0.1) * 0.5
	return p


func left(_dt: float) -> Variant:
	var t := _travel()
	var p := t.rein_place(f.other().side)
	p.origin += t.seat_at(0).basis.z * (clampf(_way, 0.0, 0.14) * 1.4) + Vector3.UP * clampf(-_way, 0.0, 0.1) * 0.5
	return p


func _snaps() -> void:
	_did = true
	var t := _travel()
	t.harness.flick = 0.0
	Sfx.play("snap", t.seat_at(0).origin + Vector3.UP * 0.3, 0.35, 0.8)
	if t.horse and absf(t.v) < 0.5:
		t.horse.nod()


func work_at() -> Vector3:
	return f.cook.head - f.cook.gaze().z * 3.0


func near() -> float:
	return 3.0


func lost() -> bool:
	var t := _travel()
	return t == null or t.driver() != f.cook.peer


func end(moved: float, _seconds: float) -> void:
	if not _did and moved < 0.03:
		_snaps()
