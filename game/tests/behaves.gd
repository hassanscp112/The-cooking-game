extends Node
## "Every ingredient that is in the game and every future ingredient" does on every station what it does in a real kitchen. Nothing just sits there.
## A food that is new in the game is asked here by itself.
##   godot --headless --fixed-fps 60 res://tests/behaves.tscn                       all foods on all stations, a quarter of an hour
##   godot --headless --fixed-fps 60 res://tests/behaves.tscn -- pan pot            only these stations
##   godot --headless --fixed-fps 60 res://tests/behaves.tscn -- pan tomato onion   and only these foods

const SECS := {pan = 45, pot = 60, dry = 60, skewer = 60, embers = 22, oven = 90, plate = 45, grill = 45}
## what says nothing about the food: where it lies, whether a hand points at it
const NOT := ["lies", "bed", "bed_on", "bed_line", "bumps", "own_luck", "lit", "light", "slump_at", "mark", "wet", "sides", "box", "chip_limp", "slump"]
const OWN_CLOCK := ["dihn", "noodles", "soft_egg"]      # butter, noodles: they cook by themselves as time goes by
const LEAST := 0.06              # so much one of its colours or shapes has to change

var main := Main.new()
var k: Kitchen
var on: OnStation
var bad := 0
var good := 0
var quiet := {}                  # station -> what it does not take


func _ready() -> void:
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.2).timeout
	k = main.kitchen
	main.start()
	await get_tree().create_timer(0.8).timeout
	on = OnStation.new(k)
	k.get_node("Guests").coming = false
	var words := OS.get_cmdline_user_args()
	if "names" in words:                                     # only says which foods there are
		print("KINDS ", " ".join(kinds()))
		get_tree().quit()
		return
	var where := OnStation.ALL.filter(func(s: String) -> bool: return s in words)
	var what := kinds().filter(func(s: String) -> bool: return s in words)
	for station: String in where if where else OnStation.ALL:
		for kind: String in what if what or loose().any(func(s: String) -> bool: return s in words) else kinds():
			await _ask(station, kind)
		for kind: String in loose():
			if station in ["pan", "pot", "dry"] and (what.is_empty() and not loose().any(func(s: String) -> bool: return s in words) or kind in words):
				await _ask_loose(station, kind)
		if quiet.has(station):
			print("%s does not take: %s" % [station, ", ".join(quiet[station])])
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


## everything one can cook: what a knife cuts, and what has its own shape
static func kinds() -> Array:
	var out := Foods.ALL.keys()
	for kind: String in Cards.all:
		if Cards.all[kind].get("food", false) and not kind in out and not kind in ["curd", "shavings", "mince"]:      # made of others
			out.append(kind)
	return out


## and what lies loose in a sack or a bin: rice, lentils, flour ...
static func loose() -> Array:
	var out := []
	for kind: String in Cards.all:
		var c: Dictionary = Cards.all[kind]
		if c.get("refills", false) and c.get("grains") is Dictionary and c.grains.size() == 1 and not c.grains.keys()[0] in out:
			out.append(c.grains.keys()[0])
	return out


func check(what: String, yes: bool, is_: Variant = "") -> void:
	print("fine   " if yes else "WRONG  ", what, "  ", is_)
	good += int(yes)
	bad += int(not yes)


func _ask(station: String, kind: String) -> void:
	on.clean(station)
	var leaf: bool = Foods.has(kind) and Nature.of(kind).leaf
	var some := on.pieces(kind, "whole" if leaf or not Foods.has(kind) else "cubes" if station == "skewer" else "half" if station in ["oven", "embers"] else "sliced", 2)
	some = await on.put(station, some)
	some = some.filter(func(o: Variant) -> bool: return is_instance_valid(o) and k.thing(o.id) != null and (not station in ["pan", "plate", "grill"] or o.inside == on.iron(station)))      # too large for a pan
	if some.is_empty() or station == "embers" and not some[0] is Food:
		quiet.get_or_add(station, []).append(kind)
		for o in some:
			k.vanish(o, false)
		return
	var o := some[0]
	var was := look(o)
	var mass := o.mass
	var fat_was := _fat(station)
	var most := 0.0
	var which := ""
	var high := 1.0
	for s in int(SECS[station]):
		await on.second(station, some)
		if kind in OWN_CLOCK:
			await on.wait(0.5)
		if s % 8 == 7:
			if station == "skewer":
				on.turn()
			await get_tree().physics_frame
		if not is_instance_valid(o) or k.thing(o.id) == null:       # it burnt up, or it is sauce by now: that is no sitting there
			most = 9.0
			which = "gone"
			break
		if s % 10 == 9:
			var d := _off(was, look(o))
			if d[0] > most:
				most = d[0]
				which = d[1]
			if o is Food:
				high = minf(high, (o as Food).worn.y)
	check("%s, %s: it changes" % [station, kind], most >= LEAST, "%s by %.2f" % [which, most])
	if is_instance_valid(o) and k.thing(o.id) and o is Food:
		var n := Nature.of(kind)
		var m := on.all.of(o)
		if n.leaf:
			check("%s, %s: its leaves hang" % [station, kind], high < 0.85, high)
		if station in ["pan", "dry", "plate"]:
			if n.melts > 0.5:
				check("%s, %s: it turns into sauce" % [station, kind], m.melted > 0.2 or m.done < 0.9, [m.melted, m.done])
			var fat: float = n.renders * mass * 10.0
			if fat > 2.0 and m.done > 0.8:
				check("%s, %s: its fat runs out" % [station, kind], _fat(station) - fat_was > fat * 0.25, "%.1f of %.1f ml" % [_fat(station) - fat_was, fat])
	for x: Variant in some:
		if is_instance_valid(x) and k.thing(x.id):
			k.vanish(x, false)
	on.clean(station)
	await get_tree().process_frame


