class_name Dough
extends Item
## A lump that keeps its shape. It is a round net of little columns; every column always holds the same amount
## of dough, so what you press away here has to go there, and a wider lump is a thinner lump.
## A hand presses and pushes it (press), a pin rolls it out (roll), and its edge can be taken and laid over (take_edge, fold_to, let_edge).
## A fold bends the drawn skin over; once it lies flat the net is laid anew over the same shape, so nothing is seen to jump.
## In co-op only the presses are sent. Everyone's dough does the same thing with them.

const RINGS := 11
const SPOKES := 36
const N := 1 + RINGS * SPOKES
const MARKS := 72                # size of the picture that remembers finger marks
const THIN := 0.006              # a hand presses no thinner than this
const SHEET := 0.0032            # a pin rolls no thinner than this
const TILE := 0.24               # metres of dough for one repeat of its picture
const UNDER := Vector2(0.37, 0.61)      # the underside shows another part of the same picture
const G := 40                    # squares each way when the shape is read off as a grid
const HANG := 1.3
const BOWL := 0.118              # metres from the middle of the trough to where its wall holds a dough
const ROUND := 0.085            # a new lump, metres
const HIGH := 0.055
const DENSE := 1.15              # grams of dough in a millilitre
const GRAMS := 1164.0            # and what a new lump weighs
const PLAIN := {flour = 720.0, water = 432.0, "~salt" = 12.0}

var x := PackedFloat32Array()
var z := PackedFloat32Array()
var h := PackedFloat32Array()    # height of each column
var v := PackedFloat32Array()    # dough in each column, never changes in total
var radius := ROUND
var tall := HIGH
var new := true                   # still the lump that lies there in the morning: a late friend has the same one without a word
var presses := 0                 # how many presses this lump has had: friends compare this

var _mesh := ArrayMesh.new()
var _marks := PackedByteArray()
var _marks_tex: ImageTexture
var _marks_img: Image
var _fade := 0
var _body: CylinderShape3D
var _body_at: CollisionShape3D
var _calm := 0                   # settling steps left
var _dirty := true
var _mat: ShaderMaterial
var _sag := 0.0
var _uv := PackedVector2Array()  # where the finger marks of a column are kept: always the same place
var _skin := PackedVector2Array()      # and which bit of the picture it shows: this one travels along when dough is folded
var _index := PackedInt32Array()       # lying down
var _index_all := PackedInt32Array()   # with its underside, for when that can be seen
var _fresh := PackedVector2Array()     # the same picture laid on anew, not stretched: it takes over softly every now and then
var _deep := 0.0                  # it still rises out of the crumbs
var _spring := 0.0               # just folded: it draws itself together
var _hear := 0.0                 # how far it was pushed since it was last heard
var _touched := 0                # when it was last pressed
var _swap := 1.0                       # 0..1 how far it has
var _worn := 0.0                       # how much was done to the skin since
var mix := PLAIN.duplicate()    # what is in it: grams, water in millilitres, see cooking/larder.gd
var kneaded := 0.0               # 0 rough and shaggy .. 1 smooth and springy
var floury := 0.0                # 0 its underside sticks .. 1 it lies on flour and slides
var loose := {}                  # what lies on it and isn't worked in yet, like `mix`
var tense := 0.0                 # 1 just worked: it draws itself together when it is rolled. A rest lets go of it
var puff := 0.0                  # 0 flat .. 1 risen to twice its size
var cover := 0.0                 # a cloth lies over it
var pull := {}                   # a bit of it that somebody is pulling off: at (its middle), r (its radius), by (how far it came, in space)
var _wet := 0.6                  # wet(), remembered
var _draws := 0.0                # rolled out, so much of its width it is still going to take back
var _age := 0.0
var bend := {}                   # an edge that is being laid over: way (to that edge, from the middle), far (how far out it was), by (how far it came back), lies 0..1
var plies := 1.0                 # a thin floured sheet that was folded keeps its layers: so many lie on each other
var ply_way := Vector2(0, 1)     # and this way it was folded: the long strips one can cut from it run along here
var glued := 0.0                 # 1 there was no flour between them, they stick together
var _gh := PackedFloat32Array()  # the shape as a grid: height, how much of a square is dough, and its picture
var _gw := PackedFloat32Array()
var _gu := PackedVector2Array()
var _half := 0.1                 # half the grid's width
var _pin := []                   # where the pin was a moment ago: its two ends
var _were := {}                  # and the points of the hands: hand -> [when, points]


func _dress() -> void:
	card = {model = "", mass = 0.8, sound = "soft", solid = [{can = 0.0, to_y = 0.045, r = 0.09}], grips = [{rim = 0.09, y = 0.030}], goes_in = true}
	for a in [x, z, h, v]:
		a.resize(N)
	_shape()
	_make_index()
	_marks.resize(MARKS * MARKS)
	_marks_img = Image.create_from_data(MARKS, MARKS, false, Image.FORMAT_L8, _marks)
	_marks_tex = ImageTexture.create_from_image(_marks_img)
	skin = MeshInstance3D.new()
	skin.mesh = _mesh
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://dough/dough.gdshader")
	_mat.set_shader_parameter("paint", load("res://dough/dough.png"))
	_mat.set_shader_parameter("marks", _marks_tex)
	_mat.set_shader_parameter("hang", HANG)
	skin.material_override = _mat
	add_child(skin)
	_body = CylinderShape3D.new()
	_body.margin = 0.002
	_body_at = CollisionShape3D.new()
	_body_at.shape = _body
	add_child(_body_at)
	_new_body()
	_draw()


## the lump as it comes from the kneading trough
func _shape() -> void:
	var i := 0
	_uv.resize(N)
	_skin.resize(N)
	bend = {}
	kneaded = 0.0
	_press_plies()
	for r in RINGS + 1:
		for s in (1 if r == 0 else SPOKES):
			var q := float(r) / RINGS
			var a := TAU * (s + 0.5 * (r % 2)) / SPOKES
			var wob := 1.0 + 0.035 * sin(a * 3.0 + 1.0) + 0.02 * sin(a * 5.0)      # nobody shapes a perfect circle
			x[i] = cos(a) * q * ROUND * wob
			z[i] = sin(a) * q * ROUND * wob
			h[i] = HIGH * pow(maxf(1.0 - pow(q * 0.97, 3.2), 0.0), 0.5) + 0.004
			_uv[i] = Vector2(0.5 + cos(a) * q * 0.485, 0.5 + sin(a) * q * 0.485)
			_skin[i] = Vector2(x[i], z[i]) / TILE + Vector2(0.5, 0.5)
			i += 1
	var ar := _areas()
	for k in N:
		v[k] = h[k] * ar[k]


## What the batch in the trough has become (see Batch.lump): the same shape, now as one dough. This thing already lies where its middle was
func lay_over(l: Dictionary) -> void:
	new = false
	bend = {}
	mix = l.parts
	kneaded = 0.0
	var i := 0
	for r in RINGS + 1:
		for s in (1 if r == 0 else SPOKES):
			var q := float(r) / RINGS
			var j := 2 * s + r % 2
			var p := Vector2.from_angle(PI * j / SPOKES) * (float(l.rim[j % (SPOKES * 2)]) * q)
			x[i] = p.x
			z[i] = p.y
			h[i] = maxf(Batch._soft(l.tall, l.at + p * (1.0 if r < RINGS else 0.95)), 0.004)
			var q2: Vector2 = l.at + p
			_skin[i] = (q2 + Vector2(Batch._soft(l.ux, q2), Batch._soft(l.uz, q2))) / TILE + Vector2(0.5, 0.5)
			i += 1
	_weigh(grams() / DENSE * 1e-6)
	_wet = wet()
	_new_body()
	_calm = 90
	_spring = 0.25
	_deep = 1.0
	_mat.set_shader_parameter("low", 1.0)
	_draw()


## what hands had rolled into a ball or a rope is a net again: under the pin, or pressed flat. It lies in the same place
func out_of(s: ShapedDough) -> void:
	new = false
	bend = {}
	mix = s.mix.duplicate()
	loose = s.loose.duplicate()
	kneaded = s.kneaded
	floury = s.floury
	tense = s.tense
	puff = s.puff
	var i := 0
	for r in RINGS + 1:
		for k in (1 if r == 0 else SPOKES):
			var u := Vector2.from_angle(TAU * (k + 0.5 * (r % 2)) / SPOKES)
			var p := u * s.edge(u) * float(r) / RINGS
			x[i] = p.x
			z[i] = p.y
			h[i] = maxf(s.height(p.x * 0.97, p.y * 0.97), 0.004)
			_skin[i] = p / TILE + Vector2(0.31, 0.17)
			i += 1
	_weigh(s.amount())
	_wet = wet()
	mass = clampf(grams() * 0.001, 0.05, 3.0)
	_new_body()
	_calm = 30
	_dirty = true
	_draw()


## its heights count as they are, but all of it together is this much, cubic metres
func _weigh(want: float) -> void:
	var ar := _areas()
	var now := 0.0
	for i in N:
		now += h[i] * ar[i]
	for i in N:
		v[i] = h[i] * ar[i] * want / now
		h[i] = v[i] / ar[i]


func grams() -> float:
	var s := 0.0
	for kind: String in mix:
		s += float(mix[kind])
	return s


## what is in it as the larder calls it, for whoever tastes it
static func known(what: Dictionary) -> Dictionary:
	var out := {}
	for kind: String in what:
		var g: float = what[kind]
		if kind == "leaven":                                 # old dough
			out["flour"] = float(out.get("flour", 0.0)) + g * 0.6
			out["water"] = float(out.get("water", 0.0)) + g * 0.4
		else:
			var k := kind.trim_prefix("~")
			out[k] = float(out.get(k, 0.0)) + g
	return out


## grams of water in a gram of flour: 0.45 is stiff and cracks, 0.6 is right, 0.8 sticks to everything
func wet() -> float:
	return float(mix.get("water", 0.0)) / maxf(float(mix.get("flour", 0.0)), 1.0)


## something more is in it now
func take_in(what: Dictionary) -> void:
	new = false
	var was := grams()
	for kind: String in what:
		mix[kind] = float(mix.get(kind, 0.0)) + float(what[kind])
	_grow(grams() / maxf(was, 1.0))
	_wet = wet()


func _grow(by: float) -> void:
	for i in N:
		v[i] *= by
	mass = clampf(grams() * 0.001, 0.05, 3.0)
	_dirty = true
	_calm = maxi(_calm, 12)


## This part of all of it is gone, while somebody holds it: it stays what it is and gets smaller
func less(share: float) -> void:
	new = false
	var k := clampf(1.0 - share, 0.02, 1.0)
	var s := pow(k, 1.0 / 3.0)
	for what: Dictionary in [mix, loose]:
		for kind: String in what:
			what[kind] = float(what[kind]) * k
	for i in N:
		x[i] *= s
		z[i] *= s
		h[i] *= s
		v[i] *= k
	mass = clampf(grams() * 0.001, 0.05, 3.0)
	radius *= s
	tall *= s
	skin.scale /= s                                          # that takes a moment to be seen
	_new_body()
	_dirty = true


## something falls onto it: flour, a sip of water, salt. It lies there until it is kneaded in
func strew(what: Dictionary) -> void:
	new = false
	for kind: String in what:
		loose[kind] = float(loose.get(kind, 0.0)) + float(what[kind])
	_dirty = true


