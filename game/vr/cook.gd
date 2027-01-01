class_name VrCook
extends Cook
## You, with a real head and two real hands. The room you stand in lies somewhere in the camp (`room`): the stick moves it, your feet move you in it.

const BEFORE := 0.18                     # where you begin: so far before the counter, the pot straight before you and the kitchen behind you
const LOWEST := 1.35                     # eyes lower than this belong to somebody who sits, or to a floor that was never measured
const HIGHEST := 2.10
const WALK := 1.7                        # metres a second: slower than on the screen, or it turns the stomach
const TURN := PI / 6.0                   # and turning goes in steps, for the same reason
const NEAR := 0.12                       # so close the stick brings your head to the edge of a table
const ROUND := 0.7                       # going round a thing by itself is slower: the world moves otherwise than your thumb says
const DEAD := 0.25                       # so far the stick may lean by itself

var source: VrSource
var room := Transform3D(Basis(Vector3.UP, PI), Vector3(spot().x, 0, spot().y))
var work: VrHands
var _lift := 0.0                         # added to how high your eyes really are
var _gaze := Basis(Vector3.UP, PI)
var _here := false                       # the head was seen, and you stand at the cart
var _feet := 0.0
var _turned := false
var _pressed := [false, false]


class Feet extends Stride:
	func _goes(c: Cook, from: Vector2, to: Vector2) -> Vector2:
		return from + (c as VrCook)._on(from, to - from)


func setup(k: Kitchen, who: int, at_seat: int, is_local: bool) -> void:
	super(k, who, at_seat, is_local)
	if source is Glasses:
		camera.queue_free()
		camera = (source as Glasses).eyes
		camera.make_current()
	else:
		camera.fov = 75.0
	for h in hands:
		h.steers = true
	stride = Feet.new()
	work = VrHands.new()
	work.cook = self
	stand_at_cart()


static func spot() -> Vector2:
	return Vector2(Places.COUNTER.pot.x + 0.12, -Kitchen.TABLE.y - BEFORE)


## back to the middle of the counter, with your face to it, wherever you stand in your own room
func stand_at_cart() -> void:
	source.read()
	var was := room
	var h := source.head
	_lift = 0.0 if h.origin.y > LOWEST and h.origin.y < HIGHEST else TALL - h.origin.y
	var to := spot()
	_feet = Clearing.high(to)
	var b := Basis(Vector3.UP, PI - _way(h.basis))
	room = Transform3D(b, Vector3(to.x, _feet + _lift, to.y) - b * Vector3(h.origin.x, 0, h.origin.z))
	yaw = PI
	_here = source.head_seen
	_place_room()
	if work:
		work.moved(room * was.affine_inverse())


## which way a head looks, also when it looks down at the table or up into the trees
static func _way(b: Basis) -> float:
	var f := -b.z + b.y * b.z.y
	return atan2(-f.x, -f.z)


func gaze() -> Basis:
	return _gaze


## under the head and turned like the body: the head goes to and fro over them
func shoulder(side: float) -> Vector3:
	return head + _gaze * Vector3(0, -0.07, 0.09) + facing() * Vector3(side * 0.18, -0.17, 0.02)


## which way this forearm leaves its wrist, for core/hand.gd
func forearm(h: Hand, _dt: float) -> Vector3:
	return work.ones[h.number].arm.way if work and work.ones else facing().z


func _settle(dt: float) -> void:
	if source == null or work == null:
		super(dt)
		return
	if source.head_seen and not _here:
		stand_at_cart()
	_walk(dt)
	var h := room * source.head
	_gaze = h.basis.orthonormalized()
	head = h.origin
	pitch = asin(clampf(-_gaze.z.y, -1.0, 1.0))
	var off := wrapf(_front() - yaw, -PI, PI)               # the body follows the head, but doesn't twitch with it
	yaw = wrapf(yaw + signf(off) * maxf(0.0, absf(off) - 0.15) * (1.0 - exp(-dt * 5.0)), -PI, PI)
	place = Vector2(head.x, head.z)
	stride.v = Vector2.ZERO
	stride.feet = _feet
	stride.standing = true
	air = 0.0


