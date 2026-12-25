class_name Tasting
extends Node
## Tasting from the wooden spoon. What the food is like, you read in your own dark hood that looks back at you out of the spoon: no words, no numbers.
## Your friends see it in your hood. The motion is input/jobs/taste_spoon.gd, what a dish tastes of is cooking/dish.gd.

const LASTS := 2.1               # seconds the face stays
const HOLLOW := Vector3(0, 0.0125, -0.1145)       # the middle of what is in the spoon, on the spoon
const WIDE := Vector2(0.044, 0.060)

var kitchen: Kitchen
var _spoons := {}                # number of the spoon -> {mesh, mat, word, left, seen, lit, seat}
var _hoods := {}                 # who -> {face, left}


static func at(k: Kitchen) -> Tasting:
	return k.get_node_or_null("Tasting") as Tasting


## what somebody's face says about it: one of Face.FACES
static func face_for(d: Dictionary) -> String:
	if d.is_empty():
		return "bland"
	match d.bad:
		"raw":
			return "disgusted"
		"burnt":
			return "burnt"
		"salt":
			return "salty"
	if d.raw > 0.34:
		return "hard"
	match d.word:
		"good":
			return "delighted" if d.kinds.size() >= 3 and d.muddy < 0.3 and d.over < 0.3 and d.raw < 0.1 and d.burnt < 0.05 else "pleased"
		"bland", "salty", "sour", "bitter", "spicy":
			return d.word
		"smoky":
			return "burnt"
		"muddy":
			return "muddled"
	return "unsure"                                          # too sweet, too fat


## can a spoon find anything to taste on it? Cheap enough to ask while somebody only aims
func anything(it: Item) -> bool:
	if it.shelved:
		return false
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups and soups.wet(it) or it.card.get("food", false):
		return true
	for p in kitchen.parts:
		if p.has_method("eats") and p.eats(it):
			return true
	return false


## the spoon comes out with something in it
func scoop(spoon: Item, who: Cook, colour: Color) -> void:
	_scoop(spoon.id, who.peer, colour)
	if kitchen.linked() and multiplayer.get_peers():
		_say_scoop.rpc(spoon.id, colour)


## and here is what the cook thinks of it. "" puts the spoon away
func tell(spoon: Item, who: Cook, word: String) -> void:
	_tell(spoon.id, who.peer, word)
	if kitchen.linked() and multiplayer.get_peers():
		_say_tell.rpc(spoon.id, word)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_scoop(id: int, colour: Color) -> void:
	_scoop(id, multiplayer.get_remote_sender_id(), colour)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_tell(id: int, word: String) -> void:
	if word == "" or word in Face.FACES:
		_tell(id, multiplayer.get_remote_sender_id(), word)


func _scoop(id: int, who: int, colour: Color) -> void:
	var it := kitchen.thing(id)
	if it == null or it.kind != "tasting_spoon" or not kitchen.cooks.has(who):
		return
	if not _spoons.has(id):
		var q := QuadMesh.new()
		q.size = WIDE
		q.orientation = PlaneMesh.FACE_Y
		var m := ShaderMaterial.new()
		m.shader = preload("res://pantry/spoon.gdshader")
		m.set_shader_parameter("hoods", preload("res://pantry/art/hoods.png"))
		var faces: Texture2D = load("res://assets/travelers/faces.png")
		m.set_shader_parameter("faces", faces)
		m.set_shader_parameter("sheet", Vector2(2, roundi(faces.get_height() / (faces.get_width() * 0.5))))
		m.set_shader_parameter("size", WIDE)
		var n := MeshInstance3D.new()
		n.mesh = q
		n.material_override = m
		n.position = HOLLOW
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.add_child(n)
		_spoons[id] = {mesh = n, mat = m}
	var s: Dictionary = _spoons[id]
	s.merge({word = "", left = 0.0, seen = 0.0, lit = 0.0, t = 0.0}, true)
	s.mesh.visible = true
	s.mat.set_shader_parameter("colour", Color(colour.r, colour.g, colour.b))
	s.mat.set_shader_parameter("seat", float(kitchen.cooks[who].seat % 4))
	s.mat.set_shader_parameter("seen", 0.0)
	s.mat.set_shader_parameter("lit", 0.0)


func _tell(id: int, who: int, word: String) -> void:
	if _spoons.has(id):
		_spoons[id].word = word
		_spoons[id].left = LASTS if word else 0.0
	var c: Cook = kitchen.cooks.get(who)
	if c == null or c.local or c.runner == null or not c.runner is Runner:
		return
	if not _hoods.has(who):
		var kind := "cook_%d" % (c.seat % 4)
		var bone := BoneAttachment3D.new()
		(c.runner as Runner).puppet.bones.add_child(bone)
		bone.bone_name = "head"
		var f := Face.new()
		bone.add_child(f)
		f.wide(Figure.of(kind, "face_wide"))
		f.transform = (Figure.of(kind, "face") as Transform3D) * Transform3D(Basis(Vector3.UP, PI))
		_hoods[who] = {face = f, left = 0.0}
	_hoods[who].face.say(word)
	_hoods[who].left = LASTS + 0.6


func _process(dt: float) -> void:
	for who: int in _hoods.keys():
		var h: Dictionary = _hoods[who]
		if not is_instance_valid(h.face):                      # went home
			_hoods.erase(who)
			continue
		h.left -= dt
		if h.left <= 0.0:
			h.face.say("")
	for id: int in _spoons.keys():
		var s: Dictionary = _spoons[id]
		if not is_instance_valid(s.mesh):
			_spoons.erase(id)
			continue
		if not s.mesh.visible:
			continue
		s.t += dt
		s.left -= dt
		var face: bool = s.word != "" and s.left > 0.0
		s.seen = move_toward(s.seen, 1.0 if s.word else 0.0, dt * 6.0)
		s.lit = move_toward(s.lit, 1.0 if face and s.seen > 0.6 else 0.0, dt * (8.0 if face else 4.0))
		if s.word and s.left <= -0.25 or s.word == "" and s.t > 6.0:
			s.mesh.visible = false
			continue
		s.mat.set_shader_parameter("seen", s.seen if s.left > 0.0 else 1.0 + s.left * 4.0)
		s.mat.set_shader_parameter("lit", s.lit)
		if s.word:
			s.mat.set_shader_parameter("which", Vector2(int(s.t / Face.BEAT[s.word]) % 2, Face.FACES.find(s.word)))
		var eye := get_viewport().get_camera_3d()
		if eye:
			var u: Vector3 = s.mesh.global_basis.orthonormalized().inverse() * eye.global_basis.y
			var flat := Vector2(u.x, u.z)
			if flat.length() > 0.05:
				s.mat.set_shader_parameter("up", flat.normalized())


## true while the face is still in the spoon
func looking(spoon: Item) -> bool:
	return _spoons.has(spoon.id) and _spoons[spoon.id].left > 0.0
