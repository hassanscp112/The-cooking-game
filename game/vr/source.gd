class_name VrSource
extends RefCounted
## Where your head and your two hands really are, measured in the room you stand in, and what the fingers press. The cook only knows this,
## so a headset and a test that plays by itself are the same to it. Glasses fills it from a headset, tests/vr.gd from a script.

class Real:
	var seen := false                # the controller is there and the headset knows where
	var at := Transform3D()          # how it lies in the fist: OpenXR's grip pose. -Z runs through the fist to the thumb, +Y to the wrist
	var closed := 0.0                # 0..1 how firmly the hand closes, whichever button does it
	var stick := Vector2.ZERO        # x to the right, y forwards
	var low := false                 # A or X
	var high := false                # B or Y

var head := Transform3D(Basis(), Vector3(0, Cook.TALL, 0))
var head_seen := false
var sides: Array[Real] = [Real.new(), Real.new()]      # right, left


func read() -> void:
	pass


## a short tremble in this hand: 0..1, seconds
func buzz(_n: int, _strong: float, _secs := 0.03) -> void:
	pass
