class_name Kitten
extends Node3D
## The body of a cat: its clips, the face in the dark, where it looks and how it gets somewhere. It stands on its own zero and looks to -Z.
## Tell it where to go and how to sit; the steps in between (get up, turn round, walk, sit down) it finds by itself.
## Why it goes there is decided by others: part `Cat` (cat.gd) for the kitten on the counter, `Cats` (cats/cats.gd) for those round the camp.

## The three bodies. size: a little larger than life, or its face would be lost in a small picture. walk, run: metres a second at which the paws
## don't slide, before the size. face: how far forward, how wide, how round and how high it lies in the model. head: its middle, and how big it is.
## belly: how thick, how long, how high its middle. back: from the head to the tail. fur: metres from those bones to the skin.
## lies: so far its body reaches ahead of its place and behind it, however it rests there (tools/cats/poses.py keeps it over its place)
## eats: so far from the middle of the dish on the ground it stands while it eats out of it (tools/cats/eats.py)
const BREEDS := {
	kitten = {size = 1.18, walk = 0.12, run = 0.40, lies = [0.12, 0.08], eats = 0.385, face = [0.1163, 0.050, 0.0, 0.1338], head = Vector3(0, 0.1315, -0.085), round = 0.045,
		belly = [0.056, 0.17, 0.088], back = ["neck", "spine_3", "spine_2", "spine_1", "pelvis"], fur = 0.034, turns = 5.5, hops = 1.25},
	cat = {size = 1.18, walk = 0.274, run = 0.70, lies = [0.26, 0.19], eats = 0.515, rises = "stretch", face = [0.2596, 0.054, 0.0, 0.2750], head = Vector3(0, 0.279, -0.222), round = 0.050,
		belly = [0.064, 0.33, 0.185], back = ["neck", "spine_2", "spine_1", "pelvis"], fur = 0.040, turns = 4.2, hops = 1.0},
	peg = {size = 1.18, walk = 0.31, run = 0.70, lies = [0.25, 0.16], eats = 0.50, face = [0.2340, 0.060, 0.0, 0.2799], head = Vector3(0, 0.282, -0.198), round = 0.050,
		belly = [0.064, 0.32, 0.190], back = ["neck", "spine_3", "spine_2", "spine_1", "pelvis"], fur = 0.040, turns = 4.2, hops = 1.0},
}
const LOOPS := ["idle", "walk", "run", "sit", "loaf", "sleep", "crouch", "eat"]
const DOWN := {sit = "idle", loaf = "idle", crouch = "idle", eat = "idle", sleep = "loaf"}             # the pose each one is reached from
const INTO := {sit = "sit_down", loaf = "lie_down", sleep = "curl_up", crouch = "", eat = ""}         # with which clip,
const OUT_OF := {sit = "stand_up", loaf = "get_up", sleep = "wake", crouch = "", eat = ""}            # and back again
const LEAVES := 0.24             # in a leap: when its paws leave the ground, as a part of the clip,
const LANDS := 0.80              # and when they are down again

var breed: Dictionary
var size := 1.0
var round_ := 0.05               # its head is as big as this
var player: AnimationPlayer
var bones: Skeleton3D
var skin: MeshInstance3D
var face: KittenFace
var gaze := KittenGaze.new()
var pose := "idle"               # what it does now
var wanted := "idle"             # and what it should do in the end
var path := PackedVector2Array() # x, z: still to go
var hurry := 1.0                 # 1 walks, 2 and more runs
var way := 0.0                   # its yaw
var facing := 0.0                # the yaw it wants in the end
var ground := func(_p: Vector2) -> float: return 0.0          # how high the table is there, or the ground
var every := 1                   # a thrifty one moves its joints in every such frame only; 0: not at all, nobody looks
var extra := ""                  # a clip it does once when it is there, before it does what is wanted: headbutt, stare
var _thrifty := false
var _frames := 0
var _owed := 0.0                 # so many seconds behind its joints are because of that
var _next := ""                  # the pose at the end of the clip that runs
var _left := 0.0                 # and how much longer that takes
var _high := 0.0
var _hop := []                   # from where to where in the world, how high, how far it is with it (0 to 1), and how fast


