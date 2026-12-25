class_name Evening
extends Node3D
## One day at the cart: who comes when, what they wish for, what they say to it and what they pay. The host decides and tells everybody,
## each device plays it by itself. A piece of the kitchen, see PARTS in core/kitchen.gd.
##
## Travelers (Guests) ask, on the host:       meant_for(n, bowl)   judge(n, bowl) -> {face, eats, coins, line}
## and on every device, when the hand opens:  slip_place(n)  paper_of(n)  lay_slip(n)      coins_place(n)  coins_in(n)  lay_coins(n)
## If nobody calls lay_slip or lay_coins, the slip lies there when they sit, and the coins when the bowl is back.

signal judged(n: int, dish: Dictionary, verdict: Dictionary)      # only on the host
signal paid(coins: int)                                           # they are in the jar; everywhere

const SPOTS := [-0.05, 0.30, -0.40, 0.65, -0.75]                  # where slips stand on the counter, the best place first
const SLIP_Z := 0.62
const BESIDE := 0.34                                              # a bowl this near to a slip is meant for whoever wrote it
const JAR := Vector3(-0.97, Kitchen.TOP, 0.59)
const AFTER := {tea = "And now a glass of tea.", food = "And now something to eat."}
const NOT_BY_THEMSELVES := ["free", "leaving", "away"]

var kitchen: Kitchen
var on := false                                                   # wishes, judging, pay. Off in other parts' tests: there everybody eats anything
var open := false                                                 # travelers come by the clock. Only in the real game
var slips := {}                                                   # traveler -> {say, by, spot, line}, and on the host also id, want, no, verdict
var coins := 0                                                    # in the jar
var today := {meals = 0, coins = 0}
var last := ""                                                    # what the door had last time, by its key
var recent: Array[String] = []                                    # wishes somebody had not long ago
var papers := Papers.new()
var purse := Purse.new()
var _due := PackedFloat32Array()                                  # the hours at which somebody still comes today
var _due_for := [-1, 0]                                           # day and cooks this was made for
var _seen := {}                                                   # travelers whose words we listen to
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	_luck.randomize()
	papers.kitchen = kitchen
	papers.evening = self
	add_child(papers)
	purse.kitchen = kitchen
	purse.at = JAR
	add_child(purse)
	var day := kitchen.get_node_or_null("Day")
	if day:
		day.dawned.connect(_on_dawn)


func guests() -> Guests:
	return kitchen.get_node_or_null("Guests")


func traveler(n: int) -> Traveler:
	var g := guests()
	return g.who.get(n) if g else null


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


func _process(_dt: float) -> void:
	var g := guests()
	if g == null:
		return
	if kitchen.host():
		_arrivals(g)
		for n: int in g.who if on else {}:
			if not slips.has(n):
				_wishes(n, g.who[n].kind)
	for n: int in g.who:
		var t: Traveler = g.who[n]
		if not _seen.has(n):
			_seen[n] = {slip = false, coins = false}
			t.thinks.connect(func(_f: String) -> void: _says(n))
		var s: Dictionary = _seen[n]
		if g._meals.has(n):                                  # where its bowl goes in the end. Bread leaves nothing: then beside the slip
			if g._meals[n].has("back"):
				s.back = g._meals[n].back
			elif t.state in ["taking", "at_counter"]:
				s.erase("back")
		if t.state == "waiting" and slips.has(n):
			if not s.slip:
				lay_slip(n)
			elif kitchen.host() and slips[n].has("verdict") and not t._holding:
				_next_wish(n, s.coins)
		if t.state in NOT_BY_THEMSELVES and not s.coins:
			lay_coins(n)
	for n: int in _seen.keys():
		if not g.who.has(n):
			_over(n)


# ------------------------------------------------------------ who comes when

## The day's travelers, spread over the hours in which one comes. The same for the same day and as many cooks
static func hours_for(day: int, cooks: int) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([day, cooks])
	var n := Worth.cooks(cooks, Worth.A_DAY)
	var out := PackedFloat32Array()
	var left := n
	for i in Worth.COME.size():
		var c: Array = Worth.COME[i]
		var some := left if i == Worth.COME.size() - 1 else int(round(n * float(c[2])))
		left -= some
		for k in some:                                       # each in its own part of that time, so that nobody comes in a crowd by accident
			out.append(lerpf(c[0], c[1], (k + r.randf_range(0.15, 0.85)) / some))
	if day == 1 and out:
		out[0] = Worth.FIRST_DAY
	out.sort()
	return out


