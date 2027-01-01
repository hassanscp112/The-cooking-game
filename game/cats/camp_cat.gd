class_name CampCat
extends CatSoul
## One of the cats round the camp. The host thinks for it: where it is warm, who has something to eat, where nobody treads on it.
## It is never in the way: nobody bumps into it, it jumps aside, and it sits where no cook has to stand.
##
## What it is up to (`plan`): "warm" by the fire, "guest" beside a traveler, "log" up on one, "cook" at somebody's legs, "water" watching it,
## "roam" having a look round, "nap" in its own corner, "hunt" something nobody else sees, "mother" back to her, "beg", "eat", "aside", "play",
## "dish" at their dish on the ground (catdish/), "bone" with a bone out of it

const EASY := 1.25               # how it walks when it has time, see Kitten.hurry
const BRISK := 1.65
const RUNS := 2.1
const NOTICES := 5.0             # metres: so far off it smells what a cook carries
const PATIENCE := {idle = Vector2(3, 8), sit = Vector2(8, 20), loaf = Vector2(14, 32), sleep = Vector2(50, 130), crouch = Vector2(1, 2)}      # seconds, before it does something else

var all: Cats                    # the others, and what they know together
var who: Dictionary              # what sort of cat it is, see Cats.WHO
var ways: CatWays
var plan := ""
var stays := 0.0                 # so many seconds more it stays where it is
var full := 0.0                  # and for so long it wants nothing to eat
var aloft := false               # up on a log
var _patience := 6.0
var _look_again := 0.0
var _scent := 0.0                # it has smelled something for so long
var _on := Callable()            # how it goes on when it has jumped down from a log
var _then := Callable()          # what it does when it is there
var _begs_of: Cook
var _crumb := 0                  # the number of the thing on the ground it goes for
var _owes := 0.0                 # seconds not thought about yet
var _frame := 0
var _eased := 1                  # it feels something in every such frame only: far away nobody notices
var _tilt := 0.0
var _bites_left := 0             # so hungry it is still, at the dish
var _due := 0.0                  # until the next bite
var _nothing := 0.0              # so long it has found nothing in there
var _bone: Node3D                # what it carries


func _init(what: Dictionary) -> void:
	who = what
	super(what.body, what.fur)
	voice = what.voice
	smells = 1.9


func _ready() -> void:
	super()
	kit.ground = _ground
	kit.thrifty()
	kit.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF       # its shade lies on the ground, see cats.gd
	_look_again = _luck.randf()
	_patience = _luck.randf_range(4.0, 14.0)


func _ground(p: Vector2) -> float:
	return maxf(Clearing.log_top(p, INF), Clearing.high(p)) if aloft else Clearing.high(p)


func _process(dt: float) -> void:
	_owes += dt
	_frame += 1
	if _frame % _eased:
		return
	_feel(_owes)
	_lies_on_slope(_owes)
	if _leads() and not kitchen.cooks.is_empty():
		_decide(_owes)
	_owes = 0.0


## how much of it one sees from here. `far` in metres
func seen(far: float, ahead: bool) -> void:
	visible = far < 26.0
	var looks := visible and ahead
	kit.every = 0 if not looks else 1 if far < 5.0 else 2 if far < 10.0 else 4
	_eased = 1 if looks and far < 5.0 else 3 if far < 10.0 else 8
	kit.face.visible = far < 14.0
	kit.face.set_process(looks and far < 14.0)


func _lies_on_slope(dt: float) -> void:
	var on := 0.0
	if not aloft and kit._hop.is_empty():
		var ahead := Vector2(-sin(kit.way), -cos(kit.way)) * 0.16
		on = clampf(atan2(Clearing.high(kit.at() + ahead) - Clearing.high(kit.at() - ahead), 0.32), -0.45, 0.45)
	_tilt = lerpf(_tilt, on, 1.0 - exp(-6.0 * dt))
	kit.rotation.x = _tilt


# ------------------------------------------------------------ the host: what it does

