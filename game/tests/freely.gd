extends "res://tests/run.gd"
## "I want to be able to make any meal that I want without actually making you make the recipe beforehand": anything with anything.

var l: Liquids
var g: Grains
var on: OnStation


func _ready() -> void:
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	l = k.get_node("Liquids")
	g = k.get_node("Grains")
	on = OnStation.new(k)
	k.get_node("Guests").coming = false
	await wait(0.6)
	var words := OS.get_cmdline_user_args()
	if "vessels" in words:
		_vessels()
	if "held" in words:
		await _held()
	if "matrix" in words:
		await _matrix()
	get_tree().quit()


func _vessels() -> void:
	var seen := {}
	for it in k.items:
		if seen.has(it.kind):
			continue
		seen[it.kind] = true
		var h := Hollow.of(it)
		var i := Grains.inside(it)
		if it.is_vessel() or h or i or it.card.get("tray", false):
			print("VESSEL %-16s id %-6d vessel %-5s hollow %6.0f grains %6.0f bed %-5s pan %-5s two %-5s round %.3f tray %s" % [it.kind, it.id, it.is_vessel(), h.room if h else 0.0, g.room(it) if i else 0.0, k.get_node("Mortars").beds.has(it.id), on.fry.pans.has(it.id), it.card.has("two"), it.round_part(), it.card.has("tray")])
	var s := ""
	for kind: String in seen:
		s += kind + " "
	print("KINDS ", s)


const MATTER := ["soup", "rice", "mash", "pieces", "noodles", "egg", "dough", "cooked_rice"]


func _hold(it: Item) -> void:
	var f := k.flat
	for h in k.my_cook().hands:
		if h.held:
			k.release(h)
	k.grab(f.hand(), it, it.easy_grip(f.hand().side, Vector3(0, 0.05, 0), Vector3.BACK))


func _ask(held: Item, v: Item) -> String:
	var f := k.flat
	var c := k.my_cook()
	var p := v.global_position
	c.place = Vector2(p.x, p.z - 0.75) if p.z < 0.9 else Vector2(p.x, p.z + 0.75)
	await get_tree().process_frame
	await get_tree().process_frame
	f.state = f.get("OUT") if false else f.state
	f._job = null
	var y := p.y + 0.02
	if v.is_vessel():
		y = k.rim_of(v) - 0.03
	f._meant = {collider = v, position = Vector3(p.x, y, p.z), normal = Vector3.UP, rid = v.get_rid()}
	f._see_at()
	f._meant = {}
	return "%s%s" % [f.job, (" > " + f.over.kind) if f.over and is_instance_valid(f.over) and f.over != v else ""]


func _clear(v: Item) -> void:
	if l.brews.has(v.id):
		l.brews[v.id] = Brew.new()
	if g.lots.has(v.id):
		g.lots[v.id].clear()
	var m: Mash = k.get_node("Mortars").beds.get(v.id)
	if m:
		m.clear() if m.has_method("clear") else null


func _fill(v: Item, what: String) -> bool:
	match what:
		"soup":
			if Hollow.of(v) == null:
				return false
			l.fill(v, {broth = Hollow.of(v).room * 0.5}, 50.0)
		"rice":
			if Grains.inside(v).is_empty():
				return false
			g.give(v, Lot.handful({rice = minf(200.0, g.room(v) * 0.4)}), Vector2.ZERO, 0.05)
		_:
			return false
	return true


func _matrix() -> void:
	var targets := ["pot", "cauldron", "wide_pot", "frypan", "iron_plate", "roast_pan", "sauce_pot", "bowl", "noodle_bowl", "plate", "flat_plate", "mixing_bowl", "stone_mortar", "trough", "wash_bowl", "filling_bowl", "basin", "big_tray", "rib_dish", "glass", "board", "tray", "flatbread", "dough"]
	var vs: Array[Item] = []
	for t: String in targets:
		if thing(t):
			vs.append(thing(t))
		else:
			print("no ", t)
	for what: String in ["soup", "rice"]:
		for a in vs:
			if a.card.has("hangs") or a.card.has("fixed"):
				continue
			_clear(a)
			if not _fill(a, what):
				continue
			await wait(0.3)
			_hold(a)
			await wait(0.3)
			var s := ""
			for b in vs:
				if a == b:
					continue
				s += "%s: %s | " % [b.kind, await _ask(a, b)]
			print("FULL OF %s: %s -> %s" % [what, a.kind, s])
			k.release(k.flat.hand())
			_clear(a)
			a.settle()
			k.go_home(a)
			await wait(0.2)


func _make(kind: String, how := "whole") -> Item:
	return on.pieces(kind, how, 1)[0]


## what one can do with this in the hand, over each of these
func _held() -> void:
	var spots := ["pot", "wide_pot", "frypan", "iron_plate", "roast_pan", "bowl", "noodle_bowl", "plate", "flat_plate", "mixing_bowl", "stone_mortar", "trough", "filling_bowl", "basin", "big_tray", "rib_dish", "board", "serving_board", "tray", "flatbread", "dough", "roll_board", "grate"]
	var vs: Array[Item] = []
	for t: String in spots:
		if thing(t):
			vs.append(thing(t))
	for what: String in ["tomato", "meat:sliced", "spinach", "egg", "dough", "noodles", "flatbread", "melting_cheese", "parsley", "mixing_spoon", "stone_pestle", "ladle", "pan_turner", "pin", "falafel_mould", "salt_cellar", "flour_scoop", "knife", "noodle_sticks", "skewer", "lid", ""]:
		var it: Item = null
		if what:
			var n := what.get_slice(":", 0)
			it = thing(n) if not Cards.all[n].get("food", false) or n in ["dough", "egg", "flatbread"] else _make(n, what.get_slice(":", 1) if ":" in what else "whole")
			if it == null:
				print("no ", what)
				continue
			_hold(it)
			await wait(0.3)
			if k.flat.hand().held != it:
				print("HOLDS NOT ", what)
				continue
		var s := ""
		for v in vs:
			if v == it:
				continue
			s += "%s: %s | " % [v.kind, await _ask(it, v)]
		print("WITH %s -> %s" % [what if what else "nothing", s])
		if it:
			k.release(k.flat.hand())
			if it.card.get("food", false) and not it.shelved and it.id > 100000:
				k.vanish(it, false)
			else:
				k.go_home(it)
			await wait(0.2)