## Loose things: in water they drink and get soft, on hot iron they turn golden while somebody stirs, and burn below when nobody does
func _ask_loose(station: String, kind: String) -> void:
	on.clean(station)
	var v := InPan.pan(k) if station == "pan" else on.pot()
	var g := Grains.at(k)
	await on.put(station, [] as Array[Item], 0.6, 0.0)
	g.give(v, Lot.handful({kind: 120.0}), Vector2.ZERO, 0.08)
	await on.wait(0.6)
	var l := g.lot(v)
	for stirs: bool in [true, false] if station != "pot" else [false]:
		l.clear()
		g.give(v, Lot.handful({kind: 120.0}), Vector2.ZERO, 0.08)
		await on.wait(0.4)
		for s in int(SECS[station]):
			await on.second(station, [] as Array[Item])
			if station == "pan":
				on.fry.irons[v.id].heat = 0.62
			for i in 4:
				g.test_fire = 0.6 if station == "dry" else -1.0
				g._cooks(0.25)
			if stirs:
				for i in 4:
					var a := s * 2.1 + i * 1.57
					g.stir(v, Vector2.from_angle(a) * 0.04, 0.045, 0.3, Vector2.from_angle(a + 1.57) * 0.045)
		if station == "pot":
			check("pot, %s: it gets soft, or thickens the soup" % kind, l.empty() or l.done > 0.5, [l.done, on.soups.brews[v.id].parts])
		elif stirs:
			check("%s, %s: stirred it turns golden" % [station, kind], l.toast > 0.12 and l.toast < 0.9, [l.toast, l.crust])
		else:
			check("%s, %s: left alone it burns below and stays pale on top" % [station, kind], l.crust > l.toast + 0.3, [l.toast, l.crust])
	g.test_fire = -1.0
	l.clear()
	on.clean(station)


func _fat(station: String) -> float:
	match station:
		"pan", "plate":
			var i: Skillet = on.fry.irons[on.iron(station).id]
			return i.fat() + float(i.due.get("dihn", 0.0))
		"dry":
			return float(on.soups.brews[on.pot().id].parts.get("dihn", 0.0))
	return 0.0


## everything its paints have been told, and its shape
static func look(it: Item) -> Dictionary:
	var out := {}
	var of: Array[Node] = it.find_children("*", "GeometryInstance3D", true, false)
	for i in of.size():
		var g := of[i] as GeometryInstance3D
		out["%d.size" % i] = g.scale
		out["%d.there" % i] = float(g.visible)
		if g is MeshInstance3D and g.mesh:
			out["%d.shape" % i] = g.mesh.get_aabb().size * 20.0
		for layer in 2:                                       # the second one is what loose pieces wear over their paint
			var m := (g.material_overlay if layer else g.material_override) as ShaderMaterial
			if m and m.shader:
				for u: Dictionary in m.shader.get_shader_uniform_list():
					if not u.name in NOT:
						out["%d.%s%s" % [i, "over " if layer else "", u.name]] = m.get_shader_parameter(u.name)
	if it is Food:
		out.worn = (it as Food).worn
		out.chips = (it as Food).shrunk
	if it is Limb:                                            # its crust is a picture
		out.crust = (it as Limb).crust.brown.duplicate()
	return out


## how far two looks are apart, and in what
static func _off(a: Dictionary, b: Dictionary) -> Array:
	var most := 0.0
	var which := ""
	for n: String in b:
		var d := _far(a.get(n), b[n])
		if d > most:
			most = d
			which = n
	return [most, which]


static func _far(a: Variant, b: Variant) -> float:
	if a == null:
		a = 0.0 if b is float else Vector3.ZERO if b is Vector3 else Vector4.ZERO if b is Vector4 else Color(0, 0, 0, 0) if b is Color else null
	if b == null or a == null or typeof(a) != typeof(b):
		return 0.0
	if b is float or b is int:
		return absf(float(a) - float(b))
	if b is Vector2 or b is Vector3 or b is Vector4:
		return (b - a).length()
	if b is Color:
		return Vector4(a.r - b.r, a.g - b.g, a.b - b.b, a.a - b.a).length()
	if b is PackedFloat32Array and b.size() == a.size():
		var s := 0.0
		for i in b.size():
			s = maxf(s, absf(b[i] - a[i]))
		return s
	return 0.0
