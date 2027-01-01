extends "res://tests/easy.gd"
## Films how little it takes: the button goes down and stays, nothing else moves. One part at a time: pour, stir, cut or pan. The first pictures are
## black, it prints which one is the first and which the last:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_easy.tscn -- pour


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # needs --fixed-fps, which --write-movie comes with
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	c = k.my_cook()
	await wait(0.8)
	await call("_" + OS.get_cmdline_user_args()[0])
	print("FILM to picture ", Engine.get_process_frames())
	get_tree().quit()


func begin() -> void:
	await wait(0.3)
	RenderingServer.render_loop_enabled = true
	print("FILM from picture ", Engine.get_process_frames())
	await wait(0.6)


func holds(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false
	await wait(1.0)


func presses() -> void:
	f.grip = true
	await wait(0.1)
	f.grip = false


## this is in my hand, full of water or empty
func with(v: Item, water := 0.0) -> void:
	loose(v)
	var b: Brew = liquids().brews.get(v.id)
	if b:
		b.parts = {}
		b.bits = {}
		b._sum = -1.0
		if water > 0.0:
			liquids().fill(v, {water = water}, 20.0)
	await wait(0.1)
	await give(v)


## the one that lies across it
func pots_ladle() -> Item:
	var all: Array = k.of("ladle")
	var at: Vector3 = thing("pot").global_position
	all.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.distance_to(at) < b.global_position.distance_to(at))
	return all[0]


func over_the_pot(job: String) -> void:
	var pot: Item = thing("pot")
	await before(func() -> Vector3: return mouth(pot), func() -> bool: return f.job == job)


func _pour() -> void:
	await with(thing("jug"), 900.0)
	await over_the_pot("pour")
	await begin()
	await holds(2.6)
	presses()
	await wait(1.6)


func _stir() -> void:
	await with(pots_ladle())
	await over_the_pot("stir")
	await begin()
	await holds(3.2)


func _cut() -> void:
	var board := thing("board")
	_food = k.items.filter(func(i: Item) -> bool: return i.kind == "carrot" and i is Food and i.root == i.id and i.cuts == 0)[0]
	loose(_food)
	for o: Item in k.items:
		if o is Food and o != _food and o.global_position.distance_to(board.global_position) < 0.3 and not o.inside and not o.shelved:
			k.claim(o)
			o.global_position += Vector3(0, 0, 2.5)
	k.claim(_food)
	_food.global_transform = Transform3D(Basis(), board.global_position + Vector3.UP * 0.07)
	await wait(0.8)
	await with(thing("knife"))
	await before(func() -> Vector3: return middle(_food), func() -> bool: return f.job == "cut")
	await begin()
	await holds(3.9)
	f.look_to(thing("board").global_position + Vector3(0.10, 0.02, -0.10))
	await wait(0.5)
	await holds(1.5)


func _pan() -> void:
	var pan := thing(Frying.PAN)
	loose(pan)
	InPan.fill(k, InPan.cut(k, InPan.whole(k, "onion")[0], 0.014, 1))
	await wait(0.8)
	await give(pan)
	await over_the_pot("pour")
	await begin()
	presses()
	await wait(3.0)
