class_name Realm
extends Country
## Whole finished lands on one big map, with squares between them that are made of both neighbours, one far land that always lies there, and the light of wherever one stands.
## Built by tools/art/lands/world.py. Every land stays as it was made and goes on counting from its own middle (Land.place); this one has the sky, the sun and the air.
##   var r := Realm.new("world"); add_child(r); r.arrive(cam.global_position); r.show_hour(17.0)

const POINTS := 2049.0                                       # along the world's table
var each := {}                                               # land: {look, at, k, folder, dress, ways}
var stay_come := 620.0                                       # a whole land comes from further away than a border: its rocks and halls stand high
var stay_go := 780.0
var _nows := {}                                              # land: the light of now as it counts heights
var _own := {}                                               # land: the paints of it that do not belong to a Stay: borders, far ground, far trees
var _far_mats := {}                                          # [land, what, whole]: paints of what always lies there
var _mix := {}                                               # land: how much of its light there is here, 0 to 1
var _behind := []                                            # lands whose paints still have yesterday's light
var _since := 0
var _parts := {}                                             # "land/shape": what is left of it here
var _without: Dictionary = {}                                # land: shapes nothing is left of
var _blank: Texture2D


func _init(which: String) -> void:
	super(which)
	come = 330.0
	go = 470.0
	var dress := {}
	if FileAccess.file_exists(path("dress.txt")):
		dress = str_to_var(FileAccess.get_file_as_string(path("dress.txt")))
	for e: Dictionary in told.each:
		var s := Vector2(e.square[0] + 0.5, e.square[1] + 0.5) * SQUARE
		each[e.land] = {look = look_of(e.land), at = Vector3(s.x, e.high, s.y), k = float(e.k), folder = "res://assets/lands/%s/" % e.land, dress = dress.get(e.land, {}), ways = int(told.ways[e.land])}
		_own[e.land] = []


func _ready() -> void:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	_blank = ImageTexture.create_from_image(img)
	var sfx := get_node_or_null("/root/Sfx")                 # not by its name: then no land would compile in a test script that runs without the game
	if sfx and sfx._world == null:                           # or the first land that comes would take the sounds with it when it goes
		sfx.move_in(self)
	_without = JSON.parse_string(FileAccess.get_file_as_string(path("gone.json")))
	super()


func _stand() -> void:
	_heights = FileAccess.get_file_as_bytes(path("heights.bin")).to_float32_array()
	_n = int(sqrt(_heights.size()))
	_whose = FileAccess.get_file_as_bytes(path("whose.bin"))
	_many = int(sqrt(_whose.size() / lands.size()))
	for l in lands:
		_puffs.append(_blank if each[l].dress.get("no_puffs", false) else load("res://assets/lands/%s/puffs.png" % l) if ResourceLoader.exists("res://assets/lands/%s/puffs.png" % l) else _blank)
	_sky("res://assets/lands/snow/puffs.png", "res://assets/lands/snow/horizon.png")
	sky.set_shader_parameter("horizon", _blank)              # there is real land as far as one sees
	var whole: Node = (load(path("land.glb")) as PackedScene).instantiate()
	for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		var w := String(n.name).split("_")                    # far0_X_Z the finer, far1_X_Z the plainer one
		n.get_parent().remove_child(n)
		n.owner = null
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2 | Mirror.LAYER
		var mine: Array = told.pieces["%s_%s" % [w[1], w[2]]]
		for k: float in mine:                                 # once for every land that has a part of it, each in its own paint
			var one: MeshInstance3D = n if k == mine[0] else n.duplicate()
			one.material_override = far_mat(_by_number(k), "far", mine.size() == 1)
			if k != mine[0]:
				n.add_child(one)
		add_child(n)
		_far.get_or_add(Vector2i(int(w[1]), int(w[2])), [null, null])[int(w[0].right(1))] = n
	whole.free()
	var water := MeshInstance3D.new()                        # the open sea. The two coast lands bring their own over it, with waves
	var q := PlaneMesh.new()
	q.size = Vector2(6400.0, 9400.0)
	water.mesh = q
	water.position = Vector3(-4400.0, -1.0, 0.0)
	var m := new_mat({paints = {sea = {shader = "res://lands/ocean.gdshader"}}}, "sea", "", "", path(""))
	m.set_shader_parameter("far_at", Vector4(0.0, 0.0, _wide, (POINTS - 1.0) / POINTS))
	water.material_override = m
	water.layers = 2 | Mirror.LAYER
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	var rows := FileAccess.get_file_as_bytes(path("places.bin")).to_float32_array()
	for e: Dictionary in told.each:
		for c: Dictionary in e.crowds:
			var one := Throng.new()
			one.set_up(c, rows, {}, func(what: String) -> ShaderMaterial: return far_mat(e.land, what, true), [])
			add_child(one)
			crowds.append(one)


