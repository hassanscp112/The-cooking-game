class_name Grate
extends Skillet
## An iron grate over coals, for Frying a pan like any other: food lies on it, is turned with a turner and slides about. But it has holes. No fat and no
## juice stays, all of it drips into the coals, and there it flares up under whatever is fat. What touches the bars gets dark lines, the rest
## gets done in the hot air. In the middle it is fierce, along the hoop gentle: seared here, done through there.
## What is smaller than the gap between two bars falls through.

const GAP := 0.0205              # from bar to bar; the same number is in tools/art/grill.py and in cutting/food_look.gdshaderinc
const THIN := 0.0125             # thinner than this on two of its sides: gone
const GLOW := 0.86               # a fire under bars browns a little slower than iron that touches all of it
const AIR := 0.40                # of the heat below, so much reaches what looks sideways
const TOP := 0.20                # and what looks up
const EDGE := 0.56               # of the heat in the middle, so much is left along the hoop
const WITHIN := Vector2(0.075, 0.245)      # metres from the middle: full heat up to here, and EDGE from there
const INWARDS := 0.85            # so much faster than far over the embers of the spit a leg gets done
const TANS := 0.52              # a piece browns so much slower than on a solid iron: there is time to talk while it gets its crust
const BROWNS := 0.50             # and this fast its skin browns, see RoastCrust.bake
const LICKS := 0.34              # what a flame adds to the heat

var licks := {}                  # number of a piece -> how high the fire jumps under it, 0 to 1
var drips: Array[Vector4] = []   # since the last frame: x, z, how much (millilitres), 1: fat
var fell: Array[int] = []        # and these went down between the bars
var marks := {}                  # number of a piece -> [side it lies on, the way across the bars, where the first one is, how dark] for the two sides it lies on
var _rows := PackedFloat32Array()


func _init(item: Item) -> void:
	super(item)
	how = "grill"
	open = true
	greased = 0.60               # hot bars that are used every day: nothing sticks for long
	_rows.resize(RoastCrust.PLACES)


func fat() -> float:
	return 0.0


func water() -> float:
	return 0.0


## of the heat of the fire, so much is left this far from the middle
static func far_heat(r: float) -> float:
	return lerpf(1.0, EDGE, smoothstep(WITHIN.x, WITHIN.y, r))


func cook(dt: float, sears: Dictionary, kitchen: Kitchen, changed: Callable) -> void:
	var inv := t.now.affine_inverse()
	fizz.clear()
	juice = 0.0
	due.clear()
	for id: int in licks.keys():
		if t.find(id) == null:
			licks.erase(id)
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
		if on and _slips(b, o):
			fell.append(b.id)
			continue
		if o is ButterLump or o is Egg:                      # the one drips away, the other has no business here
			if on:
				fell.append(b.id)
			continue
		var hot := heat * far_heat(Vector2(l.x, l.z).length())
		var lick: float = licks.get(b.id, 0.0)
		hot = minf(1.0, hot * GLOW + lick * LICKS)
		var ran := 0.0
		if o is Limb:
			ran = _limb(b, o, s, hot, on, inv, dt)
		else:
			ran = _piece(b, o, s, hot, on, inv, dt, changed)
		if on:
			_line(b, o, hot, inv, dt)
		# its fat runs down between the bars, and the fire jumps up to it
		licks[b.id] = lerpf(lick, clampf(ran * 1.1, 0.0, 1.0) * smoothstep(0.45, 0.75, heat), 1.0 - exp(-dt * 0.9))
		if on and hot > 0.30:
			fizz.append(Vector4(l.x, l.z, b.flat, clampf(smoothstep(0.30, 0.7, hot) * 0.8, 0.0, 1.0)))


## thin on two sides, or chopped: nothing holds it up there
func _slips(b: Tumble.Bit, o: Item) -> bool:
	if b.air > 0.05 and not b.rests:
		return false
	if o is Food and o.dice and o.dice.chips.size() > 1:
		return pow(o.lump.volume / o.dice.chips.size(), 1.0 / 3.0) < GAP
	var s := [b.half.x, b.half.y, b.half.z]
	s.sort()
	return float(s[1]) * 2.0 < THIN and float(s[2]) * 2.0 < 0.045 or float(s[2]) * 2.0 < GAP * 0.9


