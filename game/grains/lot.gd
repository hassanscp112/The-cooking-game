class_name Lot
extends RefCounted
## All the loose stuff in one vessel: its heap (Mass) and what has happened to it. Weights are dry; the water it drank is counted apart.
## Names are those of cooking/larder.gd; one that starts with ~ is a taste.

var heap: Mass
var parts := {}                  # grams of this and that
var drunk := 0.0                 # grams of water in it
var oil := 0.0                   # millilitres
var done := 0.0                  # 0 raw, 1 done, 2 mush
var starch := 1.0                # what makes the water milky, and the rice sticky: 1 never washed, 0 clean
var loose := 0.0                 # 0 as it was cooked, one block .. 1 every grain by itself
var broken := 0.0                # stirred too hard
var crust := 0.0                 # how brown it is on the hot floor, see Browning
var toast := 0.0                 # and how brown all the rest: dry grains in a hot pan, once somebody stirs them
var heat := 15.0
var stands := 0.0                # turned over in one piece: 1 stands like a cake, 0 it is a heap like any other
var clings := 0.0                # what it lies on is meant for lifting it: cooked rice stands at least so steep on it
var sunk := 0.0                  # 1: water stands over it, there it lies flat
var whole := 0.0                 # 1: turned over and nobody has touched it, a smooth round cake
var round := 0.13                # and so wide, from its middle
var rested := 0.0               # seconds off the fire since it was done: then it comes out of the pot in one piece
var secs := 0.0                  # how long it has been standing undisturbed over a fire
var boiled := false              # it was cooked right here and lies as it was
var with := {}                   # what it drank that is not water: {tomato = millilitres, broth = ...}. All of it is counted in `drunk`, too
var eggs := 1.0                  # raw egg that ran between the grains: 0 raw .. 1 it has set


func _init(walls: Array) -> void:
	heap = Mass.new(walls)


func empty() -> bool:
	return heap.empty()


## dry, without tastes
func grams() -> float:
	return weigh(parts)


static func weigh(what: Dictionary) -> float:
	var g := 0.0
	for k: String in what:
		if not k.begins_with("~"):
			g += what[k]
	return g


## the grains alone
func grains() -> float:
	var g := 0.0
	for k: String in parts:
		if Grain.ALL.has(k) and Grain.ALL[k].drinks > 0.0:
			g += parts[k]
	return g


## the room it would take with no air in it, millilitres
func solid() -> float:
	var v := drunk
	for k: String in parts:
		if not k.begins_with("~"):
			v += parts[k] / (1.42 if Grain.line(k).get("drinks", 0.0) > 0.0 else 1.05)
	return v


## what it could still drink until it is done, grams
func thirst() -> float:
	var g := 0.0
	for k: String in parts:
		if Grain.ALL.has(k):
			g += parts[k] * Grain.ALL[k].drinks
	return g


## the main thing in it
func kind() -> String:
	var best := "rice"
	var most := 0.0
	for k: String in parts:
		if not k.begins_with("~") and parts[k] > most and not Grain.line(k).has("dye"):
			most = parts[k]
			best = k
	return best


static func volume_of(what: Dictionary, water: float, is_loose := 0.0) -> float:
	var v := 0.0
	for k: String in what:
		if not k.begins_with("~"):
			v += what[k] / float(Grain.line(k).dense)
	return (v + water * 0.95) * (1.0 + 0.14 * is_loose)


## it takes the room it needs now
func fit() -> void:
	heap.swell(volume_of(parts, drunk, loose))


## cooked and still one block: nobody has loosened it yet
func set_hard() -> bool:
	return done > 0.5 and loose < 0.60 * loosest()


## what the four shares and colours of this mix are
static func look_of(what: Dictionary) -> Array:
	var s := [0.0, 0.0, 0.0, 0.0]
	var t := Color(0, 0, 0, 0)
	var g := maxf(weigh(what), 0.001)
	for k: String in what:
		if k.begins_with("~"):
			continue
		var l := Grain.line(k)
		if l.has("dye"):
			var d: Color = l.dye
			t += d * minf(what[k] / g * 100.0, 100.0)
			s[0] += what[k] * 0.02
		else:
			s[l.what] += what[k] / float(l.dense)
	var all: float = s[0] + s[1] + s[2] + s[3]
	if all <= 0.0:
		return [Color(1, 0, 0, 0), t.clamp()]
	return [Color(s[0] / all, s[1] / all, s[2] / all, s[3] / all), t.clamp()]


