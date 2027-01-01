class_name MeatStall
extends Node
## The butcher's stall: the table `meats` of core/places.gd with the body Stations gives it. It is there as soon as one of its crates is (crates are brought one
## after the other, see pantry/), and goes with the last one. Out on a journey crates stand elsewhere, so there is no stall then.
## A piece of the kitchen, see part.gd.

const SPOT := "meats"
const LOOKS := 0.25                          # seconds from one look to the next

var kitchen: Kitchen
var _wait := 0.0


func _ready() -> void:
	_look()


func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0:
		_wait = LOOKS
		_look()


func _look() -> void:
	var pantry := kitchen.get_node_or_null("Pantry") as Pantry
	var there := kitchen.tables.any(func(t: Table) -> bool: return t.spot == SPOT)
	var wanted := pantry != null and not Pantry.on_road.is_valid() and pantry.crates.any(func(c: Pantry.Crate) -> bool: return c.by == SPOT)
	if wanted and not there:
		var t := kitchen.bring_table(SPOT)
		t.tall = 0.26                                        # its highest step over the lowest one
	elif there and not wanted:
		kitchen.take_table(SPOT)
