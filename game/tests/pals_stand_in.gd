extends Pals
## A pretended Steam for the slates: who is online is what the test says. See core/pals.gd

var there := false
var room := true
var list: Array[Dictionary] = []
var sent := []


func open() -> MultiplayerPeer:                     # nobody comes in this way here, tests/steam_two.sh does that
	return null


func can() -> bool:
	return there


func can_invite() -> bool:
	return there and room


func friends() -> Array[Dictionary]:
	return list


func invite(id: Variant) -> bool:
	sent.append(id)
	return room


func say(names: Array) -> void:
	list.clear()
	for i in names.size():
		list.append({id = str(names[i]), name = str(names[i]), playing = i == 0})
