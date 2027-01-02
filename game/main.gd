class_name Main
extends Node
## Puts the picture, the kitchen, the hands and the signs together.

var view := PixelView.new()
var world := Node3D.new()
var place: Clearing
var kitchen := Kitchen.new()
var practising := false          # it plays by itself and leaves the mouse alone
var mouse := MouseInput.new()
var touch := TouchInput.new()
var pad := PadInput.new()
var hud := Hud.new()
var smell := Smell.new()
var title_cam := Camera3D.new()
var title := Title.new()         # the start: the pot at the camp fire, see ui/title.gd
var menu := Menu.new()
var lively := false              # the real game, not a test: with the start, and guests who come by themselves
var cooking := false
var _t := 0.0
var _keep := []                 # where you stood, for coming back after a cut
var _check: SpeedCheck
var pace := Pace.new()


func _ready() -> void:
	get_tree().quit_on_go_back = false
	lively = lively or get_tree().current_scene == self
	Settings.keep = lively
	Kitchen.loose = not lively
	if not lively and Saved.dir == "user://":                # a test neither reads nor writes over somebody's cart
		Saved.dir = "user://test_%d/" % OS.get_process_id()
	Pantry.not_yet = []                                     # what is being built and must not stand in the real game yet
	get_tree().root.process_mode = Node.PROCESS_MODE_ALWAYS   # a pause stops the world and nothing else, see _rest()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(view)
	view.view.add_child(world)
	place = Clearing.new()
	world.add_child(place)
	place.night.ink = view.ink.material_override
	kitchen.name = "Kitchen"
	kitchen.view = view
	world.add_child(kitchen)
	kitchen.says.connect(func(what: String, secs: float) -> void: hud.toast(what, secs))
	Net.kitchen = kitchen
	if VillageLand.there():
		Villagers.move_in(VillageLand.info(), kitchen)
	Sfx.move_in(world)
	title_cam.fov = Title.FOV
	title_cam.far = 70
	title_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(title_cam)
	title_cam.look_at_from_position(Title.EYE, Title.LOOK)
	title.kitchen = kitchen
	title.cam = title_cam
	world.add_child(title)
	hud.kitchen = kitchen
	hud.view = view
	add_child(hud)
	menu.title = title
	menu.hud = hud
	menu.view = view
	add_child(menu)
	menu.start.connect(start)
	smell.kitchen = kitchen
	hud.smell = smell
	add_child(smell)
	add_child(mouse)
	add_child(touch)
	for i in [mouse, touch]:
		i.view = view
	touch.hud = hud
	pad.mouse = mouse
	pad.hud = hud
	pad.menu = menu
	add_child(pad)
	pad.turned.connect(_other_device)
	hud.go.connect(go)
	hud.follow.connect(follow)
	Net.invited.connect(hud.called)
	hud.leave.connect(leave)
	hud.check.connect(speed_check)
	hud.turn_back.connect(turn_back)
	hud.tidy.connect(kitchen.straighten)
	hud.pressed_button.connect(_button)
	Net.joined.connect(_joined)
	Net.failed.connect(_failed)
	Net.lost.connect(_lost)
	Net.asked.connect(_asked)
	Net.strange.connect(func(who: String) -> void: hud.toast("%s needs the same version of the game." % who, 6.0))
	Net.found_changed.connect(func() -> void: hud.kitchens(Net.found))
	kitchen.cooks_changed.connect(_company)
	hud.board.turned.connect(_capture)
	hud.board.take.connect(menu.take)
	hud.board.thrown.connect(menu.thrown)
	Settings.hear(_heard)
	to_front()
	pace.kitchen = kitchen
	add_child(pace)
	_warm_up()
	if lively and Net.pals.called():                         # Steam started the game to bring this player to a friend
		_asked(Pals.WAY + str(Net.pals.called()))
	var words := OS.get_cmdline_user_args()
	if words.size() == 2 and words[0] == "practice":
		practising = true
		start()
		var p := Practice.new()
		p.kitchen = kitchen
		p.left = float(words[1])
		add_child(p)


