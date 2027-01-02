class_name HandJob
extends RefCounted
## One motion the player makes while pressing: cutting, scooping, grinding ... A new motion is a new file in input/jobs/, nothing else.
## FlatHands asks every job whether it fits, leans the head over the work, passes the movement on, and eases the held thing
## to wherever the job wants it. A job never touches the mouse or a finger, and it never moves the hand itself.

var f: FlatHands                 # the hands: f.cook, f.hand().held, f.cook.kitchen


## the one thing among many that a click would be for, such as the steak under the turner: its name and how done it is stand under the dot. Or null
func meant_one() -> Item:
	return null


## the word for the little moving picture and for `f.job`
func title() -> String:
	return ""


## how the player moves while pressing, for the little moving picture: "down", "up", "side" (to the right), "left", "out" (to both sides), "fro" (away and back), "round",
## "hold" (stay on it), "click" (press once, short), "wheel" (turn it, with a finger the second one), or "" if nothing has to be shown
func motion() -> String:
	return ""


## It goes on by itself while the player only holds and doesn't move: the movement they would make otherwise, in heights of the picture a second.
## `t`: seconds since they held still. Calm, about half as fast as one does it oneself, so moving is always worth it. ZERO: this work waits for the player.
## FlatHands adds it to `drag`, so frame() needs to know nothing about it
func alone(_t: float) -> Vector2:
	return Vector2.ZERO


## The one switch for all of it ("Helping hands" on the slate): off, and only what the player moves happens
static func helped() -> bool:
	return Settings.now.helps


## the little picture for work that holding alone does too, and how one moves for it without help
static func easiest(way: String) -> String:
	return "hold" if helped() else way


## so far it has to tip until the last piece is out, radians: a pan is empty on its edge, out of a bowl the last walnut only rolls when it is past that
static func empties(it: Item) -> float:
	var h := Hollow.of(it)
	return 1.5 if h == null or h.brim.y - h.bottom < h.brim.x * 0.5 else 1.95


const FOOD_SLIDES := 1.45        # radians a second at most, as long as food has to slide out of it: faster, and it flies past

## How far something is tipped that leans by itself while you press: pulling tips it where you want it at once, pushing up holds it back
static func tipped(leaned: float, pulled: float, most: float) -> float:
	return clampf(leaned + pulled if pulled < 0.0 else maxf(leaned, pulled), 0.0, most)


## ready-made ones for alone(): round and round, away and back, from side to side. `v`: how fast, `secs`: for once round or there and back
static func rounds(t: float, v: float, secs := 2.0) -> Vector2:
	return Vector2.from_angle(t * TAU / secs) * v


static func away_and_back(t: float, v: float, secs := 1.3) -> Vector2:
	return Vector2(0, -v * 1.57 * cos(t * TAU / secs))


static func side_to_side(t: float, v: float, secs := 1.0) -> Vector2:
	return Vector2(v * 1.57 * cos(t * TAU / secs), 0)


## a way in the world as a movement in the picture
func toward(way: Vector3) -> Vector2:
	var v := f.cook.facing().inverse() * way
	return Vector2(v.x, v.z).normalized()


## what it would work on when the player presses here with `held` in the hand (null: an empty hand), or null if it doesn't fit.
## `hit`: what the pointer finds (collider, position, normal), may be empty
func fits(_held: Item, _hit: Dictionary) -> Item:
	return null


## the same for what is no thing on the table and that nobody can take, like the horse: true if pressing here would start it
func fits_place(_held: Item, _hit: Dictionary) -> bool:
	no_place = true
	return false


## The same for the button that puts things away (R): has this job an answer of its own to that here, like "back onto its shelf"? It is done by itself then,
## and says with lost() when it is over. word() is what the hint says
func fits_back(_held: Item, _hit: Dictionary) -> bool:
	return false


## what stands under the dot while one only looks, if it isn't the name of a thing; and a smaller line under that, or under the name
func says() -> String:
	return ""


