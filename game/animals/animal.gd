class_name Animal
extends Item
## A whole animal, ready for the kitchen: no head, no wool, nothing inside. It is only what its parts hang on, each of them a Limb. It is carried
## with both hands, a bird with one, lies on the cart, the bench or a table, or turns on the spit with the bar through it.
## Its zero is the middle of the bar, its -z goes to the neck, +y is its back. When the last part is off, nothing is left of it.

var limbs: Array[Limb] = []                  # in the order of its plan. null: that one is off
var plan: Array = []                         # see animals.gd, PLANS
var seat_on: Node3D                          # the place on the spit it turns with, or null
var slide := 0.0                             # where along the bar that place is, it moves over for others
var fire := 0.0                              # how hot it is right now
var _new: MeshInstance3D                     # all of it in one piece, as long as nobody has touched it

static var _news := {}                       # kind -> its mesh in one piece
static var _news_paint := {}


func _dress() -> void:
	card = Cards.all[kind]
	plan = Animals.plan(kind)
	ShapeMath.add_bodies(card.solid, self)
	skin = Paint.part(card.file, card.model)                 # the cords that hold it on the bar
	skin.material_override = Paint.mat(card.paint)
	skin.visible = false
	add_child(skin)
	_wide = 0.30 if card.has("two") else 0.10
	process_priority = -1                                    # before its parts, after nothing: the spit asks for itself
	limbs.resize(plan.size())


func shapes_middle() -> Vector3:
	return card.solid[0].box


func settle() -> void:
	super.settle()
	collision_layer = 0                                      # one takes hold of a part, never of the thing they hang on
	if seat_on:
		freeze = true
		collision_mask = 0
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for l in limbs:
		if is_instance_valid(l) and l.on_body == self:
			l.settle()


func hold_changed() -> void:
	super.hold_changed()
	var a := Animals.at(kitchen)
	if a == null:
		return
	if holders:
		a.taken(self)
	elif mine():
		a.put_down(self)


## it goes for good, whoever says so: the spit must not keep turning it
func _exit_tree() -> void:
	var a := Animals.at(kitchen) if is_queued_for_deletion() and is_instance_valid(kitchen) and kitchen.is_inside_tree() else null
	if a:
		a.taken(self)
		a.all.erase(self)


## Those of the cart hop back there from the open ground. A fish of two metres has no place of its own: it stays where somebody left it
func _physics_process(dt: float) -> void:
	if card.has("flat") and Item.near_ground(global_position) and stays() > 3.0:      # not in deep water: from there it comes back to where it was last
		home = global_transform
	super._physics_process(dt)


## somebody fought a minute for it: it never just goes away
func one_of_many() -> bool:
	return not card.has("flat") and super()


func _process(_dt: float) -> void:
	if seat_on and is_instance_valid(seat_on):
		global_transform = seat_on.global_transform.orthonormalized()


## One hand in front, one behind, from whatever side one comes: never both on the same pair of legs. The grips are fore, fore, hind, hind, see part.gd
func easy_grip(side: float, near: Vector3, arm: Vector3, at := global_transform) -> Transform3D:
	if card.grips.size() < 4:
		return super(side, near, arm, at)
	var hind := near.z > 0.0 if absf(near.z) > 0.04 else side < 0.0
	var g: Dictionary = card.grips[(2 if hind else 0) + (0 if arm.x > 0.0 else 1)]
	var one := card.duplicate()
	one.grips = [g]
	return Grips.easy(one, side, (g.bar + g.to) * 0.5, arm, at.basis.inverse() * Vector3.UP)


## how it swims, for Bits: the middle it hangs on, half its height, half its length, how wide it is for the others, how far its middle is under the top
func swims_as() -> Dictionary:
	var s := AnimalPots.half(self)
	return {mid = card.solid[0].box, flat = s.y, long = s.z * AnimalPots.SLIM, size = (s.x + s.z * AnimalPots.SLIM) * 0.5, ride = s.y * (-0.25 if s.z < 0.25 else 0.12),
		stand = AnimalPots.leaning(global_basis.get_euler().y, AnimalPots.leans(self)), bulk = kilos() * 950.0}


func set_wet(yes: bool) -> void:
	for l: Variant in limbs:
		if is_instance_valid(l) and l.on_body == self:
			l.set_wet(yes)


## its parts that are still on it
func here() -> Array[Limb]:
	var out: Array[Limb] = []
	for l: Variant in limbs:
		if is_instance_valid(l) and l.on_body == self:
			out.append(l)
	return out


