class_name Grain
## What can lie loose in a vessel, one line each. A new one (barley, beans ...) needs a line here and nothing else.
##
## what     which of the four things that can be told apart by place: 0 grains, 1 meat, 2 green, 3 the rest
## dense    grams in a loose millilitre
## raw      its colour, sRGB
## done     and cooked
## look     0 long like rice, 1 round like lentils and peas, 2 fine as flour, 3 chickpeas: big, with a beak and a furrow
## size     how big its grains are beside rice
## drinks   grams of water one gram of it takes up until it is done
## dye      it colours the rest instead of lying in it: yellow or red, so strongly a gram in 100 g

const ALL := {
	rice = {what = 0, dense = 0.80, raw = Color(0.80, 0.735, 0.60), done = Color(0.90, 0.865, 0.775), look = 0, size = 1.0, drinks = 1.55},
	bulgur = {what = 0, dense = 0.75, raw = Color(0.66, 0.47, 0.25), done = Color(0.74, 0.56, 0.32), look = 1, size = 0.75, drinks = 1.5},
	lentils = {what = 0, dense = 0.80, raw = Color(0.78, 0.36, 0.14), done = Color(0.80, 0.55, 0.22), look = 1, size = 0.95, drinks = 1.8},
	peas = {what = 0, dense = 0.75, raw = Color(0.50, 0.56, 0.26), done = Color(0.47, 0.56, 0.22), look = 1, size = 1.6, drinks = 0.4},
	chickpeas = {what = 0, dense = 0.78, raw = Color(0.74, 0.60, 0.38), done = Color(0.86, 0.71, 0.42), look = 3, size = 1.0, drinks = 1.0},
	flour = {what = 0, dense = 0.55, raw = Color(0.86, 0.82, 0.73), done = Color(0.82, 0.74, 0.58), look = 2, size = 1.0, drinks = 0.6},
	lump = {what = 0, dense = 0.90, raw = Color(0.90, 0.84, 0.70), done = Color(0.86, 0.77, 0.57), look = 2, size = 1.0, drinks = 0.6},      # flour nobody stirred in
	# ---- what a soup makes by itself: egg that was stirred into it, cream that has split, black flakes off the bottom, crumbs of what has cooked too long
	egg_white = {what = 3, dense = 0.90, raw = Color(0.94, 0.88, 0.70), done = Color(0.97, 0.94, 0.85), look = 0, size = 1.0, drinks = 0.0},
	egg_yolk = {what = 3, dense = 0.90, raw = Color(0.94, 0.62, 0.14), done = Color(0.96, 0.76, 0.32), look = 0, size = 1.0, drinks = 0.0},
	cream = {what = 3, dense = 0.90, raw = Color(0.90, 0.89, 0.83), done = Color(0.90, 0.89, 0.83), look = 0, size = 1.0, drinks = 0.0},
	burnt = {what = 3, dense = 0.60, raw = Color(0.07, 0.05, 0.04), done = Color(0.07, 0.05, 0.04), look = 0, size = 1.0, drinks = 0.0},
	potato = {what = 3, dense = 0.90, raw = Color(0.90, 0.83, 0.60), done = Color(0.93, 0.86, 0.64), look = 1, size = 1.0, drinks = 0.0},
	pumpkin = {what = 3, dense = 0.90, raw = Color(0.92, 0.56, 0.14), done = Color(0.92, 0.58, 0.16), look = 1, size = 1.0, drinks = 0.0},
	carrot = {what = 3, dense = 0.90, raw = Color(0.90, 0.46, 0.10), done = Color(0.90, 0.50, 0.14), look = 1, size = 1.0, drinks = 0.0},
	beetroot = {what = 3, dense = 0.90, raw = Color(0.48, 0.05, 0.14), done = Color(0.52, 0.10, 0.18), look = 1, size = 1.0, drinks = 0.0},
	tomato = {what = 3, dense = 0.95, raw = Color(0.78, 0.16, 0.06), done = Color(0.80, 0.24, 0.08), look = 0, size = 1.0, drinks = 0.0},
	zucchini = {what = 3, dense = 0.90, raw = Color(0.74, 0.76, 0.42), done = Color(0.70, 0.70, 0.36), look = 1, size = 1.0, drinks = 0.0},
	aubergine = {what = 3, dense = 0.90, raw = Color(0.60, 0.48, 0.28), done = Color(0.56, 0.44, 0.24), look = 1, size = 1.0, drinks = 0.0},
	carp = {what = 1, dense = 0.90, raw = Color(0.88, 0.76, 0.66), done = Color(0.95, 0.91, 0.82), look = 0, size = 1.0, drinks = 0.0},
	chicken = {what = 1, dense = 0.90, raw = Color(0.86, 0.68, 0.58), done = Color(0.90, 0.82, 0.66), look = 0, size = 1.0, drinks = 0.0},
	lamb = {what = 1, dense = 0.95, raw = Color(0.56, 0.17, 0.12), done = Color(0.40, 0.245, 0.15), look = 0, size = 1.0, drinks = 0.0},
	beef = {what = 1, dense = 0.95, raw = Color(0.50, 0.12, 0.09), done = Color(0.36, 0.215, 0.13), look = 0, size = 1.0, drinks = 0.0},
	tail_fat = {what = 1, dense = 0.90, raw = Color(0.80, 0.68, 0.58), done = Color(0.72, 0.58, 0.38), look = 0, size = 1.0, drinks = 0.0},
	parsley = {what = 2, dense = 0.30, raw = Color(0.20, 0.36, 0.09), done = Color(0.18, 0.24, 0.07), look = 0, size = 1.0, drinks = 0.0},
	dill = {what = 2, dense = 0.25, raw = Color(0.23, 0.40, 0.12), done = Color(0.19, 0.25, 0.08), look = 0, size = 1.0, drinks = 0.0},
	mint = {what = 2, dense = 0.25, raw = Color(0.16, 0.36, 0.13), done = Color(0.16, 0.21, 0.08), look = 0, size = 1.0, drinks = 0.0},
	onion = {what = 3, dense = 0.60, raw = Color(0.83, 0.76, 0.64), done = Color(0.76, 0.62, 0.37), look = 0, size = 1.0, drinks = 0.0},
	garlic = {what = 3, dense = 0.60, raw = Color(0.86, 0.80, 0.66), done = Color(0.78, 0.64, 0.38), look = 0, size = 1.0, drinks = 0.0},
	walnut = {what = 3, dense = 0.50, raw = Color(0.55, 0.36, 0.20), done = Color(0.44, 0.27, 0.14), look = 0, size = 1.0, drinks = 0.0},
	tomato_paste = {what = 0, dense = 1.1, raw = Color(0.62, 0.10, 0.04), done = Color(0.55, 0.11, 0.04), look = 2, size = 1.0, drinks = 0.0, dye = Color(0.0, 0.16, 0.05, 0.0)},
	pomegranate_molasses = {what = 0, dense = 1.3, raw = Color(0.20, 0.05, 0.03), done = Color(0.20, 0.05, 0.03), look = 2, size = 1.0, drinks = 0.0, dye = Color(0.0, 0.08, 0.10, 0.02)},
	saffron = {what = 0, dense = 1.0, raw = Color(0.86, 0.42, 0.05), done = Color(0.86, 0.42, 0.05), look = 2, size = 1.0, drinks = 0.0, dye = Color(2.0, 0.0, 0.0, 0.0)},
}


static func line(kind: String) -> Dictionary:
	return ALL.get(kind, ALL.rice)
