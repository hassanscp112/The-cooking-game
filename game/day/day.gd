class_name Day
extends Node
## The clock of the place. The hour is one number, the same for everybody: the host's counts, friends get it when they come and every few
## seconds after that. It never stops anybody from cooking. A piece of the kitchen that brings itself, see core/plugs.gd.
##   Day.hour            0 to 24          Day.number      the first day is 1          Day.part()     "morning", "day", "evening" or "night"
##   began(part)         one of them begins              dawned(number)  a new day   to_morning()    the night passes in a few seconds
## look/hours.gd says what each hour looks like.

signal began(part: String)
signal dawned(number: int)

## when each part begins and how many real minutes it lasts. The evening by the fire gets the most
const PARTS := {"morning": [5.5, 4.0], "day": [9.5, 6.0], "evening": [16.0, 7.0], "night": [22.0, 3.0]}
const FIRST := 7.2                                           # the hour a new game begins: the sun has just come through the trees
const TITLE := 18.7                                          # and the one behind the title
const SAY := 10.0                                            # seconds between two messages from the host
const RUSH := 6.0                                            # seconds a night takes when nobody wants to wait for it
const SPIN := 1.6                                            # hours a second while the host holds T: for looking at the hours, not part of the game

static var hour := TITLE
static var number := 1
var kitchen: Kitchen
var running := false                                         # it begins when somebody cooks
var _say := SAY
var _rush := 0.0                                             # hours each second, while the night flies by
var _spins := false
var _behind := 0.0                                           # what a friend's clock still has to catch up, in hours


static func part_at(h: float) -> String:
	h = fposmod(h, 24.0)
	var now := "night"
	for p: String in PARTS:
		if h >= PARTS[p][0]:
			now = p
	return now if h >= PARTS.morning[0] else "night"


static func part() -> String:
	return part_at(hour)


## how fast the hours go now, in hours each real second
static func pace_at(h: float) -> float:
	var all := PARTS.keys()
	var i := all.find(part_at(h))
	return fposmod(PARTS[all[(i + 1) % all.size()]][0] - PARTS[all[i]][0], 24.0) / (PARTS[all[i]][1] * 60.0)


func _ready() -> void:
	var v: Node = load("res://day/voices.gd").new()
	v.name = "Voices"
	add_child(v)


func _process(dt: float) -> void:
	_who_throws_a_shade()
	if not running:
		return
	if kitchen.cooks.is_empty():                             # back to the title
		running = false
		set_to(TITLE, 1)
		return
	var spin := OS.has_feature("editor") and Input.is_physical_key_pressed(KEY_T) and kitchen.host()      # only for whoever builds the game, never for a player
	if spin != _spins:
		_spins = spin
		_rush = SPIN if spin else 0.0
		_tell()
	var step := (_rush if _rush > 0.0 else pace_at(hour)) * dt
	if _behind != 0.0:                                       # it runs a little faster or slower until both agree, and never jumps
		var more := clampf(_behind, -step * 0.5, maxf(step, absf(_behind) * dt))
		_behind -= more
		step += more
	_on(step)
	_say -= dt
	if _say <= 0.0:
		_tell()


## the host's word to all friends
func _tell() -> void:
	_say = SAY
	if kitchen and kitchen.host() and kitchen.linked() and multiplayer.get_peers():
		_it_is.rpc(hour, number, _rush)


func _on(step: float) -> void:
	var was := part()
	hour += step
	if hour >= 24.0:
		hour -= 24.0
	if part() != was:
		if part() == "morning":
			number += 1
			_rush = SPIN if _spins else 0.0
			_tell()
			dawned.emit(number)
		began.emit(part())


## the night is over in a few seconds. Only the host's word counts; a friend asks for it
func to_morning() -> void:
	if kitchen and not kitchen.host():
		if kitchen.linked():
			_ask_morning.rpc_id(1)
		return
	_rush = maxf(fposmod(PARTS.morning[0] - hour, 24.0), 0.5) / RUSH
	_tell()


@rpc("any_peer", "reliable")
func _ask_morning() -> void:
	if kitchen.host():
		to_morning()


@rpc("authority", "reliable")
func _it_is(h: float, n: int, rush: float) -> void:
	_rush = rush
	var off := _age(h, n) - _age(hour, number)
	if absf(off) > 1.0:                                      # it slept, or was somewhere else altogether
		set_to(h, n)
	else:
		_behind = off


## hours since the very first morning. A day ends when the next morning begins, not at midnight
static func _age(h: float, n: int) -> float:
	return n * 24.0 + fposmod(h - PARTS.morning[0], 24.0)


## puts the clock to this hour at once, for a new game, a saved one or a test
func set_to(h: float, n := number) -> void:
	hour = fposmod(h, 24.0)
	number = n
	_behind = 0.0


func pack() -> Array:
	return [hour, number, _rush]


func unpack(w: Array) -> void:
	set_to(w[0], w[1])
	_rush = w[2]
	running = true


func tidy() -> void:
	set_to(FIRST, 1)
	_rush = 0.0
	_tell()


## everybody about, for the ground: see past_people() in look/evening.gdshaderinc
func _who_throws_a_shade() -> void:
	var all := PackedVector4Array()
	if kitchen:
		for c: Cook in kitchen.cooks.values():
			var feet: float = c.stride.feet if c.local else kitchen.floor_at(c.place, c.head.y - 1.0)
			all.append(Vector4(c.place.x, feet, c.place.y, maxf(c.head.y - feet, 0.8) + 0.10))
		var g := kitchen.get_node_or_null("Guests")
		if g:
			for t: Traveler in g.who.values():
				if t.puppet and t.visible:
					var top: Vector3 = t.puppet.bones.global_transform * t.puppet.place[t.puppet.at.head]
					var low := Clearing.high(Vector2(top.x, top.z))
					all.append(Vector4(top.x, low, top.z, maxf(top.y - low, 0.3) + 0.22))
		for p in kitchen.parts:
			if p.has_method("shades"):                              # who else is that big, a horse for example
				all.append_array(p.shades())
	Night.people = all
