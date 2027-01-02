class_name Places
## The plan of the whole camp kitchen: where every station stands, so that they form one kitchen and nobody has to look for room.
## Hassan, 2026-12-27, after playing in VR: "make it like real restaurants does it, the cooking is in the back and the serving infront",
## "The place still feels croweded and small so the entire thing needs to be bigger, i want the camp side to be clear",
## "make the kitchen centered on a tripod pot at the back that only the chef uses".
##
## x runs along the cart, z from the pool in the forest (minus) over the cart to the road (plus). At the counter you look to +z, so +x is at your left.
##   in front (+z)   nothing but the travelers' fire, their logs and the road. Gifts and a traveler's horse stand at its edges
##   the cart        serving, and the basics: one pot, salt, knives, a board, bread, bowls, tea. 3.44 x 1.40 m (Hassan, 2026-12-29, about 0.74 m of depth: "way too small", then about
##                   4.30 x 0.82: "not longer but a bit wider", then about this cart and the journey's: "make both 1.4m"). What a cook uses is in the half at the cooks' side, the other half is the travelers',
##                   so everything is reached with a real arm
##   behind it       four metres of empty ground, then the tripod over the cooks' own fire, in the middle of the kitchen
##   at your left    knives and boards, the butcher's block, mortar, flour, tannour, oven
##   at your right   the butcher's stall, pantry, rice and dolma, pan and burgers, manqal, big pot, and back to back with the pans the grill
##   behind those    split wood at the left, whole animals and our horse at the right: large things that are rarely used. A row for three wagons along the left edge
## So food goes one way: pantry, knives, tripod, cart, travelers. Rules, measured by tests/places.tscn:
##   - every station's own -z, where you work, looks into the kitchen: a straight line from the tripod and from the counter ends where you stand
##   - 1.05 m and more between two stations that aren't one, and nothing on the ground between counter, tripod and stations
##   - from the counter to the tripod it is less than 4 m: in VR one walks slowly
##   - all of it is measured from the cart and leans on nothing of this forest, so the kitchen can be set up elsewhere
## A station that isn't bought yet is not there at all, and nothing else moves when it comes.
## Players may put a station somewhere else, see moves/. TABLES and GROUND are where everything stands in the beginning; where it stands now say line(),
## ground(), at(), stand() and on_table(), so ask those and never the lists themselves.
## The same numbers stand in `stations` in tools/art/place/layout.json, where the ground is made level for them.

## tables: middle, turned by (radians round Y). 1.44 x 0.72 m, see table.gd, or half of its size after that; one that may touch another says which.
## Each table's own -z is the side you stand at, see stand()
const TABLES := {
	end_right = [Vector2(-5.10, -0.50), -90.0 * PI / 180.0],                         # the pantry
	meats = [Vector2(-5.20, 2.76), -76.0 * PI / 180.0, Vector2(0.900, 0.430), "end_right"],       # the butcher's stall, the pantry's neighbour: three steps of stone with fifteen crates, see meats/
	far = [Vector2(5.30, 3.10), 76.0 * PI / 180.0, Vector2(0.900, 0.430)],       # the stall with what comes from far away, across from the butcher's: three steps of bamboo, see east/
	back_right = [Vector2(-5.19, -4.66), -90.0 * PI / 180.0, Vector2(1.050, 0.450)], # rice and dolma, with the clay stove at its outer end. 2.10 x 0.90 m (Hassan: "make the dolma place bigger", what one took off it was hard to put back)
	stoves = [Vector2(-5.00, -8.90), -106.0 * PI / 180.0, Vector2(1.050, 0.360)],    # the second pot, pan and burger iron, each on its coals. 2.10 m long
	cutting = [Vector2(5.10, -1.85), 90.0 * PI / 180.0, Vector2(0.900, 0.360)],      # more knives, a second board, the trays. 1.80 m long
	block = [Vector2(5.26, -3.33), 88.0 * PI / 180.0, Vector2(0.320, 0.340), "cutting"],# the butcher's block, at the end of the knives' table
	back_left = [Vector2(5.19, -5.72), 90.0 * PI / 180.0, Vector2(1.050, 0.450)],                           # mortar and cold food
	end_left = [Vector2(5.12, -9.51), 108.0 * PI / 180.0, Vector2(1.050, 0.310)],    # flour, dough, noodles and pizza: 2.10 m long, with the open flour at its outer end and a step behind it, 0.92 m deep with that (pizza/shelf.gd)
	tray_stand = [Vector2(-0.95, -4.62), -90.0 * PI / 180.0, Vector2(0.300, 0.230)], # where a tray is set down beside the tripod, at the left hand of who cooks there
}

