class_name AnimalPots
extends RefCounted
## A whole animal in a pot. It leans a little, its legs up along the wall, and swims there as one thing until somebody lifts it out; its parts cook each for
## itself, see liquid/stew.gd and cooking/morsels.gd. In a pot without soup it lies on the bottom and browns. Whatever soup comes later finds it there.

const LEANS := 0.30              # radians, its breast up and its shanks down in the soup: so a bird fits where it would never lie flat
const SLIM := 0.80               # its shanks are thin and high: only so much of its length has to go between the walls
const FALLS := 0.35              # seconds on its way down, until friends hear of it


## half its size, without the room that its simple body leaves out
static func half(a: Animal) -> Vector3:
	return (a.card.solid[0].half as Vector3) / Vector3(0.74, 0.93, 0.90)


## does this pot take it?
static func fits(a: Animal, v: Item) -> bool:
	if v == null or not v.is_vessel() or v.card.has("pool") or a.card.has("flat"):
		return false
	var h := Hollow.of(v)
	if h == null:
		return false
	var s := half(a)
	return s.z <= h.brim.x and s.z * SLIM <= h.at(h.bottom + s.y) and s.y * 1.2 < h.brim.y - h.bottom


## a sheep lies level in the big pot and high in its soup, so that its legs are seen: only its back in the water is a fish
static func leans(a: Animal) -> float:
	return LEANS if half(a).z < 0.25 else 0.05


## how it lies in there
static func leaning(yaw: float, much := LEANS) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, much)


## held over the opening, ready to be let go
static func over(a: Animal, v: Item, b: Basis, rim: float) -> Transform3D:
	var mid := b * (a.card.solid[0].box as Vector3)
	return Transform3D(b, Vector3(v.global_position.x - mid.x, rim + half(a).y * 0.7 + 0.015 - mid.y, v.global_position.z - mid.z))


## on the bottom of a pot without soup
static func rests(a: Animal, v: Item) -> Transform3D:
	var b := leaning(a.global_basis.get_euler().y, leans(a))
	var mid := b * (a.card.solid[0].box as Vector3)
	return Transform3D(b, v.global_position + Vector3(0, Hollow.of(v).bottom + half(a).y * 1.05, 0) - mid)


## the pot it was let go over, or null
static func under(a: Animal) -> Item:
	var p := a.global_transform * (a.card.solid[0].box as Vector3)
	var v := a.kitchen.vessel_at(p, a)
	return v if fits(a, v) and Vector2(p.x - v.global_position.x, p.z - v.global_position.z).length() < v.round_part() * 0.8 and p.y < a.kitchen.rim_of(v) + 0.45 else null


## So much of the pot it and big pieces of meat take, and how high up: the soup rises. Not so far that it runs over at once
static func room(v: Item, all: Array, soups: Liquids) -> Vector2:
	var h := Hollow.of(v)
	if h == null or not soups.brews.has(v.id):
		return Vector2.ZERO
	var ml := 0.0
	var top := 0.0
	for a: Item in all:
		var kilos: float = (a as Animal).kilos() if a is Animal else a.mass
		var r: float = half(a).y if a is Animal else (a as Food).thin() * 0.5
		ml += kilos * 950.0 * h.more
		top = maxf(top, a.global_position.y - v.global_position.y + r)
	return Vector2(minf(ml, maxf(0.0, h.keeps(0.0) * 0.97 - soups.brews[v.id].amount())), top)
