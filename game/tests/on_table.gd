class_name OnTable
## For the tests: the ladle waits in the big pot over the fire; what is checked on the cart needs it on the table.
## And the pot on the cart holds only water, where most checks want soup with pieces


## Before main.start(): the cart's table as it was up to 0.11, one pot, one board and everything within reach of whoever stands in the middle. The checks
## of the hands and the soup were written for that. How the table is laid now is checked in counter/tests/run.gd
static func before() -> void:
	Counter.away = true
	Kitchen.TABLE = Vector2(1.72, 0.74)
	Places.other = {tray_floor = 0.0, front = {served = 0.20, bowls = 0.50, slips = 0.725, before = 1.10, rail = -0.005},
		pot = Vector3(0.0, -0.22, 0), pot_2 = Vector3(-0.76, -0.08, 8), board_2 = Vector3(-1.12, -0.49, 4), tray = Vector3(0.150, -0.630, 0), rest = Vector3(-0.800, -0.530, 0),
		pan = Vector3(0.42, -0.30, 0), turner = Vector3(0.575, -0.455, 0), burgers = Vector3(1.00, -0.47, 0), mince = Vector3(1.33, -0.42, 25), irons = Vector3(1.605, -0.080, 0),
		tea = Vector3(-1.52, 0.075, 0), coals = Vector3(-1.52, -0.29, 0), leaves = Vector3(-1.469, -0.475, 0), jar = Vector3(-0.97, 0.59, 17), slate = Vector3(-1.30, 0.42, -37.8),
		sticks = Vector3(1.365, 0.41, 177), scallions = Vector3(1.46, -0.07, 40), noodle_bowl_1 = Vector3(1.56, 0.16, 23), noodle_bowl_2 = Vector3(1.55, 0.44, 120),
		board = Vector3(-0.418, -0.474, 90), lid = Vector3(-0.36, 0.14, 0), jug = Vector3(0.40, 0.06, 200), jug_2 = Vector3(0.58, 0.16, 160), ladle = Vector3(0.40, -0.64, 0),
		walnuts = Vector3(0.750, 0.010, 0), basket = Vector3(-0.92, 0.16, 0), breads = Vector3(-1.115, -0.46, 97),
		bowl_1 = Vector3(0.84, 0.54, 30), bowl_2 = Vector3(1.05, 0.58, 80), bowl_3 = Vector3(1.26, 0.54, 10), bowl_4 = Vector3(0.03, -0.60, 0),
		salt = Vector3(0.17, -0.505, 0), spoon = Vector3(-0.105, -0.565, 8), sumac = Vector3(0.178, -0.655, 25), butter = Vector3(0.305, -0.625, 126),
		eggs = Vector3(0.630, -0.070, 29), falafel = Vector3(0.292, -0.525, 132), plates = Vector3(1.150, 0.170, 0)}
	Breads.PILE = Places.on_counter("breads")
	Embers.BEDS = [Places.on_counter("pot").origin]
	ToolRest.stand = Places.on_counter("rest")
	Tea.coals = Places.on_counter("coals")


## The same for the checks that were written for the wide table of 0.12 to 0.15: two pots, two boards, the tray for the salt
static func wide() -> void:
	before()
	Counter.away = false
	Places.other.merge({tray_floor = 0.010,
		board = Vector3(-0.40, -0.49, 90), pot = Vector3(0.0, -0.22, 0), lid = Vector3(-0.38, 0.17, 0), jug = Vector3(-1.078, 0.05, 125), jug_2 = Vector3(-1.250, -0.005, 123),
		salt = Vector3(0.045, -0.595, 0), butter = Vector3(0.270, -0.595, 126), spoon = Vector3(0.150, -0.702, 90), eggs = Vector3(0.680, -0.080, 29), falafel = Vector3(0.590, 0.030, 132),
		basket = Vector3(0.36, 0.185, 0), walnuts = Vector3(0.700, 0.120, 0), breads = Vector3(0.970, 0.095, 97), ladle = Vector3(0.08, 0.57, 0),
		bowl_1 = Vector3(1.255, -0.02, 30), bowl_2 = Vector3(1.255, 0.17, 80), bowl_3 = Vector3(1.255, 0.36, 10), bowl_4 = Vector3(1.065, 0.36, 140), plates = Vector3(0.62, 0.52, 0)}, true)
	Breads.PILE = Places.on_counter("breads")
	Embers.BEDS = [Places.on_counter("pot").origin, Places.on_counter("pot_2").origin]