func more() -> String:
	return ""


## the same while one is at it, where a word helps to stop in time: how much water is in the rice by now
func tells() -> String:
	return ""


## a ring that fills up while you keep holding, or {}: {what, word, part 0..1, knocks, grey, busy}, see Hud.ring(). For what must not begin by accident
func ring() -> Dictionary:
	return {}


var no_place := false                                         # this one only works on things: nobody needs to ask it again about places


## `held` can be worked into `v` while your other hand holds that one, like a teapot and a glass. `ever`: also if it is empty right now
func into(_held: Item, _v: Item, _ever: bool) -> bool:
	return false


## true if either hand can do it as it is. All other work is done with the right one: what the left holds is passed over first
func either() -> bool:
	return false


## work for an empty hand: may it go on while the other hand has this? It is passed over to the left one then
func spare(_held: Item) -> bool:
	return false


## a short click on `over` doesn't do any work: the free hand takes that thing instead
func click_takes() -> bool:
	return false


## `it`: a thing with a handle lies right where the player points, and the other hand could take it. True: this work comes first all the same,
## like fanning over the skewers
func before(_it: Item) -> bool:
	return false


## true: it can also be done over the tray in your other hand. fits() gets that tray, or what lies on it, in its `hit` then
func on_tray() -> bool:
	return false


## True: only when no other work fits. For work that anything of a kind can have, like a vegetable that is simply cut
func last() -> bool:
	return false


## The thing in your hand waits here while the player only aims (in the world), or null: it waits low in the picture as always
func hover(_dt: float) -> Variant:
	return null


## True: a short click has begun it, and it goes on by itself (in hover()) for as long as one looks there. A finger doesn't stay where it tapped, so touch.gd
## keeps the look on that place until this is over. A job that says so in a variable called _busy needs nothing here
func goes_on() -> bool:
	var b: Variant = get("_busy")
	return b is bool and b


## Is hover() only a way to carry it, with no work anywhere near? Then it keeps out of posts and crates like everything else one carries
func only_carries() -> bool:
	return false


## What a swipe does that begins on the glass right where this work is. "hand": it is the movement of the work, at once. "look": it looks around, and only
## a tap or a finger that rests there does this. "pull": a pull downwards begins it, "up": a push upwards, and to the side one looks around.
## Most of what stands on a table is only in the way of somebody who wants to look around, so an empty hand has to rest there, except on what is done
## by hand and by nothing else. A tool or food in the hand was taken for just this
func glass() -> String:
	var t := title()
	if t in UPWARDS:
		return "up"
	if f.hand().held == null:
		return "hand" if t in BY_HAND else "look"
	return "look" if t in CLICKS else "pull" if t in POURS_DOWN else "hand"


const BY_HAND := ["stir big", "knead", "mix", "roll", "pull off", "shake up", "stretch", "turn", "coins", "pet", "cut", "tend", "wind", "saw", "hold on", "press", "unhood"]
const CLICKS := ["take", "put", "give", "plate", "dish up", "lift", "feed", "lay", "lay over", "embers", "boil", "stand", "bait", "pack", "fill", "sit", "eat", "cheers", "drink", "taste", "dip", "dip out",
		"empty", "pay", "hot", "stack", "lay in", "more", "press in", "pile", "handful", "claim", "fire"]      # one press is all there is to them
const UPWARDS := ["toss", "turn over", "fold", "stove door", "raise"]
const POURS_DOWN := ["pour", "tip", "draw"]


## a swipe that begins here is work from its first moment
func at_once() -> bool:
	return glass() == "hand"


## Does what it works on light up while you look at it? No, if it is something else that you take hold of
func lights() -> bool:
	return true


## true: it takes you to it by itself, so it may be further away than your arm is long
func walks() -> bool:
	return false


