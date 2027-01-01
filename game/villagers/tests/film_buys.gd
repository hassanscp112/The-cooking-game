extends "res://market/tests/village.gd"
## Films buying from the three keepers, the way the player sees it:
##   BUY="grocery garlic 30" xvfb-run -a godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --path game res://villagers/tests/film_buys.tscn
## BUY: shop, ware, coins. With fewer coins than it costs one sees what the keeper does then. Only what is between ROLL and CUT is drawn; the numbers behind
## them are frames of the film (tools: ffmpeg -vf trim=start_frame=..:end_frame=..)

var a := PackedStringArray()
var from := 0


func tests() -> Array[Callable]:
	super()
	a = OS.get_environment("BUY").split(" ")
	RenderingServer.render_loop_enabled = false
	get_window().size = Vector2i(1280, 720)
	from = Engine.get_process_frames()
	return [_starts, _film]


func roll() -> void:
	RenderingServer.render_loop_enabled = true
	print("ROLL ", Engine.get_process_frames())


func cut() -> void:
	print("CUT ", Engine.get_process_frames())
	RenderingServer.render_loop_enabled = false


var _looks := Vector3.ZERO


## walks there and turns its head, both softly
func glide(q: Vector2, at_: Vector3, secs: float) -> void:
	var p := c.place
	var was := _looks
	var t := 0.0
	while t < 1.0:
		await get_tree().process_frame
		t = minf(1.0, t + get_process_delta_time() / secs)
		var x := t * t * (3.0 - 2.0 * t)
		c.place = p.lerp(q, x)
		_looks = was.lerp(at_, x)
		f.look_to(_looks)


func _spot_for(p: Vector3, on: Callable) -> Vector2:
	var w: Array = await places(p, on)
	return w[0][0] if w[0] else s.centre


func _film() -> void:
	main.hud.visible = false
	s = m.stalls[a[0]]
	var id := a[1]
	has_coins(400)
	(k.get_node("Day") as Day).set_to(10.5, 1)
	await stand(s.centre.x, s.centre.y, s.table.spot_on())
	await wait(2.5)
	# first where one stands best, with something else on the tray
	var other: String = s.wares.keys().filter(func(o: String) -> bool: return o != id and Worth.ware(o).get("price", 99) < 20)[0]
	await grab_here(other)
	var on_tray_ := s.table.spot_on() + Vector3.UP * 0.01
	var tray := await _spot_for(on_tray_, func() -> bool: return f._hit and s.over_tray(f._hit.position))
	await stand(tray.x, tray.y, on_tray_)
	await click()
	await wait(0.9)
	var pouch := s._pouch.global_position + Vector3.UP * 0.05
	var purse := await _spot_for(pouch, func() -> bool: return f.job == "pay")
	await stand(purse.x, purse.y, pouch)
	await click()
	await until(func() -> bool: return s.on_tray.is_empty() and s.inside == 0, 6.0)
	await wait(1.0)
	k.tidy()
	await wait(0.5)
	var it := on_shelf(id)
	var there := it.skin.global_transform * it.skin.mesh.get_aabb().get_center() if it.skin and it.skin.mesh else it.global_position
	var shelf := await _spot_for(there, func() -> bool: return f.over == it)
	# and now it is somebody who comes in
	var keeper: Keeper = s.keeper
	var face := func() -> Vector3: return keeper.global_position + Vector3(0, 1.30, 0)
	var door := s.root.global_transform * ({grocery = Vector3(-1.9, 0, 2.2), butcher = Vector3(-2.95, 0, 3.7), gear = Vector3(-0.8, 0, 3.0)}[a[0]] as Vector3)
	await stand(door.x, door.z, face.call())
	has_coins(int(a[2]))
	_looks = face.call()
	await wait(9.0)
	roll()
	await wait(0.9)
	await glide(purse, face.call(), 1.6)
	await wait(1.1)
	await glide(shelf, there, 0.9)
	await wait(0.15)
	await click()
	await wait(0.5)
	await glide(tray, on_tray_, 0.9)
	await wait(0.15)
	await click()
	await wait(0.5)
	await glide(purse, face.call(), 0.6)
	await wait(1.6)
	await glide(purse, pouch, 0.5)
	await wait(0.15)
	await click()
	await wait(0.35)
	f.look_to(face.call())
	await glide(purse, face.call(), 0.5)
	var hung: Node3D = s.root.hung.get(id) if a[0] == "gear" else null
	if hung:                                                             # and up there it comes down
		await wait(1.5)
		var shape := hung.find_children("*", "MeshInstance3D", true, false)
		var body: MeshInstance3D = hung if hung is MeshInstance3D else shape[0]
		await glide(purse, body.global_transform * body.mesh.get_aabb().get_center() - Vector3(0, 0.25, 0), 0.7)
		await wait(2.0)
		await glide(purse, face.call(), 0.7)
	await wait(4.2 if a.size() < 4 else float(a[3]))
	cut()
	print("       %s: %d coins left, on the tray %s" % [id, e.coins, s.on_tray])
	get_tree().quit()
