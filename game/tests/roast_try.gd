extends "res://tests/play.gd"
## Plays the roast by itself for pictures and films, see tests/play.gd. More commands:
##   flick SPEED, haste TIMES, run S (time passes), raw, film_on NAME, film_off (every frame as a picture; start with --fixed-fps 24)


var _reel := ""
var _reel_was := ""
var _n := 0


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(func() -> void:
		if _reel:
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s/%04d.jpg" % [_reel, _n]), 0.93)
			_n += 1)
	super()


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k: Kitchen = main.kitchen
	var r := Roast.at(k)
	match w[0] if w else "":
		"flick":
			r.flick(float(w[1]), Vector2(float(w[2]), float(w[3])) if w.size() > 3 else Vector2.ZERO)
		"haste":
			RoastCrust.haste = float(w[1])
		"raw":                                              # what hangs there is raw again
			for l in r.parts():
				l.take_crust(RoastCrust.new())
		"peg":                                              # peg [S]: looks at what hangs on the peg
			var l := k.thing(r._leg) as Food
			await _look(func() -> Vector3: return l.global_transform * l.heart() if l else r._peg().origin, float(w[1]) if w.size() > 1 else 0.3)
		"hung":                                             # hung [S] [UP]: looks at what hangs on the hook, or at the hook
			await _look(func() -> Vector3: return (r.hung.global_transform * r.hung.heart() if r.hung is Food else r.hook.global_position + Vector3.DOWN * 0.25) + Vector3.UP * (float(w[2]) if w.size() > 2 else 0.0), float(w[1]) if w.size() > 1 else 0.3)
		"roast":                                            # what is known about it
			print("SEE roast hangs %s turn %.2f spin %.2f swing %.2f sag %.3f leg %d pan %s %s" % [r.hung.kind if r.hung else "-", r.turn, r.spin, r.swing, r._sag, r._leg, r.pan.shelved, r.parts().map(func(l: Limb) -> String: return "%s brown %.2f done %.2f cuts %d g %d" % [l.kind, l.by_crust()[1], l.by_crust()[0], l.cuts, l.mass * 1000.0])])
		"hang":                                             # hang KIND: a new one on the hook, at once
			var old := r.hung
			if old:
				r._off(old)
				k.vanish(old)
			var it: Item
			if Animals.at(k) and Cards.all[w[1]].has("plan"):
				var ids := range(k.new_id(), 99999).slice(0, Cards.all[w[1]].plan.size() + 1)
				it = Animals.at(k)._bring(w[1], ids, r._bow())
			else:
				it = k.make(w[1], k.new_id(), r._bow())
			r._on(it)
		"golden":                                           # golden BROWN DEEP: as if it had hung there for minutes
			RoastCrust.haste = 1.0
			for l in r.parts():
				l.crust.brown.fill(float(w[1]))
				l.crust.deep.fill(float(w[2]))
				l.crust.touched = true
				l.crust.show()
		"pole":                                             # pole [S] [ALONG]: looks at the pole
			await _look(func() -> Vector3: return r.along(float(w[2]) if w.size() > 2 else 0.5), float(w[1]) if w.size() > 1 else 0.3)
		"brushed":                                          # brushed WHAT [ML]: the brush in the hand is full of it
			var t := k.my_cook().hands[0].held as SauceTool
			if t:
				var b := Brew.new()
				b.parts = {w[1]: 100.0}
				t.take({w[1]: 34.0}, 34.0, b.colour(), 0.0, 20.0)
		"fat":                                              # fat ML: so much lies in the pan
			(k.get_node("Liquids") as Liquids).fill(r.pan, {dihn = float(w[1])}, 90.0)
		"swing":
			r.push(float(w[1]) - r._to_swing)
		"oven":                                             # oven HOT BURNS
			var o: Oven = main.kitchen.get_node("Oven")
			o.hot = float(w[1])
			o.burns = float(w[2])
		"bake":                                             # bake TIMES: so many times faster
			Oven.haste = float(w[1])
		"ocam":                                             # ocam X Y Z TX TY TZ FOV: a view in the oven's own space
			var o: Oven = main.kitchen.get_node("Oven")
			var a := o.room.to_global(Vector3(float(w[1]), float(w[2]), float(w[3])))
			var b := o.room.to_global(Vector3(float(w[4]), float(w[5]), float(w[6])))
			await super("cam %f %f %f %f %f %f %s" % [a.x, a.y, a.z, b.x, b.y, b.z, w[7]])
		"cost":                                             # what the last picture took
			var id := main.view.view.get_viewport_rid()
			print("COST draws %d triangles %d" % [RenderingServer.viewport_get_render_info(id, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(id, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		"film_on":                                          # every frame from here on is a picture; start with --fixed-fps
			DirAccess.make_dir_recursive_absolute(out.path_join(w[1]))
			RenderingServer.render_loop_enabled = true
			if _reel_was != w[1]:                                  # the same name again: it goes on
				_n = 0
			_reel = w[1]
			_reel_was = w[1]
		"film_off":
			_reel = ""
			RenderingServer.render_loop_enabled = false
		_:
			await super(c)
