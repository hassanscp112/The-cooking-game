extends "res://tests/soup_play.gd"
## The pot over the fire from every side and however it was hung there. On a journey hands bring it, so its handle may lie any way round:
##   ... res://tests/pot_sides.tscn -- OUT "newcart journey; ...; pot 45; side 90; watch; down; circle 2 2; up; said x"
## pot DEGREES (hangs it so), side DEGREES [FAR] (stands there, 0 is the cart's side, and looks into it),
## watch / said NAME: how far the thing in the hand was from the middle of the pot, how much soup was lost, whether an arm lay across the pot

var _w := {}


func _process(dt: float) -> void:
	super(dt)
	if _w.is_empty():
		return
	var k := main.kitchen
	var pot: Item = k.of("cauldron")[0]
	var c := k.my_cook()
	var h := k.flat.hand()
	var mid := pot.global_position
	if h.held:
		var p := h.held.global_position - mid
		_w.far = maxf(_w.far, Vector2(p.x, p.z).length())
		_w.high = maxf(_w.high, p.y)
		_w.job = k.flat.job
	for o in c.hands:                                          # the sleeve over the soup: so much of it lies above the opening
		var a: Vector3 = o.shown.origin
		var b: Vector3 = a.lerp(c.head + Vector3.DOWN * 0.3 + c.facing().x * 0.2 * o.side, 0.8)
		var over := 0
		for i in 30:
			var q := a.lerp(b, i / 29.0) - mid
			over += int(Vector2(q.x, q.z).length() < 0.24 and q.y > 0.2)
		_w["arm%d" % o.number] = maxi(_w["arm%d" % o.number], over)
	_w.left = k.flat._l_does


func _all() -> float:
	var l: Liquids = main.kitchen.get_node("Liquids")
	var s := 0.0
	for id: int in l.brews:
		if main.kitchen.thing(id).kind in ["cauldron", "bucket", "ladle", "bowl"]:
			s += l.brews[id].amount()
	return s


func _do(c: String) -> void:
	var w := c.split(" ", false)
	match w[0] if w else "":
		"pot":
			(main.kitchen.of("cauldron")[0] as Hung).hang("chain", deg_to_rad(float(w[1])))
			await get_tree().create_timer(0.4).timeout
		"side":
			var a := deg_to_rad(float(w[1]))
			var far := float(w[2]) if w.size() > 2 else 0.88
			var me := main.kitchen.my_cook()
			me.place = Vector2(Clearing.FIRE.x + sin(a) * far, Clearing.FIRE.z + cos(a) * far)
			me.yaw = a
			main.kitchen.flat.look = Vector2.ZERO
			await get_tree().create_timer(0.3).timeout
			await super._do("on cauldron 0.3 0 0.30 0")
		"watch":
			_w = {far = 0.0, high = -9.0, arm0 = 0, arm1 = 0, job = "", left = "", was = _all()}
		"said":
			var l: Liquids = main.kitchen.get_node("Liquids")
			var h := main.kitchen.flat.hand().held
			print("SAID %s job %s far %.2f high %.2f arms over %d %d left %s lost %.0f pot %.0f held %s %.0f" % [w[1], _w.job, _w.far, _w.high, _w.arm0, _w.arm1, _w.left, _w.was - _all(), l.brews[main.kitchen.of("cauldron")[0].id].amount(), h.kind if h else "-", l.brews[h.id].amount() if h and l.brews.has(h.id) else 0.0])
			_w = {}
		_:
			await super._do(c)
