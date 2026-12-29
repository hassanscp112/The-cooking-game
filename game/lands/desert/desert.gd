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
		land.mat("pool").set_shader_parameter("wall", pool.x + 7.5)
	land.mat("near").set_shader_parameter("hollow", Vector3(137.0, -60.0, 30.0))
	if RenderingServer.get_video_adapter_name().containsn("llvmpipe"):
		land.mat("near").set_shader_parameter("by_hand", true)


func hour(_now: Dictionary) -> void:
	_lines.call_deferred()                                    # the land sets its own first


## low waves of sand far off are no lines
func _lines() -> void:
	if land.ink:
		land.ink.set_shader_parameter("fade_start", 16.0)
		land.ink.set_shader_parameter("fade_end", 44.0)
		land.ink.set_shader_parameter("normal_edge_range", Vector2(0.95, 1.25))      # the dune's edge is soft, only broken stone has a sharp one