## Where the stations stood when these checks were written: x, z, degrees
const WAS := {fire = Vector3(0, 4.16, 180), spit = Vector3(-4.45, 4.65, 127), tower = Vector3(5.00, 6.10, 75.5), animal_bench = Vector3(-6.15, 4.85, 127), low_table = Vector3(2.12, 3.62, 78.5),
	oven = Vector3(4.95, 3.55, -68)}


## a place beside a station as it was then -> the same place beside it where it stands now
static func beside(what: String, p: Vector3) -> Vector3:
	var now := Transform3D(Basis(), Vector3(Clearing.FIRE.x, 0, Clearing.FIRE.z)) if what == "fire" else Transform3D(Basis(Vector3.UP, deg_to_rad(Places.ground(what).turn)), Vector3(Places.ground(what).at.x, 0, Places.ground(what).at.y))
	var was := Transform3D(Basis(Vector3.UP, deg_to_rad(WAS[what].z)), Vector3(WAS[what].x, 0, WAS[what].y))
	return now * was.affine_inverse() * p


## the same on the ground plan
static func by(what: String, p: Vector2) -> Vector2:
	var q := beside(what, Vector3(p.x, 0, p.y))
	return Vector2(q.x, q.z)


## where the loose vegetables lay then
static func loose(k: Kitchen) -> void:
	var at := {carrot = [Vector3(-0.42, -0.46, 0.034), Vector3(-0.64, 0.02, 0), Vector3(-0.62, 0.12, 0)], onion = [Vector3(-0.62, -0.18, 0), Vector3(-0.54, -0.12, 0)], meat = [Vector3(-0.78, -0.12, 0)]}
	for it in k.items:
		if at.get(it.kind, []) and it.id < 1000:
			var p: Vector3 = at[it.kind].pop_front()
			it.home.origin = Vector3(p.x, Kitchen.TOP + 0.002 + p.z, p.y)
			k.go_home(it)


## `along`: so much further along the edge, away from the bowl beside the pan
static func ladle(k: Kitchen, along := 0.0) -> void:
	for it in k.items:
		if it.kind == "ladle" and it.id != CampTripod.LADLE:
			if it.inside:
				it.inside.cargo.erase(it)
				it.inside = null
			it.home = (it.get_meta("on_table", it.home) as Transform3D).translated(Vector3(along, 0, 0))
			it.settle()
			k.go_home(it)


static func soup(k: Kitchen) -> void:
	big_soup(k)
	var l: Liquids = k.get_node("Liquids")
	for it in k.items:
		if it.kind == "pot":
			l.brews[it.id] = Brew.new({"broth": 6700.0, "#carrot": 16, "#potato": 18, "#meat": 15, "#green": 13}, 97.0)
			if l.flows.has(it.id):
				l.flows[it.id].begin(l.brews[it.id].colour())
			l._changed = true


## The cooks' cauldron is empty when a game begins; for the checks it holds the soup that hangs over the travelers' fire
static func big_soup(k: Kitchen) -> void:
	var l: Liquids = k.get_node("Liquids")
	var big := k.thing(Tripod.POT)
	l.brews[big.id] = Brew.new((Liquids.START.cauldron_2[0] as Dictionary).duplicate(), Liquids.START.cauldron_2[1])
	if l.flows.has(big.id):
		l.flows[big.id].begin(l.brews[big.id].colour())
	l._changed = true