func _work_in(share: float) -> void:
	if loose.is_empty():
		return
	var some := {}
	for kind: String in loose.keys():
		var g: float = loose[kind]
		some[kind] = g if g < 0.8 else g * share
		loose[kind] = g - float(some[kind])
		if loose[kind] <= 0.0:
			loose.erase(kind)
	take_in(some)


## how far it is from good dough: 0 .. 1 a batter that runs, and 0 .. 1 dry, so that it cracks
func runny() -> float:
	return smoothstep(0.70, 1.0, _wet)


func dry() -> float:
	return smoothstep(0.53, 0.40, _wet)


## lays its picture on anew, without the stretching. Both are drawn for a moment, one fading into the other
func _renew() -> void:
	if _swap < 1.0:
		return
	var by := Vector2(randf(), randf())
	_fresh.resize(N)
	for i in N:
		_fresh[i] = Vector2(x[i], z[i]) / TILE + by
	_swap = 0.0
	_worn = 0.0


func fresh() -> void:
	new = true
	mix = PLAIN.duplicate()
	loose = {}
	tense = 0.0
	puff = 0.0
	pull = {}
	_draws = 0.0
	_wet = wet()
	_shape()
	_swap = 1.0
	_marks.fill(0)
	_marks_new = true
	presses = 0
	_new_body()
	_dirty = true


## a bit of old dough, as it comes out of the leaven pot: soft and full of bubbles
func old() -> void:
	new = false
	mix = {flour = 13.0, water = 9.0, leaven = 48.0}
	loose = {}
	tense = 0.0
	puff = 0.75
	floury = 0.3
	_shape()
	kneaded = 0.4
	for i in N:
		x[i] *= 0.46
		z[i] *= 0.46
	_weigh(grams() / DENSE * 1e-6 * (1.0 + 1.1 * puff))
	_wet = wet()
	mass = 0.07
	_calm = 0
	_new_body()
	_dirty = true


## it rises out of the pot
func comes_up() -> void:
	_deep = 1.0
	_mat.set_shader_parameter("low", 3.0)


# ------------------------------------------------------------ the net

static func _id(ring: int, spoke: int) -> int:
	return 0 if ring == 0 else 1 + (ring - 1) * SPOKES + posmod(spoke, SPOKES)


## floor area that belongs to every column
func _areas() -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(N)
	for s in SPOKES:
		var b := 1 + s
		var c := 1 + (s + 1) % SPOKES
		var t := absf((x[b] - x[0]) * (z[c] - z[0]) - (x[c] - x[0]) * (z[b] - z[0])) / 6.0
		a[0] += t
		a[b] += t
		a[c] += t
	for r in range(1, RINGS):
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var s2 := (s + 1) % SPOKES
			var i := o + s
			var j := o + s2
			var k := i + SPOKES
			var l := j + SPOKES
			var t := absf((x[l] - x[i]) * (z[k] - z[j]) - (x[k] - x[j]) * (z[l] - z[i])) * 0.125
			a[i] += t
			a[j] += t
			a[k] += t
			a[l] += t
	for i in N:
		a[i] = maxf(a[i], 1e-7)
	return a


## One press: points is a list of [x, z, bottom, radius, push x, push z] in the dough's own space. The push: how far that bit of the hand has slid
## since the last press. Dough can't be squeezed into less, so what goes away under the hand makes room for itself all around
func press(points: Array) -> void:
	new = false
	presses += 1
	if Engine.get_physics_frames() - _touched > 240 or _spot.distance_to(global_position) > 0.25:
		_spot = global_position
	_touched = Engine.get_physics_frames()
	if bend:                                                 # a hand on it while it is still bent: the fold lies flat now
		_lay_flat()
	var X := x
	var Z := z
	var work := 0.0
	for p in points:
		var px: float = p[0]
		var pz: float = p[1]
		var low := maxf(p[2], THIN)
		var r: float = p[3]
		var here := height(px, pz)
		var over := here - low
		if over <= 0.0004:
			continue
		_mark(px, pz, r, clampf(over * 60.0, 0.2, 1.0))
		if r < 0.02 and over < 0.004:                        # a fingertip that only touches leaves its mark and nothing else
			continue
		# how much this bit widens now. Thin dough gives less and less
		var give := minf(over / here, 0.14) * 0.27 * smoothstep(THIN, 0.026, here)
		var rr := r * r
		var pushx := 0.0
		var pushz := 0.0
		if p.size() > 5 and r > 0.02:                        # the heel of the hand takes the dough under it along. Thin dough sticks to the table
			var k := smoothstep(THIN, 0.022, here) * clampf(over / 0.004, 0.0, 1.0) * 0.45
			pushx = p[4] * k
			pushz = p[5] * k
			work = maxf(work, (absf(pushx) + absf(pushz)) * 1.5)
		work = maxf(work, over * 0.08)
		var slides := pushx * pushx + pushz * pushz > 1e-8
		const WIDE := 1.0 / (0.064 * 0.064)                  # it goes along as one soft body: ahead of the hand forward, further out to the sides a little back, so nothing is squeezed
		for i in N:
			var dx := X[i] - px
			var dz := Z[i] - pz
			var d := dx * dx + dz * dz
			var f := give if d < rr else give * rr / d * maxf(0.0, 1.0 - d * 14.0)
			if slides:
				var w := exp(d * -0.5 * WIDE)
				var a := w * (1.0 - d * WIDE)
				var b := w * WIDE * (pushx * dx + pushz * dz)
				X[i] += dx * (f + b) + pushx * a
				Z[i] += dz * (f + b) + pushz * a
			else:
				X[i] += dx * f
				Z[i] += dz * f
	_worn += 0.02
	_work_in(minf(0.05, work * 6.0))
	if puff > 0.01:                                          # the air goes out of it
		_swell(puff * (1.0 - minf(0.12, work * 8.0)))
	_hear += work
	if _hear > 0.045:
		_hear = 0.0
		Sfx.play("knead", global_position, clampf(work * 60.0, 0.3, 0.7), 1.1 - kneaded * 0.15)
	_stay_on_table()
	_level(0.13)
	if presses % 2:
		_even(0.10)
	elif presses % 4 == 0:
		_round_up(0.08)
	_dirty = true
	_calm = 40


## Keeps the net from getting tangled when it is pushed about: every column drifts a little to the middle of its neighbours
func _even(k: float) -> void:
	for r in range(1, RINGS):
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var i := o + s
			var a := 0 if r == 1 else i - SPOKES
			var b := i + SPOKES
			var c := o + (s + 1) % SPOKES
			var d := o + (s + SPOKES - 1) % SPOKES
			x[i] += ((x[a] + x[b] + x[c] + x[d]) * 0.25 - x[i]) * k
			z[i] += ((z[a] + z[b] + z[c] + z[d]) * 0.25 - z[i]) * k
	var o := N - SPOKES                                      # and its edge pulls itself smooth, like any soft thing
	var px := x[N - 1]
	var pz := z[N - 1]
	k *= 1.6
	for s in SPOKES:
		var i := o + s
		var j := o + (s + 1) % SPOKES
		var hx := x[i]
		var hz := z[i]
		x[i] += ((px + x[j]) * 0.5 - hx) * k
		z[i] += ((pz + z[j]) * 0.5 - hz) * k
		px = hx
		pz = hz
	k /= 1.6
	x[0] += _ring_middle(1).x * k - x[0] * k
	z[0] += _ring_middle(1).y * k - z[0] * k


## the net's own middle back to where the thing is, and none of it over the edge of the table
func _recentre() -> void:
	var mid := Vector2.ZERO
	var all := 0.0
	for i in N:
		mid += Vector2(x[i], z[i]) * v[i]
		all += v[i]
	mid /= all
	if mid.length() < 0.004:
		return
	for i in N:
		x[i] -= mid.x
		z[i] -= mid.y
	var by := global_basis * Vector3(mid.x, 0, mid.y)
	global_position += by
	_goal.origin += by
	_were.clear()
	reset_physics_interpolation()
	_dirty = true


## None of it hangs over the edge of the table, or of the trough it lies in. If it has only wandered there it is pulled back, see _back;
## what is bigger than the table is pressed together
func _stay_on_table() -> void:
	if not lies():
		return
	var at := global_position
	var b := global_basis
	var most := 0.0
	for i in range(N - SPOKES, N):
		most = maxf(most, x[i] * x[i] + z[i] * z[i])
	most = sqrt(most)
	var bakery := kitchen.get_node_or_null("Bakery") as Bakery
	var bowl := bakery.trough_under(self) if bakery else null
	if bowl:                                                 # its wall holds it together
		var c := Vector2(at.x - bowl.global_position.x, at.z - bowl.global_position.z)
		if most + c.length() > BOWL:
			var by := -c.limit_length(most + c.length() - BOWL)
			_back = Vector3(by.x, 0, by.y)
		if most > BOWL:
			for i in N:
				var r := sqrt(x[i] * x[i] + z[i] * z[i])
				var q := _pressed_in(r, BOWL, most) / maxf(r, 1e-4)
				x[i] *= q
				z[i] *= q
		return
	var t := kitchen.table_at(Vector2(at.x, at.z))
	var h2 := t.half - Vector2(0.012, 0.012)
	var m := t.mine(Vector2(at.x, at.z)).abs()
	if m.x + most < h2.x and m.y + most < h2.y or absf(at.y - t.top) > 0.03:
		return
	var on := PackedVector2Array()
	var lo := Vector2(9, 9)
	var hi := Vector2(-9, -9)
	for i in N:
		on.append(t.mine(Vector2(at.x + b.x.x * x[i] + b.z.x * z[i], at.z + b.x.z * x[i] + b.z.z * z[i])))
		lo = lo.min(on[i])
		hi = hi.max(on[i])
	var mid := (lo + hi) * 0.5
	var half := (hi - lo) * 0.5
	var back := (mid.clamp(-(h2 - half).max(Vector2.ZERO), (h2 - half).max(Vector2.ZERO)) - mid).rotated(-t.turn)
	_back = Vector3(back.x, 0, back.y) if back.length() > 0.0005 else _back
	if half.x <= h2.x and half.y <= h2.y:
		return
	for i in N:
		var p := on[i] - mid
		var q := Vector2(signf(p.x) * _pressed_in(absf(p.x), h2.x, half.x), signf(p.y) * _pressed_in(absf(p.y), h2.y, half.y))
		var d := (q - p).rotated(-t.turn)
		x[i] += b.x.x * d.x + b.x.z * d.y
		z[i] += b.z.x * d.x + b.z.z * d.y


var _back := Vector3.ZERO       # so far it still has to be pulled to lie right
var _spot := Vector3.ZERO       # where somebody began to work it: there it stays, a cook keeps it in front of him


## What would reach over the edge pushes the rest back a little, the nearer to the edge the more. `far`: how far out the furthest of it is
static func _pressed_in(a: float, edge: float, far: float) -> float:
	var from := edge * 0.6
	return a if far <= edge or a <= from else from + (a - from) * (edge - from) / (far - from)


func _ring_middle(r: int) -> Vector2:
	var c := Vector2.ZERO
	for s in SPOKES:
		var i := 1 + (r - 1) * SPOKES + s
		c += Vector2(x[i], z[i])
	return c / SPOKES


