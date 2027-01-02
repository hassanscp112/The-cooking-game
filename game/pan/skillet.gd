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
const QUICK_TO_BURN := {garlic = 1.9, chili = 1.5}
const STAYS_BROWN := {patty = 0.4}      # once it has its crust it goes on so much slower: fat and water keep coming up under it. Time enough to lay the press away and find the turner
const BINDS := 2.4               # a millilitre of what fell apart holds so much water: with that it is sauce, with less a paste, and more runs off
const STAYS := ["mush", "old_green", "flour", "roux", "bread", "glaze", "thick_cream", "sugar_grains", "caramel"]      # and so does everything that flows and has no water in it, like honey
const SMOOTH := ["flour", "roux", "glaze", "thick_cream", "sugar_grains", "caramel"]      # and everything else that flows
const FAT_IN := 1.5              # so much fat a millilitre of flour takes up: then it is a roux, and it goes where the sauce goes
const FULL := 1.5                # and so much room it takes by itself. In a Brew it stands for four grams of food

var pan: Item
var t: Tumble
var heat := 0.0
var brew: Brew                   # what was poured into it, belongs to Liquids. Null in a kitchen without them
var juice := 0.0                 # millilitres of water that came out of the food and have not boiled away
var juice_is := Color(0.66, 0.50, 0.30)      # and what colour that is
var sauce := 0.0                 # millilitres of what has fallen apart, with the water it holds: tomatoes, mashed potatoes. It stays, and sticks to the rest
var smooth := 0.0                # 0 tomatoes and onions that fell apart .. 1 cream, caramel, a flour sauce: no lumps and no seeds in it
var sauce_is := Color(0.62, 0.14, 0.04)
var runny := 1.0                 # that sauce: 1 like soup, 0 like a paste
var scorch := 0.0                # and how much of it has caught on the iron because nobody stirred, 0 to 1
var thick: PanSauce              # where it lies
var due := {}                    # what came out of the food since the host last put it into the brew: {tomato = ml, dihn = ml}
var greased := 0.40              # how well the iron is covered with fat, 0 dry
var fire := 0.0
var full := 0.0                  # how loud it fries, 0 to 1
var wetness := 0.0               # and how wet that is
var smoke := 0.0                 # 0 to 1: the fat is too hot, or something burns
var crusts: Array[Vector4] = []  # what stayed on the iron: x, z, how wide, how black
var specks := 0.0                # burnt crumbs in the fat, 0 to 1. They stay until it is poured out
var pool: PanPool
var fizz: Array[Vector4] = []
var steam := 0.0                 # 1: a lid lies on it and the steam cooks from above
var above := 0.0                 # 0 to 1: it stands in an oven, and the dome bakes from above and from the sides
var flames := 0.0                # the oil burns, 0 to 1, see PanBlaze
var how := "pan"                 # so food is called that gets done in it, see Morsel.how
var open := false                # bars instead of a floor: nothing stays in it, see grill/grate.gd
var drift := 0.0                 # smoke that comes from somewhere else: fat that fell into the coals


## How brown a piece is, on each of the six sides of its box: +x +y +z -x -y -z
class Sear:
	var brown := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var wet := PackedFloat32Array([1, 1, 1, 1, 1, 1])
	var heats := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var done := 0.0                        # 0 raw, 1 done, 2 too much
	var shown := -1.0
	var told := -1.0
	var gave := 0.0                        # millilitres of water it has given away
	var gone := 0.0                        # what part of its water that is
	var melted := 0.0                      # what part of it has become sauce. Of cheese: how far it has run
	var ran := 0.0                         # millilitres of fat that have run out of it
	var coat := 0.0
	var crust := 0.0                       # flour, batter or crumbs all round it, 1: nothing of it looks out. See Crusts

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
	thick = PanSauce.new(t)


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
	var s := juice
	if brew:
		for k: String in brew.parts:
			if sort(k) == WATERY:
				s += float(brew.parts[k])
	return s


enum {WATERY, FATTY, PULPY, STAIN}

## what a liquid does on hot iron. Pulpy is what solid food leaves when it is mashed or melts: it doesn't run, it lies there. A stain only colours the rest,
## like the red that runs out of a sausage
static func sort(k: String) -> int:
	if not _pulpy.has(k):
		var l := Larder.line(k)
		_pulpy[k] = FATTY if k in FAT else PULPY if k in STAYS or l.flows and l.wet < 20.0 else \
				WATERY if l.flows or not Larder.has(k) or k.begins_with("egg_") else PULPY if Nature.of(k).runs > 0.0 else STAIN if l.risky or l.fat > 15.0 or k == "bone" else PULPY
	return _pulpy[k]


static var _pulpy := {}


## millilitres of that, as they stand in the brew
func pulp() -> float:
	var s := 0.0
	if brew:
		for k: String in brew.parts:
			if sort(k) == PULPY:
				s += float(brew.parts[k])
	return s


