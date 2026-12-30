extends TripodJob
## The tripod comes to stand, and the pot hangs from it: over the first fire, and wherever the cart has come to. Look at what lies on the cart, or at the
## outline of where it will stand. See travel/tripod_job.gd


func word() -> String:
	return "Set up the tripod"


func why_not() -> String:
	var t_ := _travel()
	return "" if t_ == null or t_.stands_here() else "First the fire" if t_.home() else "There is no room for it here"


func means(_hit: Dictionary) -> bool:
	var t_ := _travel()
	if t_.rolls.on or t_.rolls.path:                        # here it is nearly home
		return false
	var there := _things(t_).any(func(it: Item) -> bool: return not _is_there(t_, it) and _looked_at(t_, it))
	if t_.poles.where != "stand" and t_.stands_here():
		there = there or Travel.off(f, t_.spot() + Vector3.UP * 0.2, t_.spot() + Vector3.UP * 1.8) < 0.45
	elif t_.stands() and t_.pot.where != "chain":
		there = there or Travel.off(f, t_.spot() + Vector3.UP * 0.3, t_.spot() + Vector3.UP * 1.0) < 0.30
	if there and t_.stands_here():
		for it in _things(t_):
			if not _is_there(t_, it):
				t_.shows(it, _place(it))
	return there
