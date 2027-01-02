class_name Shelf
extends Node3D
## One place in a shop: a heap of tomatoes, a row of oil flasks. It knows how many lie there, and one sees exactly those. How many changes only by steps
## ("four less"), so it doesn't matter in which order the devices hear of it.
##
## Where every piece lies says the room, see `stock` in shops/README.md: then the room draws them too, in its own light. A room that has no such list yet
## shows one real piece on top of its painted heap, and that one stays until the last is sold.

const TALL := 4                                              # so many lots are behind that one piece

var place := ""                                              # "honey_2"
var id := ""                                                 # what lies there
var kind := ""                                               # and as which thing one takes it
var lot := 1                                                 # so many pieces a press takes
var most := 0                                                # so many pieces lie there when it is full
var left := 0
var pile: Array[Transform3D] = []                            # where they lie, the lowest first, in the world
var room: Node3D                                             # the shop's own, if it draws them
var coming := 0                                              # so many are still in the air on their way here
var _see: MultiMeshInstance3D
var _shown := -1


static func make(place_: String, id_: String, root: Node3D, spot: Transform3D, top: Transform3D) -> Shelf:
	var s := Shelf.new()
	s.name = "Shelf_" + place_
	s.place = place_
	s.id = id_
	s.kind = "ware_" + id_
	s.lot = Worth.pieces(id_)
	var about: Dictionary = root.get("about") if root.get("about") is Dictionary else {}
	var list: Array = (about.get("stock", {}) as Dictionary).get(place_, [])
	for t: Array in list:
		s.pile.append((root.global_transform * Transform3D(Vector3(t[0], t[1], t[2]), Vector3(t[3], t[4], t[5]), Vector3(t[6], t[7], t[8]), Vector3(t[9], t[10], t[11]))).orthonormalized())
	if list and root.has_method("left"):
		s.room = root
	if s.pile.is_empty():
		s.pile.append(top if top != Transform3D() else spot)
	var all := s.pile.size() if list else 1 if Worth.tagged(id_) or Worth.ware(id_).has("cut") else s.lot * TALL
	s.most = maxi(all - all % s.lot, mini(all, s.lot))      # only whole lots: nobody pays for a kilo and gets one tomato
	s.left = s.most
	return s


## the same in an open box of its own, `half` as large: one lot of it, or as many as fit
static func in_box(place_: String, id_: String, spot: Transform3D, half := BOX) -> Shelf:
	var s := Shelf.new()
	s.name = "Shelf_" + place_
	s.place = place_
	s.id = id_
	s.kind = "ware_" + id_
	s.lot = Worth.pieces(id_)
	for l: Array in GoodsCart.lies([s.kind], half):
		s.pile.append(spot * (l[1] as Transform3D))
	if Worth.tagged(id_):                                    # one tag, and it leans against the back of the box
		s.pile.assign([spot * Transform3D(Basis(Vector3.RIGHT, -0.50), Vector3(0.0, 0.072, -0.060))])
	var all := s.pile.size()
	s.most = maxi(all - all % s.lot, s.lot)
	s.left = s.most
	return s


const BOX := Vector3(0.140, 0.050, 0.140)


func _ready() -> void:
	if room == null:
		var g := Gather.model(kind)
		_see = MultiMeshInstance3D.new()
		_see.multimesh = MultiMesh.new()
		_see.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_see.multimesh.mesh = g.mesh
		_see.multimesh.instance_count = pile.size()
		for i in pile.size():
			_see.multimesh.set_instance_transform(i, pile[i])
		_see.material_override = g.mat
		_see.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_see.visibility_range_end = 30.0
		add_child(_see)
	show_it()


## more, or less
func by(n: int) -> void:
	left = clampi(left + n, 0, most)
	show_it()


## so many of its places are filled, as one sees it
func seen() -> int:
	return mini(maxi(left - coming, 0), pile.size())


func show_it() -> void:
	var n := seen()
	if n == _shown:
		return
	_shown = n
	if room:
		room.left(place, n)
	elif _see:
		_see.multimesh.visible_instance_count = n


## where the topmost ones lie, `n` of them, the one on top first
func tops(n: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in n:
		out.append(pile[clampi(seen() - 1 - i, 0, pile.size() - 1)])
	return out


## and where the next ones go
func spots(n: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in n:
		out.append(pile[clampi(left + i, 0, pile.size() - 1)])
	return out


## the middle of what lies there when it is full, and how far it reaches from there
func middle() -> Vector3:
	if _wide < 0.0:
		_wide = 0.0
		for t in pile:
			_mid += t.origin / pile.size()
		for t in pile:
			_wide = maxf(_wide, t.origin.distance_to(_mid))
	return _mid


func wide() -> float:
	middle()
	return _wide


var _mid := Vector3.ZERO
var _wide := -1.0


## the top of the heap, for a hand
func top() -> Vector3:
	return pile[clampi(seen() - 1, 0, pile.size() - 1)].origin
