class_name WrapFilling
extends Node3D
## The shaved meat that lies in one flatbread, a long heap along the bread, and what was strewn and stroked on to it (shawarma/topping.gd).
## It bends with the bread, is pressed round when the bread closes, and what is bitten off is gone. A child of the bread's skin.
## The bread itself keeps what is in it (Flatbread.filling), this only shows it.

const HALF := Vector2(0.088, 0.027)          # half of the room it has: along the bread, across
const MOST := 250.0                          # grams, then it doesn't close any more
const ROOM := 110                            # strips that are drawn
const FALLS := 0.24                          # seconds until the last ones lie
const BITS := 80                             # pieces of each kind that are drawn

var bread: Flatbread
var pile := StripPile.new(HALF)
var _drawn := Strips.new(ROOM)
var _had := 0                                # entries of the bread that lie here already
var _new := 0                                # strips from here on are still falling
var _t := 9.0
var _eaten := -1.0
var _still := false
var _bits: Array[Array] = []                 # [which, place across, how high, along, turned, size, colour, still a draft]
var _more := 0.0                             # grams of them
var _before: PackedFloat32Array              # how high it was before the drafts came on to it
var _draws := {}                             # which -> its MultiMeshInstance3D

func _init(of: Flatbread) -> void:
	bread = of
	add_child(_drawn)


static func grams_in(b: Flatbread) -> float:
	return b.filling.reduce(func(sum: float, e: Dictionary) -> float: return sum + (float(e.get("grams", 0.0)) if e.get("what", "") == "shawarma" else 0.0), 0.0)


## so high lies this much meat when a hand has pressed it down a little
static func thick(grams: float) -> float:
	return grams / (Strips.DENSE * 0.62) * 1e-6 / (HALF.x * HALF.y * 4.0)


func high() -> float:
	return minf(pile.highest(), thick(pile.grams + _more) + 0.006)


## how high it lies at this place, across and along the bread
func top(p: Vector2) -> float:
	return pile.top(p.y, -p.x) * high() / maxf(pile.highest(), 0.001)


## The list of what is in the bread has changed
func look() -> void:
	if bread.filling.size() < _had:
		pile.clear()
		_bits.clear()
		_more = 0.0
		_had = 0
	_new = pile.strips.size()
	for i in range(_had, bread.filling.size()):
		var e := bread.filling[i]
		if e.get("by", "") != "shawarma":
			continue
		if e.get("own") is PackedByteArray:
			lay(pile, Shavings.read_strips(e.own), float((e.place as Vector3).z))
		elif e.get("own") is PackedFloat32Array:
			_strew(e.what, e.own, e.get("hue", Color.WHITE), false)
			_more += float(e.get("grams", 0.0))
			if e.what == "sauce" and e.own.size() >= 4:            # some of it runs into the bread
				for n in 3:
					var k: int = (e.own.size() / 4 - 1) * n / 2 * 4
					bread.soak(bread.global_transform * bread.over_it(Vector3(e.own[k] * 0.6, 0, e.own[k + 1])).origin, 2.0, e.hue)
	_had = bread.filling.size()
	_t = 0.0
	_still = false


## they come down along the bread, every device lays them the same way
static func lay(on: StripPile, more: Array[PackedFloat32Array], z: float) -> void:
	for s in more:
		var a := fposmod(s[Strips.SEED] * 41.7, 1.0) - 0.5
		var b := fposmod(s[Strips.SEED] * 17.3, 1.0) - 0.5
		on.add(s, z + a * HALF.x * 1.9, b * HALF.y * 1.5)


## more of it, that only I know of yet
func draft(what: String, own: PackedFloat32Array, hue: Color) -> void:
	if _before.is_empty():
		_before = pile.heights()
	_strew(what, own, hue, true)
	_still = false


## and now it comes as an entry of the bread
func no_draft(what: String) -> void:
	_bits = _bits.filter(func(b: Array) -> bool: return not b[7] or b[8] != what)
	if not _before.is_empty():
		pile.set_heights(_before)
		_before = PackedFloat32Array()
	_still = false


