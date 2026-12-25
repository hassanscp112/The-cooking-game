class_name BaitBowl
extends Item
## The wooden bowl on the stump beside the jetty. Any food goes in once, whole or in pieces, and becomes crumbs. Every new hood takes
## a pinch of them by itself, and they get fewer.

const MOST := 12                 # pinches in a bowl

var group := ""                  # what sort of bait it is, see Fishing.GROUPS
var left := 0
var tint := Color.WHITE
var crumbs: MeshInstance3D


func _dress() -> void:
	super()
	skin.material_override = Paint.mat("res://fishing/art/tackle.png")
	crumbs = Paint.part(card.file, "Bait")
	add_child(crumbs)
	_show()


func put(what: String, many: int, color: Color) -> void:
	group = what
	left = many
	tint = color
	_show()


## one pinch goes into a hood
func pinch() -> String:
	if left <= 0:
		return ""
	left -= 1
	_show()
	return group


func _show() -> void:
	crumbs.visible = left > 0
	crumbs.material_override = Paint.mat("res://fishing/art/tackle.png", 0.0, tint)
	var s := float(left) / MOST
	crumbs.scale = Vector3(lerpf(0.55, 1.0, sqrt(s)), 1.0, lerpf(0.55, 1.0, sqrt(s)))
	crumbs.position.y = lerpf(-0.018, 0.0, s)


## it stands on its stump again after a moment, wherever somebody has thrown it
func _physics_process(dt: float) -> void:
	super(dt)
	if not shelved and holders.is_empty() and mine() and global_position.distance_to(home.origin) < 0.2:
		global_transform = home
		shelve(true)


func pack() -> PackedByteArray:
	var b := PackedByteArray([int(shelved), Fishing.GROUPS.find(group) + 1, left])
	b.resize(7)
	b.encode_u32(3, tint.to_rgba32())
	return b


func unpack(b: PackedByteArray) -> void:
	shelve(b[0] == 1)
	put(Fishing.GROUPS[b[1] - 1] if b[1] > 0 else "", b[2], Color.hex(b.decode_u32(3)))
