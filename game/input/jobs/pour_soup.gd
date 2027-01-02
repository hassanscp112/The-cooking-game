extends HandJob
## Pouring something liquid, out of a ladle, a jug, a bowl or a whole pot. Keep pressing and it runs in a calm stream until you let go; it tips
## further by itself as it gets empty. Pull down and it runs faster, push up and it runs thinner, or stops. A click is one splash.
## A whole bucket, or a bowl that goes back into the big pot, tips right over as long as you press: there nobody measures.
## It is held to the right of what you fill, so that nothing hides the stream, and it rises while it runs: the longer the fall, the better.

const CALM := 0.42               # of what can run out of it at most: so much runs while you only hold
const MORE := 0.80               # and out of a jug into something big, when you keep holding: nobody waits long for a potful of water
const SPLASH := 0.80             # seconds a click lasts
const ALL_OUT := 1.70            # and when it is food that slides out: then it is all of it. Out of something deep it takes a little longer
const LEANS := Vector2(3.4, 0.9)  # radians a second it goes over by itself: with a liquid in it, and with food that has to slide out

const SOME := 40.0                # millilitres: with less than that it is the food in it that has to come out, a fried egg in its butter

const PLENTY := ["jug", "water_jar"]

var _on: Item
var _tip := 0.0
var _asked := 0.0                 # radians you want it tipped further than that, or less
var _leaned := 0.0                   # radians it is tipped by itself
var _click := -1.0               # seconds since a click, and how long it goes on
var _lasts := SPLASH
var _shown := Vector2.ZERO        # the tip as you see it, and how fast it changes
var _t := 0.0
var _stop := -1.0                 # seconds since you let go: it comes upright over the pot before it goes away
var _aim := Vector3.INF           # into a wide trough it runs where you look, not into its middle


func title() -> String:
	return "pour"


func on_tray() -> bool:
	return true


## water onto rice: one sees when there is enough
func tells() -> String:
	var g := Grains.at(f.cook.kitchen)
	return g.tells(_on) if g and is_instance_valid(_on) and g.ml(_on) > 0.0 else ""


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or held.card.has("spout") or Hollow.of(held) == null or not f.cook.kitchen.ask("pours", held):      # a teapot has its own way, see tea_pour.gd
		return null
	var it: Item = hit.collider if hit.collider is Item else null
	var v: Item = null
	if it:
		v = it if it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or Hollow.of(v) == null or held.kind == "ladle" and v.round_part() > 0.1:      # there it stirs
		return null
	return v


func into(held: Item, v: Item, ever: bool) -> bool:
	return not held.card.has("spout") and Hollow.of(held) != null and Hollow.of(v) != null and v.is_vessel() and not v.card.has("spout") and not v.kind in ["jug", "ladle"] and not v.card.has("two") \
			and (f.cook.kitchen.ask("pours", held) if not ever else held.kind in ["ladle", "jug"]) and not v.has_meta("shut")


func click_takes() -> bool:
	return true


func help() -> Item:
	return _on if is_instance_valid(_on) and _on.holders.is_empty() else null


func begin(on: Item, at: Vector3) -> void:
	_on = on
	_asked = 0.0
	_leaned = 0.0
	_click = -1.0
	_aim = Vector3.INF
	if on.card.has("aims"):
		var off := at - on.global_position
		off.y = 0.0
		_aim = off.limit_length(on.round_part() * 0.55)
	_tip = 0.0
	_shown = Vector2.ZERO
	_t = 0.0
	_stop = -1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _on.holders and not f.met():
		_t = minf(_t, 0.1)
		drag = Vector2.ZERO
	if _stop >= 0.0:
		_stop += dt
		_tip = 0.0
		drag = Vector2.ZERO
	var it := f.hand().held
	_asked = clampf(_asked + drag.y * (4.4 if it.kind == "jug" else 2.9), -1.0, 1.95)
	if _by_itself() and _stop < 0.0 and _click < 0.0 and _t > 0.35:
		_asked += dt * 0.9
	if _click >= 0.0:
		_click += dt
		_stop = -1.0 if _click < _lasts else maxf(_stop, 0.0)
	if _stop < 0.0:
		var ml := _runny(it)
		if _t > 0.16 and (helped() or _click >= 0.0):
			_leaned = move_toward(_leaned, _steady(it, ml), dt * (LEANS.x if ml > SOME else LEANS.y if _click < 0.0 else FOOD_SLIDES))
		var most := 1.5 if it.kind == "ladle" else 1.95
		var tip := clampf(_leaned + _asked, 0.0, most) if ml > SOME else tipped(_leaned, _asked, most)
		_tip = tip if ml > SOME else move_toward(_tip, tip, dt * FOOD_SLIDES)      # however fast you pull, it slides out and doesn't fly past
		_asked = clampf(_asked, -_leaned, 1.95 - _leaned)            # what was pulled too far doesn't have to be pushed back first
	_shown = Glide.ease_to(_shown.x, _shown.y, maxf(_tip, 0.14 * smoothstep(0.1, 0.4, _t) * float(_stop < 0.0)), 0.16, dt)
	return _over(_shown.x)


