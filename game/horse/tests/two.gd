extends "res://travelers/tests/two.gd"
## One of the players in the check horse/tests/two.sh: the first traveler comes with a horse, a friend feeds ours.
## Writes down where both horses are and how they feel.

var s: Stable
var online := 0.0
var fed := false


func _process(dt: float) -> void:
	super(dt)
	if main.kitchen == null:
		return
	if s == null:
		s = main.kitchen.get_node("Stable")
		s.next_look = "dun"
	online += dt / QUICK if Net.online else 0.0
	if not fed and online > 2.0 and "feeds" in OS.get_cmdline_user_args():
		fed = true
		for it in main.kitchen.items:
			if it.kind == "carrot":
				main.kitchen.grab(main.kitchen.my_cook().hands[0], it, Transform3D())
				get_tree().create_timer(1.5).timeout.connect(func() -> void: s.offer(s.ours, it))
				break
	if not book.is_open() or now_ == next:
		return
	now_ = next
	var carrots := main.kitchen.items.filter(func(i: Item) -> bool: return i.kind == "carrot" and i.id < 1000).size()
	book.store_line("%d ours %s %.3f %.3f %.3f carrots%d - -" % [next, s.ours.feels(), s.ours.position.x, s.ours.position.z, s.ours.yaw, carrots])
	if s.visit:
		book.store_line("%d theirs %s %.3f %.3f %.3f %s %d -" % [next, s.visit.stage, s.visit.horse.position.x, s.visit.horse.position.z, s.visit.horse.yaw, s.visit.look, int(s.visit.rope.held.is_valid())])


var now_ := 0