## Thick dough draws itself together and gets rounder, a thin sheet stays as it is. And what stands too high for its width sinks and gets wider
func _round_up(k: float) -> void:
	var all_ := 0.0
	for i in N:
		all_ += v[i]
	var size := pow(all_, 0.3333)                            # a small ball is as soft as a big one
	var thin := 1.0 - 0.8 * runny()
	k *= smoothstep(0.16 * thin, 0.42 * thin, tall / size)
	if k < 0.0002:
		return
	var o := N - SPOKES
	_dome(k)
	var far := PackedFloat32Array()
	far.resize(SPOKES)
	var all := 0.0
	for s in SPOKES:
		far[s] = sqrt((x[o + s] - x[0]) * (x[o + s] - x[0]) + (z[o + s] - z[0]) * (z[o + s] - z[0]))
		all += far[s]
	all /= SPOKES
	var high := all_ / (PI * all * all * all) - stands()
	var sinks := 1.0 + clampf(high * k * 6.0, 0.0, 0.03)
	if high < 0.0:                                           # folded dough is springy and gathers itself up again
		sinks += maxf(high, -0.3) * k * _spring * 2.2
	var corners := minf(k * (1.0 + 1.6 * _spring), 0.4)      # a fold leaves two of them, they go first
	for s in SPOKES:
		var near_ := (far[(s + 1) % SPOKES] + far[(s + SPOKES - 1) % SPOKES] + far[(s + 2) % SPOKES] + far[(s + SPOKES - 2) % SPOKES]) * 0.25
		var f := (1.0 + ((all + near_) * 0.5 / maxf(far[s], 0.01) - 1.0) * corners) * sinks
		for r in RINGS:
			var i := 1 + r * SPOKES + s
			var q := lerpf(1.0, f, float(r + 1) / RINGS)
			x[i] = x[0] + (x[i] - x[0]) * q
			z[i] = z[0] + (z[i] - z[0]) * q


## how high for its width it stays standing: fresh from the hands it is firm, after a rest it is soft and flat, a batter runs
func stands() -> float:
	return lerpf(lerpf(0.34, 0.50, maxf(tense, 0.5 * dry())), 0.07, runny())


## It draws itself up into a dome. The dough of every column goes a little towards what a round lump of this size would have there, none is lost
func _dome(k: float) -> void:
	var a := _areas()
	var want := PackedFloat32Array()
	want.resize(N)
	var all := v[0]
	var sum := a[0]
	want[0] = a[0]
	for r in range(1, RINGS + 1):
		var up := sqrt(1.0 - pow(0.97 * r / RINGS, 3.0)) + 0.04
		for i in range(1 + (r - 1) * SPOKES, 1 + r * SPOKES):
			want[i] = a[i] * up
			sum += want[i]
			all += v[i]
	var each := all / sum
	for i in N:
		v[i] += (want[i] * each - v[i]) * k
		h[i] = v[i] / a[i]


## Heights follow from the areas. What stands higher sinks towards its neighbours, faster where it is steep: soft food can't stand up like a wall
func _level(flow: float) -> void:
	var a := _areas()
	var H := h
	var V := v
	var X := x
	var Z := z
	for i in N:
		H[i] = V[i] / a[i]
	for r in range(1, RINGS + 1):
		var o := 1 + (r - 1) * SPOKES
		var inward := flow * (1.0 if r < RINGS else 0.7)
		for s in SPOKES:
			var i := o + s
			var j := o + s + 1 if s < SPOKES - 1 else o
			var k := flow
			for turn in 2:
				var dh := H[i] - H[j]
				if turn and r >= RINGS - 1:                      # thick dough has a round edge, a thin sheet a straight one
					dh += H[j] * smoothstep(0.006, 0.030, H[j]) * (0.42 if r == RINGS else 0.12)
				var up := absf(dh)
				if up > 0.0002:
					var dx := X[i] - X[j]
					var dz := Z[i] - Z[j]
					var steep := up - 0.45 * sqrt(dx * dx + dz * dz)
					var move := dh * k
					if steep > 0.0:
						move += signf(dh) * steep * 0.30
					move *= minf(a[i], a[j])
					V[i] -= move
					V[j] += move
					H[i] = V[i] / a[i]
					H[j] = V[j] / a[j]
				j = 0 if r == 1 else i - SPOKES
				k = inward


# ------------------------------------------------------------ the rolling pin

## One bit of rolling: the pin lies from a to b (in the dough's own space, seen from above), its underside at `low`, and has just moved by `m`.
## What it squashes goes ahead of it and a little behind. `r`: how thick the pin is. True if there was dough under it
func roll(a: Vector2, b: Vector2, low: float, m: Vector2, r: float) -> bool:
	new = false
	if bend:
		_lay_flat()
	presses += 1
	_touched = Engine.get_physics_frames()
	_spring = 0.0
	_press_plies()
	var along := (b - a).normalized()
	var long := (b - a).length()
	var n := Vector2(-along.y, along.x)
	var way := m.dot(n)
	if way < 0.0:
		n = -n
		way = -way
	const PARTS := 9
	var high := PackedFloat32Array()
	var many := PackedFloat32Array()
	high.resize(PARTS)
	many.resize(PARTS)
	var w := 0.016 + r * 0.25
	for i in N:
		var dx := x[i] - a.x
		var dz := z[i] - a.y
		var s := dx * n.x + dz * n.y
		if s > w or s < -w:
			continue
		var t := (dx * along.x + dz * along.y) / long
		if t < 0.0 or t > 1.0:
			continue
		var j := int(t * (PARTS - 0.001))
		high[j] += h[i]
		many[j] += 1.0
	var gives := PackedFloat32Array()                        # how much longer the dough gets here, for every metre the pin goes
	gives.resize(PARTS)
	var any := false
	for j in PARTS:
		if many[j] > 0.0:
			var here := high[j] / many[j]
			var to := maxf(maxf(low, SHEET), here * 0.66)
			if here > to + 0.0002:
				gives[j] = here / to - 1.0
				any = true
	if not any or way < 0.00001:
		return any
	for turn in 3:                                           # the strips hang together: thick ones take their thin neighbours along
		var last := gives[0]
		for j in PARTS:
			var now := gives[j]
			var next := gives[j + 1] if j < PARTS - 1 else now
			if many[j] == 0.0:
				now = (last + next) * 0.5
			gives[j] = now * 0.4 + (last + next) * 0.3
			last = now
	for i in N:
		var dx := x[i] - a.x
		var dz := z[i] - a.y
		var t := (dx * along.x + dz * along.y) / long
		if t < -0.05 or t > 1.05:
			continue
		var f := clampf(t, 0.0, 1.0) * (PARTS - 1)
		var j := mini(int(f), PARTS - 2)
		var give := lerpf(gives[j], gives[j + 1], f - j) * way
		if give <= 0.0:
			continue
		var s := (dx * n.x + dz * n.y) / w
		var go := give * (0.68 * clampf(s, 0.0, 1.0) + 0.32 * clampf(s, -1.0, 0.0))
		var side := (t - 0.5) * give * 0.55 * exp(-s * s * 0.3)      # and a little wider
		x[i] += n.x * go + along.x * side
		z[i] += n.y * go + along.y * side
	_worn += 0.02
	tense = minf(1.0, tense + way * 0.12)
	_draws = maxf(_draws, tense * 0.16)
	if puff > 0.01:
		_swell(puff * 0.985)
	_hear += way
	if _hear > 0.11:
		_hear = 0.0
		Sfx.play("roll", global_position, clampf(way * 30.0, 0.25, 0.8), 1.05)
	_stay_on_table()
	_level(0.02)
	_even(0.02)
	_dirty = true
	_calm = 40
	return true


## The baker's cushion is pressed on it, a little further with every call: whatever stands higher than `low` makes room for itself outwards, the same
## amount of dough all the way round. `k`: so much of the way there, 0 to 1
func flatten(low: float, k: float) -> void:
	new = false
	if bend:
		_lay_flat()
	presses += 1
	_touched = Engine.get_physics_frames()
	_spring = 0.0
	_press_plies()
	low = maxf(low, SHEET)
	var a := _areas()
	var c := Vector2(x[0], z[0])
	var first := pow(maxf(1.0, h[0] / low), k)
	var most := 0.0
	var mean := 0.0
	for s in SPOKES:
		mean += c.distance_to(Vector2(x[_id(RINGS, s)], z[_id(RINGS, s)])) / SPOKES
	for s in SPOKES:
		var rounder := pow(clampf(mean / maxf(c.distance_to(Vector2(x[_id(RINGS, s)], z[_id(RINGS, s)])), 0.01), 0.5, 2.0), k * 0.6)      # going round makes it round
		var was := a[0] / SPOKES
		var now := was * first
		for r in range(1, RINGS + 1):
			var i := _id(r, s)
			var g := pow(maxf(1.0, h[i] / low), k)
			var f := sqrt((now + a[i] * g * 0.5) / (was + a[i] * 0.5)) * rounder
			was += a[i]
			now += a[i] * g
			most = maxf(most, f)
			x[i] = c.x + (x[i] - c.x) * f
			z[i] = c.y + (z[i] - c.y) * f
	_worn += 0.03
	tense = minf(1.0, tense + 0.02)
	if puff > 0.01:
		_swell(puff * 0.8)
	_hear += (most - 1.0) * 0.5
	if _hear > 0.045:
		_hear = 0.0
		Sfx.play("knead", global_position, clampf((most - 1.0) * 5.0, 0.25, 0.6), 1.1)
	_stay_on_table()
	_level(0.10)
	_even(0.05)
	_dirty = true
	_calm = 40


# ------------------------------------------------------------ a folded sheet

const LEAF := 0.0095             # metres: a dough no higher than this is a sheet, and keeps its layers when it is folded
const MOST_PLIES := 9.0          # more than that and it is a lump again

## how thick one layer of it is, metres
func ply() -> float:
	return amount() / maxf(_ground_area(), 1e-6) / plies


## the table under it, square metres
func _ground_area() -> float:
	var t := 0.0
	for a in _areas():
		t += a
	return t


## it is one dough again: somebody rolled it, or pushed something into it
func _press_plies() -> void:
	plies = 1.0
	glued = 0.0


## could a knife cut noodles from it?
func folded() -> bool:
	return plies > 1.4 and lies() and not taken() and bend.is_empty() and pull.is_empty()


# ------------------------------------------------------------ laying an edge over

## how far out the dough reaches this way
func far_out(way: Vector2) -> float:
	var out := 0.0
	for i in range(N - SPOKES, N):
		out = maxf(out, x[i] * way.x + z[i] * way.y)
	return out


## how far the edge is from the middle, straight out this way
func edge_at(way: Vector2) -> float:
	return _exit(_rim(), Vector2.ZERO, way)


## fingers under the edge that lies furthest this way
func take_edge(way: Vector2) -> void:
	new = false
	if bend:
		_lay_flat()
	_read_grid()
	_net_over(Vector2.ZERO, 0.0)
	_read_grid()
	bend = {way = way.normalized(), far = far_out(way.normalized()), by = 0.0, lies = 0.0, held = true, sheet = plies > 1.01 or tall < LEAF and radius > 0.05}
	Sfx.play("fold", global_position, 0.55)