func kilos() -> float:
	var g := 0.0
	for l in limbs:
		if is_instance_valid(l):
			g += l.mass
	return g


func left_on() -> int:
	return limbs.reduce(func(n: int, l: Variant) -> int: return n + int(is_instance_valid(l) and l.on_body == self), 0)


## raw, whole, and no fire has seen it?
func is_new() -> bool:
	for l: Variant in limbs:
		if not is_instance_valid(l) or l.on_body != self or l.crust.touched or afloat or l.soft() > 0.0 or l.lump != Foods.whole(l.kind) or l.form != Basis():
			return false
	return true


## one mesh instead of nine: ten of them lie there, and nobody looks at their joints
func fold(on: bool) -> void:
	if on == (_new != null and _new.visible):
		return
	if on and _new == null:
		_new = MeshInstance3D.new()
		_new.mesh = one_piece(kind)
		_new.material_override = _news_paint[kind].duplicate()  # each of two chickens catches light by itself
		add_child(_new)
	_new.visible = on
	for l: Variant in limbs:
		if is_instance_valid(l) and l.on_body == self:
			l.skin.visible = not on


## the skins of all its parts. The cut faces between them lie inside and are left out
static func one_piece(what: String) -> ArrayMesh:
	if _news.has(what):
		return _news[what]
	var parts := Animals.plan(what)
	if Cards.all[what].has("whole"):                         # it has a skin without joints
		var n_ := Paint.part(Cards.all[what].file, Cards.all[what].whole)
		_news[what] = n_.mesh
		n_.free()
		_news_paint[what] = _look_of(parts[0].kind)
		_news_paint[what].set_shader_parameter("paint", load(Cards.all[what].coat))
		return _news[what]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var t := PackedInt32Array()
	for p: Dictionary in parts:
		var about: Dictionary = Foods.ALL[p.kind]
		var part := Paint.part(Cards.all[p.kind].file, Cards.all[p.kind].model)
		var a := part.mesh.surface_get_arrays(0)
		part.free()
		var from := v.size()
		var sheet: Vector4 = about.sheet
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			v.append(p.at * a[Mesh.ARRAY_VERTEX][i])
			n.append(p.at.basis * a[Mesh.ARRAY_NORMAL][i])
			u.append(Vector2(sheet.x, sheet.y) + uv[i] * Vector2(sheet.z, sheet.w))
		var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, tri.size(), 3):
			if uv[tri[i]].x > -0.5:
				for k in 3:
					t.append(from + tri[i + k])
	var core := Paint.part(Cards.all[parts[0].kind].file, what.capitalize() + "_core")      # and what shows between them, where two don't quite meet
	var c := core.mesh.surface_get_arrays(0)
	core.free()
	for i: int in c[Mesh.ARRAY_INDEX]:
		t.append(v.size() + i)
	v.append_array(c[Mesh.ARRAY_VERTEX])
	n.append_array(c[Mesh.ARRAY_NORMAL])
	u.append_array(c[Mesh.ARRAY_TEX_UV])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_TEX_UV] = u
	out[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	_news[what] = m
	_news_paint[what] = _look_of(parts[0].kind)
	return m


## All its parts as one body that a knife can cut anywhere, the birds of the butcher in the village. Each part is closed by itself, so every cut has its
## face; where two of them meet, they lie in each other
static func in_one(what: String) -> Lump:
	var out := Lump.new()
	for p: Dictionary in Animals.plan(what):
		var sheet: Vector4 = Foods.ALL[p.kind].sheet
		var l := Foods.whole(p.kind)
		var from := out.p.size()
		for i in l.p.size():
			out.p.append(p.at * l.p[i])
			out.n.append(p.at.basis * l.n[i])
			out.uv.append(l.uv[i] if l.uv[i].x < -0.5 else Vector2(sheet.x, sheet.y) + l.uv[i] * Vector2(sheet.z, sheet.w))
		for i in l.t:
			out.t.append(from + i)
	out.weigh()
	return out


static func _look_of(part: String) -> ShaderMaterial:
	var look := Foods.look(part)
	look.shader = Limb.LOOK
	look.set_shader_parameter("sheet", Vector4(0, 0, 1, 1))
	look.set_shader_parameter("warmth", Foods.ALL[part].shade)
	look.set_shader_parameter("crust", RoastCrust.new().picture())
	return look


## what one points at catches light
func light(on: bool) -> void:
	if _new and _new.visible:
		_new.material_override.set_shader_parameter("lit", 1.0 if on else 0.0)
