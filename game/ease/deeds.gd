class_name Deeds
## What a press would do here, for the small line under the dot: "Pour into pot", "Cut carrot". Taking and putting down say nothing of their own,
## there the name of the thing is enough, and the outline shows where it goes. A new kind of work needs no line here: then its own title() is shown.
## "%s" is the name of what it is done to.

const SAYS := {
	# nothing to say
	"take": "", "put": "", "throw": "", "sure": "", "offer": "", "full": "", "reins": "", "reins_free": "", "tray": "", "more": "", "easy": "", "shove": "",
	"hot": "", "embers": "", "coins": "", "lantern": "Put out the light", "hold on": "", "stand": "", "claim": "Cook this",
	# the pot and what goes into it
	"pour": "Pour into %s", "stir": "Stir %s", "stir big": "Stir %s", "dip": "Fill %s", "dip out": "Fill from %s", "drop": "Drop into %s", "add": "Add %s", "cover": "Put on %s",
	"tip": "Tip into %s", "strew": "Sprinkle on %s", "sprinkle": "Sprinkle on %s", "scoop": "Scoop from %s", "empty": "Pour away", "raise": "Pour into %s", "draw": "Pour over %s",
	"taste": "Taste", "crack": "Crack into %s", "boil": "Boil in %s", "lower": "Lower into %s", "fill": "Fill %s", "lift": "Lift %s", "lay": "Lay on %s", "plate": "Put %s on the plate", "dish up": "Put on the plate",
	# with a blade
	"cut": "Cut %s", "cleave": "Chop %s", "chop": "Chop %s", "slice": "Slice %s", "carve": "Carve %s", "shave": "Shave %s", "away": "Sweep up", "sweep": "Sweep up", "bone": "Take out the bone",
	"open": "Open %s", "score": "Score %s", "smash": "Crush %s", "peel": "Peel %s", "crush": "Crush", "split": "Split %s", "saw": "Saw %s",
	# dough, bread, rice, meat
	"knead": "Knead %s", "roll": "Roll %s", "mix": "Mix", "stretch": "Stretch %s", "pull off": "Pull a piece off", "pinch off": "Pinch into %s", "pull": "Pull", "shake up": "Shake up %s",
	"turn over": "Turn over %s", "turn": "Turn %s", "spread": "Spread on %s", "scatter": "Scatter on %s", "squeeze": "Squeeze", "squash": "Press meat on", "grab": "Pull off with bread", "fold": "Roll up %s",
	"brush": "Brush %s", "wind": "Wind up", "press in": "Press in", "dust": "Dust %s", "slap": "Slap on", "tear": "Tear into %s", "pack": "Pack", "press": "Press", "serve": "Serve from %s",
	"flip": "Turn over", "flip once": "Flip", "take off": "Take off", "stack": "Lay on %s", "lay in": "Lay in %s", "handful": "Take a handful", "spear": "Put on the skewer", "thread": "Put on the skewer", "toss": "Toss", "loosen": "Loosen", "pinch": "Take a pinch",
	# fire, people, the rest
	"feed": "Feed", "fan": "Fan the coals", "coal": "Spread the coals", "light": "Light", "rake": "Rake the coals", "stove door": "Open for more fire", "spin": "Turn %s", "move": "Push closer or away", "push": "Push %s", "tend": "Turn or push", "give": "Give %s", "pet": "Pet",
}


## what is flat and hot: nobody drops anything into that
const FLAT := {"Iron plate": "Lay on the iron", "Bread iron": "Lay on the iron", "Grate": "Lay on the grate", "plate": "Lay on the plate"}


## `title`: what FlatHands.job says. `named`: what it is done to, see Names. `state`: a word more about that, see Names.inside()
static func line(title: String, named: String, state := "") -> String:
	var t := _line(title, named)
	return "%s, %s" % [t, state] if t and state else t


## is there nothing to say but what it is?
static func silent(title: String) -> bool:
	return SAYS.get(title, "x") in ["", "Give %s"]


static func _line(title: String, named: String) -> String:
	if title == "drop" and FLAT.has(named):
		return FLAT[named]
	var says: String = SAYS.get(title, title.left(1).to_upper() + title.substr(1))
	if says == "":
		return named
	if not says.contains("%s"):
		return says
	if named == "":                                          # "Pour into" nothing says nothing
		return "Lay down" if title == "lay" else says.get_slice(" ", 0)
	return says % (named.left(1).to_lower() + named.substr(1))