func _arrivals(g: Guests) -> void:
	if g.coming:                                             # from now on the clock says who comes
		g.coming = false
		open = true
		on = true
	if not open:
		return
	if _due_for != [Day.number, kitchen.cooks.size()]:
		_due_for = [Day.number, kitchen.cooks.size()]
		_due = PackedFloat32Array()
		for h in hours_for(Day.number, kitchen.cooks.size()):
			if h >= Day.hour - 0.05:
				_due.append(h)
	if _due.is_empty() or Day.hour < _due[0] or Day.hour < 5.0:
		return
	var here := 0
	for t: Traveler in g.who.values():
		here += int(t.state not in NOT_BY_THEMSELVES)
	if here < Worth.cooks(kitchen.cooks.size(), Worth.AT_ONCE) and g.free_seat() >= 0 and _free_spot() >= 0:
		_due.remove_at(0)
		g.call_one()


# ------------------------------------------------------------ what they wish for

## what can be cooked here, and out of what
func can() -> Dictionary:
	var makes := ["soup"]
	for p in Plugs.all():
		if p.get("makes") and kitchen.get_node_or_null(str(p.get("title"))):
			for m: String in p.makes:
				if m not in makes:
					makes.append(m)
	var foods := {}
	var pantry := kitchen.get_node_or_null("Pantry")
	if pantry:
		for c: Pantry.Crate in pantry.crates:
			foods[Larder.SAME.get(c.kind, c.kind)] = true
	for it in kitchen.items:
		if Foods.has(it.kind) or Larder.SAME.has(it.kind):
			foods[Larder.SAME.get(it.kind, it.kind)] = true
	return {makes = makes, foods = foods.keys(), day = Day.number, book = [], last = last, recent = recent}


func _wishes(n: int, kind: String) -> void:
	var w := Wishes.pick(kind, can(), _luck)
	recent.append(w.id)
	if recent.size() > 14:
		recent.pop_front()
	var spot := maxi(_free_spot(), 0)
	w.by = kind
	w.spot = spot
	w.line = ""
	slips[n] = w
	_all(_slip, [n, w.say, kind, spot])


## in the middle first, but not where a bowl or a jug is in the way
func _free_spot() -> int:
	var best := -1
	var least := INF
	for i in SPOTS.size():
		if slips.values().any(func(s: Dictionary) -> bool: return s.spot == i):
			continue
		var cost := i * 0.5
		for it in kitchen.items:
			var p := it.global_position
			if p.y > 0.9 and absf(p.x - SPOTS[i]) < 0.10 + it.wide() and absf(p.z - SLIP_Z) < 0.07 + it.wide():
				cost += 10.0
		if cost < least:
			least = cost
			best = i
	return best


@rpc("authority", "reliable")
func _slip(n: int, say: String, by: String, spot: int) -> void:
	if not slips.has(n):
		slips[n] = {}
	slips[n].merge({say = say, by = by, spot = clampi(spot, 0, SPOTS.size() - 1), line = ""}, true)


## its written side looks at the cooks, each a little askew
func slip_place(n: int) -> Transform3D:
	var i: int = slips.get(n, {}).get("spot", 0)
	var askew := 0.16 * sin(n * 2.7 + i)
	return Transform3D(Basis(Vector3.UP, askew + SPOTS[i] * 0.22), Vector3(SPOTS[i], Kitchen.TOP + 0.001, SLIP_Z))


func paper_of(n: int) -> MeshInstance3D:
	return papers.paper(n)


func lay_slip(n: int) -> void:
	if slips.has(n) and _seen.has(n) and not _seen[n].slip:
		_seen[n].slip = true
		papers.lay(n, slip_place(n))


# ------------------------------------------------------------ what they say to it