func _decide(dt: float) -> void:
	_bored += dt
	_busy = maxf(0.0, _busy - dt)
	full = maxf(0.0, full - dt)
	stays -= dt
	_look_again -= dt
	if plan == "dish" and not kit.walking() and kit.pose == "eat":
		_eats_on(dt)
	if kit._hop or _trodden() or _look_again > 0.0:
		return
	_look_again = 0.22
	if kit.walking():
		if plan == "dish":                                   # its last steps lead right up to the dish, where the net ends
			if all.dish() == null or not all.dish().has(self) or kit.path.size() > 2 and not ways.open(kit.path.slice(0, -2), kit.at()):
				if not _goes_dish():
					plan = ""
					_walk(kit.at(), "sit", kit.way, EASY)
			return
		if kit.path and not aloft and not ways.open(kit.path, kit.at()):      # something was put down in its way
			_walk(kit.path[-1], kit.wanted, kit.facing, kit.hurry)
		return
	for step: String in ["_on", "_then"]:
		var what: Callable = get(step)
		if what.is_valid():
			set(step, Callable())
			what.call()
			return
	if _busy > 0.0 or plan == "play":
		return
	if _food():
		return
	if kit.pose == "eat" and plan != "dish":                 # its dish was carried away under its nose
		sits_down()
		return
	if _bored > _patience:
		if stays > 0.0:
			_settles()
		else:
			_something_else()


## a foot comes this way: a few quick steps aside, or a leap
func _trodden() -> bool:
	if aloft or plan == "aside" and kit.walking():
		return false
	for f: Array in all.feet:
		var v: Vector2 = f[1]
		if v.length() < 0.5:
			continue
		var to: Vector2 = kit.at() - f[0]
		var on := to.dot(v.normalized())
		if on < -0.12 or on > f[2] or absf(to.dot(v.normalized().orthogonal())) > 0.30:
			continue
		var out := v.normalized().orthogonal() * (1.0 if to.dot(v.orthogonal()) > 0.0 else -1.0)
		for turn: float in [0.0, 0.7, -0.7, PI]:
			var p := kit.at() + out.rotated(turn) * _luck.randf_range(0.6, 0.85)
			if ways.clear(p) and ways.clear(kit.at().lerp(p, 0.5)) and not is_nan(_turned(p, kit.way, NAN)):
				_on = Callable()
				_then = Callable()
				if kit.pose == "idle":
					_go_to(p, "sit", 3.0, "aside", _turned(p, kit.way))
				else:                                        # it has no time to get up: one leap
					if kit.pose == "sleep":
						_tell(_says, ["mew", 1.15])
					plan = "aside"
					_tell(_say_jump, [p, 0.16, "sit", _turned(p, _towards(kit.at(), p)), kit.position, false, 1.7])
					_wait("sit")
				stays = _luck.randf_range(2.0, 6.0)
				return true
	return false


# ------------------------------------------------------------ something to eat

func _food() -> bool:
	if plan == "dish":
		if all.dish() and all.dish().has(self) and _bites_left > 0:
			return true
		plan = ""
	if plan == "bone":
		return true
	if plan == "eat":
		plan = ""
		var it := kitchen.thing(_crumb)
		if it and all.lies_about(it) and Vector2(it.global_position.x, it.global_position.z).distance_to(kit.at()) < 0.45:
			_tell(_eaten, [it.id, fond])
			full = _luck.randf_range(20.0, 45.0)
			stays = 12.0
			sits_down()
			return true
	if full > 0.0 or kit.pose == "sleep" and _luck.randf() < 0.9:
		_scent = 0.0
		return false
	var d := all.dish()
	if d and d.fresh > who.slow * 0.7 and _goes_dish():
		return true
	var it := all.crumb_for(self)                            # somebody has dropped something
	if it:
		_crumb = it.id
		var there := Vector2(it.global_position.x, it.global_position.z)
		var near := there + (kit.at() - there).limit_length(0.17 * who.long)
		if _go_to(near if ways.clear(near) else there, "idle", BRISK, "eat", _towards(near, there)):
			return true
	var c := _who_has_food()
	if plan == "beg":
		if c and c == _begs_of and _gap(c) > 2.6 and stays > 0.0:       # it comes along
			return _beg(c)
		if stays <= 0.0 or c == null and _bored > 4.0:       # nothing for me today
			plan = ""
			full = _luck.randf_range(35.0, 80.0)
			return false
		return true
	_scent = _scent + 0.22 if c else 0.0
	if _scent > who.slow and all.count("beg") < 2:
		return _beg(c)
	return false


