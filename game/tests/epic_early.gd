extends "res://tests/play.gd"
## A friend with an empty shader cache who types the code the moment the menu is there, while most paints are still to come.
## Everything is drawn, as in the real game. Says what was still to paint, and the longest time it stood still. See tests/epic_real.sh early

var _last := 0
var _still := 0.0
var _when := 0.0


func _ready() -> void:
	process_priority = 100
	out = OS.get_cmdline_user_args()[0]
	main = Main.new()
	main.name = "Main"
	main.lively = true
	Settings.keep = false
	Net.lost.connect(func() -> void: print("LINE CUT at %.1f s" % _now()))
	Net.joined.connect(func(_w: Dictionary) -> void: _say("the kitchen came"))
	get_tree().root.add_child.call_deferred(main)
	while not main.is_inside_tree() or main.warming():
		await get_tree().process_frame
	_say("menu")
	for c in OS.get_cmdline_user_args()[1].split(";"):
		await _do(c.strip_edges())
	_say("end")
	get_tree().quit()


func _do(c: String) -> void:
	if c == "painted":                                        # until this cart waits for nothing more and one stands in the kitchen
		while not main.cooking or main.warm.waiting() > 0 or main.title.on:
			await get_tree().process_frame
		_say("in the kitchen")
	elif c.begins_with("early"):                              # only true when paints are really left
		_say(c)
		print("EARLY ", main.warm.waiting())
	else:
		await super(c)


func _process(dt: float) -> void:
	super(dt)
	var t := Time.get_ticks_msec()
	if _last and (t - _last) * 0.001 > _still:
		_still = (t - _last) * 0.001
		_when = _now()
	_last = t


static func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _say(what: String) -> void:
	print("STEP %-18s %.1f s, to paint for this cart %d, in all %d, stood still at most %.1f s (at %.1f)" % [what, _now(), main.warm.waiting(), main.warm.left(), _still, _when])
	_still = 0.0
