class_name OnTable
## For the tests: the ladle waits in the big pot over the fire; what is checked on the cart needs it on the table.
## And the pot on the cart holds only water, where most checks want soup with pieces


## Before main.start(): the cart's table as it was up to 0.11, one pot, one board and everything within reach of whoever stands in the middle. The checks
## of the hands and the soup were written for that. How the table is laid now is checked in counter/tests/run.gd
static func before() -> void:
	Counter.away = true
	Kitchen.TABLE = Vector2(1.72, 0.74)
	Places.other = {tray_floor = 0.0, front = {served = 0.20, bowls = 0.50, slips = 0.725, before = 1.10},
		pot = Vector3(0.0, -0.22, 0), pot_2 = Vector3(-0.76, -0.08, 8), board_2 = Vector3(-1.12, -0.49, 4), tray = Vector3(0.150, -0.630, 0), rest = Vector3(-0.760, -0.530, 0),
		pan = Vector3(0.42, -0.30, 0), turner = Vector3(0.575, -0.455, 0), burgers = Vector3(1.00, -0.47, 0), irons = Vector3(1.605, -0.080, 0),
		tea = Vector3(-1.52, 0.075, 0), coals = Vector3(-1.52, -0.29, 0), leaves = Vector3(-1.469, -0.475, 0), jar = Vector3(-0.97, 0.59, 17), slate = Vector3(-1.30, 0.42, -37.8),
		sticks = Vector3(1.365, 0.41, 177), scallions = Vector3(1.46, -0.07, 40), noodle_bowl_1 = Vector3(1.56, 0.16, 23), noodle_bowl_2 = Vector3(1.55, 0.44, 120),
		board = Vector3(-0.40, -0.47, 90), lid = Vector3(-0.36, 0.14, 0), jug = Vector3(0.40, 0.06, 200), jug_2 = Vector3(0.58, 0.16, 160), ladle = Vector3(0.40, -0.64, 0),
		walnuts = Vector3(0.750, 0.010, 0), basket = Vector3(-0.92, 0.16, 0), breads = Vector3(-1.115, -0.46, 97),
		bowl_1 = Vector3(0.84, 0.54, 30), bowl_2 = Vector3(1.05, 0.58, 80), bowl_3 = Vector3(1.26, 0.54, 10), bowl_4 = Vector3(0.03, -0.60, 0),
		salt = Vector3(0.17, -0.505, 0), spoon = Vector3(-0.105, -0.565, 8), sumac = Vector3(0.178, -0.655, 25), butter = Vector3(0.305, -0.625, 126),
		eggs = Vector3(0.630, -0.070, 29), falafel = Vector3(0.292, -0.525, 132)}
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
		bowl_1 = Vector3(1.255, -0.02, 30), bowl_2 = Vector3(1.255, 0.17, 80), bowl_3 = Vector3(1.255, 0.36, 10), bowl_4 = Vector3(1.065, 0.36, 140)}, true)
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
		if it.kind == "ladle":
			if it.inside:
				it.inside.cargo.erase(it)
				it.inside = null
			it.home = (it.get_meta("on_table", it.home) as Transform3D).translated(Vector3(along, 0, 0))
			it.settle()
			k.go_home(it)


static func soup(k: Kitchen) -> void:
	var l: Liquids = k.get_node("Liquids")
	for it in k.items:
		if it.kind == "pot":
			l.brews[it.id] = Brew.new({"broth": 6700.0, "#carrot": 16, "#potato": 18, "#meat": 15, "#green": 13}, 97.0)
			if l.flows.has(it.id):
				l.flows[it.id].begin(l.brews[it.id].colour())
			l._changed = true
