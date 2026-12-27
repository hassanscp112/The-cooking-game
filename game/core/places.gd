class_name Places
## The plan of the whole camp kitchen: where every station stands, so that they form one kitchen and nobody has to look for room.
## Hassan: "when creating the new cooking apparatuses, properly place them around the cart".
##
## x runs along the cart, z from the stream (minus) over the cart to the fire and the road (plus). You cook looking to +z, so +x is at your left.
## Who belongs together stands together:
##   in the middle   the cart: boards, pots, pan and burgers side by side, tea at your right end
##   behind you      nothing at all, only the way to the stream
##   at your left    one bow of stations: mortar, butcher's block, flour table, tannour, oven, and the split wood they burn
##   at your right   another bow: rice and dolma, the pantry, the big pot and the spit, and behind them the horse
##   before the cart the manqal, at the left between counter and fire: a straight way from the butcher's block, and you look over the coals to the fire
##   at the fire     the hanging pot, the fish at your left, the roast at your right
##   by the road     the chopping block, the gifts, the shawarma tower, the travelers' horses
##
## Hassan, after playing 0.11: "The cart place is too crowded, i need space to move and traverse between the cooking stations.
## Also make them intuitive, i dont want to leave the cart and go to another station then i have to go around". So:
##   - the ground behind the counter stays empty. Nothing new goes there
##   - every table's own -z, where you work, lies on the side you come from: a straight line from the counter ends where you stand
##   - both ends of the cart are 2 m wide, so that a friend passes behind somebody who works
## A station that isn't bought yet is not there at all, and nothing else moves when it comes.
## Players may put a station somewhere else, see moves/. TABLES and GROUND are where everything stands in the beginning; where it stands now say line(),
## ground(), at(), stand() and on_table(), so ask those and never the lists themselves.
## tests/places.tscn measures all of this. The same numbers stand in `stations` in tools/art/place/layout.json, where the ground is made level for them.

## tables: middle, turned by (radians round Y). All are 1.44 x 0.72 m, see table.gd. Each table's own -z is the side you stand at, see stand().
## Mortar and rice, where one works for long, are turned so far towards the fire that it stays at the edge of your picture.
## A table of another size says half of it after that, and one that may touch another says which
const TABLES := {
	back_left = [Vector2(4.40, -2.60), 10.0 * PI / 180.0],                      # mortar and cold food, its crates at the outer end
	block = [Vector2(4.64, -0.96), 88.0 * PI / 180.0, Vector2(0.32, 0.34), "end_left"],     # the butcher's block, right at the end of the flour table
	end_left = [Vector2(4.90, 0.48), PI / 2],                                   # flour, dough and noodles
	back_right = [Vector2(-4.92, -2.55), -17.0 * PI / 180.0],                   # rice and dolma, with the clay stove at its outer end
	end_right = [Vector2(-4.62, -0.34), -PI / 2],                               # the pantry
}

