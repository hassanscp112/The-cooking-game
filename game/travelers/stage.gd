class_name Stage
extends Node
## Tries out the travelers in the running game: you stand at the cart at night, and they come.
## What a traveler does to the place itself also lives here: lamps that shrink back, a cook who gets a nudge.

const ALL := {witch = "res://travelers/witch.gd"}
const PLACE := {witch = Vector2(-0.86, 0.74)}

var main: Main
var who: Traveler
var _lamps := []                       # [light, its own strength]
var _fear := 0.0                       # 0 the lamps burn as always, 1 nearly out
var _want := 0.0
var _hit := Soft.new(0.0, 3.4, 0.38)
var _t := 0.0


## puts a traveler at the cart and the cook opposite
static func bring(main_: Main, name_: String) -> Traveler:
	var s := Stage.new()
	s.main = main_
	main_.add_child(s)
	return s.put(name_)


func put(name_: String) -> Traveler:
	if who:
		who.queue_free()
	who = load(ALL[name_]).new()
	var at: Vector2 = PLACE[name_]
	who.position = Vector3(at.x, 0, at.y)
	main.world.add_child(who)
	var me := main.kitchen.my_cook()
	me.place = Vector2(at.x, -1.12)
	me.yaw = PI
	me.pitch = -0.10
	who.eyes = func() -> Vector3: return Vector3(me.place.x, 1.64, me.place.y)
	who.bump.connect(func(strength: float) -> void: _hit.speed -= 0.9 * strength)
	who.omen.connect(func(strength: float) -> void: _want = strength)
	return who


func _ready() -> void:
	for l in main.world.find_children("*", "Light3D", true, false):
		if not (l is DirectionalLight3D and l.light_energy < 0.1):
			_lamps.append([l, l.light_energy])


func _process(dt: float) -> void:
	_t += dt
	_fear = move_toward(_fear, _want, dt * (1.6 if _want > _fear else 0.5))
	var weak := 1.0 - 0.62 * _fear * (0.86 + 0.14 * sin(_t * 23.0) * sin(_t * 7.3 + 1.0))
	for l in _lamps:
		l[0].light_energy = l[1] * weak
	Paint.mat(Cards.KIT_PAINT, 1.6).set_shader_parameter("glow", 1.6 * weak)
	if who and who.has_method("lamps"):
		who.lamps(weak)
	var cam := main.kitchen.my_cook().camera if main.kitchen.my_cook() else null
	if cam:
		cam.v_offset = _hit.follow(0.0, dt)
