class_name Doors
extends MultiplayerPeerExtension
## One kitchen with several ways in: the same Wi-Fi, the internet, and Steam. Godot sees a single network, so nothing else
## in the game has to know which way a friend came. A friend who joins uses it too, with the internet door alone.
##
## Internet doors (`far`, Epic's and Steam's) carry one more byte in front of every packet, because those lack three things:
##   - "newest wins" packets (unreliable_ordered): they are numbered here, and late ones are thrown away
##   - noticing quickly that somebody is gone: here everybody says a word each second
##   - enough channels: the byte says the real one, and the packet travels on one of those the door has

const QUIET := 8.0                 # seconds without a word until a friend counts as gone
const WORD := 1.0
const QUIET_AT_FIRST := 25.0        # whoever just came in builds the whole kitchen, and a weak phone stands still while it does
const AT_FIRST := 20.0

enum {PLAIN, NEWEST, STILL_HERE}


class Door:
	var peer: MultiplayerPeer
	var far := false
	var channels := 255                # how many this way in can keep apart
	var who := {}                      # id -> time of the last word
	var since := {}                    # id -> when they came
	var count := {}                    # channel -> number of the last "newest wins" packet sent
	var newest := {}                   # id << 8 | channel -> number of the newest one heard
	var spoken := 0


var doors: Array[Door] = []
var _host := false
var _refuse := false
var _target := 0
var _channel := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _in: Array[Array] = []               # [from, channel, mode, bytes]


static func hosting() -> Doors:
	var d := Doors.new()
	d._host = true
	return d


func open(peer: MultiplayerPeer, far: bool, channels := 255) -> void:
	var d := Door.new()
	d.peer = peer
	d.far = far
	d.channels = channels
	d.spoken = Time.get_ticks_msec()
	peer.refuse_new_connections = _refuse
	peer.peer_connected.connect(_came.bind(d))
	peer.peer_disconnected.connect(_went.bind(d))
	doors.append(d)


## closes one way in; whoever came through it is gone
func shut(peer: MultiplayerPeer) -> void:
	for d: Door in doors.duplicate():
		if d.peer == peer:
			doors.erase(d)
			peer.close()
			for id: int in d.who.keys():
				_went(id, d)


## this friend is gone, whatever their line says: they are already back under another number
func forget(id: int) -> void:
	var d := _door(id)
	if d:
		d.peer.disconnect_peer(id, true)
		_went(id, d)


func has(peer: MultiplayerPeer) -> bool:
	return doors.any(func(d: Door) -> bool: return d.peer == peer)


## the way this friend came in, or null
func way(id: int) -> MultiplayerPeer:
	var d := _door(id)
	return d.peer if d else null


func _door(id: int) -> Door:
	for d in doors:
		if d.who.has(id):
			return d
	return null


func _came(id: int, d: Door) -> void:
	if _door(id):                                            # two friends with the same number: practically never, but then only one can stay
		d.peer.disconnect_peer(id, true)
		return
	d.who[id] = Time.get_ticks_msec()
	d.since[id] = d.who[id]
	peer_connected.emit(id)


func _went(id: int, d: Door) -> void:
	if not d.who.erase(id):
		return
	d.since.erase(id)
	for k: int in d.newest.keys():
		if k >> 8 == id:
			d.newest.erase(k)
	peer_disconnected.emit(id)


# ------------------------------------------------------------ what Godot asks for

func _poll() -> void:
	var now := Time.get_ticks_msec()
	for d: Door in doors.duplicate():
		if d.peer.get_connection_status() == CONNECTION_DISCONNECTED:
			for id: int in d.who.keys():
				_went(id, d)
			continue
		d.peer.poll()
		while d.peer.get_available_packet_count() > 0:
			var from := d.peer.get_packet_peer()
			var channel := d.peer.get_packet_channel()
			var mode := d.peer.get_packet_mode()
			var data := d.peer.get_packet()
			if d.far:
				if data.is_empty() or not d.who.has(from):
					continue
				d.who[from] = now
				channel = data[0] >> 2
				match data[0] & 3:
					PLAIN:
						data = data.slice(1)
					NEWEST:
						if data.size() < 3 or not _is_news(d, from, channel, data.decode_u16(1)):
							continue
						mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
						data = data.slice(3)
					_:
						continue
			_in.append([from, channel, mode, data])
		if d.far:
			_watch(d, now)