## what stands on the ground: at (x, z), turned by degrees, and how much room it takes: "round" is a radius, "half" the half sizes of a box before
## it is turned, moved by "off". "cook" is where one stands to work at it, "helper" where a second one does
const GROUND := {
	stove = {at = Vector2(-6.047, -2.832), turn = -17.0, round = 0.32, cook = Vector2(-5.82, -3.58)},      # goes with back_right: 1.16 m from its middle
	tray_step = {at = Vector2(-3.936, -2.280), turn = -17.0, round = 0.25, cook = Vector2(-3.72, -3.00)},                 # the big tray, at the other end of the rice table
	tannour = {at = Vector2(4.92, 2.08), turn = -94.6, round = 0.38, cook = Vector2(4.18, 2.03)},
	lamp = {at = Vector2(5.70, 2.08), turn = 52.0, round = 0.10, cook = Vector2(6.22, 1.83)},      # a lantern on a post for both of them, see stations/stations.gd
	oven = {at = Vector2(4.95, 3.55), turn = -68.0, half = Vector2(0.73, 1.12), off = Vector2(0.0, -0.43), cook = Vector2(3.80, 4.01)},
	split_wood = {at = Vector2(5.32, 4.78), turn = 27.0, half = Vector2(0.45, 0.26), cook = Vector2(4.62, 5.08)},
	tower = {at = Vector2(5.00, 6.10), turn = 75.5, half = Vector2(0.35, 0.30), cook = Vector2(4.30, 5.92)},      # upright shawarma, its closed back to the bushes
	manqal = {at = Vector2(2.40, 2.60), turn = -25.0, half = Vector2(0.99, 0.25), low = true, cook = Vector2(2.67, 2.01), helper = Vector2(3.08, 2.20)},      # its board for bread and sumac at the cook's right, next to the counter. low: one looks over it, 0.92 m at its highest
	big_pot = {at = Vector2(-3.42, 2.52), turn = 195.0, round = 0.63, cook = Vector2(-4.27, 2.04)},               # the pot between you and the fire; the mouth of its own fire looks to the cart
	spit = {at = Vector2(-4.45, 4.65), turn = 127.0, half = Vector2(1.20, 0.45), cook = Vector2(-5.13, 5.16), helper = Vector2(-5.45, 3.33)},      # whole animals and lying shawarma. The wheel is at its own +x end
	animal_bench = {at = Vector2(-6.15, 4.85), turn = 127.0, half = Vector2(0.66, 0.26), cook = Vector2(-5.62, 4.46)},      # the raw animal lies on it, behind whoever turns the spit
	animal_cart = {at = Vector2(-7.30, 3.45), turn = 100.0, half = Vector2(0.82, 0.60), cook = Vector2(-6.32, 3.28)},      # the raw animals on their straw. Its shafts look to the bench
	horse = {at = Vector2(-6.00, 1.75), turn = -75.0, half = Vector2(0.34, 1.10), off = Vector2(0.0, -0.21), cook = Vector2(-4.30, 1.68)},
	chopping = {at = Vector2(-6.20, 6.40), turn = 0.0, round = 0.36, cook = Vector2(-5.45, 6.10)},
	gifts = {at = Vector2(-3.30, 7.00), turn = 12.0, half = Vector2(1.15, 0.50), cook = Vector2(-3.10, 6.10)},
	low_table = {at = Vector2(2.12, 3.62), turn = 78.5, half = Vector2(0.640, 0.250), low = true, cook = Vector2(1.56, 3.52)},      # the fish's sauces and its big tray: behind whoever stands at the iron rings. Knee high, nothing hides behind it
	guest_horse = {at = Vector2(4.60, 7.80), turn = 60.0, half = Vector2(0.34, 1.10), off = Vector2(0.0, -0.21), cook = Vector2(3.30, 6.70)},
}

## round the camp fire: degrees seen from its middle, 0 is towards the cart and 90 at the cook's left, and how far out
const FIRE := {
	fish_1 = [70.0, 0.98], fish_2 = [99.0, 0.98], fish_3 = [128.0, 0.98],
	roast = [326.4, 0.777],                               # where the meat hangs when nobody has moved the pole
	roast_pole = [299.1, 2.09],                           # and where that pole stands
}
## The cart's own table: x and z of the middle, and how many degrees it is turned. x from -1.72 to 1.72, z from -0.74 (your side) to 0.74 (the
## travelers'). Hassan: "orginize the starting table of the cart better", "add another pot in the table so we can cook multiple stuff".
## From your right to your left: tea | board, knives, board | pots | pan | burgers | room to build them. Behind the knives the second pot, so both
## boards are swept into it; behind pan and burgers the bread, then the bowls, in piles that stay within your reach; the jugs beside the second pot.
## All that is strewn stands on one tray before the first pot. The manqal is a station of its own on the ground, so x 1.23 to 1.45 stays free.
## Between the boards and z 0.38 nothing stands from x -0.55 to -0.20: there lies what is cut. The whole table is in the README
const COUNTER := {
	board = Vector3(-0.40, -0.49, 90), board_2 = Vector3(-1.12, -0.49, 4),
	pot = Vector3(0.0, -0.22, 0), pot_2 = Vector3(-0.76, -0.08, 8), lid = Vector3(-0.38, 0.17, 0),
	jug = Vector3(-1.078, 0.05, 125), jug_2 = Vector3(-1.250, -0.005, 123),
	tray = Vector3(0.150, -0.630, 0), salt = Vector3(0.045, -0.595, 0), butter = Vector3(0.270, -0.595, 126), spoon = Vector3(0.150, -0.702, 90),
	eggs = Vector3(0.680, -0.080, 29), falafel = Vector3(0.590, 0.030, 132),
	basket = Vector3(0.36, 0.185, 0), walnuts = Vector3(0.700, 0.120, 0), breads = Vector3(0.970, 0.095, 97),
	bowl_1 = Vector3(1.255, -0.02, 30), bowl_2 = Vector3(1.255, 0.17, 80), bowl_3 = Vector3(1.255, 0.36, 10), bowl_4 = Vector3(1.065, 0.36, 140),
	burgers = Vector3(1.00, -0.47, 0), ladle = Vector3(0.08, 0.57, 0),      # the first ladle, until the tripod takes it
}
const TRAY_FLOOR := 0.010                    # so much higher stands what is on the tray
## raked embers for the skin of a fish and for a kettle
const EMBERS := Rect2(0.41, 2.92, 0.50, 0.36)


