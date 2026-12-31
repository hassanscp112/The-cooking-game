class_name Band
extends Node
## Friends on the big map. It is what a kitchen is to core/net.gd (cooks, add_cook, free_seat, whole), so the map is found and joined the same three
## ways: the same Wi-Fi, a code of six digits, Steam. Everybody has the whole land for themselves; only where each one is goes over the line.

signal changed
signal entered(whole: Dictionary)                            # we are on a friend's map now
signal alone(why: String)                                    # and now no more, or it didn't work
signal hour_told(hour: float)

const EVERY := 0.05                                          # seconds between two words
const NAME := "map-1"                                        # only the same version of this map meets

var cooks := {}                                              # number: Fellow, or for oneself a plain Self
var roam: Node
var _since := 0.0
var _hours := 0.0


class Self extends RefCounted:
	var seat := 0
	var title := ""


func _ready() -> void:
	multiplayer.peer_disconnected.connect(drop)
	Net.version = NAME
	Net.kitchen = self
	Net.joined.connect(_in)
	Net.failed.connect(func(why: String) -> void: home(why.replace("kitchen", "map").replace("Kitchen", "Map")))


func _exit_tree() -> void:
	if Net.kitchen == self:
		Net.kitchen = null


func me() -> int:
	return multiplayer.get_unique_id()


func mine() -> Self:
	for c: Object in cooks.values():
		if c is Self:
			return c
	return null


func friends() -> Array[Fellow]:
	var out: Array[Fellow] = []
	for c: Object in cooks.values():
		if c is Fellow:
			out.append(c)
	return out


## our own map, and the doors open
func home(why := "") -> void:
	_clear()
	var open := Net.open()
	add_cook(me(), 0, Net.my_name())
	alone.emit(why if why or open else "Friends can't join right now, but you can explore alone.")


func add_cook(who: int, seat: int, title: String) -> Object:
	drop(who)
	var c: Object
	if who == me():
		c = Self.new()
		c.seat = seat
		c.title = title
	else:
		c = Fellow.new()
		roam.world.add_child(c)
		c.begin(who, seat, title, roam.solids)
	cooks[who] = c
	changed.emit()
	return c


func free_seat() -> int:
	for s in Net.MOST:
		if not cooks.values().any(func(c: Object) -> bool: return c.seat == s):
			return s
	return -1


func drop(who: int) -> void:
	var c: Object = cooks.get(who)
	if c == null:
		return
	cooks.erase(who)
	if c is Fellow:
		c.queue_free()
	changed.emit()


func _clear() -> void:
	for who: int in cooks.keys():
		drop(who)


## what somebody who comes in has to know
func whole() -> Dictionary:
	var out := {cooks = [], hour = roam.hour, at = roam.feet, yaw = roam.yaw}
	for who: int in cooks:
		out.cooks.append([who, cooks[who].seat, cooks[who].title])
	return out


func _in(w: Dictionary) -> void:
	_clear()
	for c: Array in w.cooks:
		add_cook(c[0], c[1], c[2])
	entered.emit(w)


func _process(dt: float) -> void:
	var eye: Vector3 = roam.cam.global_position
	for f in friends():
		f.go_on(dt, eye)
	if multiplayer.get_peers().is_empty() or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED or mine() == null:
		return
	_since += dt
	if _since >= EVERY:
		_since = fmod(_since, EVERY)
		var h: Horse = roam.horse
		_hear.rpc(roam.feet, h.dir(h.yaw) * h.speed if roam.riding else roam.going, roam.yaw, roam.pitch, roam.riding, h.position, h.yaw, h.speed, h._turning)
	_hours -= dt
	if Net.hosting and _hours <= 0.0:                        # everybody has the same sun
		tell_hour()


func tell_hour() -> void:
	_hours = 5.0
	if multiplayer.get_peers():
		_hear_hour.rpc(roam.hour)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _hear(at: Vector3, going: Vector3, yaw: float, pitch: float, riding: bool, horse: Vector3, horse_yaw: float, speed: float, turning: float) -> void:
	var f := cooks.get(multiplayer.get_remote_sender_id()) as Fellow
	if f and at.is_finite() and going.is_finite() and horse.is_finite() and is_finite(yaw + pitch + horse_yaw + speed + turning):
		f.tell({at = at, going = going, yaw = yaw, pitch = pitch, riding = riding, horse = [horse, horse_yaw, speed, turning]})


@rpc("any_peer", "unreliable_ordered", "call_remote", 2)
func _hear_hour(hour: float) -> void:
	if is_finite(hour):
		_hours = 5.0
		hour_told.emit(fposmod(hour, 24.0))
