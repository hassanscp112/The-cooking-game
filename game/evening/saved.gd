class_name Saved
## The save of one cart, on the device that opened it. Friends who help see it all, but it stays here.
##   Saved.there()       is there a cart to go on with?          Saved.about()   {day = 4, coins = 128}, for a menu
##   Saved.go_on()       right before the kitchen opens. Without any call it goes on too, or begins a new one if there is none
##   Saved.start_new()   the same, but the old one is laid aside, never thrown away, and a new one begins
## Written every morning, now and then, and when one stops, see evening.gd.
##
## Two halves: `cart` is what has to last (day, coins, what was bought, the notebook) and works with every version of the game.
## `whole` is the table exactly as it was, soup in the pot and travelers by the fire; it only counts for the same version.

const V := 1
static var dir := "user://"
const NAME := "cart.save"
const ASIDE := "old_carts"


static func game() -> String:
	return "%s %d" % [ProjectSettings.get_setting("application/config/version", ""), V]


static func there() -> bool:
	return FileAccess.file_exists(dir + NAME) or FileAccess.file_exists(dir + NAME + ".old")


static func about() -> Dictionary:
	var c: Dictionary = read().get("cart", {})
	return {} if c.is_empty() else {day = c.get("day", 1), coins = c.get("coins", 0)}


static func go_on() -> void:
	pass


## empty if there is none. A file that broke while it was written doesn't count: then the one before it does
static func read() -> Dictionary:
	for f: String in [dir + NAME, dir + NAME + ".old"]:
		var w := _read(f)
		if w:
			return w
	return {}


static func _read(f: String) -> Dictionary:
	if not FileAccess.file_exists(f):
		return {}
	var all := FileAccess.get_file_as_bytes(f)
	if all.size() < 12 or all.slice(0, 4).get_string_from_ascii() != "CART":
		return {}
	var long := all.decode_u32(4)
	if long < 8 or long > 64000000:
		return {}
	var raw := all.slice(8).decompress(long, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != long:
		return {}
	var w: Variant = bytes_to_var(raw)
	return w if w is Dictionary and w.get("cart") is Dictionary else {}


static func write(w: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var raw := var_to_bytes(w)
	var f := FileAccess.open(dir + NAME + ".new", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer("CART".to_ascii_buffer())
	f.store_32(raw.size())
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		return false
	if FileAccess.file_exists(dir + NAME):                   # whenever the power goes, one of them is whole
		DirAccess.rename_absolute(dir + NAME, dir + NAME + ".old")
	return DirAccess.rename_absolute(dir + NAME + ".new", dir + NAME) == OK


static func start_new() -> void:
	if not there():
		return
	var c: Dictionary = read().get("cart", {})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + ASIDE))
	var to := "%s%s/day_%d_%d.save" % [dir, ASIDE, c.get("day", 0), int(Time.get_unix_time_from_system())]
	for f: String in [dir + NAME, dir + NAME + ".old"]:
		if FileAccess.file_exists(f):
			DirAccess.rename_absolute(f, to if not FileAccess.file_exists(to) else to + ".old")