## may this traveler take that bowl? The one beside its own slip, or one that stands beside nobody's
func meant_for(n: int, bowl: Item) -> bool:
	if not on:
		return true
	var best := -1
	var least := BESIDE
	for m: int in slips:
		if not _seen.get(m, {}).get("slip", false) or slips[m].has("verdict"):
			continue
		var d := Vector2(bowl.global_position.x - SPOTS[slips[m].spot], bowl.global_position.z - SLIP_Z).length()
		if d < least:
			least = d
			best = m
	return best < 0 or best == n


## It has the bowl, or whatever it is: once, on the host. Empty: nobody judges here, look at the food yourself
func judge(n: int, bowl: Item) -> Dictionary:
	if not on:
		return {}
	if not slips.has(n):
		_wishes(n, traveler(n).kind if traveler(n) else "")
	var s: Dictionary = slips[n]
	var dish := Dish.of(kitchen, bowl)
	var v := Judge.judge(dish, s, s.by, last)
	s.verdict = v
	if dish and s.by == "door" and v.eats != "spits":
		last = Meal.key(dish)
	_all(_verdict, [n, v.line, v.coins, v.face, v.eats])
	judged.emit(n, dish, v)
	return v


@rpc("authority", "reliable")
func _verdict(n: int, line: String, pays: int, face: String, eats: String) -> void:
	if slips.has(n):
		slips[n].line = line
		slips[n].pays = pays
		slips[n].face = face
		slips[n].eats = eats
	today.meals += 1


## It waits again after an answer. Either somebody took the bowl out of its hands: the old wish still stands. Or it has eaten and paid
## and stays for one more thing: then that is on its slip now
func _next_wish(n: int, has_paid: bool) -> void:
	var s: Dictionary = slips[n]
	var say: String = s.say
	if has_paid:
		var t := traveler(n)
		var tea: bool = "tea" in can().makes and not (t and "glass" in t.had)
		s.want = {what = ["tea"]} if tea else {}
		s.erase("no")
		say = AFTER.tea if tea else AFTER.food
	s.erase("verdict")
	_all(_once_more, [n, say, int(s.get("dish", 0)) + int(has_paid)])


@rpc("authority", "reliable")
func _once_more(n: int, say: String, dish: int) -> void:
	if not slips.has(n):
		return
	if _seen.has(n):
		if dish != slips[n].get("dish", 0) and not _seen[n].coins:      # this device is a little behind: first the coins of the last one
			lay_coins(n)
		_seen[n].erase("said")
		_seen[n].coins = false
	for k in ["pays", "face", "eats"]:
		slips[n].erase(k)
	slips[n].merge({line = "", say = say, dish = dish}, true)
	papers._write(n)


## every dish has its own coins
func heap_of(n: int) -> int:
	return n * 10 + int(slips.get(n, {}).get("dish", 0))


## the face shows it first, then the line writes itself
func _says(n: int) -> void:
	if slips.get(n, {}).get("line", "") and not _seen[n].has("said"):
		_seen[n].said = true
		papers.answer(n)


# ------------------------------------------------------------ what they pay

func coins_in(n: int) -> int:
	return slips.get(n, {}).get("pays", 0)


## beside the empty bowl, on whichever side nothing stands
func coins_place(n: int) -> Vector3:
	var x: float = _seen.get(n, {}).get("back", SPOTS[slips.get(n, {}).get("spot", 0)])
	var best := Vector3(x, Kitchen.TOP, 0.47)
	var least := INF
	for o: Vector2 in [Vector2(0.17, 0.02), Vector2(-0.17, 0.02), Vector2(0.14, -0.13), Vector2(-0.14, -0.13), Vector2(0.27, 0.0), Vector2(-0.27, 0.0)]:
		var p := Vector3(clampf(x + o.x, -1.5, 1.5), Kitchen.TOP, 0.47 + o.y)
		var cost := o.length() + (3.0 if Vector2(p.x - JAR.x, p.z - JAR.z).length() < 0.17 else 0.0)
		for it in kitchen.items:
			var q := it.global_position
			if q.y > 0.9 and it.holders.is_empty() and Vector2(q.x - p.x, q.z - p.z).length() < 0.055 + it.wide():
				cost += 1.0
		for id: int in purse.heaps:
			cost += 1.0 if p.distance_to(purse.heaps[id][0]) < 0.11 else 0.0
		if cost < least:
			least = cost
			best = p
	return best