static func _is_news(d: Door, from: int, channel: int, number: int) -> bool:
	var k := from << 8 | channel
	if d.newest.has(k) and (number - int(d.newest[k])) & 0xffff > 0x7fff or d.newest.get(k, -1) == number:
		return false
	d.newest[k] = number
	return true


func _watch(d: Door, now: int) -> void:
	if d.who.is_empty():
		d.spoken = now
		return
	if now - d.spoken > QUIET * 500.0:                       # this device itself was asleep or stuck, so nobody could be heard
		for id: int in d.who:
			d.who[id] = now
	if now - d.spoken < WORD * 1000.0:
		return
	d.spoken = now
	d.peer.transfer_channel = 0
	d.peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	d.peer.set_target_peer(0)
	d.peer.put_packet(PackedByteArray([STILL_HERE]))
	for id: int in d.who.keys():
		var fresh: bool = d.who[id] - d.since[id] < AT_FIRST * 1000.0
		if now - int(d.who[id]) > (QUIET_AT_FIRST if fresh else QUIET) * 1000.0:
			if _host:
				d.peer.disconnect_peer(id, true)
				_went(id, d)
			else:
				d.peer.close()
				_went(id, d)
				return


func _put_packet_script(data: PackedByteArray) -> Error:
	var out := OK
	for d in doors:
		if d.who.is_empty() or _target > 0 and not d.who.has(_target):
			continue
		if _target < 0 and d.who.size() == 1 and d.who.has(-_target):
			continue
		var bytes := data
		var mode := _mode
		if d.far:
			var head := PackedByteArray([PLAIN | _channel << 2])
			if mode == MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED:
				mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
				var n: int = (d.count.get(_channel, 0) + 1) & 0xffff
				d.count[_channel] = n
				head = PackedByteArray([NEWEST | _channel << 2, n & 255, n >> 8])
			head.append_array(data)
			bytes = head
		d.peer.transfer_channel = _channel % d.channels
		d.peer.transfer_mode = mode
		d.peer.set_target_peer(_target if _target >= 0 or d.who.has(-_target) else 0)
		var e := d.peer.put_packet(bytes)
		out = e if e != OK else out
	return out


func _get_packet_script() -> PackedByteArray:
	return _in.pop_front()[3] if _in else PackedByteArray()


func _get_available_packet_count() -> int:
	return _in.size()


func _get_packet_peer() -> int:
	return _in[0][0] if _in else 0


func _get_packet_channel() -> int:
	return _in[0][1] if _in else 0


func _get_packet_mode() -> TransferMode:
	return _in[0][2] if _in else MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_max_packet_size() -> int:
	return 1 << 24


func _set_transfer_channel(c: int) -> void:
	_channel = c


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(m: TransferMode) -> void:
	_mode = m


func _get_transfer_mode() -> TransferMode:
	return _mode


func _set_target_peer(id: int) -> void:
	_target = id


func _is_server() -> bool:
	return _host


func _is_server_relay_supported() -> bool:
	return true


func _get_unique_id() -> int:
	return 1 if _host else doors[0].peer.get_unique_id() if doors else 0


func _get_connection_status() -> ConnectionStatus:
	return CONNECTION_CONNECTED if _host else doors[0].peer.get_connection_status() if doors else CONNECTION_DISCONNECTED


func _set_refuse_new_connections(on: bool) -> void:
	_refuse = on
	for d in doors:
		d.peer.refuse_new_connections = on


func _is_refusing_new_connections() -> bool:
	return _refuse


func _disconnect_peer(id: int, force: bool) -> void:
	var d := _door(id)
	if d:
		d.peer.disconnect_peer(id, force)
		if force:
			d.who.erase(id)
			d.since.erase(id)


func _close() -> void:
	for d in doors:
		d.peer.close()
	doors.clear()
	_in.clear()
	_host = false
