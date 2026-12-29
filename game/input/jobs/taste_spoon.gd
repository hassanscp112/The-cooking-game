extends HandJob
## One click with the tasting spoon: it dips in, comes up to your mouth, and the steam of the rest draws what it tastes of, see pantry/savour.gd.
## You may look and walk around meanwhile; another click puts an end to it.

const DIPS := 0.42               # seconds until it is in there
const OUT := 0.62                # it leaves with something in it
const BLOWS := 0.55              # hot: it waits so long before your mouth
const MOUTH := 1.15
const BACK := 1.50
const HOT := 58.0
const HANDLE := Vector3(0, 0.022, 0.085)

var _busy := false
var _t := 0.0
var _on: Item                    # what is tasted
var _spot := Vector3.ZERO
var _steep := 0.9
var _hot := false
var _got := {}                   # Dish.of() at the moment the spoon was in there
var _step := 0
var _held_for := -1
var _asked := {}                 # number -> [when, is there anything]: a person only aims, that must not cost much


func title() -> String:
	return "taste"


func _tasting() -> Tasting:
	return Tasting.at(f.cook.kitchen)


func on_tray() -> bool:
	return true


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "tasting_spoon" or _tasting() == null:
		_busy = false
		return null
	if _busy:
		return held
	if hit.is_empty() or not hit.collider is Item:
		return null
	var k := f.cook.kitchen
	var it: Item = hit.collider
	if not it.is_vessel() and not it.card.get("food", false):
		var v := k.vessel_at(hit.position, held)
		it = v if v else it
	if it.is_vessel() and it.card.get("food", false) == false:
		var inside := k.vessel_at(hit.position, held)
		it = inside if inside else it
	elif it.inside:                                          # a piece that swims: the soup counts
		it = it.inside
	if it == held or not _any(it):
		return null
	return it


func _any(it: Item) -> bool:
	var now := Time.get_ticks_msec()
	if not _asked.has(it.id) or now - _asked[it.id][0] > 300:
		if _asked.size() > 40:
			_asked.clear()
		_asked[it.id] = [now, _tasting().anything(it)]
	return _asked[it.id][1]


func begin(on: Item, at: Vector3) -> void:
	if _busy:                                                # seen enough
		if _step >= 3:
			_stop()
		return
	var k := f.cook.kitchen
	_on = on
	_t = 0.0
	_step = 0
	_held_for = -1
	_got = {}
	_busy = true
	_spot = at
	_steep = 0.55
	if on.is_vessel():
		var mid := on.global_position
		var wide := on.round_part()
		var way := Vector3(at.x - mid.x, 0, at.z - mid.z).limit_length(wide * 0.45)
		var top := k.rim_of(on) - 0.02
		var soups := k.get_node_or_null("Liquids") as Liquids
		if soups and soups.tops.has(on.id) and soups.wet(on):
			top = soups.tops[on.id].high
		_spot = Vector3(mid.x + way.x, top - 0.006, mid.z + way.z)
		_steep = clampf(atan2(k.rim_of(on) - top + 0.05, wide * 0.9), 0.65, 1.25)


func work_at() -> Vector3:
	return _spot


func hover(dt: float) -> Variant:
	return _pose(dt) if _busy else null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	return _pose(dt)


func _stop() -> void:
	_busy = false
	var it := f.hand().held
	if it:
		_grip(it.use_grip(f.hand().side, f.hand().use, Vector3.BACK))
		_tasting().tell(it, f.cook, "")


func _pose(dt: float) -> Transform3D:
	var it := f.hand().held
	_t += dt
	if _step < 2 and (not is_instance_valid(_on) or not f._near(_spot)):      # walked away or somebody took it
		_busy = false
	if _step == 0 and _t > DIPS:
		_step = 1
		_got = Dish.of(f.cook.kitchen, _on) if is_instance_valid(_on) else {}
		_hot = _got.get("heat", 0.0) > HOT
		var c: Color = _got.get("colour", Color(0.5, 0.35, 0.2))
		if _on.is_vessel():                                  # something clear shows the wood under it
			c = Color(0.24, 0.17, 0.11).lerp(c, clampf(0.35 + _got.get("cloud", 0.0), 0.0, 1.0))
		_tasting().scoop(it, f.cook, c)
		Sfx.play("drip" if _on.is_vessel() else "soft", _spot, 0.5)
	var late := BLOWS if _hot else 0.0
	if _step == 1 and _t > OUT:
		_step = 2
	if _step == 2 and _t > MOUTH + late:
		_step = 3
		Sfx.play("slurp", f.cook.head, 0.5, 1.1)
		_tasting().sip(it)
	if _step == 3 and _t > BACK + late:
		_step = 4
		_tasting().tell(it, f.cook, Tasting.face_for(_got), Savour.about(_got))
		f.done["taste"] = true
	if _step == 4 and not _tasting().looking(it):
		_busy = false
	var goal := _way(_step)
	if not _busy:
		_grip(it.use_grip(f.hand().side, f.hand().use, Vector3.BACK))
	elif _held_for != _step and _step != 1:
		_held_for = _step
		var arm := goal.basis.inverse() * (f.cook.shoulder(f.hand().side) - goal * HANDLE)
		_grip(Grips.easy(it.card, f.hand().side, HANDLE, arm, goal.basis.inverse() * (Vector3.UP if _step != 3 else goal.basis.y)))
	return goal


## the hand turns to where the handle points now
func _grip(g: Transform3D) -> void:
	f.cook.kitchen.shift(f.hand(), g, 0.22)


func _way(step: int) -> Transform3D:
	var eye := Transform3D(f.cook.gaze(), f.cook.head)
	var side := f.cook.facing()
	match step:
		0, 1:
			var out := (side * Vector3(0.45, 0, 1.0)).normalized()
			var up := smoothstep(0.0, 0.16, _t) * 0.05 * (1.0 - smoothstep(0.12, DIPS, _t))
			return _held(out * cos(_steep) + Vector3.UP * sin(_steep), Vector3.UP, _spot + Vector3.UP * up)
		2:                                                    # level, or it would all run out
			return _held(side * Vector3(0.75, 0.0, 0.66), Vector3.UP, eye * Vector3(0.03, -0.075, -0.27) + Vector3.UP * 0.004 * sin(_t * 9.0))
		3:
			return _held(eye.basis * Vector3(0.65, -0.25, -0.72), eye.basis * Vector3(0.1, 0.8, 0.6), eye * Vector3(0.0, -0.135, -0.10))
	return _held(side * Vector3(0.75, 0.0, 0.66), Vector3.UP, eye * Vector3(0.0, -0.060, -0.34))      # level, and the steam stands over it


## the spoon with its handle that way, its hollow open to `open`, and the hollow at this place
func _held(handle: Vector3, open: Vector3, at: Vector3) -> Transform3D:
	var z := handle.normalized()
	var x := open.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	return Transform3D(b, at - b * Tasting.HOLLOW)
