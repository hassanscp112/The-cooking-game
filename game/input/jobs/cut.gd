extends HandJob
## Cutting with the knife on a flat screen. Aim at a food: the knife waits over that place, square across it, and a fine line
## on the food shows where it will go through.
## Press, and it chops there. Keep pressing, and it goes on chopping in a steady beat, by itself towards where most of the food still lies.
## Your own movement slides it along: slowly for thin slices, faster for thicker ones; still faster, and it chops quicker instead. The wheel or a second finger turns it.
## One chop goes through everything under the blade, whatever lies there together, and past the end of one food it goes on to the next. Where nothing is left to cut it waits.
## Your left hand holds what is cut, and meanwhile lays the next ones ready, so that the blade gets all of them, see _plan().
## A finger may also go up and down as if it held the knife: every stroke towards you is one more slice.
## Still pressing, push away along the blade, or on past the end: the knife turns flat, takes the slices with it and comes along, see sweep.gd.
##
## This only says where the knife is. That something falls apart is the business of Cuts, which watches the edge.

enum { OVER, FALL, LIFT }

const MOUSE := 0.36              # metres of knife for a movement as high as the picture
const FINGER := 0.60             # under a finger it keeps up with the finger
const SLICE := 0.003             # the thinnest slice it makes
const DRAW := 0.040              # sawing: this far to and fro
const CHUNK := 0.020             # and the thickest while you keep pressing. For more, press anew
const NEAR := 0.07               # this close beside a food the knife still means the food
const BACK := 0.03               # metres you go back over your slices before they are chopped smaller
const BOARD := 0.30              # and on a cutting board, where there is nothing else to mean
const AHEAD := Vector3(-0.50, 0, -1.0)      # how the knife lies in the hand if nothing speaks against it: away from you, a little inwards
const PUSH := 0.045              # metres along the blade in one go: you want to go away from here with your slices
const FLICK := 0.095             # the same for a finger that goes up and down to cut: that is only a stroke
const DOWN := 0.045              # a finger's stroke: so much of the picture's height towards you
const STEP := 0.0095             # and the next slice is so thick
const PAST := 0.130              # or so far on past the end of the food
const FAR_PAST := 0.200          # and so far, slanting towards a pot, while half of the food is still uncut: that half stays
const AWAY := 0.30               # metres you may be ahead of the knife
const AGAIN := 0.90              # seconds since you turned round last: who goes quickly to and fro wants to cut on, not away
const LATER := 0.45              # a push still counts for so many seconds, if the blade was going down just then
const STRAIGHT := 0.20           # radians a long food may lie off before it is turned round for you
const STAY := 0.24               # seconds you press on food that doesn't lie on a board before it is cut right there: a click takes it
const TURN := 2.0                # the wheel's steps are small; four of them are a right angle
const QUICKLY := 0.18            # seconds from chop to chop, if you are far ahead of the knife
const NEXT := 0.16               # metres from the end of one food to the next one the knife still goes on to by itself
const ROUND := 0.95              # radians: no further the tip points to the left, if the food can't be turned. Rather a slanting cut
const NOD := 0.24                # radians: no further the tip hangs, however high the knife is
const DRAWN := -0.036            # a chop is no hammer's blow: up here the knife is drawn back so far,
const FORTH := 0.010             # and going down it slides forward to here
const HASTE := 24.0              # metres a second, each second: no hand turns a knife round faster than that
const GOES_DOWN := 0.42          # this part of the beat it takes to go down, and that one to come up: one flowing motion, which never
const COMES_UP := 0.50           # drops in a blink and then waits at the top
const FINGERS := 0.045           # the fingertips of the left hand keep so far from the blade

# the hand that swings it. The cleaver has numbers of its own, see cleave.gd
var beat := 0.245                # seconds from chop to chop, if you don't hurry it
var hop := 0.007                 # how high it goes over the food between two chops
var spot := 0.55                 # the place of the cut along the edge, 0 heel .. 1 tip
var heelward := 0.100              # so far from there the blade reaches, towards the handle
var tipward := 0.088              # and towards the tip
var ready := 0.028               # and while it waits
var drop := 1.30                 # metres a second, down through the air
var push := 0.85                 # at most this fast through food
var rise := 1.05
var wind := 0.0                  # so high over the food it has to be before it comes down: a heavy tool is swung
var patience := 0.15             # seconds the blade may take to follow, down on the board
var calm := 0.040                # metres a second it goes along by itself while you only hold
var _by_self := 0.0              # and which way: 1 or -1
var _then_chop := false          # the rest of it is sliced because all of it is being chopped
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
var _fall := HASTE               # how hard the hand pushes the knife down and lifts it, metres a second, each second: see _pace()
var _lift := HASTE
var _falls := 1.3                # and how fast it gets on its way down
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
var _aside: Array[Food] = []     # bones and the like that only lie in the way of the blade
var _near: Array[Food] = []      # every food around here, looked for a few times a second
var _looked := 0
var _haste := 0.0                # 0..1 how far you are ahead of the knife
var _lays: Array[Dictionary] = []      # what the left hand will lay ready: {food, turn, go, long}
var _lay := {}                   # and what it is laying there now, with t: seconds, below zero while the hand is on its way
var _tip := Vector3.INF          # the fingertips of the left hand
var _tip_in := 0.0               # it is there in so many seconds
var _tip_new := false            # it lets go in this frame, and goes somewhere else
var _pressed := false
var _back := 0.0
var _push := 0.0                 # how far you have just moved along the blade, and how far across: older movement fades
var _slide := 0.0
var _past := 0.0
var _mean := Vector3.ZERO          # which way you have gone just now, older movement fades
var _to := Vector3.ZERO            # the way you went before, and how long ago you turned round, seconds
var _turned := 9.0
var _rub_way := Vector3.ZERO       # and it goes to and fro along this line
var _rubs := 0.0                   # so many times you have turned round just now
var _along := 0.0                  # quick strokes to and fro drive the knife steadily this way
var _stroked := 0.0              # a finger on its way towards you, heights of the picture. -1: this stroke has counted
var _later := 0.0                # you have pushed away: that still counts for so long, if the blade was just going down
var _down := false               # chop.gd: the edge is in the pile
var _sent := Vector3.ZERO        # and it was that way
var _round := 0.0                # the food turns by this much, together with the knife, before the first chop
var _round_t := 9.0
var _lay_from := Transform3D()
var _lay_to := Transform3D()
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
	var s := _at.dot(n)
	if blade() == "knife":                                     # through everything on the board, first towards where most of it lies, and then back for the rest
		if _by_self == 0.0:
			var most := 0.0
			for food in _around():
				if _mine_to_cut(food) and not _cuts().heap.slice(food) and _level_with(food):
					most += food.volume() * clampf(((food.global_transform * food.heart()).dot(n) - s) / 0.05, -1.0, 1.0)
			_by_self = signf(most) if most != 0.0 else 1.0
		if not _more_that_way(n * _by_self):
			if not _more_that_way(-n * _by_self):
				return Vector2.ZERO
			_by_self = -_by_self
		return toward(n * _by_self) * calm / (FINGER if f.by_finger else MOUSE)
	var span := _food.span(n)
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
	var off := _off_ahead(ahead, long)
	if long.length() > 1.3 and not (_heavy(food) and off > STRAIGHT):
		var most := ROUND if blade() == "knife" and (_lies_off(food, ahead) == 0.0 or _hemmed_in(food)) else 1.50      # it stays as it lies then, and a hand that came round it from the side would look broken
		if off > most:                                           # neither way is quite square then: the one that is nearer to it
			off = most if off - most < PI - 0.80 - off else -0.80
		_blade = ahead.rotated(Vector3.UP, off)
	_past_others(food, 0.26 if long.length() > 1.3 else 1.0)