func _by_number(k: float) -> String:
	for l: String in each:
		if each[l].k == k:
			return l
	return lands[0]


## a paint of this land for what does not stand in its own square. near: the folder of a border square's pictures and where its middle lies, or nothing for what is far away.
## whole: all of it is this land's
func paint(l: String, what: String, near := "", middle := Vector2.ZERO, whole := false) -> ShaderMaterial:
	var e: Dictionary = each[l]
	var m := super.new_mat(e.look, what, e.folder, near, path(""), e.folder)
	_all.erase(m)
	var at: Vector3 = e.at
	m.set_shader_parameter("land_at", at)
	m.set_shader_parameter("far_at", Vector4(-at.x, -at.z, _wide, (POINTS - 1.0) / POINTS))
	if near:
		m.set_shader_parameter("near_at", Vector4(middle.x - at.x, middle.y - at.z, SQUARE, 512.0 / 513.0))
		m.set_shader_parameter("folds", 1.0)
	else:
		m.set_shader_parameter("lies_at", Vector4(0.0, 0.0, FAR, 1024.0 / 1025.0))
	if what == "near" or what == "far":
		if not whole:
			m.set_shader_parameter("owner", e.k)
		m.set_shader_parameter("owners", load((near if near else path("")) + "owners.png"))
		m.set_shader_parameter("ways", load((near if near else path("")) + "owners.png"))
		m.set_shader_parameter("owners_at", Vector4(middle.x - at.x, middle.y - at.z, SQUARE, 1.0) if near else Vector4(-at.x, -at.z, _wide, (POINTS - 1.0) / POINTS))
		if near and e.ways >= 0:
			var w := Vector4.ZERO
			w[e.ways] = 1.0
			m.set_shader_parameter("way_is", w)
	var d: Dictionary = e.dress.get(what, {})
	for k: String in d:
		if not k in ["moves", "mirrored", "by_hand"]:
			m.set_shader_parameter(k, load(d[k]) if d[k] is String else d[k])
	_own[l].append(m)
	if _nows.has(l):
		_shine_one(m, _nows[l])
	return m


func far_mat(l: String, what: String, whole: bool) -> ShaderMaterial:
	var key := [l, what, whole]
	if not _far_mats.has(key):
		_far_mats[key] = paint(l, what, "", Vector2.ZERO, whole)
	return _far_mats[key]


func forget_own(l: String, m: ShaderMaterial) -> void:
	_own[l].erase(m)


## a finished land asks: is this shape of yours not wanted here? Its far ground, its far trees and the sea are the world's
func not_here(which: Land, what: String, room: AABB) -> bool:
	if what.begins_with("far_") or which.land == "rainforest" and what == "sea" or what in _without.get(which.land, []):
		return true
	if _parts.has(which.land + "/" + what):
		return false
	var c := room.get_center() + which.place
	var s := maxf(absf(room.get_center().x), absf(room.get_center().z))
	return s > 300.0 and s < 2000.0 and owner_at(c.x, c.z) != which.land


## a land's river or wall as far as it is wanted here (world.py, clips)
func part_of(l: String, what: String, mesh: Mesh) -> Mesh:
	return _parts.get(l + "/" + what, mesh)


func fetch_parts(l: String) -> void:
	var f := path("parts_%s.glb" % l)
	if _parts.has(l) or not ResourceLoader.exists(f):
		return
	_parts[l] = true
	var whole: Node = (load(f) as PackedScene).instantiate()
	for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		_parts[l + "/" + String(n.name)] = n.mesh
	whole.free()