## Every table and station as it stood until 0.16: middle, degrees, and where one stood to work at it
const THEN := {
	back_left = [Vector2(4.40, -2.60), 10.0, Vector2(4.27, -3.31)], block = [Vector2(4.64, -0.96), 88.0, Vector2(3.92, -0.98)], end_left = [Vector2(4.90, 0.48), 90.0, Vector2(4.18, 0.48)],
	back_right = [Vector2(-4.92, -2.55), -17.0, Vector2(-4.71, -3.24)], end_right = [Vector2(-4.62, -0.34), -90.0, Vector2(-3.90, -0.34)],
	stove = [Vector2(-6.047, -2.832), -17.0, Vector2(-5.82, -3.58)], tray_step = [Vector2(-3.936, -2.280), -17.0, Vector2(-3.72, -3.00)], tannour = [Vector2(4.92, 2.08), -94.6, Vector2(4.18, 2.03)],
	oven = [Vector2(4.95, 3.55), -68.0, Vector2(3.80, 4.01)], split_wood = [Vector2(5.32, 4.78), 27.0, Vector2(4.62, 5.08)], tower = [Vector2(5.00, 6.10), 75.5, Vector2(4.30, 5.92)],
	manqal = [Vector2(2.40, 2.60), -25.0, Vector2(2.67, 2.01)], big_pot = [Vector2(-3.42, 2.52), 195.0, Vector2(-4.27, 2.04)], spit = [Vector2(-4.45, 4.65), 127.0, Vector2(-5.13, 5.16)],
	animal_bench = [Vector2(-6.15, 4.85), 127.0, Vector2(-5.62, 4.46)], animal_cart = [Vector2(-7.30, 3.45), 100.0, Vector2(-6.32, 3.28)], horse = [Vector2(-6.00, 1.75), -75.0, Vector2(-4.30, 1.68)],
	chopping = [Vector2(-6.20, 6.40), 0.0, Vector2(-5.45, 6.10)], gifts = [Vector2(-3.30, 7.00), 12.0, Vector2(-3.10, 6.10)], low_table = [Vector2(2.12, 3.62), 78.5, Vector2(1.56, 3.52)],
	guest_horse = [Vector2(4.60, 7.80), 60.0, Vector2(3.30, 6.70)], fire = [Vector2(0.0, 4.16), 180.0, Vector2(0.0, 3.05)],
}


## A place in the camp as it was until 0.16 -> the same place beside the same station today. What is on or round the cart stays
static func since(p: Vector2, on_foot := false) -> Vector2:
	if absf(p.x) < (2.35 if on_foot else 1.9) and absf(p.y) < (1.75 if on_foot else 1.0):
		return p
	var best := ""
	var near := 2.2
	for what: String in THEN:
		if what != "fire" and Places.now.has(what):
			continue
		var l: Array = THEN[what]
		var far := minf(p.distance_to(l[0]), p.distance_to(l[2]) + 0.05) if on_foot else p.distance_to(l[0])
		if far < near:
			near = far
			best = what
	if best == "":
		return p
	var now := [Vector2(Clearing.FIRE.x, Clearing.FIRE.z), 0.0]
	if Places.TABLES.has(best):
		now = [Places.line(best)[0], rad_to_deg(Places.line(best)[1])]
	elif best != "fire":
		now = [Places.ground(best).at, Places.ground(best).turn]
	return now[0] + (p - THEN[best][0]).rotated(deg_to_rad(THEN[best][1] - now[1]))


## Before main.start(): all of them stand there again, on today's land. Only the fire stays where it is now
static func camp_then() -> void:
	Places.put("far", Vector2(9.0, 9.0), 0.0)                # the far stall came much later and would stand in the tannour
	for what: String in THEN:
		if what != "fire":
			Places.put(what, THEN[what][0], deg_to_rad(THEN[what][1]))


## one command of tests/play.gd, written for the camp until 0.16
static func since_then(c: String) -> String:
	var w := c.split(" ", false)
	if w.size() > 2 and w[0] == "go":
		var p := since(Vector2(float(w[1]), float(w[2])), true)
		w[1] = "%.4f" % p.x
		w[2] = "%.4f" % p.y
	elif w.size() > 3 and w[0] == "to":
		var p := since(Vector2(float(w[1]), float(w[3])))
		w[1] = "%.4f" % p.x
		w[3] = "%.4f" % p.y
	elif w.size() > 4 and w[0] == "new":
		var p := since(Vector2(float(w[2]), float(w[4])))
		w[2] = "%.4f" % p.x
		w[4] = "%.4f" % p.y
	elif w.size() > 5 and w[0] in ["both", "bites"]:        # of the fish: tests/seafood_play.gd
		var p := since(Vector2(float(w[3]), float(w[5])))
		w[3] = "%.4f" % p.x
		w[5] = "%.4f" % p.y
	else:
		return c
	return " ".join(w)