func lay_coins(n: int) -> void:
	if not _seen.has(n) or _seen[n].coins:
		return
	_seen[n].coins = true
	if coins_in(n) > 0 and not _taken.has(heap_of(n)):
		purse.lay(heap_of(n), coins_place(n), coins_in(n))


var _taken := {}                                                  # heaps that are in the jar already, though some device hasn't seen them yet


## a cook's hand went over the counter: this heap and what lay on the way
func sweep(id: int) -> void:
	if not purse.heaps.has(id):
		return
	var ids := purse.along(id)
	if kitchen.host():
		_in_with(ids)
	elif kitchen.linked():
		_ask_sweep.rpc_id(1, ids)


@rpc("any_peer", "reliable")
func _ask_sweep(ids: PackedInt32Array) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_in_with(ids)


func _in_with(ids: PackedInt32Array) -> void:
	var good := PackedInt32Array()
	var n := 0
	for id in ids:
		var n_ := id / 10                                    # a friend may see coins that this device hasn't come to yet
		var worth: int = purse.heaps[id][1] if purse.heaps.has(id) else coins_in(n_) if slips.has(n_) and heap_of(n_) == id and not _seen.get(n_, {}).get("coins", true) else 0
		if worth > 0 and not _taken.has(id):
			good.append(id)
			n += worth
	if n > 0:
		_all(_into_jar, [good, coins + n, n])


@rpc("authority", "reliable")
func _into_jar(ids: PackedInt32Array, all: int, more: int) -> void:
	for id in ids:
		_taken[id] = true
	coins = all
	today.coins += more
	purse.sweep(ids, all)
	paid.emit(more)


# ------------------------------------------------------------ it goes, the day goes

func _over(n: int) -> void:
	if not _seen[n].coins:
		lay_coins(n)
	_seen.erase(n)
	slips.erase(n)
	papers.take_away(n)


## a new morning: what lay about is in the jar, and the slate is clean
func _on_dawn(_number: int) -> void:
	if kitchen.host() and purse.heaps:
		_in_with(PackedInt32Array(purse.heaps.keys()))
	today = {meals = 0, coins = 0}


# ------------------------------------------------------------ for the kitchen

func pack() -> Dictionary:
	var out := []
	for n: int in slips:
		var s: Dictionary = slips[n]
		var here: Dictionary = _seen.get(n, {})
		out.append([n, s.say, s.by, s.spot, s.get("line", ""), s.get("pays", 0), s.get("face", ""), s.get("eats", ""), here.get("slip", false), here.has("said"), here.get("coins", false), s.get("dish", 0), here.get("back", INF)])
	return {slips = out, heaps = purse.heaps.duplicate(true), coins = coins, today = today.duplicate(), taken = _taken.keys()}


func unpack(w: Dictionary) -> void:
	papers.clear()
	purse.clear()
	slips.clear()
	_seen.clear()
	_taken.clear()
	for id: int in w.taken:
		_taken[id] = true
	coins = w.coins
	purse.tell(coins)
	for id: int in w.heaps:
		purse.lay(id, w.heaps[id][0], w.heaps[id][1])
	for s: Array in w.slips:
		_slip(s[0], s[1], s[2], s[3])
		slips[s[0]].dish = s[11]
		if s[7]:
			_verdict(s[0], s[4], s[5], s[6], s[7])
	today = w.today                                          # the answers above have been counted already
	_after.call_deferred(w.slips)                            # the travelers are there after all pieces are unpacked


func _after(list: Array) -> void:
	for s: Array in list:
		var n: int = s[0]
		var t := traveler(n)
		if t == null:                                        # only its back is left to see: no slip for that
			slips.erase(n)
			continue
		if not _seen.has(n):
			_seen[n] = {slip = false, coins = s[10]}
			if s[12] != INF:
				_seen[n].back = s[12]
			t.thinks.connect(func(_f: String) -> void: _says(n))
		if s[8]:
			lay_slip(n)
		if s[9]:
			_seen[n].said = true
