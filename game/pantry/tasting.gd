class_name Tasting
extends Node
## Tasting from the wooden spoon. The steam of the sip draws what the food is like: small white pictures of what is missing or too much
## (savour.gd), no words, no numbers. Everybody sees them, and your friends see your face in your hood. No face in the spoon: Hassan found it
## creepy. The motion is input/jobs/taste_spoon.gd, what a dish tastes of is cooking/dish.gd.

const LASTS := 2.7               # seconds the pictures stay
const FORMS := 0.5               # and until they stand there
const DOT := 0.0040              # metres
const FIELD := Vector2(36, 30)   # dots of steam
const HOLLOW := Vector3(0, 0.0125, -0.1145)       # the middle of what is in the spoon, on the spoon
const WIDE := Vector2(0.044, 0.060)

var kitchen: Kitchen
var _spoons := {}                # number of the spoon -> {mesh, mat, steam, fog, wisp, word, left, t, full}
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
	if d.raw > Worth.RAW:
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


## and here is what the cook thinks of it: the face in the hood, and what the steam draws. "" puts the spoon away
func tell(spoon: Item, who: Cook, word: String, pictures := PackedStringArray()) -> void:
	_tell(spoon.id, who.peer, word, pictures)
	if kitchen.linked() and multiplayer.get_peers():
		_say_tell.rpc(spoon.id, word, pictures)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_scoop(id: int, colour: Color) -> void:
	_scoop(id, multiplayer.get_remote_sender_id(), colour)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_tell(id: int, word: String, pictures: PackedStringArray) -> void:
	if (word == "" or word in Face.FACES) and pictures.size() <= 2:
		_tell(id, multiplayer.get_remote_sender_id(), word, pictures)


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
		m.set_shader_parameter("size", WIDE)
		var n := MeshInstance3D.new()
		n.mesh = q
		n.material_override = m
		n.position = HOLLOW
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.add_child(n)
		var g := QuadMesh.new()
		g.size = FIELD * DOT
		var fog := ShaderMaterial.new()
		fog.shader = preload("res://pantry/savour.gdshader")
		fog.set_shader_parameter("sheet", Savour.sheet())
		fog.set_shader_parameter("lines", float(Savour.PICTURES.size()))
		fog.set_shader_parameter("field", FIELD)
		var wisp := ShaderMaterial.new()
		wisp.shader = preload("res://pantry/wisp.gdshader")
		wisp.set_shader_parameter("field", FIELD)
		var st := MeshInstance3D.new()
		st.mesh = g
		st.material_override = fog
		var th := MeshInstance3D.new()
		th.mesh = g
		th.material_override = wisp
		th.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.add_child(th)
		st.top_level = true                                  # it rises straight up, however the spoon is held
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.add_child(st)
		_spoons[id] = {mesh = n, mat = m, steam = st, fog = fog, wisp = wisp}
	var s: Dictionary = _spoons[id]
	s.merge({word = "", pictures = PackedStringArray(), left = 0.0, full = 1.0, t = 0.0, lean = Vector3.ZERO}, true)
	s.mesh.visible = true
	s.steam.visible = false
	s.mat.set_shader_parameter("colour", Color(colour.r, colour.g, colour.b))
	s.mat.set_shader_parameter("full", 1.0)


## half of it is sipped away
func sip(spoon: Item) -> void:
	if _spoons.has(spoon.id):
		_spoons[spoon.id].full = 0.62


func _tell(id: int, who: int, word: String, pictures: PackedStringArray) -> void:
	if _spoons.has(id):
		var s: Dictionary = _spoons[id]
		s.word = word
		s.pictures = pictures
		s.left = LASTS if word else 0.0
		s.t = 0.0
		s.full = minf(s.full, 0.62)
		s.lean = Vector3.ZERO
		s.steam.visible = pictures.size() > 0
		s.fog.set_shader_parameter("which", Vector2(Savour.line(pictures[0]) if pictures else -1, Savour.line(pictures[1]) if pictures.size() > 1 else -1))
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
		if s.word and s.left <= -0.35 or s.word == "" and s.t > 6.0:
			s.mesh.visible = false
			s.steam.visible = false
			continue
		s.mat.set_shader_parameter("full", s.full)
		if s.steam.visible:
			var foot: Vector3 = s.mesh.get_global_transform_interpolated().origin
			s.lean = foot if s.lean == Vector3.ZERO else s.lean.lerp(foot, 1.0 - exp(-dt * 14.0))      # it lags a little behind the spoon
			s.steam.global_position = s.lean + Vector3.UP * (FIELD.y * DOT * 0.5 + 0.002)
			for m: ShaderMaterial in [s.fog, s.wisp]:
				m.set_shader_parameter("t", s.t)
				m.set_shader_parameter("gone", clampf(-s.left / 0.35, 0.0, 1.0))
			s.fog.set_shader_parameter("here", smoothstep(0.15, 0.15 + FORMS, s.t))


## true while the pictures are still there
func looking(spoon: Item) -> bool:
	return _spoons.has(spoon.id) and _spoons[spoon.id].left > 0.0
