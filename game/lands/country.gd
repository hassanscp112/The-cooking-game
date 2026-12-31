class_name Country
extends Land
## Land without end and without a loading screen: squares of 512 m that come before one arrives and go again behind one, one far land that always lies there,
## and the light of whichever land one stands in. It knows nothing about cooking and nothing about any map: that is tools/art/lands/country.py's matter.
##   var l := Land.of("border"); add_child(l); l.show_hour(17.0)

const SQUARE := 512.0
var come := 300.0                                            # a square is fetched when one is so many metres from its edge
var go := 430.0                                              # and let go when one is so far from it
var long := 1500                                             # how many microseconds of a frame putting up may take
var sorting := 500                                           # after how many no further square's crowds are sorted anew in this frame
var _turn := []                                              # whose turn it still is
var _stood := Vector3.INF
var kinds := {}                                              # shapes of crowds: [mesh, paint]
var plots := {}                                              # Vector2i: Plot
var told := {}
var lands := PackedStringArray()                             # whose light there is, in this order: on a border the first one's turns into the second one's
var _whose := PackedByteArray()                              # how much each place belongs to each of them
var _many := 0
var _puffs: Array[Texture2D] = []                            # every land's clouds, kept, or the first step onto a border would have to read some
var _far := {}                                               # Vector2i: the far land's shapes there, fine and plain
var _seen := Vector3.INF
var _felt := Vector3.INF
var _light := 0
var _wide := FAR


func _init(which: String) -> void:
	land = which
	told = JSON.parse_string(FileAccess.get_file_as_string(path("country.json")))
	lands = PackedStringArray(told.lands)
	_wide = told.wide
	look = look_of(lands[0])


func _stand() -> void:
	_heights = FileAccess.get_file_as_bytes(path("heights.bin")).to_float32_array()
	_n = int(sqrt(_heights.size()))
	_whose = FileAccess.get_file_as_bytes(path("whose.bin"))
	_many = int(sqrt(_whose.size() / lands.size()))
	for p: Array in told.get("line", []):
		line.append(Vector3(p[0], p[1], p[2]))
	for l in lands:
		_puffs.append(load("res://assets/lands/%s/puffs.png" % l))
	_sky("res://assets/lands/%s/puffs.png" % lands[0], path("horizon.png"))
	var k: Node = (load(path("kinds.glb")) as PackedScene).instantiate()
	for n: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
		kinds[String(n.name)] = [n.mesh, String(n.mesh.surface_get_material(0).resource_name)]
	k.free()
	for p: String in look_of(told.look).paints:
		if (look_of(told.look).paints[p] as Dictionary).get("everywhere", false):
			_mats[p] = new_mat(look_of(told.look), p, path(""), "", path(""))
	var whole: Node = (load(path("land.glb")) as PackedScene).instantiate()
	for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		var w := String(n.name).split("_")                    # far0_X_Z the finer, far1_X_Z the plainer one
		n.get_parent().remove_child(n)
		n.owner = null
		n.material_override = _mats.far
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		add_child(n)
		_far.get_or_add(Vector2i(int(w[1]), int(w[2])), [null, null])[int(w[0].right(1))] = n
	whole.free()
	var rows := FileAccess.get_file_as_bytes(path("places.bin")).to_float32_array()
	for c: Dictionary in told.crowds:
		var one := Throng.new()
		one.set_up(c, rows, kinds, mat, [])
		add_child(one)
		crowds.append(one)


func new_mat(from: Dictionary, what: String, pictures: String, near: String, far: String, lies := "") -> ShaderMaterial:
	var m := super(from, what, pictures, near, far, lies)
	m.set_shader_parameter("far_at", Vector4(0, 0, _wide, 1024.0 / 1025.0))
	return m


## a table of heights at a place from (0, 0) to (1, 1)
static func height(from: PackedFloat32Array, at: Vector2) -> float:
	var n := int(sqrt(from.size()))
	var p := (at * (n - 1)).clamp(Vector2.ZERO, Vector2.ONE * (n - 1.01))
	var i := int(p.x)
	var j := int(p.y)
	var f := p - Vector2(i, j)
	return lerpf(lerpf(from[j * n + i], from[j * n + i + 1], f.x), lerpf(from[(j + 1) * n + i], from[(j + 1) * n + i + 1], f.x), f.y)


func ground(x: float, z: float) -> float:
	var p: Plot = plots.get(Vector2i(floori(x / SQUARE), floori(z / SQUARE)))
	if p and p.there:
		return p.ground(x, z)
	return height(_heights, Vector2(x, z) / _wide + Vector2(0.5, 0.5))


## a square has come: the far land makes room
func shows(p: Plot) -> void:
	_make_room(p.square, true)


func hides(p: Plot) -> void:
	_make_room(p.square, false)


