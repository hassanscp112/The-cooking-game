extends Node
## The people of the village at work in the running game, beside the camp, with a plain counter:
##   godot --fixed-fps 30 --path game res://villagers/tests/show.tscn -- OUT_DIR "shop butcher; cam ...; wait 3; shot a; tell paid; every 0.2 6 b"
## shop WHICH      a counter with a keeper: grocery, butcher, gear              tell WHAT [ID]   what the shop would tell it
## cam X Y Z TX TY TZ FOV   seen from the counter's middle, +z is where one buys       cook X Z   the cook stands there
## shot NAME       one picture          every SECS N NAME   N of them, in one sheet        hour H        quick     the habit begins at once
## wait SECS       roll, cut    what is between them is drawn for a film (--write-movie); they print the frame they come at     
## village         those who live in the real village, and the day goes on        who KIND     from now on this one is meant
## on ANGLE HIGH FAR [FOV]     the camera goes along with it, ANGLE degrees round from its front        soft     it does that softly
## puts KIND X Z DEGREES     somebody more, at this place of the world, and from now on this one is meant        goes X Z     walks there
## holds WIDE HIGH FRONT LEAN     its hands are so far apart, so high and so far in front (metres), with a stick in each or a crate between them; how far it bends
## leads OUT HIGH  its right hand holds a rope there that runs forward, as one leads a horse
## stays           the camera stays where it is now and only turns after it        off DEGREES SECS    the camera looks away so far        ago SECS      the clock of the day goes on so much
## cost NAME       draws and triangles from here, and how many of them are the people        says TEXT       prints a Godot expression about the one who is meant

var AT := Vector3(0, 0, 9.4)
var _follow := []
var _soft := INF                           # the camera comes after its turning, slowly
var _mid := Vector3.INF
var _stays := false
var _off := 0.0
var main: Main
var out := ""
var shop: Node3D
var keeper: Villager


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6:
		await get_tree().process_frame
	main.start()
	main.hud.visible = false
	var g: Guests = main.kitchen.get_node_or_null("Guests")
	if g:
		g.crowd.on = false
	for i in 20:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false                              # only what is kept is drawn. Needs --fixed-fps
	for c in a[1].split(";"):
		await _do(c.strip_edges())
	get_tree().quit()


static func box(on: Node3D, mid: Vector3, half: Vector3, name_ := "") -> void:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = half * 2.0
	m.material_override = Paint.mat("res://assets/scans/wood.png")
	m.position = mid
	if name_:
		m.name = name_
	on.add_child(m)


static func point(on: Node3D, name_: String, at: Vector3, yaw := 0.0) -> void:
	var m := Marker3D.new()
	m.name = name_
	m.position = at
	m.rotation.y = yaw
	on.add_child(m)


