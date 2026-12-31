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


const AT_IT := 3.2                # metres from the middle of the tripod, as long as nobody has begun, and
const AT_HOOKS := 1.8             # from the empty hooks: further away one looks at the cart for something else


func means(_hit: Dictionary) -> bool:
	var t_ := _travel()
	var there := false
	var eats := why_not() != ""                              # then only the legs themselves say why not
	for it in _things(t_):
		if not _is_there(t_, it):
			there = there or not (it == t_.pot and it.where == "chain") and (t_.packing or _near_by(it.global_position, AT_IT)) and _looked_at(t_, it)      # over the fire one wants to cook with it
			var hooks: Array = t_.hook_line(it) if it.where != "" and not eats else []
			there = there or hooks.size() == 2 and _near_by((hooks[0] + hooks[1]) * 0.5, AT_HOOKS) and Travel.off(f, hooks[0], hooks[1]) < 0.22
	if there and not eats:
		for it in _things(t_):
			if not _is_there(t_, it):
				t_.shows(it, "cart")
	return there


func _near_by(p: Vector3, close: float) -> bool:
	return f.cook.place.distance_to(flat(p)) < close
