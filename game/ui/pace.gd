class_name Pace
extends Node
## Writes how evenly the pictures come, once a minute and at the end, and what was going on in the longest ones: into the game's log,
## and on a PC also into pace.txt next to the game. Only numbers, only on this device.

const EVERY := 60.0
const FULL := 200000             # bytes; then the file starts anew
var kitchen: Kitchen
var _early := Early.new()
var _gaps := PackedFloat32Array()
var _work := PackedFloat32Array()
var _worst := []                 # [ms, script ms, what]
var _last := 0
var _before := 0.0               # what the scripts of the last frame took: a long frame shows up one later
var _t := 0.0
var _named := false
var _skip := 30                  # starting and changing scenes doesn't count


class Early extends Node:
	var at := 0
	func _process(_dt: float) -> void:
		at = Time.get_ticks_usec()


func _ready() -> void:
	process_priority = 1000
	_early.process_priority = -1000
	add_child(_early)


func fresh() -> void:
	_skip = 30


## how long the start took
func opened(seconds: float) -> void:
	_tell("start: the menu after %.1f s" % seconds)


func painted(seconds: float) -> void:
	_tell("start: all paints ready %.1f s after the first one" % seconds)


func _tell(line: String) -> void:
	print(line)
	_write([line])


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var start := _early.at
	var gap := (start - _last) / 1000.0
	_last = start
	var work := _before
	_before = (now - start) / 1000.0
	if _skip > 0:
		_skip -= 1
		return
	_gaps.append(gap)
	_work.append(work)
	_t += gap / 1000.0
	if _worst.size() < 8 or gap > _worst[-1][0]:
		var f := kitchen.flat
		_worst.append([gap, work, "%s %s" % [FlatHands.WORDS[f.state], (f.hand().held.kind if f.hand().held else (f.over.kind if f.over else ""))] if f else "title"])
		_worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		_worst.resize(mini(8, _worst.size()))
	if _t > EVERY:
		say()


func say() -> void:
	if _gaps.size() < 100:
		return
	_gaps.sort()
	_work.sort()
	var n := _gaps.size()
	var usual := _gaps[n / 2]
	var late := 0
	for g in _gaps:
		if g > usual * 1.6 + 1.0:
			late += 1
	var lines := PackedStringArray()
	lines.append("pace: %d pictures, usual %.1f ms, 99 %% under %.1f, longest %.1f, late %d. Scripts: usual %.2f, 99 %% under %.2f. Screen %d Hz" % [n, usual, _gaps[int(n * 0.99)], _gaps[-1], late, _work[n / 2], _work[int(n * 0.99)], roundi(DisplayServer.screen_get_refresh_rate())])
	for w: Array in _worst:
		lines.append("  %.1f ms (scripts %.1f) while %s" % w)
	print("\n".join(lines))
	_write(lines)
	_gaps.clear()
	_work.clear()
	_worst.clear()
	_t = 0.0


func _write(lines: PackedStringArray) -> void:
	if not OS.has_feature("template") or OS.has_feature("mobile"):
		return
	var path := OS.get_executable_path().get_base_dir().path_join("pace.txt")
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else null
	if f and f.get_length() < FULL:
		f.seek_end()
	else:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:                    # a folder that can't be written to: the log has it anyway
		return
	if not _named:
		_named = true
		var size := DisplayServer.window_get_size()
		f.store_line("\n== version %s, %s, %s, window %d x %d" % [ProjectSettings.get_setting("application/config/version"), Time.get_datetime_string_from_system(false, true), RenderingServer.get_video_adapter_name(), size.x, size.y])
	f.store_line("\n".join(lines))


func _exit_tree() -> void:
	say()
