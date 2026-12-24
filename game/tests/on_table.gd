class_name OnTable
## For the tests: the ladle waits in the big pot over the fire; what is checked on the cart needs it on the table


static func ladle(k: Kitchen) -> void:
	for it in k.items:
		if it.kind == "ladle":
			if it.inside:
				it.inside.cargo.erase(it)
				it.inside = null
			it.home = Transform3D(Basis(Vector3.UP, -PI / 2 + 0.08) * Basis.from_euler(it.card.lay * PI / 180.0), Vector3(0.02, Kitchen.TOP + 0.054, -0.62))
			it.settle()
			k.go_home(it)
