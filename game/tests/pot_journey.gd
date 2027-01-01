extends "res://evening/tests/save.gd"
## The pot over the fire on a journey, hung by hands and so turned any way round:
##   godot --headless --fixed-fps 60 res://tests/pot_journey.tscn    (ONLY="_stirs _buckets": just these)
## Hassan, 2026-12-30: "i cant properly add water or take water using the buckets, even putting back the soup is messed up", "i cant mix or do anything properly"

const BUCKET := 39804
var pot: Hung


func tests() -> Array[Callable]:
	super()
	var all: Array[Callable] = [_looks, _hangs, _ladle_waits, _click_stays, _stirs, _buckets, _bowl_back, _stream, _tips, _taken_by_handle, _clean_up]
	var only := OS.get_environment("ONLY").split(" ", false)
	return all if only.is_empty() else all.filter(func(t: Callable) -> bool: return String(t.get_method()) in only or t in [all[0], all[1], all[-1]])


## a journey after an endless evening, the way one comes to it through the menu
func _looks() -> void:
	Saved.start_new(false)
	main.to_front()
	await wait(0.2)
	await start_again()
	await wait(0.5)
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	await wait(0.5)
	g.crowd.on = false
	for it in k.of("ladle"):
		check("ladle %d has its own look" % it.id, it.skin.material_override.get("shader") == preload("res://tripod/iron.gdshader"), it.skin.material_override)
	k.remove_item(5)
	k._lay_again()
	check("and one that is made again too", k.thing(5) and k.thing(5).skin.material_override.get("shader") == preload("res://tripod/iron.gdshader"))
	var j: Journey = k.get_node("Journey")
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	j.fire._hearth().start()
	var t: Travel = k.get_node("Travel")
	t.act("lay", [t.poles.id, "stand", 0.0, Vector2.INF])
	t.act("open", [1.0])
	await wait(1.0)
	pot = t.pot


func hang(turn: float) -> void:
	var t: Travel = k.get_node("Travel")
	t.act("lay", [pot.id, "chain", turn, Vector2.INF])
	await wait(1.6)


func _hangs() -> void:
	for d: float in [100.0, -35.0, 170.0, 0.0, 65.0]:
		await hang(deg_to_rad(d))
		var x := pot.global_basis.x
		check("hung at %d degrees its handle comes to lie across the view" % d, absf(x.x) > 0.99 and pot.where == "chain", x)


## the cook stands at `deg` seen from the fire, 0 is the cart's side, and looks into the pot
func side(deg: float, at := Vector3(0, 0.30, 0)) -> void:
	var a := deg_to_rad(deg)
	c.place = Vector2(Clearing.FIRE.x + sin(a) * 0.88, Clearing.FIRE.z + cos(a) * 0.88)
	c.yaw = a
	await wait(0.15)
	for i in 60:
		var to := (pot.global_position + at - c.head).normalized()
		c.yaw = atan2(-to.x, -to.z)
		c.pitch = asin(to.y)
		await get_tree().process_frame


func own(it: Item) -> void:
	for h in c.hands:
		k.release(h)
	it.shelve(false)
	k.grab(f.hand(), it, it.easy_grip(f.hand().side, Vector3.ZERO, Vector3.BACK))
	await wait(0.4)


func press(secs: float, pull := Vector2.ZERO) -> void:
	f.grip = true
	var n := maxi(3, int(secs * 60))
	for i in n:
		f.drag += pull / n
		await get_tree().process_frame
	f.grip = false
	await get_tree().process_frame


func ml(it: Item) -> float:
	return l.brews[it.id].amount()


func off(it: Item) -> float:
	return Vector2(it.global_position.x - pot.global_position.x, it.global_position.z - pot.global_position.z).length()


