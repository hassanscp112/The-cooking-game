extends "res://input/jobs/cut.gd"
## The cleaver: one heavy chop, for what the kitchen knife is too small for. The same motion as with the knife: aim, press; keep
## pressing and it goes on chopping where you move.
##
## On an animal, a chop near a joint finds the joint, and the whole leg comes off. Anywhere else it goes exactly where you aim.
## A big piece on the board falls in chunks. What is small already is for the knife, see tools.gd.

const JOINT := 0.045             # metres: this close to a joint the cleaver goes into it
const JUMP := 0.55               # what lies around on the board jumps when it hits: metres a second

var _joint := false              # this chop goes into the joint
var _hit_bone := false
var _deep := 0.0


func _init() -> void:
	spot = 0.62
	heelward = 0.115
	tipward = 0.072
	beat = 0.52
	calm = 0.060
	hop = 0.105
	ready = 0.055
	wind = 0.088
	patience = 0.40
	drop = 3.2
	push = 2.6
	rise = 0.85
	pull = 0.085


func title() -> String:
	return "cleave"


func motion() -> String:
	return easiest("side")


func blade() -> String:
	return "cleaver"


func takes(food: Food) -> bool:
	return food.on_body != null or food.volume() > ToolRest.HALF


## across the part: the blade stands square to the way it grows out of the body
func _choose(food: Food) -> void:
	if food == _food:
		return
	super._choose(food)
	var out := _out(food)
	if out.length() > 0.5:                                      # as square as an arm can turn: in a joint that is near enough
		var ahead := (f.cook.facing() * Vector3(-0.30, 0, -1.0)).normalized()
		var off := wrapf(ahead.signed_angle_to(out.normalized().cross(Vector3.UP), Vector3.UP), -PI / 2, PI / 2)
		_blade = ahead.rotated(Vector3.UP, clampf(off, -0.35, 1.30))


## which way the part goes from its joint, flat, in the world
func _out(food: Food) -> Vector3:
	var j: Dictionary = food.traits.get("joint", {})
	return _flat(food.side_from_whole(j.out)) if food.on_body and j.has("out") else Vector3.ZERO


## where the joint is, in the world, or INF
func _joint_of(food: Food) -> Vector3:
	var j: Dictionary = food.traits.get("joint", {})
	if food.on_body == null or not j.has("at"):
		return Vector3.INF
	return food.global_transform * (food.form * ((j.at as Vector3) - food.mid))


func _meant(food: Food, p: Vector3) -> Vector3:
	var j := _joint_of(food)
	_joint = false
	if j != Vector3.INF:
		var n := _blade.cross(Vector3.UP)
		var off := (j - p).dot(n)
		if absf(off) < float(food.traits.joint.get("near", JOINT)) or off * _out(food).dot(n) > 0.0:       # or beyond it, on the animal itself
			_joint = true
			return p + n * off
	return p


## the part the blade hangs over, even if its physics shape ends a little before the joint
func _prey() -> Array[Food]:
	var out := super._prey()
	if _food.on_body:
		out.clear()
		out.append(_food)
	_aside.clear()
	return out


func _start(prey: Array[Food]) -> void:
	_hit_bone = false
	_deep = 0.0
	super._start(prey)
	if _joint:
		_under = []                                             # nothing is cut: it goes between the bones


## the blade is heavy: nothing slows it but a bone
func _sink(dt: float) -> void:
	_deep = clampf((_bite_top - _high) / maxf(0.004, _bite_top - _floor), 0.0, 1.0)
	var speed := push
	if _bone_here():
		if _deep > 0.34 and not _hit_bone:
			_hit_bone = true
			Sfx.play("knife_crack", _at, 0.8, 0.62)
			Sfx.buzz(30)
		if _deep > 0.34 and _deep < 0.62:
			speed = 0.55
	_v = maxf(-speed, _v - pull / maxf(dt, 0.002)) if -_v < speed else minf(-speed, _v + pull * 2.0 / maxf(dt, 0.002))
	_high = maxf(_floor, _high + _v * minf(dt, 0.034))


## does the bone run through this cut?
func _bone_here() -> bool:
	if _joint:
		return true
	var bone: Array = _food.traits.get("bone", [])
	if bone.size() < 2:
		return false
	var n := _food.side_into_whole(_blade.cross(Vector3.UP))
	var d := n.dot(_food.into_whole(_at))
	return (n.dot(bone[0]) - d) * (n.dot(bone[1]) - d) < 0.0


func _knock() -> void:
	if _joint and is_instance_valid(_food) and _food.on_body:
		_cuts().take_off(_food)
	Sfx.play("chop", Vector3(_at.x, _floor, _at.z), 0.9, 0.72)
	Sfx.play("knife_wet", _at, 0.6, 0.8)
	Sfx.buzz(45)
	for it in f.cook.kitchen.items:                               # and everything around it jumps a little
		if it.holders.is_empty() and it.inside == null and not it.freeze and it.mine() and it.mass < 1.0 and absf(it.global_position.y - _floor) < 0.12:
			var far := _flat(it.global_position - _at).length()
			if far < 0.32:
				it.sleeping = false
				it.linear_velocity.y += JUMP * (1.0 - far / 0.32)


## It comes from high up, front first, and lands flat
func _pose() -> Transform3D:
	var tool := f.hand().held
	var e: Array = _cuts().edge_of(tool)
	var up := smoothstep(0.0, hop, _high - _top)
	var nod := -0.50 * up
	var z := -(_blade * cos(nod) + Vector3.DOWN * sin(nod))
	var x := Vector3.UP.cross(z).normalized()
	var own := Basis(Quaternion(((e[1] as Vector3) - (e[0] as Vector3)).normalized(), Vector3.FORWARD))
	var b := Basis(x, z.cross(x), z) * own
	var c := (e[0] as Vector3).lerp(e[1], 0.62)
	return Transform3D(b, Vector3(_at.x, _high, _at.z) - b * c)


func help() -> Item:
	return null if not is_instance_valid(_food) or _food.on_body else super.help()


func near() -> float:
	return 0.62


func _over_slices(_go: Vector3) -> Food:
	return null