## what it has on its six sides. Gives back how many millilitres of fat ran out of it in a second
func _piece(b: Tumble.Bit, o: Item, s: Sear, hot: float, on: bool, inv: Transform3D, dt: float, changed: Callable) -> float:
	var kind: String = o.larder() if o is Curd else o.kind
	var line := Larder.line(kind)
	for i in 6:
		var up := (inv.basis * (b.at.basis * SIDES[i])).y
		s.heats[i] = hot * (lerpf(AIR, 0.95, smoothstep(0.1, 0.9, -up)) if up < 0.0 else lerpf(AIR, TOP, up)) * (1.0 if on else 0.35)
	if on:
		s.heats[b.side] = maxf(s.heats[b.side], hot * (0.5 if b.under else 1.0))
	var was := s.done
	if line.secs > 0.0 and on:
		s.done = Larder.cook(kind, s.done, _thick(b), hot * QUICK * 0.80 * (0.5 if b.under else 1.0) * smoothstep(0.12, 0.30, hot), dt)
	var all := o.mass * 1000.0 * float(line.wet) / 100.0 * 0.28
	var gives := minf(all - s.gave, all * (s.done - was) / 1.15 + (0.006 * all * hot * dt if on else 0.0))
	if gives > 0.0:
		s.gave += gives
		drips.append(Vector4((inv * b.at.origin).x, (inv * b.at.origin).z, gives, 0.0))
	s.gone = maxf(s.gone, s.gave / maxf(all, 0.01) if all > 0.0 else 0.0)
	var ran := 0.0
	if o is Food and not o is Falafel:
		var n := Nature.of(kind)
		var damp := Nature.damp(kind, s.gone)
		for i in 6:
			s.wet[i] = maxf(s.wet[i], damp)
		if n.runs > 0.0 and on and hot > 0.2:                 # cheese: in the end it goes the way of the fat
			s.melted = minf(1.0, s.melted + dt * hot * 1.6 / Nature.runs_in(_thick(b), kind))
			if s.melted >= 1.0:
				fell.append(b.id)
		elif n.melts > 0.0 and s.done > 0.55 and hot > 0.15:
			s.melted = minf(0.55, s.melted + dt * 0.03 * smoothstep(0.55, 1.3, s.done))
		if n.renders > 0.0 and hot > 0.30:
			var goal: float = n.renders * o.mass * 10.0 * smoothstep(0.15, 1.35, maxf(s.done, s.average()))
			var runs_ := minf(goal - s.ran, dt * (0.25 + goal * 0.10))
			if runs_ > 0.0:
				s.ran += runs_
				ran = runs_ / maxf(dt, 0.001)
				drips.append(Vector4((inv * b.at.origin).x, (inv * b.at.origin).z, runs_, 1.0))
		_give_way(b, o, s)
	var sweet: float = o.get_meta("sweet", 0.0)
	var more := Browning.step(s.brown, s.wet, s.heats, dt * TANS * float(QUICK_TO_BURN.get(kind, 1.0)) * (1.0 + 1.1 * sweet))
	if more > 0.0 or s.done != was:
		changed.call(b.id, s)
	return ran


## A part of an animal keeps its crust place by place. What lies on the bars gets the fire, the rest the hot air
func _limb(b: Tumble.Bit, o: Limb, s: Sear, hot: float, on: bool, inv: Transform3D, dt: float) -> float:
	var at := inv * o.global_transform
	var part := Transform3D(o.form, -(o.form * o.mid))       # from the whole part, where its net is, to this piece
	var to := at * part
	var turn := to.basis.orthonormalized()
	var share := 1.0 if on else 0.35
	for i in RoastCrust.PLACES:
		var high := (to * o.net.spot[i]).y - t.ground(0.0).x
		var up := (turn * o.net.face[i]).y
		var below := smoothstep(0.15, 0.85, -up) * (1.0 - 0.45 * smoothstep(0.01, 0.09, high))
		_rows[i] = hot * share * maxf(lerpf(AIR, TOP, smoothstep(-0.2, 0.9, up)), below)
	o.crust.bake(_rows, dt, INWARDS, BROWNS)
	o.sear(dt * 1.25, o.global_transform * part, func(p: Vector3, way: Vector3) -> float:
		var up_ := (inv.basis * way).y
		return hot * share * maxf(lerpf(AIR, TOP, smoothstep(-0.2, 0.9, up_)), smoothstep(0.15, 0.85, -up_) * (1.0 - 0.45 * smoothstep(0.01, 0.09, (inv * p).y))))
	_shows(o, dt)
	var by := o.by_crust()
	s.done = by[0]
	s.brown.fill(by[1])
	var all := Nature.fat(o.kind) * o.mass * 10.0 * 0.30
	var goal := all * smoothstep(0.15, 1.35, maxf(by[0], by[1]))
	var runs_ := minf(goal - s.ran, dt * (0.25 + goal * 0.06))
	if runs_ <= 0.0:
		return 0.0
	s.ran += runs_
	var l := inv * b.at.origin
	drips.append(Vector4(l.x, l.z, runs_, 1.0))
	return runs_ / maxf(dt, 0.001)


var _look_at := {}

## its picture is made anew now and then, that is soon enough
func _shows(o: Limb, dt: float) -> void:
	_look_at[o.id] = float(_look_at.get(o.id, 0.0)) + dt
	if _look_at[o.id] > 0.3:
		_look_at[o.id] = 0.0
		o.crust.show()


## the bars burn their lines into what lies still on them
func _line(b: Tumble.Bit, o: Item, hot: float, inv: Transform3D, dt: float) -> void:
	if not o is Food or b.under or hot < 0.35 or not b.rests:
		return
	var f := o as Food
	var turn := (inv * f.global_transform).basis.orthonormalized()
	var face := (turn.inverse() * Vector3.DOWN).normalized()
	if not marks.has(b.id):                                  # it was here before, or is a piece of something that was: its lines stay
		marks[b.id] = f.bars()
	var mine: Array = marks[b.id]
	var m: Array = []
	for x: Array in mine:
		if (x[0] as Vector3).dot(face) > 0.8:
			m = x
	if m.is_empty():
		var across := turn.inverse() * Vector3.RIGHT
		m = [face, across, (inv * f.global_transform).origin.x, 0.0]
		if mine.size() > 1:                                  # on its edge, or a third time another way: the faintest one is forgotten
			mine.sort_custom(func(p: Array, q: Array) -> bool: return p[3] > q[3])
			mine.pop_back()
		mine.append(m)
	elif (turn * (m[1] as Vector3)).dot(Vector3.RIGHT) < 0.995 or absf((inv * f.global_transform).origin.x - float(m[2])) > 0.004:
		if m[3] > 0.45:                                      # it was pushed along when it had its lines: those stay, a second set over them would be a net of crosses
			return
		m[1] = turn.inverse() * Vector3.RIGHT
		m[2] = (inv * f.global_transform).origin.x
	m[3] = minf(1.0, float(m[3]) + dt * 0.055 * smoothstep(0.35, 0.8, hot))
	f.set_bars(mine)
