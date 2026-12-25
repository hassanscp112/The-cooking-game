extends Node
## For tests: a pretended Steam on this machine, in place of the add-on's `Steam`, with its method and signal names.
## Lobbies are files in COOKING_LOBBIES. COOKING_WHO is this player's number (1 to 9), everybody is everybody's friend.
## The connections are bad ones (rough_peer.gd). Steam's own peer can keep only a few channels apart, so more is an error here.
## COOKING_STATUS=2: Steam isn't running, and touching it then is what ends the real game.

signal join_requested(lobby_id: int, steam_id: int)
signal lobby_invite(inviter: int, lobby: int, game: int)
signal lobby_data_update(success: int, lobby_id: int, member_id: int)
signal lobby_kicked(lobby_id: int, admin_id: int, due_to_disconnect: int)
signal lobby_created(connect: int, lobby_id: int)
signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)

const BIG := 76561190000000000       # real numbers are that long
const GAME := 480

var peer: SteamPeer
var _dir := OS.get_environment("COOKING_LOBBIES")
var _me := int(OS.get_environment("COOKING_WHO"))
var _status := int(OS.get_environment("COOKING_STATUS"))
var _started := false
var _in := 0
var _seen := {}


class SteamPeer extends RoughPeer:
	func create_host(_port: int) -> Error:
		var p := ENetMultiplayerPeer.new()
		around_this(p)
		return p.create_server(47870 + int(OS.get_environment("COOKING_WHO")), 8, 4)

	func create_client(who: int, _port: int) -> Error:
		var p := ENetMultiplayerPeer.new()
		around_this(p)
		return p.create_client("127.0.0.1", 47870 + who - BIG, 4)

	func _put_packet_script(data: PackedByteArray) -> Error:
		if _channel > 3:
			push_error("SCRIPT ERROR: Steam doesn't have channel %d" % _channel)
		return super(data)


func new_peer() -> MultiplayerPeer:
	_alive()
	peer = SteamPeer.new()
	return peer


func _alive() -> void:
	if not _started:
		push_error("SCRIPT ERROR: Steam was touched before it started; the real game would be gone now")


func steamInitEx(app_id := 0, _embed_callbacks := false) -> Dictionary:
	assert(app_id == GAME and OS.get_environment("SteamAppId") == str(GAME))
	_started = _status == 0
	return {status = _status, verbal = ""}


func initRelayNetworkAccess() -> void:
	_alive()


func getSteamID() -> int:
	_alive()
	return BIG + _me


func getPersonaName() -> String:
	_alive()
	return "Pal %d" % _me


func getFriendCount(_flags := 65535) -> int:
	_alive()
	return 3


func getFriendByIndex(i: int, _flags: int) -> int:
	return BIG + [1, 2, 3, 4].filter(func(n: int) -> bool: return n != _me)[i]


func getFriendPersonaName(id: int) -> String:
	return "Pal %d" % (id - BIG)


func getFriendPersonaState(id: int) -> int:
	return int(id != BIG + 4)


func getFriendGamePlayed(id: int) -> Dictionary:
	for f in DirAccess.get_files_at(_dir):
		if f.is_valid_int() and str(id - BIG) in _read(int(f)).get("in", []):
			return {id = GAME, lobby = int(f)}
	return {id = GAME, lobby = "No valid lobby"} if id - BIG < 3 else {}


func createLobby(kind := 2, most := 0) -> void:
	_alive()
	assert(kind == 1 and most == 4)
	await get_tree().create_timer(0.3).timeout
	_in = 109775240000000000 + _me * 1000 + randi() % 1000
	_write(_in, {"in": [str(_me)], "data": {}})
	lobby_created.emit(1, _in)
	lobby_joined.emit(_in, 0, false, 1)


func joinLobby(lobby: int) -> void:
	_alive()
	await get_tree().create_timer(0.3).timeout
	var l := _read(lobby)
	if l.is_empty():
		lobby_joined.emit(lobby, 0, false, 2)
	elif l["in"].size() >= 4:
		lobby_joined.emit(lobby, 0, false, 4)
	else:
		if str(_me) not in l["in"]:
			l["in"].append(str(_me))
		_write(lobby, l)
		_in = lobby
		lobby_joined.emit(lobby, 0, false, 1)


func leaveLobby(lobby: int) -> void:
	_alive()
	var l := _read(lobby)
	if l.is_empty():
		return
	l["in"].erase(str(_me))
	if l["in"].is_empty():
		DirAccess.remove_absolute(_dir + "/" + str(lobby))
	else:
		_write(lobby, l)


func setLobbyData(lobby: int, key: String, value: String) -> bool:
	var l := _read(lobby)
	l.data[key] = value
	_write(lobby, l)
	return true


func getLobbyData(lobby: int, key: String) -> String:
	return _read(lobby).get("data", {}).get(key, "")


func getNumLobbyMembers(lobby: int) -> int:
	return _read(lobby).get("in", []).size()


func getLobbyMemberByIndex(lobby: int, i: int) -> int:
	return BIG + int(_read(lobby)["in"][i])


func requestLobbyData(lobby: int) -> bool:
	_alive()
	await get_tree().create_timer(0.1).timeout
	lobby_data_update.emit(int(not _read(lobby).is_empty()), lobby, lobby)
	return true


func inviteUserToLobby(lobby: int, who: int) -> bool:
	_alive()
	FileAccess.open(_dir + "/for%d_%d_%d" % [who - BIG, _me, lobby], FileAccess.WRITE).close()
	return true


func _process(_dt: float) -> void:
	for f in DirAccess.get_files_at(_dir):
		if _started and f.begins_with("for%d_" % _me) and not _seen.has(f):
			_seen[f] = true
			lobby_invite.emit(BIG + int(f.get_slice("_", 1)), int(f.get_slice("_", 2)), GAME)


func _read(lobby: int) -> Dictionary:
	var t := FileAccess.get_file_as_string(_dir + "/" + str(lobby)) if FileAccess.file_exists(_dir + "/" + str(lobby)) else ""
	var d: Variant = JSON.parse_string(t) if t else null
	return d if d is Dictionary else {}


func _write(lobby: int, l: Dictionary) -> void:
	var temp := _dir + "/temp%d" % _me
	FileAccess.open(temp, FileAccess.WRITE).store_string(JSON.stringify(l))
	DirAccess.rename_absolute(temp, _dir + "/" + str(lobby))
