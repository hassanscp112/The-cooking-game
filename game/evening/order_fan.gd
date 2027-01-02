class_name OrderFan
extends Control
## All the slips in the rail before your eyes at once, from wherever you are, as they stand there from left to right.
## A key held, or tapped once to keep them there (Hud.orders); on a phone a button. Only those who still wait.
## In the village the list of what the camp runs out of comes with them, see stock/shopping_list.gd.

const TAP := 0.25                # seconds: shorter than this and they stay
const MOST := 5                  # in one row

var kitchen: Kitchen
var on := false
var _stays := false
var _since := 0.0
var _in := 0.0
var _cards := {}                 # traveler -> Paper
var _none := Label.new()
var list := ShoppingList.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_none.text = "No orders"
	Hud.edge(_none)
	_none.mouse_filter = MOUSE_FILTER_IGNORE
	_none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_none)
	add_child(list)


## the key goes down, or up
func key(down: bool) -> void:
	if down and on and _stays:
		shut()
	elif down:
		on = true
		_stays = false
		_since = 0.0
		Board.hear("page", 0.35)
	elif on and not _stays:
		_stays = _since < TAP
		on = _stays


func turn() -> void:
	if on:
		shut()
	else:
		key(true)
		_stays = true


func shut() -> void:
	on = false
	_stays = false


func evening() -> Evening:
	return kitchen.get_node_or_null("Evening") as Evening if kitchen else null


## who still waits, from left to right
func waiting() -> Array:
	var e := evening()
	if e == null:
		return []
	var out := e.slips.keys().filter(func(n: int) -> bool: return e.papers.has(n) and e.answer_of(n) == "" and not e.slips[n].has("eats"))
	out.sort_custom(func(a: int, b: int) -> bool: return Evening.SPOTS[e.slips[a].spot] < Evening.SPOTS[e.slips[b].spot])
	return out


func _process(dt: float) -> void:
	_since += dt
	_in = move_toward(_in, 1.0 if on else 0.0, dt / 0.13)
	visible = _in > 0.0
	var e := evening()
	if e:
		e.papers.spread = on
	if not visible or e == null:
		list.visible = false
		return
	var who := waiting()
	for n: int in _cards.keys():
		if n not in who:
			_cards[n].queue_free()
			_cards.erase(n)
	for n: int in who:
		if not _cards.has(n):
			var p := Paper.new()
			var s: Dictionary = e.slips[n]
			p.put(s.by, s.say, "", 1.0, e.remembers(n), s.get("draws", ""), s.get("side", -1), s.get("order", {}))
			p.rotation = 0.03 * sin(n * 2.7 + 1.0)
			add_child(p)
			_cards[n] = p
		_cards[n].sign_it(e.sign_of(n))
	_lay(who)
	list.kitchen = kitchen
	list.lay(size, 1.0 - pow(1.0 - _in, 3.0), dt)
	_none.visible = who.is_empty() and not list.visible
	if on and list.visible and kitchen.flat:
		kitchen.flat.done.list = true


## how far down the slips reach right now, for what hangs under them
func bottom() -> float:
	var low := _none.position.y + 44.0 if _none.visible else 0.0
	for p: Paper in _cards.values():
		low = maxf(low, p.position.y + p.size.y)
	return low


func _lay(who: Array) -> void:
	var come := 1.0 - pow(1.0 - _in, 3.0)
	_none.position = Vector2(0, lerpf(-60.0, 40.0, come))
	_none.size = Vector2(size.x, 40)
	var rows := 1 if who.size() <= MOST else 2
	var each := ceili(who.size() / float(rows))
	var gap := size.y * 0.014
	var k := minf(size.y * (0.28 if rows == 1 else 0.235) / Paper.SIZE.y, (size.x * 0.94 / maxi(each, 1) - gap) / Paper.SIZE.x)
	var one := Paper.SIZE * k
	for i in who.size():
		var row := i / each
		var many := mini(each, who.size() - row * each)
		var p: Paper = _cards[who[i]]
		p.size = one
		p.pivot_offset = one * 0.5
		var x := size.x * 0.5 + (i - row * each - many * 0.5) * (one.x + gap) + gap * 0.5
		p.position = Vector2(x, lerpf(-one.y * 1.2, gap * 1.6 + row * (one.y + gap), come) - (1.0 - come) * row * one.y)
