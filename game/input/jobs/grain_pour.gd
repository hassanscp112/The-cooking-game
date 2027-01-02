extends "res://input/jobs/pour_soup.gd"
## Pouring what is loose: out of a scoop, a bowl, the sack itself, also a pot with rice and water in it. The same motion as with soup:
## keep pressing and it tips further and further, pull down and it goes faster, push up and it comes back. A short click tips it all by itself.

const ALONE := 0.95              # seconds the click's pour takes
const ASKEW := 0.50              # radians what two hands hold is turned to the left, over the edge between them. Any more, and the left elbow has to go over to the right
const MOST := 2.4                # and at most, when there is a lot in it
const STREAM := 420.0            # millilitres a second out of a bowl
const LONGEST := 4.0

var _g: Grains
var _own := -1.0
var _waits := 0.0
var _rests := 0.0
var _runs := false
var _full := 0.0                 # so much was in it at the start
var _had := 0.0                  # and a moment ago
var _flow := 0.0                 # millilitres a second that run out now


func fits(held: Item, hit: Dictionary) -> Item:
	_g = Grains.at(f.cook.kitchen)
	if _g == null or held == null or hit.is_empty() or not _g.pours(held) or held.kind == "ladle":
		return null
	var v: Item = null
	if hit.collider is Item:
		v = hit.collider if hit.collider.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null or v == held or Grains.inside(v).is_empty():
		return null
	return v


## cooked food on its way to somebody's plate
func says() -> String:
	var l := _g.lot(f.hand().held) if _g and f.hand().held else null
	var v: Variant = f.over
	return "Serve on %s" % Names.of(v).to_lower() if l and l.done > 0.5 and is_instance_valid(v) and v is Item and not v.card.get("packs", false) and v.round_part() < 0.16 else ""


## a scoop over the bowl in your other hand
func into(held: Item, v: Item, ever: bool) -> bool:
	_g = Grains.at(f.cook.kitchen)
	return _g != null and held.card.has("scoops") and v.is_vessel() and not v.card.has("scoops") and not v.card.has("two") and v.kind != "ladle" and not Grains.inside(v).is_empty() \
			and (ever or _g.pours(held)) and not _g.shut(v)


## out of the scoop a click tips it all; anything else in your hand, and the other hand takes that bowl, as everywhere
func click_takes() -> bool:
	return not f.hand().held or not f.hand().held.card.has("scoops")


func begin(on: Item, at: Vector3) -> void:
	super.begin(on, at)
	_own = -1.0
	_rests = 0.0
	_runs = false
	_full = _g.ml(f.hand().held)
	_had = _full
	_flow = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _on.holders and not f.met():
		_t = minf(_t, 0.1)
		drag = Vector2.ZERO
	var it := f.hand().held
	var most := 2.35 if it.card.has("scoops") else 1.80
	var ml := _g.ml(it)
	_flow = lerpf(_flow, maxf(0.0, _had - ml) / maxf(dt, 0.001), 1.0 - exp(-dt * 12.0))
	_had = ml
	if _own >= 0.0 and it.card.has("two"):                     # a whole bowl: tipped as far as it takes for a good stream, and further the less there is in it
		_waits += dt
		if ml < 4.0 or _waits > LONGEST:
			_tip = move_toward(_tip, 0.0, dt * 6.0)
			_own = ALONE if _tip < 0.3 else 0.0
		else:
			_tip = minf(_tip + _more(dt), most)
	elif _own >= 0.0:
		_waits += dt
		if _own < ALONE - 0.23 or _g.ml(it) < 4.0 or _waits > MOST:      # it stays tipped until all is out
			_own += dt * (0.55 if _own < 0.30 else 1.0)      # it comes out one after the other, not all at once
		_tip = most * smoothstep(0.0, 0.30, _own) * (1.0 - smoothstep(ALONE - 0.22, ALONE, _own))
	else:
		if drag.y < -0.0005:                                     # pushed up: then it waits there
			_rests = 0.8
		_rests -= dt
		_runs = _runs or ml < _full - 3.0                         # quickly to where it begins to run, and calmly from there
		var goes := _more(dt) if it.card.has("two") else dt * (0.75 if _runs else 1.9)
		_tip = clampf(_tip + drag.y * (4.4 if it.card.has("scoops") else 3.1) + (goes if _t > (0.35 if _runs else 0.18) and _rests <= 0.0 and helped() else 0.0), 0.0, most)
	_g.aim(it, _on)
	_shown = Glide.ease_to(_shown.x, _shown.y, maxf(_tip, 0.14 * smoothstep(0.1, 0.4, _t)), 0.14, dt)
	return _over(_shown.x)


## so much further in this moment, for a good stream: none while it runs well
func _more(dt: float) -> float:
	return dt * lerpf(2.8, 0.0, clampf(_flow / maxf(STREAM, _full * 0.75), 0.0, 1.0))


## which way it runs out: to the left and towards you, so that you see it fall
func _over(tip: float, place := Vector3.INF) -> Transform3D:
	var it := f.hand().held
	var see := f.cook.facing()
	var w := Grains.inside(it)
	var brim := Vector2(w[-1][0], w[-1][1])
	var at := place if place != Vector3.INF else _on.global_position
	var level := f._turned(at, true)
	var to := see * Vector3(-0.92, 0, -0.39)
	if it.card.has("two"):
		level = Basis(Vector3.UP, ASKEW if place == Vector3.INF else 0.32) * level
		to = see * (Vector3(-sin(ASKEW), 0, -cos(ASKEW)) if place == Vector3.INF else Vector3(-0.92, 0, -0.39))
	elif it.card.has("scoops"):                              # the scoop rolls over its side
		level = Basis(Vector3.UP, 0.55) * level
		to = level * Vector3(-1, 0, -0.15)
	to = to.normalized()
	var b := Basis(Vector3.UP.cross(to).normalized(), tip) * level
	var lip := b * (level.inverse() * to * brim.x + Vector3.UP * brim.y)
	if place != Vector3.INF:
		return Transform3D(b, place - lip)
	var there := _on.global_position + (_aim if _aim != Vector3.INF else -to * minf(0.045, _on.round_part() * 0.4))
	there.y = f.cook.kitchen.rim_of(_on) + 0.045 + 0.09 * smoothstep(0.3, 1.2, tip)
	var l := _g.lot(_on)
	if l and not l.empty():
		there.y = maxf(there.y, _on.global_position.y + l.heap.highest() + 0.06)
	return Transform3D(b, there - lip)


func end(moved: float, seconds: float) -> void:
	if moved < 0.03 and seconds < 0.30:
		_own = 0.0
		_waits = 0.0


func busy() -> bool:
	return _own >= 0.0 and _own < ALONE