## how much sauce that makes, how runny it is and what colour. A potato makes much more of it than a carrot
func _stand_sauce() -> void:
	if brew and brew.amount() > 1.0 and Batter.of(brew.parts):      # that is no sauce, in a moment it lies there as a pancake
		sauce = 0.0
		return
	var body := 0.0
	var c := Vector3.ZERO
	var w := 0.0
	var even := 0.0
	var charred := 0.0
	for what: Dictionary in [brew.parts if brew else {}, due]:
		for k: String in what:
			if k == "burnt":
				charred += float(what[k])
			if sort(k) == PULPY and Brew.KINDS.has(k):
				var n: Dictionary = Brew.KINDS[k]
				var some := float(what[k])
				var much := some * clampf(float(n.thick) / 0.9, 0.1, 4.0)
				body += much
				if k in SMOOTH or Larder.line(k).flows:
					even += much
				var x := some * maxf(float(n.tint), 0.5)
				var col: Color = n.colour
				c += Vector3(col.r, col.g, col.b) * x
				w += x
	if body < 0.2:
		sauce = 0.0
		scorch = 0.0
		return
	smooth = even / body
	if brew:                                                 # milk and cream whiten it long before they have boiled down
		for k: String in brew.parts:
			if sort(k) == WATERY and float(Brew.KINDS[k].cloud) > 0.9:
				var x := float(brew.parts[k]) * 0.5
				var col: Color = Brew.KINDS[k].colour
				c += Vector3(col.r, col.g, col.b) * x
				w += x
	c /= maxf(w, 0.001)
	sauce_is = Color(c.x, c.y, c.z).lerp(Color(0.05, 0.03, 0.02), clampf(charred * 3.0 / body, 0.0, 0.85))
	var holds := minf(water(), body * BINDS)
	runny = smoothstep(0.0, 1.0, holds / (body * BINDS))
	sauce = body * FULL + holds + bound(brew)


## water that stands there by itself, next to what the sauce holds
func free_water() -> float:
	return maxf(0.0, water() - maxf(0.0, sauce - _body_of()))


func _body_of() -> float:
	return (sauce - bound(brew)) / (1.0 + BINDS * runny / FULL) if sauce > 0.0 else 0.0


## millilitres of fat that are in the sauce and no longer swim in the pan
static func bound(b: Brew) -> float:
	if b == null:
		return 0.0
	var fat_ := 0.0
	for k: String in FAT:
		fat_ += float(b.parts.get(k, 0.0))
	return minf(fat_, FAT_IN * (float(b.parts.get("flour", 0.0)) + float(b.parts.get("roux", 0.0))))


var _stood := {}

## A friend's pan: what is there is what the host has put into the brew. What I saw come out of the food is that same sauce, only sooner
func arrived() -> void:
	for k: String in due.keys():
		var now := float(brew.parts.get(k, 0.0)) if brew else 0.0
		due[k] = maxf(0.0, float(due[k]) - maxf(0.0, now - float(_stood.get(k, now))))
		_stood[k] = now


## the iron gets warmer or colder. Every frame
func warm(to: float, dt: float) -> void:
	fire = to
	var ml := (brew.amount() if brew else 0.0) + juice
	var slow := 1.0 + ml / 260.0                             # a finger of oil takes its time
	var goal := to * HOTTEST
	heat += (goal - heat) * (1.0 - exp(-dt * (WARMS if goal > heat else COOLS) / slow))
	var wet := water()
	if wet > 0.05 and heat > BOILS - 0.03:                   # what boils away takes heat with it
		var gone := minf(wet, (heat - BOILS + 0.03) * 46.0 * minf(1.0, wet / 5.0) * dt * (1.0 - 0.8 * steam))
		heat = maxf(BOILS - 0.03, heat - gone * DROPS / slow * 2.0)
		var own := minf(gone, juice)
		juice -= own
		_steamed += gone - own
	_stand_sauce()
	if sauce > 0.5 and runny < 0.25 and heat > 0.42:         # boiled down to a paste and nobody stirs: it catches
		scorch = minf(1.0, scorch + dt * 0.055 * smoothstep(0.42, 0.75, heat) * (1.0 - runny * 4.0))
	if ml < 1.0:
		specks = 0.0
	if fat() > 0.5:
		greased = 1.0
	elif t.bits:
		greased = maxf(0.0, greased - dt * 0.012 * heat)