## There is something in their dish: to a free place at it
func _goes_dish() -> bool:
	var s: Array = all.dish().free_side(self)
	if s.is_empty():
		return false
	var mid := Vector2(all.dish().global_position.x, all.dish().global_position.z)
	if not _go_to(s[1], "eat", RUNS if s[1].distance_to(kit.at()) > 1.2 else BRISK, "dish", _towards(s[0], mid), s[0]):
		return false
	_bites_left = _luck.randi_range(9, 14) if who.body == "kitten" else _luck.randi_range(16, 26)
	_due = _luck.randf_range(0.3, 0.7)
	_nothing = 0.0
	return true


func _eats_on(dt: float) -> void:
	_due -= dt
	var d := all.dish()
	if _due > 0.0:
		return
	_due = _luck.randf_range(0.55, 0.95)
	if d == null or not d.has(self):
		_bites_left = 0
	elif (_bites_left == 6 or d.bare_bones()) and d.bone(who.body == "kitten") and _carries_off(d.bone(who.body == "kitten")):
		return
	elif d.bite(self):
		_bites_left -= 1
		_nothing = 0.0
	else:
		_nothing += 0.6
		if _nothing > 1.5:
			_bites_left = 0
	if _bites_left <= 0:
		_has_eaten(d)


## Full. It says thank you to whoever put it there, or looks for a place close by where it can lie and look at them
func _has_eaten(d: CatDish) -> void:
	plan = ""
	full = _luck.randf_range(40.0, 90.0)
	_tell(_say_full, [d.giver if d and kitchen.cooks.has(d.giver) else fond])
	var c: Cook = kitchen.cooks.get(fond)
	if c and _gap(c) < 4.0 and all.stands(c) > 0.8 and all.count("cook") == 0 and _goes_cook():
		return
	var mid := kit.at()
	var p := _place(mid, 0.5, 2.0, func(q: Vector2) -> float: return absf(q.distance_to(mid) - 0.9))
	if not _rests(p, _towards(p, c.place if c else mid), "roam", 20.0, 60.0):
		_something_else()


## With a bone in its mouth it goes where it has peace, and gnaws at it until nothing is left
func _carries_off(it: Item) -> bool:
	var p := _place(kit.at(), 1.1, 3.0, func(q: Vector2) -> float: return _luck.randf())
	if p == Vector2.INF:
		return false
	var look := _turned(p, _luck.randf() * TAU, NAN)
	if is_nan(look) or not _go_to(p, "loaf", BRISK, "bone", look):
		return false
	_tell(_say_takes, [it.id])
	stays = 30.0
	_then = func() -> void:
		_tell(_say_gnaws, [6.5])
		_busy = 7.0
		_then = func() -> void:
			plan = ""
			full = _luck.randf_range(25.0, 50.0)
			stays = _luck.randf_range(15.0, 40.0)
			_wait("loaf")
	return true


func _who_has_food() -> Cook:
	var best: Cook = null
	var least := NOTICES
	for c: Cook in kitchen.cooks.values():
		if _gap(c) < least and c.hands.any(func(h: Hand) -> bool: return h.held != null and tasty(h.held)):
			least = _gap(c)
			best = c
	return best


func _gap(c: Cook) -> float:
	return c.place.distance_to(kit.at())


func _beg(c: Cook) -> bool:
	var ahead := Vector2(-sin(c.yaw), -cos(c.yaw))
	var spot := _place(c.place, 0.65, 2.0, func(p: Vector2) -> float:
		return absf(p.distance_to(c.place) - 0.95) * 1.5 - 0.6 * (p - c.place).normalized().dot(ahead), 0.26)
	if spot == Vector2.INF or not _go_to(spot, "sit", RUNS if spot.distance_to(kit.at()) > 1.5 else BRISK, "beg", _turned(spot, _towards(spot, c.place))):
		_scent = 0.0
		full = 10.0
		return false
	if _begs_of != c or stays <= 0.0:
		stays = _luck.randf_range(16.0, 30.0)
	_begs_of = c
	return true


