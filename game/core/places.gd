class_name Places
## The plan of the whole camp kitchen: where every station stands, so that they form one kitchen and nobody has to look for room.
## Hassan: "when creating the new cooking apparatuses, properly place them around the cart".
##
## x runs along the cart, z from the stream (minus) over the cart to the fire and the road (plus). You cook looking to +z, so +x is at your left.
## Who belongs together stands together:
##   in the middle   the cart: board, pot, pan and manqal side by side, tea at your right end
##   behind you      two tables, and the way to the stream between them
##   at your left    bread: the flour table, the tannour, the oven, and the split wood they burn
##   at your right   the pantry, and behind it the horse
##   at the fire     the hanging pot, the fish at your left, the roast at your right
##   by the road     the chopping block, the gifts, the travelers' horses
## A station that isn't bought yet is not there at all, and nothing else moves when it comes.
## tests/places.tscn measures the ways between them.

## tables: middle, turned by (radians round Y). All are 1.44 x 0.72 m, see table.gd. One of another size says half of it after that,
## and one that stands right beside another table says which: then its place is measured from that table
const TABLES := {
	back_right = [Vector2(-1.40, -2.80), 0.05],              # rice and dolma, with the clay stove at its end. You turn round from the counter and stand at it
	back_left = [Vector2(2.40, -2.76), -0.06],               # mortar and cold food
	block = [Vector2(-1.045, 0.02), 0.0, Vector2(0.32, 0.34), "back_left"],      # the butcher's block, right behind who works at the manqal
	end_left = [Vector2(3.48, -0.42), PI / 2 - 0.04],        # flour, dough and noodles. You stand between it and the cart
	end_right = [Vector2(-3.48, -0.42), 0.04 - PI / 2],      # the pantry, the same way round. At both ends the table's own -z is the side you stand at
}

## what stands on the ground: at (x, z), turned by degrees, and how much room it takes: "round" is a radius, "half" the half sizes of a box before
## it is turned, moved by "off". "cook" is where one stands to work at it
const GROUND := {
	stove = {at = Vector2(-2.56, -2.74), turn = 0.0, round = 0.32, cook = Vector2(-2.50, -2.06)},
	tannour = {at = Vector2(3.46, 0.86), turn = 0.0, round = 0.38, cook = Vector2(2.72, 0.80)},
	oven = {at = Vector2(3.88, 2.38), turn = -63.0, half = Vector2(0.73, 1.12), off = Vector2(0.0, -0.43), cook = Vector2(2.78, 2.94)},
	split_wood = {at = Vector2(4.42, 3.42), turn = 27.0, half = Vector2(0.45, 0.26), cook = Vector2(3.95, 4.10)},
	horse = {at = Vector2(-5.40, 1.62), turn = -75.0, half = Vector2(0.34, 1.10), off = Vector2(0.0, -0.21), cook = Vector2(-3.70, 1.55)},
	chopping = {at = Vector2(-6.20, 6.40), turn = 0.0, round = 0.36, cook = Vector2(-5.45, 6.10)},
	gifts = {at = Vector2(-3.30, 7.00), turn = 12.0, half = Vector2(1.15, 0.50), cook = Vector2(-3.10, 6.10)},
	guest_horse = {at = Vector2(4.60, 7.80), turn = 60.0, half = Vector2(0.34, 1.10), off = Vector2(0.0, -0.21), cook = Vector2(3.30, 6.70)},
}

## round the camp fire: degrees seen from its middle, 0 is towards the cart and 90 at the cook's left, and how far out
const FIRE := {
	fish_1 = [70.0, 0.98], fish_2 = [99.0, 0.98], fish_3 = [128.0, 0.98],
	roast = [295.0, 0.80],
}
## raked embers for the skin of a fish and for a kettle
const EMBERS := Rect2(0.41, 2.92, 0.50, 0.36)


## two tables that touch on purpose
static func side_by_side(a: String, b: String) -> bool:
	return TABLES.get(a, []).size() > 3 and TABLES[a][3] == b or TABLES.get(b, []).size() > 3 and TABLES[b][3] == a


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
