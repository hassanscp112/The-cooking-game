class_name OnTable
## For the tests: the ladle waits in the big pot over the fire; what is checked on the cart needs it on the table.
## And the pot on the cart holds only water, where most checks want soup with pieces


## `along`: so much further along the edge, away from the bowl beside the pan
static func ladle(k: Kitchen, along := 0.0) -> void:
	for it in k.items:
		if it.kind == "ladle":
			if it.inside:
				it.inside.cargo.erase(it)
				it.inside = null
			it.home = (it.get_meta("on_table", it.home) as Transform3D).translated(Vector3(along, 0, 0))
			it.settle()
			k.go_home(it)


static func soup(k: Kitchen) -> void:
	var l: Liquids = k.get_node("Liquids")
	for it in k.items:
		if it.kind == "pot":
			l.brews[it.id] = Brew.new({"broth": 6700.0, "#carrot": 16, "#potato": 18, "#meat": 15, "#green": 13}, 97.0)
			if l.flows.has(it.id):
				l.flows[it.id].begin(l.brews[it.id].colour())
			l._changed = true
