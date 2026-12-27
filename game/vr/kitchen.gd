class_name VrKitchen
extends Kitchen
## The same kitchen with a cook who has real hands. `flat` stays empty: nothing here needs a pointer.

## The pieces of the camp this small test has. The others are never built, so the headset has less to draw
const WITH := ["Tripod", "Liquids", "Cuts", "Pantry", "Slate", "Foods", "Soup things", "Morsels", "Counter", "Fire", "Tools", "Labels", "Day", "Woods", "Stations", "Strew", "Trays"]

var source: VrSource


## what rolls or falls stops at a hand, too
func _process(dt: float) -> void:
	super(dt)
	for it in items:
		if it.collision_mask == 1 | Item.LAYER:
			it.collision_mask |= VrSolid.GUARD
			it.continuous_cd = true                            # a mushroom thrown down fell through the ground


## The board's corner lies under the tool rest: a hand that goes through everything never noticed. Here it couldn't be lifted, so it lies this much beside it
const ASIDE := Vector3(0.028, 0, 0)


func _lay_table() -> void:
	super()
	var board: Item = of("board")[0]
	var on: Vector3 = board.card.tray
	for p: Array in _laid:
		var it := thing(p[1])
		var q := board.global_transform.affine_inverse() * it.global_position
		if it != board and absf(q.x) < on.x and absf(q.z) < on.z and q.y > 0.0 and q.y < 0.10:
			_aside(it, p)
	for p: Array in _laid:
		if thing(p[1]) == board:
			_aside(board, p)


func _aside(it: Item, laid: Array) -> void:
	laid[2] = (laid[2] as Transform3D).translated(ASIDE)
	it.home.origin += ASIDE
	it.global_transform.origin += ASIDE
	it.reset_physics_interpolation()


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
