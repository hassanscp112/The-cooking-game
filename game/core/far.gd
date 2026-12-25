class_name Far
extends Node
## Friends far away, through Epic's free online service. Nobody needs an account: every device signs in by itself as a guest.
## A kitchen puts up a sign (an Epic lobby) with its six digits on it. Whoever types them reads there which device to call,
## and from then on the two devices talk to each other directly, or through Epic's relays when their routers don't allow it.
##
## The add-on is not in this repository (see tools/online/README.md). Without it, or without the keys, `can()` is false and
## the game plays over Wi-Fi only. So nothing here names a class of the add-on: that would not even load without it.

signal sign_down                   # Epic took the sign away or lost sight of this device: put up a new one

const ADDON := "res://addons/epic-online-services-godot/"
const KEYS := "res://online/keys.cfg"
const WANTED: Array[String] = ["product_id", "sandbox_id", "deployment_id", "client_id", "client_secret"]
const HELPERS := {"EOSGRuntime": "runtime.gd", "HPlatform": "heos/hplatform.gd", "HAuth": "heos/hauth.gd", "HLobbies": "heos/hlobbies.gd", "HP2P": "heos/hp2p.gd"}
const SOCKET := "Kitchen"
const SIGN := "kitchen"            # what all signs of this game have in common
const DISABLE_OVERLAY := 2
const WAITING_ROOM := 32 * 1024 * 1024     # bytes that may wait on a slow line. Epic's own 5 MB overflow, and what doesn't fit is lost

const NO_NET := "No internet. Same Wi-Fi still works."
const NO_KITCHEN := "No kitchen has that code."
const OWN := "That is your own kitchen."

var _signing_in := false
var _signed := false
var _sign: RefCounted              # the add-on's HLobby
var _turn := 0
signal _in_or_not


func can() -> bool:
	return ClassDB.class_exists("EOSGMultiplayerPeer") and ResourceLoader.exists(ADDON + "eos.gd") and not _keys().is_empty()


static func _keys() -> Dictionary:
	var f := ConfigFile.new()
	if f.load(KEYS) != OK:
		return {}
	var out := {}
	for k in WANTED:
		out[k] = str(f.get_value("epic", k, "")).strip_edges()
		if out[k] == "":
			return {}
	return out


func _helper(n: String) -> Node:
	return get_node_or_null("/root/" + n)


## signs this device in as a guest. Several may wait for it at once
func sign_in(title: String) -> bool:
	if _signed and _helper("HAuth").is_logged_in():
		return true
	if _signing_in:
		await _in_or_not
		return _signed
	_signing_in = true
	_signed = await _sign_in(title)
	_signing_in = false
	_in_or_not.emit()
	return _signed


func _sign_in(title: String) -> bool:
	if not can():
		return false
	for n: String in HELPERS:
		if _helper(n) == null:
			var h: Node = load(ADDON + HELPERS[n]).new()
			h.name = n
			get_tree().root.add_child(h)
	var platform := _helper("HPlatform")
	if not platform.is_ready():
		var keys := _keys()
		var c: RefCounted = load(ADDON + "heos/hcredentials.gd").new()
		c.product_name = "The Cooking Game"
		c.product_version = str(ProjectSettings.get_setting("application/config/version", "1.0"))
		for k: String in keys:
			c.set(k, keys[k])
		platform.flags = DISABLE_OVERLAY
		platform.task_network_timeout_seconds = 10.0
		if not await platform.setup_eos_async(c):
			return false
		_helper("HP2P").set_packet_queue_size(WAITING_ROOM, WAITING_ROOM)
	var auth := _helper("HAuth")
	if auth.is_logged_in():
		return true
	auth.auto_fetch_external_account = false
	return await auth.login_anonymous_async(title.substr(0, 32))


# ------------------------------------------------------------ the host

## a network for friends to call, or null
func open(title: String) -> MultiplayerPeer:
	if not await sign_in(title):
		return null
	var p: MultiplayerPeer = ClassDB.instantiate("EOSGMultiplayerPeer")
	return p if p.create_server(SOCKET) == OK else null


## puts up the sign with this code, or with a new one if somebody else has it. "" when it didn't work
func put_sign(code: String, version: String) -> String:
	take_sign()
	var turn := _turn
	var lobbies := _helper("HLobbies")
	for i in 5:
		if code == "" or i > 0:
			code = "%06d" % randi_range(100000, 999999)
		var others: Array = await lobbies.search_by_attribute_async({code = code})
		if others.any(func(o: RefCounted) -> bool: return o.owner_product_user_id not in ["", _me()]):
			continue
		var s: RefCounted = await lobbies.create_lobby_async({max_players = 2, bucket_id = SIGN, presence_enabled = false,
				allow_invites = false, allow_host_migration = false, attributes = {code = code, version = version}})
		if turn != _turn:                                     # not wanted any more
			if s:
				s.destroy_async()
			return ""
		if s == null:
			return ""
		_sign = s
		s.left.connect(func(_why: int) -> void:
			if _sign == s:
				_sign = null
				sign_down.emit())
		return code
	return ""


## nobody waits for the answer
func take_sign() -> void:
	_turn += 1
	var s := _sign
	_sign = null
	if s and s.is_active():
		s.destroy_async()


func _me() -> String:
	return _helper("HAuth").product_user_id


# ------------------------------------------------------------ the friend

## who put up the sign with this code: {who, version}, or {why}
func find(code: String, title: String) -> Dictionary:
	if not await sign_in(title):
		return {why = NO_NET}
	var lobbies := _helper("HLobbies")
	var signs: Array = await lobbies.search_by_attribute_async({code = code})
	if signs.is_empty():
		return {why = NO_KITCHEN if lobbies.last_result == 0 else NO_NET}
	for s: RefCounted in signs:                              # a device that crashed may have left an old sign without an owner
		var who: String = s.owner_product_user_id
		if who == _me():
			return {why = OWN}
		if who != "":
			return {who = who, version = str(s.get_attribute_value("version", ""))}
	return {why = NO_KITCHEN}


## calls that device, or null
func call_up(who: String) -> MultiplayerPeer:
	var p: MultiplayerPeer = ClassDB.instantiate("EOSGMultiplayerPeer")
	return p if p.create_client(SOCKET, who) == OK else null
