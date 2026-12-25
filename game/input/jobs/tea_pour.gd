extends HandJob
## The long pour, out of anything with a spout. Keep pressing and it runs, by itself as fast as it should. Move up and the pot rises
## high over the glass, the stream grows long and thin and the tea foams; move down and it comes near again. Move sideways and
## the stream goes on to the next glass without stopping.

const LOW := 0.045               # how high the spout is over the rim, metres
const TALL := 0.48
const START := 0.13

var _on: Item
var _row: GlassRow
var _high := START
var _high_now := Vector2(START, 0.0)
var _tip := Vector2.ZERO
var _t := 0.0
var _stop := -1.0                # seconds since you let go: the spout comes up over the glass before the pot goes away


func title() -> String:
	return "raise"


func motion() -> String:
	return "up"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or not held.card.has("spout") or not f.cook.kitchen.ask("pours", held):
		return null
	var it: Item = hit.collider if hit.collider is Item else null
	if it == null or it == held:
		return null
	var v := it if it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	if v == null and it.card.has("tray"):                    # beside the glass, on the tray: the nearest one is meant
		v = GlassRow.nearest(f.cook.kitchen, hit.position, held)
	if v == null or v == held or Hollow.of(v) == null or v.has_meta("shut"):
		return null
	if str(held.card.get("covers", "")) == v.kind:           # it sits on that one like a lid
		return null
	return v


func into(held: Item, v: Item, ever: bool) -> bool:
	return held.card.has("spout") and Hollow.of(v) != null and v.is_vessel() and not v.card.has("spout") and not v.card.has("two") and str(held.card.get("covers", "")) != v.kind \
			and (ever or f.cook.kitchen.ask("pours", held)) and not v.has_meta("shut")


func click_takes() -> bool:
	return true


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_stop = -1.0
	_tip = Vector2.ZERO
	_high = START
	_high_now = Vector2(START, 0.0)
	_row = GlassRow.new(on, f.hand().held, f.cook)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _stop >= 0.0:
		_stop += dt
		drag = Vector2.ZERO
	if _on.holders and not f.met():                          # your other hand is still on its way with the glass
		_t = minf(_t, 0.12)
	var it := f.hand().held
	_high = clampf(_high - drag.y * 1.05, LOW, TALL)
	_high_now = Glide.ease_to(_high_now.x, _high_now.y, _high, 0.30, dt)
	var over := _row.frame(drag.x, dt)
	_on = _row.on
	# as far over as it takes for a steady stream
	var h := Hollow.of(it)
	var b: Brew = f.cook.kitchen.get_node("Liquids").brews[it.id]
	var most := float(it.card.most)
	var goal := 0.0
	if _t > 0.16 and _stop < 0.0:
		goal = _tip_for(h, b.amount() - most * 0.205)
		if _row.between():         # between two glasses it nearly stops
			goal = minf(goal, _tip_for(h, b.amount() - most * 0.04))
	if _stop >= 0.0:                                         # a jerk back, and the last drops still find the glass
		goal = -0.12
	_tip = Glide.ease_to(_tip.x, _tip.y, goal, 0.16 if _stop < 0.0 else 0.11, dt)
	var level := Basis(Vector3.UP, f.cook.yaw - 0.42)
	var to := level * Vector3(h.spout.x, 0, h.spout.z).normalized()
	var turn := Basis(Vector3.UP.cross(to).normalized(), _tip.x) * level
	# it shoots out a little: the pot is held back by so much that it falls right into the glass
	var lip: Array = f.cook.kitchen.get_node("Liquids").lip_of(it, 0.95)
	var out: Vector3 = lip[1]
	var fall := _high_now.x + 0.045
	var secs := (out.y + sqrt(maxf(out.y * out.y + 19.6 * fall, 0.0))) / 9.8
	var place := over + Vector3.UP * _high_now.x - Vector3(out.x, 0, out.z) * secs
	return Transform3D(turn, place - turn * h.spout)


## the least it must be tipped so that no more than this stays in it
static func _tip_for(h: Hollow, ml: float) -> float:
	var a := 0.0
	var b := 1.75
	if ml <= 0.0:
		return b
	for i in 8:
		var m := (a + b) * 0.5
		if h.keeps(m) > ml:
			a = m
		else:
			b = m
	return (a + b) * 0.5


## the head goes up with the pot, so that one sees both its spout and the glass
func work_at() -> Vector3:
	if not is_instance_valid(_on):
		return f.hand().held.global_position
	return _on.global_position + Vector3.UP * (0.075 + _high_now.x * 0.52)


func near() -> float:
	return 0.42 + _high_now.x * 0.70


func low() -> float:
	return 0.23


func end(_moved: float, _seconds: float) -> void:
	_stop = 0.0


func busy() -> bool:
	return _stop < 0.42 + _high_now.x * 0.4 and _t > 0.45