## something falls into it
func put(h: Dictionary, at: Vector2, wide: float) -> void:
	var g := weigh(h.parts)
	var had := grams()
	var t := g / maxf(g + had, 0.001) if had > 0.05 else 1.0
	for p: String in ["done", "starch", "loose", "broken", "heat", "toast"]:      # golden pieces keep their colour, but this floor is no hotter for it
		if h.has(p):
			set(p, lerpf(get(p), h[p], t))
	if t > 0.03:
		boiled = false
	if had <= 0.05:
		crust = 0.0
	for k: String in h.parts:
		parts[k] = parts.get(k, 0.0) + h.parts[k]
	var egg := egg_in(h.parts)
	if egg > 0.0:
		eggs = lerpf(eggs, h.get("eggs", 1.0), egg / maxf(egg_in(parts), 0.001))
	drunk += h.get("drunk", 0.0)
	oil += h.get("oil", 0.0)
	_more(with, h.get("with", {}), 1.0)
	heap.steep = steep()
	whole = 0.0
	heap.add(h.ml, at, wide, h.share, h.tint)


static func egg_in(what: Dictionary) -> float:
	return float(what.get("egg_white", 0.0)) + float(what.get("egg_yolk", 0.0))


static func _more(to: Dictionary, what: Dictionary, times: float) -> void:
	for k: String in what:
		to[k] = float(to.get(k, 0.0)) + float(what[k]) * times
		if to[k] < 0.005:
			to.erase(k)


## it drinks this, a liquid of whatever kind
func drinks(what: String, ml: float) -> void:
	drunk += ml
	if what != "water":
		_more(with, {what: ml}, 1.0)


## the four colours a grain can take on (see Grain.dye) for a liquid that somebody poured over it
static func dye_of(what: String) -> Color:
	var k: Dictionary = Brew.KINDS.get(what, {})
	return dye(k.colour, k.tint) if k else Color(0, 0, 0, 0)


## and for a sauce of several: broth in yogurt is white, it makes no yellow spot
static func dye_of_mix(what: Dictionary) -> Color:
	var all := 0.0
	var tints := 0.0
	for k: String in what:
		if Brew.KINDS.has(k):
			all += float(what[k])
			tints += float(what[k]) * float(Brew.KINDS[k].tint)
	return dye(Brew.new(what.duplicate()).pure(), tints / all) if all > 0.0 else Color(0, 0, 0, 0)


static func dye(c: Color, tint: float) -> Color:
	if tint < 0.8:
		return Color(0, 0, 0, 0)
	var red := smoothstep(0.12, 0.55, c.r - c.g) * c.s
	return Color(smoothstep(0.10, 0.55, minf(c.r, c.g) - c.b) * (1.0 - 0.6 * red), red, smoothstep(0.70, 0.25, c.v), 0.0) * clampf(tint / 8.0, 0.25, 1.0)


## A handful of this and that, as put() wants it
static func handful(what: Dictionary, more := {}) -> Dictionary:
	var l := look_of(what)
	var h := {parts = what.duplicate(), drunk = 0.0, oil = 0.0, done = 0.0, starch = 1.0, loose = 1.0, broken = 0.0, crust = 0.0, heat = 15.0, share = l[0], tint = l[1]}
	h.merge(more, true)
	h.ml = volume_of(what, h.drunk, h.loose)
	return h


## Turned over onto a tray: how well does it stand? 1 a golden cake .. 0 a heap. `fast`: how the pot was pulled off, `wet`: water that came along
func holds(fast: float, wet: float) -> float:
	var q := 0.12 + 0.46 * smoothstep(0.15, 0.42, crust) + 0.22 * starch + 0.16 * smoothstep(3.0, 16.0, rested) + 0.14 * smoothstep(0.6, 0.9, done)
	q -= 0.34 * loose + 0.30 * smoothstep(40.0, 300.0, wet) + 0.28 * smoothstep(0.35, 1.1, fast) + 0.5 * smoothstep(1.3, 1.7, done)
	return clampf(q, 0.0, 1.0)


## this much of a handful, the rest of it stays what it was
static func part_of(h: Dictionary, f: float) -> Dictionary:
	var o := h.duplicate(true)
	for k: String in ["ml", "drunk", "oil"]:
		if o.has(k):
			o[k] *= f
	for of_: String in ["parts", "with"]:
		for k: String in o.get(of_, {}):
			o[of_][k] *= f
	return o


## So many millilitres of it, from here: what lies here is what one gets. Give it to put()
func take(ml: float, at: Vector2, wide: float) -> Dictionary:
	var mid := mean() if not heap.plain else [heap.share[0], heap.tint[0]]
	var before := heap.ml
	var got := heap.dig(ml, at, wide)
	if got.ground > 0.0 and crust > 0.05:                    # down to the floor: golden pieces come along
		got.tint.a = maxf(got.tint.a, crust * got.ground)
	whole = 0.0
	stands = maxf(0.0, stands - got.ml / maxf(before, 1.0) * 0.5)
	return _with(got, before, mid)


## what ran over the lip by itself
func lost() -> Dictionary:
	return _with(heap.ran, heap.ml + heap.ran.ml, mean() if not heap.plain else [heap.share[0], heap.tint[0]])