## what stands on the ground: at (x, z), turned by degrees, and how much room it takes: "round" is a radius, "half" the half sizes of a box before
## it is turned, moved by "off". "cook" is where one stands to work at it, "helper" where a second one does
const GROUND := {
	trough = {at = Vector2(-1.95, -10.10), turn = 12.0, half = Vector2(0.55, 0.28), low = true, cook = Vector2(-1.80, -9.42)},      # water for the pots, now that the pool is far away
	carp = {at = Vector2(-0.10, -10.35), turn = -14.0, round = 0.30, low = true, cook = Vector2(-0.05, -9.62)},      # the fishmonger's two baskets, beside the water
	shrimp = {at = Vector2(0.72, -10.42), turn = 12.0, round = 0.26, low = true, cook = Vector2(0.66, -9.70)},
	stove = {at = Vector2(-5.160, -6.150), turn = -90.0, round = 0.32, cook = Vector2(-4.38, -6.15)},      # goes with back_right: 1.49 m from its middle
	tray_step = {at = Vector2(-5.070, -3.310), turn = -90.0, round = 0.25, cook = Vector2(-4.32, -3.31)},                 # the big tray, at the other end of the rice table
	tannour = {at = Vector2(3.95, -12.15), turn = -48.0, round = 0.38, cook = Vector2(3.41, -11.65)},
	lamp = {at = Vector2(4.95, -11.70), turn = 52.0, round = 0.10, cook = Vector2(5.47, -11.95)},      # a lantern on a post for both of them, see stations/stations.gd
	oven = {at = Vector2(2.10, -13.90), turn = -20.0, half = Vector2(0.73, 1.12), off = Vector2(0.0, -0.43), cook = Vector2(1.67, -12.74)},
	split_wood = {at = Vector2(5.35, -12.95), turn = 40.0, half = Vector2(0.45, 0.26), cook = Vector2(4.74, -12.50)},
	tower = {at = Vector2(5.30, 0.75), turn = 90.0, half = Vector2(0.35, 0.30), cook = Vector2(4.58, 0.75)},      # upright shawarma, its closed back to the bushes
	cat_dish = {at = Vector2(3.75, 1.75), turn = 40.0, round = 0.35, low = true, cook = Vector2(3.26, 1.17)},      # where leftovers go, for the cats: before the cart at the left, out of every way, with room round it for six of them, and a cook at the counter sees them eat
	manqal = {at = Vector2(-4.40, -11.80), turn = -132.0, half = Vector2(0.99, 0.25), low = true, cook = Vector2(-3.91, -11.37), helper = Vector2(-4.22, -11.03)},      # its board for bread and sumac at the cook's right, next to the counter. low: one looks over it, 0.92 m at its highest
	grill = {at = Vector2(-5.76, -9.42), turn = 74.0, half = Vector2(0.620, 0.320), off = Vector2(-0.295, 0.0), low = true, cook = Vector2(-6.51, -9.64)},      # the barbecue: a bowl of coals on three legs, its shelf at the cook's right hand, see grill/. Back to back with the pans, so one turns round to it from the spit and the bench, where whole animals come from
	big_pot = {at = Vector2(-2.60, -13.75), turn = 340.0, round = 0.63, cook = Vector2(-2.18, -12.87)},               # the pot between you and the fire; the mouth of its own fire looks to the cart
	spit = {at = Vector2(-8.90, -6.60), turn = -90.0, half = Vector2(1.20, 0.45), cook = Vector2(-8.05, -6.60), helper = Vector2(-8.90, -4.94)},      # whole animals and lying shawarma. The wheel is at its own +x end
	animal_bench = {at = Vector2(-9.00, -9.30), turn = 90.0, half = Vector2(0.66, 0.26), cook = Vector2(-8.34, -9.29)},      # the raw animal lies on it, behind whoever turns the spit
	animal_cart = {at = Vector2(-9.90, -3.50), turn = 100.0, half = Vector2(0.82, 0.60), cook = Vector2(-8.92, -3.67)},      # the raw animals on their straw. Its shafts look to the bench
	horse = {at = Vector2(-8.40, -1.70), turn = -75.0, half = Vector2(0.34, 1.10), off = Vector2(0.0, -0.21), cook = Vector2(-6.70, -1.77)},
	chopping = {at = Vector2(7.60, -12.00), turn = 180.0, round = 0.36, cook = Vector2(6.85, -11.70)},
	gifts = {at = Vector2(-6.30, 8.90), turn = 60.0, half = Vector2(1.15, 0.50), cook = Vector2(-6.84, 8.15)},
	low_table = {at = Vector2(1.95, -7.50), turn = 45.0, half = Vector2(0.820, 0.310), low = true, cook = Vector2(1.50, -7.95)},      # the fish's sauces and its big tray: behind whoever stands at the iron rings. Knee high, nothing hides behind it
	guest_horse = {at = Vector2(5.70, 8.40), turn = 60.0, half = Vector2(0.34, 1.10), off = Vector2(0.0, -0.21), cook = Vector2(4.40, 7.30)},
	wagon_1 = {at = Vector2(8.70, 1.00), turn = 90.0, half = Vector2(2.00, 0.95), cook = Vector2(7.35, 1.00)},      # the wagon row at the left edge: a straight lane from the road. Kept free until somebody has wagons
	wagon_2 = {at = Vector2(8.70, -3.60), turn = 90.0, half = Vector2(2.00, 0.95), cook = Vector2(7.35, -3.60)},
	wagon_3 = {at = Vector2(8.70, -8.20), turn = 90.0, half = Vector2(2.00, 0.95), cook = Vector2(7.35, -8.20)},
}

