class_name Foods
## How each food takes the knife. A new food needs a model with a closed skin, a picture (tools/art/make_food.py) and a line here.
##
## axis      which way its spine runs in the model: 1 up, 2 along
## hard      how far you push before the blade goes in, metres of your hand
## paper     true: it wears dry paper that flies off at the first cut. From then on its skin is the second one in its picture, below right
## skins     coats under the knife: it goes in with this many little jolts
## snap      from this part of the way on it cracks through by itself (1: never)
## glide     how fast the blade sinks when you push, 1 = as fast as your hand
## saw       only strokes along the blade get through; pressing alone does nearly nothing
## opens     how far the cut gapes behind the blade: metres for every metre of depth
## falls     how readily a slice tips over, turns a second
## browns    cooked, how far it leaves its raw colour behind; dark and light: what its dark and light parts turn into
## done      cooked, its raw colour is seen through this
## pale      cooked far too long, how much of its colour is gone; tint: what is left of it is seen through this; lift: how light it gets
## out       the colour it gives to water
## juice     how wet a fresh cut face shines
## spray     how much juice flies when the blade goes through, and wet: its colour
## sound     how it sounds, see Cuts._hear
## back      only for what opens along its back (a whole fish): {line: the back from end to end, in the model, spine along Z and back up;
##           deep: how far below it a pointer still means the back, metres; opens: the food it becomes}. See Cuts.along_back
## burnt     a picture of its skin when it is black, for the same places as its paint, a: how wet. sinks: so far it falls in then, metres
## peels     the food that is left when its burnt skin is pulled off, see input/jobs/mortar_peel.gd
## joint     a part of an animal: {at: the place in its own space where it meets the body, out: the way from there into the part}. See Cuts.take_off
## bone      [from, to, radius], the line its bone runs along: a blade knocks on it, slows for a moment and goes through. Big ones are for the cleaver.
##           With a radius every cut through it shows the bone as one round spot; without, the picture of the inside has to
## off_bone  {meat: the model of the meat alone, with the room the bone leaves in it; bone: the food that comes out; at: how that one lies in the
##           whole}. The kitchen knife runs along the bone, and the meat rolls open to both sides. The cut is x = 0. See Boning
## scrap     a bunch: when this part of it is left, the rest falls apart as well
## never     true: no blade goes through, it only knocks on it
## husk      true: nobody eats it. A swipe leaves it lying and pushes it aside, a click on it takes it
## hollow    true: it has a room inside, so a cut can leave more than two pieces. See Cuts._part_ways
## smash     true: it is several pieces grown side by side in one skin, each a closed body of the model, like garlic. The flat of the knife bursts it
##           and then crushes them, see Cuts.smash. Its picture has a second skin, below right, for a piece out of its paper
## knock     {seeds: the model of all that is in it, each a closed body, in the same places; rind: the food that is left}. A piece of it that was cut open is
##           knocked empty with the flat of the knife, see Knocking. The seeds keep its name
## gloss     how much its skin shines; rooms: its inside is built, not painted, and looks right in every cut, see Foods.ROOMS
## leaves    true: a bunch, every leaf and every stem a thin closed body of its own. What is cut off falls into a loose heap at once
## stain     the colour it leaves on the board
## leaf      from here on along the spine a cut shows the green of its stalk; dots: how wide its picture of the inside is
## paint     its picture, if it isn't assets/food/KIND.png
## grows     its script, if each of them has another shape, like a loaf: standard() there gives one that stands for all

static var ALL := {
	carrot = {rooms = "carrot", axis = 2, hard = 0.010, skins = 0, snap = 0.34, glide = 0.8, saw = false, opens = 0.10, falls = 1.0, out = Color(0.95, 0.55, 0.18), juice = 0.30, density = 1020.0, spray = 0.10, wet = Color(0.98, 0.62, 0.25), sound = "carrot", leaf = 0.0845, dots = 96.0},
	onion = {axis = 1, paper = true, hard = 0.004, skins = 7, snap = 1.0, glide = 0.9, saw = false, opens = 0.07, falls = 0.8, out = Color(0.93, 0.86, 0.62), juice = 0.55, density = 960.0, spray = 0.22, wet = Color(0.95, 0.93, 0.80), sound = "onion",
		browns = 0.36, dark = Color(0.60, 0.34, 0.15), light = Color(0.95, 0.80, 0.47)},
	mushroom = {axis = 1, hard = 0.0, skins = 0, snap = 1.0, glide = 1.25, saw = false, opens = 0.05, falls = 0.7, out = Color(0.55, 0.40, 0.25), juice = 0.08, density = 700.0, spray = 0.0, sound = "soft", hollow = true, browns = 0.6, dark = Color(0.27, 0.15, 0.07), light = Color(0.70, 0.49, 0.27), dots = 96.0},
	potato = {axis = 2, hard = 0.007, skins = 0, snap = 0.86, glide = 0.62, saw = false, opens = 0.06, falls = 0.8, out = Color(0.88, 0.82, 0.60), juice = 0.42, density = 1080.0, spray = 0.05, wet = Color(0.93, 0.90, 0.76), sound = "dense",
		done = Color(0.98, 0.91, 0.70), pale = 0.35, tint = Color(1.0, 0.97, 0.84)},
	beetroot = {axis = 2, hard = 0.016, skins = 0, snap = 0.55, glide = 0.50, saw = false, opens = 0.09, falls = 0.9, out = Color(0.52, 0.04, 0.14), juice = 0.60, density = 1060.0, spray = 0.16, wet = Color(0.50, 0.03, 0.13), sound = "hard",
		stain = Color(0.36, 0.015, 0.075), leaf = 0.0375, done = Color(0.86, 0.66, 0.74), pale = 0.62, lift = 3.2, tint = Color(1.0, 0.72, 0.70)},
	meat = {axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.10, saw = true, opens = 0.16, falls = 0.45, out = Color(0.62, 0.38, 0.26), juice = 0.70, density = 1050.0, spray = 0.0, sound = "meat", browns = 1.0, fibres = 1.0, dark = Color(0.22, 0.140, 0.100), light = Color(0.47, 0.355, 0.265)},
}