## how far from there the blade would have to be turned to go square across it. It cuts the same both ways round
func _off_ahead(ahead: Vector3, long: Vector3) -> float:
	return wrapf(ahead.signed_angle_to(long.normalized().cross(Vector3.UP), Vector3.UP), -0.80, PI - 0.80)


## a big piece of meat stays as it lies, and is cut from side to side whichever way it is longer
func _heavy(food: Food) -> bool:
	return food.volume() > 900.0e-6 and food.long_way().length() < 1.9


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
	_round_t = 9.0
	if _then_chop:
		return
	var ahead := _ahead_there(food)
	var off := _lies_off(food, ahead)
	if off == 0.0:
		return
	if _hemmed_in(food):
		if food.long_way().length() < 1.6:
			_blade = ahead
			_find_place(food)
		return
	var to := _knife_then(food, ahead, off)
	_round = to - off if to == 0.0 else PI + to - off
	_blade = ahead.rotated(Vector3.UP, to)                       # the knife waits there, and the food turns under it
	_round_t = 0.0


## how far it lies off from square under your knife, radians. 0: it stays as it is
func _lies_off(food: Food, ahead: Vector3) -> float:
	if blade() != "knife" or food.on_body or food.long_way().length() < 1.3 or food.volume() > 900.0e-6:
		return 0.0
	var off := _off_ahead(ahead, food.long_way())
	return off if off >= STRAIGHT else 0.0


## something stands so close to it that it can't be turned
func _hemmed_in(food: Food) -> bool:
	var c := food.global_transform * food.heart()
	for it in f.cook.kitchen.items:
		if it != food and it.holders.is_empty() and it.inside == null and it.kind != "board" and absf(it.global_position.y - c.y) < 0.10 \
				and _flat(it.global_position - c).length() < food.reach() + minf(it.wide(), 0.12) and not _makes_way(it, food):
			return true
	return false


## how the knife points once it is turned, radians from straight away from you: whichever way round is shorter
func _knife_then(food: Food, ahead: Vector3, off: float) -> float:
	var end := _flat(_aim - food.global_transform * food.heart())
	if absf(off - PI / 2) < 0.90 and end.length() > food.reach() * 0.25:      # it points at you, and you pressed on one end: the knife starts at the right end then, the rest lies under your left hand
		return 0.0 if end.rotated(Vector3.UP, -off).dot(ahead.cross(Vector3.UP)) > 0.0 else -0.50
	return 0.0 if off < PI / 2 - 0.25 else -0.50


## Waiting over something that will be turned, the knife is held as it will cut. Your arm never goes round the food
func _waiting_pose(food: Food) -> Transform3D:
	var line := _blade
	var ahead := _ahead_there(food)
	var off := _lies_off(food, ahead)
	if off != 0.0 and (not _hemmed_in(food) or food.long_way().length() < 1.6):
		_blade = ahead if _hemmed_in(food) else ahead.rotated(Vector3.UP, _knife_then(food, ahead, off))
	var t := _pose()
	_blade = line
	return t


func _makes_way(it: Item, food: Food) -> bool:
	return it is Food and not it.on_body and it.carrier == null and it.volume() < food.volume() * 1.5


func _round_long() -> float:
	return 0.0 if _round == 0.0 and _drawn == Vector3.ZERO else 0.16 + 0.12 * absf(_round) + 1.2 * _drawn.length()


## The first one hangs over the edge of the board: the left hand draws it in, and lays it level
func _pull_in(first: Food) -> void:
	if _drawn != Vector3.ZERO or blade() != "knife" or first.on_body or f.other().held:
		return
	var board := _wood(first)
	if board == null:
		return
	var end := _moved(first, _round, Vector3.ZERO)
	if _over_edge(board, _outline(first, end)) < 0.006:
		return
	var there: Array[PackedVector2Array] = [_outline(first, end)]
	for it in f.cook.kitchen.items:
		if it is Food and it != first and it.holders.is_empty() and it.inside == null and _flat(it.global_position - board.global_position).length() < 0.36 and absf(it.global_position.y - first.global_position.y) < 0.10:
			there.append(it.rim())
	var mid := (end * first.heart()).dot(_blade)
	var go: Variant = _room_for_it(first, _round, board, _blade, mid, there, 0)
	if go == null:                                               # no room beside the others: they make way then
		go = _room_for_it(first, _round, board, _blade, mid, [there[0]] as Array[PackedVector2Array], 0)
	if go != null and (go as Vector3).length() > 0.004:
		_drawn = go
		_round_t = 0.0


## the board a food lies on, also if its end hangs over the edge. Or null
func _wood(food: Food) -> Item:
	var c := food.global_transform * food.heart()
	for it in f.cook.kitchen.items:
		if it.kind == "board" and it.holders.is_empty() and _on(it, c) < 0.04 and absf(c.y - it.global_position.y - it.card.tray.y) < 0.10:
			return it
	return null


## how far an outline reaches over the edge of the wood, metres
func _over_edge(board: Item, line: PackedVector2Array) -> float:
	var most := -INF
	for q in line:
		most = maxf(most, _on(board, Vector3(q.x, board.global_position.y, q.y)))
	return most


