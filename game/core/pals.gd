class_name Pals
extends Node
## Friends on Steam (PC only), through the GodotSteam add-on. Nobody types anything: a kitchen is a Steam lobby that friends see
## in their list, get an invitation to, or enter with "Join game" in Steam's own friends window.
##
## The add-on is not in this repository (see tools/online/README.md). Without it, on phones, or when Steam isn't running,
## `can()` is false and the other ways in go on as ever. So nothing here names a class of the add-on.
## Nothing of Steam's may be touched before it has started: that ends the whole game.

signal sign_down                     # Steam lost the lobby: put up a new one
signal found_changed
signal asked(lobby: int)             # accepted an invitation, or pressed "Join game" in Steam
signal invited(title: String, lobby: int)

const APP := 480                     # Valve's free test game "Spacewar". A game of one's own on Steam gets its own number
const TAG := "the-cooking-game-medieval"      # everybody who tests with 480 shares one pool, so our lobbies need a mark
const WAY := "steam:"                # how Net writes the address of such a kitchen
const FRIENDS_ONLY := 1
const EVERY_FRIEND := 4              # Steam's word for "real friends", not everybody one has met
const CHANNELS := 3
const PLACES := 4

const NO_STEAM := "Steam isn't running."
const NO_KITCHEN := "That kitchen is closed."
const FULL := "That kitchen is full."
const NO_ANSWER := "Steam didn't answer. Try again."
const OWN := "That is your own kitchen."

var found := {}                      # "steam:LOBBY" -> {name, cooks, seen}
var _api: Object
var _up := false
var _tried := -100000
var _lobby := 0                      # the one this device is in, its own or a friend's
var _turn := 0                       # goes up whenever a lobby is left, so late answers are thrown away
var _looking := false
var _tick := 0.0


func _ready() -> void:
	can()


## Steam is running and knows this player. Asks again now and then, in case it was started later
func can() -> bool:
	if _up or Time.get_ticks_msec() - _tried < 10000:
		return _up
	_tried = Time.get_ticks_msec()
	if _api == null:
		_api = _find()
		if _api == null:
			return false
		OS.set_environment("SteamAppId", str(APP))
		OS.set_environment("SteamGameId", str(APP))
	var said: Dictionary = _api.steamInitEx(APP, true)
	_up = int(said.get("status", 1)) == 0
	if _up:
		_api.initRelayNetworkAccess()
		_api.connect("join_requested", func(lobby: int, _who: int) -> void: asked.emit(lobby))
		_api.connect("lobby_invite", _on_invited)
		_api.connect("lobby_data_update", _on_data)
		_api.connect("lobby_kicked", _on_kicked)
	return _up


## tests put a pretended Steam here
func _find() -> Object:
	var other := OS.get_environment("COOKING_STEAM") if OS.has_feature("editor") else ""
	if other:
		var o: Node = load(other).new()
		add_child(o)
		return o
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") and ClassDB.class_exists("SteamMultiplayerPeer") else null


func _peer() -> MultiplayerPeer:
	return _api.new_peer() if _api.has_method("new_peer") else ClassDB.instantiate("SteamMultiplayerPeer")


func title() -> String:
	return str(_api.getPersonaName()) if _up else ""


## Steam started the game because the player pressed "Join game" there: the lobby to enter, or 0
func called() -> int:
	var words := OS.get_cmdline_args()
	var i := words.find("+connect_lobby")
	return int(words[i + 1]) if i >= 0 and i + 1 < words.size() else 0


## waits for one answer of Steam's that fits; [] when none came
func _answer(what: String, fits: Callable, seconds: float) -> Array:
	var box := []
	var hear := func(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null) -> void:
		if box.is_empty() and fits.call([a, b, c, d]):
			box.append_array([a, b, c, d])
	_api.connect(what, hear)
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while box.is_empty() and Time.get_ticks_msec() < until and is_inside_tree():
		await get_tree().process_frame
	_api.disconnect(what, hear)
	return box


# ------------------------------------------------------------ the host

## a network for friends to call, or null
func open() -> MultiplayerPeer:
	if not can():
		return null
	var p := _peer()
	return p if p.call("create_host", 0) == OK else null


## opens the lobby friends can see. False when it didn't work
func put_sign(kitchen: String, version: String) -> bool:
	leave()
	if not can():
		return false
	var turn := _turn
	_api.createLobby(FRIENDS_ONLY, PLACES)
	var a := await _answer("lobby_created", func(_a: Array) -> bool: return true, 20.0)
	if a.is_empty() or int(a[0]) != 1:
		return false
	if turn != _turn:                                        # not wanted any more
		_api.leaveLobby(a[1])
		return false
	_lobby = a[1]
	for d: Array in [["game", TAG], ["name", kitchen], ["version", version], ["host", str(_api.getSteamID())], ["cooks", "1"]]:
		_api.setLobbyData(_lobby, d[0], d[1])
	return true


