extends HandJob
## Cutting with the knife on a flat screen. Aim at a food: the knife waits over that place, square across it, and a fine line
## on the food shows where it will go through.
## Press, and it chops there. Keep pressing, and it goes on chopping in a steady beat towards where most of the food still lies.
## Your own movement slides it along: slowly for thin slices, fast for thick ones. Where nothing is left to cut it just waits. The wheel or a second finger turns it.
## A finger may also go up and down as if it held the knife: every stroke towards you is one more slice.
## Still pressing, push away along the blade, or on past the end: the knife turns flat, takes the slices with it and comes along, see sweep.gd.
##
## This only says where the knife is. That something falls apart is the business of Cuts, which watches the edge.

enum { OVER, FALL, LIFT }

const MOUSE := 0.36              # metres of knife for a movement as high as the picture
const FINGER := 0.60             # under a finger it keeps up with the finger
const SLICE := 0.003             # the thinnest slice it makes
const DRAW := 0.040              # sawing: this far to and fro
const SMALL := 30.0e-6           # cubic metres: loose bits of other food up to this size are chopped along with it
const NEAR := 0.07               # this close beside a food the knife still means the food
const BACK := 0.03               # metres you go back over your slices before they are chopped smaller
const BOARD := 0.30              # and on a cutting board, where there is nothing else to mean
const AHEAD := Vector3(-0.50, 0, -1.0)      # how the knife lies in the hand if nothing speaks against it: away from you, a little inwards
const PUSH := 0.045              # metres along the blade in one go: you want to go away from here with your slices
const FLICK := 0.095             # the same for a finger that goes up and down to cut: that is only a stroke
const DOWN := 0.045              # a finger's stroke: so much of the picture's height towards you
const STEP := 0.0095             # and the next slice is so thick
const PAST := 0.130              # or so far on past the end of the food
const LATER := 0.45              # a push still counts for so many seconds, if the blade was going down just then
const STRAIGHT := 0.20           # radians a long food may lie off before it is turned round for you
const STAY := 0.24               # seconds you press on food that doesn't lie on a board before it is cut right there: a click takes it
const TURN := 2.0                # the wheel's steps are small; four of them are a right angle

# the hand that swings it. The cleaver has numbers of its own, see cleave.gd
var beat := 0.20                 # seconds from chop to chop, at the quickest
var hop := 0.013                 # how high it goes over the food between two chops
var ready := 0.028               # and while it waits
var drop := 1.30                 # metres a second, down through the air
var push := 0.85                 # at most this fast through food
var rise := 1.05
var wind := 0.0                  # so high over the food it has to be before it comes down: a heavy tool is swung
var patience := 0.15             # seconds the blade may take to follow, down on the board
var calm := 0.030                # metres a second it goes along by itself while you only hold
var pull := 0.024                # a hand can't change its speed faster than this: metres a frame, so that the arm keeps up at any frame rate

var _food: Food                  # what I cut
var _root := -1
var _aim := Vector3.ZERO         # where the player points
var _blade := Vector3.FORWARD    # flat, from the heel to the tip
var _to_turn := 0.0              # what is left of a turn
var _at := Vector3.ZERO          # the place of the cut: under this point of the edge
var _want := Vector3.ZERO        # where the player wants it
var _state := OVER
var _high := 1.1                 # height of the edge
var _v := 0.0                    # how fast it goes up
var _top := 1.0                  # of the food under the edge
var _floor := 1.0                # what it lies on
var _bite_top := 1.0
var _stroke := 0.0               # sawing: how far the knife is pushed forward
var _saw := 0.0
var _draw := DRAW                # and how far at most
var _beat := 9.0                 # seconds since the last chop began
var _owes := false               # pressed, and the chop for it hasn't come yet
var _late := 0.0
var _wait := 0.0
var _made := 0                   # how many cuts there were when this chop began
var _dull := Vector3.INF         # a chop here cut nothing: no use trying again on the spot
var _last := 0.0
var _way := 0.0                  # which way the player goes along the food: 1 or -1, 0 before the first movement
var _under: Array[Food] = []     # what this chop goes through
var _aside: Array[Food] = []     # what only lies in the way of the blade
var _pressed := false
var _back := 0.0
var _push := 0.0                 # how far you have just moved along the blade, and how far across: older movement fades
var _slide := 0.0
var _past := 0.0
var _stroked := 0.0              # a finger on its way towards you, heights of the picture. -1: this stroke has counted
var _later := 0.0                # you have pushed away: that still counts for so long, if the blade was just going down
var _down := false               # chop.gd: the edge is in the pile
var _sent := Vector3.ZERO        # and it was that way
var _round := 0.0                # the food turns by this much, together with the knife, before the first chop
var _round_blade := 0.0         # and the knife by this much
var _round_t := 9.0
var _drawn := Vector3.ZERO       # and is drawn so far away from what stands too close to it
var _tight := false              # however the knife is turned, something is in its way
var _since := 0                  # how many cuts there were when you pressed
var _off := false                # it lies on no board: a click only means "give me that"


