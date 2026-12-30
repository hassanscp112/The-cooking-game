extends TripodJob
## Off to somewhere else: tripod and pot go onto the cart, in one go. Look at a leg of the tripod, or at the empty hooks on the cart. See travel/tripod_job.gd


func _init() -> void:
	packs = true


func word() -> String:
	return "Pack the tripod"


func why_not() -> String:
	var t_ := _travel()
	return "Somebody is still waiting for soup" if t_ and t_.home() and not t_.nobody_eats() else ""


func _may(t_: Travel) -> bool:
	return super(t_) and t_.may_pack() and t_._ever


func means(_hit: Dictionary) -> bool:
	var t_ := _travel()
	var there := false
	for it in _things(t_):
		if not _is_there(t_, it):
			there = there or not (it == t_.pot and it.where == "chain") and _looked_at(t_, it)      # over the fire one wants to cook with it
			there = there or it.where != "" and t_.hook_line(it).size() == 2 and Travel.off(f, t_.hook_line(it)[0], t_.hook_line(it)[1]) < 0.22
	if there:
		for it in _things(t_):
			if not _is_there(t_, it):
				t_.shows(it, "cart")
	return there
