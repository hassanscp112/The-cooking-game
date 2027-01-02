extends "res://noodles/tests/play.gd"
## Plays the noodles, with the words about plates in plate_words.gd


func _do(c: String) -> void:
	if not await PlateWords.did(self, c):
		await super(c)
