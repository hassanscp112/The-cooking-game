class_name Flatbread
extends Item
## A flat bread, soft all the way: it lies, hangs from the hand that holds it, is hung over something, or is wrapped round a filling.
## It bends by itself, whoever holds it. Its own space: X across, Z along its length, Y up; zero is the middle of its inside, and that is
## the side that looks up. Wrapped, the filling lies on y = 0 along Z.
##
##   wrap(length, width, thickness, shut)   round something this large. shut: 0 lies open, 0.5 both sides stand up, 1 closed, one side over the other
##   roll_up(u, open, tuck)                 rolled for good round what lies in it, 0 to 1: its lower end (+Z) is folded in at `tuck`, the side at -X comes
##                                          over the food, then all of it goes once round towards +X. It stays open at -Z, `open` metres from its middle
##   food_at(), lies_at(z)                  how what lies in it has turned with it, and where its floor is now
##   hang(a, b, r)                          over the line from a to b, in its own space, that is r thick: a cloth over a skewer
##   flat()                                 neither: it lies, or hangs from the hand
##   soak(place, grams, color)              fat or sauce runs into it, at a place in the world. Every device calls it by itself
##   put_in(entry)                          something lies in it now, see `filling`. One device calls it, the others hear of it
##   over_it(place)                         where a place on the flat bread has moved to
##   eaten_to(share)                        bitten off from its -Z end. edge() says where that end is now
## One's own is baked: laid on hot iron as a flat dough it becomes one of these with the dough's outline, see breads.gd and baking.gd.
##   cling(cushion, wall)                   it lies on the round cushion of the baker, or sticks to the wall of the tannour: 0 to 1 of each. See tannour/
##   turn_by(way, how_far)                  its edge comes up and goes over, 0 to 1. turn_over(way): it goes on by itself and lies on its other side
## The shape itself is worked out in flatbread.gdshader; path(), _goes() here are the same sums.

signal filled                    # the list has changed
signal turned_over

const HALF := Vector2(0.133, 0.171)      # a ready one, half of it, metres
const ACROSS := 25               # points
const ALONG := 23
const MAP := 40                  # dots of its picture of brown and stains, across and along
const WIDE := 0.40               # and so many metres they cover
const THICK := 0.0065
const TURNS := 0.42              # seconds, all the way over

var how := "flat"                # flat, wrap, hang
var roll := Vector4(0.2, 0.04, 0.03, 0.0)        # length, width, thickness, shut: what it should be
var shown := Vector4(0.2, 0.04, 0.03, 0.0)       # and as you see it now
var tube := Vector3(0.0, 0.10, 0.09)             # rolled up: how far, where its open end is, where its lower end is tucked in
var tube_shown := Vector3(0.0, 0.10, 0.09)
var eaten := 0.0
var grams := 95.0
var filling: Array[Dictionary] = []      # {place = Vector3 on the flat bread, length, width, thick, turn, grams, bites = [what Morsel.bite() gives], own = your bytes, by = "your name"}
var stains: Array = []           # [x, z, grams, color]
var mix := {}                    # what its dough was made of, grams. Empty: a ready one out of the pile
var baking: Baking               # how far it is baked. Null: it is a ready one and nobody has toasted it
var half := HALF                 # its own size
var thick := THICK
var kneaded := 0.75
var floury := 0.5
var turned := 0.0                # 1: it lies on its other side
var blow := 0.0                  # it is blown up like a cushion, and should be
var blows := 0.0
var turning := 0.0               # 0 to 1: so far over it is
var way := Vector2.RIGHT         # and which way it goes, in its own space
var baked_in := "iron"           # and what baked it last: iron, tannour, oven. For whoever judges it
var bent := Vector2.ZERO         # how much of the cushion's shape it has, and of a wall's
var bends := Vector2.ZERO        # and should have
var wall := Vector4(4.2, 0.14, 1.0, 0.0)         # see its shader

static var _net: ArrayMesh
static var _maps := {}           # where the blisters are, a few to choose from
static var _ready_browns: ImageTexture
static var _ready_dones: ImageTexture
static var _nothing: ShaderMaterial

var _mat := ShaderMaterial.new()
var _stain: Image
var _stain_tex: ImageTexture
var _ways := Vector4(1, 0, 0, 0)
var _late := Vector4(1, 0, 0, 0)
var _shut_late := 0.0
var _tube_late := 0.0
var _pinch := 0.0                        # a fist closes it at its lower end, however open it is above
var _line := Transform3D()
var _over := Vector2(0.02, 0.1)
var _held := Vector4(0, 0, 0.16, 0)
var _bounce := 0.0               # how much further it hangs because it was moved
var _bounce_v := 0.0
var _was := Vector3.INF
var _was_v := Vector3.ZERO
var _awake := 1.0                # seconds it still has to be looked after
var _aimed := false
var _body := ""                  # which simple shape it has now
var _stained := 0.0              # which side was up when the first stain ran in
var _goes_over := false          # nobody holds its edge any more: it turns by itself
var _ends := Vector2(0.13, 0.13)
var taut := 0.0                  # 1: two hands hold it stretched between them, it hardly hangs. Whoever lets it go or takes it anew: 0
var _taut := 0.0
var _asked := 0.0                # seconds since somebody hung it over something
var dish: Item                   # the plate it lies on: there it sags in the middle, and its edge lies on the rim
var _dish_was := Vector3.INF     # where it was when it last felt for one
var _feels := 0.0


