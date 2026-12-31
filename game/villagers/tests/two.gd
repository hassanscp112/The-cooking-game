extends Node
## One of the two players in the check two.sh: OUT_FILE host | friend. Writes down twice a second where everybody of the village is and what time it is.

var main := Main.new()
var book: FileAccess


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	book = FileAccess.open(a[0], FileAccess.WRITE)
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.5).timeout
	(main.kitchen.get_node("Guests") as Guests).crowd.on = false
	if a[1] == "host":
		main.start()
		(main.kitchen.get_node("Day") as Day).set_to(float(OS.get_environment("HOUR")) if OS.has_environment("HOUR") else 10.0, 2)
	else:
		await get_tree().create_timer(6.0).timeout                      # until then its own clock runs, a different day
		main.go("127.0.0.1")
	(main.kitchen.get_node("Day") as Day).running = true
	await get_tree().create_timer(0.5).timeout
	main.kitchen.my_cook().place = Vector2(100.0, 37.0)                  # among them: from far away they only change their place once a second
	var ended := 44.0 if a[1] == "host" else 34.0
	ended += float(OS.get_environment("MORE"))                           # seconds
	while ended > 0.0:
		await get_tree().create_timer(0.5).timeout
		ended -= 0.5
		for v in Villager.everybody:
			book.store_line("%d %.4f %s %.2f %.2f %d %d" % [Day.number, Day.hour, v.kind, v.spot.x, v.spot.z, int(v is Neighbour and (v as Neighbour).inside), main.kitchen.cooks.size()])
		book.flush()
	get_tree().quit()
