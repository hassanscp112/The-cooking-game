class_name Showing
extends Acts
## "Look, this one": your own sign on what you look at, and everybody at the cart sees it for a few seconds, from wherever they are. The middle mouse
## button or C, the arrow down on a controller, a small button on a phone while a friend is there. hud.gd draws it.
## On a thing it stays when somebody carries that away. Everybody has one sign: the next one takes its place.

const STAYS := 6.0               # seconds
const FAR := 45.0
const AGAIN := 0.25              # nobody needs them faster than this
const HIGH := 0.06               # so far over it

var all := {}                    # cook -> {kind, id, at, word, t}. kind: "thing", "traveler", "cook" or "place"; at: where, or so far beside that
var _since := 9.0


static func at(kitchen_: Kitchen) -> Showing:
	return kitchen_.get_node_or_null("Showing") as Showing


## what the dot is on
func press() -> void:
	if _since < AGAIN:
		return
	var what := look()
	if what:
		_since = 0.0
		act("show", [what.kind, what.id, what.at, what.word])


func look() -> Dictionary:
	var f := kitchen.flat
	var c := kitchen.my_cook()
	if f == null or c == null:
		return {}
	if is_instance_valid(f.over) and not f.over.holders.any(func(h: Hand) -> bool: return h.cook == c) and f.state in [FlatHands.FREE, FlatHands.CARRY]:
		return _thing(f.over)
	var a := c.camera.global_position
	var n := -c.camera.global_basis.z
	var hit := c.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * FAR, FlatHands.SEE, f._own()))
	var far := a.distance_to(hit.position) if hit else FAR
	var body := _body(a, n, far)
	if body:
		return body
	if hit.is_empty():
		return {}
	if hit.collider is Item:
		return _thing(hit.collider)
	if hit.collider is Pantry.Crate:
		var gives: Item = hit.collider.gives(hit.position)
		return {kind = "place", id = 0, at = hit.position, word = Names.of(gives)}
	return {kind = "place", id = 0, at = hit.position, word = ""}


func _thing(it: Item) -> Dictionary:
	return {kind = "thing", id = it.id, at = Vector3.ZERO, word = Names.of(it)}


## a friend or a traveler on that line, nearer than this
func _body(a: Vector3, n: Vector3, far: float) -> Dictionary:
	var best := {}
	var g := kitchen.get_node_or_null("Guests") as Guests
	var who := []
	for c: Cook in kitchen.cooks.values():
		if not c.local:
			who.append(["cook", c.peer, c.head + Vector3.DOWN * 0.9, c.head, c.title])
	for m: int in g.who if g else {}:
		var t: Traveler = g.who[m]
		if t.visible:
			who.append(["traveler", m, t.global_position + Vector3.UP * 0.2, t.puppet.joint("head"), ""])
	for w: Array in who:
		var p := Geometry3D.get_closest_points_between_segments(a, a + n * far, w[2], w[3])
		if p[0].distance_to(p[1]) < 0.28 and a.distance_to(p[0]) < far:
			far = a.distance_to(p[0])
			best = {kind = w[0], id = w[1], at = Vector3.ZERO, word = w[4]}
	return best


func _may_show(_who: int, kind: String, _id: int, at_: Vector3, _word: String) -> bool:
	return kind in ["thing", "traveler", "cook", "place"] and at_.is_finite()


func _do_show(who: int, kind: String, id: int, at_: Vector3, word: String) -> void:
	all[who] = {kind = kind, id = id, at = at_, word = word.left(28), t = 0.0}
	var p := place(all[who])
	if p == Vector3.INF:
		all.erase(who)
		return
	Sfx.play("knock", p, 0.5, 1.5)
	if who != kitchen.me():                                  # far off one hears nothing of that: once more, at the own ear
		var me := kitchen.my_cook()
		if me:
			Sfx.play("knock", me.head - me.facing().z * 0.4, 0.22, 1.5)


## where it points, in the world. INF: that is gone
func place(s: Dictionary) -> Vector3:
	match s.kind:
		"thing":
			var it := kitchen.thing(s.id)
			if it == null:
				return Vector3.INF
			return top_of(it) + Vector3.UP * HIGH
		"traveler":
			var g := kitchen.get_node_or_null("Guests") as Guests
			var t: Traveler = g.who.get(s.id) if g else null
			return t.puppet.joint("head") + Vector3.UP * 0.34 if t else Vector3.INF
		"cook":
			var c: Cook = kitchen.cooks.get(s.id)
			return c.head + Vector3.UP * 0.34 if c and not c.local else c.head + c.facing() * Vector3(0, -0.3, -0.7) if c else Vector3.INF
	return s.at + Vector3.UP * HIGH


## the middle of its upper end, however it lies
static func top_of(it: Item) -> Vector3:
	if it.skin.mesh == null:
		return it.global_position
	var box := it.skin.global_transform * it.skin.mesh.get_aabb()
	var mid := box.get_center()
	return Vector3(mid.x, minf(box.end.y, it.kitchen.rim_of(it)) if it.is_vessel() else box.end.y, mid.z)


func pack() -> Dictionary:
	return {}


func unpack(_w: Dictionary) -> void:
	all.clear()


func _process(dt: float) -> void:
	_since += dt
	for who: int in all.keys():
		all[who].t += dt
		if all[who].t > STAYS or not kitchen.cooks.has(who) or place(all[who]) == Vector3.INF:
			all.erase(who)
