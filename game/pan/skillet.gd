class_name Skillet
extends RefCounted
## One pan: how hot its iron is, what fat and water stand in it, what sticks to it, and what all that does to the food (Tumble moves it).
##
## Numbers that matter: the iron is 0 cold .. 1 far too hot. Water boils at BOILS, and as long as there is water in the pan it gets no
## hotter than that: a pan that is too full goes grey in its own juice. Food browns from about 0.45 on, oil smokes at SMOKES.
## Everybody works this out alone and alike. Only the host tells what the food has become (Morsels) and what is in the pan (Liquids).

const HOTTEST := 0.93            # the iron on a full fire
const WARMS := 0.080             # the part of the way it gets closer in a second
const COOLS := 0.018
const BOILS := 0.33
const SMOKES := 0.80
const QUICK := 3.0               # hot iron and hot fat are so much quicker than boiling soup
const DROPS := 0.0075            # so much colder a millilitre of water makes it
const FAT := ["oil", "dihn"]
const CRUSTS := 8

var pan: Item
var t: Tumble
var heat := 0.0
var brew: Brew                   # what was poured into it, belongs to Liquids. Null in a kitchen without them
var juice := 0.0                 # millilitres of water that came out of the food and have not boiled away
var greased := 0.40              # how well the iron is covered with fat, 0 dry
var fire := 0.0
var full := 0.0                  # how loud it fries, 0 to 1
var wetness := 0.0               # and how wet that is
var smoke := 0.0                 # 0 to 1: the fat is too hot, or something burns
var crusts: Array[Vector4] = []  # what stayed on the iron: x, z, how wide, how black
var pool: PanPool
var fizz: Array[Vector4] = []
var steam := 0.0                 # 1: a lid lies on it and the steam cooks from above


## How brown a piece is, on each of the six sides of its box: +x +y +z -x -y -z
class Sear:
	var brown := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var wet := PackedFloat32Array([1, 1, 1, 1, 1, 1])
	var heats := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var done := 0.0                        # 0 raw, 1 done, 2 too much
	var shown := -1.0
	var told := -1.0
	var gave := 0.0                        # millilitres of water it has given away

	func average() -> float:
		var s := 0.0
		for b in brown:
			s += b
		return s / 6.0

	func black() -> float:
		var n := 0.0
		for b in brown:
			n += smoothstep(Browning.DARK, Browning.COAL, b)
		return n / 6.0


func _init(item: Item) -> void:
	pan = item
	var first: Dictionary = item.card.solid[0]
	t = Tumble.new(first.wall, first.floor)
	pool = PanPool.new(t)


func degrees() -> float:
	return 20.0 + 250.0 * heat


func fat() -> float:
	if brew == null:
		return 0.0
	var s := 0.0
	for k: String in FAT:
		s += float(brew.parts.get(k, 0.0))
	return s


func water() -> float:
	return (brew.amount() - fat() if brew else 0.0) + juice


## the iron gets warmer or colder. Every frame
func warm(to: float, dt: float) -> void:
	fire = to
	var ml := (brew.amount() if brew else 0.0) + juice
	var slow := 1.0 + ml / 260.0                             # a finger of oil takes its time
	var goal := to * HOTTEST
	heat += (goal - heat) * (1.0 - exp(-dt * (WARMS if goal > heat else COOLS) / slow))
	var wet := water()
	if wet > 0.05 and heat > BOILS - 0.03:                   # what boils away takes heat with it
		var gone := minf(wet, (heat - BOILS + 0.03) * 34.0 * minf(1.0, wet / 5.0) * dt)
		heat = maxf(BOILS - 0.03, heat - gone * DROPS / slow * 3.0)
		var own := minf(gone, juice)
		juice -= own
		_steamed += gone - own
	if fat() > 0.5:
		greased = 1.0
	elif t.bits:
		greased = maxf(0.0, greased - dt * 0.012 * heat)


