extends Node3D
## a piece of the kitchen only for tests: it brings a table, something on it and a place nobody walks

var kitchen: Kitchen
var kept_from := 0


func _ready() -> void:
	kitchen.bring_table("back_left")
	kitchen.make("board", 39690, Transform3D(Basis(), Vector3(2.4, Table.HIGH + 0.01, -2.76)))
	kitchen.blocks.append(Vector3(2.4, -1.9, 0.2))