func _dress() -> void:
	card = Cards.all[kind].duplicate()
	if _net == null:
		_net = make_net(ready_rim())
	skin = MeshInstance3D.new()
	skin.mesh = _net
	skin.custom_aabb = AABB(Vector3(-0.32, -0.32, -0.32), Vector3(0.64, 0.64, 0.64))
	_mat.shader = preload("res://dough/flatbread.gdshader")
	_mat.set_shader_parameter("paint", preload("res://dough/dough.png"))
	_mat.set_shader_parameter("thick", THICK)
	skin.material_override = _mat
	add_child(skin)
	_wide = 0.15
	look_ready(_mat, id % 3)
	_fit()


# ---------------------------------------------------------------- what others ask of it

func wrap(length: float, width: float, thickness: float, shut: float) -> void:
	how = "wrap"
	roll = Vector4(clampf(length, 0.04, 0.40), clampf(width, 0.012, 0.12), clampf(thickness, 0.010, 0.07), clampf(shut, 0.0, 1.0))
	if _ways.y < 0.02:                                       # it wasn't wrapped at all: nothing to come from
		shown = Vector4(roll.x, roll.y, roll.z, shown.w)
	_awake = 1.0
	_fit()


func roll_up(u: float, open: float, tuck: float) -> void:
	tube = Vector3(clampf(u, 0.0, 1.0), clampf(open, 0.04, half.y), clampf(tuck, 0.03, half.y))
	if tube_shown.x <= 0.0:
		tube_shown = Vector3(0.0, tube.y, tube.z)
	_awake = 1.0
	_fit()


## it goes round once while it is rolled, and lies on more layers afterwards
func food_at() -> Transform3D:
	if tube_shown.x <= 0.0 or _ways.y < 0.5:
		return Transform3D.IDENTITY
	var on := clampf((tube_shown.x - 0.46) / 0.54, 0.0, 1.0)
	var mid := Vector3(0, minf(shown.y, shown.z) * 0.5, 0)
	return Transform3D(Basis(Vector3.BACK, -TAU * on), mid + Vector3(0, thick * 0.74 * on, 0)) * Transform3D(Basis(), -mid)


## what lies at this length on its floor, `z`, is there now, in its own space
func lies_at(z: float) -> Transform3D:
	return food_at() * Transform3D(Basis(), Vector3(0, 0, z)) if tube_shown.x > 0.0 and _ways.y > 0.5 else over_it(Vector3(0, 0, z))


func hang(a: Vector3, b: Vector3, r: float) -> void:
	how = "hang"
	_asked = 0.0
	var z := b - a
	z = z.normalized() if z.length() > 0.001 else Vector3.BACK
	var up := (global_basis.inverse() * Vector3.UP).normalized()
	var x := up.cross(z)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	_line = Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5)
	_over = Vector2(maxf(r, 0.004), a.distance_to(b) * 0.5)
	_awake = 1.0


func flat() -> void:
	if how != "flat":
		how = "flat"
		roll.w = 0.0
		tube.x = 0.0
		_awake = 1.0
		_fit()


## `round_`: that wall's radius, `opens`: metres it gets wider in a metre upwards, `turn`: how the bread is turned on it
func cling(cushion: float, to_wall: float, round_ := 0.0, opens := 0.0, turn := 0.0) -> void:
	bends = Vector2(cushion, to_wall)
	if to_wall > 0.0:
		wall = Vector4(1.0 / round_, opens, cos(turn), sin(turn))
		_mat.set_shader_parameter("wall", wall)
	_awake = maxf(_awake, 0.6)


func shut() -> bool:
	return how == "wrap" and maxf(roll.w, tube.x) > 0.8


func soak(place: Vector3, much: float, color: Color) -> void:
	if much <= 0.0 or stains.size() > 90:
		return
	var q := flat_of(place)
	if stains.is_empty():
		_mat.set_shader_parameter("stained", turned)
		_stained = turned
	var one := [snappedf(q.x * (1.0 - 2.0 * turned), 0.001), snappedf(q.y, 0.001), snappedf(much, 0.1), color]
	stains.append(one)
	_splash(one)


func put_in(entry: Dictionary) -> void:
	var b := kitchen.get_node_or_null("Bakery/Breads")
	if b:
		b.put_in(self, entry)


## it is in it now, on this device
func take_in(entry: Dictionary) -> void:
	filling.append(entry)
	mass = 0.001 * (grams + filling.reduce(func(sum: float, e: Dictionary) -> float: return sum + float(e.get("grams", 0.0)), 0.0))
	filled.emit()


## how large all of it is together, for wrap(): length, width, thickness
func full() -> Vector3:
	var from := INF
	var to := -INF
	var much := 0.0
	for e in filling:
		var at: Vector3 = e.get("place", Vector3.ZERO)
		var l := float(e.get("length", 0.10))
		var w := float(e.get("width", 0.03))
		var turn := float(e.get("turn", 0.0))
		var half := 0.5 * (absf(cos(turn)) * l + absf(sin(turn)) * w)
		from = minf(from, at.z - half)
		to = maxf(to, at.z + half)
		much += l * w * float(e.get("thick", 0.02))
	if from > to:
		return Vector3(0.12, 0.02, 0.014)
	var long := clampf(maxf(absf(from), absf(to)) * 2.0, 0.08, 0.30)
	var thick := clampf(sqrt(much / maxf(to - from, 0.03) * 0.75), 0.018, 0.050)
	return Vector3(long, clampf(much / maxf(to - from, 0.03) / thick, 0.026, 0.075), thick)


func empty_it() -> void:
	filling.clear()
	filled.emit()


