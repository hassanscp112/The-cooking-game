class_name Places
## The plan of the whole camp kitchen: where every station stands, so that they form one kitchen and nobody has to look for room.
## Hassan: "when creating the new cooking apparatuses, properly place them around the cart".
##
## x runs along the cart, z from the stream (minus) over the cart to the fire and the road (plus). You cook looking to +z, so +x is at your left.
## Who belongs together stands together:
##   in the middle   the cart: board, pot, pan and manqal side by side, tea at your right end
##   behind you      two tables turned to the fire, and the way to the stream between them
##   at your left    bread: the flour table, the tannour, the oven, and the split wood they burn
##   at your right   the pantry, then the big pot and the spit, and behind them the horse
##   at the fire     the hanging pot, the fish at your left, the roast at your right
##   by the road     the chopping block, the gifts, the shawarma tower, the travelers' horses
## A station that isn't bought yet is not there at all, and nothing else moves when it comes.
## tests/places.tscn measures the ways between them.

## tables: middle, turned by (radians round Y). All are 1.44 x 0.72 m, see table.gd. Each table's own -z is the side you stand at, see stand().
## The two behind you are turned towards the fire, and you work at their far side: over your food you see your friends, the fire and the travelers.
## One gets at them from both sides, so whoever stands at the counter only turns round to put something down there
## A table of another size says half of it after that, and one that may touch another says which
const TABLES := {
	back_right = [Vector2(-1.70, -2.72), 0.12],              # rice and dolma, with the clay stove at its outer end
	back_left = [Vector2(2.40, -2.88), -0.22],               # mortar and cold food
	block = [Vector2(1.26, -2.56), PI, Vector2(0.32, 0.34), "back_left"],       # the butcher's block: you stand between it and the counter, the manqal right behind you. The baskets by the stream are close behind it
	end_left = [Vector2(3.48, -0.42), PI / 2 - 0.04],        # flour, dough and noodles. You stand between it and the cart
	end_right = [Vector2(-3.48, -0.42), 0.04 - PI / 2],      # the pantry, the same way round
}

## what stands on the ground: at (x, z), turned by degrees, and how much room it takes: "round" is a radius, "half" the half sizes of a box before
## it is turned, moved by "off". "cook" is where one stands to work at it, "helper" where a second one does
const GROUND := {
	stove = {at = Vector2(-2.85, -2.52), turn = 7.0, round = 0.32, cook = Vector2(-2.94, -3.30)},      # goes with back_right: 1.16 m from its middle
	tray_step = {at = Vector2(-0.691, -2.872), turn = 7.0, round = 0.25, cook = Vector2(-0.70, -3.62)},                 # the big tray, at the other end of the rice table
	tannour = {at = Vector2(3.46, 0.86), turn = -94.6, round = 0.38, cook = Vector2(2.72, 0.80)},
	lamp = {at = Vector2(4.22, 0.86), turn = 52.0, round = 0.10, cook = Vector2(4.75, 0.62)},      # a lantern on a post for both of them, see stations/stations.gd
	oven = {at = Vector2(3.88, 2.38), turn = -63.0, half = Vector2(0.73, 1.12), off = Vector2(0.0, -0.43), cook = Vector2(2.78, 2.94)},
	split_wood = {at = Vector2(4.42, 3.42), turn = 27.0, half = Vector2(0.45, 0.26), cook = Vector2(3.95, 4.10)},
	tower = {at = Vector2(4.90, 5.40), turn = 75.5, half = Vector2(0.35, 0.30), cook = Vector2(4.20, 5.22)},      # upright shawarma, its closed back to the bushes
	big_pot = {at = Vector2(-2.95, 2.50), turn = 195.0, round = 0.63, cook = Vector2(-3.80, 2.02)},               # the pot between you and the fire; the mouth of its own fire looks to the cart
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
## raked embers for the skin of a fish and for a kettle
const EMBERS := Rect2(0.41, 2.92, 0.50, 0.36)


## two tables that touch on purpose
static func side_by_side(a: String, b: String) -> bool:
	return TABLES.get(a, []).size() > 3 and TABLES[a][3] == b or TABLES.get(b, []).size() > 3 and TABLES[b][3] == a


## where one stands to work at a table, on the ground plan
static func stand(table: String) -> Vector2:
	return TABLES[table][0] + Vector2(0, -0.72).rotated(-TABLES[table][1])


## a station's place in the world, on the ground
static func at(what: String) -> Transform3D:
	var g: Dictionary = GROUND[what]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(g.turn)), Vector3(g.at.x, Clearing.high(g.at), g.at.y))


static func by_fire(what: String) -> Vector2:
	var a := deg_to_rad(FIRE[what][0])
	return Vector2(Clearing.FIRE.x + sin(a) * FIRE[what][1], Clearing.FIRE.z - cos(a) * FIRE[what][1])


## how far this place is from what stands there, 0 inside
static func gap(what: String, p: Vector2) -> float:
	var g: Dictionary = GROUND[what]
	var q: Vector2 = (p - g.at).rotated(deg_to_rad(g.turn))
	if g.has("round"):
		return maxf(0.0, q.length() - g.round)
	return ((q - g.get("off", Vector2.ZERO)).abs() - g.half).max(Vector2.ZERO).length()
