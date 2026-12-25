class_name MeatBundle
extends Node3D
## The shaved meat that lies in one flatbread: a long heap along the bread. It bends with the bread, is pressed round when the bread closes, and
## what is bitten off is gone. A child of the bread's skin. The bread itself keeps what is in it (Flatbread.filling), this only shows it.

const HALF := Vector2(0.088, 0.027)          # half of the room it has: along the bread, across
const MOST := 250.0                          # grams, then it doesn't close any more
const ROOM := 110                            # strips that are drawn
const FALLS := 0.24                          # seconds until the last ones lie

var bread: Flatbread
var pile := StripPile.new(HALF)
var _drawn := Strips.new(ROOM)
var _had := 0                                # entries of the bread that lie here already
var _new := 0                                # strips from here on are still falling
var _t := 9.0
var _eaten := -1.0
var _still := false


func _init(of: Flatbread) -> void:
	bread = of
	add_child(_drawn)


static func grams_in(b: Flatbread) -> float:
	return b.filling.reduce(func(sum: float, e: Dictionary) -> float: return sum + (float(e.get("grams", 0.0)) if e.get("by", "") == "shawarma" else 0.0), 0.0)


## so high lies this much meat when a hand has pressed it down a little
static func thick(grams: float) -> float:
	return grams / (Strips.DENSE * 0.62) * 1e-6 / (HALF.x * HALF.y * 4.0)


func high() -> float:
	return minf(pile.highest(), thick(pile.grams) + 0.006)


## The list of what is in the bread has changed
func look() -> void:
	if bread.filling.size() < _had:
		pile.clear()
		_had = 0
	_new = pile.strips.size()
	for i in range(_had, bread.filling.size()):
		var e := bread.filling[i]
		if e.get("by", "") == "shawarma" and e.get("own") is PackedByteArray:
			lay(pile, Shavings.read_strips(e.own), float((e.place as Vector3).z))
	_had = bread.filling.size()
	_t = 0.0
	_still = false


## they come down along the bread, every device lays them the same way
static func lay(on: StripPile, more: Array[PackedFloat32Array], z: float) -> void:
	for s in more:
		var a := fposmod(s[Strips.SEED] * 41.7, 1.0) - 0.5
		var b := fposmod(s[Strips.SEED] * 17.3, 1.0) - 0.5
		on.add(s, z + a * HALF.x * 1.9, b * HALF.y * 1.5)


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
		spine.append(bread.over_it(Vector3(0, 0, (k - 2) * 0.06)))
	var w := bread.shown.y
	var room := bread.shown.z
	var shut := smoothstep(0.10, 0.55, bread.shown.w) * bread._ways.y
	var r := minf(w, room) * 0.5
	var lies := high() / maxf(pile.highest(), 0.001)          # they lie closer than in a heap
	var press := lies * lerpf(1.0, minf(1.0, (room - 0.005) / maxf(high(), 0.001)), shut)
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
			x = lerpf(x, x * minf(1.0, maxf(in_it - 0.012, 0.001) / HALF.y), shut)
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
		_drawn.put(n, m * Transform3D(lean * lie, Vector3(x, y, 0)), pile.strips[i])
		n += 1
	_drawn.show_only(n)
