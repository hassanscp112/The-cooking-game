class_name Cards
## Every thing you can pick up, as a card with its values. A new thing needs a model and a card, not new code.
##
## model     piece of the model file
## solid     its simple solid shapes (see ShapeMath)
## felt      the same for the fingers alone, out to its skin, where `solid` is slimmer than it looks: or they close into it
## grips     where a hand can hold it:
##             {bar = from, to = the end at the thumb, r, back = which way the back of a right hand faces, diag = how slanted it lies in the palm}
##             {rim = radius, y}      held by its side, thumb over the rim
##             {ball = centre, r}     held from above. lean: how far the hand leans over there, 0.45 for what is round, about 0.1 for a flat top.
##                                    long = axis: along that it isn't round, so there the hand lies level
##             {edge = half size, y}  a flat thing, held by its nearest edge
## carry     how it is turned in the hand while you carry it, degrees
## lay       how it is turned when it lies down, degrees
## points    a tool that keeps pointing away from you, turned in by this much (radians)
## palm      small enough to lie in the palm: the hand turns over so you can see it
## two       takes both hands
## bulk      comes in heaps: in a bowl you take the bowl, not one of them
## goes_in   may be dropped into a pot
## covers    what it is the lid of
## lid       the other way round: what else can be its lid
## file      its model file, if it isn't in the kit
## paint     and the picture on it
## own       its own script, if it can do more than an Item (`of` means the same)
## spout     a pot with one: where its tip is. It runs out there, see liquid/hollow.gd. mouth: how wide the hole is, half. lidded: it runs out nowhere else
## filled    what is in a vessel when the evening starts, [liquids, degrees]. most: so many millilitres run out of it in a second at most
## heavy     where its weight is, if not in its middle: a ladle that leans on a rim must not tip over it by its long handle
## hangs     it can't be taken, only touched
## gentle    a bowl one eats from: what lies in it hardly cooks on, so many times slower than in a pot
## dips      a ladle: what moves in a soup with it is stirred, and it comes up full. It is no vessel one could put something in
## more      a vessel holds this much of what it looks. look: its own colour, seen through thin soup
## dots      how fine the moving picture on its soup is. heavy_soup: so many times slower it starts to turn, and comes to rest
## aims      what you pour into it runs where you look, not into its middle: a wide trough
## fixed     it stands there for good, nobody can take it: a heap of flour in its trough
## reach     a long tool that is held at its end: this share of the way from its zero to the hand is in the middle of your view
## holds     the inside line of a vessel for what is liquid, [radius, height] from the bottom to the rim, where it differs from its wall
## tray      half size and height of a flat top that other things ride on
## own       the script this kind of thing runs on, if it is more than a plain Item

const KIT := "res://assets/cart/kit.glb"
const KIT_PAINT := "res://assets/cart/kit.png"
const FOOD := "res://assets/food/food.glb"
const FOOD_PAINT := "res://assets/food/food.png"