## Which way your chest looks: half where the head looks, half where the hands are. So a look over the shoulder doesn't swing the arms about
func _front() -> float:
	var look := _way(_gaze)
	if not (source.sides[0].seen and source.sides[1].seen):
		return look
	var mid := (room * source.sides[0].at.origin + room * source.sides[1].at.origin) * 0.5 - head
	var far := Vector2(mid.x, mid.z).length()
	var off := wrapf(atan2(-mid.x, -mid.z) - look, -PI, PI)
	return look + clampf(off, -1.2, 1.2) * 0.5 * smoothstep(0.12, 0.30, far) if absf(off) < 2.0 else look


func _walk(dt: float) -> void:
	var at := (room * source.head).origin
	var feet := Vector2(at.x, at.z)
	var s := source.sides[1].stick
	var d := Basis(Vector3.UP, _way((room * source.head).basis)) * Vector3(s.x, 0, -s.y) * maxf(0.0, s.length() - DEAD) / (1.0 - DEAD) * WALK
	var go := _stick(feet, Vector2(d.x, d.z), dt)
	room.origin += Vector3(go.x, 0, go.y)
	feet += go
	var t := source.sides[0].stick
	if absf(t.x) > 0.7 and not _turned:
		_turned = true
		var b := Basis(Vector3.UP, -signf(t.x) * TURN)
		var turn := Transform3D(b, at - b * at)
		room = turn * room
		yaw = wrapf(yaw - signf(t.x) * TURN, -PI, PI)
		work.moved(turn)
	elif absf(t.x) < 0.4:
		_turned = false
	if absf(t.y) > 0.6 and absf(t.x) < 0.4:                  # taller, or smaller
		_lift = clampf(_lift + signf(t.y) * 0.25 * dt, -0.6, 1.2)
	var ground := kitchen.ground_for(feet, _feet)
	_feet = lerpf(_feet, ground, 1.0 - exp(-dt * 8.0))
	room.origin.y = _feet + _lift
	_place_room()


## how far the stick brings you in `dt` seconds. Caught between two things you go round them, as on the screen, see core/stride.gd
func _stick(feet: Vector2, want: Vector2, dt: float) -> Vector2:
	place = feet
	var v := stride._round(self, want * (ROUND if stride._side != 0 else 1.0), dt)
	if v == Vector2.ZERO:
		return v
	var go := _on(feet, v * dt)
	stride._pace = go.length() / maxf(dt, 0.001)
	return go


func _on(feet: Vector2, step: Vector2) -> Vector2:
	var free := _way_for(feet)
	return _way_for(feet + step) - (feet if free.distance_to(feet) < 0.03 else free)      # you may lean over the table: that alone pushes nobody back


## Where one can stand. A real arm doesn't grow longer when something is far away, so here one gets much closer to a table than on the screen
func _way_for(p: Vector2) -> Vector2:
	for t in kitchen.tables:
		p = t.room_for(p, NEAR)
	p = Clearing.room_for(p, _feet, true)
	for b in kitchen.blocks:
		var d := p - Vector2(b.x, b.y)
		var far := maxf(0.10, b.z - 0.17)
		if d.length() < far:
			p = Vector2(b.x, b.y) + (d.normalized() if d.length() > 0.001 else Vector2.UP) * far
	return p


func _place_room() -> void:
	if source is Glasses:
		(source as Glasses).room.global_transform = room


func _place_view() -> void:
	if camera and not source is Glasses:
		camera.global_transform = Transform3D(_gaze, head)


func frame(dt: float) -> void:
	source.read()
	_settle(dt)
	for h in hands:
		h.shifting(dt)
	work.frame(dt)
	_place_view()
	if source is Glasses:
		_buttons(dt)


signal look_changed
var _held_down := 0.0


## right A: how big the dots are. right B: back to the cart. left X, held for a second: everything back to its place, with fresh food
func _buttons(dt: float) -> void:
	var r := source.sides[0]
	if r.low and not _pressed[0]:
		(source as Glasses).choose((source as Glasses).look + 1)
		look_changed.emit()
	if r.high and not _pressed[1]:
		stand_at_cart()
	_pressed = [r.low, r.high]
	var was := _held_down
	_held_down = _held_down + dt if source.sides[1].low else 0.0
	if was < 1.0 and _held_down >= 1.0:
		source.buzz(1, 0.6, 0.12)
		kitchen.tidy()