# ------------------------------------------------------------ what it does with its day

## it has been like this long enough, but stays where it is
func _settles() -> void:
	var to := "sit"
	match kit.pose:
		"sit":
			to = "loaf" if _luck.randf() < 0.75 or not kit.knows("stare") else "sit"
			if to == "sit":
				_tell(_say_extra, ["stare"])
				_wait("sit")
				return
		"loaf": to = "sleep" if _luck.randf() < who.lazy * (1.6 if _dark() else 0.8) else "sit"
		"sleep": to = "sleep"
	_tell(_say_be, [to])
	_wait(to)


func _wait(like: String) -> void:
	_bored = 0.0
	var p: Vector2 = PATIENCE.get(like, PATIENCE.sit)
	_patience = _luck.randf_range(p.x, p.y)


func _dark() -> bool:
	return Day.hour < 6.2 or Day.hour > 20.5


func _something_else() -> void:
	_wait("idle")
	var dark := _dark()
	var likes: Dictionary = who.likes
	var w := {
		warm = 1.6 if dark else 0.8,
		log = 0.7,
		guest = 1.3 if all.guests() else 0.0,
		cook = 0.6 + (0.9 if kitchen.cooks.has(fond) else 0.0),
		water = 0.15 if dark else 0.6,
		roam = 0.35 if dark else 1.2,
		nap = 1.4 if dark else 0.4,
		hunt = 0.5,
		mother = 0.0,
	}
	for k: String in likes:
		w[k] = likes[k] * (w[k] if w[k] > 0.0 or k != "mother" else 1.0)
	if w.has(plan):
		w[plan] *= 0.12                                      # not the same again
	for turn in 4:
		var what := _draw(w)
		if what == "" or call("_goes_" + what):
			return
		w[what] = 0.0


func _draw(w: Dictionary) -> String:
	var sum := 0.0
	for k: String in w:
		sum += w[k]
	var at := _luck.randf() * sum
	for k: String in w:
		at -= w[k]
		if at <= 0.0 and w[k] > 0.0:
			return k
	return ""


func _goes_warm() -> bool:
	var fire := Cats.FIRE
	var p := _place(fire, 1.35, 2.15, func(q: Vector2) -> float: return absf(q.distance_to(fire) - 1.6))
	return _rests(p, _towards(p, fire) + _luck.randf_range(-0.5, 0.5), "warm", 45.0, 140.0)


func _goes_nap() -> bool:
	var p := _place(who.home, 0.0, 1.3, func(q: Vector2) -> float: return q.distance_to(who.home) * 0.5)
	if _rests(p, _luck.randf() * TAU, "nap", 80.0, 200.0):
		_then = func() -> void:
			_tell(_say_be, ["sleep"])
			_wait("sleep")
		return true
	return false


func _goes_guest() -> bool:
	var t := all.guest_for(self)
	if t == null:
		return false
	var at := Vector2(t.global_position.x, t.global_position.z)
	var fire := Cats.FIRE
	var p := _place(at, 0.42, 1.0, func(q: Vector2) -> float: return absf(q.distance_to(at) - 0.55) - 0.25 * (q - at).normalized().dot((fire - at).normalized()), 0.24)
	return _rests(p, _towards(p, at), "guest", 25.0, 70.0)


func _goes_cook() -> bool:
	var best: Cook = null
	for c: Cook in kitchen.cooks.values():
		if all.stands(c) > 2.0 and (best == null or _gap(c) - (4.0 if c.peer == fond else 0.0) < _gap(best) - (4.0 if best.peer == fond else 0.0)):
			best = c
	if best == null or _gap(best) > 10.0:
		return false
	var c := best
	var ahead := Vector2(-sin(c.yaw), -cos(c.yaw))
	var p := _place(c.place, 0.45, 1.1, func(q: Vector2) -> float: return absf(q.distance_to(c.place) - 0.55) - 0.35 * (q - c.place).normalized().dot(ahead), 0.0, true)
	if not _rests(p, _towards(p, c.place), "cook", 12.0, 26.0):
		return false
	_then = func() -> void:
		if is_instance_valid(c) and _gap(c) < 1.0 and all.stands(c) > 1.0:      # a friend may have left meanwhile
			_tell(_say_rubs, [c.peer])
	return true


