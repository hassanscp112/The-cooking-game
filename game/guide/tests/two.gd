extends "res://tests/book_two.gd"
## One of two cooks in the check two.sh. More commands than in book_two.gd:
##   guide 0|1 [LEARNT]     somebody is shown how to cook here, or not          says KEY S     waits until that is the sheet; "-": nothing in all that time
##   water ML               so much is in the cooks' pot (on the host)           salty          a bowl of far too salty soup beside the first slip (on the host)


func _prepare() -> void:
	super()
	Settings.keep = false


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var k := main.kitchen
	match w[0]:
		"guide":
			Settings.now.learnt = w[2] if w.size() > 2 else ""
			Settings.now.guide = w[1] == "1"
		"says":
			var t := 0.0
			var key := ""
			while t < float(w[2]) and (key != w[1] or w[1] == "-"):
				await get_tree().process_frame
				t += get_process_delta_time()
				key = Guide.at(k).sheet.get("key", "")
				if w[1] == "-" and key:
					break
			var pot := Guide.at(k).pot_now()
			print("       the pot: ", pot, " ", k.get_node("Liquids").brews[pot.id].parts if pot else {}, ", cooks: ", k.cooks.size())
			print("%s says %s, it is %s" % ["fine " if key == w[1] or w[1] == "-" and key == "" else "WRONG", w[1], key])
		"water":
			var l: Liquids = k.get_node("Liquids")
			l.brews[Guide.at(k).pot_now().id] = Brew.new({water = float(w[1])}, 20.0)
		"salty":
			var l: Liquids = k.get_node("Liquids")
			var e: Evening = k.get_node("Evening")
			var b: Item = k.of("bowl")[0]
			e.slips.values()[0].want = {}                    # whatever it asked for: now only the salt is wrong
			b.set_boss(k.me())
			b.global_transform = Transform3D(Basis(), Vector3(Evening.SPOTS[e.slips.values()[0].spot], Kitchen.TOP + 0.02, Evening.SERVE_Z))
			b.reset_physics_interpolation()
			l.brews[b.id] = Brew.new({water = 280.0, carrot = 50.0, onion = 60.0}, 66.0)
			l.brews[b.id].melted["~salt"] = 9.0
		_:
			await super(c)
