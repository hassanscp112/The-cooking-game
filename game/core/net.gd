extends Node
## Friends in one kitchen. For this test they find each other on the same Wi-Fi.
## Everything else in the game only sees Godot's own multiplayer, so a service such as Epic's,
## for playing with friends far away, can replace this file later without touching the kitchen.

signal joined(whole: Dictionary)
signal failed(why: String)
signal lost
signal found_changed

const PORT := 47800
const SHOUT := 47790
const TRIES := 4
const MOST := 4
const VERSION := "hands-2"

var kitchen: Kitchen
var hosting := false
var online := false              # connected to somebody else's kitchen
var port := 0
var address := ""
var found := {}                  # "ip:port" -> {name, cooks, seen}
var searching := false
var _ear: PacketPeerUDP
var _mouth: PacketPeerUDP
var _tick := 0.0
var _sweep := 0
var _again := 0                  # attempts to come back after a cut
var _wait := 0.0
var _awake := 0


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_door)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_cut)
	multiplayer.peer_connected.connect(func(who: int) -> void:
		if hosting:                                          # notice within seconds when a friend's phone sleeps
			(multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(who).set_timeout(0, 2500, 6000))


func my_name() -> String:
	Settings.begin()
	if Settings.now.name != "":
		return Settings.now.name
	var n := OS.get_model_name()
	if n == "" or n == "GenericDevice":
		n = OS.get_environment("COMPUTERNAME") if OS.get_environment("COMPUTERNAME") else OS.get_environment("HOSTNAME")
	return (n if n else "Cook").substr(0, 24)


## the part of the address friends type by hand if the list stays empty
func number() -> String:
	var a := _own()
	return a[0].get_slice(".", 3) if a else ""


func _own() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)):
			out.append(a)
	out.sort_custom(func(x: String, _y: String) -> bool: return x.begins_with("192.168."))
	return out


# ------------------------------------------------------------ opening the kitchen

func open() -> bool:
	shut()
	for i in TRIES:
		var p := ENetMultiplayerPeer.new()
		if p.create_server(PORT + i, MOST - 1, 6) == OK:
			multiplayer.multiplayer_peer = p
			port = PORT + i
			hosting = true
			break
	if not hosting:
		return false
	for i in TRIES:
		_ear = PacketPeerUDP.new()
		if _ear.bind(SHOUT + i) == OK:
			return true
	_ear = null
	return true


func shut() -> void:
	if _ear:
		_ear.close()
		_ear = null
	hosting = false
	online = false
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


# ------------------------------------------------------------ looking for kitchens

func search(on: bool) -> void:
	searching = on
	if on and _mouth == null:
		_mouth = PacketPeerUDP.new()
		_mouth.bind(0)
		_mouth.set_broadcast_enabled(true)
		_tick = 0.0
		_sweep = 0
	elif not on and _mouth:
		_mouth.close()
		_mouth = null
		found.clear()


func _process(dt: float) -> void:
	var now := Time.get_ticks_msec()
	if online and _awake > 0 and now - _awake > 4000:         # the phone slept: don't wait to find out, go back in
		_on_cut()
	_awake = now
	_answer()
	_look(dt)
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_knock_again()


func _answer() -> void:
	while _ear and _ear.get_available_packet_count() > 0:
		var p := _ear.get_packet().get_string_from_utf8()
		if p == "COOK?" + VERSION:
			_ear.set_dest_address(_ear.get_packet_ip(), _ear.get_packet_port())
			var cooks := kitchen.cooks.size() if kitchen else 1
			_ear.put_packet(("COOK!%s|%d|%d|%s" % [VERSION, port, cooks, my_name().replace("|", " ")]).to_utf8_buffer())


