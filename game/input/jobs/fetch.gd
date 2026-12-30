extends HandJob
## Getting water. Aim at the stream with a vessel in your hand and press: you go down on a knee, it dips in on its side,
## the water runs in, it comes upright under the water and out again, full. Keep pressing and you move it about in there.

const OVER := 0.16               # how high its lip waits over the water, metres
const DEEP := 0.022              # and how deep it goes under

var _at := Vector3.ZERO          # where it goes in, on the water
var _seen := Vector3.INF         # where the look met the water
var _off := Vector2.ZERO         # how far you have moved it from there
var _shown := Vector2.ZERO
var _t := 0.0
var _busy := false               # it has started, and goes on by itself after a short click
var _tip := 0.0
var _done := 0.0                 # seconds since it is full
var _over := OVER
var _steep := 1.12               # how far it turns over to let the water in, radians
var _room := 0.13                # how far you can move it about in there
var _side := 1.0                 # its mouth goes down on the left, -1: on the right
var _stand := Vector2.INF        # where you kneel down for it
var _least := 0.0                # in a shallow pot it can't stand upright below the top


func title() -> String:
	return "dip"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit and hit.collider is Item or not Hollow.of(held) or held.card.has("hangs"):
		_busy = false
		return null
	var l := f.cook.kitchen.get_node_or_null("Liquids") as Liquids
	if l == null:
		return null
	var p := _meets(l, hit)
	if p == Vector3.INF or not f._near(p):
		_busy = false
		return null
	_seen = p
	if _busy and not f._near(_at):                           # you have gone away from where it went in
		_busy = false
	return held