var _steamed := 0.0              # water that was poured in and has boiled away: the host tells it now and then


func steamed() -> float:
	var s := _steamed
	_steamed = 0.0
	return s


# ---------------------------------------------------------------- the food

const SIDES: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD]

## `sears`: number of a piece -> Sear. `kitchen` knows what they are. `changed`: called with each piece that looks different now
func cook(dt: float, sears: Dictionary, kitchen: Kitchen, changed: Callable) -> void:
	var inv := t.now.affine_inverse()
	var oily := fat()
	var wet := water()
	var drowned := wet > maxf(4.0, oily * 0.5)                # more water than fat: nothing fries in there
	var hot := minf(heat, BOILS) if drowned else heat
	fizz.clear()
	for b in t.bits:
		var o := kitchen.thing(b.id)
		var s: Sear = sears.get(b.id)
		if o == null:
			continue
		if s == null:
			s = Sear.new()
			sears[b.id] = s
		var on := b.air < 0.05 or b.rests
		var l := inv * b.at.origin
		if o is Egg:
			_fry_egg(b, o, s, l, on, 0.52 if drowned and hot > BOILS - 0.05 else hot, dt)
			changed.call(b.id, s)
			continue
		var deep := pool.depth(l.x, l.z) if on or b.swims else 0.0
		var foot := l.y - t.ground(Vector2(l.x, l.z).length()).x - b.tall
		if deep > 0.003 and hot > 0.35:                      # what fries hard stands in its own foam, and that is hot oil too
			deep += 0.0045 * smoothstep(0.35, 0.6, hot)
		var under := clampf((deep - foot) / maxf(b.tall * 2.0, 0.002), 0.0, 1.0)      # what part of it lies in the oil
		var kind: String = o.larder() if o is Curd else o.kind
		var line := Larder.line(kind)
		for i in 6:
			s.heats[i] = hot * (0.10 if on else 0.02)
			if under > 0.12:
				var up := (inv.basis * (b.at.basis * SIDES[i])).y           # 1 looks up, -1 down
				s.heats[i] = maxf(s.heats[i], hot * 0.94 * smoothstep(up * 0.5 + 0.5 - 0.35, up * 0.5 + 0.5 + 0.1, under))
		if on:
			s.heats[b.side] = maxf(s.heats[b.side], hot * (0.42 if b.under else lerpf(0.76, 1.0, minf(greased, 1.0))))
		if drowned:
			for i in 6:
				if s.heats[i] > hot * 0.4:
					s.wet[i] = 1.0
		# done all through
		var was := s.done
		var strong := hot * QUICK * (0.0 if not on and under <= 0.0 else lerpf(0.35 if b.under else 0.80, 1.35, under))
		strong *= smoothstep(0.12, 0.30, hot)
		if line.secs > 0.0:
			s.done = Larder.cook(kind, s.done, _thick(b), strong, dt)
		# its water comes out, and boils away at once if the pan is hot enough
		var all := o.mass * 1000.0 * float(line.wet) / 100.0 * 0.28
		var gives := minf(all - s.gave, all * (s.done - was) / 1.15 + (0.012 * all * hot * dt if on else 0.0))
		if gives > 0.0:
			s.gave += gives
			juice += gives
		if float(line.fat) > 5.0 and on and hot > 0.4:
			greased = minf(1.0, greased + dt * 0.25)
		var more := Browning.step(s.brown, s.wet, s.heats, dt)
		_stick(b, s, line, on, hot, under, dt)
		if more > 0.0 or s.done != was:
			changed.call(b.id, s)
		# what one sees and hears of it
		var left := 1.0 - s.gave / maxf(all, 0.01) if all > 0.0 else 0.0
		if (on or under > 0.0) and hot > 0.30 and fizz.size() < PanPool.FIZZ:
			fizz.append(Vector4(l.x, l.z, b.flat * 0.86, clampf(smoothstep(0.30, 0.62, hot) * (0.16 + 0.95 * left) * (0.6 + 0.6 * under), 0.0, 1.0)))
	for i in range(crusts.size() - 1, -1, -1):               # what sticks to the iron turns black by itself
		crusts[i].w = minf(1.0, crusts[i].w + dt * 0.05 * smoothstep(0.45, 0.8, hot))