func eaten_to(share: float) -> void:
	eaten = clampf(share, 0.0, 1.0)
	_mat.set_shader_parameter("bitten", edge() if eaten > 0.0 else -1.0)


## where it is bitten off now: so far along its own Z, metres
func edge() -> float:
	if tube.x > 0.8:
		return lerpf(-tube.y - 0.016, tube.z + 0.006, eaten)
	return lerpf(-half.y - 0.01, half.y + 0.01, eaten)


## where a place on the flat bread (x, z, y above its inside) has moved to, and how it is turned there. In its own space
func over_it(p: Vector3) -> Transform3D:
	var q := Vector2(p.x, p.z)
	var m := pow(clampf(q.length() / _rim_at(q), 0.0, 1.0), 2.0)
	const E := 0.005
	var x := (_goes(q + Vector2(E, 0), m) - _goes(q - Vector2(E, 0), m)).normalized()
	var z := (_goes(q + Vector2(0, E), m) - _goes(q - Vector2(0, E), m)).normalized()
	var y := z.cross(x).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), _goes(q, m) + y * p.y)


## and back: which place of the flat bread is nearest to this place in the world
func flat_of(place: Vector3) -> Vector2:
	var p := global_transform.affine_inverse() * place
	if how == "flat" and holders.is_empty():
		return Vector2(p.x, p.z).limit_length(_rim_at(Vector2(p.x, p.z)))
	var best := Vector2.ZERO
	var least := INF
	for i in 11:
		for j in 13:
			var q := Vector2((i - 5) * 0.2 * half.x, (j - 6) / 6.0 * half.y)
			if q.length() < _rim_at(q):
				var d := _goes(q, 0.3).distance_squared_to(p)
				if d < least:
					least = d
					best = q
	return best


# ---------------------------------------------------------------- the same sums as in its shader

static func path(s: float, f: float, r: float, g: float, top: float, most: float) -> Vector2:
	var p := Vector2.ZERO
	var a := 0.0
	for i in 4:
		var l := minf(s, f if i == 0 else g if i % 2 == 1 else top)
		p += Vector2(cos(a), sin(a)) * l
		s -= l
		var t := minf(s / r, minf(PI * 0.5, maxf(most - a, 0.0)))
		p += r * Vector2(sin(a + t) - sin(a), cos(a) - cos(a + t))
		a += t
		s -= t * r
	return p + Vector2(cos(a), sin(a)) * s


func _wrapped(q: Vector2, shut_: float) -> Vector3:
	shut_ = lerpf(shut_, 1.0, _pinch * smoothstep(0.030, 0.085, q.y))
	var e := smoothstep(shown.x * 0.5 - 0.02, shown.x * 0.5 + 0.045, absf(q.y)) * smoothstep(0.35, 1.0, shut_)
	var w := maxf(shown.y * (1.0 - 0.30 * e), 0.014)
	var t := maxf(shown.z * (1.0 - 0.55 * e), 0.012)
	var r := minf(w, t) * 0.5
	var left := thick * 1.2 if q.x <= 0.0 else 0.0
	var most := 1.45 * smoothstep(0.0, 0.5, shut_) + 3.3 * (smoothstep(0.62, 1.0, shut_) if left > 0.0 else smoothstep(0.5, 0.82, shut_))
	var p := path(absf(q.x), w * 0.5 - r, r + left, maxf(t - 2.0 * r - left, 0.0), w - 2.0 * r + 2.0 * left, most)
	return Vector3(-p.x if left > 0.0 else p.x, p.y, q.y)


static func around(s: float, f: float, r: float, most: float) -> Vector3:
	var p := Vector2(minf(s, f), 0.0)
	s = maxf(s - f, 0.0)
	var a := minf(s / r, clampf(most, 0.0, PI))
	p += r * Vector2(sin(a), 1.0 - cos(a))
	s -= a * r
	if a > 3.1415:
		var l := minf(s, 2.0 * f)
		p.x -= l
		s -= l
		var t := minf(s / r, clampf(most - PI, 0.0, PI))
		p -= r * Vector2(sin(t), 1.0 - cos(t))
		a += t
		s -= t * r
	p += Vector2(cos(a), sin(a)) * s
	return Vector3(p.x, p.y, a)


func _rolled(q: Vector2, u: float) -> Vector3:
	var folds := smoothstep(0.0, 0.24, u)
	var near := smoothstep(0.16, 0.54, u)
	var on := clampf((u - 0.46) / 0.54, 0.0, 1.0)
	var t := minf(shown.y, shown.z)
	var r := t * 0.5
	var f := shown.y * 0.5 - r
	var all := 4.0 * f + TAU * r
	var n := q / maxf(q.length(), 1e-5)
	var m := minf(pow(pow(absf(q.x) / half.x, 2.5) + pow(absf(q.y) / half.y, 2.5), 0.4), 1.0)
	var sq := n * m / maxf(maxf(absf(n.x), absf(n.y)), 1e-4)
	var x := lerpf(q.x, sq.x * half.x, 0.45 * near)
	var z := q.y
	var deep := 0.0
	var d := thick * 0.74
	var over_ := d * x / all
	if z < 0.0:
		z = lerpf(z, sq.y * tube_shown.y, near)
		over_ += 0.007 * on * smoothstep(0.55, 1.0, -sq.y) * (0.6 + 0.4 * sin(x * 60.0))
	else:
		var rr := r + over_ * near
		var s := z - (tube_shown.z - r)
		if s > 0.0:
			var b := minf(s / rr, PI * folds)
			var left := s - b * rr
			z = tube_shown.z - r + rr * sin(b) + left * cos(b)
			deep = rr * (1.0 - cos(b)) + left * sin(b)
			deep = lerpf(deep, minf(deep, rr - 0.0035), near)
			z -= near * 0.0045 * smoothstep(0.55, 1.0, deep / rr) * (1.0 + 0.55 * sin(x * 115.0))
	var a := all * on - x
	var at: Vector3
	if a >= 0.0:
		at = around(fposmod(a, all) if on > 0.0 else a, f, r, 6.3 if on > 0.0 else 6.3 * near)
		at.x = -at.x
	else:
		at = around(-a, f, r, 3.1 * smoothstep(0.80, 1.0, on))
	var p := Vector2(at.x, at.y) + Vector2(sin(at.z) * (-1.0 if a >= 0.0 else 1.0), -cos(at.z)) * (over_ - deep)
	return Vector3(p.x, p.y + d * on, z)


