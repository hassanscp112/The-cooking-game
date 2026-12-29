extends Node3D
## What only the snow land has: falling snow, and later more

var land: Land


func _init(of: Land) -> void:
	land = of
	name = "own"


func hour(_now: Dictionary) -> void:
	pass
