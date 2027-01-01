extends "res://tests/cook_play.gd"
## Plays the frying pan, with the words about plates in plate_words.gd


func _do(c: String) -> void:
	if not await PlateWords.did(self, c):
		await super(c)
