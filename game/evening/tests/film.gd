extends Node
## Pictures of the evening, to look at them large:   xvfb-run -a godot --fixed-fps 30 res://evening/tests/film.tscn -- OUT_DIR

var main := Main.new()
var out := ""
var k: Kitchen
var e: Evening
var g: Guests
var n := 0


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	out = OS.get_cmdline_user_args()[0]
	get_window().size = Vector2i(1280, 720)
	get_tree().root.add_child.call_deferred(main)
	await wait(0.8)
	k = main.kitchen
	main.start()
	e = k.get_node("Evening")
	g = k.get_node("Guests")
	g.next_kids = []
	e.on = true
	k.get_node("Day").set_to(18.2, 1)
	await wait(0.5)
	await story()
	print("done")
	get_tree().quit()


func story() -> void:
	var who := ["wanderer", "lantern", "sleeper", "door", "nest"]
	var c := k.my_cook()
	for i in 5:
		g.next_kind = who[i]
		var m := g.call_one()
		if m < 0:                                            # not enough seats: only its slip
			m = 100 + i
			e._wishes(m, who[i])
			e._seen[m] = {slip = false, coins = true}
			e.lay_slip(m)
			continue
		await get_tree().process_frame
		await get_tree().process_frame
		e._seen[m].slip = false
		e.lay_slip(m)
	for i in 4:
		e.purse.lay(500 + i, Vector3(-0.1 + 0.33 * i, 1.0, 0.47), [5, 8, 3, 13][i])
	e.coins = 47
	e.purse.tell(47)
	await wait(1.0)
	await see("counter", Vector2(0.0, -1.1), Vector3(0.0, 1.0, 0.55))
	await see("jar", Vector2(-0.75, -0.95), Vector3(-0.80, 1.05, 0.55))
	for id: int in e.slips.keys():
		var p: Vector3 = Evening.SPOTS[e.slips[id].spot] * Vector3.RIGHT + Vector3(0, 1.05, Evening.SLIP_Z)
		if n < 6:
			e._verdict(id, ["All of it. All of it!", "Too much salt. I can taste the sea.", "Mmm. Good night.", "Knock, knock. Yes.", "Where is the bread?"][n % 5], 5, "pleased", "all")
			e._says(id) if e._seen.has(id) else null
			await see("slip_%s" % e.slips[id].by, Vector2(p.x, -0.9), p, 2.0)


func see(what: String, from: Vector2, at: Vector3, secs := 0.8) -> void:
	var c := k.my_cook()
	c.stride = Stride.new()
	c.place = from
	c.stride.feet = Clearing.high(from)
	await wait(0.05)
	k.flat.look_to(at)
	await wait(secs)
	k.flat.look_to(at)
	await wait(0.1)
	await shot(what)


## nothing is drawn between two pictures: that alone makes it ten times as quick
func shot(what: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, what])
	RenderingServer.render_loop_enabled = false
	n += 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
