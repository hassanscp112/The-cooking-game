class_name Crowd
extends RefCounted
## When the next traveler sets off. Not by the clock: as soon as too few are there who still want something, so that a cook always has
## somebody to serve, and a slow one is never run over. How many wait at once grows with the days, with every meal of a day and with the
## cooks. Only the host asks (evening/evening.gd), Guests.call_one() brings them.

const WAIT := [3, 4, 5, 6]                               # so many want something at the same time on the first day, for one to four cooks,
const A_DAY := 0.5                                       # so many more each day,
const A_MEAL := 0.12                                     # and with each meal of today: the word goes round
const BY_MEALS := 2.0                                    # but not more than so many
const AT := {"morning": -1.0, "day": 0.0, "evening": 1.0, "night": -1.0}
const LEAST := 2
const MOST := 10
const APART := Vector2(3.0, 9.0)                         # seconds from one to the next
const FIRST := 12.0                                      # and before the first one
const HUNGRY := ["together", "coming", "bringing", "ordering", "waiting", "helping"]

var on := true                                           # tests switch it off, to have only their own travelers
var guests: Guests
var _in := FIRST


func _init(g: Guests) -> void:
	guests = g


## how many should be there or on their way who have nothing to eat yet
static func wanted(day: int, part: String, cooks: int, meals: int) -> int:
	if day <= 1 and meals == 0:                              # the very first one has the cook for itself
		return 1
	var n: float = WAIT[clampi(cooks, 1, WAIT.size()) - 1] + A_DAY * (day - 1) + minf(A_MEAL * meals, BY_MEALS) + float(AT.get(part, 0.0))
	return clampi(roundi(n), LEAST, MOST)


## who only stays for one more glass doesn't count: maybe there is none
func hungry() -> int:
	return guests.who.keys().filter(func(n: int) -> bool:
		var t: Traveler = guests.who[n]
		return t.state in HUNGRY and t.stays <= 0.0 and not guests._meals.has(n)).size()


## Is it time for one more? `meals`: how many were served today
func comes(dt: float, meals: int) -> bool:
	if not on:
		return false
	_in -= dt
	if _in > 0.0 or guests.free_seat() < 0 or hungry() >= wanted(Day.number, Day.part(), guests.kitchen.cooks.size(), meals):
		return false
	_in = randf_range(APART.x, APART.y)
	return true


## another cart, or another day at it
func begin() -> void:
	_in = FIRST