func _look(dt: float) -> void:
	if _mouth == null:
		return
	_tick -= dt
	if _tick <= 0.0:
		_tick = 1.5
		for i in TRIES:
			_mouth.set_dest_address("255.255.255.255", SHOUT + i)
			_mouth.put_packet(("COOK?" + VERSION).to_utf8_buffer())
	# some phones and routers swallow shouts, so also ask every neighbour quietly, a few each frame
	var own := _own()
	if own:
		for k in 6:
			var ip := "%s.%d" % [".".join(own[(_sweep / 254) % own.size()].split(".").slice(0, 3)), _sweep % 254 + 1]
			_mouth.set_dest_address(ip, SHOUT)
			_mouth.put_packet(("COOK?" + VERSION).to_utf8_buffer())
			_sweep += 1
	var changed := false
	while _mouth.get_available_packet_count() > 0:
		var w := _mouth.get_packet().get_string_from_utf8().split("|")
		var ip := _mouth.get_packet_ip()
		if w.size() == 4 and w[0] == "COOK!" + VERSION and ip != "" and not (hosting and int(w[1]) == port and ip in own):
			var k := "%s:%d" % [ip, int(w[1])]
			changed = changed or not found.has(k) or found[k].cooks != int(w[2])
			found[k] = {name = w[3].substr(0, 24), cooks = int(w[2]), seen = Time.get_ticks_msec()}
	for k in found.keys():
		if Time.get_ticks_msec() - found[k].seen > 9000:
			found.erase(k)
			changed = true
	if changed:
		found_changed.emit()


# ------------------------------------------------------------ going to a friend

## `where` is "ip:port", a whole address, or only the friend's number
func join(where: String) -> void:
	where = where.strip_edges()
	if where.is_valid_int() and _own():
		where = ".".join(_own()[0].split(".").slice(0, 3)) + "." + where
	if not ":" in where:
		where += ":%d" % PORT
	address = where
	_again = 0
	_connect()


func _connect() -> void:
	shut()
	var p := ENetMultiplayerPeer.new()
	if p.create_client(address.get_slice(":", 0), int(address.get_slice(":", 1)), 6) != OK:
		_on_failed()
		return
	multiplayer.multiplayer_peer = p
	p.get_peer(1).set_timeout(0, 2500, 6000)


func _on_door() -> void:
	_enter.rpc_id(1, VERSION, my_name())


@rpc("any_peer", "reliable")
func _enter(version: String, who_name: String) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not hosting or kitchen.cooks.has(who):
		return
	if version != VERSION:
		_no.rpc_id(who, "Both devices need the same version of the game.")
		return
	var seat := kitchen.free_seat()
	if seat < 0:
		_no.rpc_id(who, "That kitchen is full.")
		return
	kitchen.add_cook(who, seat, who_name.substr(0, 24))
	_come_in.rpc_id(who, kitchen.whole())
	for p in multiplayer.get_peers():
		if p != who:
			_one_more.rpc_id(p, who, seat, who_name.substr(0, 24))


@rpc("authority", "reliable")
func _no(why: String) -> void:
	_again = 99
	shut()
	failed.emit(why)


@rpc("authority", "reliable")
func _come_in(whole: Dictionary) -> void:
	online = true
	_again = 0
	joined.emit(whole)


@rpc("authority", "reliable")
func _one_more(who: int, seat: int, title: String) -> void:
	if kitchen and not kitchen.cooks.has(who):
		kitchen.add_cook(who, seat, title)


func _on_failed() -> void:
	if _again > 0 and _again < 8:
		_wait = 1.5
	else:
		shut()
		failed.emit("The kitchen is gone." if _again > 0 else "Nobody answered. Are both on the same Wi-Fi?")


## a call, a locked screen, a weak signal: keep trying to come back for a while
func _on_cut() -> void:
	online = false
	_again = 1
	_wait = 0.5
	lost.emit()


func _knock_again() -> void:
	_again += 1
	_connect()


func give_up() -> void:
	_again = 99
	_wait = 0.0
	if hosting and multiplayer.get_peers():
		_bye.rpc()
		await get_tree().create_timer(0.2).timeout            # let it leave the house
	shut()


@rpc("authority", "reliable")
func _bye() -> void:
	_no("Your friend closed the kitchen.")
