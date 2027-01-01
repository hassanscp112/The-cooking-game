class_name PanChips
extends RefCounted
## Chopped food in a pan. A heap is still one thing there (one Bit of Tumble), so a pan full of finely chopped onion costs no more
## than a few slices. But one doesn't see heaps: the chips lie spread over the iron, fly up one by one and come down like rain.
## Raw minced meat holds together first. The turner and the toss break it up; what nobody breaks up fries as lumps.
##
## Everybody works this out alike from how the heaps move. Nothing is told but how far apart they are, to a friend who comes later.

const LOOK := preload("res://pan/diced.gdshader")
const WIDE := 1.42               # so much wider than its heap the chips lie
const MOST := 110                # chips of one heap that are drawn in the pan, a little bigger instead. A pan full of beef had 75000 triangles, and nobody
                                 # sees the chips under the others
const FEWEST := 7                # and never less than this
const SEEN := Vector2(0.0072, 0.60)      # a chip in the pan looks at least this big, metres, and so much of its own size more: smaller ones are only
                                 # a dot or two of the picture, and a pan full of dots is gravel
const PETALS := {onion = Vector3(1.30, 0.34, 1.30)}
const BOWS := {onion = 85.0}      # and each is bent like the bulb it comes from: 1 / metres
const BARE := ["onion", "garlic"]        # what nobody fries in its skin
const SOON := 2.6                # a second: how fast vegetables fall apart by themselves

class Loose:
	var apart := 0.0                    # 0: one lump, 1: every chip on its own
	var stirred := 0.0                  # radians
	var fly := 0.0
	var half := Vector3.ONE * 0.01      # the heap's own box
	var grit := 0.002
	var dirty := true
	var shrink := 1.0
	var packed := 0.0
	var some := MOST                    # so many chips are drawn

class Lighter:
	var dice: Dice
	var most := MOST
	var soft := true
	var peeled := false
	var sharp := SoftChips.SHARP
	var arrays := []
	var task := -1

	func work() -> void:
		arrays = SoftChips.arrays(dice, most, peeled, sharp) if soft else dice.arrays(most)

var all := {}                    # number of a food -> Loose
var _light := {}                 # number of a food -> Lighter, while its light mesh is being made
var _inner := {}                 # number of a pan -> its inside for the picture card


## the food has just come into this pan, or was chopped by now. Gives back null for what is not chopped
func of(food: Food) -> Loose:
	if food.dice == null or food.ops.is_empty() or not food.is_heap():
		return null
	if not all.has(food.id):
		var l := Loose.new()
		l.half = food.box()[0]
		l.grit = clampf(pow(food.lump.volume / food.dice.chips.size(), 1.0 / 3.0) * 0.42, 0.0010, 0.004)
		var own := pow(food.lump.volume / food.dice.chips.size(), 1.0 / 3.0)
		l.some = clampi(roundi(food.lump.volume / pow(SEEN.x + own * SEEN.y, 3.0)), FEWEST, MOST)
		if l.some < food.dice.chips.size():
			l.grit *= pow(float(food.dice.chips.size()) / l.some, 1.0 / 3.0)
		l.apart = 0.0 if holds(food) else food.scattered
		all[food.id] = l
	return all[food.id]


## meat sticks to itself while it is raw
static func holds(food: Food) -> bool:
	return Larder.line(food.kind).risky


## stirred by a turner or by hand, `much` in metres that it was moved
func stir(id: int, much: float) -> void:
	var l: Loose = all.get(id)
	if l:
		l.stirred += much * 55.0
		l.apart = minf(1.0, l.apart + much * 1.6)
		l.dirty = true


