class_name Gate
extends Node3D
## One end of the road: a wall of pointed trunks with two leaves that swing out of the land, so nobody inside is ever hit.
## Whoever comes through sets `open` from 0 (shut) to 1 (wide open); see Clearing.gates. Players stop before it either way, unless the land goes on behind it.

const WIDE := 1.45                               # so far a leaf turns, in radians
var open := 0.0:
	set(to):
		open = clampf(to, 0.0, 1.0)
		for l: Array in _leaves:
			(l[0] as Node3D).rotation.y = l[1] * open * WIDE
var for_cooks := false                           # the way behind it can be walked: it opens for cooks too, from both sides, see travelers/guests.gd
var _leaves := []                                # [node, which way it turns]


## a leaf whose zero is its hinge
func hang(leaf: Node3D, hinge: Vector3, middle: Vector3, out: Vector3) -> void:
	add_child(leaf)
	leaf.position = hinge
	_leaves.append([leaf, signf(Vector3.UP.cross(middle - hinge).dot(out))])