func title() -> String:
	return "away" if _shows_way() else "cut"


func needs_room() -> bool:
	return true


func motion() -> String:
	return "up" if _shows_way() else easiest("side")


## on into what is left of it, slice after slice, and no further. Never on an animal: a leg that comes off must be meant
func alone(_t: float) -> Vector2:
	if not is_instance_valid(_food) or _food.on_body or not _pressed or _owes:
		return Vector2.ZERO
	var n := _blade.cross(Vector3.UP)
	var span := _food.span(n)
	var s := _at.dot(n)
	var on := signf((span.x + span.y) * 0.5 - s)
	if (span.y - s if on > 0.0 else s - span.x) < maxf(calm * beat * 1.6, SLICE * 2.0):
		return Vector2.ZERO
	return toward(n * on) * calm / (FINGER if f.by_finger else MOUSE)


## There are slices enough, and you have never pushed any away: the little moving picture shows it
func _shows_way() -> bool:
	return _pressed and blade() == "knife" and not f.done.has("sweep") and _cuts() != null and _cuts().made - _since > 6


## Knife in one hand, and you click on the next vegetable somewhere on the table: your other hand takes it
func click_takes() -> bool:
	return _off


func _cuts() -> Node:
	return f.cook.kitchen.get_node_or_null("Cuts")


func _busy() -> bool:
	return _owes or _state != OVER


## the tool for it
func blade() -> String:
	return "knife"


## what is too much for this tool is another one's work. tools.gd changes it then
func takes(food: Food) -> bool:
	return ToolRest.right_for(food) == "knife" and not food.smashes() and not _cuts().boning.can(food) and not _cuts().knocking.can(food)      # those are asked first, see smash.gd, bone_out.gd and knock.gd


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != blade() or _cuts() == null or held.cargo:
		return null
	if _busy() and is_instance_valid(_food) and _food.holders.is_empty():
		return _food
	if hit.is_empty():
		return null
	var food := hit.collider as Food
	if food == null and ToolRest.meant(hit):
		return null
	if food == null:                                        # just beside it counts too: nobody loses the knife over a near miss
		food = beside(hit.position, _room(hit))
		if food and _cuts().heap.bit(food):                  # but beside loose pieces the knife sweeps them up
			return null
	if food and (_cuts().heap.slice(food) or _cuts().heap.whole(food) and _cuts().heap.bit(food)):      # sweep.gd decides about these: a swipe or a chop
		return null
	if food == null or food.holders or food.inside or not takes(food) or f.cook.kitchen.vessel_at(food.global_position, food):
		return null
	if _cuts().along_back(food, hit.position):              # that opens it: another job
		return null
	_aim = hit.position
	return food


## how far beside a food the knife still means it. With something in the other hand the board is also a place to put that down
func _room(hit: Dictionary) -> float:
	var it := hit.collider as Item
	return NEAR if it == null or it.kind != "board" else BOARD if f.second() == null else NEAR * 0.5


## the nearest loose food around a place, or null
func beside(p: Vector3, near: float) -> Food:
	var best: Food = null
	for it in f.cook.kitchen.items:
		if it is Food and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(p) - it.reach() < near:
			var g: float = it.beside(p)
			if g < near:
				near = g
				best = it
	return best


# ---------------------------------------------------------------- where and which way

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## away from you, from where you stand to this food: your head may be looking at something else just now
func _ahead_there(food: Food) -> Vector3:
	var d := Vector2(food.global_position.x, food.global_position.z) - f.cook.place
	var way := Basis.looking_at(Vector3(d.x, 0, d.y).normalized()) if d.length() > 0.25 else f.cook.facing()
	return (way * AHEAD).normalized()


