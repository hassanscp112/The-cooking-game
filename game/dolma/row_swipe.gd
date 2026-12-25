class_name RowSwipe
extends RefCounted
## A swipe along a row of five. The player moves at once, but the hand first has to fetch something: so the movement is kept, and the hand
## comes after it as fast as a hand goes. A swipe over a good part of the row means all of it; slow and careful stops where one stops.

const SCALE := 1.1               # metres for a movement as high as the picture

var long := 0.6                  # how long the row is, metres
var fastest := 1.0               # metres a second
var way := 0.0                   # -1 to the left, 1 to the right, 0: not known yet
var want := 0.0                  # metres from its start: where the finger is
var at := 0.0                    # and the hand
var v := 0.0
var auto := false                # let go, it goes on to the end


func start(length: float, speed: float) -> void:
	long = length
	fastest = speed
	way = 0.0
	want = 0.0
	at = 0.0
	v = 0.0
	auto = false


func drag(dx: float) -> void:
	if auto:
		return
	if way == 0.0 and absf(dx) > 0.001:
		way = signf(dx)
	want = clampf(want + dx * way * SCALE, 0.0, long)


## `click`: nobody moved, so it all goes by itself. False: it stays where it is
func let_go(click: bool) -> bool:
	auto = click or want > long * 0.35
	if auto:
		want = long
	return auto


func step(dt: float) -> void:
	var was := at
	at = lerpf(at, want, 1.0 - exp(-dt * 16.0))
	at = clampf(at, was - fastest * dt, was + fastest * dt)
	v = (at - was) / maxf(dt, 0.0001) * way


func over() -> bool:
	return auto and at > long * 0.985


## where the hand is, from the middle of the row to the cook's right
func place() -> float:
	return way * (at - long * 0.5)