func _goes_water() -> bool:
	var there: Vector2 = all.banks[_luck.randi() % all.banks.size()] if all.banks else Vector2.INF
	if there == Vector2.INF:
		return false
	var p := _place(there, 0.0, 0.8, func(_q: Vector2) -> float: return _luck.randf() * 0.2)
	return _rests(p, _towards(p, all.water_by(p)) if p != Vector2.INF else 0.0, "water", 20.0, 60.0)


func _goes_roam() -> bool:
	var mid := kit.at().lerp(who.home, 0.35)
	var p := _place(mid, 1.5, 6.5 * who.long, func(_q: Vector2) -> float: return _luck.randf())
	if not _rests(p, _luck.randf() * TAU, "roam", 6.0, 22.0, "idle"):
		return false
	if kit.knows("stare") and _luck.randf() < 0.5:
		_then = func() -> void: _tell(_say_extra, ["stare"])
	return true


func _goes_log() -> bool:
	var s := all.log_for(self)
	if s.is_empty() or not _go_to(s.from, "idle", EASY, "log", _towards(s.from, s.at)):
		return false
	stays = _luck.randf_range(40.0, 120.0)
	_then = func() -> void:
		if all.log_free(s, self):
			_tell(_say_jump, [s.at, 0.14, "sit", s.look, kit.position, true])
			_wait("sit")
		else:
			stays = 0.0
	return true


## it stares at a spot on the ground, and jumps on it
func _goes_hunt() -> bool:
	if aloft:
		return false
	var p := _place(kit.at(), 0.42 * who.long, 0.62 * who.long, func(_q: Vector2) -> float: return _luck.randf())
	if p == Vector2.INF or not ways.clear(kit.at().lerp(p, 0.5)):
		return false
	plan = "hunt"
	stays = 0.0
	_tell(_say_hunts, [p, kit.at()])
	_bored = 0.0
	_patience = _luck.randf_range(1.6, 3.0)
	_then = _leaps.bind(p, _patience)
	return true


func _leaps(p: Vector2, after: float) -> void:
	if _bored < after:
		_then = _leaps.bind(p, after)
		return
	_tell(_say_jump, [p, 0.16 * who.long, "idle", _turned(p, _towards(kit.at(), p)), kit.position, false])
	_then = sits_down
	stays = _luck.randf_range(3.0, 10.0)
	_wait("idle")


func _goes_mother() -> bool:
	var m: CampCat = all.mother(self)
	if m == null:
		return false
	var there := m.kit.goal()
	if there.distance_to(kit.goal()) < 1.1:
		return false
	var p := _place(there, 0.28, 0.9, func(q: Vector2) -> float: return q.distance_to(there))
	return _rests(p, _towards(p, there), "mother", 20.0, 60.0, "sit", BRISK)


## goes there and stays a while
func _rests(p: Vector2, look: float, what: String, least: float, most: float, like := "sit", speed := EASY) -> bool:
	if p == Vector2.INF:
		return false
	look = _turned(p, look, NAN)
	if is_nan(look) or not _go_to(p, like, speed, what, look):
		return false
	stays = _luck.randf_range(least, most) + p.distance_to(kit.at()) * 2.5
	return true


## how it has to turn at that place so that nothing of it lies in a log or a station, as near as can be to how it would like to look. `never`: what comes back when there is no such way
func _turned(p: Vector2, look: float, never := look) -> float:
	var far: Array = kit.breed.lies
	for by: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.1, -2.1, 2.6, -2.6, PI]:
		if ways.fits(p, look + by, far[0] * kit.size, far[1] * kit.size):
			return look + by
	return never


## it sits down here, or a few steps further if a part of it would be in a log or a station
func sits_down() -> void:
	var far: Array = kit.breed.lies
	if not aloft and not ways.fits(kit.at(), kit.way, far[0] * kit.size, far[1] * kit.size):
		var p := _place(kit.at(), 0.0, 0.9, func(q: Vector2) -> float: return q.distance_to(kit.at()), 0.2)
		if p != Vector2.INF and _walk(p, "sit", _turned(p, kit.way), EASY):
			return
	_tell(_say_be, ["sit"])