## and it comes back over the dough by this much, metres
func fold_to(by: float, softly := false) -> void:
	if bend:
		by = clampf(by, 0.0, fold_most())
		bend.want = by
		if not softly:
			bend.by = by
		_dirty = true


## no further than to the other edge
func fold_most() -> float:
	return (bend.far + far_out(-bend.way)) * 0.96


func let_edge() -> void:
	if bend:
		bend.held = false


## turned a little on the spot, once it lies flat again: nobody kneads it twice the same way. Radians
func spin(by: float) -> void:
	new = false
	if not bend.get("sheet", false):                         # a sheet is folded the same way again: that makes a long strip
		_spin = by


var _spin := 0.0

# ------------------------------------------------------------ whirled on two fists

const WIDENS := 0.0125           # so much wider with every radian
var whirl := 0.0                 # radians a second
var _whirled := 0.0              # how far round, not yet in the net itself
var _fists := 0.0                # they are so far from its middle. 0: a hand has it by its edge


func on_fists(apart: float) -> void:
	new = false
	_fists = apart


func off_fists() -> void:
	_fists = 0.0


## no thinner than this: smooth, rested dough goes thin, rough dough would tear
func thinnest() -> float:
	return lerpf(0.0075, 0.0019, clampf(kneaded - 0.35 * tense, 0.0, 1.0))


func _whirls(dt: float) -> void:
	_whirled += whirl * dt
	var go := absf(whirl) * dt
	if go > 0.0:
		var t := amount() / (PI * radius * radius)
		var more := WIDENS * go * smoothstep(1.0, 1.5, t / thinnest()) * smoothstep(0.215, 0.19, radius)
		if more > 0.00001:
			for i in N:
				x[i] *= 1.0 + more
				z[i] *= 1.0 + more
				h[i] /= (1.0 + more) * (1.0 + more)
			radius *= 1.0 + more
			tall /= (1.0 + more) * (1.0 + more)
			_worn += more * 3.0
			tense = minf(1.0, tense + more * 0.5)
			_draws = maxf(_draws, tense * 0.10)
			_dirty = true
		if _whirled > 1.5 or _whirled < -1.5:
			_rounder(0.16)
			_turn(_whirled)
			_whirled = 0.0
			Sfx.play("whoosh", global_position, clampf(absf(whirl) * 0.03, 0.05, 0.30), 0.7 + absf(whirl) * 0.03)
	whirl *= exp(-(1.1 if holders else 9.0) * dt)
	if absf(whirl) < 0.2 and _fists == 0.0 or holders.is_empty():
		_turn(_whirled)
		_whirled = 0.0
		whirl = 0.0
		_new_body()
	_mat.set_shader_parameter("whirl", Vector2(_whirled, smoothstep(0.5, 9.0, absf(whirl))))


## what whirls becomes a circle
func _rounder(k: float) -> void:
	var o := N - SPOKES
	var all := 0.0
	var far := PackedFloat32Array()
	for s in SPOKES:
		far.append(maxf(sqrt(x[o + s] * x[o + s] + z[o + s] * z[o + s]), 0.01))
		all += far[s] / SPOKES
	for s in SPOKES:
		var f := lerpf(1.0, all / far[s], k)
		for r in RINGS:
			var i := 1 + r * SPOKES + s
			var q := lerpf(1.0, f, float(r + 1) / RINGS)
			x[i] *= q
			z[i] *= q
	var ar := _areas()
	for i in N:
		h[i] = lerpf(v[i] / ar[i], h[i], 0.5)


var _lies_on := 0.0              # 1: on the fists

func _on_hands(dt: float) -> void:
	var want := 1.0 if _fists > 0.0 else 0.0
	_lies_on = move_toward(_lies_on, want, dt / 0.25)
	var flies := smoothstep(0.5, 9.0, absf(whirl))
	_mat.set_shader_parameter("hang", lerpf(soft(), lerpf(1.7, 0.3, flies), _lies_on))
	_mat.set_shader_parameter("fists", 0.045 * _lies_on)
	if holders:
		_mat.set_shader_parameter("held_at", _held_at().lerp(Vector3.ZERO, _lies_on))


## a lump hangs down on all sides of the palm under it, a sheet from the hand at its edge
func _held_at() -> Vector3:
	return holders[0].grip * (Vector3(0.0, -0.0165, -0.030) if lumpy() else Vector3(0.0, -0.0185, -0.048))


func _turn(by: float) -> void:
	var c := cos(by)
	var s := sin(by)
	for i in N:
		var px := x[i]
		x[i] = px * c + z[i] * s
		z[i] = z[i] * c - px * s
	ply_way = Vector2(ply_way.x * c + ply_way.y * s, ply_way.y * c - ply_way.x * s)
	_were.clear()
	_dirty = true


## where the edge that is being laid over is now, and which way its underside faces, in the dough's own space
func held_edge() -> Array:
	var w: Vector2 = bend.way
	var e := _edge_place(w)
	var p := _bent(e.x, e.y, 0.5 * _look(_gh, e.x * 0.95, e.y * 0.95), 0.004)
	var q := _bent(e.x * 0.94, e.y * 0.94, 0.5 * _look(_gh, e.x * 0.9, e.y * 0.9), 0.004)
	return [p, (p - q).normalized()]


func _edge_place(way: Vector2) -> Vector2:
	return way * edge_at(way)


## Where a bit of dough goes when the edge is laid over: straight up to the fold, round it, and on flat over what lies there.
## px pz: where it lay, y: how high in the dough, thick: how thick the dough was there
func _bent(px: float, pz: float, y: float, thick: float) -> Vector3:
	var w: Vector2 = bend.way
	var fold: float = bend.far - bend.by * 0.5
	var s := px * w.x + pz * w.y
	if s <= fold:
		return Vector3(px, y, pz)
	var a := s - fold
	var round_ := _bend_h + 0.004 + 0.25 * _bend_h                     # the middle it bends around
	var turn := PI * maxf(round_ - _bend_h * 0.5, 0.003)
	var to: float
	var up: float
	if a < turn:
		var t := PI * a / turn
		to = fold + sin(t) * (round_ - y)
		up = round_ - cos(t) * (round_ - y)
	else:
		to = fold - (a - turn)
		var on := _look(_gh, px + w.x * (to - s), pz + w.y * (to - s))
		up = lerpf(2.0 * round_ - y, on + 0.002 + maxf(thick - y, 0.0), smoothstep(0.0, 0.04, a - turn))
	var lies: float = bend.lies
	if lies > 0.0:                                           # settling down: at the end it is exactly the shape the new net gets
		var end := fold - a
		var on := _look(_gh, px + w.x * (end - s), pz + w.y * (end - s))
		to = lerpf(to, end, lies)
		up = lerpf(up, on + maxf(thick - y, 0.0), lies)
	return Vector3(px + w.x * (to - s), up, pz + w.y * (to - s))


var _bend_h := 0.02              # how thick it is at the fold


func _bend_thick() -> void:
	var w: Vector2 = bend.way
	var fold: float = bend.far - bend.by * 0.5
	var side := Vector2(-w.y, w.x)
	var sum := 0.0
	var n := 0
	for k in range(-3, 4):
		var p := w * fold + side * (k * radius * 0.22)
		var y := _look(_gh, p.x, p.y)
		if y > 0.001:
			sum += y
			n += 1
	_bend_h = sum / n if n else 0.004


## the fold lies: a new net over the same shape. What was the underside of the edge is the top now
func _lay_flat() -> void:
	if bend.is_empty():
		return
	var w: Vector2 = bend.way
	var fold: float = bend.far - bend.by * 0.5
	var by: float = bend.by
	var sheet: bool = bend.get("sheet", false)
	var ground := _ground_area()
	_were.clear()
	if by < 0.006:
		bend = {}
		_dirty = true
		return
	bend = {}
	Sfx.play("flop", global_position, 0.35 if tall < 0.012 else 0.55)
	var seam := _net_over(w, fold)
	var much := clampf(by / (radius * 1.2), 0.0, 1.0) * smoothstep(0.010, 0.03, tall)
	kneaded = minf(1.0, kneaded + 0.09 * much * (1.0 - 0.6 * maxf(runny(), dry())))
	tense = minf(1.0, tense + 0.14 * much)
	_work_in(0.4 * much)
	if puff > 0.01:
		_swell(puff * (1.0 - 0.4 * much))
	_marks.fill(0)
	for i in seam.size():                                    # the seam: it goes away as you knead on
		var p := seam[i]
		var q := seam[(i + 1) % seam.size()]
		var many := clampi(int(p.distance_to(q) / 0.006), 1, 8) if i < seam.size() - 1 else 1
		for j in many:
			var o := p.lerp(q, float(j) / many)
			_mark(o.x, o.y, 0.006, 0.55)
	_worn = 2.0
	_spring = 1.0
	if sheet:                                                # a thin one only lies double: it keeps its corners and its layers
		_spring = 0.0
		glued = maxf(glued, smoothstep(0.30, 0.05, floury))
		plies *= clampf(ground / maxf(_ground_area(), 1e-6), 1.0, 2.2)
		ply_way = w
		if plies > MOST_PLIES:
			_press_plies()
			_spring = 1.0
	_back = Vector3(_spot.x - global_position.x, 0, _spot.z - global_position.z).limit_length(0.05) if _spot.distance_to(global_position) < 0.25 else Vector3.ZERO
	_stay_on_table()
	_new_body()
	_dirty = true
	_calm = 90 if plies < 1.01 else 0


## A new, even net over the shape as it was read into the grid. With w: what lies further out than `fold` that way comes back over the rest.
## Gives back where the edge that was laid over lies now
func _net_over(w: Vector2, fold: float) -> PackedVector2Array:
	var folds := w != Vector2.ZERO
	var before := amount()
	var mid := Vector2.ZERO                                  # of all the dough, folded
	for i in N:
		var s := x[i] * w.x + z[i] * w.y
		var p := Vector2(x[i], z[i])
		mid += (p - w * 2.0 * maxf(0.0, s - fold)) * v[i]
	mid /= before
	var rim := _rim()
	var low := PackedVector2Array()
	var top := PackedVector2Array()
	for k in rim.size():
		var p := rim[k]
		var q := rim[(k + 1) % rim.size()]
		var sp := p.dot(w) - fold
		var sq := q.dot(w) - fold
		if sp <= 0.0:
			low.append(p)
		else:
			top.append(p - w * 2.0 * sp)
		if sp * sq < 0.0:
			var c := p.lerp(q, sp / (sp - sq))
			low.append(c)
			top.append(c)
	var far := PackedFloat32Array()
	far.resize(SPOKES * 2)
	for k in SPOKES * 2:
		var u := Vector2.from_angle(PI * k / SPOKES)
		far[k] = maxf(maxf(_exit(low, mid, u), _exit(top, mid, u) if folds else 0.0), 0.01)
	var soft := far.duplicate()
	if folds:
		for turn in 3:
			for k in SPOKES * 2:
				soft[k] = far[k] * 0.4 + (far[(k + 1) % (SPOKES * 2)] + far[(k + SPOKES * 2 - 1) % (SPOKES * 2)]) * 0.3
			far = soft.duplicate()
		var all := 0.0
		for q in soft:
			all += q / soft.size()
		var tower := pow(before / (PI * all * all * all) / 1.1, 0.3333)      # folded and folded again without a rest: it can't pile up endlessly
		if tower > 1.0:
			for k in SPOKES * 2:
				soft[k] *= tower
	var i := 0
	for r in RINGS + 1:
		for s in (1 if r == 0 else SPOKES):
			var q := float(r) / RINGS
			var k := 2 * s + r % 2
			var p := mid + Vector2.from_angle(PI * k / SPOKES) * soft[k % (SPOKES * 2)] * q
			var l := mid.lerp(p, 0.93) if r == RINGS else p      # an edge column stands for the dough just inside it
			if folds:
				var out := l.dot(w) - fold
				var m := l - w * 2.0 * out
				var over := _look(_gw, m.x, m.y) > 0.4 and out <= 0.0
				h[i] = maxf((_look(_gh, l.x, l.y) if out <= 0.0 else 0.0) + (_look(_gh, m.x, m.y) if over else 0.0), 0.002)
				_skin[i] = _look_skin(m) + UNDER if over else _look_skin(l)
			else:
				h[i] = maxf(_look(_gh, l.x, l.y), 0.002)
				_skin[i] = _look_skin(l)
			x[i] = p.x - mid.x
			z[i] = p.y - mid.y
			i += 1
	_weigh(before)
	if _swap < 1.0:
		_swap = 1.0
		_mat.set_shader_parameter("swap", 0.0)
	var by_ := global_basis * Vector3(mid.x, 0, mid.y)
	global_position += by_
	_goal.origin += by_
	reset_physics_interpolation()
	for k in top.size():
		top[k] -= mid
	return top


