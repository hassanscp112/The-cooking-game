extends Node
## Rules of cutting, without a picture: godot --headless res://tests/cutting.tscn
## Many more cuts, each food in rows of 60 of its own (some faults show once in 100 000 cuts):  ... tests/cutting.tscn -- all 1 14   or   -- dill,pepper 1 40

var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("  ok   " if yes else "  BAD  ") + what)
	if not yes:
		bad += 1


## every edge of a closed skin is used once in each direction
static func closed(l: Lump) -> int:
	var seen := {}
	for i in range(0, l.t.size(), 3):
		for k in 3:
			var a := l.p[l.t[i + k]]
			var b := l.p[l.t[i + (k + 1) % 3]]
			if a != b:
				seen[[a, b]] = seen.get([a, b], 0) + 1
	var loose := 0
	for e in seen:
		if seen.get([e[1], e[0]], 0) != seen[e]:
			loose += 1
	return loose


## one row of random cuts: the first one that loses weight or leaves an edge open, in words
func row(kind: String, w: Lump, number: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 1000 + kind.hash() % 997
	var heap: Array[Lump] = [w]
	for k in 60:
		var l: Lump = heap[rng.randi() % heap.size()]
		if l.volume < 1e-6:
			continue
		var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if k % 3 == 0:
			dir = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][rng.randi() % 3]
		var s := l.along(dir)
		var c := l.cut(dir, lerpf(s.x, s.y, rng.randf_range(0.2, 0.8)))
		if c.is_empty():
			continue
		made += 1
		var off := absf(c.over.volume + c.under.volume - l.volume) / l.volume
		var loose := closed(c.over) + closed(c.under)
		if off > 0.003 or loose > 0:
			return "row %d cut %d: %.2f cm3, weight off by %.4f, %d loose edges, outlines %s" % [number, k, l.volume * 1e6, off, loose, c.loops.map(func(r: PackedVector3Array) -> int: return r.size())]
		heap.erase(l)
		heap.append(c.over)
		heap.append(c.under)
	return ""


var made := 0


func _rows(a: PackedStringArray) -> void:
	for kind: String in Foods.ALL.keys() if a[0] == "all" else Array(a[0].split(",")):
		var w := Foods.whole(kind)
		var wrong: Array[String] = []
		for number in range(int(a[1]), int(a[2]) + 1):
			var said := row(kind, w, number)
			if said:
				wrong.append(said)
		ok(wrong.is_empty(), "%s %s" % [kind, "\n        ".join(wrong)])
	print("%d cuts, " % made, "BAD " + str(bad) if bad else "ALL GOOD")
	Foods.forget()
	Paint.forget()
	get_tree().quit(bad)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() == 3:
		_rows(a)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for kind in Foods.ALL:
		var w := Foods.whole(kind)
		ok(closed(w) == 0 and w.volume > 1e-5, "%s is closed, %.0f cm3, %d triangles" % [kind, w.volume * 1e6, w.t.size() / 3])
		var heap: Array[Lump] = [w]
		var time := 0
		var worst := 0.0
		var loose := 0
		for k in 60:
			var l: Lump = heap[rng.randi() % heap.size()]
			if l.volume < 1e-6:
				continue
			var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			if k % 3 == 0:
				dir = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][rng.randi() % 3]
			var s := l.along(dir)
			var at := Time.get_ticks_usec()
			var c := l.cut(dir, lerpf(s.x, s.y, rng.randf_range(0.2, 0.8)))
			time += Time.get_ticks_usec() - at
			if c.is_empty() and Foods.ALL[kind].get("hollow", false):      # the blade went through the room in it
				continue
			if c.is_empty():
				ok(false, "%s cut %d gave nothing" % [kind, k])
				continue
			worst = maxf(worst, absf(c.over.volume + c.under.volume - l.volume) / l.volume)
			loose += closed(c.over) + closed(c.under)
			heap.erase(l)
			heap.append(c.over)
			heap.append(c.under)
		var sum := 0.0
		var tris := 0
		for l in heap:
			sum += l.volume
			tris += l.t.size() / 3
		ok(absf(sum / w.volume - 1.0) < 0.004 and worst < 0.01, "%s in %d pieces weighs the same (%.4f, worst single cut %.4f), %d triangles, %.2f ms a cut" % [kind, heap.size(), sum / w.volume, worst, tris, time / 60000.0])
		ok(loose == 0, "%s: every piece is closed (%d loose edges)" % [kind, loose])
	print("BAD " + str(bad) if bad else "ALL GOOD")
	Foods.forget()
	Paint.forget()
	get_tree().quit(bad)
