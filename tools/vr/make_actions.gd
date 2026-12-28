extends SceneTree
## Makes res://vr/actions.tres: what the hands press on every sort of controller. Godot's own list knows neither HP's nor Microsoft's controllers.
##   cd game && godot --headless --xr-mode off -s ../tools/vr/make_actions.gd

const HANDS := ["/user/hand/left", "/user/hand/right"]
var ACTIONS := {trigger = OpenXRAction.OPENXR_ACTION_FLOAT, grip = OpenXRAction.OPENXR_ACTION_FLOAT, primary = OpenXRAction.OPENXR_ACTION_VECTOR2,
	ax_button = OpenXRAction.OPENXR_ACTION_BOOL, by_button = OpenXRAction.OPENXR_ACTION_BOOL, grip_pose = OpenXRAction.OPENXR_ACTION_POSE,
	aim_pose = OpenXRAction.OPENXR_ACTION_POSE, haptic = 4}      # 4: something that trembles. The engine has no name for it
const POSES := {grip_pose = "input/grip/pose", aim_pose = "input/aim/pose", haptic = "output/haptic"}
## profile -> action -> where on the controller. Two places: left hand, right hand
const PROFILES := {
	"hp/mixed_reality_controller": {trigger = "input/trigger/value", grip = "input/squeeze/value", primary = "input/thumbstick", ax_button = ["input/x/click", "input/a/click"], by_button = ["input/y/click", "input/b/click"]},
	"microsoft/motion_controller": {trigger = "input/trigger/value", grip = "input/squeeze/click", primary = "input/thumbstick", ax_button = "input/trackpad/click", by_button = "input/menu/click"},
	"oculus/touch_controller": {trigger = "input/trigger/value", grip = "input/squeeze/value", primary = "input/thumbstick", ax_button = ["input/x/click", "input/a/click"], by_button = ["input/y/click", "input/b/click"]},
	"valve/index_controller": {trigger = "input/trigger/value", grip = "input/squeeze/value", primary = "input/thumbstick", ax_button = "input/a/click", by_button = "input/b/click"},
	"htc/vive_controller": {trigger = "input/trigger/value", grip = "input/squeeze/click", primary = "input/trackpad", by_button = "input/menu/click"},
	"khr/simple_controller": {trigger = "input/select/click", by_button = "input/menu/click"},
}


func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "res://vr/actions.tres"
	var m := OpenXRActionMap.new()
	var s := OpenXRActionSet.new()
	s.resource_name = "godot"
	s.localized_name = "Cooking"
	var all := {}
	for k: String in ACTIONS:
		var a := OpenXRAction.new()
		a.resource_name = k
		a.localized_name = k.capitalize()
		a.action_type = ACTIONS[k]
		a.toplevel_paths = PackedStringArray(HANDS)
		s.add_action(a)
		all[k] = a
	m.add_action_set(s)
	for p: String in PROFILES:
		var i := OpenXRInteractionProfile.new()
		i.interaction_profile_path = "/interaction_profiles/" + p
		var binds: Array = []
		var where: Dictionary = PROFILES[p].merged(POSES)
		for k: String in where:
			for h in 2:
				var b := OpenXRIPBinding.new()
				b.action = all[k]
				b.binding_path = "%s/%s" % [HANDS[h], where[k][h] if where[k] is Array else where[k]]
				binds.append(b)
		i.bindings = binds
		m.add_interaction_profile(i)
	print("saved: ", error_string(ResourceSaver.save(m, out)), "  ", m.get_interaction_profile_count(), " sorts of controllers")
	quit()