func _rim() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(N - SPOKES, N):
		out.append(Vector2(x[i], z[i]))
	return out


## how far one can go from c in the direction u until the last edge of a shape
static func _exit(shape: PackedVector2Array, c: Vector2, u: Vector2) -> float:
	var out := 0.0
	var n := shape.size()
	for k in n:
		var p := shape[k] - c
		var d := shape[(k + 1) % n] - c - p
		var den := u.x * d.y - u.y * d.x
		if absf(den) < 1e-9:
			continue
		var t := (p.x * d.y - p.y * d.x) / den
		var q := (p.x * u.y - p.y * u.x) / den
		if q >= -0.001 and q <= 1.001 and t > out:
			out = t
	return out


## the whole shape as a grid of squares
func _read_grid() -> void:
	_gh.resize(G * G)
	_gw.resize(G * G)
	_gu.resize(G * G)
	_gh.fill(0.0)
	_gw.fill(0.0)
	_gu.fill(Vector2.ZERO)
	_half = 0.0
	for i in range(N - SPOKES, N):
		_half = maxf(_half, maxf(absf(x[i]), absf(z[i])))
	_half += 0.012
	var per := (G - 1) / (2.0 * _half)
	for t in range(0, _index_top, 3):
		var a := _index[t]
		var b := _index[t + 1]
		var c := _index[t + 2]
		var ax := (x[a] + _half) * per
		var ay := (z[a] + _half) * per
		var bx := (x[b] + _half) * per
		var by := (z[b] + _half) * per
		var cx := (x[c] + _half) * per
		var cy := (z[c] + _half) * per
		var area := (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
		if absf(area) < 1e-7:
			continue
		var inv := 1.0 / area
		for gy in range(maxi(0, ceili(minf(ay, minf(by, cy)))), mini(G - 1, floori(maxf(ay, maxf(by, cy)))) + 1):
			for gx in range(maxi(0, ceili(minf(ax, minf(bx, cx)))), mini(G - 1, floori(maxf(ax, maxf(bx, cx)))) + 1):
				var kb := ((gx - ax) * (cy - ay) - (cx - ax) * (gy - ay)) * inv
				var kc := ((bx - ax) * (gy - ay) - (gx - ax) * (by - ay)) * inv
				var ka := 1.0 - kb - kc
				if ka < -0.001 or kb < -0.001 or kc < -0.001:
					continue
				var j := gy * G + gx
				_gh[j] = h[a] * ka + h[b] * kb + h[c] * kc
				_gw[j] = 1.0
				_gu[j] = _skin[a] * ka + _skin[b] * kb + _skin[c] * kc


## soft look-up in the grid. Only squares with dough count, so the edge doesn't fade away
func _look(what: PackedFloat32Array, px: float, pz: float) -> float:
	var per := (G - 1) / (2.0 * _half)
	var fx := (px + _half) * per
	var fy := (pz + _half) * per
	if fx < 0.0 or fy < 0.0 or fx >= G - 1 or fy >= G - 1:
		return 0.0
	var gx := int(fx)
	var gy := int(fy)
	fx -= gx
	fy -= gy
	var j := gy * G + gx
	var a := (1.0 - fx) * (1.0 - fy) * _gw[j]
	var b := fx * (1.0 - fy) * _gw[j + 1]
	var c := (1.0 - fx) * fy * _gw[j + G]
	var d := fx * fy * _gw[j + G + 1]
	var all := a + b + c + d
	if all < 0.25:
		return 0.0
	return (what[j] * a + what[j + 1] * b + what[j + G] * c + what[j + G + 1] * d) / all


func _look_skin(p: Vector2) -> Vector2:
	var per := (G - 1) / (2.0 * _half)
	var fx := clampf((p.x + _half) * per, 0.0, G - 1.001)
	var fy := clampf((p.y + _half) * per, 0.0, G - 1.001)
	var gx := int(fx)
	var gy := int(fy)
	fx -= gx
	fy -= gy
	var j := gy * G + gx
	var a := (1.0 - fx) * (1.0 - fy) * _gw[j]
	var b := fx * (1.0 - fy) * _gw[j + 1]
	var c := (1.0 - fx) * fy * _gw[j + G]
	var d := fx * fy * _gw[j + G + 1]
	var all := a + b + c + d
	if all < 0.02:
		return p / TILE + Vector2(0.5, 0.5)
	return (_gu[j] * a + _gu[j + 1] * b + _gu[j + G] * c + _gu[j + G + 1] * d) / all


## height above the board at a point, 0 outside
func height(px: float, pz: float) -> float:
	var best := 9.0
	var s := 0.0
	var w := 0.0
	for i in N:
		var dx := x[i] - px
		if dx > 0.02 or dx < -0.02:
			continue
		var d := dx * dx + (z[i] - pz) * (z[i] - pz)
		if d < best:
			best = d
		if d < 0.0004:
			var k := 1.0 / (d + 0.000004)
			s += h[i] * k
			w += k
	return s / w if best < 0.0003 else 0.0


## the same for whoever asks for many places at once: call read() before, then quick_height() as often as you like
func read() -> void:
	_read_grid()


func quick_height(px: float, pz: float) -> float:
	return _look(_gh, px, pz)


func amount() -> float:
	var t := 0.0
	for k in v:
		t += k
	return t


# ------------------------------------------------------------ for the hands

## on the table, where hands and pins can work on it
func lies() -> bool:
	return holders.is_empty() and inside == null and not afloat and not shelved and skin.visible and global_basis.y.y > 0.8


## somebody else's by now: a pizza is this dough with things on it, and nobody pulls bits off a pizza
func taken() -> bool:
	var pizzas := kitchen.get_node_or_null("Pizzas")
	return pizzas != null and "all" in pizzas and pizzas.all.has(id)


func press_here(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p
	return Vector2(q.x, q.z).length() < radius * 0.74 and lies()


func top_at(p: Vector3) -> float:
	var q := global_transform.affine_inverse() * p
	return global_position.y + maxf(height(q.x, q.z), THIN)


func floor_y() -> float:
	return global_position.y + THIN


## called every physics tick for hands that lean on something
func feel(points: Array, hand := 0) -> void:
	var inv := global_transform.affine_inverse()
	var out := []
	var now := []
	var before: Array = _were.get(hand, [-9])
	var fresh_: bool = Engine.get_physics_frames() - before[0] > 4 or before.size() != points.size() + 1
	if points.size() == 7:                                   # the fingers press by twos, that is enough and half the work
		var two := func(a: int, b: int) -> Array: return [((points[a][0] as Vector3) + (points[b][0] as Vector3)) * 0.5, 0.016]
		points = [points[0], points[1], two.call(3, 4), two.call(5, 6)]
	for k in points.size():
		var p: Array = points[k]
		now.append(p[0])
		var q: Vector3 = inv * (p[0] as Vector3)
		var low := q.y - float(p[1])
		var top := height(q.x, q.z)
		if top > 0.0 and top - low > 0.0008:
			var m := Vector3.ZERO if fresh_ else (inv.basis * ((p[0] as Vector3) - (before[k + 1] as Vector3))).limit_length(0.03)
			out.append([snappedf(q.x, 0.0005), snappedf(q.z, 0.0005), snappedf(low, 0.0005), p[1], snappedf(m.x, 0.0002), snappedf(m.z, 0.0002)])
	_were[hand] = [Engine.get_physics_frames()] + now
	if out:
		kitchen.press(self, out)
		(kitchen.get_node("Bakery") as Bakery).done(self)    # a moment after the last press everybody gets the host's shape


## a rolling pin that somebody holds, called every other physics tick: a and b are its two ends in the world, r how thick it is
func pinned(a: Vector3, b: Vector3, r: float) -> void:
	var inv := global_transform.affine_inverse()
	var p := inv * a
	var q := inv * b
	var was := _pin
	_pin = [a, b]
	if was.is_empty() or maxf(p.y, q.y) - r > tall + 0.05:
		return
	var m := inv.basis * ((a + b) - (was[0] as Vector3) - (was[1] as Vector3)) * 0.5
	if Vector2(m.x, m.z).length() > 0.08 or Vector2(m.x, m.z).length() < 0.0004:
		return
	var out := []
	for k: float in [p.x, p.z, q.x, q.z, maxf(minf(p.y, q.y) - r, 0.0), m.x, m.z, r]:
		out.append(snappedf(k, 0.0002))
	(kitchen.get_node("Bakery") as Bakery).act(self, "roll", out)


## how high the dough stands under a pin that lies like this
func under_pin(a: Vector3, b: Vector3) -> float:
	var inv := global_transform.affine_inverse()
	var p := inv * a
	var q := inv * b
	var u := Vector2(q.x - p.x, q.z - p.z)
	var long := u.length()
	u /= long
	var sum := 0.0
	var n := 0.0
	for i in N:
		var dx := x[i] - p.x
		var dz := z[i] - p.z
		var t := dx * u.x + dz * u.y
		var s := dx * u.y - dz * u.x
		if t > 0.0 and t < long and s < 0.022 and s > -0.022:
			var k := h[i] * h[i]                                    # it rides on what is high
			sum += h[i] * k
			n += k
	return sum / n if n > 0.0 else 0.0


## held up it hangs down: this is how far below the hand its lowest point is
func hangs() -> float:
	return _hangs_by(_sag)


func _hangs_by(sag: float) -> float:
	var far := radius if lumpy() else 1.85 * radius
	var bow := maxf(2.0 * soft() * sag, 0.02)
	var turn := minf(bow * far, 1.42)
	return (1.0 - cos(turn)) / bow + (far - turn / bow) * sin(turn)


## it hangs no deeper than to the table under it: there it lies down again
func _sags() -> float:
	var under := Vector2(global_position.x, global_position.z)
	if _sag < 0.01 or global_basis.y.y < 0.5 or kitchen.table_gap(under) > 0.0:
		return _sag
	var room := global_position.y - kitchen.top_at(under)
	if room < -0.05 or room > 2.0 * radius or _hangs_by(_sag) <= room:
		return _sag
	var a := 0.0
	var b := _sag
	for i in 7:
		var m := (a + b) * 0.5
		if _hangs_by(m) > room:
			b = m
		else:
			a = m
	return a


## how far it bends when it is lifted: a lump a little, a thin sheet like a cloth
func soft() -> float:
	return lerpf(HANG, 4.6, smoothstep(0.016, 0.005, tall))


func wide() -> float:
	return radius


## A lump lies in the open hand and flops down round it. Only a sheet is thin enough to hang from its edge
func lumpy() -> bool:
	return tall > 0.012


## it hangs from the fingers. A pizza doesn't, or everything would slide off it: the open hand carries it flat
func limp() -> bool:
	return not lumpy() and not taken()


const PALM := {grips = [{ball = Vector3(0, 0.030, 0), r = 0.030}]}      # the palm is where it touches the table with its middle
const TRAY := {grips = [{ball = Vector3(0, -0.012, 0), r = 0.010}]}      # so low that the thumb stays under it

func grip_for(side: float, near: Vector3, arm: Vector3) -> Transform3D:
	return _by_its_edge(near, arm) if limp() else Grips.under(PALM if lumpy() else TRAY, side, near, arm)


func use_grip(side: float, was: Transform3D, arm: Vector3) -> Transform3D:
	return _by_its_edge(was.origin, arm) if limp() else Grips.under(PALM if lumpy() else TRAY, side, was.origin, arm)


func easy_grip(side: float, near: Vector3, arm: Vector3, _at := global_transform) -> Transform3D:
	return _by_its_edge(near, arm) if limp() else Grips.best(card, side, near, arm)


## a sheet between thumb and fingers, on the side where the arm comes from, as near as that goes to where you took it
func _by_its_edge(near: Vector3, arm: Vector3) -> Transform3D:
	var flat := Vector3(arm.x, 0, arm.z).normalized()
	if flat.is_zero_approx():
		flat = Vector3.BACK
	var out := (Vector3(near.x, 0, near.z).limit_length(radius) / radius + flat * 1.3).normalized()
	var z := (out + flat * 0.5).normalized()
	return Grips._at(Basis(Vector3.UP.cross(z), Vector3.UP, z), _edge_place(Vector2(out.x, out.z)).length() * out - out * 0.035 + Vector3.UP * tall * 0.5, Vector3(0, -0.0185, -0.048))


## what goes on in it while nobody touches it
func _live(dt: float) -> void:
	_age += dt
	if _age < 0.25:
		return
	tense *= exp(-_age / (16.0 if cover > 0.5 else 26.0))
	var old := float(mix.get("leaven", 0.0)) / maxf(grams(), 1.0)
	if old > 0.004 and puff < 1.0 and holders.is_empty():
		var warm := Heat.at(kitchen, global_position + Vector3.UP * 0.05)
		_swell(minf(1.0, puff + _age / RISES * lerpf(0.4, 1.0, smoothstep(0.01, 0.10, old)) * (1.0 + 2.5 * smoothstep(0.05, 0.35, warm)) * (1.4 if cover > 0.5 else 1.0)))
	_age = 0.0
	if _calm == 0 and holders.is_empty() and tall > 0.010:
		var all := amount()
		if all / (PI * radius * radius * radius) > stands() + 0.015:       # it goes soft and sinks
			_calm = 6


const RISES := 75.0              # seconds until it is twice as big, with enough leaven, away from the fire


## it is this much risen now
func _swell(to: float) -> void:
	var by := (1.0 + 1.1 * to) / (1.0 + 1.1 * puff)
	puff = to
	if absf(by - 1.0) > 1e-5:
		for i in N:
			v[i] *= by
		_calm = maxi(_calm, 6)
		_dirty = true


func _physics_process(dt: float) -> void:
	super(dt)
	if shelved:
		return
	_live(dt)
	if _back != Vector3.ZERO:
		if holders:
			_back = Vector3.ZERO
		else:
			var by := _back * 0.10
			_back = _back - by if _back.length() > 0.0008 else Vector3.ZERO
			global_position += by
			_goal.origin += by
	if _draws > 0.002 and holders.is_empty() and Engine.get_physics_frames() - _touched > 12:             # a sheet that had no rest shrinks back
		var by := minf(_draws * 0.08 + 0.0004, _draws)
		_draws -= by
		for i in N:
			x[i] *= 1.0 - by
			z[i] *= 1.0 - by
		_level(0.02)
		_dirty = true
		_calm = maxi(_calm, 8)
	if _calm > 0 and holders.is_empty():
		_calm -= 1
		if _calm % (2 if _spring > 0.05 else 3) == 0 and Engine.get_physics_frames() - _touched > 3:      # it springs back a little, then rests
			_level(lerpf(0.09, 0.22, _spring) if _calm > 30 else 0.012)
			_round_up(0.02 + 0.20 * _spring)
			if _spring > 0.05:
				_even(0.10 * _spring)
				_spring *= 0.95
			_dirty = true
		if _calm == 0:
			_recentre()
			_new_body()
			if puff < 0.05 and tall > pow(amount(), 0.3333) * 0.8:           # a tower can't stand
				_calm = 20


## The light on what you aim at is laid over a thing a second time. Over a skin that its own shader moves that shows as blotches, so this one
## lights up by itself
func _light_up() -> void:
	var o := skin.material_overlay
	if o == _nothing or o == null and not _aimed:
		return
	_aimed = o != null
	if o:
		if _nothing == null:
			_nothing = ShaderMaterial.new()
			_nothing.shader = Shader.new()
			_nothing.shader.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never; void vertex() { VERTEX = vec3(0.0); }"
		skin.material_overlay = _nothing
	_mat.set_shader_parameter("aimed", 1.0 if _aimed else 0.0)


static var _nothing: ShaderMaterial
var _aimed := false


func _process(dt: float) -> void:
	_light_up()
	if skin.scale.x > 1.0:
		skin.scale = Vector3.ONE * maxf(1.0, lerpf(1.0, skin.scale.x, exp(-10.0 * dt)) - 0.0002)
	if _lined > 0:
		_lined -= 1
		if _lined == 0:
			_mat.set_shader_parameter("line", Vector4.ZERO)
	if _deep > 0.0:
		_deep = maxf(0.0, _deep - dt * 1.5)
		_mat.set_shader_parameter("low", _deep * _deep * (3.0 if shelved else 1.0))
	var want := clampf(global_basis.y.y, 0.0, 1.0) if holders else 0.0       # held upright before the wall of the tannour it doesn't hang towards it
	if absf(_sag - want) > 0.001:
		_sag = lerpf(_sag, want, 1.0 - exp(-(18.0 if holders and want < _sag else 6.0) * dt))
		if holders:
			_mat.set_shader_parameter("held_at", _held_at())
	if holders or _lies_on > 0.0 or _sag > 0.01:
		_mat.set_shader_parameter("sag", _sags())
		_on_hands(dt)
	elif _sag > 0.0:
		_sag = 0.0
		_mat.set_shader_parameter("sag", 0.0)
	if whirl != 0.0 or _whirled != 0.0:
		_whirls(dt)
	if bend and bend.held and bend.has("want") and absf(bend.want - bend.by) > 0.0002:      # a friend's hand, told ten times a second
		bend.by = lerpf(bend.by, bend.want, 1.0 - exp(-18.0 * dt))
		_dirty = true
	if bend and not bend.held:                               # let go of: it sinks down onto the rest
		bend.lies = minf(1.0, bend.lies + dt / 0.16)
		_dirty = true
		if bend.lies >= 1.0:
			_lay_flat()
	if pull:
		if pull.held:
			if (pull.want as Vector3).distance_to(pull.by) > 0.0003:
				pull.by = (pull.by as Vector3).lerp(pull.want, 1.0 - exp(-18.0 * dt))
				_dirty = true
		else:                                                # let go of: it creeps back
			pull.by = (pull.by as Vector3) * exp(-9.0 * dt)
			_dirty = true
			if (pull.by as Vector3).length() < 0.0015:
				pull = {}
	if absf(_spin) > 0.001 and bend.is_empty():
		var by := _spin * (1.0 - exp(-13.0 * dt))
		_spin -= by
		_turn(by)
	if _swap < 1.0:
		_swap += dt / 0.6
		if _swap >= 1.0:
			_swap = 1.0
			_skin = _fresh.duplicate()
			_dirty = true
		_mat.set_shader_parameter("swap", _swap if _swap < 1.0 else 0.0)
	elif _worn > 1.0 and bend.is_empty():
		_renew()
		_dirty = true
	if _dirty:
		_dirty = false
		_draw()
	_fade_marks()


func _new_body() -> void:
	var r := 0.0
	var t := 0.0
	var least := 9.0
	for s in SPOKES:
		var i := N - SPOKES + s
		var far := sqrt(x[i] * x[i] + z[i] * z[i])
		r += far
		least = minf(least, far)
	for i in N - SPOKES * 2:
		t += h[i]
	radius = r / SPOKES
	tall = t / (N - SPOKES * 2)
	_body.radius = minf(radius, least * 1.08) * 0.95
	_body.height = maxf(tall, 0.008)
	_body_at.position.y = _body.height * 0.5
	card.solid = [{can = 0.0, to_y = tall, r = radius}]
	if taken():
		return                                                # see Pizza._becomes_one
	card.grips = [{rim = maxf(radius * 0.97, Grips.CUP + 0.001), y = maxf(0.030, tall * 0.5)}]
	if lumpy():
		card.palm = 10.0
	else:
		card.erase("palm")


# ------------------------------------------------------------ dividing: a knife goes through it, or a hand pulls a bit off

## how much of it lies there, 0..1
func _share(there: Callable) -> float:
	var a := 0.0
	var all := 0.0
	for i in N:
		all += v[i]
		if there.call(Vector2(x[i], z[i])):
			a += v[i]
	return a / all


## the part of a shape on the side that n points to
static func _half_of(shape: PackedVector2Array, at: Vector2, n: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in shape.size():
		var p := shape[k]
		var q := shape[(k + 1) % shape.size()]
		var sp := (p - at).dot(n)
		var sq := (q - at).dot(n)
		if sp >= 0.0:
			out.append(p)
		if sp * sq < 0.0:
			out.append(p.lerp(q, sp / (sp - sq)))
	return out


static func _middle_of(shape: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	var all := 0.0
	for k in range(1, shape.size() - 1):
		var a := (shape[k] - shape[0]).cross(shape[k + 1] - shape[0])
		c += (shape[0] + shape[k] + shape[k + 1]) / 3.0 * a
		all += a
	return c / all if absf(all) > 1e-9 else shape[0]


static func _rays(shape: PackedVector2Array, mid: Vector2) -> PackedFloat32Array:
	var far := PackedFloat32Array()
	for k in SPOKES * 2:
		far.append(maxf(_exit(shape, mid, Vector2.from_angle(PI * k / SPOKES)), 0.004))
	return far


## Can it be cut there? At is a point of the line, n square to it, in its own space
func can_cut(at: Vector2, n: Vector2) -> bool:
	return bend.is_empty() and pull.is_empty() and absf(_share(func(p: Vector2) -> bool: return (p - at).dot(n) > 0.0) - 0.5) < 0.47


## a fine line on it where a knife would go, and how deep the knife is in it already, 0..1. It is gone a moment after nobody asks for it
func show_line(at: Vector2, n: Vector2, deep := 0.0) -> void:
	_lined = 3
	_mat.set_shader_parameter("line", Vector4(n.x, n.y, at.dot(n), 1.0 + deep))


var _lined := 0


## Straight through along that line. What lies on the side n points to is `other` from now on, a dough that has just been made
func cut(at: Vector2, n: Vector2, other: Dough) -> void:
	if bend:
		_lay_flat()
	pull = {}
	var share := _share(func(p: Vector2) -> bool: return (p - at).dot(n) > 0.0)
	var gap := minf(0.35 * h[0], 0.007)                      # its side bulges a little as soon as it is free
	_read_grid()
	var rim := _rim()
	var there := _half_of(rim, at + n * gap, n)
	var here := _half_of(rim, at - n * gap, -n)
	if there.size() < 3 or here.size() < 3:
		return
	_part_with(other, share, _middle_of(there), _rays(there, _middle_of(there)), _middle_of(here), _rays(here, _middle_of(here)))


## A bit is being pulled off: from `at`, a point of its own space, this wide
func take_bit(at: Vector2, r: float) -> void:
	new = false
	if bend:
		_lay_flat()
	pull = {at = at, r = r, by = Vector3.ZERO, want = Vector3.ZERO, held = true}
	_calm = 0


func pull_to(by: Vector3, softly := false) -> void:
	if pull:
		pull.want = by.limit_length(0.4)
		if not softly:
			pull.by = pull.want
		_dirty = true


func let_bit() -> void:
	if pull:
		pull.held = false


## how far a bit of this size comes before it tears off, metres. Worked dough stretches long, dry dough breaks
func stretches(r: float) -> float:
	return lerpf(0.090, 0.24, kneaded) * (1.0 - 0.55 * dry()) * clampf(r / 0.036, 0.6, 1.3)


## and off it comes: `other`, a dough that has just been made, lies where the hand is
func tear(other: Dough) -> void:
	var at: Vector2 = pull.at
	var r: float = pull.r
	var by: Vector3 = pull.by
	pull = {}
	_read_grid()
	var rim := _rim()
	var out := at.normalized() if at.length() > 0.003 else Vector2(by.x, by.z).normalized()
	var share := clampf(_share(func(p: Vector2) -> bool: return p.distance_squared_to(at) < r * r * 1.3), 0.03, 0.9)
	var there := _rays(rim, at)
	var mid := -out * r * 0.35
	var here := _rays(rim, mid)
	var c := at - mid
	for k in SPOKES * 2:
		var u := Vector2.from_angle(PI * k / SPOKES)
		there[k] = minf(there[k], r * 1.14) + 0.022 * pow(maxf(0.0, -u.dot(out)), 12.0)       # the neck is left as a tip on both
		var b := u.dot(c)
		var off := c.length_squared() - b * b
		if b > 0.0 and off < r * r:
			here[k] = minf(here[k], maxf(b - sqrt(r * r - off), 0.012))
	var soft := here.duplicate()
	for k in SPOKES * 2:
		soft[k] = here[k] * 0.5 + (here[(k + 1) % (SPOKES * 2)] + here[(k + SPOKES * 2 - 1) % (SPOKES * 2)]) * 0.25 \
				+ 0.016 * pow(maxf(0.0, Vector2.from_angle(PI * k / SPOKES).dot(out)), 16.0)
	_part_with(other, share, at, there, mid, soft)
	other.global_position += global_basis * by
	other._goal = other.global_transform
	other.reset_physics_interpolation()
	Sfx.play("dough_tear", other.global_position, 0.6)


## Two doughs out of one: the middle of each and how far it reaches all around. The grid holds the shape they had together
func _part_with(other: Dough, share: float, mid2: Vector2, far2: PackedFloat32Array, mid: Vector2, far: PackedFloat32Array) -> void:
	new = false
	var all := amount()
	for list: Array in [[mix, other.mix], [loose, other.loose]]:
		list[1].clear()
		for kind: String in list[0]:
			list[1][kind] = float(list[0][kind]) * share
			list[0][kind] = float(list[0][kind]) * (1.0 - share)
	for what: String in ["kneaded", "floury", "tense", "puff", "_wet", "_draws", "plies", "ply_way", "glued"]:
		other.set(what, get(what))
	other._lay_in(self, mid2, far2, all * share)
	_lay_in(self, mid, far, all * (1.0 - share))


## The knife has sliced noodles off it: what lies on the side n points to is gone, `share` of it all. False: nothing worth keeping is left
func crop_off(at: Vector2, n: Vector2, share: float) -> bool:
	if share > 0.94:
		return false
	_read_grid()
	var here := _half_of(_rim(), at, -n)
	if here.size() < 3:
		return false
	var all := amount()
	for list: Dictionary in [mix, loose]:
		for kind: String in list:
			list[kind] = float(list[kind]) * (1.0 - share)
	var mid := _middle_of(here)
	_lay_in(self, mid, _rays(here, mid), all * (1.0 - share))
	return true


## a new net over a part of the shape in `from`'s grid
func _lay_in(from: Dough, mid: Vector2, far: PackedFloat32Array, ml: float) -> void:
	new = false
	var i := 0
	for r in RINGS + 1:
		for s in (1 if r == 0 else SPOKES):
			var k := 2 * s + r % 2
			var p := Vector2.from_angle(PI * k / SPOKES) * far[k % (SPOKES * 2)] * (float(r) / RINGS)
			var l := mid + p * (0.93 if r == RINGS else 1.0)
			h[i] = maxf(from._look(from._gh, l.x, l.y), 0.002)
			_skin[i] = from._look_skin(l)
			x[i] = p.x
			z[i] = p.y
			i += 1
	_weigh(ml)
	bend = {}
	_were.clear()
	_marks.fill(0)
	_marks_new = true
	_swap = 1.0
	_worn = 0.6
	_spring = 0.0
	_calm = 70 if plies < 1.01 else 0
	_mat.set_shader_parameter("swap", 0.0)
	mass = clampf(grams() * 0.001, 0.05, 3.0)
	global_transform = Transform3D(from.global_basis, from.global_position + from.global_basis * Vector3(mid.x, 0, mid.y))
	_goal = global_transform
	reset_physics_interpolation()
	_new_body()
	_draw()


## where a bit of dough is while some of it is being pulled off
func _pulled(q: Vector3) -> Vector3:
	var at: Vector2 = pull.at
	var r: float = pull.r
	var by: Vector3 = pull.by
	var dx := q.x - at.x
	var dz := q.z - at.y
	var out := at.normalized()
	var on := dx * out.x + dz * out.y                        # what lies further out than the bit comes along with it
	var off := dz * out.x - dx * out.y
	on = minf(on, 0.0)
	var w := 1.0 - smoothstep(r * 0.55, r * 1.9, sqrt(on * on + off * off))
	if w <= 0.0:
		return q
	var way := Vector2(by.x, by.z)
	way = (way if way.length() > 0.01 else at).normalized()
	var neck := clampf(by.length() / (r * 2.6), 0.0, 1.0) * 4.0 * w * (1.0 - w)       # it gets thin where it is stretched most
	var c := (dx * -way.y + dz * way.x) * neck * 0.80
	return Vector3(q.x + way.y * c + by.x * w, q.y * (1.0 - 0.62 * neck) + by.y * w, q.z - way.x * c + by.z * w)


## and where the hand is that holds it, in its own space
func bit_at() -> Vector3:
	var at: Vector2 = pull.at
	return Vector3(at.x, height(at.x, at.y) * 0.6, at.y) + (pull.by as Vector3)


# ------------------------------------------------------------ two become one

## Another dough lies on it or beside it and is kneaded in: it is a bump on this one now, and the next pushes spread it
func swallow(other: Dough) -> void:
	new = false
	_press_plies()
	var inv := global_transform.affine_inverse() * other.global_transform
	var more := other.amount()
	var all := amount() + more
	var add := PackedFloat32Array()
	add.resize(N)
	var ar := _areas()
	var sum := 0.0
	var back := inv.affine_inverse()
	for i in N:
		var q := back * Vector3(x[i], 0, z[i])
		add[i] = other.height(q.x, q.z) * ar[i]
		sum += add[i]
	if sum < more * 0.25:                                    # it hangs over: its part goes where this one is nearest to it
		sum = 0.0
		for i in N:
			var d := Vector2(x[i] - inv.origin.x, z[i] - inv.origin.z).length() / maxf(other.radius, 0.02)
			add[i] = ar[i] * exp(-d * d)
			sum += add[i]
	var share := more / all
	for i in N:
		v[i] += add[i] * more / sum
		h[i] = v[i] / ar[i]
	for what: String in ["kneaded", "tense", "puff"]:
		set(what, lerpf(get(what), other.get(what), share))
	for kind: String in other.mix:
		mix[kind] = float(mix.get(kind, 0.0)) + float(other.mix[kind])
	strew(other.loose)
	_wet = wet()
	mass = clampf(grams() * 0.001, 0.05, 3.0)
	_spring = 0.6
	_worn = 2.0
	_calm = 90
	_new_body()
	_dirty = true


# ------------------------------------------------------------ drawing

const LAST := RINGS * 2 + 2       # rings of the drawn skin: over the top, the round side, the foot, and back underneath
var _index_top := 0


func _make_index() -> void:
	for s in SPOKES:
		_index_all.append_array([0, 1 + s, 1 + (s + 1) % SPOKES])
	for r in range(1, LAST):
		if r == RINGS:
			_index_top = _index_all.size()
		if r == RINGS + 2:
			_index = _index_all.duplicate()
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var s2 := (s + 1) % SPOKES
			_index_all.append_array([o + s, o + SPOKES + s, o + SPOKES + s2, o + s, o + SPOKES + s2, o + s2])
	var end := 1 + LAST * SPOKES
	for s in SPOKES:
		_index_all.append_array([end, end - SPOKES + (s + 1) % SPOKES, end - SPOKES + s])


func _draw() -> void:
	var over: bool = not bend.is_empty()
	var all := over or not holders.is_empty() or _sag > 0.01 or not pull.is_empty()      # its underside can be seen
	var rings := LAST if all else RINGS + 2
	var total := 1 + rings * SPOKES + (1 if all else 0)
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	for a in [p, n, uv, uv2, c]:
		a.resize(total)
	var turns := _swap < 1.0
	var next := PackedFloat32Array()
	if turns:
		next.resize(total * 2)
		for i in N:
			next[i * 2] = _fresh[i].x
			next[i * 2 + 1] = _fresh[i].y
	if over:
		_bend_thick()
	var fold := 9.0
	var w := Vector2.ZERO
	if over:
		w = bend.way
		fold = bend.far - bend.by * 0.5
	for i in N:
		p[i] = _bent(x[i], z[i], h[i], h[i]) if over and x[i] * w.x + z[i] * w.y > fold else Vector3(x[i], h[i], z[i])
		uv[i] = _skin[i]
		uv2[i] = _uv[i]
		c[i] = Color(clampf(h[i] * 25.0, 0.0, 1.0), 0, 0, ceilf(float(i) / SPOKES) / RINGS)
	for s in SPOKES:
		var i := N - SPOKES + s
		var a := N - SPOKES + (s + 1) % SPOKES
		var b := N - SPOKES + (s + SPOKES - 1) % SPOKES
		var d := Vector2(z[a] - z[b], x[b] - x[a]).normalized()          # square out from the edge
		if d.x * (x[i] - x[0]) + d.y * (z[i] - z[0]) < 0.0:
			d = -d
		var fat := minf(h[i], 0.03)
		var q := i - SPOKES                                  # the picture goes on down the side as it runs over the last ring
		var wide_ := maxf(0.003, Vector2(x[i] - x[q], z[i] - z[q]).length())
		var on := (_skin[i] - _skin[q]).limit_length(0.12) / wide_
		var on2 := (_fresh[i] - _fresh[q]) / wide_ if turns else Vector2.ZERO
		for k in 2:
			var j := N + SPOKES * k + s
			var out := fat * (0.42 if k == 0 else 0.12)
			var y := h[i] * (0.42 if k == 0 else 0.0)
			var px := x[i] + d.x * out
			var pz := z[i] + d.y * out
			p[j] = _bent(px, pz, y, h[i]) if over and px * w.x + pz * w.y > fold else Vector3(px, y, pz)
			uv[j] = _skin[i] + on * h[i] * (0.8 if k == 0 else 1.3)
			uv2[j] = _uv[i]
			c[j] = c[i]
			if turns:
				var u := _fresh[i] + on2 * h[i] * (0.8 if k == 0 else 1.3)
				next[j * 2] = u.x
				next[j * 2 + 1] = u.y
	if all:
		for r in range(RINGS, 0, -1):
			var from := 1 + (r - 1) * SPOKES
			var to := 1 + (2 * RINGS + 2 - r) * SPOKES
			for s in SPOKES:
				var i := from + s
				var j := to + s
				p[j] = _bent(x[i], z[i], 0.0, h[i]) if over and x[i] * w.x + z[i] * w.y > fold else Vector3(x[i], 0.0, z[i])
				uv[j] = _skin[i] + UNDER
				uv2[j] = Vector2.ZERO
				c[j] = c[i]
				if turns:
					next[j * 2] = _fresh[i].x + UNDER.x
					next[j * 2 + 1] = _fresh[i].y + UNDER.y
		p[total - 1] = _bent(x[0], z[0], 0.0, h[0]) if over and x[0] * w.x + z[0] * w.y > fold else Vector3(x[0], 0.0, z[0])
		uv[total - 1] = _skin[0] + UNDER
		c[total - 1] = c[0]
	if pull:
		for i in total:
			p[i] = _pulled(p[i])
	n[0] = Vector3.UP
	if all:
		n[total - 1] = -(p[total - 2] - p[total - 1]).cross(p[total - 2 - SPOKES / 4] - p[total - 1]).normalized()
	for r in range(1, rings + 1):
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var i := o + s
			var inner := p[0] if r == 1 else p[i - SPOKES]
			var outer := p[i + SPOKES] if r < rings else p[total - 1] if all else p[i] + Vector3(0, -0.01, 0)
			var a := p[o + (s + 1) % SPOKES] - p[o + (s + SPOKES - 1) % SPOKES]
			n[i] = a.cross(outer - inner).normalized()
	if over and fold < 0.0:
		n[0] = (p[1 + SPOKES / 4] - p[0]).cross(p[1] - p[0]).normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = _index_all if all else _index
	if turns:
		arr[Mesh.ARRAY_CUSTOM0] = next
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if turns else 0)
	_mat.set_shader_parameter("kneaded", kneaded)
	_mat.set_shader_parameter("puff", puff)
	_mat.set_shader_parameter("dry", dry())
	_mat.set_shader_parameter("flour", clampf(0.35 * (1.0 - runny()) + float(loose.get("flour", 0.0)) / 25.0, 0.0, 1.0))
	_specks()
	_mat.set_shader_parameter("wet", clampf(runny() + float(loose.get("water", 0.0)) / 60.0, 0.0, 1.0))
	_mat.set_shader_parameter("dry", dry() * (1.0 - 0.5 * kneaded))
	_mat.set_shader_parameter("puff", puff)
	_mat.set_shader_parameter("plies", plies)


## finger marks live on the dough's own skin, so they travel and stretch with it
func _mark(px: float, pz: float, r: float, deep: float) -> void:
	var c := Vector2.ZERO
	var all := 0.0
	var near_ := maxf(radius * 0.18, 0.012)                 # between the columns around it
	for i in N:
		var dx := x[i] - px
		if dx > near_ or dx < -near_:
			continue
		var d := dx * dx + (z[i] - pz) * (z[i] - pz)
		if d < near_ * near_:
			var k := 1.0 / (d * d + 1e-10)
			c += _uv[i] * k
			all += k
	if all == 0.0:
		return
	c *= MARKS / all
	var size := r / maxf(radius, 0.03) * 0.5 * MARKS * (1.0 if r < 0.02 else 0.6)
	var amount_ := 250.0 * deep * (1.0 if r < 0.02 else 0.12)
	var k := int(ceil(size)) + 1
	for yy in range(maxi(0, int(c.y) - k), mini(MARKS, int(c.y) + k + 1)):
		for xx in range(maxi(0, int(c.x) - k), mini(MARKS, int(c.x) + k + 1)):
			var d := Vector2(xx + 0.5 - c.x, yy + 0.5 - c.y).length() / size
			if d < 1.0:
				var j := yy * MARKS + xx
				_marks[j] = maxi(_marks[j], int(amount_ * (1.0 - d * d)))
	_marks_new = true


## what else is in it is seen in it: the two there is most of
func _specks() -> void:
	show_specks(_mat, mix, loose, grams())


## herbs and seeds in it, for the shaders of dough and bread
static func show_specks(m: ShaderMaterial, in_it: Dictionary, on_it: Dictionary, all: float) -> void:
	var best := [["", 0.0], ["", 0.0]]
	for list: Dictionary in [in_it, on_it]:
		for kind: String in list:
			if kind in ["flour", "water", "leaven", "sugar"] or kind[0] == "~":
				continue
			var g: float = list[kind]
			if g > best[0][1]:
				best = [[kind, g], best[0]]
			elif g > best[1][1]:
				best[1] = [kind, g]
	all = maxf(all, 1.0)
	for i in 2:
		var c: Color = Bakery.tint_of(best[i][0]) if best[i][0] else Color.BLACK
		m.set_shader_parameter("speck_%d" % i, Vector4(c.r, c.g, c.b, minf(sqrt(best[i][1] / all * 1.4), 0.6)))
		m.set_shader_parameter("coarse_%d" % i, 27.0 if Foods.ALL.has(best[i][0]) else 46.0)      # chopped, or ground


var _marks_new := false


func _fade_marks() -> void:
	# a few rows each frame, so it never costs much
	if _calm > 0 or _marks_new:
		var row := _fade * MARKS
		for j in range(row, row + MARKS * 2):
			if _marks[j] > 120:                               # shallow marks stay
				_marks[j] -= 2
		_fade = (_fade + 2) % MARKS
		_marks_img.set_data(MARKS, MARKS, false, Image.FORMAT_L8, _marks)
		_marks_tex.update(_marks_img)
		_marks_new = _calm > 0


# ------------------------------------------------------------ for friends who join later, or drift apart

## as it came: nobody has done anything to it, it only sank a little by itself. Or it is the old dough in its pot, which the bakery sends by its number
func untouched() -> bool:
	return shelved or (new and presses == 0 and loose.is_empty())


func pack() -> PackedByteArray:
	if untouched():
		return PackedByteArray()
	var b := StreamPeerBuffer.new()
	b.put_32(presses)
	b.put_u8(_calm)
	for k: float in [kneaded, floury, tense, puff, _draws, _spring]:
		b.put_half(k)
	b.put_var([mix, loose, plies, ply_way, glued])
	var u := PackedFloat32Array()
	var w := PackedFloat32Array()
	u.resize(N)
	w.resize(N)
	for i in N:
		u[i] = _skin[i].x
		w[i] = _skin[i].y
	for one: PackedFloat32Array in [x, z, u, w, v]:
		_put_small(b, one)
	b.put_float(amount())
	b.put_data(_marks.compress(FileAccess.COMPRESSION_ZSTD))
	return b.data_array


## neighbours are nearly alike, so only the step from one to the next is sent, its large part and its small part apart
static func _put_small(b: StreamPeerBuffer, of: PackedFloat32Array) -> void:
	var far := 1e-9
	for one in of:
		far = maxf(far, absf(one))
	var steps := PackedByteArray()
	steps.resize(N * 2)
	var was := 0
	for i in N:
		var now := roundi(of[i] / far * 8000.0)
		var step := now - was + 32768
		was = now
		steps[i] = step >> 8
		steps[N + i] = step & 255
	steps = steps.compress(FileAccess.COMPRESSION_ZSTD)
	b.put_float(far)
	b.put_u16(steps.size())
	b.put_data(steps)


static func _get_small(b: StreamPeerBuffer) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N)
	var far := b.get_float() / 8000.0
	var got: Array = b.get_data(b.get_u16())
	var steps: PackedByteArray = got[1].decompress(N * 2, FileAccess.COMPRESSION_ZSTD) if got[0] == OK else PackedByteArray()
	if steps.size() < N * 2:
		return out
	var was := 0
	for i in N:
		was += (steps[i] << 8) + steps[N + i] - 32768
		out[i] = was * far
	return out


func unpack(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	new = false
	var b := StreamPeerBuffer.new()
	b.data_array = data
	presses = b.get_32()
	var calm := b.get_u8()
	kneaded = b.get_half()
	floury = b.get_half()
	tense = b.get_half()
	puff = b.get_half()
	_draws = b.get_half()
	_spring = clampf(b.get_half(), 0.0, 1.0)                 # how much it still springs back: whoever heard all presses at once would guess it wrong
	var m2: Variant = b.get_var()
	if m2 is Array and m2.size() == 5 and m2[0] is Dictionary and m2[1] is Dictionary and m2[2] is float and m2[3] is Vector2 and m2[4] is float:
		mix = m2[0]
		loose = m2[1]
		plies = clampf(m2[2], 1.0, MOST_PLIES)
		ply_way = m2[3].normalized() if m2[3].length() > 0.1 else Vector2(0, 1)
		glued = clampf(m2[4], 0.0, 1.0)
	_wet = wet()
	mass = clampf(grams() * 0.001, 0.05, 3.0)
	bend = {}
	pull = {}
	_swap = 1.0
	x = _get_small(b)
	z = _get_small(b)
	var u := _get_small(b)
	var w := _get_small(b)
	v = _get_small(b)
	var all := 0.0
	for i in N:
		_skin[i] = Vector2(u[i], w[i])
		all += v[i]
	var right := b.get_float() / maxf(all, 1e-9)            # nothing of it gets lost on the way
	for i in N:
		v[i] *= right
	var m := data.slice(b.get_position()).decompress(MARKS * MARKS, FileAccess.COMPRESSION_ZSTD)
	if m.size() == MARKS * MARKS:
		_marks = m
		_marks_new = true
	var a := _areas()
	for i in N:
		h[i] = v[i] / a[i]
	_new_body()
	_dirty = true
	_calm = maxi(calm, 2)
