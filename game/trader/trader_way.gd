class_name TraderWay
## Where the trader goes with the small cart when it comes by the camp: in through the West gate, along the road to the edge of the camp, there it stands until the
## afternoon, and out through the East gate. It keeps to its side of the road, for the travelers come towards it.
##   TraderWay.line()            the whole way
##   TraderWay.sells(at, left)   the timetable of such a day: it set off at this second of the day, and left the camp at that one, -1: not yet. See cart_line.gd

const PULLS := 1.10                                          # metres a second with the cart
const SETS_OFF := 7.6                                        # the hour
const LATE := 11.0                                           # later than this it comes another day
const GOES := 15.5                                           # from this hour on it goes, as soon as nobody is buying,
const SURELY := 17.0                                         # and now in any case
const FIRST := 3                                             # the first time on this day,
const EVERY := 4                                             # and then not before so many days
const PACKS := 8.0                                           # seconds from its last customer until the cart rolls: back between the shafts, and up with it
const ASIDE := 0.75                                          # so far beside the middle of the road
const STAND := Vector2(10.1, 11.45)                          # where it stands between its shafts when it stops: then its boxes are low towards the camp

static var _line: CartLine


static func line() -> CartLine:
	if _line == null:
		var places: Array[Vector2] = []
		_road(27, 93, places)
		for p: Vector2 in [Vector2(3.6, 14.35), Vector2(5.8, 13.35), Vector2(7.9, 12.35), STAND]:
			places.append(p)
		var marks := {stand = places.size() - 1}
		for p: Vector2 in [Vector2(10.9, 11.75), Vector2(11.25, 12.9), Vector2(11.45, 14.6), Vector2(11.3, 17.0), Vector2(11.5, 19.6), Vector2(12.3, 22.0)]:
			places.append(p)
		_road(118, 150, places)
		_line = CartLine.through(places, marks, GoodsCart.SMALL.ahead)
	return _line


## along the camp's road, on the right side of it
static func _road(from: int, to: int, into: Array[Vector2]) -> void:
	var all: Array = Clearing.camp().road
	var i := from
	while i <= to:
		var a := Vector2(all[maxi(i - 1, 0)][0], all[maxi(i - 1, 0)][1])
		var b := Vector2(all[i + 1][0], all[i + 1][1])
		var d := (b - a).normalized()
		into.append(Vector2(all[i][0], all[i][1]) + Vector2(-d.y, d.x) * ASIDE)
		i += 4


static func sells(at: float, left: float) -> void:
	var l := line()
	var comes := l.goes(0.0, l.at.stand, at, PULLS)
	l.plan = [comes, {what = "sells", t0 = comes.t1, t1 = left + PACKS if left >= 0.0 else INF}]
	if left >= 0.0:
		l.plan.append(l.goes(l.at.stand, l.long(), left + PACKS, PULLS))


## the camp's old crates and carts are no wider than that: round the shafts, from between them to where it sells, seen from the cart
static func round_the_shafts() -> PackedVector3Array:
	return PackedVector3Array([Vector3(0, 0, -GoodsCart.SMALL.ahead), Vector3(0.05, 0, -2.75), Vector3(0.75, 0, -2.75), Vector3(1.05, 0, -2.1), Vector3(1.12, 0, -0.4), Vector3(0.95, 0, 0.55), CartStand.KEEPER])
