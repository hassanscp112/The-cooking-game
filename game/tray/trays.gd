class_name Trays
extends Node3D
## Lays the trays where they wait. Carrying, tilting and what lies on one is Item's business, as for a cutting board; filling one with the knife, a hand or
## a board is in cutting/heap.gd and input/jobs/sweep.gd and tip.gd.

const FIRST := 39860                         # two of them. See "Numbers" in the README
const MANY := 2
const BESIDE := [Vector2(-0.85, 2.50), 0.0]  # the stand, while core/places.gd has no table for it: on the way from the cart to the fire

var kitchen: Kitchen


func _ready() -> void:
	if not kitchen.tables.any(func(t: Table) -> bool: return t.spot == TrayStand.SPOT):
		stand(line()[0], line()[1])
	lay()


## each on its table. The second one waits on the knives' table, and a new cart has that later than its tray, see evening/kits.gd
func lay() -> void:
	for i in MANY:
		var at := home(i)
		if at == Transform3D() or kitchen.by_id.has(FIRST + i) or not kitchen.tables.any(func(t: Table) -> bool: return t.gap(Vector2(at.origin.x, at.origin.z)) <= 0.0):
			continue
		if not kitchen._laid.any(func(p: Array) -> bool: return p[1] == FIRST + i):
			kitchen._laid.append(["carry_tray", FIRST + i, at])
		kitchen.make("carry_tray", FIRST + i, at)


## middle and turn of the stand
static func line() -> Array:
	return Places.line(TrayStand.SPOT) if Places.TABLES.has(TrayStand.SPOT) else BESIDE


func stand(at: Vector2, turned: float) -> TrayStand:
	var t := TrayStand.here(at, turned)
	kitchen.add_child(t)
	kitchen.tables.append(t)
	return t


## Where they wait: `tray_1` and `tray_2` of the plan in core/places.gd, if it has them. The first camp, with its deep cart, has room for one only, on its
## stand by the fire. Transform3D(): this one isn't there
static func home(i: int) -> Transform3D:
	var spot := "tray_%d" % (i + 1)
	if Places.COUNTER.has(spot) and Places.other.is_empty():     # `other`: only in tests, with the wide cart
		return Places.on_counter(spot, 0.002)
	if i == 0:
		return Transform3D(Basis(Vector3.UP, line()[1]), Vector3(line()[0].x, TrayStand.TALL + 0.002, line()[0].y))
	return Transform3D()


## the one that lies nearest to there, or null
func near(p: Vector3) -> Item:
	var best: Item = null
	for it: Item in kitchen.of("carry_tray"):
		if best == null or it.global_position.distance_squared_to(p) < best.global_position.distance_squared_to(p):
			best = it
	return best
