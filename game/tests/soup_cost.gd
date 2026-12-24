extends Node
## What the liquids cost a frame, in milliseconds of script, while somebody cooks.
##   godot res://tests/soup_cost.tscn -- [table|stir|pot|away|pile] [frames] [pictures a second]
## pile: sixty real pieces thrown into the pot within a second, then they swim.
## table: the practice run at the table. stir: stirring the big pot. pot: standing at it. away: looking into the wood.

var main: Main
var liquids: Liquids
var _n := 0
var _sum := 0.0
var _top: Array[float] = []
var _t := 0.0
var what := "table"
var many := 240
var _ticks := 0.0


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	what = a[0] if a.size() > 0 else what
	many = int(a[1]) if a.size() > 1 else many
	RenderingServer.render_loop_enabled = false              # only the script counts here
	Engine.max_fps = int(a[2]) if a.size() > 2 else 60
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.5).timeout
	main.practising = true
	main.start()
	OnTable.soup(main.kitchen)
	liquids = main.kitchen.get_node("Liquids")
	liquids.set_process(false)
	var c := main.kitchen.my_cook()
	match what:
		"table":
			var p := Practice.new()
			p.kitchen = main.kitchen
			p.left = 999.0
			main.add_child(p)
		"pot", "stir":
			c.place = Vector2(0, 3.0)
			var pot := liquids._vessels.filter(func(v: Item) -> bool: return v.kind == "cauldron")
			var to: Vector3 = pot[0].global_position
			c.yaw = atan2(-to.x, 3.0 - to.z)
			c.pitch = -0.7
		"pile":
			_pile()
		"away":
			c.pitch = 0.1
			c.yaw += PI * 0.5


func _process(dt: float) -> void:
	if liquids == null:
		return
	_t += dt
	if what == "stir":
		var pot: Item = null
		for v in liquids._vessels:
			if v.kind == "cauldron":
				pot = v
		var top := liquids.top_of(pot)
		var p := Vector2.from_angle(_t * 4.0) * 0.5
		top.flow.push(p, Vector2(-p.y, p.x) * 4.0, dt)
	var a := Time.get_ticks_usec()
	liquids._process(dt)
	var ms := (Time.get_ticks_usec() - a) * 0.001
	if _t < 4.0:
		return
	_ticks += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_n += 1
	_sum += ms
	_top.append(ms)
	if _n >= many:
		_top.sort()
		print("COST %s: %.2f ms on average, half of the frames under %.2f, one in twenty over %.2f, at %d fps" % [what, _sum / _n, _top[_n / 2], _top[_n * 19 / 20], roundi(_n / (_t - 4.0))])
		print("   one physics tick, everything in it: %.2f ms" % (_ticks / _n))
		get_tree().quit()


func _pile() -> void:
	var k := main.kitchen
	var pot: Item = null
	var heap: Array[Food] = []
	for it in k.items.duplicate():
		if it.kind == "pot":
			pot = it
		elif it is Food and it.kind in ["carrot", "onion"] and heap.size() < 60:
			var axis := Vector3.UP if Foods.ALL[it.kind].axis == 1 else Vector3.BACK
			var s: Vector2 = it.lump.along(axis)
			heap.append(it)
			for i in range(1, 20):
				var pc: Food = k.get_node("Cuts")._split(it, axis, lerpf(s.x, s.y, i / 20.0), k.new_id(), true, k.me())
				if pc:
					heap.append(pc)
	print("   %d pieces" % heap.size())
	for i in heap.size():
		heap[i].global_position = pot.global_position + Vector3(0.06 * cos(i * 2.4), 0.30, 0.06 * sin(i * 2.4))
		heap[i].linear_velocity = Vector3.ZERO
		if i % 2 == 1:
			await get_tree().create_timer(0.025).timeout