func _hung(q: Vector2) -> Vector3:
	var p := path(absf(q.x), 0.0, _over.x + thick, 1.0, 0.0, 1.42)
	var far := maxf(absf(q.y) - _over.y, 0.0)
	var t := minf(far / 0.035, 1.25)
	var z := minf(absf(q.y), _over.y) + 0.035 * sin(t) + maxf(far - t * 0.035, 0.0) * cos(t)
	var y := -p.y - 0.035 * (1.0 - cos(t)) - maxf(far - t * 0.035, 0.0) * sin(t)
	return _line * Vector3(signf(q.x) * p.x, y, signf(q.y) * z)


func _carried(q: Vector2) -> Vector3:
	var d := q - Vector2(_held.x, _held.y)
	var s := maxf(d.length(), 1e-4)
	d /= s
	var r := _held.z * (1.0 + 0.22 * sin(3.0 * atan2(d.y, d.x) + 1.0))
	var t := minf(s / r, 1.30)
	var on := maxf(s - t * r, 0.0)
	var out := r * sin(t) + on * cos(t)
	return Vector3(_held.x + d.x * out, 0, _held.y + d.y * out) + _down() * (r * (1.0 - cos(t)) + on * sin(t))


func _turning(q: Vector2) -> Vector3:
	var s := q.dot(way)
	var f := _fold()
	var l := maxf(f.x - s, 0.0)
	var a := minf(l / f.y, PI)
	var x := f.x - f.y * sin(a) + maxf(l - PI * f.y, 0.0) if l > 0.0 else s
	x += PI * f.y * turning - 2.0 * _ends.y * turning
	var p := q + way * (x - s)
	return Vector3(p.x, f.y * (1.0 - cos(a)) - thick * smoothstep(0.6, 1.0, turning), p.y)


## where it folds, and how round
func _fold() -> Vector2:
	return Vector2(lerpf(-_ends.x, _ends.y, turning), 0.0006 + 0.034 * pow(sin(PI * clampf(turning * 0.94 + 0.06, 0.0, 1.0)), 0.8))


func _bend(p: Vector3) -> Vector3:
	if bent.x > 0.001:
		var s := maxf(Vector2(p.x, p.z).length(), 1e-4)
		var u := minf(s / 0.153, 1.0)
		var t := PI * 0.5 * u * (0.728 + 0.272 * pow(u, 3.2))
		p = p.lerp(Vector3(p.x / s * 0.136 * sin(t), 0.052 * (1.0 - cos(t)) + maxf(s - 0.153, 0.0) + p.y, p.z / s * 0.136 * sin(t)), bent.x)
	if bent.y > 0.001:
		var x := p.x * wall.z + p.z * wall.w
		var z := p.z * wall.z - p.x * wall.w
		var r := 1.0 / wall.x - wall.y * z
		var a := x / r
		var to := (r - p.y) * sin(a)
		p = p.lerp(Vector3(to * wall.z - z * wall.w, r * (1.0 - cos(a)) + p.y * cos(a), to * wall.w + z * wall.z), bent.y)
	return p


func _goes(q: Vector2, m: float) -> Vector3:
	var w := _ways.lerp(_late, m)
	var p := _turning(q) if turning > 0.0 else Vector3(q.x, 0, q.y)
	p = w.x * (_bend(p) if bent != Vector2.ZERO else p)
	if w.y > 0.001:
		var u := lerpf(tube_shown.x, _tube_late, m)
		var k := smoothstep(0.0, 0.10, u)
		if k > 0.0:
			p += w.y * k * _rolled(q, u)
		if k < 1.0:
			p += w.y * (1.0 - k) * _wrapped(q, lerpf(shown.w, _shut_late, m))
	if w.z > 0.001:
		p += w.z * _hung(q)
	if w.w > 0.001:
		p += w.w * _carried(q)
	return p


func _down() -> Vector3:
	return (drawn().basis.inverse() * Vector3.DOWN).normalized()


# ---------------------------------------------------------------- how it moves

func hold_changed() -> void:
	super()
	_was = Vector3.INF
	taut = 0.0
	if holders and how != "wrap":
		var p := holders[0].grip * Hand.PALM
		_held = Vector4(p.x, p.z, 0.16, 0)
	_awake = 1.0


