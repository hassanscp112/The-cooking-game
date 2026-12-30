extends "res://tests/hands_sheet.gd"
## Do your own arms stand in the way of what you want to see? Holds this and that, in one hand and in both, looks all over the counter and the tables,
## holds it out there and puts it down, and measures in every third frame how much of the picture each arm covers.
##   godot --headless --fixed-fps 60 res://tests/in_view.tscn -- check                     the usual loads, and food over a bread that lies this way and that: about a minute
##   godot --headless --fixed-fps 60 res://tests/in_view.tscn -- check all                 every load everywhere, 20 minutes
##   godot --headless --fixed-fps 60 res://tests/in_view.tscn -- check "piece+sumac_bowl" glass+     only these: right hand + left hand
##   godot res://tests/in_view.tscn -- OUT_DIR ...                                         also a picture of the worst moment of each place
##   ... check roam "piece+sumac_bowl"                                                     looks about at random for 160 seconds and says when an elbow stood over the hand
## The game ends with the number of faults. `trace` says more, `@counter_left` looks only there, `bread` only over the bread

const LOADS := ["piece+", "piece+sumac_bowl", "glass+", "glass+bowl", "+glass", "ladle+", "ladle+bowl", "knife+", "knife+piece", "quri+glass", "jug+glass", "carrot+", "carrot+carrot",
	"salt_cellar+", "sumac_bowl+piece", "tasting_spoon+bowl", "bowl+", "skewer+", "flatbread+sumac_bowl", "pan_turner+plate"]
const USUAL := ["piece+sumac_bowl", "glass+bowl", "carrot+", "ladle+"]
const SPOTS := ["counter_left", "counter_right", "fire_side", "end_right"]     # and there it looks to four sides instead of nine
const LIMIT := 0.17              # of the picture, for one arm. The sleeve of a hand held out in front of you covers about a tenth
const MOST := 0.27               # that much is fine when the hand itself is near your eyes: a ladle held up high

const ACROSS := 32
const DOWN := 18

var _only := []                  # places
var _far := [0.40, 0.62, 0.86]   # looks so far out
var _aside := [-0.45, 0.0, 0.45] # and so far to the side
var _when := []                  # roam: whole pictures at these seconds


## how far the elbow stands above the wrist in the picture, seen from the eye: 1 is 45 degrees
static func above(h: Hand) -> float:
	var eye := h.cook.camera.global_transform.affine_inverse()
	var arm := bones(h)
	var w := eye * arm[0]
	var e := eye * arm[1]
	return e.y / maxf(0.05, -e.z) - w.y / maxf(0.05, -w.z) if e.z < 0.0 else -1.0


## how much of the picture this arm covers, from the wrist to the shoulder
static func covers(h: Hand) -> float:
	var arm := bones(h)
	var thick: Array = h.sleeve
	var cam := h.cook.camera
	var eye := cam.global_transform.affine_inverse()
	var p := [eye * arm[0], eye * arm[1], eye * arm[2]]
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	var n := 0
	var box := Rect2i(0, 0, ACROSS, DOWN)                       # only where it can be
	if p.all(func(q: Vector3) -> bool: return q.z < -0.12):
		var on := p.map(func(q: Vector3) -> Rect2:
			var r := 0.066 / maxf(0.02, -q.z - 0.05)
			return Rect2(q.x / -q.z - r, -q.y / -q.z - r, r * 2.0, r * 2.0))
		var all: Rect2 = on[0].merge(on[1]).merge(on[2])
		var half := Vector2(t * 16.0 / 9.0, t)
		var a := (all.position + half) / half * 0.5 * Vector2(ACROSS, DOWN)
		var b := (all.end + half) / half * 0.5 * Vector2(ACROSS, DOWN)
		box = box.intersection(Rect2i(Vector2i(a.floor()), Vector2i(b.ceil()) - Vector2i(a.floor())))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var ray := Vector3(((x + 0.5) / ACROSS * 2.0 - 1.0) * t * 16.0 / 9.0, (1.0 - (y + 0.5) / DOWN * 2.0) * t, -1.0) * 2.0
			for i in 2:
				var q := Geometry3D.get_closest_points_between_segments(ray * 0.04, ray, p[i], p[i + 1])
				if q[0].distance_to(q[1]) < lerpf(thick[i], thick[i + 1], q[1].distance_to(p[i]) / maxf(0.01, p[i].distance_to(p[i + 1]))):
					n += 1
					break
	return n / float(ACROSS * DOWN)


