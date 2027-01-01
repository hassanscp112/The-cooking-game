extends RefCounted
## The barbecue: an iron grate over a bowl of coals for steaks, ribs and whatever else is flat enough, a sauce to brush on, spices to rub in, and the
## round boards it is served on. See core/plugs.gd. This file names no class of the game: they are being collected while it loads

const FILE := "res://grill/grill.glb"
const OWN := "res://grill/iron.gd"

var title := "Grill"
var node := "res://grill/grill.gd"

## what travelers wish for and pay, see evening/README.md. What makes a steak a steak stands in cooking/steaks.gd; core, rub, sauce and sorts come from there
var makes := ["grilled", "ribs", "steak", "barbecue"]
var dishes := {
	ribs = {coins = 9, word = "ribs", names = ["Ladder", "Elbows", "Fence"], wishes = {
		bare = {say = "Ribs, bare. Salt and fire, nothing else.", want = {what = ["ribs"], rub = [0.0, 0.5], sauce = [0.0, 1.0]}, foods = ["lamb_ribs", "short_ribs"]},
		spiced = {say = "Ribs with spices all over. I want to sneeze once.", want = {what = ["ribs"], rub = [0.6, 99.0]}, foods = ["lamb_ribs", "short_ribs"]},
		sauced = {say = "Ribs, painted with sauce. They should stick to me.", want = {what = ["ribs"], sauce = [1.5, 99.0]}, foods = ["lamb_ribs", "short_ribs"]},
		both = {say = "Ribs. First the spices, then the sauce. I was told that is the order.", want = {what = ["ribs"], rub = [0.5, 99.0], sauce = [1.5, 99.0]}, foods = ["lamb_ribs", "short_ribs"], from = 3},
	}},
	steak = {coins = 9, word = "a steak", names = ["Slab", "Saddle", "Doorstep"], wishes = {
		rare = {say = "A steak, still red inside. It only has to have met the fire.", want = {what = ["steak"], core = [0.20, 0.62]}, foods = ["beef", "venison", "camel"], by = ["wanderer"]},
		through = {say = "A steak, done all the way. I want no secrets in there.", want = {what = ["steak"], core = [0.78, 1.45]}, foods = ["beef", "venison", "camel"]},
		seasoned = {say = "A steak that smells of more than steak.", want = {what = ["steak"], rub = [0.25, 99.0]}, foods = ["beef", "venison", "camel"]},
		large = {say = "One steak. As big as my hood.", want = {what = ["steak"], grams = [330.0, 99999.0]}, foods = ["beef", "venison", "camel"], by = ["wanderer"], from = 3, no = "My hood is bigger."},
	}},
	barbecue = {coins = 11, word = "a mixed barbecue", names = ["Feast", "Board", "Herd"], wishes = {
		mixed = {say = "I can't choose. Two kinds of meat on one board.", want = {what = ["barbecue"]}},
		herd = {say = "Three kinds of meat on one board. I will not share.", want = {what = ["barbecue"], sorts = [3, 99]}, by = ["wanderer"], from = 4},
	}},
	grilled = {coins = 8, word = "off the grill", names = ["Stripes", "Embers", "Grate"], wishes = {
		stripes = {say = "Something with stripes. I like my food in stripes.", want = {how = ["grill"]}, no = "I see no stripes."},
	}},
}
var orders := {
	lamb_ribs_spiced = ["Spiced lamb ribs", ["ribs"], ["lamb_ribs", "meat_rub"], ["Grill"]],
	lamb_ribs_sauced = ["Lamb ribs with sauce", ["ribs"], ["lamb_ribs", "bbq_sauce"], ["Grill"]],
	beef_ribs = ["Beef ribs", ["ribs"], ["short_ribs"], ["Grill"]],
	beef_ribs_sauced = ["Beef ribs with sauce", ["ribs"], ["short_ribs", "bbq_sauce"], ["Grill"]],
	steak = ["Beef steak", ["steak"], ["beef"], ["Grill"]],
	steak_spiced = ["Spiced steak", ["steak"], ["beef", "meat_rub"], ["Grill"]],
	steak_onion = ["Steak with onions", ["steak"], ["beef", "onion"], ["Grill"]],
	steak_mushroom = ["Steak with mushrooms", ["steak"], ["beef", "mushroom"], ["Grill"]],
	steak_venison = ["Venison steak", ["steak"], ["venison"], ["Grill"]],
	steak_camel = ["Camel steak", ["steak"], ["camel"], ["Grill"]],
	brisket = ["Brisket with sauce", ["grilled", "roast"], ["brisket", "bbq_sauce"], ["Grill"]],
	chicken_grilled = ["Chicken with sauce", ["grilled"], ["chicken", "bbq_sauce"], ["Grill"]],
	mixed_ribs = ["Ribs and sausages", ["barbecue"], ["lamb_ribs", "sausage"], ["Grill"]],
	mixed = ["Mixed barbecue", ["barbecue"], ["beef", "chicken", "sausage"], ["Grill"]],
}
## it brings ribs along: a grill with nothing to lay on it is a cold wind
var gift := {id = "grill", station = "grill", price = 90, look = "Crate", say = "A bed of coals with an iron blanket. The ribs came with it.", stands = Vector3(Places.GROUND.grill.at.x, 0.5, Places.GROUND.grill.at.y),
	makes = ["grilled", "ribs", "steak", "barbecue"], foods = ["lamb_rack", "short_ribs"], after = "blades"}

