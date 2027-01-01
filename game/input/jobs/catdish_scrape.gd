extends "res://input/jobs/pour_soup.gd"
## Over the cats' dish nobody measures: a bowl, a pot, a pan, a plate or a tray with something left in it goes over the dish, leans, and all of it
## is in there, soup, rice, noodles and bones alike. A click does all of it. Keep pressing and let go, and the rest stays.
## A knife or a board full of peels: tip.gd. What was mashed: mortar_tip.gd. A skewer: catdish_strip.gd. One thing in the hand simply falls in.

const SCRAPES := 2.1               # radians in the end, for what has walls
const FLAT := 1.0                # and for a plate or a tray
const MOST := 5.0                # seconds, should something not want to come out
const AFTER := 0.22              # so long it stays tipped when the last bit has fallen

var _alone := false              # it was a click: it goes on by itself
var _clean := 0.0                # so long nothing has been left in it


func title() -> String:
	return "tip"


func motion() -> String:
	return "hold"


func click_takes() -> bool:
	return false


func into(_held: Item, _v: Item, _ever: bool) -> bool:
	return false


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or not _holds_something(held):
		return null
	var it := hit.collider as Item
	var v := it if it is CatBowl else f.cook.kitchen.vessel_at(hit.position, held)
	return v if v is CatBowl and v != held else null


## is there something in it that comes out when it leans? Not out of a sack or a jug that never gets empty: those are poured as ever
func _holds_something(it: Item) -> bool:
	if it.card.has("refills") or it.card.has("filled") or it.card.has("spout") or it.kind == "knife" or it is Bucket:
		return false
	var k := f.cook.kitchen
	var m := k.get_node_or_null("Mortars") as Mortars
	if m and m.bed(it) and not m.bed(it).empty():
		return false
	if it.card.has("tray") and not it.card.has("takes"):     # a cutting board
		return false
	if it.cargo:
		return it.cargo.any(func(o: Item) -> bool: return CatDish.scraps(o)) and not it.cargo.any(func(o: Item) -> bool: return o.is_vessel())
	return not it.card.has("takes") and _flows(it)


func _flows(it: Item) -> bool:
	var k := f.cook.kitchen
	var l := k.get_node_or_null("Liquids") as Liquids
	var g := Grains.at(k)
	var n := Noodles.at(k)
	return l != null and l.pours(it) or g != null and g.ml(it) > 2.0 or n != null and n.in_it(it) != null


func begin(on: Item, at: Vector3) -> void:
	super.begin(on, at)
	_alone = false
	_clean = 0.0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	var k := f.cook.kitchen
	if _stop < 0.0:
		_clean = 0.0 if _holds_something(it) else _clean + dt
		if _clean > AFTER or _t > MOST:
			_stop = 0.0
	if _stop >= 0.0:
		_stop += dt
		_tip = 0.0
	else:
		_tip = minf(_tip + dt * 3.2 * smoothstep(0.12, 0.45, _t), FLAT if _is_flat(it) and not _flows(it) else SCRAPES)
		var l := k.get_node_or_null("Liquids") as Liquids
		if l:
			l.hurry(it, 0.25)
		if Grains.at(k):
			Grains.at(k).aim(it, _on)
	_shown = Glide.ease_to(_shown.x, _shown.y, _tip, 0.14, dt)
	return _over(_shown.x)


static func _is_flat(it: Item) -> bool:
	return it.card.has("tray") or it.card.solid[0].has("wall") and float(it.card.solid[0].wall[-1][1]) < 0.05


func end(moved: float, seconds: float) -> void:
	if seconds < 0.35 and moved < 0.06 and _stop < 0.0:
		_alone = true
	elif _stop < 0.0:
		_stop = 0.0


func busy() -> bool:
	if not is_instance_valid(_on) or f.hand().held == null:
		return false
	return _stop < 0.0 and _alone or _stop >= 0.0 and _stop < 0.30 and _shown.x > 0.25