## the best place round there that is no other cat's
func _place(around: Vector2, least: float, most: float, cost: Callable, apart := CatWays.APART, in_lane := false) -> Vector2:
	var from := kit.at()
	return ways.place(around, least, most, func(p: Vector2) -> float:
		for o: CampCat in all.cats:
			if o != self and o.kit.goal().distance_to(p) < (0.24 if o.who.body == "kitten" or who.body == "kitten" else 0.42):
				return INF
		return cost.call(p) + 0.06 * p.distance_to(from) + _luck.randf() * 0.15, _luck, apart, in_lane)


static func _towards(from: Vector2, to: Vector2) -> float:
	return atan2(from.x - to.x, from.y - to.y)


## on its way with a new plan. False: there is no way
func _go_to(to: Vector2, then: String, speed: float, what: String, look: float, last := Vector2.INF) -> bool:
	if aloft:                                                # first down from the log
		var down := _place(kit.at(), 0.36, 0.75, func(p: Vector2) -> float: return p.distance_to(to) * 0.3, 0.2)
		if down == Vector2.INF or ways.way(down, to).is_empty():
			return false
		plan = what
		_tell(_say_jump, [down, 0.10, "idle", _towards(kit.at(), down), kit.position, false])
		_wait("idle")
		_on = _walk.bind(to, then, look, speed, last)
		return true
	if not _walk(to, then, look, speed, last):
		return false
	plan = what
	return true


## `last`: and from there one step further, to where the net of ways doesn't reach
func _walk(to: Vector2, then: String, look: float, speed: float, last := Vector2.INF) -> bool:
	var p := ways.way(kit.at(), to)
	if p.is_empty():
		if kit.walking():
			_tell(_say_go, [PackedVector2Array(), "sit", kit.way, 1.0, kit.position])
		return false
	if last != Vector2.INF:
		p.append(last)
	_tell(_say_go, [p, then, look, speed * who.quick, kit.position])
	_wait(then)
	return true


# ------------------------------------------------------------ what the host tells the others, besides cat_soul.gd

@rpc("authority", "reliable")
func _say_jump(to: Vector2, high: float, then: String, look: float, from: Vector3, up: bool, haste := 1.0) -> void:
	_catch_up(from, 0.10)
	aloft = up
	kit.hop(to, high, then, look, haste)
	_hear("rustle", kit.position, 0.25, 1.2)


## something it does once, before it sits down again
@rpc("authority", "reliable")
func _say_extra(clip: String) -> void:
	if kit.knows(clip):
		kit.extra = clip


## round a cook's legs
@rpc("authority", "reliable")
func _say_rubs(who_: int) -> void:
	var c: Cook = kitchen.cooks.get(who_)
	if c == null:
		return
	kit.facing = _towards(kit.at(), c.place)
	if kit.knows("headbutt"):
		kit.extra = "headbutt"
	_hear("trill", kit.mouth(), 0.5, 1.1)
	feel("happy", 4.0)
	_purr = maxf(_purr, 5.0)
	_look([c.get_instance_id(), "head"], 5.0)


## One bite out of the dish: of this thing so much is gone now, 0 to 1. 0: of what lies loose in there
@rpc("authority", "reliable")
func _say_bites(id: int, share: float) -> void:
	_chew = 0.55
	var it := kitchen.thing(id) if id else null
	feel("snubs" if it and _awful(it) and who.body != "peg" else "eats", 0.9)
	if it == null:
		return
	if share >= 0.999:
		_gone_in(it)
	elif Ware.can(it):
		Ware.bite_off(it, share)
	elif it.skin:                                            # from all sides
		if not it.has_meta("bitten"):
			it.set_meta("bitten", it.skin.basis)
		it.skin.basis = (it.get_meta("bitten") as Basis).scaled_local(Vector3.ONE * (1.0 - 0.55 * share))


@rpc("authority", "reliable")
func _say_laps() -> void:
	feel("eats", 0.9)
	for i in 2:                                              # a cat's tongue is quick
		create_tween().tween_callback(func() -> void: _hear("lap", kit.mouth(), 0.5, _luck.randf_range(0.92, 1.08))).set_delay(0.27 * i)


