extends Node
## A cart that has no frying pan yet: the pan comes in the middle of a running game, with all that belongs to it, and can go again
## with food in it. Needs the kitchen that can take pieces in and out (orders and upgrades).   godot --headless res://tests/pan_comes.tscn

var main: Node = load("res://main.tscn").instantiate()
var bad := 0


func check(what: String, ok: bool, more: Variant = "") -> void:
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func ours(k: Kitchen) -> Array:
	return k.items.filter(func(o: Item) -> bool: return o.id >= PanStore.FIRST and o.id <= PanStore.LAST).map(func(o: Item) -> String: return "%d %s" % [o.id, o.kind])


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.3)
	main.start()
	await wait(1.0)
	var k: Kitchen = main.kitchen
	if not k.has_method("drop_part"):
		print("this kitchen can't do it yet")
		get_tree().quit()
		return
	var first := ours(k)
	check("pan, turner, maker, an egg, a lump of butter", first.size() == 5, first)
	InPan.dinner(k)
	k.get_node("Liquids").fill(InPan.pan(k), {oil = 20.0}, 20.0)
	await wait(1.5)
	var in_it: Tumble = k.get_node("Frying").pans[InPan.pan(k).id]
	check("there is food in it", in_it.bits.size() > 3, in_it.bits.size())
	k.call("drop_part", "Frying")
	await wait(1.5)
	check("the pan is gone with everything that belongs to it", ours(k).is_empty() and k.get_node_or_null("Frying") == null, ours(k))
	check("nobody waits for a pan that isn't there", k.items.all(func(o: Item) -> bool: return not (o.inside is Item) or is_instance_valid(o.inside) and o.inside in k.items) and k.items.all(func(o: Item) -> bool: return not o.afloat or o.inside != null))
	k.call("bring_part", "Frying")
	await wait(1.5)
	check("somebody brings it: all of it is there again", ours(k) == first, ours(k))
	var fry: Frying = k.get_node("Frying")
	var pan := InPan.pan(k)
	check("it stands on its coals and gets warm", absf(pan.global_position.y - Places.on_counter("pan").origin.y - PanCoals.TALL) < 0.01 and fry.irons[pan.id].fire > 0.5, fry.irons[pan.id].fire)
	k.get_node("Liquids").fill(pan, {oil = 20.0}, 20.0)
	InPan.dinner(k)
	await wait(6.0)
	check("and one can fry in it", fry.pans[pan.id].bits.size() > 3 and fry.irons[pan.id].heat > 0.2 and fry.irons[pan.id].fat() > 10.0, "%d %.2f %.1f" % [fry.pans[pan.id].bits.size(), fry.irons[pan.id].heat, fry.irons[pan.id].fat()])
	print("%d wrong" % bad)
	get_tree().quit(bad)
