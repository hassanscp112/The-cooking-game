extends "res://tests/soup_play.gd"
## A friend works at the host's hanging pot on a journey, and both see the same: see tests/pot_far.sh
## fire: a fire with poles and an open pot on the ground, 14 l of water in it. hang DEGREES: so it is hung. side DEGREES [Y]: stands there and looks into it.
## own ID: that thing is in my hand. hold SECONDS. stirs SECONDS. need JOB. pot NAME: what I see, one line to compare

const THINGS := ["bucket", "bowl", "ladle"]


func _pot() -> Hung:
	return main.kitchen.get_node("Travel").pot


## The one with the highest number, the same for all: how many a journey begins with changes. Of the bowls that is the one on top of its pile
func _one(what: String) -> Item:
	var all := main.kitchen.of(what).filter(func(it: Item) -> bool: return it.id < 6000 or what == "bucket")
	return all.reduce(func(a: Item, b: Item) -> Item: return a if a.id > b.id else b)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	var f := k.flat if k else null
	match w[0] if w else "":
		"fire":
			var j: Journey = k.get_node("Journey")
			j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
			j.fire._hearth().start()
			var t: Travel = k.get_node("Travel")
			t.act("lay", [t.poles.id, "stand", 0.0, Vector2.INF])
			t.act("open", [1.0])
			(k.get_node("Liquids") as Liquids).brews[t.pot.id] = Brew.new({water = 14000.0}, 90.0)
			await get_tree().create_timer(1.0).timeout
		"hang":
			k.get_node("Travel").act("lay", [_pot().id, "chain", deg_to_rad(float(w[1])), Vector2.INF])
			await get_tree().create_timer(1.6).timeout
		"side":
			var a := deg_to_rad(float(w[1]))
			var me := k.my_cook()
			me.place = Vector2(Clearing.FIRE.x + sin(a) * 0.88, Clearing.FIRE.z + cos(a) * 0.88)
			me.yaw = a
			f.look = Vector2.ZERO
			await get_tree().create_timer(0.3).timeout
			await _look(func() -> Vector3: return _pot().global_position + Vector3(0, float(w[2]) if w.size() > 2 else 0.30, 0), 0.6)
		"own":
			var it := _one(w[1])
			for h in k.my_cook().hands:
				k.release(h)
			it.shelve(false)
			k.grab(f.hand(), it, it.easy_grip(f.hand().side, Vector3.ZERO, Vector3.BACK))
			await get_tree().create_timer(0.6).timeout
		"hold":
			f.grip = true
			await get_tree().create_timer(float(w[1])).timeout
			f.grip = false
			await get_tree().process_frame
		"stirs":
			f.grip = true
			await get_tree().create_timer(0.7).timeout
			var t := 0.0
			while t < float(w[1]):
				f.drag += Vector2.from_angle(t * 7.0) * 0.9 * get_process_delta_time()
				await get_tree().process_frame
				t += get_process_delta_time()
			f.grip = false
			await get_tree().create_timer(0.8).timeout
		"need":
			var job := " ".join(w.slice(1))
			print("%s  %s" % ["fine " if f.job == job else "WRONG", "the pointer says '%s', wanted '%s'" % [f.job, job]])
		"pot":
			var l: Liquids = k.get_node("Liquids")
			var p := _pot()
			var out := {where = p.where, turn = snappedf(rad_to_deg(p.global_rotation.y), 0.1), up = snappedf(p.global_position.y, 0.001), ml = l.brews[p.id].amount()}
			for n: String in THINGS:
				var it := _one(n)
				out[n] = {ml = l.brews[it.id].amount() if l.brews.has(it.id) else -1.0, inside = it.inside.kind if it.inside else "", held = it.holders.size()}
			var spoon := _one("ladle")
			var stick := spoon.global_basis * Vector3(0, 0, 1)
			out.ladle.lean = [snappedf(rad_to_deg(atan2(stick.x, stick.z)), 0.1), snappedf(rad_to_deg(asin(clampf(stick.y, -1, 1))), 0.1)]
			var from := spoon.global_position - p.global_position
			out.ladle.at = [snappedf(from.x, 0.001), snappedf(from.y, 0.001), snappedf(from.z, 0.001)]
			print("POT ", w[1], " ", JSON.stringify(out))
		_:
			await super._do(c)