## Pieces: across, along, turned. Sauce: across, along, the way of the stroke, millilitres
func _strew(what: String, own: PackedFloat32Array, hue: Color, is_draft: bool) -> void:
	var wet := what == "sauce"
	var step := 4 if wet else 3
	if not wet and not Garnish.KINDS.has(what):
		return
	var line := PackedFloat32Array()                         # a stroke lies on what was there before it, in one line and not in steps
	if wet:
		for i in range(0, own.size() - 3, 4):
			var y := pile.lay_on(own[i + 1], -own[i], 0.006, 0.0)
			line.append(y if line.is_empty() else lerpf(line[-1], y, 0.45))
	for i in range(0, own.size() - step + 1, step):
		var x := own[i]
		var z := own[i + 1]
		if not is_finite(x + z + own[i + 2]):
			return
		var which := "sauce" if wet else str(Garnish.KINDS[what][(i / 3) % Garnish.KINDS[what].size()])
		var size := pow(clampf(own[i + 3], 0.05, 3.0), 0.3333) if wet else 1.0
		var y := pile.lay_on(z, -x, 0.006 if wet else 0.011, 0.0022 if wet else 0.0040)
		if wet:
			y = line[i / 4] + 0.0015
		_bits.append([which, x, y, z, own[i + 2], size, hue, is_draft, what])


func _process(dt: float) -> void:
	if not is_instance_valid(bread):                         # eaten: only its picture fades away
		set_process(false)
		return
	_t += dt
	if _still and bread._awake <= 0.0 and bread.eaten == _eaten:
		return
	_draw()
	_still = _t > FALLS + 0.1


func _draw() -> void:
	_eaten = bread.eaten
	var edge := bread.edge() if bread.eaten > 0.0 else -1.0
	var spine: Array[Transform3D] = []                       # where the middle of the bread has moved to
	for k in 5:
		spine.append(bread.lies_at((k - 2) * 0.06))
	var w := bread.shown.y
	var room := bread.shown.z
	var shut := smoothstep(0.10, 0.55, bread.shown.w) * bread._ways.y
	var r := minf(w, room) * 0.5
	var lies := high() / maxf(pile.highest(), 0.001)          # they lie closer than in a heap
	var press := lies * lerpf(1.0, minf(1.0, (room - 0.005) / maxf(high(), 0.001)), shut)
	var tight := smoothstep(0.15, 0.40, bread.tube_shown.x)    # rolled up: nothing sticks through the bread
	var n := 0
	var many := pile.strips.size()
	for i in range(maxi(0, many - ROOM), many):
		var t := pile.places[i]
		var z := t.origin.x
		if z < edge:
			continue
		var x := -t.origin.z
		var y := t.origin.y * press
		if shut > 0.0:                                         # the round inside of the closed bread
			var in_it := w * 0.5 - r + sqrt(maxf(r * r - (y - r) * (y - r), 0.0))
			x = lerpf(x, x * minf(1.0, maxf(in_it - 0.012, 0.001) / HALF.y), shut) * lerpf(1.0, 0.92, tight)
			y = lerpf(y, room * 0.5 + (y - room * 0.5) * 0.82, tight)
		if i >= _new and _t < FALLS + 0.1:
			var late := float(i - _new) / maxf(1.0, many - _new) * 0.10
			var down := clampf((_t - late) / (FALLS - 0.10), 0.0, 1.0)
			y += 0.065 * (1.0 - down * down)
		var k := clampf(z / 0.06 + 2.0, 0.0, 3.999)
		var m := spine[int(k)].interpolate_with(spine[int(k) + 1], k - int(k))
		var lean := Basis(Vector3.BACK, x / maxf(w * 0.5, 0.01) * 0.8 * shut)
		var lie := Basis(Vector3.UP, -PI * 0.5) * t.basis
		if press < 1.0:                                        # flatter, and along the bread when that closes
			lie.x.y *= press
			lie.x.x *= 1.0 - 0.85 * shut
			lie = lie.orthonormalized()
		if tight > 0.0:
			lie.x.y *= 1.0 - 0.92 * tight
			lie = lie.orthonormalized()
		_drawn.put(n, m * Transform3D(lean * lie, Vector3(x, y, 0)), pile.strips[i])
		n += 1
	_drawn.show_only(n)
	_draw_bits(edge, spine, press, shut, w, room)