## wrist, elbow, and where the sleeve ends, in the world
static func bones(h: Hand) -> Array[Vector3]:
	var e := h._sk.global_transform * h._sk.get_bone_global_pose(h._elbow)
	return [h.shown * Hand.WRIST, e.origin, e * Vector3(0, 0, Hand.UPPER)]


func _ready() -> void:
	process_priority = 100
	var a := Array(OS.get_cmdline_user_args())
	out = a.pop_front()
	check = out == "check"
	trace = "trace" in a
	a.erase("trace")
	if not check:
		DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.start()
	await get_tree().create_timer(1.0).timeout
	for t: Item in (main.kitchen.get_node("Gather") as Gather).trugs().duplicate():      # a click beside the pantry would hang one on the left arm, and that hand waits elsewhere then
		main.kitchen.vanish(t)
	for w: String in a.duplicate():
		if w.begins_with("@"):
			_only.append(w.substr(1))
			a.erase(w)
		elif w.begins_with("="):
			_when.append(w.substr(1).to_float())
			a.erase(w)
	if "roam" in a:
		a.erase("roam")
		var bread := main.kitchen.make("flatbread", main.kitchen.new_id(), Transform3D(Basis(), Vector3(-0.05, 1.05, -0.55)))
		for load: String in a:
			for dice in 4:
				await _roam(load, dice, 40.0)
		get_tree().quit()
		return
	if a.is_empty() and _only.is_empty():
		_only = SPOTS
		_far = [0.40, 0.86]
		_aside = [-0.45, 0.45]
	for load: String in LOADS if "all" in a else a if a else USUAL:
		if load not in ["bread", "idle"]:
			await _load(load)
	if a.is_empty() or "all" in a or "bread" in a:
		await _over_bread()
	if a.is_empty() or "all" in a or "idle" in a:
		await _idle_hands()
	print("ARMS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))


## An idle hand is seen down to its palm, or not at all: fingertips alone at the lower edge look like something lost there
func _idle_hands() -> void:
	var c := main.kitchen.my_cook()
	for at: Array in [[Vector2(-0.05, _behind), PI], [Vector2(0.2, -_behind), 0.0], [Vector2(1.2, 7.0), 0.4], [Places.stand("end_left"), PI / 2]]:
		var bad := ""
		await _stand(at[0], at[1], -0.2)
		for i in 26:
			c.pitch = -0.2 - i * 0.05
			for n in 45:
				await get_tree().process_frame
			for h in c.hands:
				var eye := c.camera.global_transform.affine_inverse()
				var low := tan(deg_to_rad(c.camera.fov) * 0.5)
				var tip := eye * (h.shown * Vector3(0, 0, -0.10))
				var palm := eye * (h.shown * Vector3(0, 0, 0.0))
				if h.held == null and h.mood == "rest" and tip.z < -0.05 and tip.y / -tip.z > -low + 0.02 and (palm.z > -0.05 or palm.y / -palm.z < -low):
					bad += " %s %.2f" % [h.name, c.pitch]
		_faults += int(bad != "")
		if bad or trace:
			print("%s fingertips alone at %.1v, hand and pitch:%s" % ["FAULT" if bad else "HANDS", at[0], bad])


## Food is turned as it shall lie on the bread, whichever way that lies. The hand that holds it must not be turned round with it
func _over_bread() -> void:
	var k := main.kitchen
	var c := k.my_cook()
	await _stand(Vector2(-0.05, _behind), PI, -0.9)
	for turn in 8:
		var bread := k.make("flatbread", k.new_id(), Transform3D(Basis(Vector3.UP, turn * TAU / 8.0), Vector3(-0.05, 1.05, -0.55)))
		for i in 30:
			await get_tree().process_frame
		for load: String in ["piece+sumac_bowl", "+piece", "carrot+"]:
			var kinds := load.split("+")
			for n in 2:
				await _give(n, kinds[n])
			var most := [0.0, 0.0]
			var over := [0.0, 0.0]
			for i in 75:
				k.flat.look_to(bread.global_position + Vector3(0.03, 0.02, 0.02))
				await get_tree().process_frame
				for n in 2:
					if i > 45 and c.hands[n].held:
						most[n] = maxf(most[n], covers(c.hands[n]))
						over[n] = maxf(over[n], above(c.hands[n]))
			if not check:
				await _whole("bread%d_%s.png" % [turn * 45, load])
			for n in 2:
				var bad: bool = most[n] > LIMIT or over[n] > 0.15 and most[n] > 0.09
				_faults += int(bad)
				if bad or trace and c.hands[n].held:
					print("%s %s over a bread turned %d (%s), %s arm covers %.0f %%, elbow %.2f over the wrist" % ["FAULT" if bad else "ARM", load, turn * 45, k.flat.job, c.hands[n].name, most[n] * 100.0, over[n]])
			_empty()
			await get_tree().process_frame
		k.vanish(bread)
		await get_tree().process_frame


func _empty() -> void:
	for h in main.kitchen.my_cook().hands:
		var it := h.held
		main.kitchen.release(h)
		if it and is_instance_valid(it) and it.holders.is_empty():
			main.kitchen.vanish(it)


## looks about at random with these things, over an open bread and a full counter, and clicks now and then
func _roam(load: String, dice: int, secs: float) -> void:
	var k := main.kitchen
	var c := k.my_cook()
	var f := k.flat
	seed(dice)
	var kinds := load.split("+")
	var most := [0.0, 0.0]
	var t := 0.0
	var say := 0
	while t < secs:
		if randf() < 0.12:
			var x := randf_range(-1.2, 1.2)
			c.place = Vector2(x, _behind)
			c.yaw = PI
		for n in 2:
			await _give(n, kinds[n])
		var p := Vector3(c.place.x + randf_range(-0.6, 0.6), k.top_at(c.place), randf_range(-0.72, 0.1))
		var click := randf() < 0.35
		var long := randi_range(8, 45)
		for i in long:
			if i < 14:
				f.look_to(p)
			if click and i == 16:
				f.grip = true
			if i == 22:
				f.grip = false
			await get_tree().process_frame
			t += get_process_delta_time()
			for w: float in _when:
				if t >= w and t - get_process_delta_time() < w:
					await _whole("%s_%d_%.1f.png" % [load, dice, w])
			if i % 3:
				continue
			for n in 2:
				var h := c.hands[n]
				var up := above(h)
				var s := covers(h) if up > 0.15 else 0.0
				if s > 0.10:
					most[n] = maxf(most[n], s)
					say += 1
					if s > LIMIT or trace:
						print("OVER %d %.1f s %s %s %s with %s: %.0f %% above %.2f go %.2v z %.2v pitch %.2f wrist %.2v" % [dice, t, h.name, FlatHands.WORDS[f.state], f.job, h.held.kind if h.held else "-", s * 100.0, up, h._go, c.facing().inverse() * h.shown.basis.z, c.pitch, c.facing().inverse() * (bones(h)[0] - c.head)])
		f.grip = false
	print("ROAMED %s %d: worst %.0f %% %.0f %%, %d bad moments" % [load, dice, most[0] * 100.0, most[1] * 100.0, say])
	_empty()
	await get_tree().process_frame


## the whole picture, as you see it
func _whole(file: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	main.get_viewport().get_texture().get_image().save_png(out.path_join(file))


func _make(kind: String) -> Item:
	var k := main.kitchen
	var at := Transform3D(Basis(), Vector3(0, 1.6, -3.9))
	if kind != "piece":
		return k.make(kind, k.new_id(), at)
	var it: Food = k.make("onion", k.new_id(), at)                 # a cube of an onion, as it lies on the bread
	for n: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for i in 2:
			var r := it.lump.along(n)
			if r.y - r.x > 0.030:
				var o: Food = k.get_node("Cuts")._split(it, n, r.x + 0.022, k.new_id(), true, 1)
				if o:
					k.vanish(o if o.volume() > it.volume() else it)
					it = it if is_instance_valid(it) and not it.is_queued_for_deletion() else o
	return it


## into this hand, as if it had been taken from a table in front of you
func _give(n: int, kind: String) -> void:
	var c := main.kitchen.my_cook()
	var h := c.hands[n]
	if kind == "" or h.held:
		return
	var it := _make(kind)
	it.global_transform = c.global_frame() * Transform3D(Basis(), Vector3(h.side * 0.2, -0.45, -0.5))
	it.reset_physics_interpolation()
	await get_tree().process_frame
	main.kitchen.grab(h, it, it.easy_grip(h.side, Vector3(0, 0.04, 0), it.global_basis.inverse() * main.kitchen.flat._arm(it.global_position, h.side)))
	await get_tree().process_frame


func _load(load: String) -> void:
	var k := main.kitchen
	var c := k.my_cook()
	var places := {counter_right = [Vector2(-0.95, _behind), PI], counter_middle = [Vector2(0.0, _behind), PI], counter_left = [Vector2(0.95, _behind), PI], fire_side = [Vector2(0.2, -_behind), 0.0]}
	for t: Table in k.tables:
		if t.spot in ["end_left", "end_right", "back_left", "back_right"]:
			var to := (t.at - Places.stand(t.spot)).normalized()
			places[t.spot] = [Places.stand(t.spot) - to * 0.05, atan2(-to.x, -to.y)]
	var kinds := load.split("+")
	for place: String in places:
		if _only and place not in _only:
			continue
		var at: Vector2 = places[place][0]
		var yaw: float = places[place][1]
		await _stand(at, yaw, -0.7)
		var see := Basis(Vector3.UP, yaw)
		var most := [0.0, 0.0]
		var how := ["", ""]
		var over := [0, 0]                                         # how many looks in a row the elbow stood before your eyes
		var longest := [0, 0]
		for far: float in _far:
			for side: float in _aside:
				for n in 2:
					await _give(n, kinds[n])
				var p := Vector3(at.x, 0, at.y) + see * Vector3(side, 0, -far)
				p.y = k.top_at(Vector2(p.x, p.z)) if k.table_gap(Vector2(p.x, p.z)) < 0.1 else 0.9
				var f := k.flat
				f.look_to(p)
				for i in 54:
					if i == 27:                                             # hold it out there, and let go
						f.grip = true
					if i == 48:
						f.grip = false
					await get_tree().process_frame
					if i % 3 or i < 12:
						continue
					for n in 2:
						var h := c.hands[n]
						var s := covers(h)
						over[n] = over[n] + 1 if s > 0.10 and above(h) > 0.15 else 0
						longest[n] = maxi(longest[n], over[n])
						if trace and _only:
							var g := (c.facing() * h._go).normalized()
							print("  %s %.2f %.2f f%02d %s %s %s: %.0f %% above %.2f go %.2v z %.2v least %.2f mine %.2f" % [h.name, side, far, i, FlatHands.WORDS[f.state], f.job, h.held.kind if h.held else "-", s * 100, above(h), h._go, c.facing().inverse() * h.shown.basis.z, Array(h._cost).min(), h._price(bones(h)[0], g, c.shoulder(h.side), g, k.table_at(Vector2(h.shown.origin.x, h.shown.origin.z)))])
						if s > most[n]:
							most[n] = s
							var e: Vector3 = c.gaze().inverse() * (bones(h)[1] - c.head)
							var w: Vector3 = c.gaze().inverse() * (bones(h)[0] - c.head)
							how[n] = "looking %.2f %.2f, %s %s, frame %d, elbow %.2v wrist %.2v holds %s" % [side, far, FlatHands.WORDS[f.state], f.job, i, e, w, h.held.kind if h.held else "-"]
							if s > LIMIT and not check:
								await HandShots.take(main, out.path_join("%s_%s_%d.png" % [load, place, n]), ["eyes", "left", "right"], n)
				if f.state in [FlatHands.WORK, FlatHands.POUR, FlatHands.STIR]:
					for i in 20:
						await get_tree().process_frame
		for n in 2:
			var bad: bool = most[n] > MOST or longest[n] > 3
			_faults += int(bad)
			if bad or trace:
				print("%s %s at %s, %s arm covers %.0f %%, elbow over the hand for %.2f s: %s" % ["FAULT" if bad else "ARM", load, place, c.hands[n].name, most[n] * 100.0, longest[n] * 0.05, how[n]])
		_empty()
		await get_tree().process_frame
