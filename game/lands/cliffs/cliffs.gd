extends Node3D
## What only the cliffs have.

var land: Land
var sea: Sea


func _init(of: Land) -> void:
	land = of
	name = "own"
	sea = Sea.new(land)


func _ready() -> void:
	add_child(sea)
	var m := land.mat("cliff")
	m.set_shader_parameter("beds", load(land.path("beds.png")))
	sea.feed(m)