func _process(dt: float) -> void:
	_light_up()
	_feel_plate(dt)
	_lie_still()
	if holders:
		_awake = maxf(_awake, 0.3)
	if _awake <= 0.0:
		return
	_awake -= dt
	_turn_on(dt)
	if blow != blows:
		blow = move_toward(blow, blows, dt * (0.35 if blows > blow else 1.6))
		_awake = maxf(_awake, 0.3)
		_mat.set_shader_parameter("blow", smoothstep(0.0, 1.0, blow))
	if holders:
		bends = Vector2.ZERO
	if bent != bends:                                        # a slap: it takes the wall's shape in an instant, and lets go of it softly
		bent = bent.lerp(bends, 1.0 - exp(-dt * (38.0 if bends.y > bent.y else 15.0)))
		if bent.distance_to(bends) < 0.003:
			bent = bends
		_awake = maxf(_awake, 0.3)
		_mat.set_shader_parameter("bent", bent)
	_asked += dt
	if how == "hang" and _asked > 0.25:                      # nobody hangs it over anything any more
		flat()
	var want := Vector4(0, 1, 0, 0) if how == "wrap" else Vector4(0, 0, 1, 0) if how == "hang" else Vector4(0, 0, 0, 1) if holders else Vector4(1, 0, 0, 0)
	if holders and how == "flat":
		_swing(dt)
	var soon := 1.0 - exp(-dt * 17.0)
	_ways = _ways.lerp(want, soon)
	_late = _late.lerp(_ways, 1.0 - exp(-dt * 15.0))
	shown = shown.lerp(roll, soon)
	_shut_late = lerpf(_shut_late, shown.w, 1.0 - exp(-dt * 13.0))
	tube_shown = tube_shown.lerp(tube, 1.0 - exp(-dt * 24.0))
	if absf(tube_shown.x - tube.x) < 0.0008:
		tube_shown.x = tube.x
	_tube_late = lerpf(_tube_late, tube_shown.x, 1.0 - exp(-dt * 20.0))
	_pinch = lerpf(_pinch, float(holders.size() > 0 and how == "wrap"), 1.0 - exp(-dt * 13.0))
	_mat.set_shader_parameter("pinch", _pinch)
	_mat.set_shader_parameter("ways", _ways)
	_mat.set_shader_parameter("ways_late", _late)
	_mat.set_shader_parameter("roll", shown)
	_mat.set_shader_parameter("shut_late", _shut_late)
	_mat.set_shader_parameter("tube", Vector4(tube_shown.x, tube_shown.y, tube_shown.z, 0.0))
	_mat.set_shader_parameter("tube_late", _tube_late)
	if _ways.z > 0.001:
		_mat.set_shader_parameter("line", _line)
		_mat.set_shader_parameter("over", _over)
	if _ways.w > 0.001:
		_mat.set_shader_parameter("held", _held)
		_mat.set_shader_parameter("down", _down())


## laid down: it takes the shape of the plate at once. Stiff and wide for a moment longer, the rim would throw it out again
func settle() -> void:
	super()
	if is_node_ready() and holders.is_empty() and carrier == null:
		_feels = 0.0
		_feel_plate(0.0)


func _feel_plate(dt: float) -> void:
	_feels -= dt
	if _feels > 0.0 or holders.is_empty() and inside == null and global_position.distance_squared_to(_dish_was) < 1e-6:
		return
	_feels = 0.2
	_dish_was = global_position
	var on: Item = null
	if how == "flat" and holders.is_empty() and global_basis.y.y > 0.85 and bends.y == 0.0:
		on = inside if inside else kitchen.vessel_at(global_position, self)
		if not Plates.is_one(on) or global_position.y > kitchen.rim_of(on) + 0.03 or Vector2(global_position.x - on.global_position.x, global_position.z - on.global_position.z).length() > 0.05:
			on = null
	if on == dish:
		return
	dish = on
	_fit()
	bends.x = Plates.sag(dish, _sag) if dish else 0.0
	_awake = maxf(_awake, 0.6)
	if not inside:
		sleeping = false


## On a plate that stands still it only gives way up and down: so thin and light as it is, a kilo of meat on it would squeeze it out over the rim
func _lie_still() -> void:
	var still := is_instance_valid(dish) and inside == null and holders.is_empty() and dish.holders.is_empty() and Vector2(dish.linear_velocity.x, dish.linear_velocity.z).length_squared() < 0.0064
	if still == axis_lock_linear_x:
		return
	axis_lock_linear_x = still
	axis_lock_linear_z = still
	axis_lock_angular_x = still
	axis_lock_angular_y = still
	axis_lock_angular_z = still
	PhysicsServer3D.body_set_param(get_rid(), PhysicsServer3D.BODY_PARAM_MASS, maxf(mass, 1.0) if still else mass)      # what lies on it must not press it through the plate either


## how high the cushion's shape lifts it, so far from its middle
static func _sag(s: float) -> float:
	var u := minf(s / 0.153, 1.0)
	return 0.052 * (1.0 - cos(PI * 0.5 * u * (0.728 + 0.272 * pow(u, 3.2))))


## a soft thing in a hand that moves: it hangs lower when it is lifted, flies up when it is lowered, and swings out
func _swing(dt: float) -> void:
	var at := drawn().origin
	if _was == Vector3.INF or dt <= 0.0:
		_was = at
		_was_v = Vector3.ZERO
	var v := (at - _was) / maxf(dt, 0.001)
	var push := clampf((v.y - _was_v.y) / maxf(dt, 0.001) * 0.02, -3.0, 3.0)
	_was = at
	_was_v = _was_v.lerp(v, 0.5)
	_bounce_v += (-_bounce * 190.0 - _bounce_v * 9.0 + push * 30.0) * minf(dt, 0.03)
	_bounce = clampf(_bounce + _bounce_v * minf(dt, 0.03), -0.45, 0.8)
	_taut = lerpf(_taut, taut, 1.0 - exp(-dt * 12.0))
	_held.z = 0.165 / (1.0 + _bounce) + 0.75 * _taut * _taut
	var p := holders[0].grip * Hand.PALM                     # the fingers may move along its edge
	_held.x = p.x
	_held.y = p.z


