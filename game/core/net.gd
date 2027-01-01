extends Node
## Friends in one kitchen. It has three doors, open at the same time (core/doors.gd):
##   - the same Wi-Fi: friends see the kitchen in a list, or type its short number. Works without internet.
##   - the internet (core/far.gd): opens by itself a few seconds later and gives the kitchen a code of six digits.
##     Without the online add-on, its keys or a connection, this door stays shut and everything else goes on.
##   - Steam (core/pals.gd), on a PC where it is running: friends see the kitchen in the same list, or get an invitation.
## Everything else in the game only sees Godot's own multiplayer, with the host as number 1.

signal joined(whole: Dictionary)
signal failed(why: String)
signal lost
signal found_changed
signal asked(where: String)          # said yes to an invitation in Steam: `join` this
signal invited(title: String, where: String)
signal strange(who_name: String)     # somebody with another version of the game knocked at this kitchen
signal code_changed                  # `code` or `reaching` is different now

const PORT := 47800
const SHOUT := 47790
const TRIES := 4
const MOST := 4
const VERSION := "hands-26"
const OTHERS := "Both need the same version of the game."
const DIGITS := 6                    # a number this long is a code for the internet, shorter ones are Wi-Fi numbers
const PATIENCE := 15.0               # seconds until a friend far away counts as not answering

var version := VERSION
var kitchen: Kitchen
var hosting := false
var online := false              # connected to somebody else's kitchen
var port := 0
var address := ""
var found := {}                  # "ip:port" or "steam:LOBBY" -> {name, cooks, seen}
var searching := false
var code := ""                   # six digits to read out to friends far away; also known to friends who are in
var reaching := false            # the internet door is being opened for the first time
var far: Node
var pals: Pals
var _near := {}                  # the ones on this Wi-Fi
var _ear: PacketPeerUDP
var _mouth: PacketPeerUDP
const ASK_AGAIN := 60000                                 # milliseconds until this machine's own address in the house is asked for again
var _mine: Array[String] = []
var _asked := 0
var _tick := 0.0
var _sweep := 0
var _again := 0                  # attempts to come back after a cut
var _wait := 0.0
var _was := 0                    # this device's number in the friend's kitchen before the cut
var _awake := 0
var _settled := 0                # until then this device may stand still: it is building the friend's kitchen
var _house := 0                  # goes up whenever a kitchen is opened, left or knocked at, so late answers are ignored
var _doors: Doors
var _far_door: MultiplayerPeer
var _pals_door: MultiplayerPeer
var _told := 0                   # how many cooks Steam friends see in the list
var _far_who := ""               # the device to call again after a cut
var _knock := 0.0                # time left for a friend far away to answer
var _off := false                # it is another version: only knocks, so that the host hears of it too
var _spare := ""                 # a Wi-Fi friend can come back through the internet with this code


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_door)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_cut)
	multiplayer.peer_connected.connect(func(who: int) -> void:
		if hosting:                                          # notice within seconds when a friend's phone sleeps
			var way := _doors.way(who) as ENetMultiplayerPeer
			if way:
				_patient(way.get_peer(who)))
	if OS.has_feature("editor") and OS.has_environment("COOKING_VERSION"):       # for tests
		version = OS.get_environment("COOKING_VERSION")
	far = _make_far()
	add_child(far)
	far.sign_down.connect(_sign_again)
	pals = Pals.new()
	add_child(pals)
	pals.sign_down.connect(func() -> void: if hosting: _open_pals(_house))
	pals.found_changed.connect(_gather)
	pals.asked.connect(func(lobby: int) -> void: asked.emit(Pals.WAY + str(lobby)))
	pals.invited.connect(func(title: String, lobby: int) -> void: invited.emit(title, Pals.WAY + str(lobby)))


## Whoever comes in builds the whole kitchen first, and a weak phone stands still for seconds while it does. Nobody hangs up on them then
func _patient(line: ENetPacketPeer) -> void:
	line.set_timeout(0, 15000, 25000)
	line.throttle_configure(5000, 32, 0)                     # else, whenever one machine stumbles, half a second of steps is dropped on purpose and the friend stands still. It tells the other side too
	await get_tree().create_timer(20.0).timeout
	if line.get_state() == ENetPacketPeer.STATE_CONNECTED:
		line.set_timeout(0, 2500, 6000)


## tests put a pretended internet here
func _make_far() -> Node:
	var other := OS.get_environment("COOKING_FAR") if OS.has_feature("editor") else ""
	return load(other).new() if other else Far.new()