## The dark cover over everything while something has to be ready first, with a line that grows if it takes long
var _warm := false
var prepare := false             # paint everything once before it opens, although this is a test
var hasty := false               # don't, although it is the real game: for pictures of the menus
var warm := Warm.new()
var _cover: ColorRect
var _bar: ColorRect
var _covered := 0


func warming() -> bool:
	return not _warm


func _cover_up() -> void:
	_covered = Time.get_ticks_msec()
	view.veiled = true
	_cover = ColorRect.new()
	_cover.color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := CanvasLayer.new()
	top.layer = 100
	top.add_child(_cover)
	add_child(top)
	var cook := TextureRect.new()                             # exactly where the engine showed it before, dot for dot
	cook.texture = load("res://assets/ui/start.png")
	cook.stretch_mode = TextureRect.STRETCH_SCALE
	cook.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cook.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cook.size = cook.texture.get_size() / get_window().get_screen_transform().get_scale()
	cook.position = ((_cover.get_viewport_rect().size - cook.size) * 0.5).floor()
	_cover.add_child(cook)
	_bar = ColorRect.new()
	_bar.color = Color(0.86, 0.45, 0.13)
	_bar.size = Vector2.ZERO
	_cover.add_child(_bar)


func _uncover() -> void:
	view.veiled = false
	_bar.size = Vector2.ZERO
	var top := _cover.get_parent()
	var t := create_tween()
	t.tween_interval(0.05)                                    # the picture is drawn in its full size again
	t.tween_property(_cover, "modulate:a", 0.0, 0.5)
	t.tween_callback(top.queue_free)


## until there are no more than so many paints left that this cart needs
func _paint_until(all: bool) -> void:
	var from := maxi(warm.left() if all else warm.waiting(), 1)
	warm.hurry = true
	while (warm.left() if all else warm.waiting()) > 0:
		await get_tree().process_frame
		_so_far(1.0 - float(warm.left() if all else warm.waiting()) / from)
	warm.hurry = false


## the line on the cover, only when it takes long
func _so_far(share: float) -> void:
	if Time.get_ticks_msec() - _covered > 500:
		var room := _cover.size
		_bar.size = Vector2(room.x * 0.16 * share, maxf(2.0, room.y * 0.006))
		_bar.position = Vector2(room.x * 0.42, room.y * 0.92)


## The menu opens as soon as everything in its picture is ready. The other paints follow behind it, see core/warm.gd
func _warm_up() -> void:
	_cover_up()
	var paints := (lively and not hasty or prepare) and DisplayServer.get_name() != "headless"      # a test doesn't wait for that
	warm.air = place.night.air()
	warm.kitchen = kitchen
	warm.finished.connect(pace.painted)
	add_child(warm)
	if paints:
		view.view.render_target_update_mode = SubViewport.UPDATE_DISABLED     # or everything in it would be prepared in one single picture
		await get_tree().process_frame
	var hands: Array[Node3D] = []
	for s: String in ["right", "left"]:
		var h: Node3D = load("res://assets/hands/hand_%s.glb" % s).instantiate()
		Paint.dress(h, Paint.mat("res://assets/hands/hand.png"))
		h.position = Vector3(0, 1.2, 0)
		world.add_child(h)
		hands.append(h)
	if kitchen.get_node_or_null("Guests"):                   # everybody who can come in through the forest or the network, once
		for k: String in Figure.KINDS:
			var f := Figure.build(k)
			f.position = Vector3(hands.size() * 0.4 - 2.5, 0.1, 4.8)      # in the title picture
			world.add_child(f)
			hands.append(f)
	if paints:
		await get_tree().process_frame                        # they stand where they belong now
		view.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await warm.unveil(world, title_cam, _so_far)
		warm.add_rest()
		warm.go()
		if prepare:
			view.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			await _paint_until(true)
			view.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 3:
		await get_tree().process_frame
	for h in hands:
		h.queue_free()
	_warm = true
	get_node("/root/Reader").done(lively)
	pace.opened(Time.get_ticks_msec() * 0.001)
	_uncover()