## The same place, but lying level on the wood with both its ends, if one of them hung over the edge
func _level(o: Food, t: Transform3D, wood: float) -> Transform3D:
	var c := t * o.heart()
	var low := INF
	for q in o._pts:
		low = minf(low, (t * q).y)
	if absf(low - wood) < 0.004:
		return t
	var along := _flat(t.basis * (o.global_basis.inverse() * (o.long_way().normalized())))
	along = along.normalized() if along.length() > 0.3 else Vector3.RIGHT
	var side := along.cross(Vector3.UP)
	var least := -0.7
	var most := 0.7
	for i in 14:                                               # until both ends are equally low
		var by := (least + most) * 0.5
		var b := Basis(side, by) * t.basis
		var ends := Vector2(INF, INF)
		for q in o._pts:
			var v := b * (q - o.heart())
			if v.dot(along) > 0.0:
				ends.x = minf(ends.x, v.y)
			else:
				ends.y = minf(ends.y, v.y)
		if ends.x < ends.y:
			least = by
		else:
			most = by
	var b := (Basis(side, (least + most) * 0.5) * t.basis).orthonormalized()
	low = INF
	for q in o._pts:
		low = minf(low, (b * (q - o.heart())).y)
	c.y = wood - low + 0.0005
	return Transform3D(b, c - b * o.heart())


## from here to there, held by its middle. Onto the board it goes over the edge, not through it
func _between(o: Food, a: Transform3D, b: Transform3D, u: float) -> Transform3D:
	var c := (a * o.heart()).lerp(b * o.heart(), u)
	if (b * o.heart()).y > (a * o.heart()).y:
		c.y = lerpf((a * o.heart()).y, (b * o.heart()).y, smoothstep(0.0, 0.35, u))
	var way := Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), u))
	return Transform3D(way, c - way * o.heart())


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
		_lay_from = _food.global_transform
		_lay_to = _moved(_food, _round, _drawn)
		var board := _wood(_food)
		if board:
			_lay_to = _level(_food, _lay_to, board.global_position.y + board.card.tray.y)
	var was := smoothstep(0.0, long, _round_t)
	_round_t = minf(long, _round_t + dt)
	var much := smoothstep(0.0, long, _round_t) - was
	var b := Basis(Vector3.UP, _round * much)
	var c := _food.global_transform * _food.heart()
	_food.global_transform = _between(_food, _lay_from, _lay_to, was + much)
	_food.reset_physics_interpolation()
	var to := _food.global_transform * _food.heart()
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
	for k in 11 if food.on_body == null else 6:
		var far := (k - (roundi(spot * 11.0) if food.on_body == null else 3)) * 0.018
		var p := _at + _blade * far
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, _floor + 0.28, p.z), Vector3(p.x, _floor + 0.001, p.z), Item.LAYER, own))
		if up and up.collider is Food:
			_top = maxf(_top, up.position.y + (maxf(0.0, far) * NOD * 0.7 if blade() == "knife" else 0.0))      # its tip hangs: what lies further away has to be cleared as well
	if food.traits.get("never", false):                      # a bone: the blade comes as far as this
		_floor = _top


## What a chop would go through here, leaving a slice worth having on both sides: everything under the blade, whatever it is. First what I am
## cutting, then the biggest. Only the slices that have just come off it stay whole
func _prey() -> Array[Food]:
	var out: Array[Food] = []
	_aside.clear()
	var n := _blade.cross(Vector3.UP)
	var s := _at.dot(n)
	var e: Array = _cuts().edge_of(f.hand().held)
	var long := (e[1] as Vector3).distance_to(e[0])
	var b := _at.dot(_blade)
	for food in _around():
		var span := food.span(n)
		if s < span.x or s > span.y or not _level_with(food) or food.left_alone() or food.volume() < Food.LEAST:
			continue
		var over := food.span(_blade)
		if over.y < b - long * spot or over.x > b + long * (1.0 - spot):
			continue
		if food.traits.get("never", false):
			if food != _food:
				_aside.append(food)
			continue
		if food != _food and (not _mine_to_cut(food) or _cuts().heap.slice(food) and _fresh(food)):
			continue
		if s - span.x >= SLICE and span.y - s >= SLICE:
			out.append(food)
	out.sort_custom(func(p: Food, q: Food) -> bool: return p.volume() > q.volume() if (p.root == _root) == (q.root == _root) else p.root == _root)
	return out


## every loose food within reach of the blade
func _around() -> Array[Food]:
	if not is_instance_valid(_food):
		return []
	if _looked != Engine.get_process_frames() / 4 or _near.any(func(o: Variant) -> bool: return not is_instance_valid(o)):
		_looked = Engine.get_process_frames() / 4
		_near.clear()
		for it in f.cook.kitchen.items:
			if it is Food and it.holders.is_empty() and it.inside == null and it.carrier == null and it.on_body == null and absf(it.global_position.y - _food.global_position.y) < 0.14 \
					and absf(it.global_position.x - _at.x) < 0.45 and absf(it.global_position.z - _at.z) < 0.45:
				_near.append(it)
	return _near.filter(func(o: Food) -> bool: return o.holders.is_empty() and o.inside == null and o.carrier == null) as Array[Food] if is_instance_valid(_food) and _food.on_body == null else [_food] as Array[Food]


var _sorted: Array[Food] = []
var _sorted_at := -1
var _sorted_for := -1

## Of what lies around here, all that this knife still has to cut: no slices of what is being cut. Looked through again every few pictures,
## with a full board that is a lot of questions
func _to_cut() -> Array[Food]:
	if _sorted_at == Engine.get_process_frames() / 4 and _sorted_for == _root and _sorted.all(func(o: Variant) -> bool: return is_instance_valid(o) and o.holders.is_empty() and o.inside == null and o.carrier == null):
		return _sorted
	_sorted_at = Engine.get_process_frames() / 4
	_sorted_for = _root
	_sorted = []
	var heap: Heap = _cuts().heap
	var all := _around()
	var open := {_root: true}
	for o in all:
		if not heap.slice(o):
			open[o.root] = true
	for o in all:
		if not (open.has(o.root) and heap.slice(o)) and _level_with(o) and _mine_to_cut(o):
			_sorted.append(o)
	return _sorted


## does it lie where the knife works? The tail of a big fish hangs down over the edge of the board
func _level_with(food: Food) -> bool:
	var by := food.low() - _floor
	return by < 0.05 and by > (-0.16 if food.reach() > 0.20 else -0.05)


