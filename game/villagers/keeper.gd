class_name Keeper
extends Villager
## Somebody who keeps a shop. The shop (Stall, game/market/) tells it on every device what goes on, by these names:
##   came_in(cook)  weighs()  coin()  paid()  short()  back()  lets_down(id)  shut()  open()
## and it says so when it has nodded, when the goods may be taken, and when a station is down. It never haggles and is never cross.
## What each of the three does when nobody is there, and how it is glad: grocer.gd, butcher.gd, gear_seller.gd
##
## It stands where the shop has its empty node "keeper" (its -Z looks at whoever buys). The nodes "tray", "bowl", "work" and "tool" are where it looks
## and where its hands go; without them it does the same things with empty hands.

signal nodded
signal gave
signal lowers(id: String, secs: float)    # now the station comes down, in PULLS even pulls: lower() of the shop goes along
signal down(id: String)

const ROOM := 5.5                          # who is farther away than this has left, in a shop that doesn't say how big it is
const PULLS := 3                           # to let a station down on its rope,
const PULLING := 1.7                       # which takes so many seconds
const ARM := 0.97                          # of its whole length: nothing is farther

var shop: Node3D
var counter := 0.95                        # its top
var tray := Vector3.INF                    # in the world: the goods,
var coins := Vector3.INF                   # the coins,
var work := Vector3.INF                    # the top of its block, stump or bench,
var tool := Transform3D(Basis(), Vector3.INF)      # and what stands there when it doesn't hold it
var closed := false
var _inside: Array[Cook] = []
var _todo: Array[Callable] = []
var _busy := false
var _shakes := 0.0


## one for this shop: "grocery", "butcher" or "gear"
static func for_shop(which: String, nodes: Node3D, kitchen_: Kitchen, number_ := 0) -> Keeper:
	var k: Keeper
	match which:
		"grocery":
			k = KeeperGrocer.new(501 + number_)
			k.dress(Figure.build("grocer"), "grocer")
		"butcher":
			k = KeeperButcher.new(502 + number_)
			k.dress(Figure.build("butcher"), "butcher")
		_:
			k = KeeperGear.new(503 + number_)
			k.dress(Figure.build("stove"), "stove")
	k.kitchen = kitchen_
	k.shop = nodes
	nodes.add_child(k)
	k._settle()
	return k


func _settle() -> void:
	var at := _node("keeper")
	var facing := at.global_basis.get_euler().y
	var plank := _node("bowl")
	if plank and (plank.global_position - at.global_position).dot(-at.global_basis.z) < 0.0:      # it always looks over its counter, whichever way the node was turned
		facing += PI
	lives_at(at.global_position, facing)
	ground = func(_p: Vector3) -> float: return at.global_position.y
	stand_at(home, home_yaw)
	for w: Array in [["tray", "tray"], ["bowl", "coins"], ["work", "work"]]:
		var n := _node(w[0])
		if n:
			set(w[1], n.global_position)
	if _node("tool"):
		tool = _node("tool").global_transform.orthonormalized()
	if coins != Vector3.INF:
		counter = coins.y - home.y - 0.07
	for i in 4:
		var r := MeshInstance3D.new()
		r.mesh = _rope()
		r.top_level = true
		r.visible = false
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		_lines.append(r)
	_unpack()
	_live()


## and in one that does (Shops.about), from the keeper to its furthest corner
func _room() -> float:
	var in_there: Array = shop.about.get("inside", []) if "about" in shop else []
	if in_there.is_empty():
		return ROOM
	var at: Array = shop.about.marks.keeper[0]
	return maxf(ROOM, Vector2(absf(at[0]) + in_there[0] * 0.5, absf(at[2]) + in_there[1] * 0.5).length())


func _node(what: String) -> Node3D:
	return shop.find_child(what, true, false) as Node3D


## what it holds from the start
func _unpack() -> void:
	pass


# ------------------------------------------------------------ what it is told

func came_in(cook: Cook) -> void:
	if cook not in _inside:
		_inside.append(cook)
	if _inside.size() == 1 and not closed:
		_act(_welcome)


func weighs() -> void:
	if _todo.is_empty():
		_act(_weighs)


func coin() -> void:
	_glance = 1.1
	_more = MORE
	nod(0.35)


func paid() -> void:
	_more = 0.0
	_todo.clear()
	_act(_is_paid)


func short() -> void:
	if _todo.is_empty():
		_act(_short)


func back() -> void:
	_more = 0.0
	if _todo.is_empty():
		_act(_coughs)


func lets_down(id: String) -> void:
	_act(_lets_down.bind(id))


func shut() -> void:
	closed = true
	_act(_shuts)


func open() -> void:
	closed = false
	_act(_opens)


# ------------------------------------------------------------ one thing after the other

