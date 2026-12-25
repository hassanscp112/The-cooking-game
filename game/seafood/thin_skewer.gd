class_name ThinSkewer
extends Skewer
## A narrow iron for shrimps, chunks of fish and vegetables; the wide one of the kebab would tear them. It lies in the manqal's notches like
## that one. Four stand in a clay jar beside the coals. What is pushed on to it: threads.gd

var threads: Threads
var _body: CollisionShape3D       # so that a look finds an iron that is full


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)


## minced meat doesn't stay on it
func room() -> float:
	return 0.0


## pieces go on it by Threads, not by the kebab's Irons
func spears() -> bool:
	return false


func bare() -> bool:
	return super.bare() and (threads == null or not threads.has(self))


## what is on it, from `from` to `to` metres along the iron
func covers(from: float, to: float) -> void:
	if to <= from:
		if _body and _body.get_parent():
			remove_child(_body)
		return
	if _body == null:
		_body = CollisionShape3D.new()
		_body.shape = BoxShape3D.new()
	if _body.get_parent() == null:
		add_child(_body)
	(_body.shape as BoxShape3D).size = Vector3(0.045, 0.020, to - from)
	_body.position = Vector3(0, 0, -(from + to) * 0.5)


## a traveler bites it off from the tip
func eaten_to(share: float) -> void:
	if threads:
		threads.eaten_to(self, share)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _body and _body.get_parent() == null:
		_body.free()