## a counter and the empty nodes every shop has
static func plain_shop(which: String, at: Vector3) -> Node3D:
	var s := Node3D.new()
	s.name = which
	s.position = at
	box(s, Vector3(0, 0.475, 0), Vector3(0.75, 0.475, 0.24))
	point(s, "keeper", Vector3(0, 0, -0.58), PI)
	point(s, "bowl", Vector3(-0.05, 1.02, -0.06))
	point(s, "tray", Vector3(-0.05, 1.02, 0.12))
	if which == "butcher":                                               # the block at its right hand
		box(s, Vector3(-1.0, 0.425, -0.62), Vector3(0.24, 0.425, 0.24))
		point(s, "work", Vector3(-1.0, 0.85, -0.62))
	point(s, "rope_manqal", Vector3(0.8, 2.3, 0.2))
	return s


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	match w[0]:
		"shop":
			shop = plain_shop(w[1], AT)
			main.kitchen.add_child(shop)
			await get_tree().process_frame
			keeper = Keeper.for_shop(w[1], shop, main.kitchen)
		"tell":
			if w[1] == "came_in":
				(keeper as Keeper).came_in(main.kitchen.my_cook())
			elif w.size() > 2:
				keeper.callv(w[1], [w[2]])
			else:
				keeper.call(w[1])
		"village":
			main.kitchen.get_node("Day").running = true
			var all := main.kitchen.get_node("Villagers") as Villagers
			keeper = all.get_child(0)
		"who":
			for v in Villager.everybody:
				if v.kind == w[1]:
					keeper = v
		"puts":
			var v := Neighbour.new(9)
			v.dress(Figure.build(w[1]), w[1])
			v.kitchen = main.kitchen
			main.kitchen.add_child(v)
			v.lives_at(Vector3(float(w[2]), 0, float(w[3])), deg_to_rad(float(w[4])))
			v.stand_at(v.home, v.home_yaw)
			keeper = v
		"holds":
			var at := Vector3(float(w[1]) * 0.5, float(w[2]), -float(w[3]))
			var crate := float(w[3]) > 0.2
			keeper.lean = Vector3(float(w[4]), 0, 0)
			for s in 2:
				var k: float = Puppet.SIGN[s]
				keeper.hands[s].go(func() -> Transform3D: return keeper.grip(s, at * Vector3(k, 1, 1) + Vector3(0, 0.03, 0.06), Vector3(-k * 0.2, -0.35, -1), Vector3(-k, 0 if crate else -0.3, 0)), 0.3)
				if not crate:
					box(keeper, at * Vector3(k, 1, 1) + Vector3(0, -0.02, 0.55), Vector3(0.018, 0.018, 0.85))
			if crate:
				box(keeper, at * Vector3(0, 1, 1) + Vector3(0, 0, -0.06), Vector3(at.x - 0.03, 0.14, 0.17))
		"leads":
			var reins := Vector3(float(w[1]), float(w[2]), -0.12)
			var r := 0 if Puppet.SIGN[0] > 0 else 1
			keeper.hands[r].go(func() -> Transform3D: return keeper.grip(r, reins, Vector3(-0.1, 0.1, -1), Vector3(-1, 0, 0)), 0.3)
			box(keeper, reins + Vector3(0, 0, 0.35), Vector3(0.012, 0.012, 0.45))
		"goes":
			keeper.walk(keeper.way_to(Vector3(float(w[1]), 0, float(w[2]))), keeper.yaw)
		"on":
			_soft = INF
			_stays = false
			_mid = Vector3.INF
			_follow = [float(w[1]), float(w[2]), float(w[3]), float(w[4]) if w.size() > 4 else 36.0]
			await _do("cam 0 0 0 0 0 -1 34")
			_goes_along()
		"roll", "cut":
			RenderingServer.render_loop_enabled = w[0] == "roll"
			print(w[0].to_upper(), " ", Engine.get_process_frames())
		"soft":
			_soft = keeper.yaw
			_mid = Vector3.INF
			_stays = false
		"stays":
			_stays = true
		"off":
			var t := create_tween().set_trans(Tween.TRANS_SINE)
			t.tween_property(self, "_off", deg_to_rad(float(w[1])), float(w[2]))
			await t.finished
		"ago":
			var day: Node = main.kitchen.get_node("Day")
			day._on(float(w[1]) * Day.pace_at(Day.hour))
		"cam":
			if w[1] != "0" or w[6] != "-1":
				_follow = []
			main.set_process(false)
			main.title_cam.fov = float(w[7])
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(AT + Vector3(float(w[1]), float(w[2]), float(w[3])), AT + Vector3(float(w[4]), float(w[5]), float(w[6])))
		"cook":
			var me := main.kitchen.my_cook()
			me.place = Vector2(AT.x + float(w[1]), AT.z + float(w[2]))
		"hour":
			Day.hour = float(w[1])
		"quick":
			keeper._luck.seed = int(w[1]) if w.size() > 1 else 1
			keeper.beat += 60.0
		"cost":                                                          # what is drawn from here with the people and without them
			var was := []
			for with in [true, false]:
				for v in Villager.everybody:
					v.set_process(false)
					v.visible = with and v.visible
				await _picture()
				await _picture()
				was.append([RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			print("COST %s: %d draws and %d triangles, of these the people %d and %d" % [w[1], was[0][0], was[0][1], was[0][0] - was[1][0], was[0][1] - was[1][1]])
			for v in Villager.everybody:
				v.set_process(true)
				v.visible = true
		"says":                                                          # says TEXT: what that is for the one who is meant, printed
			var e := Expression.new()
			e.parse(" ".join(w.slice(1)))
			print("%.2f h  %s" % [Day.hour, e.execute([], keeper)])
		"wait":
			await get_tree().create_timer(float(w[1])).timeout
		"shot":
			(await _picture()).save_png(out.path_join(w[1] + ".png"))
		"turn":                                                          # turn NAME HIGH FAR: this moment from four sides
			var sheet: Image
			var went := _follow
			_follow = []
			for i in 4:
				var a := keeper.yaw + PI + deg_to_rad([-25.0, 65.0, 165.0, -80.0][i])
				var mid := keeper.global_position + Vector3(0, float(w[2]), 0)
				await _do("cam 0 0 0 0 0 -1 34")
				main.title_cam.look_at_from_position(mid + Vector3(sin(a), 0.22, cos(a)) * float(w[3]), mid)
				var im := await _picture()
				var cut := Rect2i(im.get_width() / 2 - im.get_height() * 2 / 5, 0, im.get_height() * 4 / 5, im.get_height())
				if sheet == null:
					sheet = Image.create(cut.size.x * 4, cut.size.y, false, Image.FORMAT_RGB8)
				sheet.blit_rect(im, cut, Vector2i(i * cut.size.x, 0))
			sheet.save_png(out.path_join(w[1] + ".png"))
			_follow = went
		"until":                                                         # until TEXT: waits until that is true for the keeper, a Godot expression
			var e := Expression.new()
			e.parse(" ".join(w.slice(1)))
			for i in 3000:
				if e.execute([], keeper):
					break
				await get_tree().process_frame
		"every":
			var n := int(w[2])
			var sheet: Image
			var wide := mini(n, 6)
			for i in n:
				await get_tree().create_timer(float(w[1])).timeout
				var im := await _picture()
				var cut := Rect2i(im.get_width() / 2 - im.get_height() * 2 / 5, 0, im.get_height() * 4 / 5, im.get_height())
				if sheet == null:
					sheet = Image.create(cut.size.x * wide, cut.size.y * ((n + wide - 1) / wide), false, Image.FORMAT_RGB8)
				sheet.blit_rect(im, cut, Vector2i(i % wide * cut.size.x, i / wide * cut.size.y))
			sheet.resize(sheet.get_width() / 2, sheet.get_height() / 2, Image.INTERPOLATE_LANCZOS)
			sheet.save_png(out.path_join(w[3] + ".png"))


func _process(dt: float) -> void:
	if _follow and is_instance_valid(keeper):
		_goes_along(dt)


func _goes_along(dt := 0.0) -> void:
	var to := Vector3(keeper.spot.x, keeper.global_position.y + _follow[1], keeper.spot.z)
	var yaw := keeper.yaw
	if _soft != INF:
		_soft = lerp_angle(_soft, yaw, 1.0 - exp(-dt * 0.8))
		yaw = _soft
	_mid = to if _mid == Vector3.INF or _soft == INF and not _stays else _mid.lerp(to, 1.0 - exp(-dt * 5.0))
	var cam := main.title_cam
	cam.fov = _follow[3]
	if not _stays:
		var a := yaw + PI + deg_to_rad(_follow[0])
		cam.position = _mid + Vector3(sin(a), 0.25, cos(a)) * float(_follow[2])
	cam.look_at_from_position(cam.position, _mid)
	cam.rotate_y(_off)


func _picture() -> Image:
	var was := RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = true
	for i in 1 if was else 2:
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	RenderingServer.render_loop_enabled = was
	return im
