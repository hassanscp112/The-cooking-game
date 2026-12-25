class_name Noodles
extends Node
## Looks after every bundle of noodles: makes them, and tells friends what the hands did with them.

var kitchen: Kitchen
var _puffs: Array[FlourPuff] = []
var _next := 0


func _ready() -> void:
	for i in 2:
		_puffs.append(FlourPuff.new())
		add_child(_puffs[-1])


## noodles hit the table: a slap, and flour flies
func slap(place: Vector3, hard: float, flour: float) -> void:
	Sfx.play("flop", place, clampf(0.35 + hard * 0.3, 0.3, 1.0), 1.15)
	Sfx.play("slap", place, clampf(hard * 0.25, 0.1, 0.6), 1.2)
	Sfx.buzz(int(8 + hard * 10.0))
	if flour > 0.05:
		_puffs[_next].puff(place, minf(1.0, 0.35 + hard * 0.35) * smoothstep(0.0, 0.5, flour))
		_next = (_next + 1) % _puffs.size()


static func at(k: Kitchen) -> Noodles:
	return k.get_node_or_null("Noodles") as Noodles


## New noodles on the table, for everybody. what: {count, length_m, thick_m, wide_m, grams, salt, flour}, all optional.
## Cut noodles are the same thing as pulled ones, only wider than thick
static func make(k: Kitchen, place: Transform3D, what := {}) -> NoodleBundle:
	var n := at(k)
	var id := k.new_id()
	var thick: float = what.get("thick_m", 0.0025)
	var wide: float = maxf(what.get("wide_m", thick), thick)
	var long: float = what.get("length_m", 1.0)
	var grams: float = what.get("grams", 0.0)
	var count: int = what.get("count", 0)
	if count == 0:
		count = maxi(1, roundi((grams if grams > 0.0 else 150.0) / 1.15e6 / (thick * wide * long)))
	if grams == 0.0:
		grams = count * thick * wide * long * 1.15e6
	var with := [count, long, grams, float(what.get("salt", 0.0)), float(what.get("flour", 0.3)), wide / thick, 0.0, 0.0, 0, 0]
	n.say("make", [id, place, with])
	return k.thing(id)


# ---------------------------------------------------------------- the same for everybody

## what the hands do, here and at every friend's table
##   make   [number, place, what is packed in bundle.gd]
##   pull   [number, dough's number, the same]          a cook has it between both hands, the dough is gone
##   fold   [number, how many, how long]
##   hold   [number, how many, how long]                back in one hand
func say(what: String, with: Array) -> void:
	_do(what, with, kitchen.me())
	if kitchen.linked() and multiplayer.get_peers():
		_hear.rpc(what, with)


const NEEDS := {make = 3, pull = 3, fold = 3, hold = 3}


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear(what: String, with: Array) -> void:
	if with.size() == NEEDS.get(what, -1) and with[0] is int:
		_do(what, with, multiplayer.get_remote_sender_id())


func bundle(id: int) -> NoodleBundle:
	return kitchen.thing(id) as NoodleBundle


func _do(what: String, w: Array, who: int) -> void:
	var b := bundle(w[0])
	match what:
		"make", "pull":
			if b or not w[2] is Array:
				return
			var at_ := Transform3D()
			if what == "make":
				at_ = w[1]
			elif kitchen.thing(w[1]):
				at_ = kitchen.thing(w[1]).global_transform
				kitchen.remove_item(w[1])
			b = kitchen.make("noodles", w[0], at_)
			b.set_boss(who)
			b.unpack(var_to_bytes(w[2]))
			b.puller = who if what == "pull" else 0
			b.settle()
		"fold":
			if b and b.puller == who:
				b.folded()
				b.count = clampi(w[1], 1, 2048)
				b.long = clampf(w[2], 0.1, 2.0)
		"hold":
			if b and b.puller == who:
				b.count = clampi(w[1], 1, 2048)
				b.long = clampf(w[2], 0.1, 2.0)
				b.puller = 0
				b.settle()