var cards := {
	# open: bars instead of a floor, so it holds nothing that runs. See grill/grate.gd
	grate = {called = "Grate", model = "Grate", file = FILE, own = OWN, mass = 4.0, sound = "iron", hangs = true, pool = true, bare = true, fries = true, keeps = true, open = true,
		solid = [{wall = [[0.266, 0.0072], [0.279, 0.0110], [0.288, 0.0157]], thick = 0.006, floor = 0.0072}], grips = [{rim = 0.290, y = 0.010}]},
	# flips: it goes under things and turns them over, in every pan, see input/jobs/pan_turn.gd
	grill_turner = {called = "Turner", flips = true, model = "Turner", file = FILE, own = OWN, mass = 0.42, sound = "iron", solid = [{box = Vector3(0, 0.0015, -0.006), half = Vector3(0.046, 0.0020, 0.052)}, {bar = Vector3(0, 0.014, 0.062), to = Vector3(0, 0.112, 0.235), r = 0.006},
			{bar = Vector3(0, 0.122, 0.270), to = Vector3(0, 0.147, 0.400), r = 0.0135}],
		grips = [{bar = Vector3(0, 0.142, 0.376), to = Vector3(0, 0.128, 0.310), r = 0.0135, back = Vector3(1, 0.1, 0), diag = 40.0}], carry = Vector3(4, 0, 0), points = 0.2, tray = Vector3(0.046, 0.003, 0.050)},
	serving_board = {called = "Serving board", model = "Board", file = FILE, own = OWN, mass = 0.9, sound = "wood", solid = [{can = 0.0, to_y = 0.0125, r = 0.160}, {box = Vector3(0, 0.0095, 0.196), half = Vector3(0.026, 0.0080, 0.032)}],
		grips = [{bar = Vector3(0, 0.0120, 0.222), to = Vector3(0, 0.0120, 0.190), r = 0.014, back = Vector3(0, 1, 0), diag = 80.0}, {rim = 0.165, y = 0.012}], tray = Vector3(0.126, 0.0125, 0.126), eaten = {how = "share"}},
	rub_bowl = {called = "Spice rub", model = "Rub_Bowl", heap = "Rub_Heap", file = FILE, own = OWN, mass = 0.22, sound = "wood", solid = [{can = 0.0, to_y = 0.044, r = 0.050}],
		grips = [{rim = 0.052, y = 0.032}], dry = "meat_rub", grain = "powder", pinch = 2.0, dust = Color(0.42, 0.135, 0.050)},
	bbq_pot = {called = "Barbecue sauce", model = "Sauce_Pot", file = "res://seafood/art/gear.glb", paint = "res://seafood/art/gear.png", mass = 1.1, sound = "clay", filled = [{bbq_sauce = 620.0}, 45.0], refills = true, sauces = true, look = Vector3(0.36, 0.22, 0.14),
		holds = [[0.004, 0.011], [0.060, 0.013], [0.071, 0.018], [0.082, 0.036], [0.0815, 0.066], [0.0725, 0.086]],
		solid = [{wall = [[0.074, 0.012], [0.082, 0.036], [0.0815, 0.066], [0.0745, 0.094]], thick = 0.010, floor = 0.011}], grips = [{rim = 0.086, y = 0.080}]},
}

## tomatoes and date syrup boiled down together, with a little pomegranate. What it tastes of stands in cooking/larder.gd
var drinks := {
	bbq_sauce = {colour = Color(0.34, 0.085, 0.030), tint = 12.0, thick = 0.85, fat = 0.0, cloud = 1.0, pulp = 0.1},
}
