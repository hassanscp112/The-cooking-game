extends "res://tests/oven_try.gd"
## Plays oven, pizza, roast and everything that tests/play.gd knows, with the words about plates in plate_words.gd


func _do(c: String) -> void:
	if not await PlateWords.did(self, c):
		await super(c)
