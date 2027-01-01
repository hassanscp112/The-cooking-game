extends Node
## The words in the pot on the way to a journey: godot --headless --fixed-fps 60 res://journey/tests/words.tscn
## With a folder as argument, and a screen, it leaves a picture there
var main := Main.new()
var bad := 0

func _ready() -> void:
	main.lively = true
	main.hasty = true
	Settings.keep = false
	Saved.dir = "user://words_%d/" % OS.get_process_id()
	add_child(main)
	await _wait(1.5)
	var t := main.title
	await _choose("COOK")
	_check("a journey, or the endless one", t.words == (["JOURNEY", "ENDLESS", "BACK"] as Array[String]))
	var to := OS.get_cmdline_user_args()
	if to:
		await _wait(1.0)
		main.view.view.get_texture().get_image().save_png(to[0] + "/words.png")
	await _choose("ENDLESS")
	_check("the endless one: an empty cart or a full one", t.words == (["EMPTY CART", "FULL CART", "BACK"] as Array[String]))
	await _choose("BACK")
	_check("one step back", t.words.has("ENDLESS"))
	await _choose("BACK")
	_check("and one more", t.words.has("COOK"))
	await _choose("COOK")
	await _choose("JOURNEY")
	_check("a journey: an empty cart or a full one", t.words == (["EMPTY CART", "FULL CART", "BACK"] as Array[String]))
	await _choose("BACK")
	_check("one step back", t.words.has("JOURNEY"))
	await _choose("JOURNEY")
	await _choose("EMPTY CART")
	_check("does somebody have to show you how to cook?", t.words == (["TEACH ME", "I CAN COOK", "BACK"] as Array[String]) and main.hud._asks != "")
	await _choose("BACK")
	_check("one step back, and the question is gone", t.words.has("EMPTY CART") and main.hud._asks == "")
	await _choose("EMPTY CART")
	main.menu.choose("TEACH ME")
	await _wait(3.0)
	_check("somebody does, and waits until the camp stands", Settings.now.guide and Steps.busy() and Guide.at(main.kitchen).sheet.is_empty())
	var j := main.kitchen.get_node("Journey") as Journey
	_check("a journey", main.cooking and Journey.on and not Journey.warm() and j.kitchen_cart.stage == KitchenComes.NONE)
	main.to_front()
	await _wait(1.5)
	await _choose("COOK")
	_check("it can go on", t.words.has("GO ON"))
	main.menu.choose("GO ON")
	await _wait(3.0)
	_check("and is still one", Journey.on)
	main.to_front()
	await _wait(1.5)
	await _choose("COOK")
	await _choose("NEW CART")
	await _choose("ENDLESS")
	await _choose("EMPTY CART")
	main.menu.choose("I CAN COOK")
	await _wait(3.0)
	_check("nobody shows anything", not Settings.now.guide and Guide.at(main.kitchen).sheet.is_empty())
	_check("the endless one is none", main.cooking and not Journey.on and not (main.kitchen.get_node("Evening") as Evening).gifts.everything)
	_check("the journey is laid aside", Saved.old().size() == 1)
	main.to_front()
	await _wait(1.5)
	await _choose("COOK")
	await _choose("NEW CART")
	await _choose("JOURNEY")
	await _choose("FULL CART")
	main.menu.choose("I CAN COOK")
	await _wait(3.0)
	_check("a journey with both carts", main.cooking and Journey.on and Journey.warm() and j.kitchen_cart.stage == KitchenComes.DONE and j.roof == Journey.DONE)
	var e := main.kitchen.get_node("Evening") as Evening
	_check("nobody brings the kitchen a second time, all small kits are there, and the rest is still to be found", "kitchen" in e.gifts.owned and Kits.ids().all(func(id: String) -> bool: return id in e.gifts.owned) and "cushions" not in e.gifts.owned and not e.gifts.everything)
	if to:
		await _wait(6.0)
		main.view.view.get_texture().get_image().save_png(to[0] + "/both.png")
	main.to_front()
	await _wait(1.5)
	await _choose("COOK")
	main.menu.choose("GO ON")
	await _wait(3.0)
	_check("and it goes on like that", Journey.on and j.kitchen_cart.stage == KitchenComes.DONE and e.gifts.owned.count("kitchen") == 1)
	print("%d wrong" % bad)
	get_tree().quit(bad)


func _choose(w: String) -> void:
	main.menu.choose(w)
	await _wait(1.3)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(what: String, ok: bool) -> void:
	bad += int(not ok)
	print("%s   %s %s" % ["fine" if ok else "WRONG", what, "" if ok else str(main.title.words)])