## Square across what is long, otherwise away from you and inwards, as a fist holds a knife (Grips.ahead). Once you have started, the next
## cuts stay in line. A wrist turns further inwards than outwards
func _choose(food: Food) -> void:
	if food == _food:
		return
	var same := food.root == _root and _now() - _last < 25.0
	_food = food
	if same:
		return
	_root = food.root
	_to_turn = 0.0
	var ahead := _ahead_there(food)
	_blade = ahead
	var long := food.long_way()
	if long.length() > 1.3:
		var b := long.normalized().cross(Vector3.UP)
		var off := ahead.signed_angle_to(b, Vector3.UP)
		off = wrapf(off, -0.80, PI - 0.80)                       # a blade cuts the same both ways round
		if off > 1.50:                                           # neither way is quite square then: the one that is nearer to it
			off = 1.50 if off - 1.50 < PI - 0.80 - off else -0.80
		_blade = ahead.rotated(Vector3.UP, off)
	_past_others(food, 0.26 if long.length() > 1.3 else 1.0)


## A bowl or a jug stands close to it, and knife or fist would come down on its rim: then the knife is turned a little and goes past it. `most`: radians
func _past_others(food: Food, most: float) -> void:
	_tight = false
	if f.hand().held == null or food.on_body:
		return
	_feel_under(food)
	var first := _blade
	var best := INF
	var turned := first
	for by: float in [0.0, -0.25, 0.25, -0.48, 0.5, 0.75, 1.0]:
		if absf(by) > most:
			continue
		_blade = first.rotated(Vector3.UP, by)
		var there := _blocked(food, Vector3.ZERO)
		if there < best:
			best = there
			turned = _blade
		if there == 0.0:
			break
	_tight = best > 0.0
	_blade = first if _tight else turned


## at how many of three places along it the knife can't come down, if the food lay this far from where it lies
func _blocked(food: Food, off: Vector3) -> float:
	var c := food.global_transform * food.heart()
	var n := _blade.cross(Vector3.UP)
	var half := food.span(n)
	var there := 0.0
	for k: float in [0.15, 0.5, 0.85]:
		_at = c + n * (lerpf(half.x, half.y, k) - c.dot(n)) + off
		there += 0.0 if f.room_for(f.hand(), _pose(), [food]) else 1.0
	return there


## No room for the knife whichever way: your left hand draws the food away from there first, on the same wood, as far as it needs and no further
func _draw_away(food: Food) -> void:
	_drawn = Vector3.ZERO
	if not _tight or _round != 0.0 or blade() != "knife" or food.volume() > 900.0e-6:
		return
	_tight = false
	var was := _at
	var high := _high
	_feel_under(food)
	if _blocked(food, Vector3.ZERO) == 0.0:                      # somebody has taken the bowl away
		_at = was
		_high = high
		return
	var floor_there := _floor
	var c := food.global_transform * food.heart()
	var space := f.cook.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = maxf(0.01, minf(food.reach(), c.y - _floor + 0.02) - 0.004)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1 | Item.LAYER
	q.exclude = [food.get_rid(), f.hand().held.get_rid()]
	var home := _flat(Vector3(f.cook.place.x, 0, f.cook.place.y) - c).normalized()
	for far: float in [0.05, 0.10, 0.15, 0.20]:
		var best := -INF
		for k in 8:
			var off := home.rotated(Vector3.UP, k * PI / 4) * far
			var wood := true
			for p: Vector3 in [c + off, c + off * (1.0 + food.reach() / far)]:
				var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, Vector3(p.x, floor_there - 0.1, p.z), 1 | Item.LAYER, q.exclude))
				wood = wood and not under.is_empty() and absf(under.position.y - floor_there) < 0.004
			q.transform = Transform3D(Basis(), Vector3(c.x, floor_there + ball.radius + 0.004, c.z) + off)
			if not wood or space.intersect_shape(q, 1) or _blocked(food, off) > 0.0:
				continue
			if off.dot(home) > best:                             # towards you rather than away
				best = off.dot(home)
				_drawn = off
		if best > -INF:
			break
	_at = was
	_high = high
	if _drawn != Vector3.ZERO:
		_round_t = 0.0


## as if the edge were down on what the food lies on
func _feel_under(food: Food) -> void:
	_at = food.global_transform * food.heart()
	_stroke = 0.0
	_feel(food)
	_high = _floor