## whose land it is
func owner_at(x: float, z: float) -> String:
	var i := clampi(int((x / _wide + 0.5) * (_many - 1) + 0.5), 0, _many - 1)
	var j := clampi(int((z / _wide + 0.5) * (_many - 1) + 0.5), 0, _many - 1)
	var best := 0
	for k in lands.size():
		if _whose[k * _many * _many + j * _many + i] > _whose[best * _many * _many + j * _many + i]:
			best = k
	return lands[best]


## a finished land has a new paint
func settle(which: Land, m: ShaderMaterial) -> void:
	var at := which.place
	m.set_shader_parameter("far_at", Vector4(-at.x, -at.z, _wide, (POINTS - 1.0) / POINTS))
	m.set_shader_parameter("shade_far_a", load(path("shade_far_a.png")))
	m.set_shader_parameter("shade_far_b", load(path("shade_far_b.png")))
	if m == which._mats.get("near"):                          # the map's roads run along its edge and into it
		var w := Vector4.ZERO
		if each[which.land].ways >= 0:
			w[each[which.land].ways] = 1.0
		m.set_shader_parameter("way_is", w)
		m.set_shader_parameter("ways", load(path("owners.png")))
		m.set_shader_parameter("owners_at", Vector4(-at.x, -at.z, _wide, (POINTS - 1.0) / POINTS))


func _fetch(e: Vector3) -> void:
	for a: Array in told.squares:                            # x, z, which land or "" for a border
		var at := Vector2i(a[0], a[1])
		if not plots.has(at) and _off(e, at) < (stay_come if a[2] else come) and (a[2] or ResourceLoader.exists(path("%d_%d/land.glb" % [at.x, at.y]))):
			plots[at] = Stay.new(self, at, a[2]) if a[2] else Border.new(self, at, "")
			add_child(plots[at])


func _goes_at(p: Plot) -> float:
	return stay_go if p is Stay else go


## the sorting of every crowd, each with the eye as its land counts places
func _sort(cam: LandEye) -> void:
	var e := cam.global_position
	var all := e.distance_to(_stood) > 8.0
	_stood = e
	if _turn.is_empty():
		_turn.append(self)
		for p: Plot in plots.values():
			if p.there:
				_turn.append(p)
	var began := Time.get_ticks_usec()
	while _turn:
		var one: Variant = _turn.pop_back()
		if is_instance_valid(one):
			var seen: LandEye = one.eye()
			for c: Throng in one.crowds:
				c.see(seen)
		if not all and Time.get_ticks_usec() - began > sorting:
			return


## whose light it is here: all lands with a share, the two greatest for the sky
func _feel(e: Vector3) -> void:
	var p := ((Vector2(e.x, e.z) / _wide + Vector2(0.5, 0.5)) * (_many - 1)).clamp(Vector2.ZERO, Vector2.ONE * (_many - 1.01))
	var i := int(p.x)
	var j := int(p.y)
	var f := p - Vector2(i, j)
	var much := {}
	for k in lands.size():
		var o := k * _many * _many + j * _many + i
		var s := lerpf(lerpf(_whose[o], _whose[o + 1], f.x), lerpf(_whose[o + _many], _whose[o + _many + 1], f.x), f.y)
		if s > 6.0:
			much[lands[k]] = s - 6.0
	var sum := 0.0
	for l: String in much:
		sum += much[l]
	var changed := much.size() != _mix.size()
	for l: String in much:
		much[l] /= sum
		if absf(_mix.get(l, 0.0) - much[l]) > 0.004:
			changed = true
	if not changed:
		return
	_mix = much
	show_hour(_hour)


