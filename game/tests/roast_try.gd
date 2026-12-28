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
		"rgo":                                              # rgo X Z: goes there, from the middle of the fire, as if the pole still stood where these tests were written
			var at := Vector2(float(w[1]), float(w[2])).rotated(deg_to_rad(Places.FIRE.roast_pole[0] - 283.3)) + Vector2(Clearing.FIRE.x, Clearing.FIRE.z)
			await super("go %f %f" % [at.x, at.y])
		"peg":                                              # peg [S]: looks at what hangs on the peg
			var l := k.thing(r._leg) as Food
			await _look(func() -> Vector3: return l.global_transform * l.heart() if l else r._peg().origin, float(w[1]) if w.size() > 1 else 0.3)
		"on":                                               # on brush: mine, not the one of the masgouf
			if w[1] == "brush":
				await _look(func() -> Vector3: return r.brush.global_position, float(w[2]) if w.size() > 2 else 0.3)
			else:
				await super(c)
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
		"raw_off":                                          # it doesn't turn any more
			r.turn = 0.0
			r.spin = 0.0
			r.let_go(0.0)
		"turned":                                           # turned ANGLE: it hangs still, and like this
			r.turn = float(w[1])
			r.spin = 0.0
			r.let_go(0.0)
		"same":                                             # same WHEN: all there is to compare with my friends
			var all := {}
			for l: Limb in k.every(Limb):
				if l == r.hung or l.on_body == null and l.id != r._leg:
					var by := l.by_crust()
					var p := l.global_position
					all[str(l.id)] = [snappedf(l.mass * 1000.0, 0.1), snappedf(by[0], 0.001), snappedf(by[1], 0.001), snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]
			var b: Brew = (k.get_node("Liquids") as Liquids).brews.get(r.pan.id)
			print("SAME %s %s" % [w[1], JSON.stringify({hung = r.hung.id if r.hung else -1, leg = r._leg, swing = r.swing, sweet = r.parts()[0].crust.sweet if r.parts() else 0.0, ml = b.amount() if b else 0.0, parts = all})])
		"pole":                                             # pole [S] [ALONG]: looks at the pole
			await _look(func() -> Vector3: return r.along(float(w[2]) if w.size() > 2 else 0.5), float(w[1]) if w.size() > 1 else 0.3)
		"brushed":                                          # brushed WHAT [ML]: the brush in the hand is full of it
			var t := k.my_cook().hands[0].held as SauceTool
			if t:
				var b := Brew.new()
				b.parts = {w[1]: 100.0}
				r.dips._dipped(t.id, r.pan.id, {w[1]: 34.0}, 34.0, b.colour(), 0.0, 20.0)
				if k.linked() and multiplayer.get_peers():
					r.dips._say_dipped.rpc(t.id, r.pan.id, {w[1]: 34.0}, 34.0, b.colour(), 0.0, 20.0)
		"fat":                                              # fat ML: so much lies in the pan
			(k.get_node("Liquids") as Liquids).fill(r.pan, {dihn = float(w[1])}, 90.0)
		"swing":
			r.push(float(w[1]) - r._to_swing)
		"oven":                                             # oven HOT BURNS
			var o: Oven = main.kitchen.get_node("Oven")
			o.hot = float(w[1])
			o.hearth.flame = float(w[2])
			o.hearth.embers = maxf(o.hearth.embers, 0.7)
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
			print("MARK film %s from %d" % [w[1], Engine.get_process_frames()])      # with --write-movie: where its sound is
		"film_off":
			_reel = ""
			RenderingServer.render_loop_enabled = false
		_:
			await super(c)