func frame(pan: Item, i: Skillet, sears: Dictionary, dt: float) -> void:
	var t := i.t
	var moved := t.awake
	_lightened(pan.kitchen)
	_mix(t, sears, dt)
	for b in t.bits:
		var food := pan.kitchen.thing(b.id) as Food
		if food == null or food.dice == null:
			continue
		var l := of(food)
		if l == null:
			continue
		var m: ShaderMaterial = food.skin.material_override
		if m.shader != LOOK:
			m.shader = LOOK
			m.set_shader_parameter("inner", _inside(pan, t))
			m.set_shader_parameter("grit", l.grit)
			m.set_shader_parameter("count", float(food.dice.chips.size()))
			m.set_shader_parameter("heap", food.box()[1])
			m.set_shader_parameter("lump_size", Vector3(l.half.x, l.half.y * 2.0, l.half.z) * Vector3(0.90, 1.0, 0.90))
			var plain := not holds(food)
			var colour: Color = food.traits.out
			m.set_shader_parameter("flesh", Color(colour, (0.90 if food.kind in BARE else 0.72) if plain else 0.0))
			m.set_shader_parameter("bare", 1.0 if food.kind in BARE else 0.0)
			m.set_shader_parameter("petal", PETALS.get(food.kind, Vector3.ONE))
			m.set_shader_parameter("bow", BOWS.get(food.kind, 0.0))
			food.skin.extra_cull_margin = 0.12
			food.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # nobody sees the shade of a crumb between crumbs
			_lighten(food, l.some)
			l.dirty = true
		var s: Skillet.Sear = sears.get(b.id)
		if absf(food.shrunk - l.shrink) > 0.004:
			l.shrink = food.shrunk
			l.dirty = true
		var was := l.apart
		var sticky := holds(food) and (s == null or s.done < 0.75)
		if b.air > Tumble.LEFT and not b.rests:
			l.fly = minf(0.6, l.fly + dt)
			l.stirred += dt * 8.0
			l.apart = minf(1.0, l.apart + dt * (0.5 if sticky else 3.0))
			l.dirty = true
		else:
			if l.fly > 0.0:
				l.fly = maxf(0.0, l.fly - dt * 3.2)
				l.dirty = true
			if not holds(food) and l.apart < 1.0:
				l.apart = minf(1.0, l.apart + dt * SOON)
			if t.awake and not b.rests:                       # it slides, and rolls a little while it does
				var rub := (b.v - t.speed - t.spin.cross(b.at.origin - t.now.origin)).length()
				if rub > 0.05:
					l.stirred += rub * dt * 14.0
					l.apart = minf(1.0, l.apart + rub * dt * 0.35)
		if l.packed < 1.0 and holds(food):
			l.packed = minf(1.0, l.packed + dt * 6.0)
			m.set_shader_parameter("packed", l.packed)
		if l.apart != was or l.dirty:
			_shape(b, food, l)
		if moved or l.dirty or l.apart != was or pan.holders:
			var up := t.now.basis.y
			var c := t.now.affine_inverse() * (food.global_transform * food.heart())
			var low := minf(Tumble._tall(b, up), l.half.y) if l.fly <= 0.0 else l.half.y * 0.5
			m.set_shader_parameter("pan", t.now)
			m.set_shader_parameter("apart", smoothstep(0.0, 1.0, l.apart))
			m.set_shader_parameter("far", b.flat * WIDE)
			m.set_shader_parameter("fly", l.fly)
			m.set_shader_parameter("stirred", l.stirred)
			m.set_shader_parameter("low", low)
			m.set_shader_parameter("on_top", clampf(c.y - low - t.ground(Vector2(c.x, c.z).length()).x, 0.0, 0.03) if b.under else 0.0)
			l.dirty = false


## What flies up together comes down mixed: golden ones among pale ones, everywhere alike
func _mix(t: Tumble, sears: Dictionary, dt: float) -> void:
	var some: Array[Skillet.Sear] = []
	for b in t.bits:
		var l: Loose = all.get(b.id)
		if l and l.fly > 0.02 and l.apart > 0.5 and sears.has(b.id):
			some.append(sears[b.id])
	if some.size() < 2:
		return
	var brown := 0.0
	for s in some:
		brown += s.average() / some.size()
	var much := 1.0 - exp(-dt * 3.0)
	for s in some:
		for k in 6:
			s.brown[k] = lerpf(s.brown[k], brown, much)
		s.shown = -1.0


## a mesh with fewer chips, made on another core: nothing waits for it. Out of the pan it keeps that one until it is chopped again
func _lighten(food: Food, some: int) -> void:
	var soft := SoftChips.can(food.dice)
	if _light.has(food.id) or food.dice.chips.size() <= some and not soft:
		return
	var l := Lighter.new()
	l.dice = food.dice
	l.most = some
	l.soft = soft
	l.peeled = food.kind in BARE
	l.sharp = SoftChips.JUICY if Nature.of(food.kind).melts > 0.0 else SoftChips.SHARP
	l.task = WorkerThreadPool.add_task(l.work, false, "light chips")
	_light[food.id] = l


func _lightened(kitchen: Kitchen) -> void:
	for id: int in _light.keys():
		var l: Lighter = _light[id]
		if not WorkerThreadPool.is_task_completed(l.task):
			continue
		WorkerThreadPool.wait_for_task_completion(l.task)
		_light.erase(id)
		var food := kitchen.thing(id) as Food
		if food and food.dice == l.dice:
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l.arrays, [], {}, Dice.FORMAT)
			m.custom_aabb = food.skin.mesh.custom_aabb
			food.skin.mesh = m
			(food.skin.material_override as ShaderMaterial).set_shader_parameter("count", float(mini(l.most, food.dice.chips.size())))
		return                                                  # one in a picture is enough


func forget() -> void:
	for id: int in _light:
		WorkerThreadPool.wait_for_task_completion(_light[id].task)
	_light.clear()


func _inside(pan: Item, t: Tumble) -> PackedVector2Array:
	if not _inner.has(pan.id):
		var q := PackedVector2Array()
		for w: Array in t.wall:
			q.append(Vector2(w[0], w[1]))
		while q.size() < 6:
			q.append(q[-1] + Vector2(0.001, 0.0))
		_inner[pan.id] = q.slice(0, 5) + PackedVector2Array([q[-1]])
	return _inner[pan.id]


## spread out it is lower and wider: that is its body now
func _shape(b: Tumble.Bit, food: Food, l: Loose) -> void:
	var r := maxf(l.half.x, l.half.z)
	var a := smoothstep(0.0, 1.0, l.apart)
	b.half = Vector3(lerpf(l.half.x, r * 1.05, a), lerpf(l.half.y, maxf(l.grit * 1.3, l.half.y * 0.45), a), lerpf(l.half.z, r * 1.05, a)) * l.shrink
	b.flat = (b.half.x + b.half.z) * 0.5
	b.loose = l.apart
	food.scattered = l.apart


## it is out of the pan: a heap like any other
func leave(food: Food) -> void:
	if all.erase(food.id) and food.dice:
		var m: ShaderMaterial = food.skin.material_override
		m.shader = Foods.DICED
		m.set_shader_parameter("wall", Vector4(0, 0, 9, 0))
		food.skin.extra_cull_margin = 0.0
		food.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
