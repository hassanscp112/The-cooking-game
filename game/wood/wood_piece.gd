class_name WoodPiece
extends Item
## A log, or any piece split off it. It lies on the ground, stands on the block, or goes into an armful.

var shape: Timber
var mid := Vector2.ZERO           # my zero point, seen from the heart of the log
var stands := false               # upright on the block: nothing moves it until the axe comes down
var crack := Vector3.ZERO         # a line where it is already open a little: side x, side z, how far out
var gape := 0.0                   # and how far, 0..1
var _hull: CollisionShape3D
var _other: MeshInstance3D        # the second half of a cracked one
var _go := Transform3D()          # where it slides to on the block
var _going := 0.0                 # seconds left
var hop := 0.0                     # and how high it flies on the way
var _far := 1.0
var _from := Transform3D()
var _rock := 0.0                  # how much it still wobbles, radians
var _rock_way := Vector3.RIGHT

static var _mat: ShaderMaterial


static func paint() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://wood/wood.gdshader")
		_mat.set_shader_parameter("paint", load("res://wood/wood.png"))
	return _mat


func _dress() -> void:
	card = Cards.all[kind].duplicate()
	skin = MeshInstance3D.new()
	skin.material_override = paint()
	add_child(skin)
	_hull = CollisionShape3D.new()
	add_child(_hull)
	if shape == null:
		shape = Timber.whole(id, 0.09, 0.32)
	take_shape(shape)


func take_shape(s: Timber, ready_mesh: Mesh = null) -> void:
	shape = s
	mid = s.middle()
	skin.mesh = ready_mesh if ready_mesh else s.mesh(mid)
	skin.transform = Transform3D()
	var h := ConvexPolygonShape3D.new()
	h.points = s.hull(mid)
	h.margin = 0.003
	_hull.shape = h
	card.mass = s.weight()
	mass = card.mass
	var r := s.slim() * 0.5
	card.solid = [{bar = Vector3(0, -s.half + r, 0), to = Vector3(0, s.half - r, 0), r = r}]
	_wide = s.wide() * 0.5
	crack = Vector3.ZERO
	gape = 0.0
	if _other:
		_other.queue_free()
		_other = null


## the outline where it is touched, seen from the heart
func into_log(p: Vector3) -> Vector2:
	var q := global_transform.affine_inverse() * p
	return Vector2(q.x, q.z) + mid


## a way in the world (flat), seen in the log
func way_in(w: Vector3) -> Vector2:
	var q := global_basis.inverse() * w
	return Vector2(q.x, q.z).normalized()


func one_of_many() -> bool:
	return true


## Firewood may lie about: it belongs on the ground
func _physics_process(dt: float) -> void:
	_lost = 0.0
	super(dt)
	if mine() and holders.is_empty() and global_position.y < Clearing.high(Vector2(global_position.x, global_position.z)) - 0.15:      # pressed through the ground by the others: up again
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		global_position.y = Clearing.high(Vector2(global_position.x, global_position.z)) + 0.20


# ---------------------------------------------------------------- on the block

func stand(at: Transform3D, secs := 0.0, wobble := 0.0) -> void:
	stands = true
	shelve(true)
	_from = global_transform
	_go = at
	_going = secs
	_far = maxf(secs, 0.01)
	hop = 0.0
	_rock = wobble
	_rock_way = Vector3.UP.cross(at.origin - global_position)
	_rock_way = _rock_way.normalized() if _rock_way.length() > 0.001 else at.basis.x
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if secs <= 0.0:
		global_transform = at


func unstand() -> void:
	stands = false
	_going = 0.0
	_rock = 0.0
	shelve(false)


func _process(dt: float) -> void:
	if not stands or _going <= 0.0 and _rock <= 0.0:
		return
	var t := global_transform
	if _going > 0.0:
		_going -= dt
		var s := clampf(1.0 - _going / _far, 0.0, 1.0)
		t = _from.interpolate_with(_go, smoothstep(0.0, 1.0, s) if hop > 0.0 else 1.0 - (1.0 - s) * (1.0 - s))
		t.origin.y += hop * 4.0 * s * (1.0 - s)
		if _going <= 0.0:
			Sfx.play("wood_knock", t.origin, 0.8 if hop > 0.0 else 0.4, 0.8)
	else:
		t = _go
	if _rock > 0.0:                                           # it rocks on its foot and comes to rest
		_rock = maxf(0.0, _rock - dt * 0.14)
		var a := _rock * sin(Time.get_ticks_msec() * 0.020)
		var foot := Vector3(0, -shape.half, 0)
		var b := Basis(_rock_way, a)
		t = Transform3D(b * t.basis, t.origin + foot - b * foot)
	global_transform = t.orthonormalized()


## the line where the axe would go in. Ask for it every frame
func mark(side: Vector2, d: float) -> void:
	var m := skin.material_override as ShaderMaterial
	if m == paint():
		m = paint().duplicate()
		skin.material_override = m
	m.set_shader_parameter("mark", Vector4(side.x, side.y, d - side.dot(mid), 0.0022))


func unmark() -> void:
	skin.material_override = paint()


## the axe is in, but it still holds together: both halves lean open
func open_up(side: Vector2, d: float, how_deep: float) -> void:
	var parts := shape.split(side, d, 65000)
	if parts.is_empty():
		return
	crack = Vector3(side.x, side.y, d)
	gape = how_deep
	unmark()
	if _other == null:
		_other = MeshInstance3D.new()
		add_child(_other)
	_other.material_override = paint()
	var axis := Vector3(-side.y, 0, side.x)
	for k in 2:
		var s := skin if k == 0 else _other
		var a := (0.010 + 0.030 * gape) * (1.0 if k else -1.0)
		var foot := Vector3(side.x * (d - side.dot(mid)), -shape.half, side.y * (d - side.dot(mid)))
		var b := Basis(axis, a)
		s.mesh = parts[k].mesh(mid)
		s.transform = Transform3D(b, foot - b * foot)


# ---------------------------------------------------------------- for friends

func pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	shape.pack(b)
	b.put_u8(int(stands))
	for x in 3:
		b.put_float(crack[x])
	b.put_float(gape)
	return b.data_array


func unpack(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	take_shape(Timber.unpack(b))
	var up := b.get_u8() > 0
	var c := Vector3(b.get_float(), b.get_float(), b.get_float())
	var how_deep := b.get_float()
	if how_deep > 0.0:
		open_up(Vector2(c.x, c.y), c.z, how_deep)
	if up:
		stand(global_transform)
	elif stands:
		unstand()