## True: whoever still walks when they press doesn't break it off. They stop for this moment and go on afterwards, so things can be taken in passing.
## False, as for most: whoever walks away has let go
func in_passing() -> bool:
	return false


## what the left hand holds still while this runs: a thing, or null
func help() -> Item:
	return null


## or where the job wants the left hand itself, in the world, for work that takes two: a place, or null. Its mood is the job's business then.
## [place, seconds]: it is there after so many seconds, for a hand that must not lag behind. [place, seconds, true] in the frame in which it lets go
## and has to travel to another place
func left(_dt: float) -> Variant:
	return null


## the same for a thing the other hand holds, when the work takes one in each: [where that thing belongs, in the world, seconds until it is there], or null:
## then it stays at your side
func second(_dt: float) -> Variant:
	return null


func begin(_on: Item, _at: Vector3) -> void:
	pass


## one drawn frame. `f.turn`: how far the player turned the wheel, or a second finger, since the last frame, radians (also in hover).
## `drag`: movement since the last frame, 1 = the height of the picture, x to the right, y down.
## Gives back where the held thing should be, in the world. The hands ease it there, so it may jump
func frame(_dt: float, _drag: Vector2) -> Transform3D:
	return Transform3D()


## Asked before every frame(): what it works on is gone, a friend ate it or carried it off. Then it is over at once
func lost() -> bool:
	return false


## where the head looks and leans to while this runs
func work_at() -> Vector3:
	return Vector3.ZERO


## Where you have to stand for it (x and z in the world), or null: anywhere. You take the step or two by yourself: nobody gets an arm straight into
## an oven from beside it
func stands() -> Variant:
	return null


## how near your head comes to it, metres. More, and you see all of a long pour
func near() -> float:
	return 0.5


## how far the elbows go out to the side, 0 to 1: for both hands over something small that one wants to see
func elbows() -> float:
	return 0.0


## both hands keep their hold now, as they have it: in a stroke they don't turn round on the handle, even where that would be easier
func sure() -> bool:
	return false


## true: it needs a place to swing. Not on food that still lies in its crate at the pantry: there the blade would go through the wood.
## The other hand takes that food instead
func needs_room() -> bool:
	return false


## true: it goes through a mouth hardly wider than what you hold, and knows its way in there: nobody pushes the hand aside
func knows_its_way() -> bool:
	return false


## for now what is in the hand stays in it as it was taken, because there is no room to turn it to how it is carried
func as_taken() -> bool:
	return false


## Seconds the hand takes to follow what frame() says. 0: it is there at once, for a job that eases its own movement, like the jerk
## that throws the food in a pan
func pace() -> float:
	return 0.28


## what it does goes up and down as fast as a knife: then the hand keeps exactly to it, once it is there, see Glide.follow
func brisk() -> bool:
	return false


## how far you go down on your knees for it, metres: for work close to the ground
func low() -> float:
	return 0.0


## let go. `moved`: how far the player moved in all; a short press without movement is a click
func end(_moved: float, _seconds: float) -> void:
	pass


## Asked after end(): true while it still finishes something by itself, for a second at most. Until then the hand stays at it
func busy() -> bool:
	return false


## What it was still doing by itself after a click (its `_busy` or `_self`) is over: the hand leads no longer, or has something else in it now.
## All jobs are told, so none has to ask in fits() whether what it gets is still the thing it began with
func forget() -> void:
	for own: StringName in [&"_busy", &"_self"]:
		if get(own) is bool:
			set(own, false)


## Asked when it is over: a click that meant "take this" gives it back here, and the empty hand takes it
func grabs() -> Item:
	return null


## Under a finger the hand goes where the finger is, a mouse only moves it along: the place on this plane the finger points at, or null
func under_finger(plane: Plane) -> Variant:
	return plane.intersects_ray(f.cook.camera.project_ray_origin(f.at), f.cook.camera.project_ray_normal(f.at)) if f.by_finger else null
