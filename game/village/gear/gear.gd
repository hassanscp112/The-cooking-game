class_name GearBarn
extends Node3D
## What answers in the gear maker's barn when somebody walks in, without a button and without a word:
##   the ladles and lids on the pole over the gate and along the counter swing and knock when one goes under them
##   the stations on their ropes sway when one comes close
##   the board beside the hearth gives way under the feet: the bellows breathe out and the embers flare up
## Only for the eye and the ear. Every device works it out from where the cooks are, so nothing is sent. The pieces come from tools/shops/room_gear.py.

const PULL := 9.8
const NEAR := 0.62                                           # metres: so near the feet pass below something and it is brushed
const SWAYS := 1.15                                          # and so near to a station
const CLINK := 0.16                                          # radians between two neighbours: they knock against each other
const ROWS := 2
const DOWN := 0.10                                           # radians the board goes down
const FLARE := 1.9                                           # how much brighter the embers get
const KNOCKS := {copper = "ladles", iron = "ladles"}

var about := {}                                              # the barn's entry in village.json
var shop: Shops                                              # its inside, the village hangs it in before it calls this
var kitchen: Kitchen
var _hung := []                                              # {node, long, row, a: Vector2 how far it hangs out to x and z, v: how fast}
var _sway := {}                                              # id of a station -> the same
var _bellows: MeshInstance3D
var _pedal: MeshInstance3D
var _board := Transform2D()                                  # where the board lies, seen from above
var _press := 0.0                                            # 0 nobody stands on it .. 1
var _full := 1.0                                             # how full of air the bellows are
var _heat := 0.0                                             # 0 the embers sleep .. 1
var _was := {}                                               # cook -> where they were
var _quiet := 0.0
var _look := 0.0
var _fire: OmniLight3D
var _fire_was := 0.0
var _sparks: Sparks


func _ready() -> void:
	if shop == null and get_parent() is Village:
		shop = get_parent().shops.get("gear")
	if shop == null:
		set_process(false)
		return
	Sfx.learn("res://village/sound/")
	Sfx.learn("res://kebab/sound/")                          # one stroke of a fan: so the bellows breathe
	for k: String in shop.about.get("swings", {}):
		var s: Array = shop.about.swings[k]
		var m := _piece(k)
		_hung.append({node = m, long = float(s[0]), row = int(s[2]), of = String(s[1]), a = Vector2.ZERO, v = Vector2.ZERO})
	for id: String in Shops.HANG:
		if Shops.HANG[id].has("ties"):
			_sway[id] = {long = 2.6, a = Vector2.ZERO, v = Vector2.ZERO}
	_bellows = _piece("Bellows")
	_pedal = _piece("Pedal")
	for c in shop.get_children():
		if c is OmniLight3D and c.light_color == Color("ffad6b"):
			_fire = c
			_fire_was = c.light_energy
	_sparks = Sparks.new()
	_sparks.position = Shops._v(shop.about.marks.embers[0])
	add_child(_sparks)
	_breathes()


func _piece(called: String) -> MeshInstance3D:
	shop._skin(self, Shops._model("gear", called), called)
	var m: MeshInstance3D = get_child(-1)
	m.visibility_range_end = Shops.FAR                       # the plainer room has them too, hanging still
	var at: Array = shop.about.marks[called.to_lower()]
	m.position = Shops._v(at[0])
	m.rotation.y = deg_to_rad(at[1])
	return m


func _process(dt: float) -> void:
	if not shop.is_visible_in_tree():
		visible = false
		return
	visible = true
	dt = minf(dt, 0.05)
	_look -= dt
	if kitchen == null and _look < 0.0:
		_look = 1.0
		var s := get_tree().root.find_child("Stall_gear", true, false)
		if s:
			kitchen = s.kitchen
	_quiet -= dt
	var feet := []                                           # [where somebody stands in here, how fast they go]
	if kitchen:
		for c: Cook in kitchen.cooks.values():
			var p := shop.global_transform.affine_inverse() * Vector3(c.place.x, shop.global_position.y, c.place.y)
			var on := Vector2(p.x, p.z)
			var v: Vector2 = (on - _was.get(c, on)) / dt
			_was[c] = on
			if absf(p.x) < 9.0 and absf(p.z) < 8.0:
				feet.append([on, v.limit_length(7.0)])
	moves(feet, dt)


