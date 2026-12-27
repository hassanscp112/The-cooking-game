@tool
extends EditorExportPlugin
## Builds the Windows game on the engine that has Steam in it, when tools/online/get.sh has fetched it. Other systems stay as they are.

const HERE := "res://online/steam/"


func _get_name() -> String:
	return "Steam"


func _there(p: EditorExportPlatform) -> bool:
	return p != null and p.get_os_name() == "Windows" and FileAccess.file_exists(HERE + "VERSION")


func _supports_platform(p: EditorExportPlatform) -> bool:
	return p.get_os_name() == "Windows"


func _get_export_options_overrides(p: EditorExportPlatform) -> Dictionary:
	return {"custom_template/release": ProjectSettings.globalize_path(HERE + "godot.exe"), "custom_template/debug": ProjectSettings.globalize_path(HERE + "godot_debug.exe")} if _there(p) else {}


func _export_begin(_features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
	if get_export_platform().get_os_name() != "Windows":
		return
	if not _there(get_export_platform()):
		push_warning("NO STEAM in this build. Run tools/online/get.sh first.")
		return
	# the exe doesn't even start without this file next to it
	add_shared_object(ProjectSettings.globalize_path(HERE + "steam_api64.dll"), [], "")
	# tells Steam which game this is, as long as it isn't a game on Steam itself: leave it out then
	add_shared_object(ProjectSettings.globalize_path(HERE + "steam_appid.txt"), [], "")
	print("Steam is in this build. steam_api64.dll and steam_appid.txt have to stay next to the exe.")