## work for this tool, and nobody is just laying it somewhere else
func _mine_to_cut(food: Food) -> bool:
	return takes(food) and _laying() != food


## is the rest of what it came off still being cut? Going back a little must not make crumbs of its slices
func _fresh(food: Food) -> bool:
	if food.root == _root:
		return true
	return _around().any(func(o: Food) -> bool: return o != food and o.root == food.root and not _cuts().heap.slice(o))


## the knife with its edge this high over the place of the cut. The higher, the more the tip hangs
func _pose() -> Transform3D:
	var knife := f.hand().held
	var e: Array = _cuts().edge_of(knife)
	var nod := clampf((_high - _floor) / maxf(0.06, (_top - _floor) * 1.7), 0.0, 1.4) * 0.15
	if blade() == "knife":
		nod = _nod(_high - _floor, (e[1] as Vector3).distance_to(e[0]) * (1.0 - spot), NOD)
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	var c := (e[0] as Vector3).lerp(e[1], spot)                 # towards the tip, so the hand does not cover the food
	return Transform3D(b, Vector3(_at.x, _high, _at.z) + _blade * _stroke - b * c)


## The tip comes down first, and round it the blade rolls down on to the board, and up again heel first. Only what is higher than that lifts the
## tip too. `up`: how high the edge is, `far`: from there to the tip
func _nod(up: float, far: float, most: float) -> float:
	return most * tanh(maxf(0.0, up) / (far * most))


## forward going down, back going up, and a little late, so the hand goes in a loop and not up and down in one line
func _slip(dt: float) -> void:
	var up := clampf((_high - _floor) / maxf(0.012, _top + hop - _floor), 0.0, 1.0)
	_stroke = lerpf(_stroke, lerpf(FORTH, DRAWN, up), 1.0 - exp(-20.0 * dt))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _turn(by: float, dt: float) -> void:
	_to_turn += by * TURN
	if absf(_to_turn) < 0.0005 or _state == FALL:
		return
	var now := _to_turn * (1.0 - exp(-16.0 * dt))
	_to_turn -= now
	_blade = _blade.rotated(Vector3.UP, now)


func brisk() -> bool:
	return true


# ---------------------------------------------------------------- waiting over the food

func hover(dt: float) -> Variant:
	var food := f.over as Food
	if food == null or _cuts() == null or f.hand().held == null:
		return null
	_pressed = false
	if _busy():                                                  # the chop of a short press runs to its end by itself
		_run(dt)
		return _pose()
	_lays.clear()                                                # the left hand has let go of what it was just laying ready
	_lay = {}
	_choose(food)
	_turn(f.turn, dt)
	_find_place(food)
	_v = 0.0
	_stroke = DRAWN if blade() == "knife" else 0.0
	_high = _top + ready
	_show_line(_prey())
	return _waiting_pose(food)


func _show_line(prey: Array[Food]) -> void:
	for food in prey:
		_cuts().mark(food, _blade.cross(Vector3.UP), _at)


# ---------------------------------------------------------------- cutting

func begin(on: Item, at: Vector3, from_heap := false) -> void:
	_aim = at
	_pressed = true
	_way = 0.0
	_by_self = 0.0
	_then_chop = from_heap
	_push = 0.0
	_slide = 0.0
	_past = 0.0
	_stroked = 0.0
	_later = 0.0
	_to = Vector3.ZERO
	_mean = Vector3.ZERO
	_turned = 9.0
	_rubs = 0.0
	_along = 0.0
	if _state == OVER:
		_choose(on as Food)
		if not _owes:
			_find_place(on as Food)
			_high = maxf(_high if f.hand().held and _here() else 0.0, _top + hop)
		_beat = maxf(_beat, beat)
		_lay_across(_food)
		_draw_away(_food)
		_pull_in(_food)
		_plan(_food)
	f.cook.kitchen.claim(_food)
	_owes = true
	_late = 0.0
	_dull = Vector3.INF
	_since = _cuts().made
	f.done.erase("away")
	_off = blade() == "knife" and f.one_free() and _food.root == _food.id and _food.cuts == 0 and not _food.on_body and not _cuts().on_board(_food)
	if _off:
		_beat = beat - STAY


## chop.gd has found a thick piece of it: that is sliced too, and then all of it is chopped on
func slice_on(from: HandJob, food: Food) -> void:
	_root = food.root                                            # the knife stays as it lies in the hand, and the piece as it lies in the heap
	_last = _now()
	_blade = from._blade
	_food = null
	_state = OVER
	_high = from._high
	_tip = from._tip
	_tip_in = from._tip_in
	f._job = self
	f.over = food
	_choose(food)
	var n := _blade.cross(Vector3.UP)
	var at: Vector3 = from._at
	var span := food.span(n)
	var s := at.dot(n)
	var c := food.global_transform * food.heart()
	begin(food, c + n * ((span.x + 0.012 if absf(s - span.x) < absf(s - span.y) else span.y - 0.012) - c.dot(n)), true)
	_owes = false
	_at = at


func help() -> Item:
	if _laying():
		return _laying()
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


# ---------------------------------------------------------------- the left hand

## what it lays ready right now, or null. Somebody may have eaten that in the meantime
func _laying() -> Food:
	var food: Variant = _lay.get("food")
	if is_instance_valid(food):
		return food
	_lay = {}
	return null


## It holds what is cut, or lays the next one ready, or keeps just ahead of the blade with its fingertips on the board. It is always there
func left(dt: float) -> Variant:
	var o := f.other()
	if blade() != "knife" or o.held or not is_instance_valid(_food) or _food.on_body or not _pressed and _laying() == null and not _busy():
		_tip = Vector3.INF
		return null
	if _tip == Vector3.INF:                                       # it comes up from your side
		_tip_in = 0.20
		_tip_new = true
	_tip_in = maxf(0.0, _tip_in - dt)
	o.mood = "steady"
	o.reach_to = null
	o.push = 0.15
	var on := _hand_on(dt)
	var out := [_palm(on[0], on[1]), _tip_in, _tip_new]
	_tip_new = false
	return out


