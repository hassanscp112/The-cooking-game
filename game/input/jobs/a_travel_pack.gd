extends TripodJob
## Off to somewhere else: tripod and pot go onto the cart, in one go. Look at a leg of the tripod, or at the empty hooks on the cart. Only
## while the sign on the cart says ROAD, see travel/sign.gd. And travel/tripod_job.gd


func _init() -> void:
	packs = true


func word() -> String:
	return "Pack the tripod"


func why_not() -> String:
	var t_ := _travel()
	var g := t_.kitchen.get_node_or_null("Guests") as Guests if t_ else null
	return "Somebody is just bringing you a cart" if g and t_.home() and g.who.values().any(func(o: Traveler) -> bool: return o.gift == "kitchen") else ""      # all others go on, or eat up first: see Travel.breaks_up()


func _may(t_: Travel) -> bool:
	return super(t_) and t_.may_pack() and t_._ever


const AT_IT := 3.2                # metres from the middle of the tripod, as long as nothing of it is on the cart yet, and
const AT_HOOKS := 1.8             # from the empty hooks: further away one looks at the cart for something else


func means(_hit: Dictionary) -> bool:
	var t_ := _travel()
	var there := false
	var eats := why_not() != ""                              # then only the legs themselves say why not
	var begun := _things(t_).any(func(it: Item) -> bool: return _is_there(t_, it))
	for it in _things(t_):
		if not _is_there(t_, it):
			there = there or not (it == t_.pot and it.where == "chain") and (begun or _near_by(it.global_position, AT_IT)) and _looked_at(t_, it)      # over the fire one wants to cook with it
			var hooks: Array = t_.hook_line(it) if it.where != "" and not eats else []
			there = there or hooks.size() == 2 and _near_by((hooks[0] + hooks[1]) * 0.5, AT_HOOKS) and Travel.off(f, hooks[0], hooks[1]) < 0.22
	if there and not eats:
		for it in _things(t_):
			if not _is_there(t_, it):
				t_.shows(it, "cart")
	return there


func _near_by(p: Vector3, close: float) -> bool:
	return f.cook.place.distance_to(flat(p)) < close
