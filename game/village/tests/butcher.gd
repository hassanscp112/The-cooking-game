extends Node3D
## Does what hangs in the butcher's shop give way to somebody, and come to rest again? Does the mouse notice?
##   godot --headless --fixed-fps 60 res://village/tests/butcher.tscn

var _paint := ShaderMaterial.new()                           # as the village has one
var bad := 0


func says(what: String, good: bool, more: Variant = "") -> void:
	bad += int(not good)
	print("%s %s  %s" % ["ok  " if good else "BAD ", what, more])


func _ready() -> void:
	_paint.shader = preload("res://village/village.gdshader")
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 2)
	add_child(cam)
	cam.make_current()
	var b: Node3D = load("res://village/butcher/butcher.gd").new()
	add_child(b)
	b._sheep.material_override = _paint
	Night.people = PackedVector4Array()
	await _for(3.0)
	says("29 or more hang there", b._hooks.size() >= 30, b._hooks.size())
	says("in a still room next to nothing moves", _most(b) < 0.06, _most(b))
	says("the mouse's tail is out", absf(b._out[b._hooks.size() - 1].x) < 0.01)
	# along the quarters in the cold room, as close as the stone channel lets a cook come
	var far := 0.0
	var through := 0.0
	for i in 150:
		var at := Vector3(lerpf(4.3, -1.0, i / 149.0), 0.0, -3.3)
		Night.people = PackedVector4Array([Vector4(at.x, at.y, at.z, 1.7)])
		await get_tree().process_frame
		far = maxf(far, _most(b))
		for k in b._hooks.size() - 1:
			var h: Vector3 = b._hooks[k]
			var l: float = b._long[k]
			if h.y - l < 1.6:
				var q := Vector2(h.x + sin(b._out[k].x) * l * 0.7 - at.x, h.z + sin(b._out[k].y) * l * 0.7 - at.z)
				through = maxf(through, 0.27 - q.length())
	says("they sway when a cook hurries past", far > 0.08, far)
	says("and never hang in the middle of one", through < 0.06, through)
	Night.people = PackedVector4Array()
	await _for(2.0)
	says("they go on swinging a while", _most(b) > 0.03, _most(b))
	await _for(12.0)
	says("and come to rest", _most(b) < 0.06, _most(b))
	Night.people = PackedVector4Array([Vector4(3.6, 0, 0.9, 1.7)])
	await _for(0.6)
	says("the mouse pulls its tail in", b._out[b._hooks.size() - 1].x > 0.15, b._out[b._hooks.size() - 1].x)
	var t := Time.get_ticks_usec()
	for i in 200:
		b._process(1.0 / 60.0)
	says("it costs little", (Time.get_ticks_usec() - t) / 200.0 < 400.0, "%.0f us a picture" % ((Time.get_ticks_usec() - t) / 200.0))
	print("%d BAD" % bad if bad else "all good")
	get_tree().quit()


func _most(b: Node3D) -> float:
	var m := 0.0
	for i in b._hooks.size() - 1:
		m = maxf(m, Vector2(b._out[i].x, b._out[i].y).length())
	return m


func _for(secs: float) -> void:
	for i in int(secs * 60.0):
		await get_tree().process_frame