## where its fingertips belong, and which way from there its wrist is
func _hand_on(dt: float) -> Array:
	var n := _blade.cross(Vector3.UP)
	if _round_t < _round_long():                                  # it turns the first one
		var c := _food.global_transform * _food.heart()
		_tip = Vector3(c.x, _food.top() + 0.002, c.z) - n * minf(0.02, _food.wide() * 0.3)
		return [_tip, -n]
	if _laying():
		var o := _laying()
		var c := o.global_transform * o.heart()
		if _lay.t < 0.0:
			_tip_in = -_lay.t
		_tip = Vector3(c.x, o.top() + 0.002, c.z)
		return [_tip, -n]
	var s := _at.dot(n)
	var far := 0.0
	var mid := Vector2.ZERO
	for food in _around():
		if not _cuts().heap.slice(food) and _reached(food):
			var span := food.span(n)
			if s > span.x - 0.004 and s < span.y + 0.004 and s - span.x > far:
				far = s - span.x
				var over := food.span(_blade)
				mid = Vector2((over.x + over.y) * 0.5, 1.0)
	var gap := clampf(far * 0.55, FINGERS, 0.085) if far > FINGERS * 0.6 else 0.062
	var b := (mid.x if mid.y > 0.0 else _at.dot(_blade) - 0.015)
	var to := n * (s - gap) + _blade * b
	to.y = _high_there(to, -n)
	var k := 1.0 - exp(-16.0 * dt)
	_tip = _tip.lerp(to, k) if _tip_in <= 0.0 and _tip != Vector3.INF else to
	_tip += n * minf(0.0, s - FINGERS - _tip.dot(n))              # never under the blade
	_tip.y = maxf(_tip.y, lerpf(to.y, _tip.y, 0.3))
	return [_tip, -n]


## so high the fingertips lie there, and the palm behind them on nothing either
func _high_there(p: Vector3, back: Vector3) -> float:
	var y := _floor + 0.003
	for o in _around():
		var d := _flat(o.global_transform * o.heart() - p)
		var along := clampf(d.dot(back), -0.01, 0.12)
		var off := (d - back * along).length() - o.reach() * 0.8
		if off < 0.035:
			y = maxf(y, o.top() + 0.002 - maxf(0.0, along - o.reach() * 0.8) * 0.45)
	return y


## the hand with its fingertips there and its wrist towards `away`, and towards you
func _palm(tips: Vector3, away: Vector3) -> Transform3D:
	var arm := f._arm(tips, -1.0)
	var back := (away + Vector3(arm.x, 0, arm.z).normalized() * 1.1).normalized()
	var up := (Vector3.UP + back * -0.35).normalized()
	var z := (back - up * back.dot(up)).normalized()
	return Transform3D(Basis(up.cross(z), up, z), tips + z * 0.098 + up * 0.030)


# ---------------------------------------------------------------- laying the others ready

## The board under it, and what lies on there: the knife shall reach all of it in one way along the food. So the left hand lays straight what
## points at you, draws near what the blade would miss, and brings back what hangs over the edge. Only what needs it, only as far as
## it needs it, and only on its own side of the knife
func _plan(first: Food) -> void:
	_lays.clear()
	_lay = {}
	if blade() != "knife" or first.on_body or f.other().held:
		return
	var board := _wood(first)
	if board == null:
		return
	var wood: float = board.global_position.y + board.card.tray.y
	var n := _blade.cross(Vector3.UP)
	var end := _moved(first, _round, _drawn)
	var c := end * first.heart()
	var there: Array[PackedVector2Array] = [_outline(first, end)]
	var others: Array[Food] = []
	for it in f.cook.kitchen.items:
		if it == first or it == board or it.holders or it.inside or it.carrier or _flat(it.global_position - board.global_position).length() > 0.36 or absf(it.global_position.y - first.global_position.y) > 0.10:
			continue
		if it is Food:
			var o := it as Food
			if takes(o) and not o.on_body and not _cuts().heap.slice(o) and not o.traits.get("never", false) and _on(board, o.global_transform * o.heart()) < 0.03 \
					and (o.global_transform * o.heart() - c).dot(n) < 0.02:
				others.append(o)
			else:
				there.append(_outline(o, o.global_transform))
		elif not it is Food and _on(board, it.global_position) < it.wide():
			var ring := PackedVector2Array()
			for k in 8:
				ring.append(Vector2(it.global_position.x, it.global_position.z) + Vector2.from_angle(TAU * k / 8.0) * it.wide())
			there.append(ring)
	others.sort_custom(func(p: Food, q: Food) -> bool: return (p.global_position - c).dot(n) > (q.global_position - c).dot(n))
	var mid := c.dot(_blade)
	for o in others:
		there.append(_outline(o, o.global_transform))
	for i in others.size():
		var o := others[i]
		var own := there.size() - others.size() + i
		var turn := 0.0
		if o.long_way().length() > 1.3:
			var off := wrapf(_blade.signed_angle_to(o.long_way().normalized().cross(Vector3.UP), Vector3.UP), -PI / 2, PI / 2)
			turn = -off if absf(off) > 0.45 else 0.0
		var go: Variant = _room_for_it(o, turn, board, _blade, mid, there, own)
		if go == null or turn == 0.0 and (go as Vector3).length() < 0.006:
			continue
		there[own] = _outline(o, _moved(o, turn, go))
		_lays.append({food = o, to = _level(o, _moved(o, turn, go), wood), long = 0.13 + 0.11 * absf(turn) + 1.0 * (go as Vector3).length(), cuts = o.cuts})


func _moved(o: Food, turn: float, go: Vector3) -> Transform3D:
	var c := o.global_transform * o.heart()
	var b := Basis(Vector3.UP, turn)
	return Transform3D(b * o.global_basis, c + go + b * (o.global_position - c))


## its outline seen from above
func _outline(o: Food, t: Transform3D) -> PackedVector2Array:
	var all := PackedVector2Array()
	for q in o._pts:
		var v := t * q
		all.append(Vector2(v.x, v.z))
	return Geometry2D.convex_hull(all)


## how far this place is from the wood, metres: below zero on it
func _on(board: Item, p: Vector3) -> float:
	var q := board.global_transform.affine_inverse() * p
	return maxf(absf(q.x) - board.card.tray.x, absf(q.z) - board.card.tray.z)


