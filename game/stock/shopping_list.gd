class_name ShoppingList
extends Control
## What the camp runs out of, on a piece of paper: it comes with the orders (Tab, see evening/order_fan.gd) while you are in a place with shops, and has only
## what one gets there. An open ring: still to get. Filled and pale: there is enough of it in a basket. Only on a journey, elsewhere nothing runs out.

const LOW := 0.34                # less than this part of a full crate, jar or sack: it is on the list
const MOST := 10                 # lines. What is emptiest wins
const AGAIN := 0.4               # seconds until it looks again
const SHOPS := ["grocery", "butcher", "trader"]              # in this order, a thin line between them
const INK := Paper.INK
const HAND := "other"

static var _paper: Texture2D

var kitchen: Kitchen
var lines := []                  # {id, word, shop, have}
var _look := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	if _paper == null:
		_paper = load(Paper.DIR + "paper.png")


## the shops where you are now: those of the village when you are nearer to them than to your cart, or the trader's, while you stand at it
static func shops(k: Kitchen) -> Array:
	var m := k.get_node_or_null("Market") as Market if k else null
	var c := k.my_cook() if k else null
	if m == null or c == null or not Stock.counts:
		return []
	return m.stalls.values().filter(func(s: Stall) -> bool: return s.is_in(c) if s.by_cart else s.centre.distance_to(c.place) < c.place.length())


## what runs out at the camp and can be had here
static func needs(k: Kitchen) -> Array:
	var here := shops(k)
	if here.is_empty() or not k.has_node("Stock"):
		return []
	var m := k.get_node("Market") as Market
	var st := Stock.at(k)
	var out := []
	for id: String in Worth.WARES:
		if Worth.ware(id).has("gift") or not here.any(func(s: Stall) -> bool: return s.sells(id)) or not m.has(id):
			continue
		var all := st.most(id)
		var part := st.has(id) / all if all > 0.0 else 1.0
		if part < LOW:
			out.append({id = id, word = Names.said(id), shop = "butcher" if Worth.meat(id) else Worth.ware(id).shop, have = carried(k, id) >= Worth.pieces(id), part = part})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.part < b.part)
	out = out.slice(0, MOST)
	var at := out.map(func(l: Dictionary) -> String: return l.id)      # as they come, the emptiest first
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x := SHOPS.find(a.shop)
		var y := SHOPS.find(b.shop)
		return x < y if x != y else at.find(a.id) < at.find(b.id))
	return out


## so many are in the baskets of all cooks, in a hand or on a shop's tray, paid or not
static func carried(k: Kitchen, id: String) -> int:
	var kinds := ["ware_" + id, Market.own_kind(id)]
	var n := 0
	for it in k.items:
		if it is Trug:
			n += it.things.filter(func(e: Dictionary) -> bool: return e.kind in kinds).size()
		elif it.kind == kinds[0] or it.kind == kinds[1] and (it.kind.begins_with(Stock.BAG) or it.holders and it.holders[0].cook.place.length() > 15.0):
			n += 1
	return n


## `come`: how much of it is there, 0 to 1. `room`: the picture
func lay(room: Vector2, come: float, dt: float) -> void:
	_look -= dt
	if _look <= 0.0 or not visible:
		_look = AGAIN
		var now := needs(kitchen)
		if now.map(_short) != lines.map(_short):
			lines = now
			queue_redraw()
	visible = come > 0.0 and not shops(kitchen).is_empty()
	var h := room.y
	size = Vector2(h * 0.34, h * (0.085 + 0.052 * maxi(1, lines.size())))
	pivot_offset = size * 0.5
	rotation = -0.035
	position = Vector2(lerpf(-size.x * 1.3, h * 0.045, come), maxf(h * 0.33, h * 0.62 - size.y * 0.5))


static func _short(l: Dictionary) -> Array:
	return [l.id, l.have]


func _draw() -> void:
	var s := size.x / 100.0
	draw_set_transform(Vector2(size.x, 0), PI * 0.5)         # the slips' paper, upright
	draw_texture_rect(_paper, Rect2(0, 0, size.y, size.x), false)
	draw_set_transform(Vector2.ZERO)
	var f := Paper.hand_of(HAND)
	var n := int(12.5 * s)
	if lines.is_empty():
		draw_string(f, Vector2(0, size.y * 0.5 + n * 0.3), "Enough of all", HORIZONTAL_ALIGNMENT_CENTER, size.x, n, INK)
		return
	var step := (size.y - 24.0 * s) / lines.size()
	var y := 12.0 * s + step * 0.5
	for i in lines.size():
		var l: Dictionary = lines[i]
		var a := 0.42 if l.have else 1.0
		var at := Vector2(15.0 * s, y)
		if i and l.shop != lines[i - 1].shop:
			draw_line(Vector2(10.0 * s, y - step * 0.5), Vector2(88.0 * s, y - step * 0.5 - s), Color(INK, 0.55), 0.9 * s, true)
		if l.have:
			draw_circle(at, 3.4 * s, Color(INK, a), true, -1.0, true)
		else:
			draw_arc(at, 3.0 * s, 0, TAU, 20, INK, 1.2 * s, true)
		draw_string(f, Vector2(25.0 * s, y + n * 0.32), l.word, HORIZONTAL_ALIGNMENT_LEFT, size.x - 30.0 * s, n, Color(INK, a))
		y += step