## whoever is quicker than the paints waits here, and then only for those of this cart
func _paints_first() -> void:
	_cover_up()
	view.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _paint_until(false)
	view.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := kitchen.my_cook()
	if c:                                                     # what the cook sees first
		c.camera.make_current()
		view.use_camera(c.camera)
		await warm.unveil(world, c.camera, _so_far)
	_uncover()


## a setting changed
func _heard(what: String) -> void:
	if what in ["", "view"] and kitchen.my_cook() and not title.on:
		kitchen.my_cook().camera.fov = Settings.now.view
	if what in ["", "calm"] and OS.has_feature("mobile"):
		Engine.max_fps = 30 if Settings.now.calm else 60
	if (what == "full" or what == "" and Settings.now.full) and lively and not OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.now.full else DisplayServer.WINDOW_MODE_WINDOWED)


func _exit_tree() -> void:
	get_tree().paused = false
	Settings.forget()
	Letters.forget()
	Basics.forget()
	Chalk.forget()
	Sketch.forget()
	Paint.forget()
	Figure.forget()


func to_front() -> void:
	cooking = false
	_rest()
	warm.idle = false
	hud.board.let_go()
	mouse.flat = null
	kitchen.looks = false
	touch.flat = null
	_capture()
	title_cam.make_current()
	view.use_camera(title_cam)
	var e: Evening = kitchen.get_node_or_null("Evening")
	if e and e.open:                                         # it writes down how everything is, before the words swim in the soup
		e.stop()
	var journey: Journey = kitchen.get_node_or_null("Journey")
	if journey:                                              # the words swim in the pot over the fire, so there has to be one
		journey.over()
	kitchen.clear_cooks()
	hud.cooking(false)
	var g := kitchen.get_node_or_null("Guests")
	if g:
		g.coming = false
	if lively and not practising:
		menu.open()
	Net.search(true)


func start() -> void:
	Net.search(false)
	if not Net.open():
		hud.toast("Friends can't join right now, but you can cook alone.")
	kitchen.add_cook(1, 0, Net.my_name())
	var day: Day = kitchen.get_node("Day")
	day.tidy()
	day.running = get_tree().current_scene == self           # in the tests it stands still
	var g := kitchen.get_node_or_null("Guests")
	if g:                                                    # only in the real game: in the tests nobody drops in
		g.coming = lively
	_sit_down()


func go(where: String) -> void:
	hud.note("Knocking ...")
	hud.knocking(true)
	Net.join(where)


## said yes in Steam's own window
func _asked(where: String) -> void:
	if where == Net.address and (Net.online or Net._knock > 0.0):
		return
	while warming():
		await get_tree().process_frame
	follow(where)


## To a friend who asked, from wherever one is: one's own cart is saved and shut first
func follow(where: String) -> void:
	if cooking:
		await leave()
	go(where)


## never mind
func turn_back() -> void:
	hud.note("")
	Net.cancel()
	Net.search(true)


func _joined(whole: Dictionary) -> void:
	if Phone.here() and whole.get("parts", {}).get("Journey", {}).get("on", false):
		await Net.give_up()
		_failed("Phones can't join a journey.")
		Net.search(true)
		return
	Net.search(false)
	hud.note("")
	hud.toast("", 0.0)
	if cooking:                                               # back after a cut
		hud.board.let_go()
		kitchen.clear_cooks()
	kitchen.become(whole)
	_sit_down()
	if _keep:
		var c := kitchen.my_cook()
		c.place = _keep[0]
		c.yaw = _keep[1]
		_keep = []


func _sit_down() -> void:
	pace.fresh()
	place.night.eases()
	cooking = true
	warm.idle = true
	hud.board.put_away()
	kitchen.looks = false
	var journey := kitchen.get_node_or_null("Journey") as Journey
	if journey:
		journey.first_look()
	var quick := warm.waiting() > 0                           # quicker than the paints
	if quick:
		await _paints_first()
		if not cooking or kitchen.my_cook() == null:
			return
		pace.fresh()
	var c := kitchen.my_cook()
	c.camera.fov = Settings.now.view
	if title.on and not practising and not quick:             # up from the pot and into the cook's eyes. After the cover one is there already
		title_cam.make_current()
		view.use_camera(title_cam)
		title.fly(c.camera, _arrive)
		hud.front.visible = false
		_capture()
	else:
		title.close()
		_arrive()