## Where it can lie, turned like that: on the wood, under the blade, beside all the others. The nearest such place, as the way there; null: nowhere
func _room_for_it(o: Food, turn: float, board: Item, blade: Vector3, mid: float, there: Array[PackedVector2Array], own: int) -> Variant:
	var inv := board.global_transform.affine_inverse()
	var tray: Vector3 = board.card.tray
	var at := _outline(o, _moved(o, turn, Vector3.ZERO))
	var box := Rect2(at[0], Vector2.ZERO)
	var b := Vector2(blade.x, blade.z)
	var over := Vector2(INF, -INF)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q in at:
		box = box.expand(q)
		over = Vector2(minf(over.x, q.dot(b)), maxf(over.y, q.dot(b)))
		var v := inv * Vector3(q.x, board.global_position.y, q.y)
		lo = lo.min(Vector2(v.x, v.z))
		hi = hi.max(Vector2(v.x, v.z))
	var least := INF
	var best: Variant = null
	var x := Vector2(board.global_basis.x.x, board.global_basis.x.z)
	var z := Vector2(board.global_basis.z.x, board.global_basis.z.z)
	for k in 260:                                               # in a spiral, so the first place that is free is nearly the nearest
		var go := Vector2.from_angle(k * 2.39996) * 0.010 * sqrt(k)
		if go.length() > least:
			break
		var d := Vector2(go.dot(x), go.dot(z))
		if k == 0:                                               # back onto the wood and under the blade first of all
			go = Vector2.ZERO
		if lo.x + d.x < -tray.x + 0.004 or hi.x + d.x > tray.x - 0.004 or lo.y + d.y < -tray.z + 0.004 or hi.y + d.y > tray.z - 0.004:
			continue
		if over.x + go.dot(b) < mid - heelward + 0.010 or over.y + go.dot(b) > mid + tipward - 0.004:
			continue
		var here := PackedVector2Array()
		for q in at:
			here.append(q + go)
		var rect := Rect2(box.position + go, box.size).grow(0.004)
		var free := true
		for i in there.size():
			if i == own:
				continue
			var hit := false
			for q in there[i]:
				if rect.has_point(q):
					hit = true
					break
			if (hit or there[i].size() > 2 and Geometry2D.is_point_in_polygon(here[0], there[i])) and not Geometry2D.intersect_polygons(here, there[i]).is_empty():
				free = false
				break
		if free and go.length() < least:
			least = go.length()
			best = Vector3(go.x, 0, go.y)
	return best


## one frame of it, while the right hand goes on cutting
func _lay_ready(dt: float) -> void:
	if _lay.is_empty():
		if _lays.is_empty() or not _pressed:
			return
		_lay = _lays.pop_front()
		var o: Variant = _lay.food
		if not is_instance_valid(o) or o.cuts != _lay.cuts or o.holders or o.inside or o.carrier or o == _food or not _clear_of_blade(o):
			_lay = {}
			return
		f.cook.kitchen.claim(o)
		_lay.t = -(0.10 + 0.35 * (_flat(o.global_position - _tip).length() if _tip != Vector3.INF else 0.4))
		_tip_new = true
		return
	var food: Variant = _lay.food
	if not is_instance_valid(food) or food.holders or food.inside or food.carrier:
		_lay = {}
		_tip_new = true
		_tip_in = 0.14
		return
	food.keep_still()
	var was := smoothstep(0.0, _lay.long, _lay.t)
	_lay.t += dt
	if _lay.t <= 0.0 or not food.mine():
		return
	if was == 0.0:
		Sfx.play("slide", food.global_position, 0.22, 1.1)
		_lay.from = food.global_transform
	food.global_transform = _between(food, _lay.from, _lay.to, smoothstep(0.0, _lay.long, _lay.t))
	food.reset_physics_interpolation()
	if _lay.t >= _lay.long:
		_lay = {}
		_tip_new = true
		_tip_in = 0.15


## the left hand doesn't reach under the knife or over it
func _clear_of_blade(food: Food) -> bool:
	var n := _blade.cross(Vector3.UP)
	return _at.dot(n) - food.span(n).y > 0.008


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
	_want = _behind(_want + _driven(go))
	if not is_instance_valid(_food) or _food.on_body == null:      # what turns on the spit lies on no table
		_want = f.cook.kitchen.table_at(Vector2(_at.x, _at.z)).keep(_want)
		_want = _not_past(_want)
	_run(dt)
	return _pose()


## You may be far ahead of the knife: what you have gone over it cuts one slice after the other, as long as you keep pressing. Turn round and
## it comes with you at once
func _behind(want: Vector3) -> Vector3:
	var off := _flat(want - _at)
	var long := 0.055
	if blade() == "knife" and not _rubbing() and is_instance_valid(_food) and _food.on_body == null:
		long = AWAY
		if _mean.length() > 0.012 and off.length() > 0.055 and _mean.dot(off) < 0.0:
			long = 0.01
	return _at + off.limit_length(long)


## Quick strokes to and fro don't shake the knife: they drive it on through what isn't cut yet, to one end and then to the other
func _driven(go: Vector3) -> Vector3:
	if not _rubbing() or blade() != "knife" or not is_instance_valid(_food) or _food.on_body:
		_along = 0.0
		return go
	var n := _blade.cross(Vector3.UP)
	if _along == 0.0:
		_along = _way if _way != 0.0 else 1.0
	if not _more_that_way(n * _along) and _more_that_way(-n * _along):
		_along = -_along
	return n * absf(go.dot(n)) * _along


func _rubbing() -> bool:
	return _rubs > 1.15 and _turned < AGAIN


## The blade never leaves what there is to cut by more than a little: quick strokes to and fro must not carry it off
func _not_past(p: Vector3) -> Vector3:
	if blade() != "knife" or not is_instance_valid(_food):
		return p
	var n := _blade.cross(Vector3.UP)
	var all := _food.span(n)
	for food in _to_cut():
		var span := food.span(n)
		all = Vector2(minf(all.x, span.x), maxf(all.y, span.y))
	var s := p.dot(n)
	return p + n * (clampf(s, all.x - 0.012, all.y + 0.012) - s)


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
	var along := _along_arm()
	var n := along.cross(Vector3.UP)
	var fade := exp(-dt / 0.18)
	_push = _push * fade + go.dot(along)
	_slide = _slide * fade + go.dot(n)
	_turned += dt
	_mean = _mean * fade + go
	_rubs *= exp(-dt / 1.2)
	if _mean.length() > 0.008:
		if _mean.normalized().dot(_to) < -0.3:
			_turned = 0.0
			_rubs += 1.0
			_rub_way = _to
		_to = _mean.normalized()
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
		past = _past > PAST and not _rubbing() and (_cuts().heap.stub(_food) or _cuts().heap.bit(_food)) and _nothing_there(n * out) and not _more_that_way(n * out) and not _more_that_way(-n * out) and not _slices_there(n * out)
		var away := signf(along.dot(f.cook.facing() * Vector3.FORWARD)) * _push
		if not past and _past > FAR_PAST and away > 0.5 * absf(_slide) and not _rubbing() and _nothing_there(n * out) and not _more_that_way(n * out):
			past = _sweeper().pot_that_way(_at, along * _push + n * _slide, 0.45) != null      # half of it is still whole, but you are plainly on your way to a pot
		var rubs := _rubbing() and absf(_to.dot(_rub_way)) > 0.5      # from rubbing to and fro straight into a push away: that is meant
		if past or not rubs and (away > much and away > straight * absf(_slide) or -away > much and -away > 2.5 * absf(_slide)):
			_later = LATER
			_sent = along * _push + n * _slide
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


