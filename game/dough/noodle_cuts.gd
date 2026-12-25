class_name NoodleCuts
extends Node
## Noodles cut from a folded sheet: which dough the knife is in, what friends are told about it, and how the strips become a bundle of noodles.
## A child of the Bakery.

const ALONE := 3.0               # seconds without a cut, and the pack is a dough and a heap of strips again, also if the cook has left

var bakery: Bakery
var kitchen: Kitchen
var strips: Array[int] = []      # every pack that lies somewhere


func set_up(in_bakery: Bakery) -> void:
	bakery = in_bakery
	kitchen = bakery.kitchen
	name = "NoodleCuts"


static func at(k: Kitchen) -> NoodleCuts:
	return k.get_node_or_null("Bakery/NoodleCuts") as NoodleCuts


func _process(_dt: float) -> void:
	for id in strips.duplicate():
		var s := kitchen.thing(id) as Ribbons
		if s == null:
			strips.erase(id)
		elif s.dough_id:
			var d := kitchen.thing(s.dough_id) as Dough
			if d:
				_hide_cut(d, s)
			if kitchen.host() and s.idle > ALONE:
				finish(s)
		elif kitchen.host() and s.ready_to_go():             # only one of the players may do that
			bundle(s)


## the dough's own picture ends where the knife is
func _hide_cut(d: Dough, s: Ribbons) -> void:
	var u := Vector2(s.global_basis.x.dot(d.global_basis.x), s.global_basis.x.dot(d.global_basis.z)) * -s.way
	d._mat.set_shader_parameter("crop", Vector4(u.x, u.y, -s.now_at() * s.way, 1.0) if s.cuts else Vector4.ZERO)


## a knife is about to slice noodles off a folded sheet, `towards` +1 or -1 along the row
func begin(d: Dough, towards: float) -> Ribbons:
	var id := kitchen.new_id()
	var s := Ribbons.new()
	var at_ := s.take(d, towards)
	var data := s.pack()
	s._lies.free()
	s.free()
	if bakery._friends():
		_hear_begin.rpc(id, at_, data)
	return _begin(id, at_, data)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_begin(id: int, at_: Transform3D, data: PackedByteArray) -> void:
	if kitchen.thing(id) == null and at_.is_finite() and data.size() < 9000:
		_begin(id, at_, data)


func _begin(id: int, at_: Transform3D, data: PackedByteArray) -> Ribbons:
	var s: Ribbons = kitchen.make("ribbons", id, at_)
	s.freeze = true
	s.unpack(data)
	return s


func slice(s: Ribbons, x: float) -> void:
	x = snappedf(x, 0.0001)
	if bakery._friends():
		_hear_slice.rpc(s.id, x)
	s.slice(x)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_slice(id: int, x: float) -> void:
	var s := kitchen.thing(id) as Ribbons
	if s and is_finite(x) and s.dough_id and s.slice(x):
		Sfx.play("knife_soft", s.global_transform * Vector3(x, 0.01, 0), 0.4, randf_range(0.95, 1.1))


## the knife is out: what is left of the sheet is a dough by itself again
func finish(s: Ribbons) -> void:
	if bakery._friends():
		_hear_finish.rpc(s.id)
	_finish(s)
	var d := kitchen.thing(_was) as Dough
	if d:
		bakery.done(d)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_finish(id: int) -> void:
	var s := kitchen.thing(id) as Ribbons
	if s and s.dough_id:
		_finish(s)


var _was := 0

func _finish(s: Ribbons) -> void:
	_was = s.dough_id
	var d := kitchen.thing(s.dough_id) as Dough
	s.dough_id = 0
	s.idle = 0.0
	if d:
		var at_ := d.global_transform.affine_inverse() * (s.global_transform * Vector3(s.now_at(), 0, 0))
		var n := d.global_basis.inverse() * (s.global_basis.x * -s.way)
		d._mat.set_shader_parameter("crop", Vector4.ZERO)
		if s.cuts and not d.crop_off(Vector2(at_.x, at_.z), Vector2(n.x, n.z).normalized(), s.share()):
			kitchen._vanish(d.id, false)
	if s.cuts.is_empty():
		kitchen._vanish(s.id, false)


# ---------------------------------------------------------------- shaken up

func toss(s: Ribbons, x: float, much: float) -> void:
	x = snappedf(x, 0.001)
	much = snappedf(much, 0.001)
	if bakery._friends():
		_hear_toss.rpc(s.id, x, much)
	s.toss(x, much)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_toss(id: int, x: float, much: float) -> void:
	var s := kitchen.thing(id) as Ribbons
	if s and is_finite(x) and is_finite(much):
		s.toss(x, clampf(much, 0.0, 1.0))


## All of them lie loose: from here on they are a bundle of noodles like any other
func bundle(s: Ribbons) -> Item:
	var b := Noodles.make(kitchen, s.global_transform, s.what())
	if bakery._friends():
		_hear_bundled.rpc(s.id)
	s.melt()
	kitchen._vanish(s.id, false)
	return b


@rpc("authority", "reliable", "call_remote", 4)
func _hear_bundled(id: int) -> void:
	if kitchen.thing(id) is Ribbons:
		(kitchen.thing(id) as Ribbons).melt()
		kitchen._vanish(id, false)