## A carrot that points at you is turned across the board first, your left hand on it. So going to the side always means the next slice, and
## pushing away always means that you are done, however it lay there. Other foods are pushed aside by it. If something hard is in the way
## it stays as it lies, and what is almost as wide as long is then simply cut the other way. Only if it is still whole or almost
func _lay_across(food: Food) -> void:
	_round = 0.0
	_round_blade = 0.0
	_round_t = 9.0
	if blade() != "knife" or food.on_body or food.long_way().length() < 1.3 or food.volume() > 900.0e-6:
		return
	var ahead := _ahead_there(food)
	var off := wrapf(ahead.signed_angle_to(food.long_way().normalized().cross(Vector3.UP), Vector3.UP), -0.80, PI - 0.80)
	if off < STRAIGHT:
		return
	var c := food.global_transform * food.heart()
	for it in f.cook.kitchen.items:
		if it != food and it.holders.is_empty() and it.inside == null and it.kind != "board" and absf(it.global_position.y - c.y) < 0.10 \
				and _flat(it.global_position - c).length() < food.reach() + minf(it.wide(), 0.12) and not _makes_way(it, food):
			if food.long_way().length() < 1.6:
				_blade = ahead
				_find_place(food)
			return
	var to := 0.0 if off < PI / 2 - 0.25 else -0.50               # whichever way round is shorter
	var end := _flat(_aim - c)
	if absf(off - PI / 2) < 0.90 and end.length() > food.reach() * 0.25:      # it points at you, and you pressed on one end: the knife starts at the right end then, the rest lies under your left hand
		to = 0.0 if end.rotated(Vector3.UP, -off).dot(ahead.cross(Vector3.UP)) > 0.0 else -0.50
	_round = to - off if to == 0.0 else PI + to - off
	_round_blade = to - ahead.signed_angle_to(_blade, Vector3.UP)
	_round_t = 0.0


func _makes_way(it: Item, food: Food) -> bool:
	return it is Food and not it.on_body and it.carrier == null and it.volume() < food.volume() * 1.5


func _round_long() -> float:
	return 0.0 if _round == 0.0 and _drawn == Vector3.ZERO else 0.16 + 0.12 * absf(_round) + 1.2 * _drawn.length()


## one frame of it. False: it lies as it should
func _turning(dt: float) -> bool:
	var long := _round_long()
	if _round_t >= long:
		return false
	if not _food.mine():                                        # a friend's machine still has it
		_late += dt
		return _late < 0.35
	if _round_t == 0.0:
		Sfx.play("slide", _at, 0.25, 1.1)
	var was := smoothstep(0.0, long, _round_t)
	_round_t = minf(long, _round_t + dt)
	var much := smoothstep(0.0, long, _round_t) - was
	var b := Basis(Vector3.UP, _round * much)
	var c := _food.global_transform * _food.heart()
	var to := c + _drawn * much
	_food.global_transform = Transform3D(b * _food.global_basis, to + b * (_food.global_position - c)).orthonormalized()
	_blade = _blade.rotated(Vector3.UP, _round_blade * much)
	_at = to + b * (_at - c)
	_want = to + b * (_want - c)
	return true


## the place under the pointer, but always somewhere in the food where a slice comes off
func _place(food: Food, p: Vector3) -> void:
	var n := _blade.cross(Vector3.UP)
	var span := food.span(n)
	var least := 0.0025 if food.beside(p) < 0.004 else minf(0.008, (span.y - span.x) * 0.3)      # missed the end: a slice you can see, not a shaving
	var c := food.global_transform * food.heart()
	_at = _meant(food, n * clampf(p.dot(n), span.x + least, span.y - least) + _blade * c.dot(_blade))


## where it cuts if the player points here: exactly there. The cleaver finds a joint that is near
func _meant(_what: Food, p: Vector3) -> Vector3:
	return p


## places the cut and feels for the food there. Beside its thin end there is nothing to feel: then a little further in
func _find_place(food: Food) -> void:
	_place(food, _aim)
	_feel(food)
	var c := food.global_transform * food.heart()
	var n := _blade.cross(Vector3.UP)
	for k in 6:
		if _top > _floor + 0.003 or food.traits.get("never", false):
			break
		_at += n * signf((c - _at).dot(n)) * 0.005
		_feel(food)
	_want = _at


## the board under it, and how high the food stands under the edge
func _feel(food: Food) -> void:
	var space := f.cook.get_world_3d().direct_space_state
	var but: Array[RID] = []
	for it in f.cook.kitchen.items:
		if it is Food:
			but.append(it.get_rid())
	if f.hand().held:
		but.append(f.hand().held.get_rid())
	var y := food.global_position.y
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(_at.x, y + 0.02, _at.z), Vector3(_at.x, y - 0.2, _at.z), 1 | Item.LAYER, but))
	_floor = food.low() if food.on_body else hit.position.y if hit else f.cook.kitchen.top_at(Vector2(_at.x, _at.z))
	_top = _floor
	var own: Array[RID] = []
	if f.hand().held:
		own.append(f.hand().held.get_rid())
	if food.on_body:
		own.append(food.on_body.get_rid())
	for k in 6:
		var p := _at + _blade * (k - 3) * 0.018
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, _floor + 0.28, p.z), Vector3(p.x, _floor + 0.001, p.z), Item.LAYER, own))
		if up and up.collider is Food:
			_top = maxf(_top, up.position.y)
	if food.traits.get("never", false):                      # a bone: the blade comes as far as this
		_floor = _top


