class_name Saved
## The save of one cart, on the device that opened it. Friends who help see it all, but it stays here.
##   Saved.there()       is there a cart to go on with?          Saved.about()   {day = 4, coins = 128}, for a menu
##   Saved.go_on()       right before the kitchen opens. Without any call it goes on too, or begins a new one if there is none
##   Saved.start_new(everything)   the same, but the old one is laid aside, never thrown away, and a new one begins. true: every way of
##                       cooking is there from the start, to try things out. false: only soup, and travelers bring the rest
##   Saved.start_new(false, true)   a journey: an open cart, and a fire one has to build. Everything else is the endless game
##   Saved.start_new(true, true)    a journey with both carts and a camp that stands already, to try the road at once
##   Saved.old()         the carts that were laid aside, newest first: [{file, day, coins, everything}]
##   Saved.for_here(), Saved.old_ones()   the same as there() and old(), without the journeys on a phone, see core/phone.gd
##   Saved.take_back(file)   that one goes on, and today's is laid aside
##   Saved.rename(file, "The first one")   an old cart gets a name of its own, and keeps it when it is cooked on with
##   Saved.throw_away(file)  an old cart is gone for good. Nothing but the player's own second press ever calls this
## Written every morning, now and then, and when one stops, see evening.gd.
##
## Two halves: `cart` is what has to last (day, coins, what was bought, the notebook) and works with every version of the game.
## `whole` is the table exactly as it was, soup in the pot and travelers by the fire; it only counts for the same version.

const V := 4
static var dir := "user://"
const NAME := "cart.save"
const ASIDE := "old_carts"
static var journey := false                                   # and whether it is a journey, see journey/. A cart that was saved knows it by itself
static var everything := true                                # what the next new cart is like, see start_new()


static func game() -> String:
	return "%s %d" % [ProjectSettings.get_setting("application/config/version", ""), V]


static func there() -> bool:
	_wait()
	return FileAccess.file_exists(dir + NAME) or FileAccess.file_exists(dir + NAME + ".old")


static func _is_journey(c: Dictionary) -> bool:
	return c.get("parts", {}).has("Journey")


## and one this device can go on with: a phone leaves a journey where it is, it is not lost
static func for_here() -> bool:
	return there() and not (Phone.here() and _is_journey(read().get("cart", {})))


static func about() -> Dictionary:
	var c: Dictionary = read().get("cart", {})
	var out := {} if c.is_empty() else {day = c.get("day", 1), coins = c.get("coins", 0)}
	if c.get("name", ""):
		out.name = c.name
	return out


static func _in_short(c: Dictionary) -> Dictionary:
	return {} if c.is_empty() else {name = c.get("name", ""), day = c.get("day", 1), coins = c.get("coins", 0), everything = c.get("gifts", {}).get("everything", true), journey = _is_journey(c)}


static func go_on() -> void:
	both_carts = false


## empty if there is none. A file that broke while it was written doesn't count: then the one before it does
static func read() -> Dictionary:
	for f: String in [dir + NAME, dir + NAME + ".old"]:
		var w := _read(f)
		if w:
			return w
	return {}


static func _read(f: String) -> Dictionary:
	_wait()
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


static var called := ""                                      # the name of the cart one cooks with now, see rename(). evening.gd says it when it opens one


static func write(w: Dictionary) -> bool:
	if called:
		w.cart.name = called
	return _put(w, dir + NAME, true)


## The same while the cooking goes on: a slow card of a phone takes its time, and nobody should see that. Whoever wants to read it waits until it is there
static func write_soon(w: Dictionary) -> void:
	_wait()
	if called:
		w.cart.name = called
	_busy = WorkerThreadPool.add_task(_store.bind(var_to_bytes(w), dir + NAME, true))


static var _busy := -1                                        # the one that is being written right now


static func _wait() -> void:
	if _busy >= 0:
		WorkerThreadPool.wait_for_task_completion(_busy)
		_busy = -1


static func _put(w: Dictionary, to: String, keeps_old := false) -> bool:
	_wait()
	return _store(var_to_bytes(w), to, keeps_old)


