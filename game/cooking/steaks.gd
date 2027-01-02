class_name Steaks
## Meat that is a meal by itself, in one piece off a fire: a steak, ribs, and a board with several kinds of it. Dish asks here what to call it.
## Nobody has to follow steps for it: it is a steak because it is a large piece of beef that somebody seared, whatever fire that was.
##
## What a dish says besides:
##   also     what it is as well, see Dish.is_a()
##   core     how done the meat is inside, 0 raw to 1 done and 2 far too long
##   rub      grams of spices on 100 g of it, by what one sees, salt not counted
##   sauce    millilitres of sauce on 100 g of it
##   sorts    so many kinds of meat

const RARE := 0.20               # warm and red inside. Less is raw, seared or not
const PINK := 0.45               # and from here on pink
const LAMB := 0.42               # lamb is better with a little more
const SEARED := 0.18             # so brown it has to be all over: what makes anybody ill sits on the outside
const LARGE := 0.090             # kilos: a steak fills a hand
const MOST := 0.38               # so much of the plate, and the plate is called after it
const SOME := 0.13               # and so much of it at least has to be of each kind on a mixed board
const FIRES := ["grill", "coals", "pan", "spit", "oven", "fireside"]
const TOUGH := ["brisket", "short_ribs", "beef_shank", "lamb_shank", "patty", "cut_patty", "mince", "sausage", "sujuk"]      # these want their time
const NO_SAUCE := ["water", "broth", "glaze", "oil", "dihn", "sesame_oil", "starch", "lemon_juice", "burnt", "mush"]


static func is_ribs(kind: String) -> bool:
	return kind.ends_with("_ribs") or kind == "lamb_rack"


## beef and what is like it, off the bone or with one
static func is_beef(kind: String) -> bool:
	return Larder.SAME.get(kind, kind) in ["beef", "venison", "camel"] and kind not in TOUGH


## May one eat this though it isn't done all through? `b`: a bite, see Morsel.bite()
static func may_be_pink(b: Dictionary) -> bool:
	if not b.mix.is_empty() or b.how not in FIRES or b.brown < SEARED or b.kind in TOUGH or is_ribs(b.kind) and b.kind != "lamb_rack":
		return false
	return b.done >= RARE and is_beef(b.kind) or b.done >= LAMB and Larder.SAME.get(b.kind, b.kind) in ["lamb", "lamb_ribs"] and b.kind != "lamb"


static func is_meat(kind: String) -> bool:
	return Larder.SAME.get(kind, kind) in Judge.GROUPS.meat and Larder.SAME.get(kind, kind) != "tail_fat"


## is there anything to ask about in the middle of it? Meat and fish, not what was dried or minced so fine that it is done at once
static func has_inside(kind: String) -> bool:
	return (is_meat(kind) or Larder.SAME.get(kind, kind) in Judge.GROUPS.fish) and kind not in ["pastirma", "slices", "shavings"]


static func name_it(out: Dictionary, bites: Array) -> void:
	if out.how not in FIRES:
		return
	var all := 0.001
	var steak := 0.0
	var ribs := 0.0
	var meat := 0.0
	var core := 0.0
	var rub := 0.0
	var sauce := 0.0
	var large := false
	var sorts := {}
	for b: Dictionary in bites:
		var g: float = b.grams
		all += g
		for k: String in b.get("rubbed", {}):
			rub += float(b.rubbed[k])
		for k: String in b.soaked:
			if Larder.has(k) and Larder.line(k).flows and k not in NO_SAUCE:
				sauce += float(b.soaked[k])
		if not is_meat(b.kind) or b.how not in FIRES:
			continue
		meat += g
		core += g * float(b.done)
		if is_ribs(b.kind):
			ribs += g
		elif is_beef(b.kind) and b.mix.is_empty() and float(b.get("fine", 0.0)) < 0.3:      # chopped small it is minced meat
			steak += g
			large = large or g >= LARGE * 1000.0 or out.how == "grill" and b.size >= 0.05      # cut up on the board by somebody who means well
		var sort := "ribs" if is_ribs(b.kind) else "steak" if is_beef(b.kind) else str(Larder.SAME.get(b.kind, b.kind))
		sorts[sort] = float(sorts.get(sort, 0.0)) + g
	if meat < all * MOST:
		return
	out.core = core / meat
	out.rub = rub * 100.0 / all
	out.sauce = sauce * 100.0 / all
	out.sorts = sorts.values().filter(func(g: float) -> bool: return g >= all * SOME).size()
	var was: String = out.what
	if out.sorts >= 2 and out.how != "pan":
		out.what = "barbecue"
	elif ribs >= all * MOST:
		out.what = "ribs"
	elif steak >= all * MOST and large and out.get("crisp", 0.0) < 0.35 and out.how not in ["spit", "oven"]:
		out.what = "steak"
	if out.what != was:
		out.also = [was]


## One word for how far it is, as one sees it on the cut: for the name under the dot. "" for what has no inside to ask about
static func word(kind: String, done: float, brown: float, black: float) -> String:
	if black > 0.45:
		return "burnt"
	if done < 0.04 and brown < 0.05:
		return "raw"
	if is_beef(kind) or kind == "lamb_rack":
		return "raw inside" if done < RARE or done < Dish.SAFE and brown < SEARED else "rare" if done < PINK else "pink inside" if done < Dish.DONE else "done" if done < Dish.OVER else "dry"
	return "raw inside" if done < Dish.SAFE else "nearly done" if done < Dish.DONE else "done" if done < Dish.OVER else "dry"