## what a chop would go through here, leaving a slice worth having on both sides: first of all what I am cutting, then the
## biggest. Something else that only lies in line with the blade is not meant; it is remembered in _aside
func _prey() -> Array[Food]:
	var out: Array[Food] = []
	_aside.clear()
	var e: Array = _cuts().edge_of(f.hand().held)
	var long := (e[1] as Vector3).distance_to(e[0])
	var n := _blade.cross(Vector3.UP)
	var s := _at.dot(n)
	for y: float in [0.002, 0.012, 0.030]:
		if _floor + y > _top + 0.001 and y > 0.002:
			break
		var a := Vector3(_at.x, _floor + y, _at.z)
		for food: Food in _cuts()._under(a - _blade * long * 0.62, a + _blade * long * 0.38):
			if food in out or food in _aside or food.holders or food.inside or food.left_alone() or food.volume() < Food.LEAST:
				continue
			if food.traits.get("never", false):
				if food != _food:
					_aside.append(food)
				continue
			if food != _food and _cuts().heap.slice(food):      # going back a little must not make crumbs of the slices
				continue
			if food.root != _root and food.volume() > SMALL and food.beside(_at) > 0.004:
				_aside.append(food)
				continue
			var span := food.span(n)
			if s - span.x >= SLICE and span.y - s >= SLICE:
				out.append(food)
	out.sort_custom(func(a: Food, b: Food) -> bool: return a.volume() > b.volume() if (a.root == _root) == (b.root == _root) else a.root == _root)
	return out


## the knife with its edge this high over the place of the cut. The higher, the more the tip hangs
func _pose() -> Transform3D:
	var knife := f.hand().held
	var e: Array = _cuts().edge_of(knife)
	var nod := clampf((_high - _floor) / 0.06, 0.0, 1.4) * 0.15
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	var c := (e[0] as Vector3).lerp(e[1], 0.62)                 # towards the tip, so the hand does not cover the food
	return Transform3D(b, Vector3(_at.x, _high, _at.z) + _blade * _stroke - b * c)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _turn(by: float, dt: float) -> void:
	_to_turn += by * TURN
	if absf(_to_turn) < 0.0005 or _state == FALL:
		return
	var now := _to_turn * (1.0 - exp(-16.0 * dt))
	_to_turn -= now
	_blade = _blade.rotated(Vector3.UP, now)


# ---------------------------------------------------------------- waiting over the food

func hover(dt: float) -> Variant:
	var food := f.over as Food
	if food == null or _cuts() == null or f.hand().held == null:
		return null
	_pressed = false
	if _busy():                                                  # the chop of a short press runs to its end by itself
		_run(dt)
		return _pose()
	_choose(food)
	_turn(f.turn, dt)
	_find_place(food)
	_v = 0.0
	_stroke = 0.0
	_high = _top + ready
	_show_line(_prey())
	return _pose()


func _show_line(prey: Array[Food]) -> void:
	for food in prey:
		_cuts().mark(food, _blade.cross(Vector3.UP), _at)


# ---------------------------------------------------------------- cutting

func begin(on: Item, at: Vector3) -> void:
	_aim = at
	_pressed = true
	_way = 0.0
	_push = 0.0
	_slide = 0.0
	_past = 0.0
	_stroked = 0.0
	_later = 0.0
	if _state == OVER:
		_choose(on as Food)
		if not _owes:
			_find_place(on as Food)
			_high = maxf(_high if f.hand().held and _here() else 0.0, _top + hop)
		_beat = maxf(_beat, beat)
		_lay_across(_food)
		_draw_away(_food)
	f.cook.kitchen.claim(_food)
	_owes = true
	_late = 0.0
	_dull = Vector3.INF
	_since = _cuts().made
	f.done.erase("away")
	_off = blade() == "knife" and f.one_free() and _food.root == _food.id and _food.cuts == 0 and not _food.on_body and not _cuts().on_board(_food)
	if _off:
		_beat = beat - STAY


func help() -> Item:
	if not is_instance_valid(_food) or _food.holders or _food.wide() < 0.024:
		return null
	if _round_t < _round_long():                              # it is being turned: with the whole hand
		_food.steady = Vector3.INF
		return _food
	var n := _blade.cross(Vector3.UP)
	if _at.dot(n) - _food.span(n).x < 0.045:                  # no room for fingers beside the blade
		_food.steady = Vector3.INF
		return null
	_food.steady = Vector3(_at.x, _food.global_position.y, _at.z)
	_food.steady_way = -n
	return _food