## it leans where the cook is, whatever side the hands brought the pot from
func _ladle_waits() -> void:
	for d: float in [100.0, 170.0, -60.0]:
		var it := k.thing(5)
		await side(0)
		await own(it)
		for n in 2:                                              # the first click may be a scoop, the next one leaves it in there
			if f.hand().held == it:
				await press(0.05)
				await wait(1.0)
		pot.hang("chain", deg_to_rad(d))
		await wait(1.6)
		var stick := it.global_basis * Vector3(0, 0, 1)
		check("turned by %d its ladle still waits on the cart's side" % d, it.inside == pot and stick.normalized().z > 0.3, [stick, it.inside])
		check("and so does the place it goes back to", (it.home.basis * Vector3(0, 0, 1)).z > 0.3 and it.home.origin.distance_to(pot.global_position) < 0.4, it.home)


func _click_stays() -> void:
	for a: float in [0.0, 30.0, -30.0]:
		for h in c.hands:
			k.release(h)
		await side(a)
		await press(0.05)
		await wait(0.8)
		check("a click into the soup leaves the pot on its hook, from %d" % a, pot.where == "chain" and f.hand().held != pot, [pot.where, f.job])


func _stirs() -> void:
	OnTable.big_soup(k)
	var it := k.thing(5)
	for a: float in [0.0, 30.0, -30.0, 130.0, -120.0]:
		await side(a)
		await own(it)
		check("a ladle over the pot stirs, from %d" % a, f.job == "stir" and f.over == pot, [f.job, f.over])
		var far := 0.0
		f.grip = true
		await wait(0.7)
		for i in 120:
			f.drag += Vector2.from_angle(i * 0.12) * 0.015
			await get_tree().process_frame
			far = maxf(far, off(it))
		check("and stays in it", far < 0.24 and f.state == FlatHands.STIR, far)
		f.grip = false
		await wait(0.6)
		check("then it is full", ml(it) > 150.0, ml(it))
		await side(a)
		far = -9.0
		var from := off(it)
		var was := ml(it) + ml(pot)
		await press(0.05)
		for i in 60:
			await get_tree().process_frame
			far = maxf(far, off(it))
		check("a click leaves it in the pot, from %d" % a, it.inside == pot and it.holders.is_empty(), [it.inside, it.holders, f.job])
		check("not round the far side of it", far < 0.62, [a, far, from])
		var stick := (it.global_basis * Vector3(0, 0, 1) * Vector3(1, 0, 1)).normalized()
		var me := Vector3(c.place.x - pot.global_position.x, 0, c.place.y - pot.global_position.z).normalized()
		check("its handle to the cook", stick.dot(me) > 0.3, stick.dot(me))
		check("and no soup beside the pot", was - ml(it) - ml(pot) < 40.0, was - ml(it) - ml(pot))


func _buckets() -> void:
	var it := k.thing(BUCKET)
	for a: float in [0.0, 30.0, -30.0]:
		l.brews[pot.id] = Brew.new({water = 14000.0}, 90.0)
		l.brews[it.id] = Brew.new()
		await side(a)
		await own(it)
		await side(a)
		check("an empty bucket dips out, from %d" % a, f.job == "dip out", f.job)
		await press(0.05)
		await wait(3.5)
		check("and is full", ml(it) > 4500.0 and ml(pot) < 9600.0, [ml(it), ml(pot)])
		var was := ml(it) + ml(pot)
		await side(a)
		check("a full one pours", f.job == "pour" and f.over == pot, f.job)
		f.grip = true
		await wait(0.4)
		await press(6.5)                                       # only held: it tips over by itself
		await wait(0.8)
		check("the water goes back into the pot, from %d" % a, ml(pot) > 12500.0, [ml(it), ml(pot)])
		check("not beside it", was - ml(it) - ml(pot) < 500.0, was - ml(it) - ml(pot))


func _bowl_back() -> void:
	l.brews[pot.id] = Brew.new({broth = 14000.0}, 90.0)
	var it: Item = k.of("bowl")[-1]                        # the one on top of its pile
	for a: float in [0.0, 30.0, -30.0]:
		l.brews[it.id] = Brew.new()
		await own(it)
		await side(a)
		await press(0.05)
		await wait(3.0)
		var had := ml(it)
		check("a bowl comes up full, from %d" % a, had > 450.0, [had, f.job])
		await side(a)
		f.grip = true
		await wait(0.4)
		await press(3.5)
		await wait(0.6)
		check("and is poured back", ml(it) < had * 0.3, [had, ml(it), f.job])


