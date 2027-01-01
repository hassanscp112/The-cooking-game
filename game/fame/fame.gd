class_name Fame
extends Node3D
## How far the word about this cart has gone. Every meal somebody eats adds to it, a good one more, one that they asked for and a dish nobody has
## cooked here before even more. It only grows: a burnt soup costs nothing. Each level up brings more of those who walk far, see specials.gd.
## The host counts and tells everybody. One sees it on the slate (pantry/slate.gd), over the picture after every meal, and with all the slips
## on the key for the orders (FameBar).

signal rose(by: int)                         # everywhere, when the traveler shows its face
signal grew(level: int)                      # the same, with a new level

const STEPS := [0, 10, 28, 55, 90, 135, 190, 260, 350, 470]      # so much is needed for level 1, 2, 3 ... About a dozen meals make the third, a few days the eighth
const MORE := 150                            # and for each one after those
const EATEN := 1                             # somebody has eaten it
const LIKED := 2                             # either it was what they wanted, or it was delicious
const BOTH := 3
const TO_THE_LETTER := 4                     # one exact meal, and every food in it was right
const NEW := 3                               # on top: nobody had ever cooked this here
const LATE := 12.0                           # seconds: by then the face has been seen, or never will be

var kitchen: Kitchen
var points := 0                              # what is true
var shown := 0                               # what the slate and the bar say: the face comes first
var _due := {}                               # traveler -> [points for it, seconds it has waited]


# ------------------------------------------------------------ the rules

static func level_at(n: int) -> int:
	for i in range(STEPS.size() - 1, -1, -1):
		if n >= STEPS[i]:
			return i + 1 if i < STEPS.size() - 1 else STEPS.size() + (n - STEPS[-1]) / MORE
	return 1


## so much fame one has when this level begins
static func begins(level_: int) -> int:
	return STEPS[clampi(level_ - 1, 0, STEPS.size() - 1)] + MORE * maxi(level_ - STEPS.size(), 0)


## how far it is to the next one, 0 to 1
static func way(n: int) -> float:
	var l := level_at(n)
	return float(n - begins(l)) / float(begins(l + 1) - begins(l))


## what one meal adds, see Judge.judge
static func worth(v: Dictionary, new_dish := false) -> int:
	if v.is_empty() or v.get("eats", "") == "spits" or v.get("line", "") == "" and v.get("coins", 0) == 0:
		return 0
	var n := EATEN
	if v.get("asked", false) and v.get("good", false):
		n = TO_THE_LETTER if v.get("exact", false) else BOTH
	elif v.get("asked", false) or v.get("good", false):
		n = LIKED
	return n + (NEW if new_dish else 0)


## a cart from before there was fame: what its notebook remembers
static func from_book(pages: Array) -> int:
	var n := 0
	for p: Dictionary in pages:
		var ate := Meal.ate(p)
		n += NEW + BOTH * int(ate[0]) + LIKED * int(ate[1]) + EATEN * int(ate[2])
	return n


# ------------------------------------------------------------ in the kitchen

func _ready() -> void:
	var e := evening()
	if e:
		e.judged.connect(_on_judged)
		e.told.connect(_show)
	_tell.call_deferred()


func evening() -> Evening:
	return kitchen.get_node_or_null("Evening") as Evening


func level() -> int:
	return level_at(points)


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


func _process(dt: float) -> void:
	for n: int in _due.keys():                               # it went home without a face, or a friend joined in between
		_due[n][1] += dt
		if _due[n][1] > LATE:
			_show(n)


## only the host hears this
func _on_judged(n: int, _dish: Dictionary, v: Dictionary) -> void:
	var by := worth(v, evening().slips.get(n, {}).has("page"))
	if by > 0:
		_all(_earned, [n, points + by, by])


@rpc("authority", "reliable")
func _earned(n: int, all: int, by: int) -> void:
	points = all
	_due[n] = [by + (_due[n][0] if _due.has(n) else 0), 0.0]


## it has tasted, and one sees what it thinks
func _show(n: int) -> void:
	if not _due.has(n):
		return
	var by: int = _due[n][0]
	_due.erase(n)
	var was := level_at(shown)
	shown = points - _waiting()
	_tell()
	rose.emit(by)
	if level_at(shown) > was:
		_level_up(level_at(shown))


func _waiting() -> int:
	return _due.values().reduce(func(sum: int, d: Array) -> int: return sum + int(d[0]), 0)


func _level_up(to: int) -> void:
	var slate := kitchen.get_node_or_null("Slate") as Slate
	if slate:
		Sfx.play("page", slate.global_position, 0.8, 0.9)
	grew.emit(to)


## in chalk on the slate
func _tell() -> void:
	var slate := kitchen.get_node_or_null("Slate") as Slate
	if slate:
		slate.fame_is(level_at(shown), way(shown))


func _is(n: int) -> void:
	points = n
	shown = n
	_due.clear()
	_tell()


# ------------------------------------------------------------ the save, and friends who join

func keep() -> Dictionary:
	return {points = points}


func kept(w: Dictionary) -> void:
	_is(int(w.get("points", 0)))


## this cart never had any: a new one, or one from an older version of the game
func kept_nothing(cart: Dictionary) -> void:
	_is(from_book(cart.get("pages", [])))


func pack() -> Dictionary:
	return keep()


func unpack(w: Dictionary) -> void:
	kept(w)