func _arrive() -> void:
	if not cooking or kitchen.my_cook() == null:
		return
	kitchen.my_cook().camera.make_current()
	view.use_camera(kitchen.my_cook().camera)
	mouse.flat = kitchen.flat
	kitchen.looks = true
	touch.flat = kitchen.flat
	hud.cooking(true)
	_company()
	_capture()


func _capture() -> void:
	if hud.paused():
		mouse.forget()
		touch.forget()
	var to := Input.MOUSE_MODE_CAPTURED if cooking and not hud.paused() and not hud.touch and not practising else Input.MOUSE_MODE_HIDDEN if PadInput.on else Input.MOUSE_MODE_VISIBLE
	if to != _mouse:
		pad.quiet()
	_mouse = to
	Input.mouse_mode = to


var _mouse := Input.MOUSE_MODE_VISIBLE


## from the mouse to a controller, or back: other pictures, and no pointer lies about
func _other_device() -> void:
	hud.other_device()
	_capture()


func leave() -> void:
	await Net.give_up()
	to_front()


func _failed(why: String) -> void:
	if cooking:
		to_front()
	hud.knocking(false)
	hud.note(why)


func _lost() -> void:
	var c := kitchen.my_cook()
	if c:
		_keep = [c.place, c.yaw]
	hud.toast("Connection lost. Coming back ...", 30.0)


func _company() -> void:
	var there := {}
	for c in kitchen.cooks.values():
		if c.peer != kitchen.me():
			there[c.peer] = c.title
	hud.friends(there)


func _button(b: String) -> void:
	match b:
		"menu":
			hud.show_pause(true)
		"orders":
			hud.orders.turn()
		"show":                                                # what the dot in the middle is on
			if kitchen.flat:
				kitchen.flat.shows = true


func _input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_F3:
		_show_speed = not _show_speed
		hud.speed("")
	elif e is InputEventKey and e.physical_keycode == KEY_TAB and not e.echo and cooking and not hud.paused() and not title.on:
		hud.orders.key(e.pressed)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and cooking and not hud.paused() and not title.on and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		hud.touch = false
		hud.cooking(true)
		_capture()


## one step back, or the slate
func _back() -> bool:
	if menu.back():
		return true
	if cooking and not title.on:
		hud.show_pause(true)
		return true
	return false


var _show_speed := false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if not _back() and not cooking:
				get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			touch.forget()
			mouse.forget()
			_away = lively and not practising
			if what == NOTIFICATION_APPLICATION_FOCUS_OUT and Settings.now.hush:
				AudioServer.set_bus_mute(0, true)
		NOTIFICATION_APPLICATION_FOCUS_IN:
			AudioServer.set_bus_mute(0, false)
			_away = false


var _away := false               # another window lies before the game


## Alone, the world waits while you read the slate or the notebook, or look at another window: nothing burns behind your back. With friends
## it goes on, also as soon as one comes in. Flames, wind, signs and the way in for friends don't stop
func _rest(dt := 0.0) -> void:
	_rests = _rests + dt if cooking and not title.on and kitchen.cooks.size() < 2 and (hud.paused() or _away) else 0.0
	var waits := _rests > 0.05                                # what belongs to the slate has gone from its place by then, such as the notebook from its cord
	if get_tree().paused != waits:
		get_tree().paused = waits


var _rests := 0.0


