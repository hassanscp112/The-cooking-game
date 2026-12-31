class_name Acts
extends Node3D
## A piece of the kitchen whose changes are told as small deeds ("this log, this line"), never as shapes.
## You see your own deed at once. The host passes it on, or, if somebody else was quicker, sends you how things really are.
##   func _do_split(who, args...)      what a deed does, the same for everyone
##   func _may_split(who, args...)     optional, asked by the host: is that still possible?
##   pack(), unpack(what)              how things really are

var kitchen: Kitchen


func act(what: String, args: Array) -> void:
	callv("_do_" + what, [kitchen.me()] + args)
	if not kitchen.linked() or multiplayer.get_peers().is_empty():
		return
	if kitchen.host():
		_hear.rpc(what, args, 1)
	else:
		_ask.rpc_id(1, what, args)


@rpc("any_peer", "reliable")
func _ask(what: String, args: Array) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not kitchen.host() or not kitchen.cooks.has(who) or not has_method("_do_" + what) or args.size() != get_method_argument_count("_do_" + what) - 1:
		return
	if has_method("_may_" + what) and not callv("_may_" + what, [who] + args):
		_again.rpc_id(who, call("pack"))
		return
	callv("_do_" + what, [who] + args)
	for p in multiplayer.get_peers():
		if p != who:
			_hear.rpc_id(p, what, args, who)


@rpc("authority", "reliable")
func _hear(what: String, args: Array, who: int) -> void:
	if has_method("_do_" + what) and who != kitchen.me() and kitchen.knows():
		callv("_do_" + what, [who] + args)


@rpc("authority", "reliable")
func _again(w: Variant) -> void:
	if kitchen.knows():
		call("unpack", w)


## sounds of its own: a folder with SOURCES.md, played by their names like all others
static func bring_sounds(dir: String) -> void:
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with(".ogg"):
			var cut := f.get_basename().rsplit("_", true, 1)
			var what := cut[0] if cut.size() == 2 and cut[1].is_valid_int() else f.get_basename()
			if not Sfx._kept.has(what):
				Sfx._kept[what] = []
			var s := load(dir + f)
			if not Sfx._kept[what].has(s):
				Sfx._kept[what].append(s)