## one step of everything. feet: [[where in the room, how fast], ...]; a test calls it too
func moves(feet: Array, dt: float) -> void:
	for h: Dictionary in _hung:
		var at := Vector2(h.node.position.x, h.node.position.z)
		var reach := NEAR if h.row == 0 else 0.95            # one doesn't walk under the row at the counter, one leans to it
		for f: Array in feet:
			var near: float = 1.0 - (f[0] as Vector2).distance_to(at) / reach
			if near > 0.0:
				h.v += (f[1] as Vector2) * near * dt * 5.5 / (0.5 + h.long)
		_swings(h, dt, 0.55)
		(h.node as Node3D).basis = Basis(Vector3.BACK, h.a.x) * Basis(Vector3.RIGHT, -h.a.y)
	for i in range(1, _hung.size()):
		var a: Dictionary = _hung[i - 1]
		var b: Dictionary = _hung[i]
		if a.row != b.row:
			continue
		var along: float = (b.a.x - a.a.x) if a.row == 0 else (b.a.y - a.a.y)
		var hard: float = (a.v - b.v).length()
		if along < -CLINK and hard > 0.5:                    # they meet: each takes some of the other's speed
			var v: Vector2 = a.v
			a.v = a.v.lerp(b.v, 0.6)
			b.v = b.v.lerp(v, 0.6)
			_knocks(b.node, hard)
		elif hard > 2.4 and _quiet < 0.0:
			_knocks(b.node, hard * 0.6)
	for id: String in _sway:
		var h: Dictionary = _sway[id]
		var n: Node3D = shop.hung.get(id)
		if n == null or not n.visible:
			continue
		var at := Vector2(n.position.x, n.position.z)
		for f: Array in feet:
			var near: float = 1.0 - ((f[0] as Vector2).distance_to(at) - 0.45) / SWAYS
			if near > 0.0:
				h.v += (f[1] as Vector2) * near * dt * 0.16
		if h.a.length() + h.v.length() < 0.0012:
			continue
		var before: float = h.a.x
		_swings(h, dt, 0.30)
		if signf(before) != signf(h.a.x) and h.v.length() > 0.035 and _quiet < 0.0:
			_quiet = 0.5
			Sfx.play("timber", n.global_position + Vector3.UP * 2.0, clampf(h.v.length() * 2.5, 0.08, 0.35))
		shop.sways(id, h.a.limit_length(0.06))
	_blows(feet, dt)


func _swings(h: Dictionary, dt: float, rubs: float) -> void:
	h.v += -h.a * (PULL / h.long) * dt
	h.v *= exp(-rubs * dt)
	h.a = (h.a + h.v * dt).limit_length(0.85)


func _knocks(n: Node3D, hard: float) -> void:
	if _quiet > 0.0:
		return
	_quiet = randf_range(0.09, 0.22)
	Sfx.play("ladles", n.global_position - Vector3.UP * 0.3, clampf(hard * 0.11, 0.05, 0.42), randf_range(0.95, 1.3))


# ------------------------------------------------------------ the bellows

func _blows(feet: Array, dt: float) -> void:
	var on := false
	for f: Array in feet:
		var p: Vector2 = (f[0] as Vector2) - Vector2(_pedal.position.x, _pedal.position.z)
		on = on or (absf(p.x) < 0.34 and p.y > 0.05 and p.y < 1.22)
	var was := _press
	_press = move_toward(_press, float(on), dt * (4.5 if on else 1.6))
	if on and was < 0.5 and _press >= 0.5 and _full > 0.35:
		Sfx.play("wood", _pedal.global_position + Vector3(0, 0.1, 0), 0.5, 0.85)
		Sfx.play("fan", _bellows.global_position, 1.1, 0.7)
		_sparks.fly(10 + int(16.0 * _full))
	if not on and was > 0.6 and _press <= 0.6:
		Sfx.play("leather", _bellows.global_position, 0.6, 0.8)
	var out := 0.0
	if on:
		out = minf(_full, dt * 2.0)
		_full -= out
	else:
		_full = move_toward(_full, 1.0, dt * 0.75)
	_heat = clampf(_heat + out * 1.15 - dt * 0.22 * _heat, 0.0, 1.0)
	_breathes()


func _breathes() -> void:
	_pedal.rotation.x = DOWN * smoothstep(0.0, 1.0, _press) - 0.05
	_bellows.scale.y = lerpf(0.42, 1.0, smoothstep(0.0, 1.0, _full))
	var t := Time.get_ticks_msec() * 0.001
	var glow := 1.0 + 0.10 * sin(t * 1.9) + 0.06 * sin(t * 5.3 + 1.0) + FLARE * _heat * (0.9 + 0.1 * sin(t * 13.0))
	shop.paint.set_shader_parameter("embers", glow)
	if _fire:
		_fire.light_energy = _fire_was * glow


## a handful of sparks that go up into the hood
class Sparks extends MultiMeshInstance3D:
	const MANY := 28
	var _s := []                                             # [where, how fast, how long still]
	var _up := 0

	func _init() -> void:
		name = "Sparks"
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.016
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color(1.0, 0.62, 0.22)
		q.material = m
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = q
		multimesh.instance_count = MANY
		multimesh.visible_instance_count = 0
		custom_aabb = AABB(Vector3(-0.6, -0.1, -0.6), Vector3(1.2, 1.8, 1.2))
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layers = 2

	func fly(n: int) -> void:
		for i in n:
			if _s.size() < MANY:
				_s.append([Vector3(randf_range(-0.22, 0.22), 0.02, randf_range(-0.22, 0.22)), Vector3(randf_range(-0.25, 0.25), randf_range(0.9, 2.1), randf_range(-0.25, 0.25)), randf_range(0.35, 0.95)])

	func _process(dt: float) -> void:
		if _s.is_empty() and multimesh.visible_instance_count == 0:
			return
		_s = _s.filter(func(q: Array) -> bool: return q[2] > 0.0)
		for i in _s.size():
			var q: Array = _s[i]
			q[1] += Vector3(randf_range(-3.0, 3.0), -0.6, randf_range(-3.0, 3.0)) * dt
			q[0] += q[1] * dt
			q[2] -= dt
			multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * clampf(q[2] * 2.5, 0.2, 1.0)), q[0]))
		multimesh.visible_instance_count = _s.size()
