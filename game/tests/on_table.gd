class_name OnTable
## For the tests: the ladle waits in the big pot over the fire; what is checked on the cart needs it on the table


static func ladle(k: Kitchen) -> void:
	for it in k.items:
		if it.kind == "ladle":
			if it.inside:
				it.inside.cargo.erase(it)
				it.inside = null
			it.home = it.get_meta("on_table", it.home)
			it.settle()
			k.go_home(it)
