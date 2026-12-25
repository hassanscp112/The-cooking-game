class_name Taste
## From what is in the bowl to the face in the hood. This is the only place that decides it.
## The limits are a first guess so that every face can be tried. How food is judged is Hassan's to design.

const TOO_HOT := 0.80
const COLD := 0.25
const TOO_SALTY := 0.60
const BURNT := 0.35


## dish: amount, heat, salt, burnt, thick, fat, parts {name: share}. What is missing counts as fine.
static func face_for(dish: Dictionary) -> String:
	if dish.is_empty() or dish.get("amount", 1.0) < 0.05:
		return "unsure"
	if dish.get("heat", 0.5) > TOO_HOT:
		return "hot"
	if dish.get("burnt", 0.0) > BURNT:
		return "disgusted"
	if dish.get("salt", 0.0) > TOO_SALTY:
		return "salty"
	var things := 0
	for share: float in (dish.get("parts", {}) as Dictionary).values():
		things += int(share > 0.05)
	if things < 2 and not dish.get("alone", false) or dish.get("heat", 0.5) < COLD:
		return "unsure"
	return "delighted"


## what it does with the rest: spits, half, all or bounce, as in game/evening/
static func eats(face: String) -> String:
	return {delighted = "bounce", disgusted = "spits"}.get(face, "all")
