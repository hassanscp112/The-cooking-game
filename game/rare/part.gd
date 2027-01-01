extends RefCounted
## What grows, hides or swims where hardly anybody gets to: only people who were there bring it, see fame/specials.gd. No crate holds it, no shop
## sells it. README.md says how each of them behaves.
## The cloudberries are strewn by the handful like olives: pizza/strewn.gd.

var title := "Rare"

const R := "res://rare/rare.glb"
const SHAPES := preload("res://rare/shapes.gd")

var shapes := SHAPES.ALL
var cards := {
	# the white truffle of the desert, as big as a fist
	desert_truffle = {model = "Desert_Truffle", file = R, called = "Desert truffle", mass = 0.15, sound = "soft", solid = [{egg = Vector3(0, 0.030, 0), half = Vector3(0.049, 0.031, 0.042)}], grips = [{ball = Vector3(0, 0.032, 0), r = 0.041}], food = true, goes_in = true, palm = 14.0},
	# a piece of a great comb, both layers
	honeycomb = {model = "Honeycomb", file = R, called = "Wild honeycomb", mass = 0.16, sound = "soft", solid = [{box = Vector3(0, 0.0166, 0.0), half = Vector3(0.0440, 0.0160, 0.0350)}], grips = [{ball = Vector3(0, 0.014, 0.002), r = 0.036, lean = 0.1}], food = true, goes_in = true, palm = 14.0},
	red_prawn = {model = "Red_Prawn", file = R, called = "Red prawn", own = "res://seafood/shrimp.gd", big = 1.5, mass = 0.057, sound = "soft", food = true, goes_in = true,
		solid = [{box = Vector3(0, 0, -0.015), half = Vector3(0.0150, 0.0160, 0.045)}],
		grips = [{bar = Vector3(0, 0, -0.022), to = Vector3(0, 0, 0.014), r = 0.0165, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-10, 0, 0), lay = Vector3(0, 0, 90)},
	vanilla = {model = "Vanilla", file = R, called = "Vanilla pod", mass = 0.006, sound = "soft", solid = [{bar = Vector3(-0.004, 0.0055, -0.086), to = Vector3(0.002, 0.0055, 0.0), r = 0.0055}, {bar = Vector3(0.002, 0.0055, 0.0), to = Vector3(0.008, 0.0060, 0.078), r = 0.0055}],
		grips = [{bar = Vector3(0.0005, 0.0056, -0.030), to = Vector3(0.0040, 0.0056, 0.020), r = 0.0078, back = Vector3(0, 1, 0), diag = 62.0, any = true}], food = true, goes_in = true, palm = 14.0},
	cloudberry = {own = "res://pizza/handful.gd", called = "Cloudberries", mass = 0.05, sound = "soft", food = true, goes_in = true, palm = 14.0, solid = [{egg = Vector3(0, 0.016, 0), half = Vector3(0.036, 0.018, 0.036)}], grips = [{ball = Vector3(0, 0.014, 0), r = 0.030}]},
}

## how they take the knife
var foods := {
	desert_truffle = {axis = 1, hard = 0.003, skins = 0, snap = 0.9, glide = 0.8, saw = false, opens = 0.04, falls = 0.9, out = Color(0.86, 0.76, 0.54), juice = 0.10, density = 950.0, spray = 0.0, sound = "soft", browns = 0.6, dark = Color(0.44, 0.27, 0.13), light = Color(0.88, 0.68, 0.40), paint = "res://rare/desert_truffle.png"},
	honeycomb = {axis = 2, hard = 0.001, skins = 0, snap = 1.0, glide = 0.7, saw = false, opens = 0.03, falls = 0.5, out = Color(0.86, 0.50, 0.10), juice = 0.80, density = 850.0, spray = 0.0, sound = "soft", gloss = 0.7, stain = Color(0.62, 0.34, 0.07), browns = 0.35, dark = Color(0.34, 0.15, 0.04), light = Color(0.80, 0.46, 0.12), paint = "res://rare/honeycomb.png"},
	red_prawn = {axis = 2, hard = 0.001, skins = 1, snap = 1.0, glide = 1.0, saw = false, opens = 0.05, falls = 0.8, out = Color(0.86, 0.46, 0.28), juice = 0.60, density = 1030.0, spray = 0.0, sound = "soft", browns = 1.0, dark = Color(0.64, 0.24, 0.10), light = Color(0.92, 0.66, 0.46), paint = "res://rare/red_prawn.png"},
	vanilla = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 0.8, saw = false, opens = 0.02, falls = 0.2, out = Color(0.42, 0.25, 0.12), juice = 0.15, density = 800.0, spray = 0.0, sound = "soft", gloss = 0.5, browns = 0.3, dark = Color(0.07, 0.04, 0.025), light = Color(0.24, 0.14, 0.08), paint = "res://rare/vanilla.png"},
}

## how they are drawn on the slate, if ever a crate holds one
var chalk := {
	desert_truffle = {picture = ["...##..", "..####.", ".######", "#######", "######.", ".####..", "......."], colour = Color(0.90, 0.80, 0.60), order = 3.45},
	honeycomb = {picture = ["..#.#..", ".#.#.#.", ".#.#.#.", "#.#.#.#", "#.#.#.#", ".#.#.#.", "..#.#.."], colour = Color(0.90, 0.58, 0.14), order = 7.45},
	red_prawn = {picture = [".####..", "######.", "##...#.", "#......", "##.....", ".##.##.", "..####."], colour = Color(0.82, 0.24, 0.14), order = 1.9},
	vanilla = {picture = ["......#", ".....##", "....##.", "...##..", "..##...", ".##....", ".#....."], colour = Color(0.46, 0.30, 0.20), order = 7.9},
	cloudberry = {picture = ["..##...", ".####..", "######.", ".#####.", "..#####", "...###.", "......."], colour = Color(0.94, 0.58, 0.16), order = 5.9},
}

## and how they colour a soup, see liquid/brew.gd
var drinks := {
	desert_truffle = {colour = Color(0.80, 0.66, 0.40), tint = 5.0, thick = 0.3, fat = 0.1, cloud = 0.8, rich = 0.8},
	honeycomb = {colour = Color(0.80, 0.46, 0.10), tint = 3.0, thick = 0.75, fat = 0.0, cloud = 0.3, rich = 0.0},      # wild honey is darker than that of the village
	red_prawn = {colour = Color(0.88, 0.42, 0.18), tint = 3.6, thick = 0.2, fat = 0.8, cloud = 0.6, rich = 2.5, eye = Color(0.94, 0.30, 0.06)},
	cloudberry = {colour = Color(0.94, 0.54, 0.10), tint = 8.0, thick = 1.1, fat = 0.0, cloud = 0.9, rich = 0.0},
	vanilla = {colour = Color(0.56, 0.38, 0.20), tint = 3.0, thick = 0.0, fat = 0.0, cloud = 0.3, rich = 0.0},
}