func my_name() -> String:
	Settings.begin()
	if Settings.now.name != "":
		return Settings.now.name
	if pals and pals.title():
		return pals.title().replace("|", " ").substr(0, 24)
	var n := OS.get_model_name()
	if n == "" or n == "GenericDevice":
		n = OS.get_environment("COMPUTERNAME") if OS.get_environment("COMPUTERNAME") else OS.get_environment("HOSTNAME")
	return (n if n else "Cook").substr(0, 24)


## the part of the address friends type by hand if the list stays empty
func number() -> String:
	var a := _own()
	return a[0].get_slice(".", 3) if a else ""


## Windows takes a good while to answer, so it isn't asked in every picture
func _own() -> Array[String]:
	if _asked and Time.get_ticks_msec() - _asked < ASK_AGAIN:
		return _mine
	_asked = maxi(Time.get_ticks_msec(), 1)
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)):
			out.append(a)
	out.sort_custom(func(x: String, _y: String) -> bool: return x.begins_with("192.168."))
	_mine = out
	return out


# ------------------------------------------------------------ opening the kitchen

func open() -> bool:
	shut()
	_doors = Doors.hosting()
	for i in TRIES:
		var p := ENetMultiplayerPeer.new()
		if p.create_server(PORT + i, MOST - 1, 6) == OK:
			_doors.open(p, false)
			port = PORT + i
			break
	if _doors.doors.is_empty() and not far.can() and not pals.can():
		return false
	hosting = true
	multiplayer.multiplayer_peer = _doors
	if far.can():
		_open_far(_house)
	if pals.can():
		_open_pals(_house)
	if _doors.doors.is_empty():
		return true
	for i in TRIES:
		_ear = PacketPeerUDP.new()
		if _ear.bind(SHOUT + i) == OK:
			return true
	_ear = null
	return true


## the internet door: opens while the cooking goes on, and is tried again as long as the kitchen is open
func _open_far(house: int) -> void:
	var pause := 10.0
	reaching = true
	code_changed.emit()
	while house == _house:
		if _far_door == null or not _doors.has(_far_door) or _far_door.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			if _far_door:
				_doors.shut(_far_door)
			_far_door = null
			var p: MultiplayerPeer = await far.open(my_name())
			if house != _house:
				if p:
					p.close()
				return
			if p:
				_far_door = p
				_doors.open(p, true)
		if _far_door:
			var c: String = await far.put_sign(_last_code, version)
			if house != _house:
				return
			if c:
				_last_code = c
				_know_code(c)
				return
		_know_code("")
		await get_tree().create_timer(pause).timeout
		pause = minf(pause * 2.0, 60.0)


## the door for friends on Steam, tried again in the same way
func _open_pals(house: int) -> void:
	var pause := 10.0
	while house == _house:
		if _pals_door == null or not _doors.has(_pals_door) or _pals_door.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			if _pals_door:
				_doors.shut(_pals_door)
			_pals_door = pals.open()
			if _pals_door:
				_doors.open(_pals_door, true, Pals.CHANNELS)
		if _pals_door:
			_told = 1
			if await pals.put_sign(my_name(), version):
				return
		await get_tree().create_timer(pause).timeout
		pause = minf(pause * 2.0, 60.0)


var _last_code := ""                 # the same kitchen keeps its code after a cut


func _know_code(c: String) -> void:
	reaching = false
	code = c
	code_changed.emit()
	if hosting and multiplayer.get_peers():
		_hear_code.rpc(c)


@rpc("authority", "reliable")
func _hear_code(c: String) -> void:
	code = c
	if c:
		_spare = c
	code_changed.emit()


func _sign_again() -> void:
	if hosting:
		code = ""
		_open_far(_house)


func shut() -> void:
	_house += 1
	_knock = 0.0
	if hosting:
		far.take_sign()
	_far_door = null
	pals.leave()
	_pals_door = null
	if code or reaching:
		code = ""
		reaching = false
		code_changed.emit()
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
	pals.search(on)
	if on and _mouth == null:
		_asked = 0                                       # the Wi-Fi may be another one by now
		_mouth = PacketPeerUDP.new()
		_mouth.bind(0)
		_mouth.set_broadcast_enabled(true)
		_tick = 0.0
		_sweep = 0
	elif not on and _mouth:
		_mouth.close()
		_mouth = null
		_near.clear()
		found.clear()


