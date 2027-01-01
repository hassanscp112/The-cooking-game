class_name VrKitchen
extends Kitchen
## The same kitchen with a cook who has real hands. `flat` stays empty: nothing here needs a pointer.

## The pieces of the camp this small test has. The others are never built, so the headset has less to draw
const WITH := ["Tripod", "CampPot", "Liquids", "Cuts", "Pantry", "Slate", "Foods", "Soup things", "Morsels", "Counter", "Fire", "Tools", "Labels", "Day", "Woods", "Stations", "Strew", "Trays"]

var source: VrSource


## what rolls or falls stops at a hand, too
func _process(dt: float) -> void:
	super(dt)
	for it in items:
		if it.collision_mask == 1 | Item.LAYER:
			it.collision_mask |= VrSolid.GUARD


## What was forgotten on the ground comes back to its place, but not into your arms: it waits until they are gone
func go_home(it: Item) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = VrSolid.HANDS
	q.margin = 0.03
	for c in it.get_children():
		if c is CollisionShape3D and c.shape:
			q.shape = c.shape
			q.transform = it.home.translated(Vector3(0, 0.12, 0)) * (c as CollisionShape3D).transform
			if get_world_3d().direct_space_state.intersect_shape(q, 1):
				it._lost = it.stays() - 0.5
				return
	super(it)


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
