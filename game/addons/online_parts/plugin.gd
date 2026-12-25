@tool
extends EditorPlugin
## The Epic add-on is not in the repository, so this always-present little plugin brings its export steps in when it is there.

const EPIC := "res://addons/epic-online-services-godot/"

var _steps: Array[EditorExportPlugin] = []


func _enter_tree() -> void:
	_steps.append(preload("res://addons/online_parts/keys.gd").new())
	_steps.append(preload("res://addons/online_parts/steam.gd").new())
	if ResourceLoader.exists(EPIC + "android_export_plugin.gd"):
		_steps.append(load(EPIC + "android_export_plugin.gd").new())
	for s in _steps:
		add_export_plugin(s)


func _exit_tree() -> void:
	for s in _steps:
		remove_export_plugin(s)
	_steps.clear()