var empty: Array[int] = []       # handfuls of cheese that have run apart: nothing is left of them to hold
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
			_fry_egg(b, o, s, l, on, 1.0 if flames > 0.1 and steam < 0.5 else 0.52 if drowned and hot > BOILS - 0.05 else hot, dt)
			changed.call(b.id, s)
			continue
		if o is ButterLump:                                  # it foams all round while there is water left in it
			if o.warm > 0.05 and hot > 0.25 and fizz.size() < PanPool.FIZZ:
				fizz.append(Vector4(l.x, l.z, b.flat * 1.1, 0.85 * o.warm * smoothstep(0.25, 0.5, hot)))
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
		var chips: Dice = o.dice if o is Food else null
		var loose := b.loose if chips else 0.0
		if loose > 0.0 and (on or under > 0.0):              # chips: every one has its own side down, and stirring brings them all there
			var all_round := minf(hot, 0.62 + 0.35 * maxf(0.0, hot - 0.62)) * lerpf(0.86, 1.0, minf(greased, 1.0)) * (0.7 if b.under else 1.0)
			for i in 6:
				s.heats[i] = lerpf(s.heats[i], all_round * (1.0 if i == b.side else 0.86), loose)
		if drowned:
			for i in 6:
				if s.heats[i] > hot * 0.4:
					s.wet[i] = 1.0
		if above > 0.0:                                      # hot air is gentler than iron: golden on top after a minute, and time enough to see it
			var air := minf(above * 1.6, 0.30 + 0.30 * above)
			for i in 6:
				s.heats[i] = maxf(s.heats[i], air * clampf((inv.basis * (b.at.basis * SIDES[i])).y * 0.40 + 0.60, 0.05, 1.0))
		if flames > 0.05 and steam < 0.5:                    # it lies in the fire
			for i in 6:
				s.heats[i] = maxf(s.heats[i], 0.75 + 0.25 * flames)
				s.wet[i] = minf(s.wet[i], 0.2)
		# done all through
		var was := s.done
		var strong := hot * QUICK * (0.0 if not on and under <= 0.0 else lerpf(lerpf(0.35, 0.65, b.loose) if b.under else 0.80, 1.35, under))
		strong = maxf(strong, hot * QUICK * 0.55 * steam) * smoothstep(0.12, 0.30, hot)      # under a lid also what lies on top gets done
		strong = maxf(strong, above * QUICK * 0.60)
		strong *= 1.0 - 0.30 * s.crust                       # that is what a crust is for: golden outside and juicy inside
		if line.secs > 0.0:
			s.done = Larder.cook(kind, s.done, pow(o.lump.volume / chips.chips.size(), 1.0 / 3.0) if chips else _thick(b), strong, dt)
		# its water comes out, and boils away at once if the pan is hot enough
		var all := o.mass * 1000.0 * float(line.wet) / 100.0 * 0.28
		var gives := minf(all - s.gave, all * (s.done - was) / 1.15 + (lerpf(0.012, 0.035, loose) * all * hot * dt if on else 0.0))
		gives *= 1.0 - 0.45 * s.crust
		if gives > 0.0:
			s.gave += gives
			juice_is = juice_is.lerp(_juice_of(kind), gives / (juice + gives + 2.0))
			juice += gives
		var left := 1.0 - s.gave / maxf(all, 0.01) if all > 0.0 else 0.0
		s.gone = maxf(s.gone, 1.0 - left)
		if o is Food and not o is Falafel:
			var damp := Nature.damp(kind, 1.0 - left)
			for i in 6:
				s.wet[i] = maxf(s.wet[i], damp * (1.0 - 0.6 * s.crust))
			_melt(b, o, s, kind, hot if on or under > 0.0 else 0.0, l, dt)
			_give_way(b, o, s)
		elif o is Handful and on and hot > 0.2 and Nature.of(kind).runs > 0.0:
			_run_away(o, s, hot, l, dt)
		if float(line.fat) > 5.0 and on and hot > 0.4:
			greased = minf(1.0, greased + dt * 0.25)
		var more := Browning.step(s.brown, s.wet, s.heats, dt * float(QUICK_TO_BURN.get(kind, 1.0)) * lerpf(1.0, 1.15, loose) * (lerpf(1.0, STAYS_BROWN[kind], smoothstep(0.22, 0.42, s.brown[b.side])) if STAYS_BROWN.has(kind) else 1.0) * (1.0 + 0.2 * s.crust))
		_stick(b, s, line, on, hot, under, dt)
		if oily > 1.0 and s.brown[b.side] > 0.9 and (on or under > 0.0):      # what is black crumbles
			specks = minf(1.0, specks + dt * 0.010)
		if more > 0.0 or s.done != was:
			changed.call(b.id, s)
		# what one sees and hears of it
		if (on or under > 0.0) and hot > 0.30 and fizz.size() < PanPool.FIZZ:
			fizz.append(Vector4(l.x, l.z, b.flat * 0.86, clampf(smoothstep(0.30, 0.62, hot) * (0.16 + 0.95 * left) * (0.6 + 0.6 * under), 0.0, 1.0)))
	for i in range(crusts.size() - 1, -1, -1):               # what sticks to the iron turns black by itself
		crusts[i].w = minf(1.0, crusts[i].w + dt * 0.05 * smoothstep(0.45, 0.8, hot))


