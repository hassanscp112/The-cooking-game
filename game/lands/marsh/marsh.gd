extends Node3D
## What only the reed marsh has: its own water in the mirror, and the gusts that run over the reeds.
##   land.own.wind = 0.6; land.show_hour(17.0)

var land: Land
var wind := 0.6


func _init(of: Land) -> void:
	land = of
	name = "own"
	var mere: ShaderMaterial = land.mat("mere")
	mere.set_shader_parameter("mere", load(land.path("mere.png")))
	land.glass.waters.append(mere)
	var s := Vector4(1024, 1024, 1024, 1024)
	land.mat("edge").set_shader_parameter("boxes", [Vector4(576.5, 768.5, 223, 127) / s, Vector4(800.5, 768.5, 223, 127) / s, Vector4(576.5, 896.5, 223, 127) / s])


func hour(_now: Dictionary) -> void:
	for m in land._all:
		m.set_shader_parameter("wind_much", wind)
