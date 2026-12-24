class_name HandJob
extends RefCounted
## One motion the player makes while pressing: cutting, scooping, grinding ... A new motion is a new file in input/jobs/, nothing else.
## FlatHands asks every job whether it fits, leans the head over the work, passes the movement on, and eases the held thing
## to wherever the job wants it. A job never touches the mouse or a finger, and it never moves the hand itself.

var f: FlatHands                 # the hands: f.cook, f.hand().held, f.cook.kitchen


## the word for the little moving picture and for `f.job`
func title() -> String:
	return ""


## what it would work on when the player presses here with `held` in the hand (null: an empty hand), or null if it doesn't fit.
## `hit`: what the pointer finds (collider, position, normal), may be empty
func fits(_held: Item, _hit: Dictionary) -> Item:
	return null


func begin(_on: Item, _at: Vector3) -> void:
	pass


## one drawn frame. `drag`: movement since the last frame, 1 = the height of the picture, x to the right, y down.
## Gives back where the held thing should be, in the world. The hands ease it there, so it may jump
func frame(_dt: float, _drag: Vector2) -> Transform3D:
	return Transform3D()


## where the head looks and leans to while this runs
func work_at() -> Vector3:
	return Vector3.ZERO


## let go. `moved`: how far the player moved in all; a short press without movement is a click
func end(_moved: float, _seconds: float) -> void:
	pass
