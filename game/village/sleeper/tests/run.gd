extends Node3D
## Does the long low house notice who walks through it?   godot --headless --fixed-fps 60 res://village/sleeper/tests/run.tscn     (2 s)

var house: Node3D
var bad := 0


func _ready() -> void:
	house = load("res://village/sleeper/sleeper.gd").new()
	add_child(house)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.6, 6)
	cam.make_current()
	Day.hour = 14.0
	Night.people.clear()
	for i in house._lift.size():
		house._lift[i] = house._by_day(i)
	await _wait(6.0)
	_says(house._start > 5.0, "alone nobody startles")
	var most := 0.0
	var least := 1.0
	for i in 400:
		await get_tree().process_frame
		most = maxf(most, house._full)
		least = minf(least, house._full)
	_says(most > 0.95 and least < 0.05, "the quilts go up and down: %.2f to %.2f" % [least, most])
	_says(house._swing.lamp[0].length() < 0.02, "the lamp hangs still")
	var was: float = house._lift[0]
	await _walk(Vector3(-2.0, -0.3, 8.0), Vector3(-2.0, -0.3, 4.6))
	await _wait(2.0)
	_says(house._lift[0] > was + 0.25 and house._lift[3] < was + 0.05, "one mat lifts for whoever stands before it: %.2f to %.2f" % [was, house._lift[0]])
	await _walk(Vector3(1.35, 0, 4.0), Vector3(1.0, 0, 0.6))
	var swung := 0.0
	house._start = 99.0
	await _walk(Vector3(1.0, 0, 0.6), Vector3(0.6, 0, -1.0))
	swung = house._swing.lamp[0].length()
	_says(swung > 0.01, "the lamp swings when one passes: %.3f" % swung)
	_says(house._start > 50.0, "but whoever sleeps sleeps on")
	await _walk(Vector3(0.6, 0, -1.0), Vector3(-1.15, 0, 0.55))
	_says(house._start < 1.0, "the board creaks, the breath stops")
	await _wait(1.0)
	_says(house._full > 0.9, "and is held")
	await _wait(6.0)
	_says(house._start > 5.0, "then all goes on, although one still stands there")
	Day.hour = 23.0
	Night.people.clear()
	await _wait(6.0)
	_says(Array(house._lift).max() < 0.2, "at night the mats are down: %.2f" % Array(house._lift).max())
	cam.position.z = 60.0
	await _wait(0.2)
	_says(not house._inside.visible, "from far away the room is not drawn")
	print("all good" if bad == 0 else "%d BAD" % bad)
	get_tree().quit(mini(bad, 1))


func _says(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok " if ok else "BAD", what])
	bad += int(not ok)


func _wait(secs: float) -> void:
	for i in int(secs * 60.0):
		await get_tree().process_frame


func _walk(a: Vector3, b: Vector3) -> void:
	var n := ceili(a.distance_to(b) / 3.9 * 60.0)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		Night.people = PackedVector4Array([Vector4(p.x, p.y, p.z, 1.6)])
		await get_tree().process_frame