## Where your look goes into the water. The water stops no ray: behind it that finds the bottom, or the far bank, and it is not about those
func _meets(l: Liquids, hit: Dictionary) -> Vector3:
	var a := f.cook.camera.project_ray_origin(f.at)
	var n := f.cook.camera.project_ray_normal(f.at)
	if n.y > -0.05:
		return Vector3.INF
	var far := a.distance_to(hit.position) + 0.02 if hit else 3.0
	var s := 0.4
	while s < far + 0.05:
		var p := a + n * minf(s, far)
		var high := l.water_at(p)
		if high >= p.y - 0.02 and high > -INF:
			return Vector3(p.x, high, p.z)
		s += 0.05
	if hit:                                                  # on the wet edge: a hand's breadth beside the water still means the water
		for r: float in [0.08, 0.16]:
			for i in 8:
				var p: Vector3 = hit.position + Vector3(r, 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
				var high := l.water_at(p)
				if high > -INF and absf(high - hit.position.y) < 0.25:
					return Vector3(p.x, high, p.z)
	return Vector3.INF


## down between the banks: begin() has looked for a place where it fits
func knows_its_way() -> bool:
	return _busy


## the nearest place to where you point that a kneeling cook reaches
func begin(_on: Item, at: Vector3) -> void:
	if _busy:
		return
	if _seen != Vector3.INF:
		at = _seen
	var l: Liquids = f.cook.kitchen.get_node("Liquids")
	var feet := Vector3(f.cook.place.x, 0, f.cook.place.y)
	var way := Vector3(at.x, 0, at.z) - feet
	_at = at
	var h := Hollow.of(f.hand().held)
	var r := h.brim.x
	var out := maxf(r, r * cos(_steep) + h.brim.y * 0.5 * sin(_steep)) + 0.03      # so far beside its middle its mouth is, lying on its side
	var best := INF
	var sides := [1.0, -1.0] if f.hand().held is Bucket else [1.0]
	var good := 1.0
	for step: float in [0.0, 0.2, 0.4, -1.0]:                      # too far from the edge for your arm: you go a little nearer
		if best < INF:
			break
		var arm := 0.66 if step >= 0.0 else 1.0              # something stands in the way: then you stretch
		var on := feet + way.normalized() * maxf(step, 0.0)
		if step > 0.0 and f.cook.kitchen.room_for(f.cook.place, Vector2(on.x, on.z), f.cook.stride.feet).distance_to(Vector2(on.x, on.z)) > 0.05:
			continue
		_stand = Vector2(on.x, on.z)
		for side: float in sides:                            # the water runs in on this side: there has to be some, too
			_side = side
			var mouth := (f.cook.facing() * _way() * Vector3(1, 0, 1)).normalized() * out
			for turn: float in [0.0, -0.12, 0.12, -0.25, 0.25, -0.4, 0.4, -0.6, 0.6, -0.8, 0.8]:
				var to := way.normalized().rotated(Vector3.UP, turn)
				for i in 20:                                 # not into the bank, and not farther than the arm
					var p := on + to * minf(0.42 + r + i * 0.03, arm + r)
					var high := l.water_at(p)
					var there := l.water_at(p + mouth)
					if high == -INF or there == -INF:
						continue
					var off := Vector2(p.x - at.x, p.z - at.z).length() + absf(turn) * 0.3 + (0.1 if side < 0.0 else 0.0)
					if l.water_at(p - to * (r + 0.03)) == -INF:      # it would brush the bank: only where the water is that narrow
						off += 0.5
					if off < best:
						best = off
						good = side
						_at = Vector3(p.x, minf(high, there), p.z)
	_side = good
	if best == INF:
		_stand = Vector2(feet.x, feet.z)
		_at.y = l.water_at(_at) if l.water_at(_at) > -INF else at.y
	_off = Vector2.ZERO
	_shown = Vector2.ZERO
	_t = 0.0
	_tip = 0.30
	_done = 0.0
	_busy = true


func hover(dt: float) -> Variant:
	if not _busy:
		return null
	var t := _pose(dt)
	if _done > 0.35:
		_busy = false
	return t


func frame(dt: float, drag: Vector2) -> Transform3D:
	_off = (_off + drag * 0.5).limit_length(_room)
	return _pose(dt)


func work_at() -> Vector3:
	return _at


func end(_moved: float, _seconds: float) -> void:
	if _done > 0.0:
		_busy = false


func _pose(dt: float) -> Transform3D:
	_t += dt
	var it := f.hand().held
	var l: Liquids = f.cook.kitchen.get_node("Liquids")
	var h := Hollow.of(it)
	var b: Brew = l.brews[it.id]
	var see := f.cook.facing()
	_shown = _shown.lerp(_off, 1.0 - exp(-12.0 * dt))
	var full := _full(b, h)
	if _t > 0.9 and full >= 1.0 or _t > 4.0 and not f.grip:      # full, or no water gets in here: never stuck in it
		_done += dt
	if _stand != Vector2.INF and _t < 0.6 and f.cook.place.distance_to(_stand) > 0.005:
		f.cook.place = f.cook.kitchen.room_for(f.cook.place, f.cook.place.move_toward(_stand, dt * 1.6), f.cook.stride.feet)
	# its mouth turns to the side you see, down into the water, and up again while it fills
	var to := (see * _way()).normalized()
	var level := f._turned(_at, true)
	if it is Bucket:                                         # it only tips about its ears
		level = Basis(Vector3.UP, atan2(-to.x, -to.z))
	elif it.kind == "ladle":
		level = Basis(Vector3.UP, f.cook.yaw + 0.25)
		to = see * Vector3.LEFT
	var down := smoothstep(0.12, 0.62, _t)
	var out := smoothstep(0.0, 0.35, _done) if not f.grip else 0.0
	var want := lerpf(0.30, _steep, down)
	while want > 0.0 and h.keeps(want) < h.room * minf(full + 0.14, 1.0):      # it comes up as far as the water in it allows
		want -= 0.04
	_tip = move_toward(_tip, maxf(want, _least * down * (1.0 - out)), dt * 1.9)
	var tip := _tip
	var high := lerpf(_over, -DEEP - 0.012 * full, down)
	high = lerpf(high, _over, out)
	var turn := Basis(Vector3.UP.cross(to).normalized(), tip) * level
	var lip := turn * (level.inverse() * to * h.brim.x + Vector3.UP * h.brim.y)
	# its middle stays over the same spot while it tips
	var mid := turn * Vector3(0, h.brim.y * 0.5, 0)
	var p := _at + see * Vector3(_shown.x, 0, _shown.y)
	return Transform3D(turn, Vector3(p.x - mid.x, _at.y + high - lip.y, p.z - mid.z))


## 1: it holds as much as it will get
func _full(b: Brew, h: Hollow) -> float:
	return clampf(b.parts.get("water", 0.0) / (h.room * h.fit * 0.93), 0.0, 1.0)


## to which side its mouth turns
func _way() -> Vector3:
	return Vector3(-0.94 * _side, 0, 0.34)
