extends "res://input/jobs/z_station.gd"
## The same with a station in both hands: nothing else can be done with it than to turn it and to set it down, so this one is asked before all others.


func either() -> bool:
	return true


func last() -> bool:
	return false


func fits_place(held: Item, hit: Dictionary) -> bool:
	return held is Haul and super(held, hit)