static var now := {}                         # what players have moved: a name in TABLES or GROUND -> its line there, as it is now
static var times := 0                        # counts every change, for whoever keeps a net of ways


## a line of TABLES, as it is now
static func line(table: String) -> Array:
	return now.get(table, TABLES[table])


## a line of GROUND, as it is now
static func ground(what: String) -> Dictionary:
	return now.get(what, GROUND[what])


## Where one of them stands from now on: x, z and radians. Where one stands to work at it goes along
static func put(what: String, on: Vector2, turn: float) -> void:
	times += 1
	if TABLES.has(what):
		var l: Array = TABLES[what].duplicate()
		l[0] = on
		l[1] = turn
		now[what] = l
		return
	var g: Dictionary = GROUND[what].duplicate()
	for who: String in ["cook", "helper"]:
		if g.has(who):
			g[who] = on + (g[who] - g.at).rotated(deg_to_rad(g.turn) - turn)
	g.at = on
	g.turn = rad_to_deg(turn)
	now[what] = g


## everything where it was in the beginning. Only for a kitchen that isn't built yet
static func forget() -> void:
	now.clear()
	times += 1


## two tables that touch on purpose
static func side_by_side(a: String, b: String) -> bool:
	return TABLES.get(a, []).size() > 3 and TABLES[a][3] == b or TABLES.get(b, []).size() > 3 and TABLES[b][3] == a


## where one stands to work at a table, on the ground plan
static func stand(table: String) -> Vector2:
	var l := line(table)
	return l[0] + Vector2(0, -0.72).rotated(-l[1])


## a place on a table, in the table's own directions: `side` along it, `off` away from you, at this height
static func on_table(table: String, side: float, off: float, high := 0.89) -> Vector3:
	var l := line(table)
	var p: Vector2 = l[0] + Vector2(side, off).rotated(-l[1])
	return Vector3(p.x, high, p.y)


## a station's place in the world, on the ground
static func at(what: String) -> Transform3D:
	var g := ground(what)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(g.turn)), Vector3(g.at.x, Clearing.high(g.at), g.at.y))


## x, z and degrees of a place on the cart's table
static func spot(what: String) -> Vector3:
	return other[what] if other and other.has(what) else COUNTER[what]


## where salt and spoon stand: on the tray
static func tray_floor() -> float:
	return other.get("tray_floor", TRAY_FLOOR) if other else TRAY_FLOOR


static var other := {}                       # only for tests: what stands in another place, see tests/on_table.gd


## a place on the cart's table, `up` metres over the wood
static func on_counter(what: String, up := 0.0) -> Transform3D:
	var c := spot(what)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(c.z)), Vector3(c.x, Kitchen.TOP + up, c.y))


static func by_fire(what: String) -> Vector2:
	var a := deg_to_rad(FIRE[what][0])
	return Vector2(Clearing.FIRE.x + sin(a) * FIRE[what][1], Clearing.FIRE.z - cos(a) * FIRE[what][1])


## does nothing of the kitchen stand here, bought or not yet? `round`: with so much room about it
static func bare(p: Vector2, round := 0.0) -> bool:
	for n: String in TABLES:
		var t := line(n)
		var half: Vector2 = t[2] if t.size() > 2 else Vector2(0.72, 0.36)
		if (((p - t[0]).rotated(t[1])).abs() - half).max(Vector2.ZERO).length() < round:
			return false
	for g in GROUND:
		if gap(g, p) < round:
			return false
	return true


## how far this place is from what stands there, 0 inside
static func gap(what: String, p: Vector2) -> float:
	var g := ground(what)
	var q: Vector2 = (p - g.at).rotated(deg_to_rad(g.turn))
	if g.has("round"):
		return maxf(0.0, q.length() - g.round)
	return ((q - g.get("off", Vector2.ZERO)).abs() - g.half).max(Vector2.ZERO).length()
