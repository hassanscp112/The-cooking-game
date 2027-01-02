class_name Glaze
extends Node
## A brush goes over any meat, wherever it lies: on the grate, on a board, on a plate, on its animal over the fire. What is on the brush stays on the
## side it went over, one sees it there, and it counts when somebody eats it (Morsels.soak). A child of the grill. The hand: input/jobs/grill_brush.gd
##
## The skin of a part of an animal has places of its own for that (RoastCrust.moisten), everything else, and what a knife uncovered, has six sides
## (Food.set_glaze). Dry things that were strewn or rubbed on are the business of Dusting.

const LAYS := 0.030              # millilitres on a square centimetre: nothing of the meat is seen under it any more
const TELL := 0.10               # seconds between two bundles for the friends

var kitchen: Kitchen
var dips := Dips.new()
var _strokes := []
var _since := 0.0


static func at(k: Kitchen) -> Glaze:
	var g := k.get_node_or_null("Grill")
	return g.glaze if g else null


func _ready() -> void:
	dips.name = "Dips"
	dips.kitchen = kitchen
	add_child(dips)


## can one brush something on to this?
static func takes(it: Item) -> bool:
	var o := it as Food
	if o == null or o.lump == null or o.shelved or o.dice or o is Carp or not Larder.line(o.kind).risky:
		return false
	return o.inside == null or Frying.fries(o.inside) or not o.afloat


func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


## One stroke, in the food's own space: from where to where, and which way the meat looks there
func stroke(tool: SauceTool, o: Food, from: Vector3, to: Vector3, way: Vector3) -> void:
	var ml := minf(tool.ml, float(tool.card.coat) * 2.0 * float(tool.card.wide) * maxf(from.distance_to(to), 0.004) * 1000.0)
	_now(tool, o, from, to, way, ml)
	if _friends():
		_strokes.append([tool.id, o.id, from, to, way, ml])


func _now(tool: SauceTool, o: Food, from: Vector3, to: Vector3, way: Vector3, ml: float) -> void:
	if ml <= 0.0:
		return
	var hue := tool.hue
	var what := tool.give(ml)
	var b := body(what)
	if o is Limb and not _on_cut(o as Limb, way):
		var l := o as Limb
		var back := Transform3D(l.form, -(l.form * l.mid)).affine_inverse()
		for s: float in [0.25, 0.75]:
			l.crust.moisten(l.net, back * from.lerp(to, s), float(tool.card.wide), ml * 0.5, hue, b.x, b.y)
		l.crust.show()
	else:
		lies(o, way, ml * b.x, Color(hue, clampf(b.y * 2.5, 0.0, 1.0)))
	o.set_meta("sweet", maxf(float(o.get_meta("sweet", 0.0)), b.y))      # sweet things are sooner brown, and sooner black
	if kitchen.host():
		Morsels.at(kitchen).soak(o, what)


## [how much of it stays where it is, 0 to 1, how sweet it is]
static func body(what: Dictionary) -> Vector2:
	var all := 0.001
	var stays := 0.0
	var sweet := 0.0
	for k: String in what:
		if k.begins_with("~"):
			continue
		var kind: Dictionary = Brew.KINDS.get(k, {})
		all += what[k]
		stays += what[k] * smoothstep(0.2, 0.7, float(kind.get("thick", 0.0))) * (1.0 - float(kind.get("fat", 0.0)))
		sweet += what[k] * clampf(float(Larder.line(k).tastes.get("sweet", 0.0)) / 25.0, 0.0, 1.0)
	return Vector2(stays, sweet) / all


## so many millilitres stay on the side that looks this way
static func lies(o: Food, way: Vector3, ml: float, hue: Color) -> void:
	var half: Vector3 = o.box()[0]
	var turn: Basis = o.glazed[2] if o.glazed else o.form.transposed() * (o.box()[1] as Basis)
	var n := (o.form.transposed() * way).normalized() * turn
	var thick := PackedFloat32Array(o.glazed[1]) if o.glazed else PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var all := 0.0
	for i in 3:
		var w := n[i] * n[i]
		var j := i if n[i] > 0.0 else i + 3
		var size := 4.0 * half[(i + 1) % 3] * half[(i + 2) % 3] * 10000.0
		thick[j] = minf(1.0, thick[j] + w * ml / (size * LAYS))
		all += thick[j]
	var was: Color = o.glazed[0] if o.glazed else hue
	o.set_glaze(thick, was.lerp(hue, clampf(ml / (ml + 4.0), 0.0, 1.0)))


static func _on_cut(l: Limb, way: Vector3) -> bool:
	l._find_sides()
	var n := l.form.transposed() * way
	return l._sides.values().any(func(s: Array) -> bool: return (s[1] as Vector3).dot(n) > 0.97)


func _process(dt: float) -> void:
	_since += dt
	if _since > TELL:
		_since = 0.0
		if _strokes and _friends():
			_say.rpc(_strokes.slice(0, 40))
		_strokes = _strokes.slice(40)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say(all: Array) -> void:
	if not kitchen.cooks.has(multiplayer.get_remote_sender_id()) or all.size() > 40:
		return
	for s: Variant in all:
		if not (s is Array and s.size() == 6 and s[0] is int and s[1] is int and s[2] is Vector3 and s[3] is Vector3 and s[4] is Vector3 and s[5] is float):
			return
		if not (s[2].is_finite() and s[3].is_finite() and s[4].is_finite() and is_finite(s[5])):
			return
		var t := kitchen.thing(s[0]) as SauceTool
		var o := kitchen.thing(s[1]) as Food
		if t and o and o.lump:
			_now(t, o, s[2], s[3], s[4], clampf(s[5], 0.0, 60.0))


## for a friend who comes late. What is on the skin of a part of an animal comes with its crust, see LimbCare.pack()
func pack() -> Dictionary:
	var out := {}
	for it in kitchen.items:
		if it is Food and (it as Food).glazed:
			out[it.id] = (it as Food).glazed.duplicate()
	return out


func unpack(w: Dictionary) -> void:
	for id: Variant in w:
		var o := kitchen.thing(id) as Food
		if o and w[id] is Array and w[id].size() == 4 and w[id][0] is Color and w[id][1] is PackedFloat32Array and w[id][1].size() == 6 and w[id][2] is Basis:
			o.glazed = w[id].duplicate()
			o._show_glaze()
