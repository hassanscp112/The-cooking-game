extends "res://tests/play.gd"
## One of two cooks in the check book_two.sh. More commands than in play.gd:
##   pages N          N dishes in the notebook          comes KIND   a traveler comes and lays down a slip
##   asks N I         the Nth asks for the dish on page I again               got N        the Nth has it
##   shows I          waits until the book hangs open at page I, -1: until it is shut          fast N       time goes N times as fast
##   flag NAME        and on the other device: after NAME


func _prepare() -> void:
	Saved.dir = out.path_join("save") + "/"


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var e: Evening = main.kitchen.get_node("Evening")
	match w[0]:
		"pages":
			e.pages = load("res://tests/book_pages.gd").new(int(w[1])).pages
			e.pages_changed.emit()
		"flag":                                              # flag NAME ... after NAME: one device waits for another
			FileAccess.open(out.path_join("../" + w[1] + ".flag"), FileAccess.WRITE).store_8(1)
		"after":
			while not FileAccess.file_exists(out.path_join("../" + w[1] + ".flag")):
				await get_tree().process_frame
		"fast":
			Engine.time_scale = float(w[1])
		"comes":
			var g := e.guests()
			var were := e.slips.size()
			e.on = true
			g.next_kind = w[1]
			g.call_one("")
			g.next_kind = ""
			while e.slips.size() == were or not e._seen.get(e.slips.keys()[-1], {}).get("slip", false):
				await get_tree().process_frame
			await _do("asks %d -1" % were)
		"asks":
			var n: int = e.slips.keys()[int(w[1])]
			var p: Dictionary = e.pages[int(w[2])] if int(w[2]) >= 0 else {}
			e._all(e._slip, [n, "That %s again, please." % p.name if p else "Something warm. Anything.", e.slips[n].by, e.slips[n].spot, p.get("key", "")])
		"got":
			e._all(e._verdict, [e.slips.keys()[int(w[1])], "As good as the last time.", 5, "delighted", "all"])
		"shows":
			var h: HungBook = main.kitchen.get_node("Notebook")
			var until := Time.get_ticks_msec() + 30000
			while Time.get_ticks_msec() < until:
				var key: String = "" if w[1] == "-1" else e.pages[int(w[1])].key if e.pages.size() > int(w[1]) else "not here yet"
				if h.shows == key and h._open == (0.0 if key == "" else 1.0):
					print("BOOK open at ", key if key else "nothing", ", foods ", Meal.rough(e.page_of(key).dish) if key else [])
					return
				await get_tree().process_frame
			print("WRONG: the book never was open at ", w[1], ", it is at ", h.shows)
		_:
			await super(c)