func _init(body := "kitten", paint := "kitten") -> void:
	breed = BREEDS[body]
	size = breed.size
	round_ = breed.round * size
	face = KittenFace.new(breed.face[1], breed.face[2])
	var b: Node3D = (load("res://assets/cat/%s.glb" % body) as PackedScene).instantiate()
	b.scale = Vector3.ONE * size
	add_child(b)
	player = b.find_children("*", "AnimationPlayer", true, false)[0]
	bones = b.find_children("*", "Skeleton3D", true, false)[0]
	skin = b.find_children("*", "MeshInstance3D", true, false)[0]
	for c: String in LOOPS.filter(func(l: String) -> bool: return player.has_animation(l)):
		player.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	var m := ShaderMaterial.new()
	m.shader = preload("res://cat/cat.gdshader")
	m.set_shader_parameter("paint", load("res://assets/cat/%s.png" % paint))
	skin.material_override = m
	bones.add_child(gaze)
	var on := BoneAttachment3D.new()
	on.bone_name = "head"
	bones.add_child(on)
	on.add_child(face)
	var rest := bones.get_bone_global_rest(bones.find_bone("head"))
	face.transform = rest.affine_inverse() * Transform3D(Basis(Vector3.UP, PI), Vector3(0, breed.face[3], -breed.face[0]))
	play("idle", 0.0)


func play(clip: String, blend := 0.2, speed := 1.0) -> void:
	if player.current_animation != clip or not player.is_playing():
		player.play(clip, blend)
	player.speed_scale = speed


## its joints wait for `every`: for a cat that is mostly far away
func thrifty() -> void:
	_thrifty = true
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	bones.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL


func knows(clip: String) -> bool:
	return player.has_animation(clip)


# ------------------------------------------------------------ what one can tell it

func go(along: PackedVector2Array, then: String, look: float, speed := 1.0) -> void:
	path = along
	wanted = then
	facing = look
	hurry = speed
	extra = ""


## over what stands in between, in one leap. `haste`: so much faster than usual
func hop(to: Vector2, high: float, then: String, look: float, haste := 1.0) -> void:
	path = PackedVector2Array()
	wanted = then
	facing = look
	extra = ""
	_left = 0.0
	pose = "idle"
	_hop = [position, Vector3(to.x, ground.call(to), to.y), high, 0.0, breed.hops * haste]
	play("pounce", 0.08, breed.hops * haste)


func be(what: String) -> void:
	wanted = what


## there at once, without a step
func put(at: Vector2, look: float, what: String) -> void:
	path = PackedVector2Array()
	_hop = []
	way = look
	facing = look
	wanted = what
	pose = what
	extra = ""
	_left = 0.0
	_high = ground.call(at)
	position = Vector3(at.x, _high, at.y)
	rotation.y = way
	play(what, 0.0)


func at() -> Vector2:
	return Vector2(position.x, position.z)


func walking() -> bool:
	return not path.is_empty() or not _hop.is_empty()


## where it will be in the end
func goal() -> Vector2:
	return Vector2(_hop[1].x, _hop[1].z) if _hop else path[-1] if path else at()


func settled() -> bool:
	return not walking() and pose == wanted and _left <= 0.0 and extra == ""


## the dark where a face would be, in the world
func mouth() -> Vector3:
	return face.global_position


## a place on its back, in the world. 0: behind the head, 1: where the tail begins
func back(t: float) -> Transform3D:
	var names: Array = breed.back
	var k := clampf(t, 0.0, 1.0) * (names.size() - 1.001)
	var a := _joint(names[int(k)])
	var b := _joint(names[int(k) + 1])
	var along := (a - b).normalized()                          # towards the head
	var up := global_basis.y
	up = (up - along * up.dot(along)).normalized()
	return Transform3D(Basis(up.cross(-along), up, -along).orthonormalized(), a.lerp(b, k - int(k)) + up * float(breed.fur) * size)


