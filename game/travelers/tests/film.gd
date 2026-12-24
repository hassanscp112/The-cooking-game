extends Node
## Plays a traveler's whole visit in the running game and keeps a picture every so often.
##   godot res://travelers/tests/film.tscn --fixed-fps 30 -- OUT_DIR witch "arrive; wait 3; good; leave" EVERY [cam X Y Z TX TY TZ FOV] 
## EVERY: one picture for so many frames. Without cam it is seen through the cook's eyes.

var main: Main
var who: Traveler
var out := ""
var every := 10
var n := 0
var running := false


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	every = int(a[3])
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6:
		await get_tree().process_frame
	main.start()
	who = Stage.bring(main, a[1])
	var words := a[4].split(" ", false) if a.size() > 4 else PackedStringArray()
	if words.size() > 7 and words[0] == "cam":
		main.set_process(false)
		main.title_cam.fov = float(words[7])
		main.title_cam.make_current()
		main.view.use_camera(main.title_cam)
		main.title_cam.look_at_from_position(Vector3(float(words[1]), float(words[2]), float(words[3])), Vector3(float(words[4]), float(words[5]), float(words[6])))
	main.hud.visible = false
	RenderingServer.render_loop_enabled = false
	running = true
	for c in a[2].split(";"):
		var w := c.strip_edges().split(" ", false)
		match w[0]:
			"arrive":
				who.arrive()
				await who.arrived
			"seed":
				seed(int(w[1]))
			"stand":
				who.stand()
			"wait":
				await get_tree().create_timer(float(w[1])).timeout
			"nose":
				await who._nose(who.new_run())
			"good", "bad":
				who.eat(w[0] == "good")
				await who.finished
			"leave":
				who.leave()
				await who.gone
	running = false
	print("FILM ", n / every, " pictures, ", n / 30.0, " seconds")
	get_tree().quit()


func _process(_dt: float) -> void:
	if not running:
		return
	n += 1
	if n % every == 0:
		RenderingServer.render_loop_enabled = true
		RenderingServer.force_draw(false)
		var im := get_viewport().get_texture().get_image()
		if every == 1:
			im.save_jpg("%s/f%04d.jpg" % [out, n], 0.96)
		else:
			im.save_png("%s/f%04d.png" % [out, n / every])
		RenderingServer.render_loop_enabled = false
