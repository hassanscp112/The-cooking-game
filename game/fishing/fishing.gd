class_name Fishing
extends Node3D
## The pond's part of the kitchen: the rods and their stand, what lives in the water, and what fish and rods tell each other.
## The host thinks for the fish. Whoever holds a rod decides what happens on its line, because only they feel it without a delay.

const RODS := 4
const FIRST := 6900              # numbers of the rods: below everybody's own ones, above what lies on the table

var kitchen: Kitchen
var rods: Array[FishingRod] = []
var shoal: Shoal
var level := -INF
var _waters: Array[Node] = []


func _ready() -> void:
	var pond: Dictionary = Clearing.camp().get("pond", {})
	if pond.is_empty():                                      # no pond yet in this forest
		return
	level = pond.level
	var line := PackedVector2Array()
	for p: Array in pond.outline:
		line.append(Vector2(p[0], p[1]))
	shoal = Shoal.new()
	shoal.fishing = self
	shoal.live_in(line)
	add_child(shoal)
	for i in RODS:
		var r: FishingRod = kitchen.make("rod", FIRST + i, _stands(i))
		r.fishing = self
		r.shelve(true)
		rods.append(r)


## they lean at the foot of the jetty, side by side
func _stands(i: int) -> Transform3D:
	var j: Dictionary = Clearing.camp().jetty
	var a := Vector2(j.from[0], j.from[1])
	var way := (Vector2(j.to[0], j.to[1]) - a).normalized()
	var side := Vector2(-way.y, way.x)
	var p := a - way * 0.55 + side * (float(j.width) * 0.5 + 0.30 + i * 0.16)
	var b := Basis(Vector3.UP, atan2(-way.x, -way.y)) * Basis(Vector3.BACK, 0.05 * (i - 1.5)) * Basis(Vector3.RIGHT, 1.32)
	return Transform3D(b, Vector3(p.x, kitchen.floor_at(p, -INF) + 0.42, p.y))


func rod(id: int) -> FishingRod:
	var i := id - FIRST
	return rods[i] if i >= 0 and i < rods.size() else null


# ---------------------------------------------------------------- the water

func water_at(p: Vector3) -> float:
	if _waters.is_empty():
		_waters = get_tree().get_nodes_in_group("water")
	var best := -INF
	for w in _waters:
		best = maxf(best, w.water_at(p))
	return best


## what a string or a fish comes to lie on there
func low_at(p: Vector3) -> float:
	var w := water_at(p)
	return w if w > -INF else kitchen.floor_at(Vector2(p.x, p.z), -INF)


func touch(p: Vector3, strong: float) -> void:
	for w in _waters:
		w.touched(p, strong)


# ---------------------------------------------------------------- fish and rods

## how much a fish of this size likes what is in the hood, about 0 to 1.5
func likes(_size: int, _bait: String) -> float:
	return 1.0


func _process(dt: float) -> void:
	if shoal == null:
		return
	if kitchen.host():
		shoal.think(minf(dt, 0.05))
	shoal.show_all(dt)


## the host to whoever holds the rod
func say(r: FishingRod, what: String, i: int, x: float) -> void:
	r.heard(what, i, x)


func landed(r: FishingRod) -> void:
	r.lonely = 0.0
	shoal.scare(Vector2(r.float_at.x, r.float_at.z), 0.9)


func tugged(r: FishingRod) -> void:
	r.lonely += 1.5
	for s in shoal.fish:
		if s.rod == r.id and s.mode == Shoal.ROUND:
			s.t += 0.7


func missed(r: FishingRod) -> void:
	shoal.scare(Vector2(r.float_at.x, r.float_at.z), 1.6)


func hooked(r: FishingRod) -> void:
	var s := shoal.fish[r.number]
	s.mode = Shoal.HOOKED
	s.t = 0.0


func got_away(r: FishingRod) -> void:
	if r.number >= 0:
		shoal._leave(shoal.fish[r.number], true)


func lifted(r: FishingRod, size: int) -> void:
	var s := shoal.fish[r.number]
	s.mode = Shoal.GONE
	s.rod = -1
	s.t = 0.0
	var c: Catch = kitchen.make(Shoal.SIZES[size], kitchen.new_id(), Transform3D(Basis(), r.fish_at))
	c.fishing = self
	c.set_boss(kitchen.me())
	r.catch = c
	r.fill([c] as Array[Item])