func show_hour(hour: float) -> void:
	_hour = hour
	if _mix.is_empty():
		_mix = {lands[0]: 1.0}
	var them := _mix.keys()
	them.sort_custom(func(a: String, b: String) -> bool: return _mix[a] > _mix[b])
	now = {}
	for l: String in them:
		var h := hour_of(each[l].look, hour)
		for k: String in h:
			var v: Variant = h[k] * _mix[l]
			now[k] = now[k] + v if now.has(k) else v
	# the sky knows two lands: which is first must not change from step to step, so they go by their number
	var a: String = them[0]
	var b: String = them[1] if them.size() > 1 else them[0]
	if each[b].k < each[a].k:
		var c := a
		a = b
		b = c
	look = each[a].look
	_next = each[b].look
	leans = b
	leans_much = smoothstep(0.0, 1.0, _mix[b] / (_mix[a] + _mix[b])) if a != b else 0.0
	sky.set_shader_parameter("puffs", _puffs[lands.find(a)])
	sky.set_shader_parameter("puffs_next", _puffs[lands.find(b)])
	var all := _behind.is_empty()
	_shine_all(hour)
	var ink_ := {fade_start = 22.0, fade_end = 60.0, crease_fade_start = 6.0, crease_fade_end = 14.0}
	var mixed := {fade_start = 0.0, fade_end = 0.0, crease_fade_start = 0.0, crease_fade_end = 0.0}
	for l: String in _mix:
		var d: Dictionary = each[l].dress.get("ink", {})
		for k: String in mixed:
			mixed[k] += _mix[l] * (d[k] if d.get(k) != null else ink_[k])
	if ink:
		for k: String in mixed:
			ink.set_shader_parameter(k, mixed[k])
	_behind = _mix.keys()                                    # those one stands in at once, the others one in every frame
	for l: String in _behind:
		_light_up(l, hour)
	_behind = each.keys().filter(func(l: String) -> bool: return not _mix.has(l))


func _light_up(l: String, hour: float) -> void:
	var at: Vector3 = each[l].at
	var mine := now.duplicate()
	var own_ := hour_of(each[l].look, hour)                    # what only this land's own script knows of
	for k: String in own_:
		if not mine.has(k):
			mine[k] = own_[k]
	mine.mist_top -= at.y
	var s := _shines.duplicate()
	s.haze = Vector4(now.far, now.grows, now.mist, mine.mist_top)
	if s.has("fire_at"):
		s.fire_at -= at
	_nows[l] = s
	for m: ShaderMaterial in _own[l]:
		_shine_one(m, s)
	var stay := stay_of(l)
	if stay and stay.land:
		stay.land.leans_much = 1.0 - _mix.get(l, 0.0)
		stay.land.shown(mine, hour)
		var o: ShaderMaterial = stay.land.sky                   # what its own script makes of the sky
		var part: float = _mix.get(l, 0.0)
		if part > 0.0:
			var h: float = o.get_shader_parameter("hidden") if o.get_shader_parameter("hidden") != null else 0.0
			sky.set_shader_parameter("hidden", h * part)
			if part > 0.5:
				sky.set_shader_parameter("disc", o.get_shader_parameter("disc"))


func _shine_one(m: ShaderMaterial, s: Dictionary) -> void:
	for k: StringName in s:
		m.set_shader_parameter(k, s[k])


func stay_of(l: String) -> Stay:
	var at: Vector3 = each[l].at
	var p: Plot = plots.get(Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE)))
	return p as Stay


func _process(dt: float) -> void:
	super(dt)
	if _behind:
		_light_up(_behind.pop_back(), _hour)
	_since += 1
	var wind: Vector4 = now.get("wind", Vector4.ZERO)
	for l: String in each:
		var at: Vector3 = each[l].at
		if wind != Vector4.ZERO:                             # the clouds' shade goes on over every border
			var to: Vector3 = _shines.sun_to
			var c := Vector4(wind.x, wind.y, _gone.x, _gone.y)
			var o := (Vector2(at.x, at.z) - Vector2(to.x, to.z) / maxf(to.y, 0.2) * at.y) * wind.y
			c.z += o.x
			c.w += o.y
			for m: ShaderMaterial in _own[l]:
				m.set_shader_parameter("clouds", c)
			var s := stay_of(l)
			if s and s.there:
				for m: ShaderMaterial in s.land._all:
					m.set_shader_parameter("clouds", c)
	for p: Plot in plots.values():
		if p is Border and p.there:
			p.breathe()


## how high the ground is, in the world's own count
func floor_at(x: float, z: float) -> float:
	var p: Plot = plots.get(Vector2i(floori(x / SQUARE), floori(z / SQUARE)))
	return p.floor_at(x, z) if p is Stay and p.there else ground(x, z)
