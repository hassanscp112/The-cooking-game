extends Node3D
## The two bridges: is it wood under the feet where one sees wood, can feet get everywhere they should, and does the wheel lift its stone?
##   godot --headless --fixed-fps 60 res://tests/village_bridges.tscn

var bad := 0


func _says(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print("ok   " if ok else "BAD  ", what)


func _ready() -> void:
	var place := Clearing.new()
	add_child(place)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(172, 7.5, 86)
	cam.make_current()
	var own: VillageBridges = place.find_children("Own_bridges", "", true, false)[0]
	var m := VillageBridges.measures()
	var r: Dictionary = m.roofed
	var u: Dictionary = m.ravine
	var on := func(b: Dictionary, x: float, z: float) -> Vector2:
		var way := Vector2(b.way[0], b.way[1])
		return Vector2(b.at[0], b.at[b.at.size() - 1]) + way * x + way.orthogonal() * -z
	for q: Array in [[r, 0.3, 0.0, "planks"], [r, 7.0, 0.0, "planks"], [r, 7.0, 3.6, "planks"], [r, 7.0, -3.6, "planks"], [r, 13.7, 1.5, "planks"], [r, -1.0, 0.0, ""], [r, 2.0, 3.6, ""], [u, 5.0, 0.0, "planks"], [u, 1.0, 0.0, ""], [u, -2.7, 4.75, "planks"], [u, -2.7, 2.5, ""]]:
		var p: Vector2 = on.call(q[0], q[1], q[2])
		_says(VillageBridges.underfoot(p) == q[3], "underfoot at %.1f, %.1f is '%s'" % [p.x, p.y, q[3]])
	var gone := 0
	var steepest := 0.0
	for i in 140:                                                # along the roofed bridge: free over the whole width, and soft enough for a cart
		for z: float in [-1.9, 0.0, 1.9]:
			gone += int(VillageLand.room_at(on.call(r, i * 0.1, z)) <= 0.0)
		steepest = maxf(steepest, absf(Clearing.high(on.call(r, i * 0.1 + 0.5, 0.0)) - Clearing.high(on.call(r, i * 0.1, 0.0))) / 0.5)
	_says(gone == 0, "the roofed bridge is free over 3.8 m of its width")
	_says(steepest < 0.18, "its hump rises at most %.0f degrees" % rad_to_deg(atan(steepest)))
	_says(VillageLand.room_at(on.call(r, 7.0, 3.3)) > 0.0 and VillageLand.room_at(on.call(r, 7.0, -3.3)) > 0.0, "both bays can be walked into")
	_says(VillageLand.room_at(on.call(u, 6.3, 0.0)) > 0.0, "one gets to the end of the planks")
	_says(VillageLand.room_at(on.call(u, 7.4, 0.0)) <= 0.0 and VillageLand.room_at(on.call(u, 5.0, 2.2)) <= 0.0, "and no further, nor over their side")
	var w: float = 9.9
	for i in 20:
		w = minf(w, VillageLand.room_at(on.call(u, -2.7, 2.6 + 0.12 * i)))
	_says(w > 0.0, "the way into the wheel is free")
	for t: Array in [[0.9, 0], [-0.9, 2]]:                       # somebody walks in it, one way, then the other
		var at: Vector2 = on.call(u, -2.7 + t[0], 4.75)
		var was := own._hangs
		Night.people = PackedVector4Array([Vector4(at.x, 5.9, at.y, 1.8)])
		for i in 120:
			await get_tree().process_frame
		_says(signf(own._hangs - was) == signf(t[0]) and absf(own._hangs - was) > 0.5, "two seconds of walking move the stone by %.2f m" % (own._hangs - was))
		for i in 2600:
			await get_tree().process_frame
		_says(is_equal_approx(own._hangs, u.hangs[t[1]]), "it stops at %.2f" % own._hangs)
	Night.people = PackedVector4Array()
	var rest := own._hangs
	for i in 200:
		await get_tree().process_frame
	_says(own._hangs == rest and own._runs == 0.0, "without anybody in it nothing moves by itself")
	print("all good" if bad == 0 else "%d wrong" % bad)
	get_tree().quit(bad)
