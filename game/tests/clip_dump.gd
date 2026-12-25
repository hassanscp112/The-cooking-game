extends "res://tests/play.gd"
## Writes down the shape of everything that is seen, so that tools/clip/find.py can say what is stuck in what.
##   godot --headless res://tests/clip_dump.tscn -- OUT_DIR "start; wait 1; dump camp"
## All commands of play.gd, and
##   dump NAME [M]      everything within M metres of the cook (or all of it): OUT_DIR/NAME.clip
##   all                every station is there, as when everything is bought
##   guests N           so many travelers come and sit down at once
##   film NAME S N      while the next commands run: N dumps, one every S seconds

var _every := 0.0
var _left_n := 0
var _film_name := ""
var _since := 0.0
var _far := 2.2


func _process(dt: float) -> void:
	super(dt)
	if _left_n > 0:
		_since += dt
		if _since >= _every:
			_since = 0.0
			_left_n -= 1
			dump("%s_%02d" % [_film_name, _left_n], _far)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	match w[0] if w else "":
		"dump":
			dump(w[1], float(w[2]) if w.size() > 2 else 0.0)
		"film":
			_film_name = w[1]
			_every = float(w[2])
			_left_n = int(w[3])
			_since = _every
		"all":
			for p in Plugs.all():
				if p.get("node"):
					main.kitchen.bring_part(p.title)
		"guests":
			var g: Guests = main.kitchen.get_node("Guests")
			for i in int(w[1]):
				var k := g.call_one()
				await get_tree().process_frame
				var t: Traveler = g.who.get(k)
				if t:
					t.new_run()
					t.skip_to(t.spot, t.yaw, true, "")
					t.wait_here()
		_:
			await super(c)


func dump(name_: String, far := 0.0) -> void:
	ClipShapes.dump(main, out.path_join(name_ + ".clip"), far)
