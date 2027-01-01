extends "res://input/jobs/throw_out.gd"
## Only the water: aim at the ground beside you with a bowl of rice and water, or a pot with a lid on it, and keep pressing. It tips just as far
## as the water needs and stops when it is off; what lies in it stays. Pull down further, and it goes after the water. A lid keeps it in.

var _g: Grains
var _d: DolmaStation
var _more := 0.0                 # what the player adds
var _own := -1.0                 # seconds since a click: now it goes on by itself
var _wet := false                # there was water in it at the start


func into(_held: Item, _v: Item, _ever: bool) -> bool:
	return false


func title() -> String:
	return "empty"


func motion() -> String:
	return "down"


func says() -> String:
	var held := f.hand().held
	if held == null:
		return ""
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	var g := _g.lot(held) if _g else null
	return "Pour the water off" if l and l.wet(held) else "Throw the %s away" % Names.said(g.kind()).to_lower() if g and not g.empty() else ""


func fits(held: Item, hit: Dictionary) -> Item:
	_g = Grains.at(f.cook.kitchen)
	_d = DolmaStation.at(f.cook.kitchen)
	if held == null or _g == null or not (_g.ml(held) > 20.0 or _d and _d.packs.has(held.id) and not _d.packs[held.id].empty()):
		return null
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	if hit.is_empty() or hit.collider is Item or hit.normal.y < 0.6 or not Item.near_ground(hit.position, 0.4) or l == null:
		return null
	var feet := Vector2(f.cook.place.x, f.cook.place.y)
	var way := Vector2(hit.position.x, hit.position.z) - feet
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.35, -1.35]:      # close in front of a table there is only room beside you
		var p := feet + way.normalized().rotated(turn) * clampf(way.length(), 0.62, 0.90)
		if f.cook.kitchen.table_gap(p) >= 0.24:
			_spot = Vector3(p.x, Clearing.high(p), p.y)
			return held
	return null


func begin(on: Item, at: Vector3) -> void:
	super.begin(on, at)
	_more = 0.0
	_own = -1.0
	var l := f.cook.kitchen.get_node("Liquids") as Liquids
	_wet = l.brews.has(on.id) and l.brews[on.id].amount() > 40.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _own >= 0.0:
		_own += dt
	var it := f.hand().held
	var l := f.cook.kitchen.get_node("Liquids") as Liquids
	var ml: float = l.brews[it.id].amount() if l.brews.has(it.id) else 0.0
	var due := 0.0
	var most := 2.4 if it.card.has("scoops") else 2.1
	if _wet and ml > 12.0:                                   # a little further than it needs, so that it runs in a good stream
		var h := Hollow.of(it)
		var full := ml + l._taken(it, h, ml)
		while due < 1.45 and h.keeps(due) > full - 260.0:
			due += 0.05
		l.hurry(it, 0.2)
	elif not _wet:                                           # nothing but rice: that is thrown away
		due = most
	if _own > 4.0 or _own > 0.3 and ml <= 12.0:
		_own = -1.0
	_more = clampf(_more + drag.y * 3.4, -0.6, 1.4)
	_tip = clampf(move_toward(_tip, due + _more, dt * (1.7 if _wet else 3.0)) if _t > 0.12 else 0.0, 0.0, most)
	_shown = Glide.ease_to(_shown.x, _shown.y, _tip, 0.12, dt)
	return _over(_shown.x, _spot + Vector3.UP * HIGH + f.cook.facing() * (Vector3(0.27, 0, 0.12) if it.card.has("two") else Vector3(0.10, 0, 0)))


## a click pours the water off by itself. Without water a click only puts it down there: nobody throws rice away with a slip of the finger
func end(moved: float, seconds: float) -> void:
	if _wet and seconds <= 0.25 and moved <= 0.05:
		_own = 0.0
		return
	super.end(moved, seconds)


func busy() -> bool:
	return _own >= 0.0


## a scoop and a sack have no wall that holds water: they go over like where one pours grain
func _over(tip: float, place := Vector3.INF) -> Transform3D:
	if Hollow.of(f.hand().held) != null:
		return super._over(tip, place)
	if _dry == null:
		_dry = preload("res://input/jobs/grain_pour.gd").new()
		_dry.f = f
	return _dry._over(tip, place)


var _dry: HandJob