func _light_up() -> void:
	var o := skin.material_overlay
	if o == _nothing and o != null or o == null and not _aimed:
		return
	_aimed = o != null
	if o:
		if _nothing == null:
			_nothing = ShaderMaterial.new()
			_nothing.shader = Shader.new()
			_nothing.shader.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never; void vertex() { VERTEX = vec3(0.0); }"
		skin.material_overlay = _nothing
	_mat.set_shader_parameter("aimed", 1.0 if _aimed else 0.0)


# ---------------------------------------------------------------- its simple shape, for hands and tables

func _fit() -> void:
	var now := "roll %d %d %d" % [roundi(roll.z * 200.0), roundi(roll.x * 50.0), int(tube.x > 0.8) * roundi((tube.y + tube.z) * 100.0)] if how == "wrap" and maxf(roll.w, tube.x) > 0.45 else "dish" if is_instance_valid(dish) else "flat"
	if now == _body:
		return
	_body = now
	for c in get_children():
		if c is CollisionShape3D:
			remove_child(c)
			c.queue_free()
	if now in ["flat", "dish"]:
		card.solid = [{box = Vector3(0, -thick * 0.5, 0), half = Vector3(half.x * 0.94, thick * 0.5 + 0.001, half.y * 0.94), base = -thick}]
		card.grips = [{edge = Vector2(half.x * 0.93, half.y * 0.93), y = -thick * 0.5}]
	else:
		var r := maxf(roll.y, roll.z) * 0.5 + thick
		var y := roll.z * 0.5
		card.solid = [{box = Vector3(0, y, 0), half = Vector3(roll.y * 0.5 + thick, roll.z * 0.5 + thick, half.y * 0.9), base = -thick}]
		if tube.x > 0.8:
			card.solid = [{box = Vector3(0, y + thick * 0.7, (tube.z - tube.y) * 0.5), half = Vector3(roll.y * 0.5 + thick * 1.3, roll.z * 0.5 + thick * 1.3, (tube.y + tube.z) * 0.5), base = -thick * 0.74}]
		card.grips = [{bar = Vector3(0, y, 0.10), to = Vector3(0, y, -0.02), r = r, back = Vector3(0, 1, 0.0), diag = 60.0, any = true}]
	if not now in ["flat", "dish"]:
		ShapeMath.add_bodies(card.solid, self)
		return
	var pts := PackedVector3Array()                          # it has its own outline, or its corners would lie on the rim of the iron
	for i in 14:
		var u := Vector2.from_angle(TAU * i / 14.0)
		u *= minf(_rim_at(u) * 0.95, Plates.well(dish) if now == "dish" else 1.0)      # soft as it is it lies on the bottom of the plate, not across its rim
		pts.append(Vector3(u.x, 0.001, u.y))
		pts.append(Vector3(u.x, -thick - 0.0005, u.y))
	var h := ConvexPolygonShape3D.new()
	h.points = pts
	var c := CollisionShape3D.new()
	c.shape = h
	add_child(c)


func shapes_middle() -> Vector3:
	return Vector3(0, roll.z * 0.5 if not _body in ["flat", "dish"] else 0.0, 0)


# ---------------------------------------------------------------- how it looks

## a ready one: baked on both sides, brown only where its blisters touched the iron
static func look_ready(m: ShaderMaterial, which: int) -> void:
	if _ready_browns == null:
		var b := Baking.new(true)
		_ready_browns = ImageTexture.create_from_image(Image.create_from_data(Baking.G, Baking.G, false, Image.FORMAT_RGBA8, b.browns()))
		_ready_dones = ImageTexture.create_from_image(Image.create_from_data(Baking.G, Baking.G, false, Image.FORMAT_RG8, b.dones()))
	m.set_shader_parameter("paint", preload("res://dough/dough.png"))
	m.set_shader_parameter("blisters", blisters(which))
	m.set_shader_parameter("browns", _ready_browns)
	m.set_shader_parameter("dones", _ready_dones)


var _browns: ImageTexture
var _dones: ImageTexture

## as it is baked now
func show_baking() -> void:
	var b := Image.create_from_data(Baking.G, Baking.G, false, Image.FORMAT_RGBA8, baking.browns())
	var d := Image.create_from_data(Baking.G, Baking.G, false, Image.FORMAT_RG8, baking.dones())
	if _browns == null:
		_browns = ImageTexture.create_from_image(b)
		_dones = ImageTexture.create_from_image(d)
		_mat.set_shader_parameter("browns", _browns)
		_mat.set_shader_parameter("dones", _dones)
	else:
		_browns.update(b)
		_dones.update(d)
	if not mix.is_empty():
		_mat.set_shader_parameter("bubbles", smoothstep(0.10, 0.65, maxf(baking.mean(baking.done, 0), baking.mean(baking.done, 1))))


func own_baking() -> Baking:
	if baking == null:
		baking = Baking.new(true)
		_edge_cells()
	return baking


func _edge_cells() -> void:
	for i in Baking.CELLS:
		var q := Baking.middle(i)
		baking.inside[i] = int(q.length() < _rim_at(q) + 0.008)


