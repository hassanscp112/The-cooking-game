extends "res://guide/tests/lessons.gd"
## Somebody who has never cooked has a phone in their hands, and does nothing but tap what the arrow of the guide points at (and cut, up and down, once the
## knife is over something). Is that enough for a first soup, from an empty pot to somebody who eats it?
##   PHONE=1 godot --headless --fixed-fps 60 res://tests/first_soup_fingers.tscn        TELL=1 says every tap

const TAPS := 12                 # so often one taps for the same thing before one gives up

var _tells := OS.has_environment("TELL")


func _early() -> void:
	super()
	get_window().size = Vector2i(1600, 720)
	Phone.is_one = true


func tests() -> Array[Callable]:
	super()
	return [_a_soup]


func tap(p: Vector2, secs := 0.08) -> void:
	_finger(0, p, 1)
	await wait(secs)
	_finger(0, p, -1)
	await wait(0.05)


func _arrives(most := 9.0) -> void:
	var t := 0.0
	while t < most and (main.touch.errand.on or main.touch._press > 0 or main.touch._tap_t >= 0.0 or main.touch._goes or f.state not in [FlatHands.FREE, FlatHands.CARRY]):
		await get_tree().process_frame
		t += 1.0 / 60
	await wait(0.3)


## swipes until it is in the picture, away from the edges and the buttons
func _looks(p: Vector3) -> void:
	for i in 9:
		var s := _on_glass(p)
		var behind := c.camera.is_position_behind(p)
		if not behind and Rect2(420, 120, 760, 400).has_point(s):
			return
		var off := s - Vector2(800, 330) if not behind else Vector2(700, 0)
		var by := (off * 0.62).limit_length(330.0)
		var from := Vector2(1060, 330) - by * 0.5
		_finger(1, from, 1)
		await _drag(1, from, from + by, 0.3)
		_finger(1, from + by, -1)
		await wait(0.25)


func _target() -> Vector3:
	var of: Variant = guide.sheet.get("of")
	if is_instance_valid(of):
		var it: Item = of
		if it.holders:
			return Vector3.INF
		return Vector3(it.global_position.x, k.rim_of(it) - 0.02, it.global_position.z) if it.is_vessel() else it.global_transform * it.shapes_middle()
	return guide.sheet.get("at", Vector3.INF)


func _held() -> String:
	var t := ""
	for h in [f.hand(), f.other()]:
		t += (h.held.kind + ("+%d" % h.held.cargo.size() if h.held.cargo else "") + (" %d ml" % l.brews[h.held.id].amount() if l.brews.has(h.held.id) else "") if h.held else "-") + " "
	return t


func _a_soup() -> void:
	await anew()
	main.hud.touch = true
	main.hud.cooking(true)
	g.coming = true
	var was := ""
	var taps := 0
	var came := false
	var all := 0
	var way: Array[String] = []
	var t0 := Engine.get_process_frames()
	while (Engine.get_process_frames() - t0) / 60.0 < 240.0:
		var key := says()
		if key == "":
			await wait(0.3)
			if guide.can_cook():
				break
			continue
		if key != was:
			way.append("%s %d s" % [key, (Engine.get_process_frames() - t0) / 60.0])
			was = key
			taps = 0
		if key == "soft":                                        # nobody waits minutes for it here
			simmered(guide.pot_now())
			await wait(0.6)
			continue
		if key == "wait" and not came:
			came = true
			l.brews[guide.pot_now().id].heat = 97.0
			come("wanderer", {say = "Something hot.", want = {heat = Worth.WARM}})
		var p := _target()
		if p == Vector3.INF:
			await wait(0.5)
			continue
		taps += 1
		all += 1
		if taps > TAPS:
			break
		if key in ["away", "full"]:                                        # the arrow stands over the small button
			check("with something in the hand the button for it is there", main.hud.can_put_away())
			await tap(main.hud.away_at())
			await _arrives()
			continue
		await _looks(p)
		p = _target()
		if p == Vector3.INF:
			continue
		var of: Variant = guide.sheet.get("of")
		if key == "cut" and f.hand().held and f.hand().held.kind == "knife":
			var at := _on_glass(p)
			_finger(0, at, 1)
			await wait(0.4)
			var now := at
			for i in 12:
				for y: float in [60.0, -55.0]:
					await _drag(0, now, at + Vector2(0, y), 0.17)
					now = at + Vector2(0, y)
			_finger(0, now, -1)
			await wait(0.8)
		else:
			var strews: bool = key.begins_with("salt") and f.hand().held and f.hand().held.kind == "salt_cellar" and of is Item and of.is_vessel()
			await tap(_on_glass(p), 2.5 if strews else 0.08)         # the one thing for which a finger stays: a pinch for every tap would be many
			await _arrives()
			if key == "serve" and f.hand().held == null:             # the bowl stands beside the note: now one looks at them and waits
				await wait(8.0)
		if _tells:
			print("   %-9s tap %d on %s: holds %s %s, stands %s, pot %s" % [key, taps, of.kind if is_instance_valid(of) else "a place", _held(), f.job, c.place.snappedf(0.1), _in_the_pot()])
	print("   the way: ", way, ", ", all, " taps")
	check("with taps alone somebody cooks their first soup, and it is eaten", guide.can_cook(), [was, taps, guide.sheet, _held(), _in_the_pot()])


func _in_the_pot() -> String:
	var pot := guide.pot_now()
	return "%d ml, %d pieces" % [(l.brews[pot.id] as Brew).amount(), l.bits.of_things(pot.id).size()]