## the middle of its head in the world, behind the dark. Its -Z is where it looks
func head() -> Transform3D:
	var h := bones.find_bone("head")
	var g := bones.global_transform * bones.get_bone_global_pose(h) * bones.get_bone_global_rest(h).affine_inverse()
	return Transform3D(g.basis.orthonormalized(), g * (breed.head as Vector3))


func _joint(n: String) -> Vector3:
	return bones.global_transform * bones.get_bone_global_pose(bones.find_bone(n)).origin


# ------------------------------------------------------------ how it does it

func _process(dt: float) -> void:
	if _thrifty:
		_frames += 1
		_owed += dt
		if every > 0 and _frames % every == 0:
			player.advance(_owed)
			bones.advance(minf(_owed, 0.1))
			_owed = 0.0
	if _hop:
		_leap(dt)
		rotation.y = way
		return
	if _left > 0.0:                                          # sitting down, getting up: that takes as long as it takes
		_left -= dt * player.speed_scale
		if _left > 0.0:
			return
		pose = _next
		play(pose, 0.15)
	if path.is_empty() and absf(angle_difference(way, facing)) < 0.05:
		if extra and pose == "idle":
			play(extra, 0.15)
			_next = "idle"
			_left = player.get_animation(extra).length
			extra = ""
		elif pose != wanted or extra:
			_towards("idle" if extra else wanted)
		elif pose == "idle":
			play("idle")
	elif pose != "idle":
		_towards("idle")
	elif path.is_empty():                                    # round on the spot
		way = rotate_toward(way, facing, breed.turns * 0.55 * dt)
		play("walk", 0.15, 1.7)
	else:
		_step(dt)
	rotation.y = way


func _towards(to: String) -> void:
	var up: Array[String] = [to]                             # from standing to there
	while DOWN.has(up[0]):
		up.push_front(DOWN[up[0]])
	var clip := ""
	if pose in up:
		_next = up[up.find(pose) + 1]
		clip = INTO[_next]
	else:
		_next = DOWN[pose]
		clip = OUT_OF[pose]
		if pose == "loaf" and hurry < 1.5 and breed.has("rises"):      # it has time: a long stretch
			clip = breed.rises
	if clip == "":
		play(_next, 0.35 if "eat" in [pose, _next] else 0.2)
		pose = _next
		return
	play(clip, 0.12, 1.5 if walking() else 1.0)
	_left = player.get_animation(clip).length


## the clip crouches, flies from LEAVES to LANDS (parts of it) and lands
func _leap(dt: float) -> void:
	var a: Vector3 = _hop[0]
	var b: Vector3 = _hop[1]
	way = rotate_toward(way, atan2(a.x - b.x, a.z - b.z), breed.turns * 2.5 * dt)
	_hop[3] += dt * _hop[4] / player.get_animation("pounce").length
	var t := clampf(inverse_lerp(LEAVES, LANDS, _hop[3]), 0.0, 1.0)
	position = a.lerp(b, t) + Vector3.UP * 4.0 * _hop[2] * t * (1.0 - t)
	if _hop[3] >= 1.0:
		_high = b.y
		_hop = []
		play("idle", 0.15)


func _step(dt: float) -> void:
	var runs := hurry >= 1.8
	var speed: float = size * (breed.run * hurry / 1.8 if runs else breed.walk * hurry)
	var to := path[0] - at()
	while to.length() < 0.012:
		path.remove_at(0)
		if path.is_empty():
			return
		to = path[0] - at()
	var goal := atan2(-to.x, -to.y)
	var off := absf(angle_difference(way, goal))
	way = rotate_toward(way, goal, breed.turns * dt * (0.55 + off))
	var on := speed * dt * clampf(1.25 - off * 0.9, 0.0, 1.0)           # first round, then on
	var p := at() + to.limit_length(on)
	_high = lerpf(_high, ground.call(p), 1.0 - exp(-14.0 * dt))
	position = Vector3(p.x, _high, p.y)
	play("run" if runs else "walk", 0.18, hurry / 1.8 if runs else hurry)
