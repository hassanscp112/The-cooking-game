extends "res://tests/hands_sheet.gd"
## Takes every tool there is into the hand as hands_sheet.gd does, and writes down the shapes twice in every motion, for tools/clip/find.py.
##   CLIP_OUT=DIR godot res://tests/clip_tools.tscn -- check ladle fan

var _to := ""
var _n := 0


func _ready() -> void:
	_to = OS.get_environment("CLIP_OUT")
	super()


func _drive(move: String, secs: float) -> void:
	for i in 3:
		await super(move, secs / 3.0)
		ClipShapes.dump(main, _to.path_join("%s_%d.clip" % [_now.replace(" ", "_"), i]), 1.9)
