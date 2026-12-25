extends HandJob
## Sawing a round off a blown down tree. Hold and the saw goes by itself, slowly; move away and back and it goes as fast as you do.
## When the round drops and you still hold, the saw goes on to the next one.
## The long saw works alone too, and twice as fast with a friend at its other handle, see wood_saw_help.gd.

const REST := 0.30               # after this long without moving it goes by itself
const SELF := 3.8                # so fast then, strokes are 2 long
const MOST := 11.0               # and never faster than this
const BITE := {saw = 0.0105, long_saw = 0.0135}      # metres deeper for each half stroke
const FAR := {saw = 0.98, long_saw = 1.30}           # how far from the trunk one stands
const TILT := {saw = 0.34, long_saw = 0.16}          # its handle is higher than its tip
const TELL := 0.11

var _k: Trunk
var _e := 0
var _out := Vector3.BACK         # from the trunk to the cook
var _s := 0.0                    # where the saw is in its stroke, -1..1
var _want := 0.0
var _way := 1.0
var _still := 0.0
var _deep := 0.0
var _told := 0.0
var _next := 0.0
var _left := false
var _over := true
var _idle := false
var _turned := 0.0


func _woods() -> Woods:
	return f.cook.kitchen.get_node_or_null("Woods")


func title() -> String:
	return "" if _idle else "saw"


func motion() -> String:
	return "" if _idle else "fro"


func glass() -> String:
	return "look" if _idle else "hand"


func fits(held: Item, hit: Dictionary) -> Item:
	_idle = false
	if held == null or not BITE.has(held.kind):
		return null
	var t := hit.get("collider") as Trunk
	if t and Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() < 2.1:
		var e := t.end_at(hit.position)
		if e >= 0:
			_k = t
			_e = e
			_aim()
			return held
	_k = null
	if (hit.is_empty() or not f._near(hit.position)) and f._friend(FlatHands.ARM) == null:
		_idle = true                                         # a saw is not for throwing
		return held
	return null


## the cook stays on the side where they stand
func _aim() -> void:
	var c := f.cook.place
	var p := _k.global_transform * Vector3(_k.cut_at(_e), 0, 0)
	var z := _k.global_basis.z
	_out = z * (1.0 if z.dot(Vector3(c.x - p.x, 0, c.y - p.z)) >= 0.0 else -1.0)


func _cut() -> Vector3:
	return _k.global_transform * Vector3(_k.cut_at(_e), 0, 0)


func hover(_dt: float) -> Variant:
	if _k == null or _idle:
		return null
	_both(true)
	return _ready_pose(f.hand().held.kind)


## Before the first stroke only the tip of the small saw lies on the bark, held up at a slant and turned aside, so that saw and trunk never make a cross
func _ready_pose(kind: String) -> Transform3D:
	if kind == "long_saw":                                   # that one is held before you, its handle to the right and the blade alongside the trunk
		var me := f.cook
		var z := _k.global_basis.x * (1.0 if _k.global_basis.x.dot(me.facing().x) >= 0.0 else -1.0)
		var to := -_out
		var b := Basis(Vector3.UP.cross(z), Vector3.UP, z) * Basis(Vector3.RIGHT, 0.10)
		return Transform3D(b, Vector3(me.place.x, me.head.y - 0.62, me.place.y) + to * 0.50 + z * 0.24 - b * Vector3(0, 0.145, 0.675))
	var c := _cut()
	return Transform3D(Basis.IDENTITY, c) * Transform3D(Basis(Vector3.UP, 0.55 if _e == 1 else -0.55), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c) * Woods.saw_in(_k, _e, kind, _out, -0.015, 1.5, 0.62)


## the long saw takes both hands, one over the other
func _both(on: bool) -> void:
	var o := f.other()
	var s := f.hand().held
	if on and s and s.kind == "long_saw" and o.held == null:
		o.grip = Grips.best({grips = [{bar = Vector3(0, 0.200, 0.676), to = Vector3(0, 0.235, 0.676), r = 0.0160, back = Vector3(1, 0, 0), diag = 6.0}]}, -1.0, Vector3(0, 0.215, 0.676), Vector3(0, 0, 1))
		o.aim = s.global_transform * o.grip
		f.cook.kitchen.grab(o, s, o.grip)