func _make_room(at: Vector2i, room: bool) -> void:
	for c in crowds:
		if not c.gives_way:
			continue
		if room:
			c.without[at] = true
		else:
			c.without.erase(at)
		c._at = Vector3.INF
	_seen = Vector3.INF


func forget(m: ShaderMaterial) -> void:
	_all.erase(m)


## fetches everything one needs here at once, for the beginning or after a leap
func arrive(eye: Vector3) -> void:
	for i in 4000:
		_fetch(eye)
		var all := true
		for p: Plot in plots.values():
			if not p.goes and not p.go_on(100000):
				all = false
		if all:
			return
		OS.delay_msec(1)


## the same bit by bit: true once everything is there. Asked in every frame for a leap that others are waiting through
func comes(eye: Vector3, micros: int) -> bool:
	_fetch(eye)
	var began := Time.get_ticks_usec()
	for p: Plot in plots.values():
		if not p.goes and not p.there:
			var left := micros - int(Time.get_ticks_usec() - began)
			if left < 0 or not p.go_on(left):
				return false
	return true


func _fetch(eye: Vector3) -> void:
	for a: Array in told.squares:                            # x, z, look
		var at := Vector2i(a[0], a[1])
		if not plots.has(at) and _off(eye, at) < come:
			plots[at] = Plot.new(self, at, a[2])
			add_child(plots[at])


## how far it is to the edge of a square
func _off(eye: Vector3, at: Vector2i) -> float:
	return ((Vector2(eye.x, eye.z) / SQUARE - Vector2(at) - Vector2(0.5, 0.5)).abs() - Vector2(0.5, 0.5)).max(Vector2.ZERO).length() * SQUARE


func _process(dt: float) -> void:
	var cam := self.eye()
	if cam == null:
		return
	var eye := cam.global_position
	var next: Plot = null                                    # one at a time: first the one that is nearest
	for p: Plot in plots.values():
		if not p.goes and not p.there and (next == null or _off(eye, p.square) < _off(eye, next.square)):
			next = p
	if next:
		next.go_on(long)
	else:
		for p: Plot in plots.values():
			if p.goes or _off(eye, p.square) > _goes_at(p):
				if p.take_down(long):
					plots.erase(p.square)
					p.queue_free()
				break
	if eye.distance_to(_seen) > 8.0:
		_seen = eye
		_fetch(eye)
		for at: Vector2i in _far:
			var up: bool = plots.has(at) and plots[at].there
			var near := _off(eye, at) < 900.0
			_far[at][0].visible = near and not up
			_far[at][1].visible = not near and not up
	if eye.distance_to(_felt) > 1.0:
		_felt = eye
		_feel(eye)
	super(dt)


func _goes_at(_p: Plot) -> float:
	return go


## one square's crowds after the other's, a frame or two later than the eye moved, or all of them after a leap. They look a little further round than one sees, so nobody notices.
## Never half a square: where a tree's shape ends its picture begins, and both must have been sorted from the same spot
func _sort(cam: LandEye) -> void:
	var eye := cam.global_position
	var all := eye.distance_to(_stood) > 8.0
	_stood = eye
	if _turn.is_empty():
		_turn.append(self)
		for p: Plot in plots.values():
			if p.there:
				_turn.append(p)
	var began := Time.get_ticks_usec()
	while _turn:
		var one: Variant = _turn.pop_back()
		if is_instance_valid(one):
			for c: Throng in one.crowds:
				c.see(cam)
		if not all and Time.get_ticks_usec() - began > sorting:
			return


## whose light it is here
func _feel(eye: Vector3) -> void:
	var p := ((Vector2(eye.x, eye.z) / _wide + Vector2(0.5, 0.5)) * (_many - 1)).clamp(Vector2.ZERO, Vector2.ONE * (_many - 1.01))
	var i := int(p.x)
	var j := int(p.y)
	var f := p - Vector2(i, j)
	var most := -1
	var other := -1
	var much := PackedFloat32Array()
	for k in lands.size():
		var o := k * _many * _many + j * _many + i
		much.append(lerpf(lerpf(_whose[o], _whose[o + 1], f.x), lerpf(_whose[o + _many], _whose[o + _many + 1], f.x), f.y))
		if most < 0 or much[k] > much[most]:
			other = most
			most = k
		elif other < 0 or much[k] > much[other]:
			other = k
	var from := mini(most, other) if other >= 0 and much[other] > 0.0 else most
	var to := maxi(most, other) if other >= 0 and much[other] > 0.0 else most
	var share := much[to] / (much[from] + much[to]) if to != from else 0.0
	if from == _light and lands[to] == leans and is_equal_approx(share, leans_much):
		return
	if from != _light:
		_light = from
		look = look_of(lands[from])
		sky.set_shader_parameter("puffs", _puffs[from])
	lean(lands[to], share)
