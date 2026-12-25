extends Node
## For tests: a pretended internet on this machine, instead of core/far.gd. The signs are files in COOKING_SIGNS,
## and the connections are bad ones (rough_peer.gd). COOKING_OFFLINE=1: this player has no internet.

signal sign_down

const NO_NET := "No internet. Same Wi-Fi still works."
const NO_KITCHEN := "No kitchen has that code."

var _dir := OS.get_environment("COOKING_SIGNS")
var _port := 0
var _path := ""
var peer: RoughPeer


func can() -> bool:
	return true


func sign_in(_title: String) -> bool:
	await get_tree().create_timer(0.3).timeout
	return OS.get_environment("COOKING_OFFLINE") == ""


func open(title: String) -> MultiplayerPeer:
	if not await sign_in(title):
		return null
	for i in 20:
		var p := ENetMultiplayerPeer.new()
		if p.create_server(47850 + i, 8, 8) == OK:
			_port = 47850 + i
			peer = RoughPeer.around(p)
			return peer
	return null


func put_sign(code: String, version: String) -> String:
	take_sign()
	await get_tree().create_timer(0.3).timeout
	if code == "":
		code = "%06d" % randi_range(100000, 999999)
	_path = _dir + "/" + code
	var f := FileAccess.open(_path, FileAccess.WRITE)
	f.store_string("%d|%s" % [_port, version])
	return code


func take_sign() -> void:
	if _path:
		DirAccess.remove_absolute(_path)
	_path = ""


func find(code: String, title: String) -> Dictionary:
	if not await sign_in(title):
		return {why = NO_NET}
	if not FileAccess.file_exists(_dir + "/" + code):
		return {why = NO_KITCHEN}
	var w := FileAccess.get_file_as_string(_dir + "/" + code).split("|")
	return {who = w[0], version = w[1]}


func call_up(who: String) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	if p.create_client("127.0.0.1", int(who), 8) != OK:
		return null
	peer = RoughPeer.around(p)
	return peer