func _process(dt: float) -> void:
	var now := Time.get_ticks_msec()
	var nap := (Doors.QUIET - 2.0) * 1000.0 if multiplayer.multiplayer_peer is Doors else 4000.0      # the internet doors wait longer for a friend than the Wi-Fi
	if online and _awake > 0 and now - _awake > nap and now > _settled:          # the phone slept: don't wait to find out, go back in
		_on_cut()
	_awake = now
	_answer()
	_look(dt)
	if hosting and _pals_door and kitchen and kitchen.cooks.size() != _told and pals.can_invite():
		_told = kitchen.cooks.size()
		pals.tell_cooks(_told)
	if _knock > 0.0:
		_knock -= dt
		if _knock <= 0.0:
			_on_failed()
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_knock_again()


func _answer() -> void:
	while _ear and _ear.get_available_packet_count() > 0:
		var p := _ear.get_packet().get_string_from_utf8()
		if p == "COOK?" + version:
			_ear.set_dest_address(_ear.get_packet_ip(), _ear.get_packet_port())
			var cooks := kitchen.cooks.size() if kitchen else 1
			_ear.put_packet(("COOK!%s|%d|%d|%s" % [version, port, cooks, my_name().replace("|", " ")]).to_utf8_buffer())


func _look(dt: float) -> void:
	if _mouth == null:
		return
	_tick -= dt
	if _tick <= 0.0:
		_tick = 1.5
		for i in TRIES:
			_mouth.set_dest_address("255.255.255.255", SHOUT + i)
			_mouth.put_packet(("COOK?" + version).to_utf8_buffer())
	# some phones and routers swallow shouts, so also ask every neighbour quietly, a few each frame
	var own := _own()
	if own:
		for k in 6:
			var ip := "%s.%d" % [".".join(own[(_sweep / 254) % own.size()].split(".").slice(0, 3)), _sweep % 254 + 1]
			_mouth.set_dest_address(ip, SHOUT)
			_mouth.put_packet(("COOK?" + version).to_utf8_buffer())
			_sweep += 1
	var changed := false
	while _mouth.get_available_packet_count() > 0:
		var w := _mouth.get_packet().get_string_from_utf8().split("|")
		var ip := _mouth.get_packet_ip()
		if w.size() == 4 and w[0] == "COOK!" + version and ip != "" and not (hosting and int(w[1]) == port and ip in own):
			var k := "%s:%d" % [ip, int(w[1])]
			changed = changed or not _near.has(k) or _near[k].cooks != int(w[2])
			_near[k] = {name = w[3].substr(0, 24), cooks = int(w[2]), seen = Time.get_ticks_msec()}
	for k in _near.keys():
		if Time.get_ticks_msec() - _near[k].seen > 9000:
			_near.erase(k)
			changed = true
	if changed:
		_gather()


## one list of both. A friend on Steam who is on this Wi-Fi too stands in it once
func _gather() -> void:
	if not searching:
		return
	found = _near.duplicate()
	var here := _near.values().map(func(f: Dictionary) -> String: return f.name)
	for k: String in pals.found:
		if pals.found[k].name not in here:
			found[k] = pals.found[k]
	found_changed.emit()


# ------------------------------------------------------------ going to a friend

## `where` is a code of six digits, a kitchen from the list ("ip:port" or "steam:LOBBY"), a whole address, or only the short Wi-Fi number
func join(where: String) -> void:
	where = where.replace(" ", "").replace("-", "")
	_far_who = ""
	_spare = ""
	_was = 0
	if where.is_valid_int() and where.length() == DIGITS or where.begins_with(Pals.WAY):
		address = where
	else:
		if where.is_valid_int() and _own():
			where = ".".join(_own()[0].split(".").slice(0, 3)) + "." + where
		if not ":" in where:
			where += ":%d" % PORT
		address = where
	_again = 0
	_connect()


## stops knocking
func cancel() -> void:
	_again = 0
	_wait = 0.0
	shut()


func _connect() -> void:
	shut()
	_off = false
	if address.begins_with(Pals.WAY):
		_connect_pals(int(address.trim_prefix(Pals.WAY)))
		return
	if not ":" in address:
		_connect_far(address)
		return
	var p := ENetMultiplayerPeer.new()
	if p.create_client(address.get_slice(":", 0), int(address.get_slice(":", 1)), 6) != OK:
		_on_failed()
		return
	multiplayer.multiplayer_peer = p
	p.get_peer(1).set_timeout(0, 2500, 6000)


