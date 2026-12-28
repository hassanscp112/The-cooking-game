extends "res://tests/moving.gd"
## The clock and what hangs on it:   godot --headless --fixed-fps 60 res://tests/day.tscn

const Bake := preload("res://tests/bake_sun.gd")
const Voices := preload("res://day/voices.gd")
var day: Day


func tests() -> Array[Callable]:
	day = k.get_node("Day")
	return [_parts, _a_whole_day, _to_morning, _a_friend, _light, _way, _picture, _lanterns, _voices, _shades]


func _parts() -> void:
	check("a new game begins on the first morning", is_equal_approx(Day.hour, Day.FIRST) and Day.number == 1 and Day.part() == "morning", [Day.hour, Day.number])
	check("the clock stands still in a test", not day.running)
	for a: Array in [[0.0, "night"], [5.4, "night"], [5.6, "morning"], [12.0, "day"], [18.7, "evening"], [23.9, "night"], [24.0, "night"]]:
		check("%.1f is %s" % a, Day.part_at(a[0]) == a[1], Day.part_at(a[0]))


func _a_whole_day() -> void:
	var heard := []
	var on := func(p: String) -> void: heard.append(p)
	var dawns := []
	var up := func(n: int) -> void: dawns.append(n)
	day.began.connect(on)
	day.dawned.connect(up)
	day.set_to(5.6, 1)
	var secs := 0.0
	while Day.number == 1 and secs < 3000.0:
		day._on(Day.pace_at(Day.hour) * 0.5)
		secs += 0.5
	check("a day lasts 20 minutes", absf(secs / 60.0 - 20.0) < 0.2, secs / 60.0)
	check("one part after the other", heard == ["day", "evening", "night", "morning"], heard)
	check("and then it is the second day", dawns == [2] and Day.number == 2, dawns)
	day.began.disconnect(on)
	day.dawned.disconnect(up)


func _to_morning() -> void:
	day.set_to(22.5, 3)
	day.running = true
	day.to_morning()
	await wait(3.0)
	check("the night flies by", Day.number == 3 and Day.hour != 22.5, Day.hour)
	await wait(3.6)
	check("and stops in the morning", Day.number == 4 and Day.hour >= 5.5 and Day.hour < 5.7, [Day.number, Day.hour])
	day.running = false


## a friend's clock against the host's word, without a second game
func _a_friend() -> void:
	day.running = true
	for a: Array in [["a little behind", 11.90, 5, 12.0, 5], ["a little ahead", 12.10, 5, 12.0, 5], ["ahead over the edge of the night", 5.51, 6, 5.45, 5], ["behind it", 5.45, 5, 5.52, 6]]:
		day.set_to(a[1], a[2])
		day._it_is(a[3], a[4], 0.0)
		var least := 9.0
		var was := Day._age(Day.hour, Day.number)
		var from := was
		for i in 60 * 12:
			await get_tree().process_frame
			var is_now := Day._age(Day.hour, Day.number)
			least = minf(least, is_now - was)
			was = is_now
		var should: float = Day._age(a[3], a[4])
		for i in 60 * 12:
			should += Day.pace_at(should + Day.PARTS.morning[0]) / 60.0
		check("a friend's clock comes right: " + a[0], absf(was - should) < 0.05, [was, should, from])
		check("and never runs backwards: " + a[0], least >= 0.0, least)
	day._it_is(20.0, 9, 0.0)
	check("one that slept is put right at once", is_equal_approx(Day.hour, 20.0) and Day.number == 9, [Day.hour, Day.number])
	day.running = false
	var w := day.pack()
	day.set_to(3.0, 1)
	day.unpack(w)
	check("who comes late gets the hour and the day", is_equal_approx(Day.hour, 20.0) and Day.number == 9 and day.running, [Day.hour, Day.number])
	day.running = false


static func _gray(v: Vector3) -> float:
	return v.dot(Vector3(0.3, 0.59, 0.11))


