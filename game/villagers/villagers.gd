class_name Villagers
extends Node3D
## Everybody of the village who isn't behind a counter. One call moves them in:
##   Villagers.move_in(places, kitchen)       under the kitchen, so that cooks walk round them (people())
## `places` is village.json (VillageLand.info()). A place in it is {at: [x, y, z], face}: +z turned by `face` is where one looks. Used of it are
##   seats     the first one is the knitter's, on the one with the name "view" the raker rests in the afternoon            raking   where the leaves lie, [x, y, z]
##   loops     "children": where they run, closed; if there is none, "round the houses"
##   water     where the carrier kneels, and the level of the water              doors    before each door, looking at it
## Whatever is missing, its villager stays away.

const LIVES := {knitter = "sleeper", raker = "washer", carrier = "keeper"}      # who is at home where

var kitchen: Kitchen
var chase: Chase


static func move_in(places: Dictionary, kitchen_: Kitchen) -> Villagers:
	var v := Villagers.new()
	v.name = "Villagers"
	v.kitchen = kitchen_
	kitchen_.add_child(v)
	kitchen_.parts.append(v)
	v._moves_in(places)
	return v


func _moves_in(w: Dictionary) -> void:
	var lane := PackedVector2Array()
	var loops: Dictionary = w.get("loops", {})
	for p: Array in loops.get("children", loops.get("round the houses", [])):
		lane.append(Vector2(p[0], p[2]))
	var doors := _doors(w)
	Lanes.covers(_reach(w, lane))
	if w.get("seats"):
		var s := _spot(w.seats[0])
		var k := Knitter.new(511)
		_settle(k, "knitter", doors)
		k.sits_at(s.origin, Body.yaw_to(-s.basis.z), w.seats[0].high)
		k.begin()
	if w.has("raking"):
		var r := Raker.new(512)
		_settle(r, "raker", doors)
		r.rakes_at(Vector3(w.raking[0], w.raking[1], w.raking[2]), 0.0)
		for p: Dictionary in w.get("seats", []):
			if p.get("name") == "view":
				var s := _spot(p)
				r.rests_on(s.origin, Body.yaw_to(-s.basis.z), p.high)
		r.begin()
	if w.has("water"):
		var c := Carrier.new(513)
		var to: Array[Transform3D] = []
		for name_: String in doors:
			var p: Vector3 = doors[name_].origin
			if name_ not in ["butcher", "grocery", "gear", LIVES.carrier] and Clearing.room_at(Vector2(p.x, p.z)) > 0.0:
				to.append(doors[name_])
		_settle(c, "carrier", doors)
		var s := _spot(w.water)
		c.fetches(s.origin, Body.yaw_to(-s.basis.z), w.water.level, to)
		c.begin()
	if lane.size() > 3:
		chase = Chase.new()
		add_child(chase)
		var at_home: Array[Transform3D] = []
		for name_: String in ["butcher", "grocery"]:
			if doors.has(name_):
				at_home.append(doors[name_])
		chase.plays(lane, at_home, kitchen)


## everything they walk to
static func _reach(w: Dictionary, lane: PackedVector2Array) -> Rect2:
	var at := Array(lane)
	for p: Dictionary in (w.get("doors", {}) as Dictionary).values() + w.get("seats", []) + ([w.water] if w.has("water") else []):
		at.append(Vector2(p.at[0], p.at[2]))
	if w.has("raking"):
		at.append(Vector2(w.raking[0], w.raking[2]))
	var out := Rect2(at[0], Vector2.ZERO) if at else Rect2()
	for p: Vector2 in at:
		out = out.expand(p)
	return out


func _settle(v: Neighbour, kind: String, doors: Dictionary) -> void:
	v.dress(Figure.build(kind), kind)
	v.kitchen = kitchen
	var at_home: Variant = doors.get(LIVES[kind])
	if at_home != null:
		v.door = (at_home as Transform3D).origin
		v.door_yaw = Body.yaw_to(-(at_home as Transform3D).basis.z)
	add_child(v)


## -Z looks where one looks
static func _spot(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(p.face) + PI), Vector3(p.at[0], p.at[1], p.at[2]))


static func _doors(w: Dictionary) -> Dictionary:
	var out := {}
	for name_: String in w.get("doors", {}):
		out[name_] = _spot(w.doors[name_])
	for h: Dictionary in w.get("houses", []):                                # the shops: before their open door
		for o: Dictionary in h.get("openings", []):
			if not out.has(h.name) and o.side == "front" and o.kind in ["door", "gate"]:
				var turn := Basis(Vector3.UP, deg_to_rad(h.turn))
				out[h.name] = Transform3D(turn, Vector3(h.at[0], h.at[1], h.at[2]) + turn * Vector3((o.from + o.to) * 0.5, 0, h.inside[1] * 0.5 + h.wall + 0.55))
	return out


## x, z, how far a cook keeps away, and the top of the hood: see core/stride.gd and input/flat_hands.gd
func people() -> PackedVector4Array:
	var out := PackedVector4Array()
	for v in Villager.everybody:
		if v.visible and v.is_inside_tree():
			out.append(Vector4(v.global_position.x, v.global_position.z, 0.54 if not Figure.of(v.kind, "child") else 0.42, v.top()))
	return out