## pushing this way means: away with them
func _along_arm() -> Vector3:
	return _blade


## no other vegetable follows in this direction
func _nothing_there(way: Vector3) -> bool:
	for it in f.cook.kitchen.items:
		if it is Food and it != _food and it.holders.is_empty() and it.inside == null and not _cuts().heap.bit(it) and absf(it.global_position.y - _floor) < 0.12:
			var d := _flat(it.global_position - _at)
			if d.length() < 0.30 and d.normalized().dot(way) > 0.75:
				return false
	return true


## do its own slices lie in this direction, more than one that has fallen over? Then you are on your way over them, and not past the end
func _slices_there(way: Vector3) -> bool:
	var n := 0
	for it in f.cook.kitchen.items:
		if it is Food and it != _food and it.root == _root and _cuts().heap.loose(it) and absf(it.global_position.y - _floor) < 0.06:
			var d := _flat(it.global_position - _at)
			if d.dot(way) > 0.02 and absf(d.dot(_blade)) < 0.12 and d.length() < 0.25:
				n += 1
	return n > 1


func _sweeper() -> HandJob:
	return f.jobs.filter(func(j: HandJob) -> bool: return j.has_method("pot_that_way"))[0] as HandJob


func _away_with(first: Food, dt: float) -> Transform3D:
	var sweep := _sweeper()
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
	var most := 0.0                                            # where most of them lie. Not the nearest one: a single slice may have fallen over to the other side
	var c := _food.global_transform * _food.heart()
	for it in f.cook.kitchen.items:
		if it is Food and it != _food and it.root == _root and _cuts().heap.loose(it) and absf(it.global_position.y - _floor) < 0.05:
			var d: float = _flat(it.global_position - _at).length()
			if d < 0.30:
				most += (it.global_position - c).dot(n) * it.volume()
			if d < least:
				least = d
				near = it
	if near and least < (0.25 if _then_chop else 0.12) and (_then_chop or _rubbing()) and _state != FALL and not _more_that_way(n) and not _more_that_way(-n):
		return near
	if near == null or least > 0.12 or go.dot(n) != 0.0 and _more_that_way(n * signf(go.dot(n))):
		_back = 0.0
		return null
	_back = maxf(0.0, _back + go.dot(n) * signf(most))
	var span := _food.span(n)
	var far := BACK if span.y - span.x < 0.035 else BACK * 2.0
	if _more_that_way(-n * signf(most)):      # not all of it is cut yet
		far = BACK * 2.5
	return near if _state != FALL and _back > far else null


## does something that isn't in slices yet lie there? Then going back means that, and not the slices
func _more_that_way(way: Vector3) -> bool:
	var s := _at.dot(way)
	var b := _at.dot(_blade)
	for food in _around():
		if not _mine_to_cut(food) or _cuts().heap.slice(food) or _cuts().heap.stub(food) or not _level_with(food):
			continue
		var over := food.span(_blade)
		if food.span(way).y - s > SLICE * 2.0 and over.y > b - heelward - 0.08 and over.x < b + tipward + 0.08:
			return true
	return false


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
	_lay_ready(dt)
	if blade() == "knife":
		for food in _around():                                     # nothing rolls about while you work beside it
			if food != _food and food.mine() and not _cuts().heap.slice(food) and food.linear_velocity.length_squared() < 0.01:
				food.keep_still()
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
			if blade() == "knife":
				_slip(dt)
			else:
				_stroke *= exp(-10.0 * dt)
			_reach(_top + (hop if _pressed or _owes and wind > 0.0 else ready), dt)
			if _dull != Vector3.INF and _flat(_at - _dull).length() > 0.002:
				_dull = Vector3.INF
			if _owes and not _here() and _late < 0.35:              # pressed while the knife was still on its way
				_late += dt
				return
			if (_pressed and prey and _dull == Vector3.INF or _owes) and _beat >= _seconds() and _high > _top + wind - 0.001 and _high < _top + maxf(0.05, hop * 1.3):
				_start(prey)
		FALL:
			_cuts().mean_it(_under, _blade.cross(Vector3.UP) * _way, _blade.cross(Vector3.UP), _at)
			if _high > _top:
				_v = maxf(_v - (_fall * dt if blade() == "knife" else pull / maxf(dt, 0.002)), -minf(drop * (1.0 + 0.4 * _haste), _falls if blade() == "knife" else INF))
				_high = maxf(_top - (0.003 if blade() == "knife" else 0.0005), _high + _v * minf(dt, 0.034))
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
			var knife := blade() == "knife"
			var goal := maxf(_top + hop, _bite_top + 0.004)
			if knife:                                            # it slows down in time, and is just high enough
				_v = minf(_v + _lift * dt, sqrt(2.0 * _lift * maxf(0.00004, goal - _high)))
			else:
				_v = minf(_v + pull / maxf(dt, 0.002) * 0.6, rise * (1.0 + 0.5 * _haste))
			var up := smoothstep(0.35, 0.9, (_high - _floor) / maxf(0.01, _bite_top - _floor))
			_glide(dt, up)
			if knife:
				_slip(dt)
			else:
				_stroke *= exp(-14.0 * dt)
			_feel(_food)
			_high += _v * minf(dt, 0.034)
			if _high > maxf(_top, _bite_top) + (0.003 if knife else 0.004):            # clear of it on both sides of the cut
				_state = OVER


## from chop to chop. Who runs ahead of the knife makes it quicker
func _seconds() -> float:
	if blade() != "knife":
		return beat
	var tall := sqrt(maxf(0.0, _top + hop - _floor) / HASTE)
	return lerpf(maxf(beat, 4.3 * tall), maxf(QUICKLY, 3.7 * tall), _haste)      # through something tall it takes longer