@rpc("authority", "reliable")
func _say_full(by: int) -> void:
	fond = by
	feel("happy", 5.0)
	_purr = maxf(_purr, 10.0)
	var c: Cook = kitchen.cooks.get(by)
	if c:
		_look([c.get_instance_id(), "head"], 5.0)
		if _luck.randf() < 0.5:
			_hear("trill", kit.mouth(), 0.5, 1.1)


## the bone goes with it, across its mouth
@rpc("authority", "reliable")
func _say_takes(id: int) -> void:
	var it := kitchen.thing(id)
	_lets_go()
	if it == null or it.skin == null:
		return
	_bone = it.skin
	it.remove_child(_bone)
	_bone.material_overlay = null
	kitchen.remove_item(id)
	kit.face.add_child(_bone)
	var box: AABB = _bone.get_aabb() if _bone is MeshInstance3D else AABB()
	var long: Vector3 = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][box.get_longest_axis_index()]
	var k := 1.0 / kit.size
	var b := Basis(Quaternion(long, Vector3.RIGHT)).scaled(Vector3.ONE * k)
	_bone.transform = Transform3D(b, Vector3(0, -0.022, 0.012) - b * box.get_center())
	feel("happy", 2.0)


@rpc("authority", "reliable")
func _say_gnaws(secs: float) -> void:
	_chew = secs
	feel("eats", secs)
	if is_instance_valid(_bone):
		var t := _bone.create_tween()
		t.tween_property(_bone, "scale", _bone.scale * 0.45, secs)
		t.tween_callback(_lets_go)


func _lets_go() -> void:
	if is_instance_valid(_bone):
		_bone.queue_free()
	_bone = null


@rpc("authority", "reliable")
func _say_hunts(at: Vector2, _from: Vector2) -> void:
	kit.facing = _towards(kit.at(), at)
	kit.be("crouch" if kit.knows("crouch") else "idle")
	feel("hunts", 3.5)
	_look([Vector3(at.x, Clearing.high(at) + 0.03, at.y), "spot"], 3.5)


@rpc("authority", "reliable")
func _says(what: String, pitch: float) -> void:
	_hear(what, kit.mouth(), 0.5, pitch)


# ------------------------------------------------------------ everybody: what it looks at

## who or what is near: a cook, a traveler, another cat, the fire, the water; or nothing at all
func _something() -> Array:
	var many := [[0, ""], [0, ""]]
	var me := kit.position
	if me.distance_to(Clearing.CAMP) < 3.2:
		for i in 3:
			many.append([Clearing.CAMP + Vector3.UP * _luck.randf_range(0.2, 0.8), "spot"])
	for c: Cook in kitchen.cooks.values():
		if c.head.distance_to(me) < 4.0:
			for i in 3:
				many.append([c.get_instance_id(), "head"])
			many.append([c.get_instance_id(), "hand"])
	for t: Node3D in all.guests():
		if t.global_position.distance_to(me) < 3.0:
			many.append([t.get_instance_id(), "traveler"])
			many.append([t.get_instance_id(), "traveler"])
	for o: CampCat in all.cats:
		if o != self and o.kit.position.distance_to(me) < 2.5:
			many.append([o.kit.get_instance_id(), "cat"])
	var water := all.water_by(kit.at())
	if water != Vector2.INF:
		for i in 4:
			many.append([Vector3(water.x, Clearing.high(water), water.y), "spot"])
	return many.pick_random()


# ------------------------------------------------------------ friends who come later

func pack() -> Array:
	return [kit.goal(), kit.facing, kit.wanted, fond, aloft]


func unpack(w: Array) -> void:
	aloft = w[4]
	fond = w[3]
	kit.put(w[0], w[1], w[2] if w[2] != "crouch" else "idle")


func starts(at: Vector2, look: float, like: String, up := false) -> void:
	aloft = up
	plan = "nap" if like == "sleep" else "warm"
	stays = _luck.randf_range(25.0, 60.0)
	kit.put(at, look, like)
	_wait(like)
