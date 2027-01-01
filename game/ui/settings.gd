class_name Settings
## What a player has set. Kept on the device, and heard by whoever asked for it as soon as it changes.
##   Settings.now.sound            read it at any time
##   Settings.put("sound", 7)      sets it, keeps it, and tells the listeners
##   Settings.hear(callable)       called with the name of what changed; once now, with ""

const USUAL := {
	sound = 8.0,                 # 0 to 10, everything
	forest = 8.0,                # 0 to 10, fire, wind and water alone
	look = 5.0,                  # 1 to 10, how fast the head turns; 5 is as it was made
	view = 60.0,                 # degrees from top to bottom
	bright = 5.0,                # 0 to 10, 5 is as it was made
	full = false,                # the whole screen (computers)
	calm = false,                # 30 pictures a second: the battery lasts longer (phones)
	buttons = 5.0,               # 1 to 10, how big the buttons on the glass are (phones)
	left = false,                # the stick on the right (phones)
	shakes = true,               # the phone trembles a little with what the hands do (phones)
	seen = "",                   # which of the little moving pictures a finger has followed already (phones), see ui/taught.gd
	names = true,                # the word under the dot: what you look at (computers)
	smell = true,                # a sign at the edge of the picture when food burns where you don't look
	works_on = false,            # the hand works on after you let go of the button, until the next click (computers)
	helps = true,                # the hands go on by themselves while you only hold the button. Off: they only do what you move
	flip = false,                # up is down
	hush = false,                # no sound while another window is in front (computers)
	guide = false,               # somebody shows you how to cook: the answer to "Do you want a tutorial?", see guide/
	learnt = "",                 # and what you have learnt so far
	name = "",                   # what friends read over your head, "": the device's own name
	thumb = 5.0,                 # 1 to 10, how fast the head turns with a controller
	rumble = true,               # a controller trembles in the hands
}
static var now := USUAL.duplicate()
static var file := "user://settings.cfg"
static var keep := true          # tests leave the player's file alone
static var _ears: Array[Callable] = []
static var _read := false


static func begin() -> void:
	if _read:
		return
	_read = true
	var f := ConfigFile.new()
	if f.load(file) != OK:
		return
	for k: String in USUAL:
		var v: Variant = f.get_value("settings", k, USUAL[k])
		if typeof(v) == typeof(USUAL[k]):
			now[k] = v


static func hear(ear: Callable) -> void:
	begin()
	_ears = _ears.filter(func(e: Callable) -> bool: return e.is_valid())
	_ears.append(ear)
	ear.call("")


static func put(what: String, value: Variant) -> void:
	if now[what] == value:
		return
	now[what] = value
	for e in _ears:
		if e.is_valid():
			e.call(what)
	if not keep:
		return
	var f := ConfigFile.new()
	for k: String in now:
		f.set_value("settings", k, now[k])
	f.save(file)


static func forget() -> void:
	_ears.clear()


# ------------------------------------------------------------ what the numbers mean

## 0..10 on the slate, to decibels: 10 is full, 0 is nothing
static func loud(v: float) -> float:
	return linear_to_db(maxf(pow(v / 8.0, 1.6), 0.0001))


## how much faster than usual the head turns
static func turn() -> float:
	return pow(2.0, (float(now.look) - 5.0) / 2.5)


## and with the stick of a controller
static func thumb() -> float:
	return pow(2.0, (float(now.thumb) - 5.0) / 3.5)


static func way() -> Vector2:
	return Vector2(1.0, -1.0 if now.flip else 1.0)


static func light() -> float:
	return pow(2.0, (float(now.bright) - 5.0) / 7.0)


static func button() -> float:
	return pow(2.0, (float(now.buttons) - 5.0) / 6.0)
