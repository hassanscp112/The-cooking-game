class_name PanBlaze
extends Node3D
## Oil that has caught fire in a pan. It happens when fat smokes for too long on a full fire, sooner when it is thrown about.
## It goes out under a lid, or when the oil is burnt up. Water makes one huge flame, then all the oil is gone, and the hoods of those
## who stood next to it smoke for a minute. Nobody is hurt and nothing is lost but the food.
##
## Whoever has the pan says when it catches and when it goes out; how it burns everybody sees alone.

const CATCHES := 0.845           # the iron is this hot
const LEAST := 3.0               # with so much fat, millilitres
const WAITS := 13.0              # and stays like that for so many seconds
const EATS := 1.3                # millilitres that burn in a second
const HUGE := 1.9                # seconds the big flame takes
const SINGED := 60.0
const CARDS := 5

var kitchen: Kitchen
var fry: Frying
var burns := {}                  # number of the pan -> how high it burns, 0 to 1
var huge := {}                   # number of the pan -> seconds since somebody poured water into it
var singed := {}                 # number of a cook -> seconds their hood still smokes
var _risk := {}                  # number of the pan -> 0 to 1: catches fire at 1
var _choked := {}
var _mm := _flames(CARDS, Vector2(26, 30))
var _big := _flames(3, Vector2(62, 92))      # the huge one has its own, so that its dots are as fine as all others
var _light := OmniLight3D.new()
var _wisps := Steam.new()
var _t := 0.0


func _flames(n: int, dots: Vector2) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = n
	mm.visible_instance_count = 0
	var s := MultiMeshInstance3D.new()
	s.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/flame.gdshader")
	m.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	m.set_shader_parameter("dots", dots)
	s.material_override = m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	s.custom_aabb = AABB(Vector3(-4, 0, -4), Vector3(8, 5, 8))
	s.visible = false
	return s


func _ready() -> void:
	add_child(_mm)
	add_child(_big)
	_light.light_color = Color("ff8a34")
	_light.light_specular = 0.0
	_light.omni_range = 2.2
	_light.visible = false
	add_child(_light)
	(_wisps.material_override as ShaderMaterial).shader = preload("res://pan/smoke.gdshader")
	(_wisps.material_override as ShaderMaterial).set_shader_parameter("lamp", Color(0.46, 0.47, 0.50))
	add_child(_wisps)


func on(pan: int) -> bool:
	return burns.has(pan)


## how close the oil is to catching fire: the smoke gets thick before it does
func risk(pan: int) -> float:
	return _risk.get(pan, 0.0)


## thrown about over the fire it catches sooner
func tossed(pan: Item, i: Skillet) -> void:
	if i.heat > Skillet.SMOKES and i.fat() > LEAST:
		_risk[pan.id] = _risk.get(pan.id, 0.0) + 0.22


## for each pan, every frame. Before the iron is asked what it does to the food
func pan(p: Item, i: Skillet, dt: float) -> void:
	var fat := i.fat()
	var r: float = _risk.get(p.id, 0.0)
	if fat > LEAST and i.heat > CATCHES and i.steam < 0.5 and i.water() < 1.0 and i.fire > 0.5:
		r += dt / WAITS
	else:
		r = maxf(0.0, r - dt / 8.0)
	_risk[p.id] = minf(r, 1.05)
	if p.mine() and r >= 1.0 and not burns.has(p.id):
		light(p, true)
	if not burns.has(p.id):
		return
	var poured := i.water() - i.juice                          # what comes out of the food boils off, what is poured in does it
	burns[p.id] = move_toward(burns[p.id], clampf(0.35 + fat / 26.0, 0.0, 1.0), dt * 1.4)
	i.heat = maxf(i.heat, 0.90)
	_choked[p.id] = _choked.get(p.id, 0.0) + dt if i.steam > 0.5 else 0.0
	if kitchen.host():
		_burn_up(p, i, dt)
	if not p.mine() or huge.has(p.id):
		return
	if poured > 3.0:
		_huge_now(p.id)
		if fry._others():
			_hear_huge.rpc(p.id)
	elif _choked[p.id] > 0.7 or fat < 0.6:
		light(p, false)


var _due := {}

func _burn_up(p: Item, i: Skillet, dt: float) -> void:
	_due[p.id] = _due.get(p.id, 0.0) + dt
	if _due[p.id] < 0.4 or i.brew == null or i.steam > 0.5:
		return
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	for k: String in Skillet.FAT:
		var has: float = i.brew.parts.get(k, 0.0)
		if has > 0.0:
			soups.steam_off(p, k, minf(has, EATS * _due[p.id]))
	_due[p.id] = 0.0


func light(p: Item, yes: bool) -> void:
	_light_now(p.id, yes)
	if fry._others():
		_hear_light.rpc(p.id, yes)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_light(id: int, yes: bool) -> void:
	if fry._from_boss(id):
		_light_now(id, yes)


