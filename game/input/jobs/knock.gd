extends HandJob
## A pomegranate that was cut open. Click on a half: your other hand picks it up and turns it over, the flat of the knife knocks on its back,
## and with every knock red seeds rain onto the board. Hold instead, and it is cut like everything else. See Knocking.

const Sweep := preload("res://input/jobs/sweep.gd")
const HESITATE := 0.17           # held for so long: it is a cut
const NEAR := 0.06               # so close beside it a click means it, while a swipe sweeps up what lies there
const RISE := 0.050              # so high the blade goes up between two knocks

var _cut: HandJob
var _swipe: HandJob
var _beside := false
var _food: Food
var _aim := Vector3.ZERO
var _t := 0.0
var _moved := 0.0
var _run := false
var _from := Transform3D()
var _blade := Vector3.FORWARD


func title() -> String:
	return "smash"


func needs_room() -> bool:
	return true


func near() -> float:
	return 0.5


func pace() -> float:
	return 0.0 if _run else 0.28


func _knocking() -> Knocking:
	return f.cook.kitchen.get_node("Cuts").knocking


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "knife" or held.cargo or not f.cook.kitchen.has_node("Cuts"):
		return null
	if _run and is_instance_valid(_food):
		return _food
	if hit.is_empty():
		return null
	if _cut == null:
		for j in f.jobs:
			var file := (j.get_script() as Script).resource_path.get_file()
			if file == "cut.gd":
				_cut = j
			elif file == "sweep.gd":
				_swipe = j
	var food := hit.collider as Food
	if food == null:
		food = _cut.beside(hit.position, NEAR)
	if food == null or not _knocking().can(food) or food.carrier or f.cook.kitchen.vessel_at(food.global_position, food):
		return null
	_beside = hit.collider != food and _swipe.fits(held, hit) != null
	_aim = hit.position
	return food


func hover(dt: float) -> Variant:
	return (_swipe if _beside else _cut).hover(dt)


func begin(on: Item, at: Vector3) -> void:
	_food = on as Food
	_aim = at
	_t = 0.0
	_moved = 0.0
	_run = false
	f.cook.kitchen.claim(_food)


func work_at() -> Vector3:
	return _food.global_position if _run and is_instance_valid(_food) else _aim


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_moved += drag.length()
	if not _run:
		var other := _swipe if _beside else _cut
		if _t < HESITATE and _moved < 0.03:
			f.over = _food
			var wait: Variant = other.hover(dt)
			return wait if wait != null else f.hand().held.global_transform
		f._job = other                                             # it is a cut after all, or a swipe
		other.begin(_food, _aim)
		return other.frame(dt, Vector2.ZERO)
	var t := _knocking().time(_food) if is_instance_valid(_food) else -1.0
	if t < 0.0 or t > Knocking.DOWN + 0.06:
		_run = false
		f._r.turn_to.call_deferred()
		return f.hand().held.global_transform
	var up := RISE
	var last := 0.12
	for h in Knocking.HITS:
		if t < h:
			var s := clampf((t - last) / (h - last), 0.0, 1.0)
			up = RISE * (pow(sin(PI * minf(1.0, s * 1.02)), 0.8) if last > 0.2 else 1.0 - s * s * s)
			break
		last = h
	if t >= Knocking.HITS[-1]:
		up = 0.035 * smoothstep(0.0, 0.12, t - Knocking.HITS[-1])
	var to := _pose(up)
	return _from.interpolate_with(to, smoothstep(0.0, 1.0, t / 0.24)) if t < 0.24 else to


## the flat of the blade so far over the back of what the other hand holds
func _pose(up: float) -> Transform3D:
	var knife := f.hand().held
	var half: Vector3 = knife.card.solid[0].half
	var p := _knocking().held(_food)
	var top := _top(p)
	return Sweep.flat_knife(knife, _blade, 0.06, Vector3(top.x, top.y + half.x + up, top.z) + f.cook.facing() * Vector3(0.012, 0, 0.0))


## the highest place of the piece while it is held
func _top(p: Transform3D) -> Vector3:
	var rind := _knocking().rind_of(_food)
	var best := p.origin
	var back := rind.skin.transform
	var own := rind.global_transform * back
	best = own.origin
	var y := -INF
	for q in rind._pts:
		y = maxf(y, (own * q).y)
	return Vector3(best.x, y, best.z)


## The other hand holds it from its side, fingers round under the rim
func left(_dt: float) -> Variant:
	if not _run or f.other().held or not is_instance_valid(_food):
		return null
	var t := _knocking().time(_food)
	if t < 0.0 or t > Knocking.END:
		return null
	var rind := _knocking().rind_of(_food)
	var o := f.other()
	var face := f.cook.facing()
	var side := -1.0 if f.hand().side > 0 else 1.0
	var now := rind.global_transform * rind.skin.transform
	var out := (face * Vector3(side * 0.90, 0.02, 0.30)).normalized()
	var z := face * Vector3(side * 0.30, -0.12, 1.0)
	z = (z - out * z.dot(out)).normalized()
	var b := Basis(out.cross(z), out, z)
	var c := now.origin
	var far := 0.0
	for q in rind._pts:
		far = maxf(far, (now * q - c).dot(out))
	var at := Transform3D(b, c + out * (far + 0.028) + z * 0.040 + Vector3.DOWN * 0.012)
	o.mood = "steady"
	o.reach_to = rind
	o.push = 0.0
	o.grip = now.affine_inverse() * at
	return [at, maxf(0.0, 0.16 - t)]


func end(_m: float, _seconds: float) -> void:
	if _run or not is_instance_valid(_food):
		return
	_from = f.hand().held.global_transform
	_blade = (f.cook.facing() * Vector3(-1.0, 0, -0.50)).normalized()      # from the right, so that nothing hides the seeds
	_run = _knocking().open(_food, f.cook.facing() * Vector3.RIGHT, f.cook.facing() * Vector3.FORWARD)


func busy() -> bool:
	return _run