## What a flat dough was, as bread: {rim = 72 bytes of its outline (of 20 cm), thick, grams, mix, kneaded, floury}
func becomes(was: Dictionary) -> void:
	_rim = PackedFloat32Array()
	half = Vector2(0.02, 0.02)
	for i in 72:
		var l := float(was.rim[i]) / 255.0 * 0.20
		_rim.append(l)
		var u := Vector2.from_angle(TAU * i / 72.0) * l
		half = Vector2(maxf(half.x, absf(u.x)), maxf(half.y, absf(u.y)))
	thick = clampf(was.thick, 0.0015, 0.020)
	grams = was.grams
	mix = was.mix
	kneaded = was.kneaded
	floury = was.floury
	mass = 0.001 * grams
	card.eaten = {how = "bite", from = Vector3(0, 0, -half.y), to = Vector3(0, 0, half.y)}
	baking = Baking.new()
	_edge_cells()
	skin.mesh = make_net(_rim)
	_wide = maxf(half.x, half.y)
	_mat.set_shader_parameter("thick", thick)
	_mat.set_shader_parameter("half_", half)
	_mat.set_shader_parameter("kneaded", kneaded)
	_mat.set_shader_parameter("flour", floury)
	Dough.show_specks(_mat, mix, {}, grams)
	_body = ""
	_fit()
	show_baking()


func as_dough() -> Dictionary:
	var rim := PackedByteArray()
	for l in _rim:
		rim.append(int(l / 0.20 * 255.0))
	return {rim = rim, thick = thick, grams = grams, mix = mix, kneaded = kneaded, floury = floury}


# ---------------------------------------------------------------- turned over

## somebody holds its edge and brings it over: `to` 0 to 1. `along`: which way, in its own space
func turn_by(along: Vector2, to: float) -> void:
	if turning <= 0.0:
		way = along.normalized()
		_ends = Vector2(reach(-way), reach(way))
	_goes_over = false
	turning = clampf(to, 0.0, 0.999)
	_show_turn()


## and lets go: it falls on to its other side, or back
func turn_over(along: Vector2, over_ := true) -> void:
	if turning <= 0.0 and over_:
		turn_by(along, 0.001)
	_goes_over = over_
	_falls = not over_
	_awake = 1.0


var _falls := false

func _turn_on(dt: float) -> void:
	if turning <= 0.0 or not (_goes_over or _falls):
		return
	turning = move_toward(turning, 1.0 if _goes_over else 0.0, dt / TURNS * (0.7 + 1.1 * absf(turning - 0.4)))
	if turning >= 1.0:
		_goes_over = false
		_other_side()
	_falls = _falls and turning > 0.0
	_awake = maxf(_awake, 0.3)
	_show_turn()


func _show_turn() -> void:
	_awake = maxf(_awake, 0.3)
	var f := _fold()
	_mat.set_shader_parameter("ends", _ends)
	_mat.set_shader_parameter("turn", Vector4(way.x, way.y, f.x, f.y if turning > 0.0 else 0.0))


## how far it reaches that way
func reach(along: Vector2) -> float:
	var far := 0.01
	for i in 36:
		var u := Vector2.from_angle(TAU * i / 36.0)
		far = maxf(far, u.dot(along) * _rim_at(u))
	return far


## It lies there now as before, seen from behind: left is right, and its own space is turned so that nothing moves
func _other_side() -> void:
	turning = 0.0
	turned = 1.0 - turned
	own_baking().turn()
	_body = ""
	_fit()
	_mat.set_shader_parameter("turned", turned)
	show_baking()
	var a := -(Vector2.RIGHT - 2.0 * way.x * way)
	var b := Vector2.DOWN - 2.0 * way.y * way
	global_transform.basis *= Basis(Vector3(a.x, 0, a.y), Vector3.UP, Vector3(b.x, 0, b.y))
	reset_physics_interpolation()
	turned_over.emit()


func _splash(one: Array) -> void:
	if _stain == null:
		_stain = Image.create_empty(MAP, MAP, false, Image.FORMAT_RGBA8)
		_stain_tex = ImageTexture.create_from_image(_stain)
		_mat.set_shader_parameter("stains", _stain_tex)
	var c: Color = one[3]
	var r := clampf(0.006 + 0.010 * sqrt(float(one[2])), 0.008, 0.045)
	var at := Vector2(one[0], one[1])
	var span := ceili(r * 1.5 / WIDE * MAP)
	var mid := Vector2i(((at / WIDE + Vector2(0.5, 0.5)) * MAP).floor())
	for y in range(maxi(0, mid.y - span), mini(MAP, mid.y + span + 1)):
		for x in range(maxi(0, mid.x - span), mini(MAP, mid.x + span + 1)):
			var d := ((Vector2(x, y) + Vector2(0.5, 0.5)) / MAP - Vector2(0.5, 0.5)) * WIDE - at
			var reach := r * (1.0 + 0.28 * sin(d.angle() * 3.0 + at.x * 90.0) + 0.14 * sin(d.angle() * 7.0 + at.y * 70.0))
			var much := smoothstep(reach * 1.25, reach * 0.55, d.length()) * c.a
			if much > 0.01:
				var had := _stain.get_pixel(x, y)
				var a := had.a + (1.0 - had.a) * much
				var mixed := had.lerp(c, much / maxf(a, 0.001))
				mixed.a = a
				_stain.set_pixel(x, y, mixed)
	_stain_tex.update(_stain)


## the outline of a ready one: how far out its rim is, all the way round
static func ready_rim() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 72:
		var a := TAU * i / 72.0
		var r := pow(pow(absf(cos(a)) / HALF.x, 2.5) + pow(absf(sin(a)) / HALF.y, 2.5), -1.0 / 2.5)
		out.append(r * (1.0 + 0.012 * sin(a * 3.0 + 0.7) + 0.010 * sin(a * 7.0 + 2.0)))
	return out