func _light_now(id: int, yes: bool) -> void:
	var p := kitchen.thing(id)
	_risk[id] = 0.0
	_choked[id] = 0.0
	if yes and not burns.has(id):
		burns[id] = 0.05
		fry.sounds.shot("whoosh", p.global_position, 0.55)
	elif not yes and burns.has(id):
		burns.erase(id)
		fry.puff(id, 1.0)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_huge(id: int) -> void:
	if fry._from_boss(id):
		_huge_now(id)


## water on burning oil
func _huge_now(id: int) -> void:
	var p := kitchen.thing(id)
	huge[id] = 0.0
	fry.sounds.shot("whoosh", p.global_position, 1.1, 0.8)
	for i in 3:
		fry.sounds.shot("spit", p.global_position, 0.9, 0.8 + 0.1 * i)
	Sfx.buzz(60)
	for c: Cook in kitchen.cooks.values():
		if Vector2(c.head.x - p.global_position.x, c.head.z - p.global_position.z).length() < 0.95:
			singed[c.peer] = SINGED
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups == null:
		return
	var rng := RandomNumberGenerator.new()
	for n in 26:                                             # it spits all over the counter
		var a := rng.randf() * TAU
		var v := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.3, 1.1) + Vector3.UP * rng.randf_range(1.2, 2.4)
		soups.drops.drop(p.global_position + Vector3(cos(a), 0.4, sin(a)) * 0.09, v, rng.randf_range(0.0012, 0.0024), Color(0.93, 0.66, 0.22))
	if kitchen.host() and fry.irons[id].brew:
		for k: String in fry.irons[id].brew.parts.keys():
			soups.steam_off(p, k, fry.irons[id].brew.parts.get(k, 0.0))


func frame(dt: float) -> void:
	_t += dt
	var n := 0
	var m := 0
	var bright := 0.0
	var where := Vector3.ZERO
	for id: int in fry.pans:
		var p := kitchen.thing(id)
		if p == null or not burns.has(id):
			continue
		var h: float = burns[id]
		var big := 0.0
		if huge.has(id):
			huge[id] += dt
			var s: float = huge[id] / HUGE
			big = smoothstep(0.0, 0.10, s) * (1.0 - smoothstep(0.35, 1.0, s))
			if s >= 1.0:
				huge.erase(id)
				burns.erase(id)
				fry.puff(id, 1.0)
				continue
			h = maxf(h * (1.0 - s), 0.0)
		var i: Skillet = fry.irons[id]
		var lid := 1.0 - smoothstep(0.0, 0.7, i.steam)
		var base := p.drawn().origin + p.drawn().basis.y * i.t.now.basis.y.y * 0.004
		where = base
		bright = maxf(bright, h * 0.36 * (0.3 + 0.7 * lid) + big * 2.2)
		var wide := i.t.plain
		for k in 5:
			if n < CARDS:
				var a := k * TAU / 4.0 + 0.4
				var r := 0.0 if k == 0 else wide * 0.52
				var wh := Vector2(0.22 if k == 0 else 0.15, 0.34 if k == 0 else 0.19 + 0.03 * (k % 3)) * (0.45 + 0.55 * h) * (0.30 + 0.70 * lid) * (1.0 + big)
				_mm.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(wh.x, wh.y, wh.x)), base + Vector3(cos(a) * r, 0.0, sin(a) * r)))
				n += 1
		if big > 0.02:
			for k in 3:
				if m < 3:
					var wh := Vector2(0.52 - 0.12 * k, 1.05 - 0.25 * k) * (0.3 + 0.7 * big)
					_big.multimesh.set_instance_transform(m, Transform3D(Basis.from_scale(Vector3(wh.x, wh.y, wh.x)), base + Vector3([0.0, -0.06, 0.06][k], 0.02, [0.0, 0.05, -0.04][k])))
					m += 1
		fry.sounds.keep("flames", id, p.global_position, clampf(0.25 + 0.45 * h + big, 0.0, 1.0) * (0.3 + 0.7 * lid), 1.0 + 0.15 * big)
	_mm.multimesh.visible_instance_count = n
	_mm.visible = n > 0
	_big.multimesh.visible_instance_count = m
	_big.visible = m > 0
	_light.visible = bright > 0.02
	if _light.visible:
		_light.position = where + Vector3.UP * 0.16
		_light.light_energy = bright * (1.0 + 0.16 * sin(_t * 17.0) + 0.10 * sin(_t * 31.0))
	var hoods := []
	for who: int in singed.keys():
		singed[who] -= dt
		var c: Cook = kitchen.cooks.get(who)
		if c == null or singed[who] <= 0.0:
			singed.erase(who)
			continue
		var strong := 0.75 * smoothstep(0.0, 25.0, singed[who]) + 0.15
		hoods.append([c.head + (c.facing() * Vector3(0, 0.02, -0.42) if c.local else c.facing() * Vector3(0, 0.12, 0.04)), 0.05, strong])
	_wisps.frame(hoods, dt)


func all_out() -> void:
	burns.clear()
	huge.clear()
	singed.clear()
	_risk.clear()


func pack() -> Array:
	return [burns.keys(), singed.duplicate()]


func unpack(w: Array) -> void:
	for id: int in w[0]:
		burns[id] = 0.6
	singed = w[1].duplicate()