static func _juice_of(kind: String) -> Color:
	return (Brew.KINDS.get(kind, Brew.KINDS.food).colour as Color).lerp(Color(0.66, 0.50, 0.30), 0.35)


## it sinks down and draws together as its water goes: how, says Nature. Its box goes with it
func _give_way(b: Tumble.Bit, o: Food, s: Sear) -> void:
	var was := o.worn
	o.wear(s.done, s.gone, s.melted)
	if o.dice or o.worn == was:
		return
	var h: Vector3 = o.box()[0]
	var less := b.half[b.side % 3] - h[b.side % 3]
	b.half = h
	b.flat = flat(h)
	if b.rests:                                              # its underside stays on the iron
		b.seat.origin.y -= less


static func flat(h: Vector3) -> float:
	return (h.x + h.y + h.z - minf(h.x, minf(h.y, h.z))) * 0.5


## It falls apart, its fat runs out, and what has become sauce sticks to whatever lies in it. `l`: where it lies in the pan
func _melt(b: Tumble.Bit, o: Food, s: Sear, kind: String, hot: float, l: Vector3, dt: float) -> void:
	var n := Nature.of(kind)
	if n.runs > 0.0:
		if s.melted < 1.0 and hot > 0.2:
			s.melted = minf(1.0, s.melted + dt * hot * 1.6 / Nature.runs_in(_thick(b), kind))
			s.done = maxf(s.done, s.melted)
	elif n.melts > 0.0 and s.done > 0.55 and s.melted < 1.0 and hot > 0.15:
		crush(b, o, s, minf(1.0 - s.melted, dt * 0.075 * smoothstep(0.55, 1.3, s.done) * (1.9 if o.dice else 1.0)) * float(n.melts), l)
	if n.renders > 0.0 and hot > 0.38:
		var goal: float = n.renders * o.mass * 10.0 * smoothstep(0.15, 1.35, maxf(s.done, s.average()))
		var runs_ := minf(goal - s.ran, dt * (0.25 + goal * 0.10))
		if runs_ > 0.0:
			s.ran += runs_
			due.dihn = float(due.get("dihn", 0.0)) + runs_
			var red := Broths.juice(kind)
			if Brew.KINDS[red].has("eye"):                      # and takes its spices along
				due[red] = float(due.get(red, 0.0)) + runs_ * 0.07
	if sauce > 1.0 and (b.air < 0.05 or b.rests):
		var much := 0.55 * s.melted + 0.25 if n.melts > 0.0 else minf(0.66, thick.depth(l.x, l.z) / maxf(b.tall * 1.3, 0.004))
		if much > s.coat + 0.01:
			s.coat = move_toward(s.coat, much, dt * 0.16)
			o.set_coat(Color(sauce_is, s.coat))


## torn cheese by the handful: it runs together and lies there as one soft sheet, like every thick sauce
func _run_away(o: Handful, s: Sear, hot: float, l: Vector3, dt: float) -> void:
	s.melted = minf(1.0, s.melted + dt * hot * 1.6 / Nature.runs_in(0.008, o.kind))
	o.wear(s.done, s.gone, s.melted)
	var ml := o.ran
	o.ran = 0.0
	due[o.kind] = float(due.get(o.kind, 0.0)) + ml
	thick.feed(Vector2(l.x, l.z), 0.030 + 0.030 * s.melted, ml)
	var more: float = ml * maxf(Nature.of(o.kind).wet - 60.0, 0.0) / 100.0 * 1.6      # berries: most of them is juice, and as long as that is there nothing burns
	if more > 0.0:
		juice_is = juice_is.lerp(_juice_of(o.kind), more / (juice + more + 2.0))
		juice += more
	if s.melted >= 1.0:
		empty.append(o.id)


## so much of it, a part of the whole piece, turns into sauce right here
func crush(b: Tumble.Bit, o: Food, s: Sear, share: float, l: Vector3) -> void:
	if share <= 0.0:
		return
	var n := Nature.of(o.kind)
	var most: float = maxf(n.melts, n.mashes)
	s.melted = minf(1.0, s.melted + share / most)
	var g := share * o.mass * 1000.0
	var name_ := Broths.juice(o.kind)
	due[name_] = float(due.get(name_, 0.0)) + g * Liquids.JUICE / 1000.0
	var more: float = g * n.wet / 100.0 * 0.70
	juice_is = juice_is.lerp(_juice_of(o.kind), more / (juice + more + 2.0))
	juice += more
	thick.feed(Vector2(l.x, l.z), b.flat, g)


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
			if fat() > 1.0:
				specks = minf(1.0, specks + much * 14.0 * smoothstep(0.4, 0.9, crusts[i].w))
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