static func _static_init() -> void:
	Plugs.add_to(ALL, "foods")


const LOOK := preload("res://cutting/food.gdshader")
const DICED := preload("res://cutting/diced.gdshader")

const ROOMS := ["pomegranate", "tomato", "lemon", "pumpkin", "cucumber", "carrot"]        # as they are counted in food_look.gdshaderinc

static var _whole := {}
static var _skins := {}
static var _look := {}


static func has(kind: String) -> bool:
	return ALL.has(kind)


## the whole food as it grew. Never change it: every copy starts from the same one
static func whole(kind: String) -> Lump:
	if not _whole.has(kind) and ALL[kind].has("grows"):
		_whole[kind] = load(ALL[kind].grows).standard()
	if not _whole.has(kind):
		var c: Dictionary = Cards.all[kind]
		var m := Paint.part(c.get("file", Cards.FOOD), c.model)
		_whole[kind] = Lump.from_mesh(m.mesh)
		m.free()
	return _whole[kind]


## The uncut one, ready to be drawn, one for all of them. With simpler shapes for far away: a mushroom that is three pixels high
## needs no 676 triangles, and there are heaps of them. (What comes out of a file gets those from the engine, our own lumps don't.)
static func skin(kind: String) -> ArrayMesh:
	if not _skins.has(kind):
		var m := ImporterMesh.new()
		m.add_surface(Mesh.PRIMITIVE_TRIANGLES, whole(kind).to_mesh(Vector3.ZERO).surface_get_arrays(0))
		m.generate_lods(60.0, 25.0, [])
		_skins[kind] = m.get_mesh()
	return _skins[kind]


## its paint: the skin, and what every place inside it looks like. `cut`: it is for a piece of it
static func look(kind: String, cut := false) -> ShaderMaterial:
	if not _look.has(kind):
		var f: Dictionary = ALL[kind]
		var s: Dictionary = FoodShapes.ALL[kind] if FoodShapes.ALL.has(kind) else Plugs.lines("shapes")[kind]
		var m := ShaderMaterial.new()
		m.shader = LOOK
		m.set_shader_parameter("paint", load(f.get("paint", "res://assets/food/%s.png" % kind)))
		m.set_shader_parameter("spine", PackedVector3Array(s.spine))
		m.set_shader_parameter("ends", Vector2(s.from, s.to))
		m.set_shader_parameter("lies", f.axis == 2)
		m.set_shader_parameter("profile", s.get("profile", false))
		m.set_shader_parameter("wide", s.get("wide", Vector2.ONE))
		m.set_shader_parameter("tall", s.get("tall", 1.28))
		m.set_shader_parameter("juice", f.juice)
		m.set_shader_parameter("leaf", f.get("leaf", 9.0))
		m.set_shader_parameter("dots", f.get("dots", 128.0))
		m.set_shader_parameter("in_width", f.get("in_width", 1.0))
		m.set_shader_parameter("browns", f.get("browns", 0.0))
		if f.has("browns"):
			m.set_shader_parameter("done_dark", f.dark)
			m.set_shader_parameter("done_light", f.light)
			m.set_shader_parameter("fibres", f.get("fibres", 0.0))
		m.set_shader_parameter("gloss", f.get("gloss", 0.0))
		if f.has("rooms"):
			var wide := 0.0
			for v: Vector3 in s.spine:
				wide = maxf(wide, v.z)
			m.set_shader_parameter("rooms", ROOMS.find(f.rooms) + 1)
			m.set_shader_parameter("room_size", Vector3(wide, (s.to - s.from) * 0.5, (s.to + s.from) * 0.5))
		m.set_shader_parameter("seedy", f.get("seedy", 0.0))
		m.set_shader_parameter("sinks", f.get("sinks", 0.0))
		if f.has("burnt"):
			m.set_shader_parameter("chars", true)
			m.set_shader_parameter("burnt", load(f.burnt))
		if f.get("bone", []).size() > 2:
			m.set_shader_parameter("bone_from", Vector4(f.bone[0].x, f.bone[0].y, f.bone[0].z, f.bone[2]))
			m.set_shader_parameter("bone_to", f.bone[1])
		if f.has("pale"):
			m.set_shader_parameter("over_pale", f.pale)
			m.set_shader_parameter("over_tint", f.tint)
			m.set_shader_parameter("over_lift", f.get("lift", 1.12))
		if f.has("done"):
			m.set_shader_parameter("done_tint", f.done)
		if Nature.of(kind).rings:
			m.set_shader_parameter("coats", 1.0)
		_look[kind] = m
	var out := _look[kind].duplicate() as ShaderMaterial
	if cut and ALL[kind].get("paper", false):
		out.set_shader_parameter("peeled", true)
	return out


## another closed body out of the same model, in the same places: the meat without its bone. Never change it either
static func body(kind: String, model: String) -> Lump:
	var key := kind + "/" + model
	if not _whole.has(key):
		var m := Paint.part(Cards.all[kind].get("file", Cards.FOOD), model)
		_whole[key] = Lump.from_mesh(m.mesh)
		m.free()
	return _whole[key]


static func forget() -> void:
	_whole.clear()
	_skins.clear()
	_look.clear()
