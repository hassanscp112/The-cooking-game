class_name SoftAim
extends RefCounted
## Help for whoever aims with a thumb, on glass or on a stick: a mouse stops wherever you want it, a thumb goes past.
## Over something that can be used the view turns slower, so it is easy to stop there. It never turns by itself and never pulls anywhere,
## and a quick swing round goes through as if nothing was there.
##   var soft := SoftAim.new()
##   flat.look += soft.slowed(flat, look, dt)     once a frame, with all of this frame's turning
##   flat.fat = SoftAim.FAT                       as long as one aims with the middle of the picture

const FAT := 0.034               # a mouse has 0.022, a finger right on the thing 0.040
const ON := 0.55                 # so much of the turning is left over something usable
const QUICK := Vector2(1.5, 3.4) # radians a second: from here on it lets go, and from there on nothing is held back
const IN := 0.07                 # seconds until it holds, and until it has let go
const OUT := 0.13
const ACROSS := 0.30             # radians: whoever turns so far and is still on something (a pond, a long board) only looks round there

var _k := 1.0
var _far := 0.0                  # turned since something came into the middle


func slowed(flat: FlatHands, look: Vector2, dt: float) -> Vector2:
	_far = _far + look.length() if means(flat) else 0.0
	var to := ON if _far > 0.0 and _far < ACROSS else 1.0
	_k = move_toward(_k, to, dt * (1.0 - ON) / (IN if to < _k else OUT))
	return look * lerpf(_k, 1.0, smoothstep(QUICK.x, QUICK.y, look.length() / maxf(dt, 0.001)))


## something one could take, use or give away is right in the middle
static func means(flat: FlatHands) -> bool:
	if flat == null or flat.cook == null or flat.by_finger or flat.working():
		return false
	if flat._touched or flat._job:
		return true
	return flat.job not in ["", "put", "throw", "shove"] or flat.job == "throw" and flat.sure
