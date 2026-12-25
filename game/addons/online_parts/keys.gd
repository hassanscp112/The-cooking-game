@tool
extends EditorExportPlugin
## Puts the keys into the finished game, and says so loudly when a build comes out without online play.

const KEYS := "res://online/keys.cfg"
const EPIC := "res://addons/epic-online-services-godot/eos.gd"


func _get_name() -> String:
	return "Online keys"


func _export_begin(_features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
	if not ResourceLoader.exists(EPIC):
		push_warning("NO ONLINE PLAY in this build: the Epic add-on is missing. Run tools/online/get.sh first.")
	elif not FileAccess.file_exists(KEYS):
		push_warning("NO ONLINE PLAY in this build: game/online/keys.cfg is missing. See tools/online/README.md.")
	else:
		add_file(KEYS, FileAccess.get_file_as_bytes(KEYS), false)
		print("Online play is in this build.")