## round the cooks' fire: degrees seen from its middle, 0 is away from the cart, 180 towards it, 90 at the left; and how far out. The half towards the cart stays free
const FIRE := {
	fish_1 = [86.0, 0.98], fish_2 = [58.0, 0.98], fish_3 = [30.0, 0.98],
	roast = [312.0, 0.970],                               # where the meat hangs when nobody has moved the pole
	roast_pole = [290.3, 2.30],                           # and where that pole stands
}
## What stands fast or waits at its place on a table: x and z of the middle, and how many degrees it is turned.
## A plain place is on the cart's counter: x from -1.72 to 1.72, z from -0.70 (your side) to 0.70 (the travelers'). With the name of a table before it,
## it is on that one: so far along it (to your left when you work there), so far away from you, both from its middle. See spot() and on_counter().
## An arm reaches 0.40 m from the edge you stand at, 0.55 with a light lean: what one uses all the time stands in front.
##   counter  serving. From your right to your left: tea | a tray's place | the pot | salt | knives | the board | bread, and behind them jug and bowls. From z -0.12 on it belongs to the travelers
##   cutting  a second board and knives, free wood, and a tray's place behind
##   stoves   noodle bowls | second pot | pan | burgers | room to build them
const COUNTER := {
	tea = Vector3(-1.55, -0.240, 0), coals = Vector3(-1.24, -0.500, 0), leaves = Vector3(-1.060, -0.215, 0),
	tray_1 = Vector3(-0.800, -0.480, 0),
	pot = Vector3(-0.275, -0.470, 0), ladle = Vector3(0.225, -0.350, 0),      # the first ladle, until the tripod takes it
	tray = Vector3(0.125, -0.580, 0), salt = Vector3(0.020, -0.545, 0), spoon = Vector3(0.125, -0.652, 90), butter = Vector3(0.245, -0.545, 126),
	jug = Vector3(0.135, -0.330, 125),
	rest = Vector3(0.490, -0.460, 0), board = Vector3(0.900, -0.520, 90),
	basket = Vector3(1.460, -0.280, 0),
	plates = Vector3(0.490, -0.088, 0),      # six in a pile, between the knives and the bowls, see plates/
	bowl_1 = Vector3(0.810, -0.230, 30), bowl_2 = Vector3(1.040, -0.230, 80), bowl_3 = Vector3(0.810, -0.230, 10), bowl_4 = Vector3(1.040, -0.230, 140),      # three and four stand in one and two
	jar = Vector3(-1.330, -0.055, 17), slate = Vector3(-1.55, 0.0, -90),

	board_2 = ["cutting", Vector3(0.31, -0.200, 90)], rest_2 = ["cutting", Vector3(-0.150, -0.150, 0)],
	breads = ["cutting", Vector3(-0.60, -0.200, 97)],      # flat bread for wraps, on the way from the upright shawarma
	tray_2 = ["cutting", Vector3(0.30, 0.160, 0)], lid = ["cutting", Vector3(0.735, 0.150, 0)], walnuts = ["cutting", Vector3(-0.62, 0.150, 0)],

	noodle_bowl_1 = ["stoves", Vector3(-0.930, -0.210, 23)], noodle_bowl_2 = ["stoves", Vector3(-0.930, 0.030, 120)], scallions = ["stoves", Vector3(-0.960, 0.220, 40)],
	sticks = ["stoves", Vector3(-0.810, 0.215, 177)],
	pot_2 = ["stoves", Vector3(-0.560, -0.090, 8)], jug_2 = ["stoves", Vector3(-0.660, 0.235, 123)], irons = ["stoves", Vector3(-0.390, 0.198, 0)],
	pan = ["stoves", Vector3(-0.130, 0.040, 0)], turner = ["stoves", Vector3(0.120, -0.120, 0)],
	burgers = ["stoves", Vector3(0.560, -0.120, 0)], mince = ["stoves", Vector3(0.905, 0.022, 25)], eggs = ["stoves", Vector3(0.420, 0.200, 29)], falafel = ["stoves", Vector3(0.250, 0.190, 132)],
}
const TRAY_FLOOR := 0.010                    # so much higher stands what is on the tray
## raked embers for the skin of a fish and for a kettle
const EMBERS := Rect2(0.73, -4.96, 0.50, 0.36)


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


