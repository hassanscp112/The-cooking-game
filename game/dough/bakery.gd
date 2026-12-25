class_name Bakery
extends Node
## Flour, dough, bread and noodles: what they need besides the things themselves. Lays its tools on the table, lets a pin roll out what
## is under it, and tells friends what was done to a dough. Only what the hands do travels, never shapes: everyone's dough does the same with it.

const PIN := 39000               # numbers of what lies here at the start: under Pantry.FIRST, over those of the players
const THICK := 0.021             # the pin

var kitchen: Kitchen
var _rolls := {}                 # pin id -> where it was, for its turning
var _tell := {}                  # dough id -> seconds until the host's shape counts


func _ready() -> void:
	kitchen.make("pin", PIN, Transform3D(Basis(Vector3.UP, 0.05), Vector3(-0.98, Kitchen.TOP + 0.0225, -0.09)))


func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 2:
		return
	for it in kitchen.items:
		if it.kind == "pin" and it.holders and it.mine():
			for d in kitchen.items:
				if d is Dough and d.lies():
					d.pinned(it.global_transform * Vector3(-0.23, 0, 0), it.global_transform * Vector3(0.23, 0, 0), THICK)


func _process(dt: float) -> void:
	for id: int in _tell.keys():
		_tell[id] -= dt
		if _tell[id] <= 0.0:
			_tell.erase(id)
			if kitchen.thing(id) is Dough:
				kitchen.press_end(kitchen.thing(id))
	for it in kitchen.items:                                 # a pin that goes over the table turns, whoever holds it
		if it.kind == "pin" and it.holders:
			var p := it.global_position
			var was: Vector3 = _rolls.get(it.id, p)
			_rolls[it.id] = p
			var way := it.global_basis.x.cross(Vector3.UP).normalized()
			if p.y < Kitchen.TOP + 0.09 and absf(it.global_basis.x.y) < 0.2:
				it.skin.rotation.x -= (p - was).dot(way) / THICK


## something is done to a dough, here and at everybody's table
##   roll  [ax, az, bx, bz, low, move x, move z, thick]
##   edge  [way x, way z]      by  [metres]      let  [metres, and then turned by]
func act(d: Dough, what: String, with: Array) -> void:
	_do(d, what, with)
	tell(d, what, with)


func tell(d: Dough, what: String, with: Array) -> void:
	if kitchen.linked() and multiplayer.get_peers():
		_hear.rpc(d.id, what, with)


## a moment after the last touch the host's shape counts for everybody
func done(d: Dough) -> void:
	_tell[d.id] = 0.3


const NEEDS := {roll = 8, edge = 2, by = 1, let = 2}


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear(id: int, what: String, with: Array) -> void:
	if not kitchen.thing(id) is Dough or with.size() != NEEDS.get(what, -1):
		return
	for k in with:
		if not (k is float or k is int) or not is_finite(k) or absf(k) > 2.0:
			return
	_do(kitchen.thing(id), what, with, true)


func _do(d: Dough, what: String, w: Array, far := false) -> void:
	match what:
		"roll":
			var from := Vector2(w[0], w[1])
			var to := Vector2(w[2], w[3])
			if from.distance_to(to) > 0.1 and w[7] > 0.004 and w[7] < 0.06:
				d.roll(from, to, w[4], Vector2(w[5], w[6]).limit_length(0.08), w[7])
		"edge":
			if Vector2(w[0], w[1]).length() > 0.5:
				d.take_edge(Vector2(w[0], w[1]))
		"by":
			d.fold_to(w[0], far)
		"let":
			d.fold_to(w[0])
			d.let_edge()
			d.spin(w[1])
