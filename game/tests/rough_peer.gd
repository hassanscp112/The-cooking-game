class_name RoughPeer
extends MultiplayerPeerExtension
## For tests: a connection as bad as a far one can be, around a good local one. Like Epic's it knows no
## "newest wins" packets. The others come late by a different time each, and some get lost.

const LOSS := 0.05
const LATE := [0.03, 0.12]           # seconds, for packets that may arrive in any order

var inner: MultiplayerPeer
var wrong := 0                       # packets of the kind Epic doesn't know
var deaf := false                    # hears and says nothing, as if the cable were cut
static var _cut: Array[MultiplayerPeer] = []      # closed while deaf: kept, so that no goodbye gets out
var _late: Array[Array] = []         # [when, from, channel, mode, data]
var _in: Array[Array] = []
var _target := 0
var _channel := 0
var _mode := TRANSFER_MODE_RELIABLE


static func around(p: MultiplayerPeer) -> RoughPeer:
	var r := RoughPeer.new()
	r.around_this(p)
	return r


func around_this(p: MultiplayerPeer) -> void:
	inner = p
	p.peer_connected.connect(func(id: int) -> void:
		(p as ENetMultiplayerPeer).get_peer(id).set_timeout(0, 40000, 60000)      # it is the game that has to notice who is gone
		peer_connected.emit(id))
	p.peer_disconnected.connect(func(id: int) -> void: peer_disconnected.emit(id))


func _poll() -> void:
	inner.poll()
	var now := Time.get_ticks_usec() / 1e6
	while inner.get_available_packet_count() > 0:
		var p := [now, inner.get_packet_peer(), inner.get_packet_channel(), inner.get_packet_mode(), inner.get_packet()]
		if deaf:
			continue
		if p[3] == TRANSFER_MODE_RELIABLE:
			_in.append(p)
		elif randf() > LOSS:
			p[0] += randf_range(LATE[0], LATE[1])
			_late.append(p)
	for p: Array in _late.duplicate():
		if p[0] <= now:
			_late.erase(p)
			_in.append(p)


func _put_packet_script(data: PackedByteArray) -> Error:
	if deaf:
		return OK
	if _mode == TRANSFER_MODE_UNRELIABLE_ORDERED:
		wrong += 1
		push_error("Epic doesn't know unreliable_ordered")
	inner.transfer_channel = _channel
	inner.transfer_mode = _mode
	inner.set_target_peer(_target)
	return inner.put_packet(data)


func _get_packet_script() -> PackedByteArray:
	return _in.pop_front()[4] if _in else PackedByteArray()
func _get_available_packet_count() -> int:
	return _in.size()
func _get_packet_peer() -> int:
	return _in[0][1]
func _get_packet_channel() -> int:
	return _in[0][2]
func _get_packet_mode() -> TransferMode:
	return _in[0][3]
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
	return inner.get_unique_id() == 1
func _is_server_relay_supported() -> bool:
	return true
func _get_unique_id() -> int:
	return inner.get_unique_id()
func _get_connection_status() -> ConnectionStatus:
	return inner.get_connection_status()
func _set_refuse_new_connections(on: bool) -> void:
	inner.refuse_new_connections = on
func _is_refusing_new_connections() -> bool:
	return inner.refuse_new_connections
func _disconnect_peer(id: int, force: bool) -> void:
	inner.disconnect_peer(id, force)
func _close() -> void:
	if deaf:
		_cut.append(inner)
		return
	inner.close()