func work_at() -> Vector3:
	return Vector3(_at.x, _floor + 0.02, _at.z)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_turn(f.turn, dt)
	var go := f.cook.facing() * Vector3(drag.x, 0, drag.y) * (FINGER if f.by_finger else MOUSE)
	if not _pressed:
		go = Vector3.ZERO
	if f.by_finger and _pressed:
		go += _by_strokes(drag)
	var first := _leaving(go, dt, FLICK if f.by_finger else PUSH, 1.2)
	if first:
		_state = OVER
		_owes = false
		_food.steady = Vector3.INF
		return _away_with(first, dt)
	var over := _over_slices(go)
	if over:                                                     # all of it is in slices, and you come back over them: smaller, then
		_state = OVER
		_owes = false
		_pressed = false
		_food.steady = Vector3.INF
		var chop := f.jobs.filter(func(j: HandJob) -> bool: return j.has_method("go_on"))[0] as HandJob
		chop.go_on(self, over)
		return chop.frame(dt, drag)
	_want += go
	_want = _at + _flat(_want - _at).limit_length(0.07)          # it never runs far behind
	if not is_instance_valid(_food) or _food.on_body == null:      # what turns on the spit lies on no table
		_want = f.cook.kitchen.table_at(Vector2(_at.x, _at.z)).keep(_want)
	_run(dt)
	return _pose()


## a finger that goes up and down on the food: each time it comes down, the knife goes on by one slice into what is left
func _by_strokes(drag: Vector2) -> Vector3:
	if drag.y < 0.0:
		_stroked = 0.0
	elif drag.y > 0.0 and _stroked >= 0.0:
		_stroked += drag.y - absf(drag.x) * 0.5
		if _stroked > DOWN:
			_stroked = -1.0
			var on := alone(0.0)
			return f.cook.facing() * Vector3(on.x, 0, on.y).normalized() * STEP
	return Vector3.ZERO


## You push away along the blade, or on past the end of the food: you have had enough and want your slices somewhere else. The nearest
## of them, or null. To and fro and slanting ways don't count, and never while the blade is down in something
func _leaving(go: Vector3, dt: float, much: float, straight: float, ends := true) -> Food:
	var n := _blade.cross(Vector3.UP)
	var fade := exp(-dt / 0.18)
	_push = _push * fade + go.dot(_blade)
	_slide = _slide * fade + go.dot(n)
	if not _pressed and _later <= 0.0 or not is_instance_valid(_food) or _food.on_body or blade() != "knife":
		_later = 0.0
		return null
	var past := false
	if _pressed:
		var span := _food.span(n)
		var s := _at.dot(n)
		var out := 1.0 if s > span.y - 0.004 else -1.0 if s < span.x + 0.004 else 0.0
		if not ends or out == 0.0 or go.dot(n) * out < -0.5 * go.length():
			_past = 0.0
		elif f.by_finger:                                      # it goes up again after every stroke: only clearly on to the side is past the end
			_past = maxf(0.0, _past + go.dot(n) * out - absf(go.dot(_blade)) * 0.7)
		else:                                                  # away from you counts more than on to the side: that may only be a hand that went too far
			_past += maxf(0.0, go.dot(n) * out) + 1.5 * maxf(0.0, go.dot(f.cook.facing() * Vector3.FORWARD))
		past = _past > PAST and (_cuts().heap.stub(_food) or _cuts().heap.bit(_food)) and _nothing_there(n * out)
		var away := signf(_blade.dot(f.cook.facing() * Vector3.FORWARD)) * _push
		if past or away > much and away > straight * absf(_slide) or -away > much and -away > 2.5 * absf(_slide):
			_later = LATER
			_sent = _blade * _push + n * _slide
	if _state == FALL or _down or _later <= 0.0:                     # first the blade has to come up again. You may have let go by then
		return null
	_later -= dt
	var best: Food = null
	var least := 0.22
	var h: Heap = _cuts().heap
	for it in f.cook.kitchen.items:
		if it is Food and h.loose(it) and absf(it.global_position.y - _floor) < 0.06:
			var d: float = _flat(it.global_position - _at).length()
			if d < least and f.cook.kitchen.vessel_at(it.global_position, it) == null:
				least = d
				best = it
	if best == null:
		_later = 0.0
	return best


