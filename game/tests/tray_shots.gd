extends "res://tests/tray.gd"
## Pictures of the tray in use, every one from the cook's eyes and from both sides. Look at each one large:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --disable-vsync res://tests/tray_shots.tscn -- OUT_DIR [_name]
## It draws only while it takes them (that needs --fixed-fps)

var out := ""
var only := ""


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	only = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	OnTable.wide()
	DirAccess.make_dir_recursive_absolute(out)
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	heap = k.get_node("Cuts").heap
	await wait(0.8)
	RenderingServer.render_loop_enabled = false
	for t: Callable in [_carry, _tip, _tip_sides, _end, _lay_on, _full, _by_the_stand]:
		if only == "" or only == String(t.get_method()):
			await t.call()
			break
	get_tree().quit()


func shot(title: String, side := 0) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await HandShots.take(main, out.path_join(title + ".png"), ["eyes", "left", "right"], side)
	RenderingServer.render_loop_enabled = false


func over_fire() -> Vector3:
	var c: Vector3 = k.of("cauldron")[0].global_position
	before(k.of("cauldron")[0], Vector2(-0.15, -0.80))
	return c + Vector3.UP * 0.30


func _carry() -> void:
	await full()
	await shot("a_filled")
	await lift()
	await shot("b_just_up")
	k.my_cook().place = Vector2(0.1, -1.9)
	await wait(0.8)
	await shot("c_carried")
	await shot("c_carried_left", 1)
	f.walk = Vector2(0.3, -1)
	f.sprint = true
	await wait(0.35)
	await shot("d_running")


func _tip() -> void:
	await full()
	k.my_cook().place = Vector2(0.56, -1.15)
	await wait(0.3)
	await lift()
	var p := over_fire()
	await wait(0.8)
	await look(p)
	await wait(0.3)
	await shot("e_over_fire")
	f.grip = true
	await wait(0.7)
	await shot("f_heap_by_heap")
	f.grip = false
	await wait(0.6)
	await click(p)
	await wait(0.45)
	await shot("g_all_of_it")
	await shot("g_all_of_it_left", 1)
	while f._job and f._job.busy():
		await get_tree().physics_frame
	await wait(0.17)
	await shot("g_over_the_ladle")
	await wait(2.5)
	await shot("h_afterwards")


## the same, held at its long sides
func _tip_sides() -> void:
	await full()
	k.my_cook().place = Vector2(-0.35, -0.95)
	await wait(0.3)
	print("on the tray ", k.items.filter(func(q: Item) -> bool: return Heap.lies_on(q, tray)).size())
	await lift()
	print("carried: ", tray.cargo.size(), " ", f.job, " ", f.hand().use.origin, " ", f.other().use.origin)
	var p := over_fire()
	await wait(0.8)
	print("carried: ", tray.cargo.size(), " ", f.job)
	await look(p)
	await wait(0.3)
	print("carried: ", tray.cargo.size(), " ", f.job)
	await shot("p_sides_over_fire")
	f.grip = true
	await wait(0.9)
	await shot("q_sides_tipping")
	await shot("q_sides_tipping_left", 1)
	f.grip = false


func _end() -> void:
	await lay()
	put(tray, Vector3(0.56, 1.002, -0.46), PI / 2)
	k.my_cook().place = Vector2(0.56, -1.15)
	await wait(0.4)
	await click(tray.global_transform * Vector3(0.0, 0.02, 0.183))
	await wait(0.10)
	await shot("i_end_on_taking")
	await wait(0.8)
	await shot("j_end_on")
	await shot("j_end_on_left", 1)


func _lay_on() -> void:
	await lay()
	await chop()
	await click(tray.global_transform * Vector3(0, 0.02, 0))
	for i in 5:
		await wait(0.35)
		await shot("k_sweep_%d" % i)


## as much as one carries in a real kitchen: carrots, an onion, mushrooms and beef
func _full() -> void:
	await lay()
	k.my_cook().place = Vector2(0.0, -1.10)
	await click(thing("knife").global_position)
	await wait(0.8)
	k.remove_item(thing("carrot").id)
	var spots := [Vector3(-0.09, 0.02, -0.09), Vector3(0.09, 0.02, -0.09), Vector3(-0.09, 0.02, 0.09), Vector3(0.09, 0.02, 0.09)]
	for i in 4:
		var kind: String = ["carrot", "onion", "meat", "onion"][i]
		var o := k.make(kind, k.new_id(), Transform3D(Basis(Vector3.UP, deg_to_rad(82.0)), Vector3(-0.42, 1.036, -0.46)))
		await wait(0.4)
		var b: AABB = o.skin.mesh.get_aabb()
		await look(o.global_transform * Vector3(0, 0.02, b.position.z + 0.02))
		f.grip = true
		await wait(0.3)
		await swipe(-0.45, 2.2)
		f.grip = false
		await wait(0.6)
		await click(tray.global_transform * spots[i])         # one click: a second one would take them up again
		await wait(2.6)
		print("%s: %d pieces, %d on the tray" % [kind, slices(o.id).size(), k.items.filter(func(q: Item) -> bool: return Heap.lies_on(q, tray)).size()])
		if is_instance_valid(o) and not Heap.lies_on(o, tray):
			k.remove_item(o.id)
	await look(tray.global_position)
	await shot("l_full")
	k.release(f.hand())
	await wait(0.4)
	await lift()
	k.my_cook().place = Vector2(0.1, -1.9)
	await wait(0.8)
	print("carried: ", tray.cargo.size())
	await shot("m_full_carried")
	var p := over_fire()
	await wait(0.8)
	await click(p)
	await wait(0.6)
	await shot("n_full_tipping")
	await wait(4.0)
	print("left on it: ", tray.cargo.size())
	await shot("o_soup")


## the stand beside the tripod, with a full tray on it
func _by_the_stand() -> void:
	await full()
	await lift()
	var c: Vector3 = k.of("cauldron")[0].global_position
	var t: TrayStand = k.get_node("Trays").stand(Vector2(c.x + 0.95, c.z - 0.46), PI / 2)
	k.my_cook().place = Vector2(c.x + 0.15, c.z - 1.25)
	k.my_cook().yaw = PI
	await wait(0.6)
	await look(Vector3(t.at.x, 0.45, t.at.y))
	await shot("r_stand_before")
	await click(Vector3(t.at.x, t.top, t.at.y))
	await wait(1.0)
	await look(Vector3(t.at.x, 0.45, t.at.y))
	await shot("s_stand")
