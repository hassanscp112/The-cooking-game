class_name Shades
extends Node
## Who throws a shade into the lamp over the counter. That lamp draws everything in its light once more, and a weak phone feels it. What lies there flat, is tiny,
## inside of a pot or far behind the cook has a shade nobody sees: it throws one only while it moves or somebody holds it.

const FLAT := 0.034              # metres. A knife, a spoon, a leaf, a plate; a carrot still has one
const TINY := 0.056              # and so long at most: a walnut, a clove
const FAR := 2.1                 # metres from under the lamp: past both ends of the counter, and the tables behind the cook
const SPECK := 100.0             # so many times its own length away a thing is only three pixels long: nobody sees it from there on, and it isn't drawn
const AT_ONCE := 12              # looked at in one frame, so everybody has their turn twice in a second

var kitchen: Kitchen
var _turn := 0
var _off := {}                   # number of a thing: true. Those I switched off
var _seen := {}                  # number of a thing: where it was the last time


func _process(_dt: float) -> void:
	var items := kitchen.items
	if items.is_empty():
		return
	for i in mini(AT_ONCE, items.size()):
		_turn = (_turn + 1) % items.size()
		_look_at(items[_turn])


func _look_at(it: Item) -> void:
	var at := it.global_transform
	var calm: bool = _seen.has(it.id) and _seen[it.id].is_equal_approx(at)
	if not _seen.has(it.id) or _seen[it.id].origin.distance_squared_to(at.origin) > 0.0025:      # new, or somewhere else: perhaps cut meanwhile
		_speck(it)
	_seen[it.id] = at
	var off := it.holders.is_empty() and (it.inside != null and it.inside.is_vessel() or calm and (_far(at.origin) or _flat(it)))
	if off == _off.has(it.id):
		return
	if not off:
		back(it)
	elif it.skin and it.skin.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		_off[it.id] = true
		it.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## somebody takes it, or it is on its way again
func back(it: Item) -> void:
	if _off.erase(it.id) and is_instance_valid(it.skin):
		it.skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## it is gone from the kitchen
func forget(id: int) -> void:
	_off.erase(id)
	_seen.erase(id)


## a whole station that stands away from the counter never moves there: called once, when it has built itself
func station(part: Node) -> void:
	await get_tree().create_timer(0.5).timeout
	if not is_instance_valid(part) or not part.is_inside_tree():      # taken away again meanwhile: a new cart starts empty
		return
	for g: GeometryInstance3D in part.find_children("*", "GeometryInstance3D", true, false):
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and _far((g.global_transform * g.get_aabb()).get_center()):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _far(p: Vector3) -> bool:
	return Vector2(p.x, p.z).length_squared() > FAR * FAR


func _flat(it: Item) -> bool:
	if it.skin == null or it.skin.mesh == null:
		return false
	var size := (Transform3D(it.skin.global_basis) * it.skin.get_aabb()).size
	return size.y < FLAT or size[size.max_axis_index()] < TINY


func _speck(it: Item) -> void:
	if it.skin and it.skin.mesh:
		var size := it.skin.get_aabb().size * it.skin.global_basis.get_scale()
		it.skin.visibility_range_end = maxf(size[size.max_axis_index()] * SPECK, 3.0) * Fineness.reach