func begin(_o: Item, _p: Vector3) -> void:
	_left = false
	_over = _idle or _k == null
	_s = 1.0
	_want = 1.0
	_way = -1.0
	_still = REST
	_told = 0.0
	_next = 0.0
	_turned = 0.0
	if _k:
		_deep = _k.deep[_e]


func work_at() -> Vector3:
	return _cut() if _k and not _idle else f.cook.head - f.cook.gaze().z


func near() -> float:
	return 0.95 if _idle else 0.90 if f.hand().held and f.hand().held.kind == "saw" else 1.25


func frame(dt: float, drag: Vector2) -> Transform3D:
	var saw := f.hand().held
	if _over or saw == null or not is_instance_valid(_k):
		_over = true
		return f._in_hand(dt, f.hand())
	_step(dt)
	if _next > 0.0:                                          # one has dropped: over to the next
		_next -= dt
		if _next <= 0.0:
			_e = _e if _k.off[_e] < Trunk.EACH else _k.end_at(_cut())
			if _left or _e < 0:
				_over = true
				return f._in_hand(dt, f.hand())
			_aim()
			_deep = _k.deep[_e]
		else:
			return _ready_pose(saw.kind) if _e >= 0 and _k.off[_e] < Trunk.EACH else f._in_hand(dt, f.hand())
	var was := _s
	_still = 0.0 if absf(drag.y) > 0.0015 else _still + dt
	if _still > REST:
		_want += _way * SELF * dt * (0.35 + 0.65 * sqrt(maxf(0.0, 1.0 - _s * _s)))
		if absf(_want) >= 1.0:
			_way = -signf(_want)
	else:
		_want += drag.y * 6.5
	_want = clampf(_want, -1.0, 1.0)
	_s = move_toward(_s, _want, MOST * dt)
	var went := absf(_s - was)
	var w := _woods()
	var pull := minf(float(w.tugs.get(saw.id, 0.0)), 6.0 * dt)      # what a friend adds
	if pull > 0.0:
		w.tugs[saw.id] -= pull
	_deep += (went + pull * 0.9) * float(BITE[saw.kind])
	if signf(_s - was) != signf(_turned) and went > 0.002:      # it turns round: the next stroke is heard
		_turned = _s - was
		Sfx.play("saw_pull" if _turned > 0.0 else "saw_push", _cut(), clampf(0.35 + went / dt * 0.06, 0.35, 0.9), randf_range(0.94, 1.06) * (0.86 if saw.kind == "long_saw" else 1.0))
		Sfx.buzz(8)
	_told += dt
	var through := _deep >= _k.radius(_k.cut_at(_e)) * 2.0
	if _told > TELL or through:
		_told = 0.0
		if _deep > _k.deep[_e] + 0.0005:
			w.act("kerf", [_k.number, _e, _deep])
	if through:
		w.act("sawn", [_k.number, _e, _k.off[_e], f.cook.kitchen.new_id()])
		_next = 0.55
		Sfx.buzz(40)
	elif _left and _still > 0.05:
		_over = true
	return Woods.saw_in(_k, _e, saw.kind, _out, _deep, _s, TILT[saw.kind]) if not through else saw.global_transform


## a step to where one can saw
func _step(dt: float) -> void:
	if _e < 0:
		return
	var c := f.cook
	var saw := f.hand().held
	var p := _cut() if _k.off[_e] < Trunk.EACH else _k.global_position
	var want := Vector2(p.x, p.z) + Vector2(_out.x, _out.z).normalized() * float(FAR[saw.kind])
	c.place = c.kitchen.room_for(c.place, c.place.move_toward(want, dt * 1.8), c.stride.feet)


func end(_moved: float, _seconds: float) -> void:
	_left = true


func busy() -> bool:
	return not _over