## The whole beat is the motion: as gently as it can be and still be in time. Down it leans in and goes through evenly, up it starts and ends softly
func _pace() -> void:
	var t := _seconds()
	var h := maxf(0.008, _top + hop - _floor)
	_falls = 1.35 * h / (GOES_DOWN * t)
	_fall = minf(HASTE, _falls * _falls / (0.70 * h))
	_lift = minf(HASTE, 4.0 * h / pow(COMES_UP * t, 2.0))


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
	_pace()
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


## Sideways after the player, but never further than a thick slice from chop to chop: if you are faster it chops faster, and comes after you.
## Along the blade it stays over the middle of all that lies under it, so nobody has to aim that way
func _glide(dt: float, much: float) -> void:
	var n := _blade.cross(Vector3.UP)
	var to := _meant(_food, _want)
	to += _blade * (_along_blade(to, n) - to.dot(_blade))
	var by := (_flat(to - _at) * (1.0 - exp(-24.0 * dt)) * much).limit_length(0.9 * dt)
	_haste = smoothstep(0.006, 0.030, absf((to - _at).dot(n))) if _pressed else 0.0
	if _pressed and blade() == "knife" and _food.on_body == null:
		var s := _at.dot(n)
		by += n * (_no_further(s, s + by.dot(n), n) - s - by.dot(n))
	_at += by


## From here to there across the blade, but not past the place where the next slice has to come off
func _no_further(s: float, to: float, n: Vector3) -> float:
	var way := signf(to - s)
	if way == 0.0 or _dull != Vector3.INF:                       # here nothing came off: try a little further on
		return to
	var most := INF
	for food in _around():
		if not _mine_to_cut(food) or _cuts().heap.slice(food) and (food != _food or _fresh(food)) or not _reached(food):
			continue
		var span := food.span(n)
		var near_ := (span.x - s) * way if way > 0.0 else (span.y - s) * way
		var far := (span.y - s) * way if way > 0.0 else (span.x - s) * way
		if far < SLICE or near_ > absf(to - s):                 # the blade is past it, or doesn't get there yet
			continue
		if near_ < -CHUNK:                                       # it stands over the middle of it and doesn't meet it: a bone that lies beside
			continue
		if far - near_ > CHUNK + SLICE:
			most = minf(most, near_ + CHUNK)
	return s + way * clampf(absf(to - s), 0.0, maxf(0.0, most))


## does the blade get at it, where it is now along itself?
func _reached(food: Food) -> bool:
	var over := food.span(_blade)
	var b := _at.dot(_blade)
	return over.y > b - heelward and over.x < b + tipward and _level_with(food)


## where the blade has to be along itself, to get at everything here. Where nothing is left it goes to meet the next one on your way
func _along_blade(to: Vector3, n: Vector3) -> float:
	var own := to.dot(_blade)
	var here := _at.dot(_blade)
	if _food.on_body or blade() != "knife":                       # one single thing: near its middle
		var off := own - (_food.global_transform * _food.heart()).dot(_blade)
		return own + clampf(off, -0.025, 0.025) - off if absf(off) < 0.09 else own
	var s := _at.dot(n)
	var all: Array[Vector2] = []
	var next := Vector2.ZERO
	var far := NEXT
	for food: Food in [_food] + _to_cut():
		if food == _food and not all.is_empty():
			continue
		var span := food.span(n)
		var over := food.span(_blade)
		if absf((over.x + over.y) * 0.5 - here) > 0.20 and food != _food:
			continue
		if s > span.x - 0.006 and s < span.y + 0.006:
			all.append(over)
		elif _way != 0.0 and _pressed:
			var gap := (span.x - s) * _way if _way > 0.0 else (span.y - s) * _way
			if gap > 0.0 and gap < far:
				far = gap
				next = over
	if all.is_empty():
		return lerpf((next.x + next.y) * 0.5 + 0.012, here, smoothstep(0.02, NEXT, far)) if far < NEXT else here
	all.sort_custom(func(p: Vector2, q: Vector2) -> bool: return absf((p.x + p.y) * 0.5 - here) < absf((q.x + q.y) * 0.5 - here))
	var sum := all[0]
	for v in all:                                               # all of them, as long as the blade is long enough
		var more := Vector2(minf(sum.x, v.x), maxf(sum.y, v.y))
		if more.y - more.x < heelward + tipward:
			sum = more
	var c := (sum.x + sum.y) * 0.5
	var lo := maxf(c - 0.025, sum.y - tipward)
	var hi := minf(c + 0.025, sum.x + heelward)
	return clampf(own, lo, hi) if lo <= hi else c + 0.02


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
		speed = (0.10 + (1.0 - tall) * 0.5 + absf(_stroke - was) / maxf(dt, 0.001) * 0.30 * hurry) * (1.0 + 1.1 * _haste)
	elif deep >= float(t.snap):                                 # it cracks
		speed = push
	else:
		speed = push * float(t.glide)
		if t.skins > 0:                                         # through one coat after the other
			speed *= 1.0 - 0.55 * tall * (1.0 - smoothstep(0.0, 0.5, fposmod(deep * float(t.skins) * 0.5, 1.0)))
		if float(t.hard) > 0.0 and deep < 0.12:
			speed *= lerpf(1.0, 0.6, tall)
	speed = minf(speed * (1.0 + 0.35 * _haste), push * (1.0 + 0.35 * _haste))
	if not t.saw and blade() == "knife":
		speed = minf(speed, maxf(_falls * lerpf(0.75, 1.10, smoothstep(0.0, 0.024, _high - _floor)), 0.20))      # round its tip the handle comes down faster at the end than the edge does
	if not t.saw and blade() == "knife":
		_slip(dt)
	_v = maxf(-speed, _v - (_fall * dt if blade() == "knife" else pull / maxf(dt, 0.002))) if -_v < speed else minf(-speed, _v + pull / maxf(dt, 0.002))
	_high = maxf(_floor, _high + _v * minf(dt, 0.034))


## is the knife over the place of the cut?
func _here() -> bool:
	return _flat(_edge() - _at - _blade * _stroke).length() < 0.008


## the middle of the real edge
func _edge() -> Vector3:
	var e: Array = _cuts().edge_of(f.hand().held)
	return f.hand().held.global_transform * (e[0] as Vector3).lerp(e[1], spot)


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