func _connect_far(digits: String) -> void:
	var house := _house
	if not far.can():
		_on_failed("This copy can't play online yet.")
		return
	_knock = PATIENCE if _again == 0 else PATIENCE / 2.0
	if _again == 3:                                          # doesn't answer: is the sign still up?
		_far_who = ""
	if _far_who == "":
		var it: Dictionary = await far.find(digits, my_name())
		if house != _house:
			return
		if it.has("why"):
			_on_failed(it.why)
			return
		if it.version != version:
			_again = 99
			_off = true
			_knock = 6.0
		_far_who = it.who
	elif not await far.sign_in(my_name()):
		if house == _house:
			_on_failed(Far.NO_NET)
		return
	if house != _house:
		return
	var p: MultiplayerPeer = far.call_up(_far_who)
	if p == null:
		_on_failed()
		return
	_doors = Doors.new()
	_doors.open(p, true)
	multiplayer.multiplayer_peer = _doors


func _connect_pals(lobby: int) -> void:
	var house := _house
	_knock = PATIENCE + 5.0
	var it: Dictionary = await pals.enter(lobby)
	if house != _house:
		return
	if it.has("why"):
		_on_failed(it.why)
		return
	if it.version != version:
		_again = 99
		_off = true
		_knock = 6.0
	var p := pals.call_up(it.who)
	if p == null:
		_on_failed()
		return
	_doors = Doors.new()
	_doors.open(p, true, Pals.CHANNELS)
	multiplayer.multiplayer_peer = _doors


func _on_door() -> void:
	var p := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if p:
		_patient(p.get_peer(1))
	_enter.rpc_id(1, version, my_name(), _was)


@rpc("any_peer", "reliable")
func _enter(theirs: String, who_name: String, was := 0) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not hosting or kitchen.cooks.has(who):
		return
	if theirs != version:
		_no.rpc_id(who, OTHERS)
		strange.emit(who_name.substr(0, 24))
		return
	if was > 1 and was != who and kitchen.cooks.has(was):    # back before anybody noticed they were gone: their old self gives up its place
		_doors.forget(was)
	var seat := kitchen.free_seat()
	if seat < 0:
		_no.rpc_id(who, "That kitchen is full.")
		return
	kitchen.add_cook(who, seat, who_name.substr(0, 24))
	_come_in.rpc_id(who, small(kitchen.whole()))
	_hear_code.rpc_id(who, code)
	for p in multiplayer.get_peers():
		if p != who:
			_one_more.rpc_id(p, who, seat, who_name.substr(0, 24))


@rpc("authority", "reliable")
func _no(why: String) -> void:
	_again = 99
	shut()
	failed.emit(why)


@rpc("authority", "reliable")
func _come_in(whole: PackedByteArray) -> void:
	online = true
	_was = multiplayer.get_unique_id()
	_knock = 0.0
	_again = 0
	joined.emit(large(whole))
	_settled = Time.get_ticks_msec() + 20000


## the whole kitchen as one short message
static func small(whole: Dictionary) -> PackedByteArray:
	return var_to_bytes(whole).compress(FileAccess.COMPRESSION_DEFLATE)


static func large(b: PackedByteArray) -> Dictionary:
	var d: Variant = bytes_to_var(b.decompress_dynamic(1 << 22, FileAccess.COMPRESSION_DEFLATE))
	return d if d is Dictionary else {}


@rpc("authority", "reliable")
func _one_more(who: int, seat: int, title: String) -> void:
	if kitchen and not kitchen.cooks.has(who):
		kitchen.add_cook(who, seat, title)


func _on_failed(why := "") -> void:
	if _off:
		why = OTHERS
	elif why == "":
		why = "Nobody answered. Same Wi-Fi?" if ":" in address and not address.begins_with(Pals.WAY) else "Nobody answered. Try again."
	if _again > 0 and _again < 8:
		shut()
		_wait = 1.5
		if _again == 4 and _spare and address != _spare and far.can():      # left the Wi-Fi: come back through the internet
			address = _spare
	else:
		var back := _again > 0 and _again < 99
		shut()
		failed.emit("The kitchen is gone." if back else why)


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
	_last_code = ""
	if hosting and multiplayer.get_peers():
		_bye.rpc()
		await get_tree().create_timer(0.4).timeout            # let it leave the house
	shut()


@rpc("authority", "reliable")
func _bye() -> void:
	_no("Your friend closed the kitchen.")