var _rim := PackedFloat32Array()         # empty: as a ready one

func _rim_at(q: Vector2) -> float:
	if _rim.is_empty():
		_rim = ready_rim()
	var a := fposmod(Vector2(q.x * (1.0 - 2.0 * turned), q.y).angle() / TAU, 1.0) * 72.0
	return lerpf(_rim[int(a) % 72], _rim[(int(a) + 1) % 72], a - floorf(a))


## `across`, `along`: so many points. A bread that lies under others needs only a few
static func make_net(rim: PackedFloat32Array, across := ACROSS, along := ALONG) -> ArrayMesh:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for side in 2:
		for j in along:
			for i in across:
				var u := Vector2(i * 2.0 / (across - 1) - 1.0, j * 2.0 / (along - 1) - 1.0)
				var m := maxf(absf(u.x), absf(u.y))
				var a := fposmod(u.angle() / TAU, 1.0) * 72.0
				var q := u.normalized() * m * lerpf(rim[int(a) % 72], rim[(int(a) + 1) % 72], a - floorf(a))
				var puff := 0.5 + 0.5 * sin(q.x * 71.0 + 2.0 * sin(q.y * 49.0)) * sin(q.y * 63.0 + 1.0)
				p.append(Vector3(q.x, -THICK * side, q.y))
				n.append(Vector3.UP if side == 0 else Vector3.DOWN)
				c.append(Color(THICK / 0.020 * (1.0 - 0.72 * pow(m, 7.0)), m * m, puff * puff * 0.24 * (1.0 - pow(m, 6.0)) if side == 0 else 0.0))
	var all := across * along
	for j in along - 1:
		for i in across - 1:
			var a := j * across + i
			var b := a + across
			ix.append_array([a, a + 1, b + 1, a, b + 1, b])
			ix.append_array([all + a, all + b + 1, all + a + 1, all + a, all + b, all + b + 1])
	var round_ := PackedInt32Array()                         # its rim
	for i in across - 1:
		round_.append(i)
	for j in along - 1:
		round_.append(j * across + across - 1)
	for i in across - 1:
		round_.append((along - 1) * across + across - 1 - i)
	for j in along - 1:
		round_.append((along - 1 - j) * across)
	for k in round_.size():
		var a := round_[k]
		var b := round_[(k + 1) % round_.size()]
		ix.append_array([a, all + a, b, b, all + a, all + b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## where its blisters are, inside and outside (how strong each is), and where flour sticks
static func blisters(which: int) -> ImageTexture:
	if _maps.has(which):
		return _maps[which]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + which * 7
	var brown := [PackedFloat32Array(), PackedFloat32Array()]
	for s in 2:
		brown[s].resize(MAP * MAP)
		for k in 92:
			var at := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.19
			var r := rng.randf_range(0.005, 0.017)
			var much := rng.randf_range(0.28, 0.77) + (0.23 if rng.randf() < 0.25 else 0.0)
			var long := Vector2.from_angle(rng.randf() * TAU)
			for i in MAP * MAP:
				var d := (Vector2(i % MAP + 0.5, i / MAP + 0.5) / MAP - Vector2(0.5, 0.5)) * WIDE - at
				var l := Vector2(d.dot(long) * 0.7, d.dot(long.orthogonal()) * 1.2).length()
				if l < r * 1.4:
					brown[s][i] = maxf(brown[s][i], much * smoothstep(r * 1.4, r * 0.75, l))
	var out := PackedByteArray()
	for i in MAP * MAP:
		var q := Vector2(i % MAP, i / MAP)
		out.append(int(brown[0][i] * 255.0))
		out.append(int(brown[1][i] * 255.0))
		out.append(int(255.0 * clampf(0.35 + 0.5 * sin(q.x * 0.5 + 1.0) * sin(q.y * 0.4 + which), 0.0, 1.0)))
		out.append(255)
	_maps[which] = ImageTexture.create_from_image(Image.create_from_data(MAP, MAP, false, Image.FORMAT_RGBA8, out))
	return _maps[which]


# ---------------------------------------------------------------- for a friend who comes late

func pack() -> PackedByteArray:
	return var_to_bytes([how if how == "wrap" else "flat", roll, eaten, grams, filling, stains, _stained, as_dough() if mix else {}, baking.pack() if baking else PackedByteArray(), turned, baked_in, tube]).compress(FileAccess.COMPRESSION_ZSTD)


func unpack(data: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(data.decompress(1 << 19, FileAccess.COMPRESSION_ZSTD))
	if not a is Array or a.size() != 12:
		return
	grams = a[3]
	turned = a[9]
	baked_in = str(a[10])
	if a[7]:
		becomes(a[7])
	if a[8]:
		own_baking().unpack(a[8])
		_edge_cells()
		show_baking()
	_mat.set_shader_parameter("turned", turned)
	_stained = a[6]
	_mat.set_shader_parameter("stained", _stained)
	filling.clear()
	for e: Variant in a[4]:
		if e is Dictionary:
			take_in(e)
	stains.clear()
	_stain = null
	for s: Variant in a[5]:
		if s is Array and s.size() == 4:
			stains.append(s)
			_splash(s)
	if a[0] == "wrap":
		var r: Vector4 = a[1]
		self.wrap(r.x, r.y, r.z, r.w)
		var t: Vector3 = a[11]
		if t.x > 0.0:
			roll_up(t.x, t.y, t.z)
	eaten_to(a[2])
