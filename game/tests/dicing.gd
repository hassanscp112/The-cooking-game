extends Node
## Rules of chopping slices smaller, without a picture: godot --headless res://tests/dicing.tscn

var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("  ok   " if yes else "  BAD  ") + what)
	if not yes:
		bad += 1


## every edge of a chip is used once in each direction
static func closed(c: Dice.Chip) -> int:
	var seen := {}
	var from := 0
	for k in c.f:
		for i in k:
			var a := c.p[from + i]
			var b := c.p[from + (i + 1) % k]
			if a != b:
				seen[[a, b]] = seen.get([a, b], 0) + 1
		from += k
	var loose := 0
	for e in seen:
		if seen.get([e[1], e[0]], 0) != seen[e]:
			loose += 1
	return loose


func _ready() -> void:
	for kind in Foods.ALL:
		var w := Foods.whole(kind)
		var along := Vector3.UP if Foods.ALL[kind].axis == 1 and kind != "mushroom" else Vector3.BACK
		var s := w.along(along)
		var at := lerpf(s.x, s.y, 0.30 if kind == "tomahawk" else 0.45)      # in its middle there is hardly more than the rim and the bone
		var a: Lump = w.cut(along, at).over
		var slice: Lump = a.cut(along, at + 0.006).under
		var t0 := Time.get_ticks_usec()
		var d := Dice.from_lump(slice, Basis(), slice.middle)
		var t_make := Time.get_ticks_usec() - t0
		ok(absf(d.volume / slice.volume - 1.0) < 0.001 and closed(d.chips[0]) == 0, "%s: a slice of %.1f cm3, %d triangles, %.2f ms" % [kind, d.volume * 1e6, d.chips[0].tri_p.size() / 3, t_make / 1000.0])
		var x := along.cross(Vector3.RIGHT)
		var y := Vector3.RIGHT
		var worst := 0
		var line := ""
		var chops := 0
		for pass_ in 5:
			var n: Vector3 = [x, y, (x + y).normalized(), (x - y * 0.6).normalized(), (x * 0.3 + y).normalized()][pass_]
			d = d.twin()
			if pass_ > 1:
				d.loosen(along, 1.2 + pass_ * 0.1, pass_)
			var time := 0
			var draw := 0
			var r := -0.045
			while r < 0.045:
				r += 0.0045
				d = d.twin()
				t0 = Time.get_ticks_usec()
				var made := d.chop(n, r)
				var t1 := Time.get_ticks_usec()
				if made:
					chops += 1
					time += t1 - t0
					worst = maxi(worst, t1 - t0)
					d.arrays()
					draw += Time.get_ticks_usec() - t1
			line += "  %d chips %.2f+%.2f ms fine %.2f |" % [d.chips.size(), time / 1000.0 / maxi(1, chops), draw / 1000.0 / maxi(1, chops), d.fine()]
			chops = 0
		var sum := 0.0
		var loose := 0
		var tris := 0
		for c in d.chips:
			sum += c.volume
			loose += closed(c)
			tris += c.tri_p.size() / 3
		print("       ", line)
		ok(absf(sum / d.volume - 1.0) < (0.05 if kind.ends_with("_tail") else 0.03),      # a tail is so thin that some of it is crumbs
			 "%s: chopped it weighs the same (%.4f), %d triangles, slowest chop %.1f ms" % [kind, sum / d.volume, tris, worst / 1000.0])
		ok(loose == 0, "%s: every chip is closed (%d loose edges)" % [kind, loose])
		ok(d.lead.size() <= Dice.ROWS and d.row.size() == d.chips.size() and d.seats.size() == d.chips.size(), "%s: %d rows" % [kind, d.lead.size()])
		t0 = Time.get_ticks_usec()
		d.loosen(along, 1.4, 3)
		ok(d.flat.high < 0.03 and d.flat.reach < (0.100 if kind.begins_with("mangar_") else 0.080 if kind.begins_with("marinated") else 0.070 if kind == "pumpkin" else 0.095 if kind.begins_with("lamb_") else 0.080 if kind.begins_with("turkey_") else 0.105 if kind.begins_with("veal_") or kind.begins_with("goat_") else 0.075 if kind.begins_with("cut_") else 0.065), "%s: loose it is %.0f mm wide and %.0f mm high, %.2f ms" % [kind, d.flat.reach * 2000.0, d.flat.high * 1000.0, (Time.get_ticks_usec() - t0) / 1000.0])
	print("BAD " + str(bad) if bad else "ALL GOOD")
	Foods.forget()
	Paint.forget()
	get_tree().quit(bad)