## does this as soon as it is through with what it does now. Its habits it drops at once
func _act(what: Callable) -> void:
	_todo.append(what)
	if _busy:
		return
	_busy = true
	var run := new_run()
	_drops_habit()
	while _todo:
		await (_todo.pop_front() as Callable).call(run)
		if not is_inside_tree():
			return
	_busy = false
	_live()


func _live() -> void:
	var run := new_run()
	await get_tree().process_frame
	while is_inside_tree() and run == _run:
		if closed:
			await _sleeps(run)
		elif _someone():
			await _attends(run)
		else:
			await _habit(run)
		if is_inside_tree() and run == _run:
			await get_tree().process_frame


func _someone() -> bool:
	_inside = _inside.filter(func(c: Variant) -> bool: return is_instance_valid(c) and (c as Cook).place.distance_to(Vector2(home.x, home.z)) < _room())
	return not _inside.is_empty()


## the eyes of whoever is in the shop, or the coins that fall just now
func _customer() -> Variant:
	if _glance > 0.0 and coins != Vector3.INF:
		return coins
	var best: Variant = null
	for c: Variant in _inside:
		if is_instance_valid(c) and (best == null or (c as Cook).head.distance_to(global_position) < (best as Vector3).distance_to(global_position)):
			best = (c as Cook).head
	return best


var _glance := 0.0
const MORE := 1.3                          # seconds it waits for the next coin
var _more := 0.0


func _process(dt: float) -> void:
	_glance = maxf(0.0, _glance - dt)
	if _more > 0.0:                                                      # the last coin fell a while ago, and it isn't paid
		_more -= dt
		if _more <= 0.0 and not closed:
			short()
	super(dt)
	_hangs_rope()


# ------------------------------------------------------------ behind the counter

## both hands on the counter, looks at whoever is there, and never stands quite still
func _attends(run: int) -> void:
	see(_customer)
	_at_counter()
	lean = Vector3(0.10, 0, 0)
	while _someone():
		if not await rest(_luck.randf_range(1.6, 3.4), run): return
		match _luck.randi() % 5:
			0:
				tilt = Vector3(0, 0, 0.14 * (1.0 if _luck.randf() < 0.5 else -1.0))
			1:
				tilt = Vector3.ZERO
				shift = Vector3(0.03 * (1.0 if _luck.randf() < 0.5 else -1.0), 0, 0)
			2:
				_drums(run)
			_:
				tilt = Vector3.ZERO
	nod(0.8)                                                             # bye
	if not await rest(1.0, run): return
	tilt = Vector3.ZERO
	shift = Vector3.ZERO
	lean = Vector3.ZERO
	see(null)


func _at_counter() -> void:
	for s in 2:
		if _free_hand(s):
			hands[s].go(_on_counter.bind(s), 0.55, Vector3(0, 0.05, 0))
	close = Vector2(0.18, 0.18)


## is there nothing in it?
func _free_hand(s: int) -> bool:
	return not things.values().any(func(w: Dictionary) -> bool: return w.on == s and w.node.visible)


func _on_counter(s: int) -> Transform3D:
	var finger := 0.012 * maxf(0.0, sin(beat * 13.0 + s * 2.0)) * _taps
	return flat(s, Puppet.SIGN[s] * 0.215, counter + finger, 0.31)


var _taps := 0.0


## fingers on the wood
func _drums(run: int) -> void:
	_taps = 1.0
	for i in 3:
		_hear("knock", hands[1].now.origin, 0.10)
		if not await rest(0.24, run): break
	_taps = 0.0


## a hand held out towards something, palm up, as far as the arm goes
func _towards_it(s: int, what: Vector3, high := 0.10) -> Transform3D:
	var p := mine(what) + Vector3(Puppet.SIGN[s] * 0.10, high, 0)
	var from := arm_root(s)
	p = from + (p - from).limit_length(puppet.arm_length() * ARM)
	return grip(s, p, Vector3(p.x - from.x, 0.05, minf(-0.3, p.z - from.z)), Vector3(-Puppet.SIGN[s] * 0.1, 1, 0.1))


## over the bowl, fingers down into it
func _in_bowl(s: int) -> Transform3D:
	var p := mine(coins) + Vector3(Puppet.SIGN[s] * 0.02, 0.145, 0.045)
	return grip(s, p, Vector3(-Puppet.SIGN[s] * 0.10, -1, -0.45), Vector3(-Puppet.SIGN[s] * 0.2, -0.45, 1))