## millilitres in it that run
func _runny(it: Item) -> float:
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	return l.brews[it.id].amount() if l and l.brews.has(it.id) else 0.0


## so far it has to be tipped now that it runs in a calm stream. With nothing in it that runs: right over
func _steady(it: Item, ml: float) -> float:
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	var h := Hollow.of(it)
	if l == null or h == null:
		return 0.0
	if ml <= SOME:
		return empties(it)
	var stays := ml + l._taken(it, h, ml) - float(Liquids.MOST.get(it.kind, it.card.get("most", 300.0))) * (lerpf(CALM, MORE, smoothstep(0.6, 1.5, _t)) if it.kind in PLENTY and _on.round_part() > 0.10 else CALM) / 4.2
	var a := 0.0
	var b := 1.95
	for i in 9:
		var m := (a + b) * 0.5
		if h.keeps(m, h.way(it)) > stays:
			a = m
		else:
			b = m
	return b


func _by_itself() -> bool:
	var it := f.hand().held
	return it is Bucket or it.kind != "jug" and it.kind != "ladle" and _on.card.has("hangs")


func lost() -> bool:
	return typeof(_on) == TYPE_OBJECT and not is_instance_valid(_on)


func end(moved: float, seconds: float) -> void:
	_stop = 0.0
	if moved < 0.03 and seconds < 0.22:
		_click = 0.0
		_lasts = SPLASH if _runny(f.hand().held) > SOME else ALL_OUT * _steady(f.hand().held, 0.0) / 1.5


func busy() -> bool:
	return is_instance_valid(_on) and f.hand().held != null and (_click >= 0.0 and _click < _lasts or _stop >= 0.0 and _stop < 0.30 and _shown.x > 0.25)


func forget() -> void:
	_click = -1.0


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.13 if is_instance_valid(_on) else f._spot


## a pot whose card says `bends`: there one wants to see from near where it runs
func low() -> float:
	return float(_on.card.get("bends", 0.0))


## it runs out over this place on the ground, at this height; Vector3.INF: over what it is poured into
func _over(tip: float, place := Vector3.INF) -> Transform3D:
	var it := f.hand().held
	var see := f.cook.facing()
	var h := Hollow.of(it)
	var brim := h.brim if h else Vector2(it.round_part(), it.card.solid[0].wall[-1][1] if it.card.solid[0].has("wall") else 0.12)      # a sack holds no soup
	var level: Basis
	var to: Vector3                                          # which way it runs out
	if it.kind == "ladle":                                   # rolled over its side, towards you: the stream falls in front of it
		level = Basis(Vector3.UP, f.cook.yaw + 1.25)
		to = level * Vector3.LEFT
	elif it is Bucket:                                       # it tips about its ears
		to = see * Vector3(-0.80, 0, -0.60)
		level = Basis(Vector3.UP, atan2(-to.x, -to.z))
	elif it.card.has("two"):
		level = Basis(Vector3.UP, 0.42) * f._turned(place if place != Vector3.INF else _on.global_position, true)      # no further, or your right arm has to go round it
		to = see * Vector3(-0.41, 0, -0.91)
	else:
		level = f._turned(place if place != Vector3.INF else _on.global_position, true)
		to = see * Vector3(-0.92, 0, -0.39)
		if it.card.grips[0].has("mug"):                      # its handle stays behind
			level = Basis(Vector3.UP, f.cook.yaw - 0.40)
			to = level * Vector3.LEFT
	if place != Vector3.INF and it.card.has("two"):          # onto the ground: forward and to your left, so that you see it fly and neither arm lies across the picture
		to = see * Vector3(-0.64, 0, -0.76)
		level = Basis(Vector3.UP, -0.35) * level
	to = to.normalized()
	var b := Basis(Vector3.UP.cross(to).normalized(), tip) * level
	var lip := b * (level.inverse() * to * brim.x + Vector3.UP * brim.y)
	if place != Vector3.INF:
		return Transform3D(b, place - lip)
	var there := _on.global_position + (_aim - to * 0.05 if _aim != Vector3.INF else -to * minf(0.045, _on.round_part() * 0.5))
	if _on.card.has("hangs"):                                # clear of its chain, on your side
		there += see * Vector3(0.05, 0, 0.13)
	there.y = f.cook.kitchen.rim_of(_on) + 0.055 + 0.11 * smoothstep(0.3, 1.2, tip)
	return Transform3D(b, there - lip)