static var all := {
	bowl = {model = "Soup_Bowl", mass = 0.4, sound = "clay", solid = [{wall = [[0.034, 0.012], [0.055, 0.026], [0.071, 0.050], [0.080, 0.0735]], thick = 0.008, floor = 0.013}],
		grips = [{rim = 0.084, y = 0.050}]},
	pot = {model = "Copper_Pot", mass = 2.4, sound = "copper", solid = [{wall = [[0.118, 0.008], [0.143, 0.035], [0.152, 0.160]], thick = 0.012, floor = 0.010},
			{bar = Vector3(0.198, 0.130, -0.03), to = Vector3(0.198, 0.130, 0.03), r = 0.010}, {bar = Vector3(-0.198, 0.130, -0.03), to = Vector3(-0.198, 0.130, 0.03), r = 0.010}],
		grips = [{bar = Vector3(0.198, 0.130, 0.02), to = Vector3(0.198, 0.130, -0.02), r = 0.010, loop = true, diag = 34.0},
			{bar = Vector3(-0.198, 0.130, 0.02), to = Vector3(-0.198, 0.130, -0.02), r = 0.010, loop = true, diag = 34.0}], two = true},
	lid = {model = "Copper_Pot_Lid", mass = 0.8, sound = "lid", solid = [{can = 0.0, to_y = 0.018, r = 0.172}, {can = 0.018, to_y = 0.045, r = 0.10}, {ball = Vector3(0, 0.084, 0), r = 0.021}, {can = 0.045, to_y = 0.075, r = 0.010}],
		grips = [{ball = Vector3(0, 0.084, 0), r = 0.021}], covers = "pot"},
	jug = {model = "Clay_Jug", mass = 1.2, sound = "clay", holds = [[0.055, 0.012], [0.078, 0.060], [0.086, 0.105], [0.075, 0.140], [0.048, 0.178], [0.038, 0.215], [0.042, 0.264]],
		solid = [{wall = [[0.044, 0.165], [0.040, 0.200], [0.042, 0.264]], thick = 0.008, floor = 0.160}, {can = 0.0, to_y = 0.03, r = 0.066}, {can = 0.03, to_y = 0.16, r = 0.088},
			{bar = Vector3(0.124, 0.122, 0), to = Vector3(0.153, 0.174, 0), r = 0.009}, {bar = Vector3(0.154, 0.178, 0), to = Vector3(0.144, 0.235, 0), r = 0.009}],
		grips = [{bar = Vector3(0.151, 0.166, 0), to = Vector3(0.151, 0.218, 0), r = 0.010, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]},
	mortar = {model = "Mortar", mass = 1.7, sound = "stone", solid = [{wall = [[0.036, 0.036], [0.056, 0.064], [0.063, 0.119]], thick = 0.014, floor = 0.036}], grips = [{rim = 0.076, y = 0.066}]},
	pestle = {model = "Pestle", mass = 0.35, sound = "stone", solid = [{bar = Vector3(0, 0, 0.022), to = Vector3(0, 0, 0.034), r = 0.021}, {bar = Vector3(0, 0, 0.05), to = Vector3(0, -0.002, 0.178), r = 0.0135}],
		grips = [{bar = Vector3(0, -0.001, 0.095), to = Vector3(0, -0.002, 0.150), r = 0.0125, back = Vector3(1, 0, -0.1), diag = -12.0}], carry = Vector3(-62, 0, 0)},
	ladle = {dips = true, model = "Ladle", file = "res://tripod/tripod.glb", mass = 0.45, heavy = Vector3(0, 0.05, 0.05), sound = "iron", solid = [{wall = [[0.030, -0.033], [0.046, -0.018], [0.057, 0.0], [0.060, 0.012]], thick = 0.005, floor = -0.035, base = -0.041}, {bar = Vector3(0, 0.030, 0.082), to = Vector3(0, 0.515, 0.434), r = 0.011}],
		grips = [{bar = Vector3(0, 0.320, 0.292), to = Vector3(0, 0.440, 0.380), r = 0.015, back = Vector3(1, 0.1, 0), diag = -16.0}], carry = Vector3(60, 0, 0), lay = Vector3(50, 0, 0), points = 0.25},
	cauldron = {model = "Pot", file = "res://tripod/tripod.glb", mass = 30.0, sound = "iron", hangs = true,
		solid = [{wall = [[0.130, 0.028], [0.238, 0.098], [0.280, 0.190], [0.255, 0.306], [0.288, 0.358]], thick = 0.014, floor = 0.020},
			{bar = Vector3(-0.312, 0.300, 0), to = Vector3(-0.22, 0.492, 0), r = 0.012}, {bar = Vector3(-0.22, 0.492, 0), to = Vector3(0, 0.605, 0), r = 0.012},
			{bar = Vector3(0, 0.605, 0), to = Vector3(0.22, 0.492, 0), r = 0.012}, {bar = Vector3(0.22, 0.492, 0), to = Vector3(0.312, 0.300, 0), r = 0.012}],
		holds = [[0.060, 0.016], [0.130, 0.028], [0.190, 0.056], [0.238, 0.098], [0.268, 0.146], [0.280, 0.190], [0.277, 0.234], [0.264, 0.272], [0.253, 0.298], [0.256, 0.316], [0.276, 0.340], [0.288, 0.358]],
		grips = [{rim = 0.303, y = 0.335, near = 2.2}]},
	bucket = {model = "Bucket", file = "res://liquid/art/bucket.glb", mass = 1.5, sound = "wood", solid = [{wall = [[0.086, 0.034], [0.103, 0.130], [0.114, 0.224]], thick = 0.013, floor = 0.030}],
		holds = [[0.084, 0.031], [0.103, 0.130], [0.114, 0.224]], grips = [{bar = Vector3(0.036, 0.356, 0), to = Vector3(-0.036, 0.356, 0), r = 0.009, back = Vector3(0, 1, 0), diag = 0.0}]},
	knife = {model = "Cook_Knife", file = "res://tools/tools.glb", paint = "res://tools/knife.png", mass = 0.3, sound = "iron", solid = [{box = Vector3(0, -0.004, -0.175), half = Vector3(0.004, 0.036, 0.118)}, {bar = Vector3(0, 0.005, -0.045), to = Vector3(0, 0.001, 0.075), r = 0.013}],      # its edge is down, -Y
		grips = [{bar = Vector3(0, 0.003, 0.056), to = Vector3(0, 0.005, -0.020), r = 0.013, back = Vector3(1, 0.05, 0), diag = 48.0}], carry = Vector3(-9, 0, 0), chops = true},
	board = {model = "Cutting_Board", mass = 1.4, sound = "wood", solid = [{box = Vector3(0, 0.0175, 0), half = Vector3(0.155, 0.017, 0.230)}, {box = Vector3(0, 0.0175, 0.282), half = Vector3(0.034, 0.017, 0.054)}],
		grips = [{bar = Vector3(0, 0.0175, 0.310), to = Vector3(0, 0.0175, 0.275), r = 0.026, back = Vector3(0, 1, 0), diag = 80.0}, {edge = Vector2(0.155, 0.230), y = 0.034}], tray = Vector3(0.155, 0.034, 0.230), two = true},
	pan = {model = "Skillet", mass = 1.5, sound = "iron", solid = [{wall = [[0.092, 0.008], [0.106, 0.018], [0.115, 0.041]], thick = 0.010, floor = 0.008}, {bar = Vector3(0, 0.024, 0.13), to = Vector3(0, 0.022, 0.330), r = 0.0125}, {bar = Vector3(0, 0.021, 0.335), to = Vector3(0, 0.012, 0.392), r = 0.010}],
		grips = [{bar = Vector3(0, 0.021, 0.345), to = Vector3(0, 0.023, 0.21), r = 0.0125, back = Vector3(1, -0.2, 0), diag = 52.0}]},
	basket = {model = "Bread_Basket", mass = 0.6, sound = "wicker", solid = [{wall = [[0.150, 0.012], [0.190, 0.055], [0.232, 0.106]], thick = 0.016, floor = 0.014, squash = 0.82}], grips = [{rim = 0.243, y = 0.080}], two = true},
	loaf_1 = {model = "Bread_Loaf_1", mass = 0.45, sound = "soft", solid = [{egg = Vector3(0, 0.043, 0), half = Vector3(0.090, 0.044, 0.083)}], grips = [{ball = Vector3(0, 0.043, 0), r = 0.045}], palm = 14.0, goes_in = true},
	loaf_2 = {model = "Bread_Loaf_3", mass = 0.45, sound = "soft", solid = [{egg = Vector3(0, 0.043, 0), half = Vector3(0.088, 0.044, 0.091)}], grips = [{ball = Vector3(0, 0.043, 0), r = 0.045}], palm = 14.0, goes_in = true},
	onion = {model = "Onion", mass = 0.38, sound = "soft", solid = [{egg = Vector3(0, 0.0461, 0), half = Vector3(0.0525, 0.0461, 0.0525)}], grips = [{ball = Vector3(0, 0.0461, 0), r = 0.0486}], food = true, goes_in = true, palm = 14.0},
	carrot = {model = "Carrot", mass = 0.25, sound = "soft", solid = [{bar = Vector3(0, 0.0256, 0.0666), to = Vector3(0, 0.0218, 0.0128), r = 0.025}, {bar = Vector3(0, 0.0218, 0.0128), to = Vector3(0, 0.0141, -0.1024), r = 0.0154}],
		grips = [{bar = Vector3(0, 0.0256, 0.064), to = Vector3(0, 0.0205, -0.0256), r = 0.023, back = Vector3(0, 1, 0), diag = 74.0, any = true}], food = true, goes_in = true, palm = 14.0},
	walnut = {model = "Walnut", mass = 0.03, sound = "nut", solid = [{ball = Vector3(0, 0.0165, 0), r = 0.0165}], grips = [{ball = Vector3(0, 0.0165, 0), r = 0.0165}], food = true, goes_in = true, palm = 14.0, bulk = true},
	mushroom = {model = "Mushroom", mass = 0.11, sound = "soft", solid = [{egg = Vector3(0, 0.055, 0), half = Vector3(0.0448, 0.0218, 0.0422)}, {can = 0.0, to_y = 0.0435, r = 0.0154}], grips = [{ball = Vector3(0, 0.0512, 0), r = 0.0397}], food = true, goes_in = true, palm = 14.0},
	meat = {model = "Meat", mass = 1.20, sound = "soft", solid = [{bar = Vector3(0.020, 0.0440, 0.0425), to = Vector3(0.020, 0.0440, -0.0425), r = 0.0435}, {bar = Vector3(-0.015, 0.0440, 0.0425), to = Vector3(-0.015, 0.0440, -0.0425), r = 0.0435}], grips = [{ball = Vector3(0, 0.0461, 0), r = 0.0538}], food = true, goes_in = true, palm = 14.0},
}


static func _static_init() -> void:
	Plugs.add_to(all, "cards")
