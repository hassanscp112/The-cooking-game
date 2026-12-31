extends "res://travelers/tests/whole_day.gd"
## Is it worth the walk? The stand-in cook of travelers/tests/whole_day.gd, but one of them goes shopping each day as soon as the shops are open:
##   godot --headless --fixed-fps 20 res://market/tests/days.tscn -- [the same numbers as there]
## WALK="30 34 45": seconds to run to the butcher, the grocer and the gear maker. EACH=8: seconds for each thing one buys. CUT=0: never today's cut
## It buys the cheapest things that are still missing with all there is, and today's cut first of all if somebody has enough for it.

const TO_CART := Vector2(0, -0.7)

var _went := 0                                             # on this day
var _away := 0.0
var _has := []
var _special := 0                                          # bowls that still have today's cut in them
var _bill := {}


func _process(dt: float) -> void:
	super(dt)
	if e == null or _pots.is_empty():
		return
	if _away > 0.0:
		_away -= dt
		if _away <= 0.0:
			k.my_cook().place = TO_CART
	var m: Market = k.get_node("Market")
	if _went == Day.number or m.hours("grocery") < 0.9:
		return
	_went = Day.number
	var ways := Array((OS.get_environment("WALK") if OS.has_environment("WALK") else "30 34 45").split(" ")).map(func(s: String) -> float: return float(s))
	var each := float(OS.get_environment("EACH")) if OS.has_environment("EACH") else 8.0
	var bought := []
	var shops := {}
	var cost := 0
	var c0 := e.coins
	var cut := Worth.cut_of(Day.number)
	if OS.get_environment("CUT") != "0" and e.coins >= int(Worth.ware(cut).price) + 4:
		cost += int(Worth.ware(cut).price)
		bought.append(cut)
		shops.butcher = true
		_special = 14                                      # a pot of six litres in bowls of 420 ml
	var list := Worth.for_sale().filter(func(id: String) -> bool: return not id in _has)
	list.sort_custom(func(a: String, b: String) -> bool: return Worth.WARES[a].price < Worth.WARES[b].price)
	for id: String in list:
		if cost + int(Worth.WARES[id].price) > e.coins:
			break
		cost += int(Worth.WARES[id].price)
		_has.append(id)
		bought.append(id)
		shops[Worth.WARES[id].shop] = true
	if bought.is_empty():
		print("MARKET day %d: %d coins, nothing to buy with that" % [Day.number, c0])
		return
	var far := 0.0
	for s: String in shops:
		far = maxf(far, ways[["butcher", "grocery", "gear"].find(s)])
	_away = far * 2.0 + each * bought.size() + 6.0 * (shops.size() - 1)
	_pots[0].busy = maxf(_pots[0].busy, 0.0) + _away
	e.coins -= cost
	var st: Stall = m.stalls.butcher
	k.my_cook().place = st.centre
	print("MARKET day %d, %.1f o'clock: %d coins, spends %d, away for %d s, %d of %d things. %s" % [Day.number, Day.hour, c0, cost, _away, _has.size(), Worth.for_sale().size(), " ".join(bought)])


func _serve(n: int) -> void:
	super(n)
	if _special > 0:
		_special -= 1
		var b: Brew = l.brews[_id - 1]
		b.melted["~cut"] = b.amount() * 0.001