## the pocket in front of its belly
func _in_pocket(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	return grip(s, by_chest(Vector3(k * 0.115, -0.20 * puppet.small, -0.20 - belly)), Vector3(-k * 0.45, -1, 0.05), Vector3(0, 0.1, 1))


# ------------------------------------------------------------ what it does then

func _welcome(run: int) -> void:
	see(_customer)
	_show("waiting")
	if not await rest(0.35, run): return
	nod()
	nodded.emit()
	_at_counter()
	lean = Vector3(0.10, 0, 0)
	if not await rest(0.9, run): return
	_dark()


## leans over and looks at the balance as if it saw it for the first time
func _weighs(run: int) -> void:
	see(tray if tray != Vector3.INF else null)
	_at_counter()
	lean = Vector3(0.34, 0, 0.05)
	tilt = Vector3(0, 0, 0.16)
	if not await rest(1.0, run): return
	see(coins if coins != Vector3.INF else null)
	tilt = Vector3(0, 0, -0.10)
	if not await rest(0.8, run): return
	lean = Vector3(0.10, 0, 0)
	tilt = Vector3.ZERO
	see(_customer)
	nod(0.6)


func _is_paid(run: int) -> void:
	_show("pleased")
	see(coins if coins != Vector3.INF else null)
	var s := 0 if _free_hand(0) else 1
	if coins != Vector3.INF and _free_hand(s):
		lean = Vector3(0.24, 0, 0)
		hands[s].go(_in_bowl.bind(s), 0.45, Vector3(0, 0.09, 0))
		close = Vector2(0.15, 0.15)
		if not await rest(0.5, run): return
		close[s] = 0.85
		if not await rest(0.12, run): return
		hands[s].go(_in_pocket.bind(s), 0.5, Vector3(0, 0.08, 0))
		if not await rest(0.5, run): return
		_hear("coin", hands[s].now.origin, 0.35)
	lean = Vector3(0.10, 0, 0)
	see(_customer)
	_show("delighted")
	nod(1.3)
	nodded.emit()
	if tray != Vector3.INF:                                              # there, it is yours
		for i in 2:
			if _free_hand(i):
				hands[i].go(_towards_it.bind(i, tray), 0.4, Vector3(0, 0.06, 0))
		close = Vector2(0.1, 0.1)
		lean = Vector3(0.22, 0, 0)
	gave.emit()
	if _todo:                                                            # and a station hangs up there, too
		return
	if not await rest(0.9, run): return
	lean = Vector3(0.05, 0, 0)
	_at_counter()
	await _is_glad(run)
	_dark()


## each in its own way
func _is_glad(_run_: int) -> void:
	pass


## too little: it looks into the bowl, and slowly shakes its head. Not cross at all
func _short(run: int) -> void:
	see(coins if coins != Vector3.INF else null)
	_show("unsure")
	var s := 1 if _free_hand(1) else 0
	if coins != Vector3.INF and _free_hand(s):
		hands[s].go(_towards_it.bind(s, coins, 0.06), 0.5, Vector3(0, 0.05, 0))
	if not await rest(0.6, run): return
	see(_customer)
	for i in 4:
		tilt = Vector3(-0.05, 0.30 * (1.0 if i % 2 else -1.0), 0)
		if not await rest(0.42, run): return
	tilt = Vector3.ZERO
	_at_counter()
	if not await rest(0.5, run): return
	_dark()


## something hopped back onto its shelf. That happens. Ahem
func _coughs(run: int) -> void:
	see(_customer)
	var s := 1 if _free_hand(1) else 0
	if _free_hand(s):
		hands[s].go(_before_face.bind(s), 0.30, Vector3(0, 0, -0.06))
		close[s] = 0.8
	if not await rest(0.35, run): return
	for i in 2:
		hiccup(1.0 - 0.3 * i)
		_hear("breath", puppet.joint("head"), 0.8)
		if not await rest(0.34, run): return
	see(tray if tray != Vector3.INF else null)
	if not await rest(0.6, run): return
	_at_counter()
	see(_customer)


func _before_face(s: int) -> Transform3D:
	var h := puppet.joint("head") + puppet.neck * (_lips + Vector3(Puppet.SIGN[s] * 0.07, -0.015, -0.11))
	return grip(s, h, Vector3(-Puppet.SIGN[s] * 0.8, 0.55, 0.1), Vector3(-Puppet.SIGN[s] * 0.1, 0.1, 1))


## a station hangs on its rope: hand over hand, until it stands
func _lets_down(run: int, id: String) -> void:
	var n := _node("rope_" + id)
	var what := n.global_position if n else home + Vector3(0, 2.2, 0)
	see(what)
	_pull = 0.0
	for s in 2:
		if _free_hand(s):
			hands[s].go(_on_rope.bind(s), 0.4)
	close = Vector2(0.9, 0.9)
	if not await rest(0.45, run): return
	for r in _lines:
		r.visible = true
	_lines_to = what
	_lines_for = id
	lowers.emit(id, PULLING)
	var t := 0.0
	var last := -1
	while t < PULLING:
		await get_tree().process_frame
		if not is_inside_tree(): return
		t += get_process_delta_time()
		_pull = minf(t / PULLING, 1.0) * PULLS
		if int(_pull) != last and _pull < PULLS:
			last = int(_pull)
			_hear("leather", hands[last % 2].now.origin, 0.5)
			nod(0.25)
	for r in _lines:
		r.visible = false
	_pull = 0.0
	down.emit(id)
	nod()
	_show("pleased")
	_at_counter()
	see(_customer)
	if not await rest(0.8, run): return
	_dark()


var _pull := 0.0
var _lines: Array[MeshInstance3D] = []      # the rope in its hands: up over the beam, down to its feet, along to the station, and down to it
var _lines_to := Vector3.ZERO
var _lines_for := ""


## how far the station on its rope has come down: 0 it hangs, 1 it stands
func how_far_down() -> float:
	return clampf(_pull / PULLS, 0.0, 1.0)


## one hand goes down with the rope while the other one reaches up for more
func _on_rope(s: int) -> Transform3D:
	var up := 0.5 + 0.5 * cos(PI * _pull + PI * s)
	return grip(s, _rope_at(lerpf(-0.22, 0.20, up)) + Vector3(Puppet.SIGN[s] * 0.045, 0, 0), Vector3(-Puppet.SIGN[s] * 0.75, 0.30, -0.6), Vector3(-Puppet.SIGN[s] * 0.6, 0.0, -0.8))


func _rope_at(high: float) -> Vector3:
	return Vector3(0.02, arm_root(0).y + high, -0.40)


func _hangs_rope() -> void:
	if _lines.is_empty() or not _lines[0].visible:
		return
	var beam := _node("beam_" + str(_lines_for))              # up over the beam, along under the roof, and down: never through whoever stands there
	var high := mine(beam.global_position if beam else _lines_to + Vector3.UP * 1.6)
	high.y = maxf(high.y, 2.5)
	var over := Vector3(0.02, high.y, -0.30)
	_span(_lines[0], _rope_at(0.24), over)
	_span(_lines[1], _rope_at(0.26), Vector3(0.05, 0.02, -0.36))
	_span(_lines[2], over, high)
	_span(_lines[3], high, mine(_lines_to))
	_lines[3].visible = beam == null                          # those with a beam of their own have their own ropes


# ------------------------------------------------------------ evening

func _shuts(run: int) -> void:
	see(null)
	_dark()
	for s in 2:
		if _free_hand(s):
			hangs(s)
	tilt = Vector3(0.24, 0, 0)                                           # one big yawn
	shrug = Vector2(0.05, 0.05)
	await rest(1.2, run)
	shrug = Vector2.ZERO
	tilt = Vector3.ZERO


func _opens(run: int) -> void:
	asleep = false
	breath = 1.0
	lean = Vector3.ZERO
	tilt = Vector3(0.15, 0, 0)
	shrug = Vector2(0.06, 0.06)
	await rest(0.8, run)
	shrug = Vector2.ZERO
	tilt = Vector3.ZERO
	_dark()


## on its feet, like a horse
func _sleeps(run: int) -> void:
	see(null)
	tilt = Vector3(-0.42, 0, 0.12)
	lean = Vector3(0.10, 0, 0)
	if not await rest(1.4, run): return
	asleep = true
	face.say("asleep")
	while closed:
		_hear("snore", puppet.joint("head"), 0.4)
		tilt.x = -0.36
		if not await rest(1.7, run): return
		tilt.x = -0.44
		if not await rest(2.1, run): return


# ------------------------------------------------------------ and all day long

## what it does when nobody buys; comes back when that is done once
func _habit(run: int) -> void:
	await rest(2.0, run)


## somebody comes in the middle of it: whatever it holds goes where it doesn't mind
func _drops_habit() -> void:
	arms_go = 0.0
	tilt = Vector3.ZERO
	shift = Vector3.ZERO


## looks here and there for a while. False: something else came in between
func _looks_about(secs: float, run: int) -> bool:
	var until := beat + secs
	while beat < until:
		var to := home + Basis(Vector3.UP, home_yaw) * Vector3(_luck.randf_range(-1.6, 1.6), _luck.randf_range(0.7, 1.8), -2.2)
		see(to)
		if not await rest(_luck.randf_range(1.0, 2.2), run): return false
	return true


## a few steps, and turns to `yaw_`
func _goes(to: Vector3, yaw_: float, run: int) -> bool:
	see(null)
	walk([to], yaw_)
	return await _arrived(run)


func _goes_home(run: int) -> bool:
	if Vector2(spot.x - home.x, spot.z - home.z).length() < 0.05:
		return true
	return await _goes(home, home_yaw, run)
