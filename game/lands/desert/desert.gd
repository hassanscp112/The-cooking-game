extends Node3D
## What only the desert has: the colours of its layers, the wet place round the spring.

var land: Land


func _init(l: Land) -> void:
	land = l


func _ready() -> void:
	for k: String in ["rock", "low", "tower"]:
		land.mat(k).set_shader_parameter("beds", load(land.path("beds.png")))
	var pool: Vector3 = land.spots.get("pool", Vector3.ZERO)
	if pool != Vector3.ZERO:
		land.mat("near").set_shader_parameter("damp", Vector4(pool.x, pool.z, 9.5, 1.0))
		land.mat("rock").set_shader_parameter("seep", Vector4(pool.z, 15.0, 7.0, 1.0))
