extends "res://tests/film_wade.gd"
## What jumps into the picture on the way? Walks along some places; at every step it takes one picture with the land as it was made ready for the step before,
## one with the land made ready for here, and one a moment later for what moves anyway. Prints the steps where more dots changed than move by themselves.
##   godot --rendering-method gl_compatibility --fixed-fps 60 --resolution 1720x720 res://tests/pops.tscn -- OUT_DIR HOUR STEP x,z x,z ...
## OUT_DIR gets before, after and what changed for the worst of them

const LUMA := Vector3(0.299, 0.587, 0.114)
var _worst := []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	var a := OS.get_cmdline_user_args()
	main.view._strong = false                                # one dot for each dot: quicker, and what jumps is the same
	main.view.choose(int(OS.get_environment("LOOK")), false)
	if OS.has_environment("REACH"):
		Fineness.reach = float(OS.get_environment("REACH"))
	main.start()
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	await frames(30)
	hour(float(a[1]))
	(k.get_node("Day") as Day).running = false
	var step := float(a[2])
	var way := PackedVector2Array()
	for s: String in a.slice(3):
		way.append(Vector2(float(s.get_slice(",", 0)), float(s.get_slice(",", 1))))
	var at := [way[0]]
	for i in range(1, way.size()):
		while (at[-1] as Vector2).distance_to(way[i]) > step:
			at.append((at[-1] as Vector2).move_toward(way[i], step))
	var eyes := []
	for i in at.size():
		await _stand(at, i, 3)
		eyes.append(c.camera.global_transform)
	await _stand(at, 0, 60)
	await _picture()
	var sum := 0.0
	var patches := 0.0
	for i in range(1, at.size()):
		get_tree().paused = true
		c.camera.global_transform = eyes[i]
		_hold(true)
		var before := await _picture()
		_hold(false)
		get_tree().paused = false
		await _stand(at, i, 20)
		c.camera.global_transform = eyes[i]
		var after := await _picture()
		await frames(20)
		c.camera.global_transform = eyes[i]
		var later := await _picture()
		var popped := _changed(before, after)
		var moves := _changed(after, later)
		sum += maxf(popped - moves, 0.0)
		patches += maxf(_patches(before, after) - _patches(after, later), 0.0)
		_worst.append([popped - moves, i, at[i], popped, moves, before, after])
		_worst.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		_worst.resize(mini(_worst.size(), 6))
	print("POPS %d steps, %.3f %% of the dots jump in a step, %.3f %% of the patches get brighter or darker" % [at.size() - 1, sum / (at.size() - 1), patches / (at.size() - 1)])
	for w: Array in _worst:
		print("POPS %.2f %% at %.1f,%.1f (changed %.2f, moves by itself %.2f)" % [w[0], w[2].x, w[2].y, w[3], w[4]])
		var n := "%s/pop_%.0f_%.0f" % [a[0], w[2].x, w[2].y]
		(w[5] as Image).save_png(n + "_a.png")
		(w[6] as Image).save_png(n + "_b.png")
	get_tree().quit()


func _stand(at: Array, i: int, n: int) -> void:
	var to: Vector2 = at[mini(i + 1, at.size() - 1)] - at[mini(i, at.size() - 2)]
	c.stride = Stride.new()
	c.place = at[i]
	c.stride.feet = Clearing.bed(c.place)
	c.yaw = atan2(-to.x, -to.y)
	c.pitch = -0.06
	await frames(n)


## nothing is made ready for a new place
func _hold(on: bool) -> void:
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n is Fineness or n is Trees:
			if on:
				RenderingServer.frame_pre_draw.disconnect(n._look)
			else:
				RenderingServer.frame_pre_draw.connect(n._look)


func _picture() -> Image:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var im := main.view.view.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im


## so many in a hundred dots are clearly different
func _changed(a: Image, b: Image) -> float:
	var x := a.get_data()
	var y := b.get_data()
	var n := 0
	for i in range(1, x.size(), 3):
		if absi(x[i] - y[i]) > 20:
			n += 1
	return 300.0 * n / x.size()


## so many in a hundred patches of 8 by 8 dots are clearly brighter or darker as a whole: that is what one notices from the corner of the eye
func _patches(a: Image, b: Image) -> float:
	var all: Array[PackedByteArray] = []
	for im: Image in [a, b]:
		var small := im.duplicate() as Image
		small.resize(im.get_width() / 8, im.get_height() / 8, Image.INTERPOLATE_TRILINEAR)
		small.convert(Image.FORMAT_L8)
		all.append(small.get_data())
	var n := 0
	for i in all[0].size():
		if absi(all[0][i] - all[1][i]) > 5:
			n += 1
	return 100.0 * n / all[0].size()
