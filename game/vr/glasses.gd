class_name Glasses
extends VrSource
## The headset itself, through OpenXR: the picture for both eyes goes into the small picture's own SubViewport, which the flat game scales up instead.

const NAMES := ["right_hand", "left_hand"]
## how fine the picture is, in lines from top to bottom for each eye. The first is the one Hassan played with, the second has
## dots as big to the eye as the flat game's on a screen on the table. 0: as fine as the headset can, without dots
const LOOKS := [700, 1050, 1550, 0]

var xr: OpenXRInterface
var room := XROrigin3D.new()
var eyes := XRCamera3D.new()
var sticks: Array[XRController3D] = []
var look := 0
var why := ""                            # what went wrong, in plain words
var _view: SubViewport


## false: there is no headset, see `why`
func start(view: SubViewport, world: Node3D) -> bool:
	_view = view
	xr = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr == null:
		why = "This version was built without VR."
		return false
	if not xr.is_initialized() and not xr.initialize():
		why = "No headset found.\n\nStart SteamVR first, wait until the headset shows its room,\nthen start this again."
		return false
	XRServer.primary_interface = xr
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)      # the headset sets the pace, not the screen
	Engine.max_fps = 0
	room.name = "Room"
	room.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	eyes.near = 0.05
	eyes.far = 70.0
	eyes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	room.add_child(eyes)
	for n in 2:
		var c := XRController3D.new()
		c.name = ["Right", "Left"][n]
		c.tracker = NAMES[n]
		c.pose = "grip"
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		room.add_child(c)
		sticks.append(c)
	world.add_child(room)
	view.use_xr = true
	var words := OS.get_cmdline_user_args()                   # -- look 2: begin with that one
	choose(int(words[1]) if words.size() == 2 and words[0] == "look" else 0)
	return true


func choose(i: int) -> void:
	look = i % LOOKS.size()
	if not Vulkan.here():                                      # drawn small, OpenGL shows nothing at all to two eyes
		return
	var lines: int = LOOKS[look]
	var full := xr.get_render_target_size().y
	_view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if lines else Viewport.SCALING_3D_MODE_BILINEAR
	_view.scaling_3d_scale = clampf(lines / full, 0.1, 1.0) if lines and full > 0.0 else 1.0
	_view.msaa_3d = Viewport.MSAA_DISABLED if lines else Viewport.MSAA_2X


func read() -> void:
	head = eyes.transform
	var h := XRServer.get_tracker("head") as XRPositionalTracker
	var p := h.get_pose("default") if h else null
	head_seen = p != null and p.has_tracking_data and head.origin != Vector3.ZERO
	for n in 2:
		var c := sticks[n]
		var s := sides[n]
		s.seen = c.get_is_active() and c.get_has_tracking_data()
		if s.seen:
			s.at = c.transform.orthonormalized()
		s.closed = maxf(c.get_float("grip"), c.get_float("trigger"))
		s.stick = c.get_vector2("primary")
		s.low = c.is_button_pressed("ax_button")
		s.high = c.is_button_pressed("by_button")


func buzz(n: int, strong: float, secs := 0.03) -> void:
	if n < sticks.size():
		sticks[n].trigger_haptic_pulse("haptic", 0.0, clampf(strong, 0.0, 1.0), secs, 0.0)


## one line about this hand, for the window on the screen
func about(n: int) -> String:
	var t := XRServer.get_tracker(NAMES[n]) as XRPositionalTracker
	if t == null or not sticks[n].get_is_active():
		return "not found"
	return ("ready" if sides[n].seen else "found, but the headset doesn't see it") + "   (%s)" % t.profile.get_file()
