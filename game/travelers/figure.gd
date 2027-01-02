class_name Figure
## The travelers' bodies, ready for Traveler.dress(). One line in KINDS for each; the files are assets/travelers/FILE.glb and FILE.png.
## Any skeleton with the bones Puppet knows walks, sits, eats and reacts, whatever its measures. Cloth that hangs: see clothes.gd.

const KINDS := {
	"wanderer": {file = "wanderer", flies = 0.70, kid = "kid_spoon", carries = false, face = SLIM, face_wide = 0.168, arms = 0.12, back = 0.165, skirt = 0.18, thigh = 0.115, lap = 0.115, bottom = 0.1},
	"lantern": {file = "lantern", flies = 0.56, round = 0.50, ahead = 0.70, juts = 0.88, side = 0.46, kid = "kid_light", behind = 0.115, face = SLIM, face_wide = 0.16, arms = 0.11, back = 0.15, skirt = 0.17, thigh = 0.1, lap = 0.105, bottom = 0.095, pace = 0.8, stoop = 0.14},
	"sleeper": {file = "sleeper", flies = 0.70, side = 0.38, kid = "kid_pillow", behind = 0.2, sleepy = 0.35, face = SLIM, face_wide = 0.176, arms = 0.12, back = 0.17, skirt = 0.18, thigh = 0.115, lap = 0.115, bottom = 0.1, pace = 0.74, tired = 1.5},
	"door": {file = "door", carries = false, face = SLIM, face_wide = 0.176, arms = 0.13, back = 0.165, skirt = 0.19, thigh = 0.12, lap = 0.17, bottom = 0.1},
	"nest": {file = "nest", side = 0.42, kid = "kid_egg", behind = 0.21, face = SLIM, face_wide = 0.178, arms = 0.13, back = 0.17, skirt = 0.18, thigh = 0.115, lap = 0.115, bottom = 0.1, pace = 0.72, tired = 0.4},
	# the players themselves, seats 0 to 3, without arms (tools/travelers/hooded/cooks.py). They never come as guests: see travelers()
	"cook_0": {file = "cook_0", cook = true, face = SLIM, face_wide = 0.172, arms = 0.12, back = 0.165, skirt = 0.18, thigh = 0.115, lap = 0.115, bottom = 0.1},
	"cook_1": {file = "cook_1", cook = true, face = SLIM, face_wide = 0.172, arms = 0.12, back = 0.165, skirt = 0.18, thigh = 0.115, lap = 0.115, bottom = 0.1},
	"cook_2": {file = "cook_2", cook = true, face = SLIM, face_wide = 0.172, arms = 0.12, back = 0.165, skirt = 0.18, thigh = 0.115, lap = 0.115, bottom = 0.1},
	"cook_3": {file = "cook_3", cook = true, face = SLIM, face_wide = 0.172, arms = 0.12, back = 0.165, skirt = 0.18, thigh = 0.115, lap = 0.115, bottom = 0.1},
	# no hood, they bring their own place for the face: tools/travelers/faceless/
	"knight": {file = "knight", flies = 0.56, side = 0.36, kid = "kid_pot", behind = 0.128, faces = "faces_knight", pace = 0.62, tired = 0.6, belly = 0.03, arms = 0.16, back = 0.18, skirt = 0.20, thigh = 0.125, lap = 0.125, bottom = 0.105},
	"squire": {file = "squire", kid = "kid_pot", behind = 0.145, pace = 1.0, belly = 0.05, arms = 0.17, back = 0.18, skirt = 0.20, thigh = 0.11, lap = 0.11, bottom = 0.10, visor = 0.0, visor_falls = -1.3},
	"soldier": {file = "soldier", kid = "kid_pot", tired = 0.9, arms = 0.13, back = 0.17, skirt = 0.18, thigh = 0.115, lap = 0.12, bottom = 0.10, carries = false},
	"beekeeper": {file = "beekeeper", side = 0.375, kid = "kid_bee", behind = 0.14, arms = 0.16, back = 0.18, skirt = 0.21, thigh = 0.125, lap = 0.145, bottom = 0.105},
	"hatter": {file = "hatter", side = 0.38, behind = 0.18, tired = 0.5, belly = 0.05, arms = 0.17, back = 0.19, skirt = 0.23, thigh = 0.13, lap = 0.165, bottom = 0.105},
	# those who come from far away, once the cart is well known: see fame/specials.gd (tools/travelers/far/)
	"dune": {file = "dune", far = true, side = 0.38, ahead = 0.62, carries = false, face = SLIM, face_wide = 0.160, arms = 0.13, back = 0.18, skirt = 0.21, thigh = 0.12, lap = 0.13, bottom = 0.1, pace = 0.86, tired = 0.3, stoop = 0.05},
	"cliff": {file = "cliff", far = true, side = 0.38, ahead = 0.62, carries = false, face = SLIM, face_wide = 0.164, arms = 0.13, back = 0.18, skirt = 0.19, thigh = 0.115, lap = 0.12, bottom = 0.1, pace = 1.05, tired = 0.1},
	"diver": {file = "diver", far = true, carries = false, face = Transform3D(Basis(), Vector3(0, 0.117, -0.120)), face_wide = 0.176, arms = 0.16, back = 0.19, skirt = 0.22, thigh = 0.125, lap = 0.135, bottom = 0.105, pace = 0.70, tired = 0.4},
	"frost": {file = "frost", far = true, side = 0.40, carries = false, face = Transform3D(Basis(Vector3(1, 0, 0), 0.05), Vector3(0, 0.118, -0.115)), face_wide = 0.180, arms = 0.16, back = 0.20, skirt = 0.25, thigh = 0.13, lap = 0.14, bottom = 0.105, pace = 0.80, tired = 0.2},
	"leaf": {file = "leaf", far = true, side = 0.37, carries = false, face = SLIM, face_wide = 0.168, arms = 0.14, back = 0.18, skirt = 0.20, thigh = 0.115, lap = 0.12, bottom = 0.1, pace = 0.95, tired = 0.2},
	# the travelers' children: they only come along with a grown-up, see little.gd (tools/travelers/hooded/kids.py)
	"kid_egg": {file = "kid_egg", child = true, round = 0.30, side = 0.30, flies = 0.48, top = 0.38, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.095, -0.097)), face_wide = 0.150, arms = 0.13, back = 0.109, skirt = 0.121, thigh = 0.072, lap = 0.075, bottom = 0.063},
	"kid_spoon": {file = "kid_spoon", child = true, round = 0.30, side = 0.30, flies = 0.48, top = 0.33, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.106, -0.108)), face_wide = 0.166, arms = 0.13, back = 0.122, skirt = 0.134, thigh = 0.080, lap = 0.083, bottom = 0.070},
	"kid_bee": {file = "kid_bee", child = true, round = 0.30, side = 0.30, flies = 0.48, top = 0.30, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.102, -0.104)), face_wide = 0.161, arms = 0.13, back = 0.118, skirt = 0.130, thigh = 0.077, lap = 0.081, bottom = 0.068},
	"kid_pot": {file = "kid_pot", child = true, round = 0.30, side = 0.33, flies = 0.48, top = 0.40, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.109, -0.111)), face_wide = 0.170, arms = 0.13, back = 0.125, skirt = 0.139, thigh = 0.083, lap = 0.086, bottom = 0.073},
	"kid_pillow": {file = "kid_pillow", child = true, round = 0.30, side = 0.30, flies = 0.48, top = 0.31, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.101, -0.102)), face_wide = 0.158, arms = 0.13, back = 0.116, skirt = 0.128, thigh = 0.076, lap = 0.079, bottom = 0.067},
	"kid_light": {file = "kid_light", child = true, round = 0.30, side = 0.31, flies = 0.48, top = 0.31, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.111, -0.113)), face_wide = 0.173, arms = 0.13, back = 0.127, skirt = 0.141, thigh = 0.084, lap = 0.087, bottom = 0.074},
	# the people of the first village: they live there and never come along the road (tools/travelers/village/)
	"grocer": {file = "grocer", village = true, carries = false, face = SLIM, face_wide = 0.168, arms = 0.13, back = 0.17, skirt = 0.19, thigh = 0.115, lap = 0.12, bottom = 0.1, tired = 0.6},
	"butcher": {file = "butcher", village = true, carries = false, face = SLIM, face_wide = 0.172, arms = 0.15, back = 0.18, skirt = 0.20, thigh = 0.12, lap = 0.12, bottom = 0.1, tired = 0.5},
	"stove": {file = "stove", village = true, carries = false, face = SLIM, face_wide = 0.160, arms = 0.12, back = 0.17, skirt = 0.18, thigh = 0.11, lap = 0.115, bottom = 0.1, tired = 0.7},
	"raker": {file = "raker", village = true, carries = false, face = SLIM, face_wide = 0.168, arms = 0.12, back = 0.17, skirt = 0.19, thigh = 0.11, lap = 0.115, bottom = 0.1, tired = 0.9},
	"carrier": {file = "carrier", village = true, carries = false, face = SLIM, face_wide = 0.168, arms = 0.15, back = 0.18, skirt = 0.20, thigh = 0.12, lap = 0.12, bottom = 0.1, tired = 0.4},
	"knitter": {file = "knitter", village = true, carries = false, face = SLIM, face_wide = 0.176, arms = 0.13, back = 0.17, skirt = 0.21, thigh = 0.12, lap = 0.13, bottom = 0.1, tired = 1.2, pace = 0.7},
	"trader": {file = "trader", village = true, carries = false, face = SLIM, face_wide = 0.168, arms = 0.14, back = 0.18, skirt = 0.20, thigh = 0.12, lap = 0.12, bottom = 0.1, tired = 0.5},
	"farmer": {file = "farmer", village = true, carries = false, face = SLIM, face_wide = 0.166, arms = 0.15, back = 0.18, skirt = 0.21, thigh = 0.125, lap = 0.12, bottom = 0.1, tired = 0.7},
	"kid_lamb": {file = "kid_lamb", child = true, round = 0.30, side = 0.24, flies = 0.48, village = true, top = 0.30, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.099, -0.101)), face_wide = 0.156, arms = 0.13, back = 0.113, skirt = 0.125, thigh = 0.075, lap = 0.078, bottom = 0.066},
	"kid_sprout": {file = "kid_sprout", child = true, round = 0.30, side = 0.24, flies = 0.48, village = true, top = 0.50, face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.107, -0.110)), face_wide = 0.168, arms = 0.13, back = 0.123, skirt = 0.136, thigh = 0.081, lap = 0.084, bottom = 0.071},
}
const SLIM := Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.110, -0.112))      # the face in a hood of the usual size (tailor.py)
## what a kind may say about itself, and what counts when it says nothing (metres)
const USUAL := {
	face = Transform3D(Basis(Vector3(1, 0, 0), 0.10), Vector3(0, 0.140, -0.135)),     # where the face floats, from the head's joint: just behind the rim of the hood
	faces = "faces",               # the sheet its faces are on, assets/travelers/....png
	face_wide = 0.215,             # the whole picture of the face; its lines take up four fifths of that
	pace = 0.92,                   # walks so fast, metres a second; with longer legs it gets faster by itself
	tired = 1.0,                   # how bent it goes: 0 upright, 2 very bent
	bottom = 0.115,                # hips' joint above what it sits on
	belly = 0.0,                   # holds a bowl so much further away from its chest
	arms = 0.20,                   # hanging arms: how far they stand off, so that they don't go through a cape
	sleepy = 1.0,                  # nods off after so many times Traveler.LATE
	carries = true,                # has room on its back for something big
	stoop = 0.0,                   # too tall for the cart's roof: bends its knees so much under it
	lap = 0.140,                   # wrists above the knee joints when its hands rest there
	back = 0.185,                  # how far the cloak stays off the middle of the body,
	behind = 0.15,                 # its back without the cloak, from the chest's joint: there a bundle leans
	skirt = 0.205,                 # of the skirt when it stands,
	thigh = 0.150,                 # and of the thighs
	helm = 0.10,                   # a helmet is lifted so high for drinking, a hand's width,
	visor = 0.9,                   # and a visor opened so far, radians
	child = false,                 # a small one, who never comes alone,
	top = 0.33,                    # its hood ends so far above the head's joint: there a hand pats it
	kid = "",                      # what its child looks like. Empty: any of them
	round = 0.43,                  # so much room it needs on all sides with its hat, its cloak and what it carries: nobody comes nearer, see berth.gd,
	side = 0.36,                   # and so much on either side when it stands at the counter beside others,
	flies = 0.60,                  # and behind it while it walks: a cloak flies, but no further,
	ahead = 0.56,                  # and before it: arms and legs swing
	juts = 0.0,                    # something on its head comes so far out in front when it bends over a low table: nobody kneels there,
	visor_falls = 0.0,             # a loose visor is always open, but now and then it falls shut: to here
}