## where one stands to work at a table, on the ground plan: 0.36 m from its edge, and no nearer at a narrow one
static func stand(table: String) -> Vector2:
	var l := line(table)
	return l[0] + Vector2(0, -maxf(0.72, l[2].y + 0.36 if l.size() > 2 else 0.0)).rotated(-l[1])


## a place on a table, in the table's own directions: `side` along it, `off` away from you, at this height
static func on_table(table: String, side: float, off: float, high := 0.89) -> Vector3:
	var l := line(table)
	var p: Vector2 = l[0] + Vector2(side, off).rotated(-l[1])
	return Vector3(p.x, high, p.y)


## a station's place in the world, on the ground
static func at(what: String) -> Transform3D:
	var g := ground(what)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(g.turn)), Vector3(g.at.x, Clearing.high(g.at), g.at.y))


## these two are as high as the counter, so all that stands on a table for cooking stands at the same height
const TALL := ["cutting", "stoves"]


## which table this place is on, "" is the cart
static func table_of(what: String) -> String:
	var c: Variant = other[what] if other.has(what) else COUNTER[what]
	return c[0] if c is Array else ""


## x, z and degrees of a place in COUNTER, in the world
static func spot(what: String) -> Vector3:
	var c: Variant = other[what] if other.has(what) else COUNTER[what]
	if c is Vector3:
		return c
	var l := line(c[0])
	var p: Vector2 = l[0] + Vector2(c[1].x, c[1].y).rotated(-l[1])
	return Vector3(p.x, p.y, c[1].z + rad_to_deg(l[1]))


## where salt and spoon stand: on the tray
static func tray_floor() -> float:
	return other.get("tray_floor", TRAY_FLOOR)


static var other := {}                       # only for tests: what stands in another place, see tests/on_table.gd


## a place in COUNTER, `up` metres over the wood
static func on_counter(what: String, up := 0.0) -> Transform3D:
	var c := spot(what)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(c.z)), Vector3(c.x, Kitchen.TOP + up, c.y))


## the same for a basket or a crate on the ground, as pantry/ wants it: x, z, degrees
static func on_ground(what: String) -> Vector3:
	var g := ground(what)
	return Vector3(g.at.x, g.at.y, g.turn)


static func by_fire(what: String) -> Vector2:
	var a := deg_to_rad(FIRE[what][0])
	return Vector2(Clearing.FIRE.x + sin(a) * FIRE[what][1], Clearing.FIRE.z - cos(a) * FIRE[what][1])


## The travelers' strip of the counter, by z: "served" from here on food is theirs, "bowls" where they are set down, "slips" the rail with what
## they wrote, "before" where they stand. "rail": the middle of it by x
const FRONT := {served = -0.12, bowls = 0.24, slips = 0.695, before = 1.06, rail = 0.165}


static func front(what: String) -> float:
	if what == "slips" and edge < INF:
		return edge - 0.005
	return other.front.get(what, FRONT[what]) if other.has("front") else FRONT[what]


## Where the counter ends towards the travelers when it isn't the food cart that stands in the middle, see journey/. Then call Evening.hang_rail()
static var edge := INF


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
