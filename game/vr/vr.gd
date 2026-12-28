extends Node
## Starts the VR test, and says on the screen how it is going: what the headset doesn't show, one can read here.

var glasses := Glasses.new()
var main: VrMain
var _said := Label.new()
var _t := 0.0
var _slow := 0
var _frames := 0
var _worst := 0.0
var _told := ""
var _file: FileAccess


func _ready() -> void:
	DisplayServer.window_set_title("Cooking Hands VR test")
	var back := ColorRect.new()
	back.color = Color(0.09, 0.06, 0.05)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var top := CanvasLayer.new()
	top.layer = 101                                          # over the flat picture, which stays empty
	add_child(top)
	top.add_child(back)
	_said.position = Vector2(60, 60)
	_said.add_theme_font_size_override("font_size", 26)
	top.add_child(_said)
	_tell("engine ", Engine.get_version_info().string, "  card ", RenderingServer.get_video_adapter_name(), "  ", RenderingServer.get_current_rendering_method())
	main = VrMain.new()
	main.name = "Main"
	main.source = glasses
	if not glasses.start(main.view.view, main.world):
		_tell("NO HEADSET: ", glasses.why)
		_said.text = glasses.why
		main.free()
		main = null
		return
	_tell("headset ", glasses.xr.get_system_info(), "  picture ", glasses.xr.get_render_target_size(), "  ", glasses.xr.display_refresh_rate, " Hz")
	glasses.xr.session_begun.connect(_note.bind("session begun"))
	glasses.xr.session_focussed.connect(_note.bind("session has focus"))
	glasses.xr.session_visible.connect(_note.bind("session visible"))
	glasses.xr.session_stopping.connect(_note.bind("session stopping"))
	glasses.xr.pose_recentered.connect(func() -> void: main.me.stand_at_cart())
	_said.text = "Loading ..."
	add_child(main)
	main.start()


func _note(what: String) -> void:
	_tell("%.1f s  %s" % [Time.get_ticks_msec() * 0.001, what])


func _process(dt: float) -> void:
	if main == null or main.me == null:
		return
	_t += dt
	_frames += 1
	_worst = maxf(_worst, dt)
	if _t < 1.0:
		return
	var fps := roundi(_frames / _t)
	var lines: int = Glasses.LOOKS[glasses.look]
	_said.text = "The picture is in the headset.\n\nHeadset: %s\nRight controller: %s\nLeft controller: %s\n%d pictures a second, slowest %d ms\nPicture: %s" % [
			"seen" if glasses.head_seen else "not seen yet, put it on", glasses.about(0), glasses.about(1), fps, roundi(_worst * 1000.0), "%d lines" % lines if lines else "smooth"]
	var now := "%s / %s / %s" % [glasses.head_seen, glasses.about(0), glasses.about(1)]
	_slow += 1
	if now != _told or _slow % 10 == 0:
		_told = now
		_tell("%.0f s  head %s  right %s  left %s  %d fps, slowest %.1f ms, look %d, eyes %.2f m" % [Time.get_ticks_msec() * 0.001, glasses.head_seen, glasses.about(0), glasses.about(1), fps, _worst * 1000.0, glasses.look, glasses.head.origin.y])
	_t = 0.0
	_frames = 0
	_worst = 0.0


## into the log, and into a small file beside the game that is easy to find
func _tell(...words: Array) -> void:
	var line := "".join(words.map(func(w: Variant) -> String: return str(w)))
	print(line)
	if _file == null and not OS.has_feature("editor"):
		_file = FileAccess.open(OS.get_executable_path().get_base_dir().path_join("vr-test.txt"), FileAccess.WRITE)
	if _file:
		_file.store_line(line)
		_file.flush()
