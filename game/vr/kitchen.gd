class_name VrKitchen
extends Kitchen
## The same kitchen with a cook who has real hands. `flat` stays empty: nothing here needs a pointer.

## The pieces of the camp this small test has. The others are never built, so the headset has less to draw
const WITH := ["Tripod", "Liquids", "Cuts", "Pantry", "Slate", "Foods", "Soup things", "Morsels", "Counter", "Fire", "Tools", "Labels", "Day", "Woods", "Stations", "Strew"]

var source: VrSource


func bring_part(title: String) -> Node:
	return super(title) if title in WITH else null


func add_cook(who: int, seat: int, title: String) -> Cook:
	if who != me():
		return super(who, seat, title)
	var c := VrCook.new()
	c.source = source
	add_child(c)
	c.setup(self, who, seat, true)
	c.title = title
	cooks[who] = c
	view.use_camera(c.camera)
	cooks_changed.emit()
	return c
