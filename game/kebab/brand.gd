class_name Brand
extends Item
## A stick out of the camp fire. In your hand it burns at its end and lights the coals. Put it down, and it goes out and is back in the fire.

const TIP := Vector3(0, 0.006, -0.265)
var _flame := MeshInstance3D.new()
var _alone := 0.0


## how it lies in the camp fire: its end in the flames, the other one out over the stones, towards the cart
static func in_fire() -> Transform3D:
	var out := Vector3(0.62, 0, -0.78).normalized()
	var way := (Vector3(0, -0.20, 0) - out * 0.98).normalized()
	return Transform3D(Basis.looking_at(way, Vector3.UP), Clearing.FIRE + out * 0.47 + Vector3.UP * 0.235)


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_flame.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://look/flame.gdshader")
	m.set_shader_parameter("grit", preload("res://assets/scans/stone.png"))
	m.set_shader_parameter("dots", Vector2(13, 17))
	_flame.material_override = m
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.top_level = true
	_flame.visible = false
	add_child(_flame)


func burns() -> bool:
	return not holders.is_empty()


func _process(dt: float) -> void:
	_flame.visible = burns()
	if burns():
		_alone = 0.0
		var t := drawn() * TIP
		_flame.global_transform = Transform3D(Basis.from_scale(Vector3(0.085, 0.125, 0.085)), t - Vector3.UP * 0.028)
		Sfx.hold("brand%d" % id, "fire", t, 0.10)
	elif not shelved:
		_alone += dt
		if _alone > 1.6:
			shelve(true)
			global_transform = home
			Sfx.play("puff", home.origin, 0.3)
	elif global_transform != home:
		global_transform = home