## no other vegetable follows in this direction
func _nothing_there(way: Vector3) -> bool:
	for it in f.cook.kitchen.items:
		if it is Food and it != _food and it.holders.is_empty() and it.inside == null and not _cuts().heap.bit(it) and absf(it.global_position.y - _floor) < 0.12:
			var d := _flat(it.global_position - _at)
			if d.length() < 0.30 and d.normalized().dot(way) > 0.75:
				return false
	return true


func _away_with(first: Food, dt: float) -> Transform3D:
	var sweep := f.jobs.filter(func(j: HandJob) -> bool: return j.has_method("pot_that_way"))[0] as HandJob
	var held := _pressed
	_later = 0.0
	_pressed = false
	sweep.go_on(self, first)
	if not held:
		sweep.end(0.0, 1.0)
	return sweep.frame(dt, Vector2.ZERO)


## the slice that is chopped on if this movement goes back over them, or null. As long as much of the food is left you have to
## go back further: nobody shall lose their slices by a shaky hand
func _over_slices(go: Vector3) -> Food:
	if not _pressed or not is_instance_valid(_food) or not _cuts().heap.slice(_food):
		_back = 0.0
		return null
	var n := _blade.cross(Vector3.UP)
	var near: Food = null
	var least := INF
	for it in f.cook.kitchen.items:                           # the nearest slice of it tells where they are
		if it is Food and it != _food and it.root == _root and _cuts().heap.loose(it) and absf(it.global_position.y - _floor) < 0.05:
			var d: float = _flat(it.global_position - _at).length()
			if d < least:
				least = d
				near = it
	if near == null or least > 0.12:
		_back = 0.0
		return null
	var c := _food.global_transform * _food.heart()
	_back = maxf(0.0, _back + go.dot(n) * signf((near.global_position - c).dot(n)))
	var span := _food.span(n)
	return near if _state != FALL and _back > (BACK if span.y - span.x < 0.035 else BACK * 2.0) else null


## one frame of the beat: over the food, down through it, up again
func _run(dt: float) -> void:
	_last = _now()
	_beat += dt
	if not is_instance_valid(_food):
		_owes = false
		_state = OVER
		return
	_food.keep_still()
	if _state == OVER and _turning(dt):
		_reach(_top + hop, dt)
		return
	match _state:
		OVER:
			_glide(dt, 1.0)
			_feel(_food)
			var prey := _prey()
			if prey and prey[0] != _food:
				_food.steady = Vector3.INF
				_food = prey[0]
				_root = _food.root
				_food.keep_still()
			_show_line(prey)
			_stroke *= exp(-10.0 * dt)
			_reach(_top + (hop if _pressed or _owes and wind > 0.0 else ready), dt)
			if _dull != Vector3.INF and _flat(_at - _dull).length() > 0.002:
				_dull = Vector3.INF
			if _owes and not _here() and _late < 0.35:              # pressed while the knife was still on its way
				_late += dt
				return
			if (_pressed and prey and _dull == Vector3.INF or _owes) and _beat >= beat and _high > _top + wind - 0.001 and _high < _top + maxf(0.05, hop * 1.3):
				_start(prey)
		FALL:
			_cuts().mean_it(_under, _blade.cross(Vector3.UP) * _way, _blade.cross(Vector3.UP), _at)
			if _high > _top:
				_v = maxf(_v - pull / maxf(dt, 0.002), -drop)
				_high = maxf(_top - 0.0005, _high + _v * minf(dt, 0.034))
			else:
				_sink(dt)
			if _high <= _floor + 0.0005:
				_high = _floor + 0.0004
				_wait += dt
				if not _still_falling():
					_v = 0.0
					_knock()
					if _cuts().made == _made:
						_dull = _at
					_state = LIFT
		LIFT:
			_v = minf(_v + pull / maxf(dt, 0.002) * 0.6, rise)
			var up := smoothstep(0.35, 0.9, (_high - _floor) / maxf(0.01, _bite_top - _floor))
			_glide(dt, up)
			_stroke *= exp(-14.0 * dt)
			_feel(_food)
			_high += _v * minf(dt, 0.034)
			if _high > maxf(_top, _bite_top) + 0.004:            # clear of it on both sides of the cut
				_state = OVER