## both water places one walks to from the camp
func _stream() -> void:
	var it := k.thing(BUCKET)
	var found := 0
	for w in get_tree().get_nodes_in_group("water"):
		var dice := RandomNumberGenerator.new()              # its own: the game throws dice in between
		dice.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5
		for i in 9000:
			var p := Vector2(dice.randf_range(-22, 22), dice.randf_range(-26, 14))
			var q := p + Vector2.from_angle(dice.randf() * TAU) * 0.75
			if w.water_at(Vector3(q.x, 0, q.y)) == -INF or Clearing.room_at(p) < 0.1 or w.water_at(Vector3(p.x, 0, p.y)) > -INF:
				continue
			found += 1
			for h in c.hands:
				k.release(h)
			k.go_home(k.thing(BUCKET))
			for id: int in [BUCKET]:
				it = k.thing(id)
				if it == null:
					continue
				l.brews[it.id] = Brew.new()
				c.place = p
				await own(it)
				for n in 40:
					var to := (Vector3(q.x, w.water_at(Vector3(q.x, 0, q.y)), q.y) - c.head).normalized()
					c.yaw = atan2(-to.x, -to.z)
					c.pitch = asin(to.y)
					await get_tree().process_frame
				var job := f.job
				var saw := f._hit.duplicate()
				var wet: Variant = f.jobs.filter(func(x: HandJob) -> bool: return x.get_script().resource_path.ends_with("/fetch.gd"))[0]._meets(l, saw)
				if saw and saw.position.y > w.water_at(Vector3(q.x, 0, q.y)) + 0.25:      # something stands before it
					continue
				await press(0.05)
				await wait(2.6)
				check("bucket %d fills at %s" % [id, w.name], ml(it) > 4500.0, [job, ml(it), p, q, saw.get("collider"), saw.get("position"), wet, c.head, job_of()])
			if found % 8 == 0:
				break
	check("there is water", found > 2, found)
	for h in c.hands:
		k.release(h)


## where the bucket goes in, for the one who looks for a fault
func job_of() -> Array:
	var j: HandJob = f.jobs.filter(func(x: HandJob) -> bool: return x.get_script().resource_path.ends_with("/fetch.gd"))[0]
	return [j._seen, j._at, l.water_at(j._at), j._stand, j._side, k.room_for(c.place, j._stand, c.stride.feet)]


## hold on to its rim: it tips away from you, however it was hung up
func _tips() -> void:
	for d: float in [170.0, 0.0]:
		await hang(deg_to_rad(d))
		l.brews[pot.id] = Brew.new({water = 6000.0}, 80.0)
		await side(180.0 if d == 0.0 else 0.0, Vector3(0, 0.20, 0.27 if d != 0.0 else -0.27))
		await press(4.5)
		var to := pot.global_basis.y
		check("hung at %d: it tips away from you, and all is out" % d, ml(pot) < 60.0 and absf(pot.tip) > 1.6 and signf(to.z) == (-1.0 if d != 0.0 else 1.0), [ml(pot), pot.tip, to, f.job])
		await wait(1.5)
		check("and it hangs again", pot.tip == 0.0 and pot.where == "chain" and pot.global_basis.y.y > 0.99, [pot.tip, pot.where])


func _taken_by_handle() -> void:
	for h in c.hands:
		k.release(h)
	await side(0, Vector3(0, 0.62, 0))
	await press(0.05)
	await wait(1.0)
	check("a click at its handle leaves the pot on its chain, packing takes it off", pot.where == "chain" and f.hand().held == null and f.other().held == null, [pot.where, f.job])
	for h in c.hands:
		k.release(h)
	await hang(0.8)
