class_name Trays
extends Node3D
## Lays the trays where they wait. Carrying, tilting and what lies on one is Item's business, as for a cutting board; filling one with the knife, a hand or
## a board is in cutting/heap.gd and input/jobs/sweep.gd and tip.gd.

const FIRST := 39860                         # two of them. See "Numbers" in the README
const MANY := 2

var kitchen: Kitchen


func _ready() -> void:
	if Places.TABLES.has(TrayStand.SPOT) and not kitchen.tables.any(func(t: Table) -> bool: return t.spot == TrayStand.SPOT):
		var line := Places.line(TrayStand.SPOT)
		stand(line[0], line[1])
	for i in MANY:
		var at := home(i)
		if at != Transform3D() and not kitchen.by_id.has(FIRST + i):
			kitchen._laid.append(["carry_tray", FIRST + i, at])
			kitchen.make("carry_tray", FIRST + i, at)


func stand(at: Vector2, turned: float) -> TrayStand:
	var t := TrayStand.here(at, turned)
	kitchen.add_child(t)
	kitchen.tables.append(t)
	return t


## Where they wait: `tray_1` and `tray_2` of the plan in core/places.gd, if it has them. The first camp, with its deep cart, has room for one only, on the
## low table by the fire. Transform3D(): this one isn't there
static func home(i: int) -> Transform3D:
	var spot := "tray_%d" % (i + 1)
	if Places.COUNTER.has(spot) and Places.other.is_empty():     # `other`: only in tests, with the wide cart
		return Places.on_counter(spot, 0.002)
	if i == 0 and Places.GROUND.has("low_table"):
		return Places.at("low_table") * Transform3D(Basis(), Vector3(-0.34, 0.622, -0.01))
	return Transform3D()


## the one that lies nearest to there, or null
func near(p: Vector3) -> Item:
	var best: Item = null
	for it: Item in kitchen.of("carry_tray"):
		if best == null or it.global_position.distance_squared_to(p) < best.global_position.distance_squared_to(p):
			best = it
	return best