func _start(prey: Array[Food]) -> void:
	var ahead := (_want - _at).dot(_blade.cross(Vector3.UP))
	if absf(ahead) > 0.0008:
		_way = signf(ahead)
	_state = FALL
	_owes = false
	_beat = 0.0
	_wait = 0.0
	_saw = 0.0
	_v = 0.0
	_bite_top = _top
	_made = _cuts().made
	_draw = DRAW
	if prey:                                                     # wider than the blade is long: longer strokes, until it has been everywhere
		var e: Array = _cuts().edge_of(f.hand().held)
		var wide := prey[0].span(_blade)
		_draw = clampf((wide.y - wide.x - (e[1] as Vector3).distance_to(e[0])) * 0.5 + 0.01, DRAW, 0.075)
	_cuts().new_stroke()
	_under = prey
	for food in prey:
		_cuts().prepare(food, _blade.cross(Vector3.UP), _at)
	for food in _aside:                                          # the hand shoves it out of the way
		f.cook.kitchen.claim(food)
		if food.mine():
			var off := _flat(food.global_position - _at)
			food.sleeping = false
			food.linear_velocity += _blade * signf(off.dot(_blade)) * 0.45


## sideways after the player. Along the blade it stays over the middle of the food, so nobody has to aim that way
func _glide(dt: float, much: float) -> void:
	var to := _meant(_food, _want)
	var c := _food.global_transform * _food.heart()
	var off := (to - c).dot(_blade)
	if absf(off) < 0.09:
		to += _blade * (clampf(off, -0.025, 0.025) - off)
	var by := _flat(to - _at) * (1.0 - exp(-24.0 * dt)) * much
	_at += by.limit_length(0.9 * dt)


## up or down to the height it waits at, softly
func _reach(to: float, dt: float) -> void:
	var by := (to - _high) * (1.0 - exp(-18.0 * dt))
	_high += clampf(by, -0.9 * dt, 0.9 * dt)
	_v = 0.0


## The blade in the food. Each food gives way in its own manner, but none of them ever holds it
func _sink(dt: float) -> void:
	var food: Food = _food
	var bite: Object = _cuts().bite()
	if bite:
		food = bite.food
	var t: Dictionary = food.traits
	var deep := clampf((_bite_top - _high) / maxf(0.004, _bite_top - _floor), 0.0, 1.0)
	var tall := smoothstep(0.004, 0.03, _bite_top - _floor)     # thin things give way at once
	var speed := push
	if t.saw:                                                   # the knife is drawn through, to and fro
		var hurry := 1.0 + 0.5 * tall
		_saw += dt
		var was := _stroke
		_stroke = _draw * tall * sin(_saw * TAU / 0.34)
		speed = 0.10 + (1.0 - tall) * 0.5 + absf(_stroke - was) / maxf(dt, 0.001) * 0.30 * hurry
	elif deep >= float(t.snap):                                 # it cracks
		speed = push
	else:
		speed = push * float(t.glide)
		if t.skins > 0:                                         # through one coat after the other
			speed *= 1.0 - 0.55 * tall * (1.0 - smoothstep(0.0, 0.5, fposmod(deep * float(t.skins) * 0.5, 1.0)))
		if float(t.hard) > 0.0 and deep < 0.12:
			speed *= lerpf(1.0, 0.6, tall)
	speed = minf(speed, push)
	_v = maxf(-speed, _v - pull / maxf(dt, 0.002)) if -_v < speed else minf(-speed, _v + pull / maxf(dt, 0.002))
	_high = maxf(_floor, _high + _v * minf(dt, 0.034))


## is the knife over the place of the cut?
func _here() -> bool:
	return _flat(_edge() - _at - _blade * _stroke).length() < 0.008


## the middle of the real edge
func _edge() -> Vector3:
	var e: Array = _cuts().edge_of(f.hand().held)
	return f.hand().held.global_transform * (e[0] as Vector3).lerp(e[1], 0.62)


## the hand may be a little behind where it should be: the blade has to be down on the board before it comes up
func _still_falling() -> bool:
	return _wait < patience and (_cuts().bite() != null or _cuts().made == _made and _edge().y > _floor + 0.004)


func _knock() -> void:
	if is_instance_valid(_food) and _food.traits.get("never", false):      # it bounces off
		_v = rise
		Sfx.play("bone", Vector3(_at.x, _floor, _at.z), 0.8)
		Sfx.buzz(30)
		return
	if Time.get_ticks_msec() - int(_cuts().last) > 200:          # the blade meets the bare board: a cut makes its own sound
		Sfx.play("chop", Vector3(_at.x, _floor, _at.z), 0.35)
	Sfx.buzz(14)


## let go: a chop that has begun, or one that is still owed, comes to its end by itself, see hover()
## you have pushed them away and let go while the blade was still in the food: it comes up first and then does it
func busy() -> bool:
	return _later > 0.0 and is_instance_valid(_food)


func end(_moved: float, seconds: float) -> void:
	_pressed = false
	if _off and seconds < STAY:
		_owes = false
	if is_instance_valid(_food):
		_food.steady = Vector3.INF