func tell_cooks(n: int) -> void:
	if _up and _lobby:
		_api.setLobbyData(_lobby, "cooks", str(n))


func leave() -> void:
	_turn += 1
	if _up and _lobby:
		_api.leaveLobby(_lobby)
	_lobby = 0


func _on_kicked(lobby: int, _by: int, _cut: int) -> void:
	if lobby == _lobby:
		_lobby = 0
		sign_down.emit()


# ------------------------------------------------------------ inviting

func can_invite() -> bool:
	return _up and _lobby != 0


## friends who are online and not in this kitchen yet, the ones who have the game open first: [{id, name, playing}]
func friends() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _up:
		return out
	var here := []
	if _lobby:
		for i: int in _api.getNumLobbyMembers(_lobby):
			here.append(_api.getLobbyMemberByIndex(_lobby, i))
	for i: int in _api.getFriendCount(EVERY_FRIEND):
		var id: int = _api.getFriendByIndex(i, EVERY_FRIEND)
		if int(_api.getFriendPersonaState(id)) == 0 or id in here:
			continue
		out.append({id = id, name = str(_api.getFriendPersonaName(id)), playing = int(_api.getFriendGamePlayed(id).get("id", 0)) == APP})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.playing and not b.playing if a.playing != b.playing else a.name.naturalnocasecmp_to(b.name) < 0)
	return out


## works without Steam's overlay
func invite(who: int) -> bool:
	return can_invite() and _api.inviteUserToLobby(_lobby, who)


func _on_invited(who: int, lobby: int, game: int) -> void:
	if (game & 0xffffff) == APP and lobby != _lobby:
		invited.emit(str(_api.getFriendPersonaName(who)), lobby)


# ------------------------------------------------------------ looking for kitchens

func search(on: bool) -> void:
	_looking = on
	_tick = 0.0
	if not on:
		found.clear()


func _process(dt: float) -> void:
	if not _looking:
		return
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 3.0
	if not can():
		return
	for i: int in _api.getFriendCount(EVERY_FRIEND):
		var g: Dictionary = _api.getFriendGamePlayed(_api.getFriendByIndex(i, EVERY_FRIEND))
		var lobby: Variant = g.get("lobby", 0)               # a text instead of a number when there is none
		if int(g.get("id", 0)) == APP and lobby is int and lobby != 0 and lobby != _lobby:
			_api.requestLobbyData(lobby)
	for k: String in found.keys():
		if Time.get_ticks_msec() - int(found[k].seen) > 10000:
			found.erase(k)
			found_changed.emit()


func _on_data(ok: int, lobby: int, _who: int) -> void:
	if not _looking or not ok or _api.getLobbyData(lobby, "game") != TAG:
		return
	var k := WAY + str(lobby)
	var now := {name = str(_api.getLobbyData(lobby, "name")).substr(0, 24), cooks = clampi(int(_api.getLobbyData(lobby, "cooks")), 1, PLACES), seen = Time.get_ticks_msec()}
	var news: bool = not found.has(k) or found[k].cooks != now.cooks or found[k].name != now.name
	found[k] = now
	if news:
		found_changed.emit()


# ------------------------------------------------------------ the friend

## goes into that lobby and reads whom to call: {who, version}, or {why}
func enter(lobby: int) -> Dictionary:
	leave()
	if not can():
		return {why = NO_STEAM}
	var turn := _turn
	_api.joinLobby(lobby)
	var a := await _answer("lobby_joined", func(a: Array) -> bool: return a[0] == lobby, 15.0)
	if a.is_empty():
		return {why = NO_ANSWER}
	if turn != _turn:
		if int(a[3]) == 1 and lobby != _lobby:
			_api.leaveLobby(lobby)
		return {why = ""}
	if int(a[3]) != 1:
		return {why = {2: NO_KITCHEN, 4: FULL}.get(int(a[3]), "Steam says no to that kitchen.")}
	_lobby = lobby
	if _api.getLobbyData(lobby, "game") != TAG:
		leave()
		return {why = NO_KITCHEN}
	var who := int(_api.getLobbyData(lobby, "host"))         # not the lobby's owner: when a host crashes, Steam passes that on to a guest
	if who == int(_api.getSteamID()):
		leave()
		return {why = OWN}
	return {who = who, version = str(_api.getLobbyData(lobby, "version"))}


## calls that player, or null
func call_up(who: int) -> MultiplayerPeer:
	var p := _peer()
	return p if p.call("create_client", who, 0) == OK else null