func _with(got: Dictionary, before: float, mid: Array) -> Dictionary:
	var f := clampf(got.ml / maxf(before, 0.001), 0.0, 1.0)
	if f > 0.985:
		f = 1.0
	var h := {parts = {}, ml = got.ml, share = got.share, tint = got.tint, done = done, starch = starch, loose = loose, broken = broken, heat = heat, crust = got.tint.a, toast = toast, eggs = eggs, with = {}}
	var s: Color = got.share
	var m: Color = mid[0]
	for k: String in parts.keys():
		var q := f
		if f < 1.0 and Grain.ALL.has(k):                     # a scoop out of the meat gets more meat than herbs
			var l := Grain.line(k)
			if l.has("dye"):
				q *= clampf(got.tint.g / maxf(mid[1].g, 0.02), 0.0, 3.0) if l.dye.g > 0.0 else clampf(got.tint.r / maxf(mid[1].r, 0.02), 0.0, 3.0)
			else:
				q *= clampf(s[l.what] / maxf(m[l.what], 0.01), 0.0, 4.0)
		q = minf(q, 1.0)
		h.parts[k] = parts[k] * q
		parts[k] -= h.parts[k]
		if parts[k] < 0.005:
			parts.erase(k)
	h.drunk = drunk * f
	h.oil = oil * f
	_more(h.with, with, f)
	_more(with, h.with, -1.0)
	drunk -= h.drunk
	oil -= h.oil
	if f >= 1.0 or heap.ml < 1.0:
		clear()
	return h


func clear() -> void:
	heap.clear()
	parts.clear()
	with.clear()
	eggs = 1.0
	drunk = 0.0
	oil = 0.0
	done = 0.0
	starch = 1.0
	loose = 0.0
	broken = 0.0
	crust = 0.0
	toast = 0.0
	boiled = false
	stands = 0.0
	whole = 0.0
	rested = 0.0
	heat = 15.0


## its colours on average
func mean() -> Array:
	var s := Color(0, 0, 0, 0)
	var t := Color(0, 0, 0, 0)
	var all := 0.0
	for i in heap.h.size():
		var a := heap.h[i] - heap.low[i]
		if a > 0.0:
			s += heap.share[i] * a
			t += heap.tint[i] * a
			all += a
	return [s / maxf(all, 1e-7), t / maxf(all, 1e-7)]


## wet through, but not cooked
func wet() -> float:
	return clampf(drunk / maxf(grams() * 0.25, 1.0), 0.0, 1.0) * (1.0 - smoothstep(0.5, 1.0, done) * 0.7)


## dry as it came out of the sack: over a fire it gets toasted, not cooked
func dry() -> bool:
	return sunk <= 0.0 and drunk <= thirst() * 0.15


## how much of it lies on the hot floor, 0 to 1
func on_floor() -> float:
	var wide := minf(heap.rim.x, 0.10) * 0.75
	return clampf(0.0026 * PI * wide * wide * 1e6 / maxf(heap.ml, 1.0), 0.05, 1.0)


## Somebody works it with a spoon: what lay on the iron comes up, and the pale ones go down
func mixes_toast(len: float) -> void:
	var q := 1.0 - exp(-len * 7.0)
	var floor_ := on_floor()
	var all := lerpf(toast, crust, floor_)
	toast = lerpf(toast, all, q)
	crust = lerpf(crust, all, q)


## so loose it can get at most: unwashed rice never quite does
func loosest() -> float:
	return 1.0 - 0.55 * starch * smoothstep(0.3, 1.0, starch)


## Dry rice runs like sand. Washed and cooked well it is loose again once it has been turned; unwashed it sticks; mush sinks flat
func steep() -> float:
	var l := look_of(parts)[0] as Color
	var s: float = {2: 0.84, 3: 0.36}.get(Grain.line(kind()).look, 0.62) + 0.40 * wet() * (1.0 - done)       # flour stands at forty degrees, chickpeas roll away
	s = lerpf(s, 0.80 + 0.90 * starch - 0.36 * loose, smoothstep(0.25, 0.9, done))
	s = lerpf(s, 1.7, clampf(l.g * 1.9, 0.0, 1.0) * (1.0 - 0.4 * smoothstep(0.3, 1.0, done)))      # minced meat holds together
	s = lerpf(s, 0.35, smoothstep(1.35, 1.9, done))
	s = maxf(s, clings * smoothstep(0.4, 0.7, done))
	s = lerpf(s, 0.015, sunk)                                # in water it lies flat
	return lerpf(s, 14.0, stands * stands)


const KEEP := ["drunk", "oil", "done", "starch", "loose", "broken", "crust", "heat", "stands", "rested", "whole", "round", "toast", "eggs"]


func pack() -> Array:
	var p := parts.duplicate()
	for k: String in p:
		p[k] = snappedf(p[k], 0.01)
	return [p, PackedFloat32Array(KEEP.map(func(k: String) -> float: return get(k))), heap.pack(), with.duplicate()]


func unpack(w: Array) -> void:
	parts = w[0].duplicate()
	for i in mini(KEEP.size(), w[1].size()):
		set(KEEP[i], w[1][i])
	with = w[3].duplicate() if w.size() > 3 else {}
	heap.steep = steep()
	heap.unpack(w[2])
	heap.skin = stands > 0.0