## the pieces on top of it
func _draw_bits(edge: float, spine: Array[Transform3D], press: float, shut: float, w: float, room: float) -> void:
	var many := {}
	for d: String in _draws:
		many[d] = 0
	var r := minf(w, room) * 0.5
	var tight := smoothstep(0.15, 0.40, bread.tube_shown.x)
	for b in _bits:
		var z: float = b[3]
		if z < edge + 0.008:
			continue
		var which: String = b[0]
		var n: int = many.get(which, 0)
		var mm := _drawn_by(which)
		if n >= BITS:
			continue
		many[which] = n + 1
		var x: float = b[1]
		var y: float = minf(b[2] * press, lerpf(1.0, room - 0.008, shut))
		if shut > 0.0:
			var in_it := w * 0.5 - r + sqrt(maxf(r * r - (y - r) * (y - r), 0.0))
			x = lerpf(x, x * minf(1.0, maxf(in_it - 0.012, 0.001) / Topping.ROOM.x), shut) * lerpf(1.0, 0.80, tight)
			y = lerpf(y, room * 0.5 + (y - room * 0.5) * 0.78, tight)
		var turn: float = b[4]
		var lie: Basis
		if which == "sauce":
			var s: float = b[5]
			lie = Basis(Vector3.UP, turn * (1.0 - 0.7 * shut)) * Basis.from_scale(Vector3(0.0082 + 0.0022 * sin(z * 900.0 + x * 400.0), 0.0032, 0.0105) * s * (1.0 - 0.25 * shut))
		else:
			var long := turn + (PI * 0.5 if which == "Onion" else 0.0)         # when the bread closes they turn along it
			long = wrapf(long, -PI * 0.5, PI * 0.5) * (1.0 - 0.8 * shut) - (PI * 0.5 if which == "Onion" else 0.0)
			lie = Basis(Vector3.UP, long) * Basis(Vector3.RIGHT, 0.30 * sin(turn * 5.0)) * Basis(Vector3.BACK, 0.40 * sin(turn * 9.0) * (1.0 - 0.6 * shut)) * Basis.from_scale(Vector3(1, 1, 1) * (1.0 - 0.18 * shut))
		var k := clampf(z / 0.06 + 2.0, 0.0, 3.999)
		var m := spine[int(k)].interpolate_with(spine[int(k) + 1], k - int(k))
		var lean := Basis(Vector3.BACK, x / maxf(w * 0.5, 0.01) * 0.8 * shut)
		mm.set_instance_transform(n, m * Transform3D(lean * lie, Vector3(x, y, 0)))
		if which == "sauce":
			mm.set_instance_color(n, b[6])
	for d: String in many:
		(_draws[d] as MultiMeshInstance3D).multimesh.visible_instance_count = many[d]
		(_draws[d] as MultiMeshInstance3D).visible = many[d] > 0


static var _blob: SphereMesh
static var _wet: ShaderMaterial

func _drawn_by(which: String) -> MultiMesh:
	if _draws.has(which):
		return (_draws[which] as MultiMeshInstance3D).multimesh
	var i := MultiMeshInstance3D.new()
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.multimesh = MultiMesh.new()
	i.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	if which == "sauce":
		if _blob == null:
			_blob = SphereMesh.new()
			_blob.radius = 1.0
			_blob.height = 2.0
			_blob.radial_segments = 8
			_blob.rings = 4
			_wet = ShaderMaterial.new()
			_wet.shader = preload("res://shawarma/sauce.gdshader")
			_wet.set_shader_parameter("pulp", preload("res://seafood/art/pulp.png"))
		i.multimesh.use_colors = true
		i.multimesh.mesh = _blob
		i.material_override = _wet
	else:
		i.multimesh.mesh = Seafood._mesh(which)
		i.material_override = Paint.mat(Seafood.SHEET)
	i.multimesh.instance_count = BITS
	i.multimesh.visible_instance_count = 0
	add_child(i)
	_draws[which] = i
	return i.multimesh