## An egg knows itself how it sets, see Egg. Here it only gets its heat, and what the others ask of every piece is written down
func _fry_egg(b: Tumble.Bit, e: Egg, s: Sear, l: Vector3, on: bool, hot: float, dt: float) -> void:
	e.cook(dt, hot, greased, steam, on and (e.landed or not b.wet))
	s.done = e.doneness()
	s.brown = PackedFloat32Array([e.brown(), e.top, e.brown(), e.brown(), e.under, e.brown()])
	if not b.wet:
		_stick(b, s, Larder.line("egg_white"), on, hot, 0.0, dt)
	if on and hot > 0.30 and fizz.size() < PanPool.FIZZ:
		fizz.append(Vector4(l.x, l.z, b.flat * 0.96, smoothstep(0.30, 0.62, hot) * (0.75 - 0.5 * smoothstep(0.3, 1.0, e.brown()))))


static func _thick(b: Tumble.Bit) -> float:
	return minf(b.half.x, minf(b.half.y, b.half.z)) * 2.0


## Without fat it sticks to hot iron, most of all what is wet and lean. A good crust lets go again
func _stick(b: Tumble.Bit, s: Sear, line: Dictionary, on: bool, hot: float, under: float, dt: float) -> void:
	if not on or b.under or under > 0.1 or greased > 0.45 or hot < 0.38 or b.flat < 0.012:
		b.stuck = maxf(0.0, b.stuck - dt * 0.6)
		return
	var likes := 1.0 if line.risky else 0.55                   # meat, fish and egg
	if s.brown[b.side] > 0.55 and s.brown[b.side] < 0.9:
		b.stuck = maxf(0.0, b.stuck - dt * 0.25)
	elif b.calm > 0.5 or b.rests:
		b.stuck = minf(1.0, b.stuck + dt * 0.30 * likes * smoothstep(0.38, 0.6, hot))


## it was torn off: some of its brown side stays on the iron
func tear(b: Tumble.Bit, s: Sear) -> void:
	var l := t.now.affine_inverse() * b.at.origin
	crust(l, b.flat * 0.7, clampf(0.35 + s.brown[b.side] * 0.4, 0.0, 1.0))
	s.brown[b.side] *= 0.25
	var o := pan.kitchen.thing(b.id)
	if o is Egg:
		o.break_yolk()
	s.shown = -1.0


func crust(l: Vector3, wide: float, black: float) -> void:
	for i in crusts.size():
		if Vector2(crusts[i].x - l.x, crusts[i].y - l.z).length() < crusts[i].z:
			crusts[i].z = minf(0.03, maxf(crusts[i].z, wide))
			return
	if crusts.size() >= CRUSTS:
		crusts.pop_front()
	crusts.append(Vector4(l.x, l.z, wide, black))


## the turner went over this place: gives back how much came loose
func scrape(l: Vector3, wide: float, much: float) -> float:
	var got := 0.0
	for i in range(crusts.size() - 1, -1, -1):
		if Vector2(crusts[i].x - l.x, crusts[i].y - l.z).length() < wide + crusts[i].z:
			got += minf(much, crusts[i].z)
			crusts[i].z -= much
			if crusts[i].z < 0.004:
				crusts.remove_at(i)
	return got


## black and bitter: how much of what is in the pan has burnt on
func burnt() -> float:
	var s := 0.0
	for c in crusts:
		s += c.z * c.z * smoothstep(0.7, 1.0, c.w) * 900.0
	return minf(s, 1.0)
