class_name Shavings
extends Item
## A handful of shaved meat out of the pan. It lies as a small heap in the palm, on a plate or on bread. A second handful laid on it makes it bigger.

const HANDFUL := 105.0                       # grams
const MOST := 320.0
const ROOM := 90                             # strips that are drawn

var pile := StripPile.new(Vector2(0.066, 0.066), true)
var heat := Morsel.new()                     # only how warm it is
var _drawn := Strips.new(ROOM)


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = MeshInstance3D.new()
	add_child(skin)
	skin.add_child(_drawn)
	_wide = 0.062


func one_of_many() -> bool:
	return true


func shapes_middle() -> Vector3:
	return Vector3(0, 0.020, 0)


func grams() -> float:
	return pile.grams


## these strips fall on to it. Every device lays them the same way
func heap(more: Array[PackedFloat32Array]) -> void:
	for s in more:
		var a: float = s[Strips.SEED] * 41.0
		var far: float = 0.046 * sqrt(fmod(s[Strips.SEED] * 7.7, 1.0))
		pile.add(s, cos(a) * far, sin(a) * far)
	mass = maxf(0.02, pile.grams / 1000.0)
	var n := pile.strips.size()
	for i in mini(n, ROOM):
		var k := n - 1 - i
		_drawn.put(i, pile.places[k], pile.strips[k])
	_drawn.show_only(mini(n, ROOM))


static func pack_strips(of: Array[PackedFloat32Array]) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u16(of.size())
	for one in of:
		for k in 8:
			s.put_half(one[k])
	return s.data_array


static func read_strips(b: PackedByteArray) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	if b.size() < 2:
		return out
	var s := StreamPeerBuffer.new()
	s.data_array = b
	for i in mini(s.get_u16(), 400):
		var one := PackedFloat32Array()
		for k in 8:
			one.append(clampf(s.get_half(), -10.0, 10.0))
		out.append(one)
	return out


func pack() -> PackedByteArray:
	return pack_strips(pile.strips)


func unpack(b: PackedByteArray) -> void:
	pile.clear()
	heap(read_strips(b))


## what it is to whoever eats it, see cooking/dish.gd
func bites(now: float) -> Array:
	return bites_of(pile.strips, heat, now)


## The marinade: salt, lemon, yoghurt, garlic, allspice, a little chili. In 100 g
const RUB := {"~salt": 0.9, "~sour": 3.0, "~fragrant": 6.0, "~savoury": 2.0, "~spicy": 2.0}


static func bites_of(strips: Array[PackedFloat32Array], warm: Morsel, now: float) -> Array:
	var sum := {}                                 # kind -> [grams, raw, brown, burnt, longest]
	for s in strips:
		var g := Strips.grams(s)
		var fat: float = s[Strips.FAT]
		var bird: float = s[Strips.CHICKEN]
		for k: Array in [["tail_fat", fat], ["chicken", bird], ["lamb", maxf(0.0, 1.0 - fat - bird)]]:
			if k[1] < 0.03:
				continue
			var a: Array = sum.get_or_add(k[0], [0.0, 0.0, 0.0, 0.0, 0.0])
			var part: float = g * k[1]
			a[0] += part
			a[1] += part * s[Strips.RAW]
			a[2] += part * s[Strips.BROWN]
			a[3] += part * (1.0 if s[Strips.BROWN] > 1.02 else 0.0)
			a[4] = maxf(a[4], s[Strips.LONG])
	var out := []
	for k: String in sum:
		var a: Array = sum[k]
		var m := Morsel.new()
		m.done = lerpf(1.05, 0.15, a[1] / a[0])
		m.brown = a[2] / a[0]
		m.black = a[3] / a[0]
		m.dry = clampf(m.brown - 0.85, 0.0, 0.5)
		m.how = "coals"
		for t: String in RUB:
			m.tastes[t] = RUB[t] * a[0] / 100.0
		m.set_heat(warm.heat(now), now)
		out.append(m.bite(k, a[0], a[4], now))
	return out
