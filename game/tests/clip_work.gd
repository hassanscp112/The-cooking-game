extends "res://tests/clip_walk.gd"
## Takes every tool to everything it can work on, does the work, and measures in every second frame whether the tool, the hands or the arms are
## inside a table, a wall, a station or a thing that is not being worked on.
##   godot --headless --fixed-fps 60 res://tests/clip_work.tscn -- check                 every tool
##   godot --headless --fixed-fps 60 res://tests/clip_work.tscn -- check ladle knife     only these
##   ... trace                                                                           says where, and in what state the hand was
## Ends with the number of motions in which something is inside for longer than SECS

const SECS := 0.12        # fingers that close round a handle lying on the wood brush it for a moment
var _n := 0
var _bad := 0


func _process(_dt: float) -> void:
	if _now == "" or main == null or main.kitchen.my_cook() == null:
		return
	_n += 1
	if _n % 2 == 0:
		var f := main.kitchen.flat
		for o: Variant in [f.over, f.hand().held, f.other().held]:                  # what is being worked on: a knife is in the carrot
			if is_instance_valid(o):
				for i: Item in [o] + o.cargo:
					if i.get_rid() not in _skip:
						_skip.append(i.get_rid())
		_measure(_now, f.hand().held)


func _begin(what: String) -> void:
	_now = what
	_all = 0
	_in.clear()
	_skip.clear()


func _done() -> void:
	var t := ""
	for what: String in _in:
		var e: Array = _in[what]
		if e[0] * 2 / 60.0 > SECS:
			t += "  %s %.2f s, worst %.0f %% of it, in %s;" % [what, e[0] * 2 / 60.0, 100.0 * e[1], ", ".join(e[3].keys().map(func(w: String) -> String: return "%s %d" % [w, e[3][w]]))]
	_bad += int(t != "")
	print("%s %-28s%s" % ["BAD " if t else "ok  ", _now, t])
	_now = ""


func _count(what: String, pts: PackedVector3Array, more: float, mask := 1, own: Item = null) -> void:
	if what in ["body", "eye"]:
		return
	var was: int = _in.get(what, [0])[0]
	super(what, pts, more, mask, own)
	if trace and _in.get(what, [0])[0] > was:
		var f := main.kitchen.flat
		print("  state %s job %s for %.2f, left %s, hands %.2v %.2v, ends %.2v .. %.2v" % [FlatHands.WORDS[f.state], f._job.get_script().resource_path.get_file() if f._job else "", f._t, f._l_does, f.hand().shown.origin, f.other().shown.origin, pts[0], pts[-1]])


func _ready() -> void:
	process_priority = 100
	var a := Array(OS.get_cmdline_user_args())
	out = a.pop_front() if a else "check"
	check = true
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.start()
	main.mouse.set_process(false)
	trace = "trace" in a
	a.erase("trace")
	for p in Plugs.all():
		if p.get("node"):
			main.kitchen.bring_part(p.title)
	await get_tree().create_timer(1.5).timeout
	if a.is_empty():
		a = Cards.all.keys().filter(func(k: String) -> bool: return _tool(Cards.all[k]))
	for k: String in a:
		if Cards.all[k].has("hangs") or not Cards.all[k].has("grips"):
			continue
		await _sheet(k)
	print("CLIP WORK: %d faults" % _bad)
	get_tree().quit(mini(_bad, 100))


## in front of it where a cook can really stand, and there on its own feet
func _near_to(p: Vector3) -> void:
	var c := main.kitchen.my_cook()
	var q := Vector2(p.x, p.z)
	var from := c.place
	if q.distance_to(c.place) > 1.3 or main.kitchen.way_for(from, from, c.stride.feet).distance_to(from) > 0.05:
		from = Vector2(q.x * 0.9, _behind) if absf(q.x) < 1.8 and absf(q.y) < Kitchen.TABLE.y + 0.16 else q + (Vector2(0, 0) - q).normalized() * TRY
	for h: Horse in main.kitchen.find_children("*", "Horse", true, false):       # one stands before its head, not in its belly
		if Vector2(h.global_position.x, h.global_position.z).distance_to(q) < 1.6:
			var m := h.mouth()
			var on := Vector2(m.x - h.global_position.x, m.z - h.global_position.z).normalized()
			from = Vector2(m.x, m.z) + on * 0.95
	c.stride.feet = Clearing.bed(from)
	for i in 4:
		from = main.kitchen.way_for(from, from, c.stride.feet)
	c.place = from
	for i in 20:                                             # the hands need a moment
		await get_tree().process_frame
