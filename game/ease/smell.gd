class_name Smell
extends Node
## You smell it when something burns while you look elsewhere: hud.gd draws a small flame at the edge of the picture, on that side.
## Only for what still gets darker. What lies in the picture you see by yourself. No numbers, no bar.
## A part whose food isn't in Morsels answers `burning()` with a list of [any key, place, how brown, see Browning].

const EVERY := 0.4               # seconds between two looks
const FAR := 14.0
const SOON := 0.76               # as brown as this it is time to go there
const NOW := 0.95                # and here it burns
const HOLDS := 4.0               # it got no darker for so long: somebody took it off
const STEP := 0.008

var kitchen: Kitchen
var found := []                  # [place, 0 soon .. 1 it burns]
var _seen := {}                  # key -> [how brown it was, seconds since it got darker]
var _t := 0.0


func _process(dt: float) -> void:
	_t += dt
	if _t < EVERY:
		return
	found = look(_t) if Settings.now.smell and kitchen.my_cook() else []
	_t = 0.0


func look(dt: float) -> Array:
	var here := kitchen.my_cook().camera.global_position
	var out := []
	var now := {}
	for s: Array in _all():
		var was: Array = _seen.get(s[0], [s[2], 99.0])
		var age: float = was[1] + dt
		var had: float = was[0]
		if s[2] > had + STEP:
			had = s[2]
			age = 0.0
		elif s[2] < had - STEP:
			had = s[2]
			age = 99.0
		now[s[0]] = [had, age]
		if age < HOLDS and s[2] >= SOON and here.distance_to(s[1]) < FAR:
			var much := clampf((s[2] - SOON) / (NOW - SOON), 0.0, 1.0)
			var near := out.filter(func(o: Array) -> bool: return o[0].distance_to(s[1]) < 0.6)      # eight pieces in one pan are one smell
			if near:
				near[0][1] = maxf(near[0][1], much)
			else:
				out.append([s[1], much])
	_seen = now
	return out


func _all() -> Array:
	var out := []
	var all := Morsels.at(kitchen)
	for id: int in all.all if all else {}:
		var m: Morsel = all.all[id]
		var dark := maxf(m.brown, 0.62 + m.black * 1.1 if m.black > 0.05 else 0.0)
		if dark > 0.5:
			_add(out, id, id, dark)
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	for id: int in soup.stew.stuck if soup else {}:                 # on the bottom of the pot
		_add(out, "s%d" % id, id, 0.62 + float(soup.stew.stuck[id]))
	var rice := kitchen.get_node_or_null("Grains") as Grains
	for id: int in rice.lots if rice else {}:
		_add(out, "g%d" % id, id, rice.lots[id].crust)
	var pizzas := kitchen.get_node_or_null("Pizzas") as Pizzas
	for id: int in pizzas.all if pizzas else {}:
		var b: PackedFloat32Array = pizzas.all[id].brown
		var sum := 0.0
		for v in b:
			sum += v
		_add(out, "p%d" % id, id, sum / maxi(b.size(), 1))
	for p: Node in kitchen.who("burning"):
		out.append_array(p.burning())
	return out


func _add(out: Array, key: Variant, id: int, dark: float) -> void:
	var it := kitchen.thing(id)
	if it and it.holders.is_empty() and dark > 0.5:
		out.append([key, it.global_position, dark])


## Where on the glass its sign stands: at the edge on that side, or INF, it is in the picture
static func edge(cam: Camera3D, p: Vector3, room: Rect2) -> Vector2:
	var q := cam.global_transform.affine_inverse() * p
	var all := Vector2(cam.get_viewport().get_visible_rect().size)
	if q.z < -0.05:
		var on := cam.unproject_position(p) / all
		if on.x > 0.03 and on.x < 0.97 and on.y > 0.03 and on.y < 0.97:
			return Vector2.INF
	var way := Vector2(q.x, -q.y)
	if q.z > 0.0:                                            # behind you: on the side where you get there sooner
		way = Vector2(1.0 if q.x >= 0.0 else -1.0, 0.0)
	way = way.normalized() if way.length() > 0.001 else Vector2.RIGHT
	var half := room.size * 0.5
	return room.get_center() + way * minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