static func _store(raw: PackedByteArray, to: String, keeps_old: bool) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to.get_base_dir()))
	var f := FileAccess.open(to + ".new", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer("CART".to_ascii_buffer())
	f.store_32(raw.size())
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		return false
	if keeps_old and FileAccess.file_exists(to):             # whenever the power goes, one of them is whole
		DirAccess.rename_absolute(to, to + ".old")
	return DirAccess.rename_absolute(to + ".new", to) == OK


static var both_carts := false                                # see start_new(true, true)


static func start_new(with_everything := true, as_journey := false) -> void:
	both_carts = with_everything and as_journey
	everything = with_everything and not as_journey
	journey = as_journey
	_lay_aside()


static func _lay_aside() -> void:
	if not there():
		return
	var c: Dictionary = read().get("cart", {})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + ASIDE))
	var now := int(Time.get_unix_time_from_system())
	var to := ""
	while to == "" or FileAccess.file_exists(to):
		to = "%s%s/day_%d_%d.save" % [dir, ASIDE, c.get("day", 0), now]
		now += 1
	var both := [dir + NAME, dir + NAME + ".old"]
	if _read(both[0]).is_empty():                            # a broken one: the one before it counts
		both.reverse()
	for f: String in both:
		if FileAccess.file_exists(f):
			DirAccess.rename_absolute(f, to if not FileAccess.file_exists(to) else to + ".old")


static func old() -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir + ASIDE) if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir + ASIDE)) else PackedStringArray():
		if f.ends_with(".save"):
			var c := _short_of(dir + ASIDE + "/" + f)
			if c:
				c.file = f
				c.when = f.get_basename().get_slice("_", 2).to_int()
				out.append(c)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.when > b.when)
	return out


## the ones a phone can go on with are only the endless ones
static func old_ones() -> Array:
	return old().filter(func(c: Dictionary) -> bool: return not (Phone.here() and c.journey))


static var _known := {}                                      # file -> [when it was written, what it is in short]: there may be many of them, and each is large


static func _short_of(path: String) -> Dictionary:
	var at := [FileAccess.get_modified_time(path), FileAccess.get_size(path)]
	if not _known.has(path) or _known[path][0] != at:
		_known[path] = [at, _in_short(_read(path).get("cart", {}))]
	return _known[path][1].duplicate()


const LONG_NAME := 18


static func rename(file: String, to: String) -> bool:
	var path := dir + ASIDE + "/" + file.get_file()
	var w := _read(path)
	if w.is_empty():
		return false
	w.cart.name = to.strip_edges().left(LONG_NAME)
	_known.erase(path)
	return _put(w, path)


static func throw_away(file: String) -> void:
	var path := dir + ASIDE + "/" + file.get_file()
	_known.erase(path)
	for f: String in [path, path + ".old"]:
		if file.ends_with(".save") and FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


static func take_back(file: String) -> bool:
	var from := dir + ASIDE + "/" + file.get_file()
	if _read(from).is_empty():
		return false
	_lay_aside()
	return DirAccess.rename_absolute(from, dir + NAME) == OK


# ------------------------------------------------------------ pages from a friend's cart

const FRIENDS := "friends.save"


## A dish one helped with at somebody else's cart: it waits here until one's own cart opens again. A new name for it counts too.
## only_if_there: what others said about it changes a page one has helped with, it doesn't bring another one
static func bring_home(page: Dictionary, only_if_there := false) -> void:
	var had := _from_friends()
	var all := had.filter(func(p: Dictionary) -> bool: return p.key != page.key)
	if only_if_there and all.size() == had.size():
		return
	all.append(page)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var f := FileAccess.open(dir + FRIENDS, FileAccess.WRITE)
	if f:
		f.store_var(all)


## they are in the notebook from now on, so they are only given once
static func from_friends() -> Array:
	var all := _from_friends()
	if all:
		DirAccess.remove_absolute(dir + FRIENDS)
	return all


static func _from_friends() -> Array:
	var f := FileAccess.open(dir + FRIENDS, FileAccess.READ) if FileAccess.file_exists(dir + FRIENDS) else null
	var all: Variant = f.get_var() if f and f.get_length() > 4 else null
	return (all as Array).filter(func(p: Variant) -> bool: return p is Dictionary and p.has_all(["key", "name", "dish", "by", "day"])) if all is Array else []