func _light() -> void:
	var dark := 9.0
	var bright := 0.0
	var jump := 0.0
	var where := 0.0
	var last := Hours.at(-0.02)
	for i in 1200:
		var h := i * 0.02
		var r := Hours.at(h)
		var hands: float = r.near_power * r.near.get_luminance() + r.key_power * r.key.get_luminance()
		dark = minf(dark, hands)
		bright = maxf(bright, _gray(r.up) + _gray(r.sun))
		for n: String in r:
			var d := 0.0
			if r[n] is Vector3:
				d = (r[n] - last[n]).length()
			elif r[n] is Color:
				d = Vector3(r[n].r - last[n].r, r[n].g - last[n].g, r[n].b - last[n].b).length()
			elif n in ["near_power", "key_power", "fire", "mist", "stars", "beams"]:
				d = absf(r[n] - last[n])
			if d > jump:
				jump = d
				where = h
		last = r
	check("the food is always lit", dark > 0.6, dark)
	check("no hour is glaring", bright < 3.2, bright)
	check("the light never jumps", jump < 0.12, [jump, where])


func _way() -> void:
	var low := 9.0
	for i in 480:
		var h := i * 0.05
		var r := Hours.at(h)
		if _gray(r.sun) > 0.01:
			low = minf(low, Sun.to(Hours.way(h)).y)
	check("no light from under the ground", low > 0.01, low)
	for h: float in [Hours.MOON_UP, Hours.MOON_DOWN]:
		var a := Hours.at(h - 0.01)
		var b := Hours.at(h + 0.01)
		check("sun and moon change places unseen at %.1f" % h, Hours.day(h - 0.01) != Hours.day(h + 0.01) and maxf(_gray(a.sun) + _gray(a.glow), _gray(b.sun) + _gray(b.glow)) < 0.01, [a.sun, a.glow, b.sun, b.glow])


func _picture() -> void:
	var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/place/sun.json"))
	var is_now: Dictionary = JSON.parse_string(JSON.stringify(Bake.made_of()))
	for what: String in is_now:
		var same: bool = str(was.get(what)) == str(is_now[what])
		check("the sun's pictures were taken of this " + what + " (if not: godot res://tests/bake_sun.tscn)", same, [was.get(what), is_now[what]])
	day.set_to(12.5)
	var night: Night = main.world.find_children("*", "WorldEnvironment", true, false)[0].get_parent()
	night.show_hour()
	check("under the cart's roof it is shady", night.sun_at(Vector3(0, 1.0, 0)) < 0.5, night.sun_at(Vector3(0, 1.0, 0)))
	var open := 0
	for i in 400:
		open += int(night.sun_at(Vector3(-8.0 + (i % 20) * 0.8, 0.1, 1.5 + (i / 20) * 0.5)) > 0.5)
	check("sun and shade on the ground", open > 40 and open < 340, open)        # the camp side is clear now


func _lanterns() -> void:
	for i in 2:
		check("lantern %d burns at night and not by day" % i, Night.lamp(i, 0.0) == 1.0 and Night.lamp(i, 21.0) == 1.0 and Night.lamp(i, 5.0) == 1.0 and Night.lamp(i, 9.0) == 0.0 and Night.lamp(i, 17.0) == 0.0)


func _voices() -> void:
	check("birds by day, crickets by night", Voices.birds(6.0) > 0.8 and Voices.birds(0.0) == 0.0 and Voices.crickets(0.0) == 1.0 and Voices.crickets(12.0) == 0.0, [Voices.birds(6.0), Voices.birds(0.0), Voices.crickets(0.0), Voices.crickets(12.0)])
	check("the owl only at night", Voices.calls("owl", 23.0) and Voices.calls("owl", 1.0) and not Voices.calls("owl", 12.0))
	for what: String in Voices.CALLS.keys() + ["birds", "crickets"]:
		check("there is a recording: " + what, not Sfx._kept.get(what, []).is_empty())


func _shades() -> void:
	await wait(0.1)
	var horses: int = k.get_node("Stable").shades().size()
	check("the cook throws a shade", Night.people.size() == 1 + horses and absf(Night.people[0].w - 1.74) < 0.1, Night.people)
	var g: Guests = k.get_node("Guests")
	g.call_one()
	await wait(1.0)
	check("and a traveler too", Night.people.size() >= 2 + horses and Night.people[1].w > 1.0 and Night.people[1].w < 2.4, Night.people)
	g.tidy()
