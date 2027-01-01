class_name Lessons
## The first time on glass: three little moving pictures without words, one after the other. Look around, take something, walk. Each of them goes on until
## a finger has done it once, and never comes again (Settings.seen). They wait until no finger is on the glass. hud.gd draws them.

const ALL := ["look", "tap", "walk"]
const REST := 0.9                # seconds without a finger
const LOOKS := 0.45              # radians looked around: understood
const WALKS := 0.6               # seconds walked with the stick

var what := ""
var at := Vector2.INF            # where the finger taps in the picture, for "tap"
var _rest := 0.0
var _looked := 0.0
var _walked := 0.0
var _thing: Variant              # what it taps on: may be gone


static func seen(w: String) -> bool:
	return w in Settings.now.seen.split(",")


static func done(w: String) -> void:
	if not seen(w):
		Settings.put("seen", (Settings.now.seen + "," + w).trim_prefix(","))


func looked(by: float) -> void:
	_looked += by
	if _looked > LOOKS:
		done("look")


func walked(dt: float) -> void:
	_walked += dt
	if _walked > WALKS:
		done("walk")


func frame(dt: float, idle: bool, flat: FlatHands, view: PixelView) -> void:
	_rest = _rest + dt if idle else 0.0
	what = ""
	if _rest < REST:
		return
	for w: String in ALL:
		if not seen(w) and (w != "tap" or _target(flat, view)):
			what = w
			return


## something small lies there, well in the picture and in reach
func _target(flat: FlatHands, view: PixelView) -> bool:
	if flat.hand().held:
		return false
	if not is_instance_valid(_thing) or _place(_thing, flat, view) == Vector2.INF:
		_thing = null
		var best := INF
		for it in flat.cook.kitchen.items:
			if not (it is Food or it.kind == "knife") or it.holders:
				continue
			var p := _place(it, flat, view)
			if p != Vector2.INF and p.distance_to(view.size * 0.5) < best:
				best = p.distance_to(view.size * 0.5)
				_thing = it
	at = _place(_thing, flat, view) if _thing else Vector2.INF
	return at != Vector2.INF


func _place(it: Item, flat: FlatHands, view: PixelView) -> Vector2:
	var c := flat.cook.camera
	if it.holders or c.is_position_behind(it.global_position) or c.global_position.distance_to(it.global_position) > 1.8:
		return Vector2.INF
	var p := c.unproject_position(it.global_position) * view.size / Vector2(view.view.size)
	return p if Rect2(view.size * Vector2(0.16, 0.16), view.size * Vector2(0.66, 0.60)).has_point(p) else Vector2.INF
