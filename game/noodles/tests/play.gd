extends "res://tests/soup_play.gd"
## soup_play.gd with some commands for noodles:
## pulls N [S] (while the hands have the dough: N times apart and together, S seconds each), bundles (every bundle there is)
## fast 1: only pictures are drawn, not what is between them (the soup's colours need that)

var _fast := false


func _process(dt: float) -> void:
	super(dt)
	if _fast and not _shooting:
		RenderingServer.render_loop_enabled = false


var _shooting := false


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	match w[0]:
		"fast":
			_fast = w[1] == "1"
		"shot":
			_shooting = true
			await super(c)
			_shooting = false
		"pulls":
			var secs := float(w[2]) if w.size() > 2 else 1.1
			for i in int(w[1]):
				await _do("drag %f 0 %f" % [0.50 if i % 2 == 0 else -0.50, secs * 0.55])
				await _do("drag %f 0 %f" % [-0.34 if i % 2 == 0 else 0.34, secs * 0.45])
		"bundles":
			for it in main.kitchen.items:
				if it is NoodleBundle:
					print("BUNDLE %d how %s count %d long %.2f thick %.2f mm grams %.0f cooked %.2f wet %.2f on %d live %d at %s" % [it.id, it._how, it.count, it.long, it.thick() * 1000.0, it.grams, it.cooked, it.wet, it.on, it.strands.live, it.global_position.snappedf(0.01)])
		_:
			await super(c)