static var _mats := {}
static var _scenes := {}         # kept, so that nobody's arrival makes the game stop for a moment


static func of(kind: String, what: String) -> Variant:
	return (KINDS.get(kind, {}) as Dictionary).get(what, USUAL.get(what))


## every grown-up who can come along the road (not the cooks, not those who live in the village, not those who only come to a cart they have heard of)
static func travelers() -> Array:
	return KINDS.keys().filter(func(k: String) -> bool: return not ["cook", "child", "village", "far"].any(func(other: String) -> bool: return KINDS[k].get(other, false)))


## those from far away
static func far() -> Array:
	return KINDS.keys().filter(func(k: String) -> bool: return KINDS[k].get("far", false))


static func kids() -> Array:
	return KINDS.keys().filter(func(k: String) -> bool: return KINDS[k].get("child", false) and not KINDS[k].get("village", false))


## when the game closes
static func forget() -> void:
	_mats.clear()
	_scenes.clear()


static func build(kind: String) -> Skeleton3D:
	if not _scenes.has(kind):
		_scenes[kind] = load("res://assets/travelers/%s.glb" % KINDS[kind].file)
	var whole: Node = (_scenes[kind] as PackedScene).instantiate()
	var sk: Skeleton3D = whole if whole is Skeleton3D else whole.find_children("*", "Skeleton3D", true, false)[0]
	var own := whole.find_child("Face", true, false) as MeshInstance3D      # its own place for the face, points given from the head's joint
	if own:
		sk.set_meta("face", own.mesh)
		own.get_parent().remove_child(own)
		own.free()
	if sk.get_parent():
		sk.get_parent().remove_child(sk)
		whole.free()
	sk.owner = null
	for n: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		n.owner = null
		n.material_override = _material(kind)
		n.extra_cull_margin = 0.6
		n.lod_bias = 0.35                                    # simpler a little sooner than Godot would: on 360 lines nobody sees it
	return sk


static func _material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://travelers/traveler.gdshader")
		m.set_shader_parameter("paint", load("res://assets/travelers/%s.png" % KINDS[kind].file))
		_mats[kind] = m
	return _mats[kind]


## the glow of the face on the hood around it
static func shine(sk: Skeleton3D, colour: Color, strength: float) -> void:
	for n in sk.get_children():
		if n is MeshInstance3D:
			n.set_instance_shader_parameter("face_light", Vector3(colour.r, colour.g, colour.b) * strength)
