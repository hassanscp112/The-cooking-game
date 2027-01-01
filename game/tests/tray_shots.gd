extends "res://tests/tray.gd"
## Pictures of the tray in use, every one from the cook's eyes and from both sides. Look at each one large:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --disable-vsync res://tests/tray_shots.tscn -- OUT_DIR [_name]
## It draws only while it takes them (that needs --fixed-fps)

var out := ""
var only := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	out = OS.get_cmdline_user_args()[0]
	only = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	OnTable.wide()
	DirAccess.make_dir_recursive_absolute(out)
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	OnTable.big_soup(main.kitchen)
	f = k.flat
	heap = k.get_node("Cuts").heap
	await wait(0.8)
	RenderingServer.render_loop_enabled = false
	for t: Callable in [_carry, _add, _pick, _taste_shots, _lift_it, _put_down, _lay_on, _full, _by_the_stand]:
		if only == "" or only == String(t.get_method()):
			await t.call()
			break
	get_tree().quit()


## the whole picture as the cook sees it, and with `side` (0 right, 1 left) that hand from both sides too
func shot(title: String, side := -1) -> void:
	main.hud.visible = true
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var all := main.get_viewport().get_texture().get_image()
	all.save_png(out.path_join(title + ".png"))
	if side >= 0:
		await HandShots.take(main, out.path_join(title + "_near.png"), ["eyes", "left", "right"], side)
		main.hud.visible = true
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


## at the big pot: one piece after the other, and what it looks like from there
func _add() -> void:
	await full()
	await lift()
	var big: Item = k.of("cauldron")[0]
	over_fire()
	await wait(0.8)
	await look(over_pot(big))
	await wait(0.3)
	await shot("e_at_the_pot")
	f.grip = true
	await wait(0.05)
	f.grip = false
	for i in 6:
		await wait(0.09)
		await shot("f_adding_%d" % i, 1 if i < 3 else 0)
	await wait(0.6)
	await shot("g_after")


func _pick() -> void:
	await up()
	for i in 24:
		f.look_to(tray.global_position)
		await get_tree().process_frame
	await shot("h_looking_at_it")
	await click_on(tray.cargo[4])
	await shot("i_taking", 1)
	await wait(0.6)
	await shot("j_has_one", 1)
	await look(over_pot())
	await wait(0.4)
	await shot("k_to_the_pot")
	for i in 24:
		f.look_to(tray.global_position)
		await get_tree().process_frame
	f.grip = true
	await wait(0.3)
	await shot("l_laying_it_back", 1)
	f.grip = false


func _taste_shots() -> void:
	await up()
	var spoon: Item = k.of("tasting_spoon")[0] if k.of("tasting_spoon") else k.make("tasting_spoon", k.new_id(), Transform3D(Basis(), Vector3(-0.12, 1.01, -0.64)))
	put(spoon, Vector3(-0.12, 1.01, -0.64))
	await click(spoon.global_position)
	await wait(0.9)
	await shot("m_with_the_spoon")
	await click(over_pot())
	await wait(0.45)
	await shot("n_dipping")
	await wait(0.9)
	await shot("o_tasting")
	await wait(3.0)
	await click_on(tray)
	await wait(0.8)
	await shot("p_spoon_on_the_tray")


## frame by frame: the time stands still while a picture is taken
func _lift_it() -> void:
	await full()
	k.my_cook().place = Vector2(0.45, -1.15)
	await wait(0.3)
	await look(tray.global_transform * Vector3(0.0, 0.05, -0.18))
	await shot("q_lift_0", 1)
	f.grip = true
	await wait(0.05)
	f.grip = false
	for i in 8:
		await wait(0.05)
		await still("q_lift_%d" % (i + 1))


func _put_down() -> void:
	await full()
	await lift()
	k.my_cook().place = Vector2(0.45, -1.15)
	await wait(0.6)
	await look(Vector3(0.45, 1.0, -0.50))
	f.grip = true
	await wait(0.05)
	f.grip = false
	for i in 9:
		await wait(0.05)
		await still("r_down_%d" % i)


func still(title: String) -> void:
	get_tree().paused = true
	Engine.time_scale = 0.0
	await shot(title, 1)
	Engine.time_scale = 1.0
	get_tree().paused = false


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
	over_fire()
	await wait(0.8)
	await look(over_pot(k.of("cauldron")[0]))
	await shot("n_full_at_the_pot")
	f.grip = true
	await wait(4.0)
	await shot("n_adding_on")
	await wait(12.0)
	f.grip = false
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