func _process(dt: float) -> void:
	_t += dt
	_rest(dt)
	if not cooking or title.on:
		return
	if hud.paused() == (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) and not hud.touch:
		_capture()
	_hints()
	Sfx.hold("camp", "fire", Clearing.CAMP + Vector3(0, 0.3, 0), 0.85, 2.6)
	if Clearing.fire != Vector2.ZERO:                         # on a journey the cooks' own has to be lit first
		Sfx.hold("fire", "fire", Clearing.FIRE + Vector3(0, 0.3, 0), 0.35 + 0.65 * Clearing.fire.x, 2.6)
	var ears := get_viewport().get_camera_3d() if view.view.get_camera_3d() == null else view.view.get_camera_3d()
	if ears:                                                  # the wind is all around
		Sfx.hold("wind", "wind", ears.global_position + Vector3(0, 1.5, 0), 0.8)
	if _show_speed and _check == null:
		hud.speed("%d fps" % Engine.get_frames_per_second())


## no words: a small picture of the movement, until you have done it once
func _hints() -> void:
	var f := kitchen.flat
	if f == null or hud.paused() or _check:
		Missing.now = null
		hud.aim("", false)
		hud.named("")
		hud.ring({})
		return
	hud.row(Steps.now(kitchen))
	var easy := f._job as EasyJob if f.state in [FlatHands.FREE, FlatHands.CARRY, FlatHands.WORK] else null
	hud.ring(easy.ring() if easy else f._job.ring() if f.state == FlatHands.WORK and f._job else {}, f.at * hud.size / f.view_size if f.by_finger else Vector2.INF)
	if easy:                                                   # the ring says all there is to say
		hud.aim("easy", false, true)
		hud.named("")
		hud.backs(f.puts_back.word() if f.puts_back and not f.working() else "")
		hud.hands(false, f.done)
		return
	var what := ""
	if f.working():
		what = {FlatHands.POUR: "pour", FlatHands.STIR: "stir"}.get(f.state, f._job.title() if f._job else "")
	elif f.state == FlatHands.FREE or f.state == FlatHands.CARRY:
		what = "sure" if f.job == "throw" and f.sure else f.job
	var way: String = {"pour": HandJob.easiest("down"), "stir": HandJob.easiest("round")}.get(what, "")
	if way == "" and f._job and f._job.title() == what:
		way = "hold" if HandJob.helped() and f._job.alone(0.1) != Vector2.ZERO else f._job.motion()      # the easiest way to do it is shown, moving as well only makes it quicker
	hud.aim(what, not f.done.has("wheel" if way == "wheel" else what), f.working(), way)
	var see := f.over if f.state in [FlatHands.FREE, FlatHands.CARRY] and is_instance_valid(f.over) and f.over != f.hand().held else null
	if what == "add":                                          # not the pot: what goes in next
		see = f.tray.next
	elif see and f._job and f._job.title() == what and f._job.meant_one():
		see = f._job.meant_one()
	var says := "" if f._job == null else f._job.tells() if f.working() else f._job.says()
	var lost := Missing.look(f) if Settings.now.names and says == "" else {}
	if lost:
		hud.named(lost.word, f.at * hud.size / f.view_size if f.by_finger else Vector2.INF, lost.more, Cook.COLORS[lost.cook.seat % 4].lightened(0.45) if lost.cook else Marks.CHALK)
	else:
		hud.named((says if says else Deeds.line(what, Names.served(see) if Deeds.silent(what) else Names.of(see), Names.inside(see))) if Settings.now.names else "", f.at * hud.size / f.view_size if f.by_finger else Vector2.INF, f._job.more() if f._job and not f.working() else "")
	hud.backs(f.puts_back.word() if f.puts_back and not f.working() else "")
	hud.hands(f.hand().held != null and f.state != FlatHands.TAKING, f.done, not (f.hand().held is Haul or f.hand().held is FireLoad), what == "add" or f.tray.pot != null, f._job == null and what in ["", "put", "throw", "sure", "offer"] or what == "put", f.laying.can_turn())


# ------------------------------------------------------------ measuring

func speed_check() -> void:
	if _check:
		return
	_check = SpeedCheck.new()
	_check.kitchen = kitchen
	_check.hud = hud
	_check.view = view
	_check.finished.connect(func(t: String) -> void:
		_check = null
		hud.speed("")
		hud.toast(t, 30.0))
	add_child(_check)
