class_name Kitchen
extends Node3D
## The table, the things on it and the cooks around it, the same for everyone who is connected.
##
## Rules for playing together:
## - Whoever holds a thing moves it for everybody. When two hold it, the first one moves it and both pull.
## - Things that only get pushed belong to whoever pushes them.
## - The host keeps the list of who has what, and has the last word.
## - Your own hands never wait for the network.

signal cooks_changed
signal says(what: String, secs: float)                            # a line for whoever plays here, see `say`
signal stirred(vessel: Item, ladle: Item, turn: float)          # every physics step while a ladle moves in a vessel; turn: radians a second
signal left(thing: Item, from: Item, into: Item)                # fell over the lip of `from`, over `into` (may be null)
signal went(number: int)                                         # this thing is gone, and with it all that others have hung on it. One with the same number may come in the same moment: a new one

const SEND := 1.0 / 25.0
const TOP := 1.0                                     # height of the cart's counter
static var TABLE := Vector2(1.72, 0.70)              # half sizes. There may be more tables: ask table_at() and top_at()

var items: Array[Item] = []
var by_id := {}                                      # the same things by their number; numbers may have gaps
var cooks := {}
var flat: FlatHands
var view: PixelView
var tables: Array[Table] = [Table.cart()]             # the counter first
var _send := 0.0
var _claimed := {}
var _rubs := {}                                      # where everybody's ladle was a frame ago
var _rub_t := 0.0
var _spoon := Vector3.INF                            # where the ladle was a moment ago
var _swirl := 0.0
var _still := {}                                     # things whose resting place has been told to everyone


var my_id := 1


var looks := false               # whoever plays here sees through the cook's eyes: not in the menu, on the way up from there or behind the cover

## A short line at the top for the cook on this device
func say(what: String, secs := 6.0) -> void:
	says.emit(what, secs)


func me() -> int:
	return my_id


## False for a friend who is only just coming in. They hear already what the others do, and there is nothing here yet that could change: how everything is
## follows in one piece, see `become`
func knows() -> bool:
	return cooks.has(multiplayer.get_unique_id())


func host() -> bool:
	return my_id == 1


## false while the connection is cut: you can go on cooking, and get the host's table back afterwards
func linked() -> bool:
	return Net.hosting if host() else Net.online


## Bigger pieces that look after themselves, each its own node with its own messages (soup, cuts). A piece may have
##   kitchen                 is set before it enters the tree
##   wet(vessel) -> bool     true: what swims in there is moved by the piece, not by the plain stirring here
##   pours(held) -> bool     true: pressing over another vessel pours, even with nothing solid in it
##   pack() / unpack(what)   for friends who come later; unpacked before the things are laid out, so it can make new things first
##   tidy()                  everything back to the start, for the checks; only the host is asked, before the things go home
##   shades()                who in it throws a shade on the ground: Vector4(x, y, z of the feet, how tall), see day/day.gd
const PARTS := {"Tripod": "res://tripod/tripod.gd", "CampPot": "res://tripod/camp_tripod.gd", "Liquids": "res://liquid/liquids.gd", "Cuts": "res://cutting/cuts.gd", "Guests": "res://travelers/guests.gd", "Pantry": "res://pantry/pantry.gd", "Slate": "res://pantry/slate.gd"}
var parts: Array[Node] = []
var shades := Shades.new()
var blocks: Array[Vector3] = []                      # round places nobody walks through: x, z, radius
var strips: Array[Rect2] = []                             # x and z, on a table: hands put nothing down here (the rail with the slips)


func _ready() -> void:
	tables[0].half = TABLE                               # a check may have chosen the wide cart since this was made
	if TABLE.y < 0.72:
		tables[0].feet = [Rect2(-2.35, -0.26, 0.65, 0.52)]        # the thin cart's shafts and the bar between them: one walks round them, not through
	shades.kitchen = self
	add_child(shades)
	for t: String in Places.TALL if Places.other.is_empty() else []:
		bring_table(t)
	_lay_table()
	for p: String in PARTS:
		bring_part(p)
	for p in Plugs.all():                                # and what brings itself, see plugs.gd
		if p.get("node"):
			bring_part(p.title)
	multiplayer.peer_disconnected.connect(_gone)


## One of the bigger pieces, by its title. A cart that hasn't bought its tea yet simply has no such piece: it can come and go in a running
## game, with everything it lays on the table (evening/gifts.gd). Every player's kitchen has to do this
func bring_part(title: String) -> Node:
	if has_node(title):
		return get_node(title)
	var file: String = PARTS.get(title, "")
	for p in Plugs.all():
		if str(p.get("title")) == title and p.get("node"):
			file = p.node
	if not ResourceLoader.exists(file):
		return null
	var n: Node = load(file).new()
	n.name = title
	n.set("kitchen", self)
	var had := {items = by_id.duplicate(), blocks = blocks.duplicate(), tables = tables.duplicate()}
	_bringing = title
	add_child(n)
	_bringing = ""
	parts.append(n)
	shades.station(n)
	_who.clear()
	_brought[title] = {items = by_id.values().filter(func(it: Item) -> bool: return had.items.get(it.id) != it), blocks = blocks.filter(func(b: Vector3) -> bool: return b not in had.blocks),
		tables = tables.filter(func(t: Table) -> bool: return not _uses.has(t.spot) and t not in had.tables)}
	return n


func drop_part(title: String) -> void:
	var n := get_node_or_null(title)
	if n == null:
		return
	var kinds := {}
	for p in Plugs.all():
		if str(p.get("title")) == title and p.get("cards"):
			kinds = p.cards
	var its: Dictionary = _brought.get(title, {items = [], blocks = [], tables = []})
	var pantry := get_node_or_null("Pantry") as Pantry
	for it in items.duplicate():
		if pantry and pantry.crates.any(func(c: Pantry.Crate) -> bool: return it.id in c.ids):
			continue                                     # what lies in a crate is the pantry's, see Pantry.only()
		if kinds.has(it.kind) or it in its.items:
			remove_item(it.id)
	for b: Vector3 in its.blocks:
		blocks.erase(b)
	for t: Table in its.tables:                          # a stove, a bench or a shelf of its own: nobody asked bring_table() for it
		tables.erase(t)
		t.queue_free()
	parts.erase(n)
	_who.clear()
	remove_child(n)
	n.queue_free()
	_brought.erase(title)
	if has_node("Liquids"):
		(get_node("Liquids") as Liquids).look_again()
	for spot: String in _uses.keys():
		if title in _uses[spot]:
			_uses[spot].erase(title)
			if _uses[spot].is_empty():
				take_table(spot)


## exactly these of the pieces that bring themselves
func only_parts(titles: Array) -> void:
	for p in Plugs.all():
		if p.get("node"):
			if p.title in titles:
				bring_part(p.title)
			else:
				drop_part(p.title)


var _brought := {}                                   # title -> {items, blocks} it came with
var _uses := {}                                      # table -> the pieces that asked for it
var _bringing := ""


## does any of the bigger pieces say yes?
func ask(what: String, about: Item) -> bool:
	return parts.any(func(p: Node) -> bool: return p.has_method(what) and p.call(what, about))


## where a thing wants to stand when it is put down about here: a pot on its fire, not a hand's width beside it
func seat_for(it: Item, at: Vector3) -> Vector3:
	for p in parts:
		if p.has_method("seat"):
			at = p.seat(it, at)
	return at


## a carrot, onions and a few more beside the board, for trying things out. The real game keeps the counter clear: they come out of the pantry's crates
static var loose := true


## a piece of the kitchen may know exactly where this belongs when it is put down here: an onion goes back into the onions. Or null
func home_for(it: Item, hit: Dictionary) -> Variant:
	for p in parts:
		if p.has_method("home_for"):
			var at: Variant = p.home_for(it, hit)
			if at != null:
				return at
	return null


## You point at something out of reach that says where on the table this goes: a bowl of soup and a slip in the rail. INF: nowhere
func goes_to(it: Item) -> Vector3:
	for p in parts:
		if p.has_method("goes_to"):
			var at: Vector3 = p.goes_to(it)
			if at != Vector3.INF:
				return at
	return Vector3.INF


func _lay_table() -> void:
	var t := func(px: float, pz: float, turn := 0.0, py := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(px, TOP + 0.002 + py, pz))
	var at := func(what: String, up := 0.0) -> Transform3D: return Places.on_counter(what, 0.002 + up)
	var bread: Vector3 = Places.spot("basket")
	var piled := 0.040 if Places.other.is_empty() else 0.0     # one bowl stands in another
	var nuts: Vector3 = Places.spot("walnuts")
	# only things you can already do something with: the rest of the kitchen comes with its own step. The second pot and board: counter/
	var plan := [
		["board", at.call("board")],
		["pot", at.call("pot", Embers.TALL)], ["jug", at.call("jug")], ["jug", at.call("jug_2")], ["lid", at.call("lid")],
		["ladle", Transform3D(Basis(Vector3.RIGHT, 0.25) * Basis(Vector3.UP, -PI / 2 + 0.08) * Basis.from_euler(Cards.all.ladle.lay * PI / 180.0), Vector3(Places.spot("ladle").x, TOP + 0.052, Places.spot("ladle").y))],      # hangs at the tripod
		["bowl", at.call("walnuts")], ["bowl", at.call("bowl_4", piled)],
		["basket", at.call("basket")], ["loaf_1", t.call(bread.x - 0.08, bread.y - 0.02, 20, 0.02)], ["loaf_2", t.call(bread.x + 0.10, bread.y + 0.02, 80, 0.02)],
		["knife", ToolRest.home("knife")],
	]
	var bowls := [["bowl", at.call("bowl_1")], ["bowl", at.call("bowl_2")], ["bowl", at.call("bowl_3", piled)]]
	if loose and Places.other.is_empty():                       # one waits beside the cart's own knives
		bowls.append(["carrot", at.call("board", 0.034)])
	for k in 8:
		var a := TAU * k / 8.0
		var r := 0.030 if k % 2 else 0.018
		plan.append(["walnut", t.call(nuts.x + cos(a) * r, nuts.y + sin(a) * r, k * 77.0, 0.03 + 0.012 * k)])
	if loose and Places.other.is_empty():
		var c := func(side: float, off: float, turn := 0.0) -> Transform3D:      # on the cutting table and its first board
			return Transform3D(Basis(Vector3.UP, deg_to_rad(turn) + Places.line("cutting")[1]), Places.on_table("cutting", side, off, TOP + 0.002 + (0.034 if absf(side - 0.31) < 0.28 and off < 0.0 else 0.0)))
		plan += [["carrot", c.call(0.31, -0.20, 82)], ["carrot", c.call(-0.16, 0.20, 84)], ["carrot", c.call(-0.16, 0.27, 90)], ["onion", c.call(0.70, -0.20, 40)], ["onion", c.call(0.79, -0.24, 160)],
			["mushroom", c.call(0.65, -0.09)], ["mushroom", c.call(0.76, -0.10, 130)], ["mushroom", c.call(0.85, -0.09, 230)], ["meat", c.call(-0.38, 0.24, 70)]]
	elif loose:
		plan += [
			["carrot", t.call(-0.42, -0.46, 82, 0.034)], ["carrot", t.call(-0.86, 0.24, -84)], ["carrot", t.call(-0.84, 0.32, -90)],
			["onion", t.call(-0.64, 0.24, 40)], ["onion", t.call(-0.60, 0.34, 160)],
			["mushroom", t.call(-0.40, -0.18, 0)], ["mushroom", t.call(-0.32, -0.13, 130)], ["mushroom", t.call(-0.43, -0.09, 230)],
			["meat", t.call(-0.10, 0.22, 70)],
		]
	for p in plan + bowls:
		_laid.append([p[0], items.size(), p[1]])
		make(p[0], items.size(), p[1])


## a whole new thing. Everybody has to do this with the same number
func make(k: String, id: int, at: Transform3D) -> Item:
	if by_id.has(id):                                        # two pieces of the kitchen count from the same number, see "Numbers" in the README
		push_error("%d is a %s already, now it is a %s, too" % [id, by_id[id].kind, k])
	var c: Dictionary = Cards.all.get(k, {})
	var own: String = c.get("own", c.get("of", ""))
	var it: Item = load(own).new() if own else Food.new() if Foods.has(k) else Item.new()
	it.setup(k, id, at, self)
	add_item(it)
	return it


## Gone for everybody: a scrap on the ground, or something that was laid back into its crate. `down`: it sinks into the heap.
## Whoever moves it says so
func vanish(it: Item, down := false) -> void:
	if linked() and multiplayer.get_peers():
		_say_vanish.rpc(it.id, down)
	_vanish(it.id, down)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_vanish(id: int, down: bool) -> void:
	var who := multiplayer.get_remote_sender_id()
	if thing(id) and (who == 1 or thing(id).boss == who):
		_vanish(id, down)


func _vanish(id: int, down: bool) -> void:
	var it := thing(id)
	if it == null:
		return
	var skin := it.skin
	var at := skin.global_transform
	it.remove_child(skin)
	add_child(skin)
	skin.global_transform = at
	skin.material_overlay = null
	var t := skin.create_tween()
	t.tween_property(skin, "position:y", skin.position.y - (0.08 if down else 0.05), 0.35).set_ease(Tween.EASE_IN)
	t.tween_callback(skin.queue_free)
	remove_item(id)


## A new thing on the table, already set up (Item.setup). Everybody has to do this with the same number, see new_id()
func add_item(it: Item) -> void:
	add_child(it)
	items.append(it)
	_changed()
	by_id[it.id] = it
	_still[it.id] = false
	if not it.mine():                                        # made by the host while we watch: ours must not fall by itself, or it comes to lie elsewhere
		it.settle()


func remove_item(id: int) -> void:
	var it := thing(id)
	if it == null:
		return
	for h in it.holders.duplicate():
		_unhold(h.cook.peer, h.number)
	if not it._led:
		it.wake_round()
	it.empty_out()
	it.unload()
	it.ride(null)
	if it.inside:
		it.inside.cargo.erase(it)
	items.erase(it)
	_changed()
	by_id.erase(id)
	_still.erase(id)
	shades.forget(id)
	it.tree_exited.connect(_orphans.call_deferred, CONNECT_ONE_SHOT)
	it.queue_free()
	went.emit(id)


## Whatever still counts as lying in a thing that is gone now: until the end of its last picture somebody may have put it in.
## Everybody asks `it.inside is ...`, and with something gone in there a release build stops without a word
func _orphans() -> void:
	for o: Item in items:
		if typeof(o.inside) == TYPE_OBJECT and not is_instance_valid(o.inside):      # `== null` is true for what is gone as well
			o.inside = null
			o.afloat = false
			o.settle()
		if typeof(o.carrier) == TYPE_OBJECT and not is_instance_valid(o.carrier):
			o.carrier = null
			o.settle()
		if o is Food and typeof(o.on_body) == TYPE_OBJECT and not is_instance_valid(o.on_body):
			o.on_body = null
			o.settle()


## the thing with this number, or null
func thing(id: int) -> Item:
	return by_id.get(id)


## All things of a kind, or all that are made by a script: every(NoodleBundle). Whoever looks for something in every picture asks here,
## for there are hundreds of things. Not to be changed: it is the same list for everybody until something comes or goes
func of(kind: String) -> Array:
	if not _lists.has(kind):
		_lists[kind] = items.filter(func(it: Item) -> bool: return it.kind == kind)
	return _lists[kind]


func every(made_by: Script) -> Array:
	if not _lists.has(made_by):
		_lists[made_by] = items.filter(func(it: Item) -> bool: return is_instance_of(it, made_by))
	return _lists[made_by]


## all things whose card says this about them: having("covers") are the lids
func having(word: String) -> Array:
	if not _said.has(word):
		_said[word] = items.filter(func(it: Item) -> bool: return it.card.has(word))
	return _said[word]


func _changed() -> void:
	comings += 1
	_lists.clear()
	_said.clear()
	_loose_at = -1


## what the physics moves here: nobody holds it, and it lies in no crate. Gathered again when something was let go or taken (Item.settle),
## and a few times a second in any case, so look at the thing itself before you do something with it
func free_ones() -> Array[Item]:
	var now := Engine.get_physics_frames()
	if _loose_at < 0 or now - _loose_at > 5:
		_loose_at = now
		_loose = []
		for it in items:
			if not it.freeze and not it.inside:
				_loose.append(it)
	return _loose


## and those of them that move just now: what falls, rolls or flies
func moving_ones() -> Array[Item]:
	var now := Engine.get_physics_frames()
	if _loose_at < 0 or now != _moving_at:
		_moving_at = now
		_moving = []
		for it in free_ones():
			if not it.sleeping:
				_moving.append(it)
	return _moving


## what anybody has in their hands, each thing once
func in_hands() -> Array[Item]:
	var out: Array[Item] = []
	for c: Cook in cooks.values():
		for h in c.hands:
			if h.held and h.held not in out:
				out.append(h.held)
	return out


## the parts of the kitchen that can do this, by the name of what they are asked
func who(can: StringName) -> Array:
	if parts.size() != _askers:
		_askers = parts.size()
		_who.clear()
	if not _who.has(can):
		_who[can] = parts.filter(func(p: Node) -> bool: return p.has_method(can))
	return _who[can]


## Counts every thing that comes or goes. Whoever keeps a list of things asks this, not how many there are:
## one gone and one new in the same moment is the same number, and the list holds something that is gone
var comings := 0
var _lists := {}
var _said := {}
var _loose: Array[Item] = []
var _loose_at := -1
var _moving: Array[Item] = []
var _moving_at := -1
var _who := {}
var _askers := 0


## A number nobody else takes: every seat has its own seven thousand, so nobody waits for the host. None is given twice as long as
## anybody remembers the first one, for things come and go all evening
func new_id() -> int:
	var from := 7000 * (1 + (my_cook().seat if my_cook() else 0))
	if _numbered < from or _numbered >= from + 6999:
		_numbered = from - 1
	_numbered += 1
	while by_id.has(_numbered) or parts.any(func(p: Node) -> bool: return p.has_method("knows") and p.knows(_numbered)):
		_numbered += 1
	return _numbered


var _numbered := 0
var _laid := []                                      # what lies on the table at the start: [kind, number, place]


func add_cook(who: int, seat: int, title: String) -> Cook:
	var c := Cook.new()
	add_child(c)
	c.setup(self, who, seat, who == me())
	c.title = title
	cooks[who] = c
	if who == me():
		view.use_camera(c.camera)
		flat = FlatHands.new()
		flat.cook = c
	cooks_changed.emit()
	return c


func my_cook() -> Cook:
	return cooks.get(me())


## a free place at the table; four of them
func free_seat() -> int:
	for s in 4:
		var used := false
		for c in cooks.values():
			used = used or c.seat == s
		if not used:
			return s
	return -1


## The table this place belongs to, the nearest one
func table_at(p: Vector2) -> Table:
	var best := tables[0]
	var near := best.gap(p)
	for i in range(1, tables.size()):
		var g := tables[i].gap(p)
		if g < near:
			near = g
			best = tables[i]
	return best


## and how high that is
func top_at(p: Vector2) -> float:
	return table_at(p).top


## how far a pair of feet is from the edge of the nearest table
func table_gap(p: Vector2) -> float:
	return table_at(p).gap(p)


## One more table beside the cart, see Table.SPOTS. Every player's kitchen has to do this
func bring_table(spot: String) -> Table:
	if _bringing:
		_uses.get_or_add(spot, []).append(_bringing)
	for t in tables:
		if t.spot == spot:
			return t
	var t := Table.on(spot)
	add_child(t)
	tables.append(t)
	return t


func take_table(spot: String) -> void:
	_uses.erase(spot)
	for t in tables.slice(1):
		if t.spot == spot:
			tables.erase(t)
			remove_child(t)
			t.queue_free()


## at the table or beside a pot, where one stops and works
func by_work(p: Vector2, near: float) -> bool:
	return table_gap(p) < near or blocks.any(func(b: Vector3) -> bool: return p.distance_to(Vector2(b.x, b.y)) < b.z + near - 0.12)      # they are bigger than what stands there, see pantry.gd


## what feet stand on: the ground, or a log if they are up there already
func floor_at(p: Vector2, feet: float) -> float:
	return maxf(Clearing.bed(p), Clearing.log_top(p, feet))


## the same for a cook on foot: through water, no deeper than the waist, and over anything low, with a soft way up instead of a step
func ground_for(p: Vector2, feet: float) -> float:
	return Clearing.ground_for(p, feet)


## where a cook on foot ends up who wants to go there: through any water, over logs, stones and stumps. Hassan: "i should walk over anything"
func way_for(from: Vector2, to: Vector2, feet: float) -> Vector2:
	return room_for(from, to, feet, true)


## where a cook ends up who wants to go there. `feet`: how high they are
func room_for(_from: Vector2, to: Vector2, feet := -INF, afoot := false) -> Vector2:
	var q := to
	for t in tables:                                   # keep out of the cart, slide along it
		q = t.room_for(q, 0.30)
	q = Clearing.room_for(q, feet, afoot)
	for b in blocks:
		var d := q - Vector2(b.x, b.y)
		if d.length() < b.z:
			q = Vector2(b.x, b.y) + (d.normalized() if d.length() > 0.001 else Vector2.UP) * b.z
	return q


## what lies in a vessel, or on a board
func riders(it: Item) -> Array[Item]:
	var out: Array[Item] = []
	if it is Haul:                                           # a whole station: what stands on it
		return it.load_up()
	if not it.card.solid[0].has("wall") and not it.card.has("tray"):
		return out
	var first: Dictionary = it.card.solid[0]
	var far: float = float(first.wall[-1][0]) + float(first.wall[-1][1]) + 0.06 if first.has("wall") else (it.card.tray as Vector3).length() + float(it.card.get("heaped", 0.07))
	var at := it.global_position
	far *= far
	for o in items:
		if o.position.distance_squared_to(at) < far and o != it and o.holders.is_empty() and (o.inside == null or o.inside == it) and not o.afloat and _lies_in(it, o):
			out.append(o)
	return out


func _lies_in(it: Item, o: Item) -> bool:
	return _within(it, o) and not (_within(o, it) and _holds(o, it))


## Both are within each other's walls, like a bowl right in the middle of a pot: is it `o` that holds `it`? Or the pot would hang on the bowl you take out.
## Upright it is the lower one. If one has fallen over, the wider one
static func _holds(o: Item, it: Item) -> bool:
	var stands := o.global_basis.y.y > 0.8 and it.global_basis.y.y > 0.8
	var wider := o.round_part() - it.round_part()
	return o.global_position.y < it.global_position.y if stands or absf(wider) < 0.005 else wider > 0.0


## is `o` within the walls of `it`, or on top of it if that is flat?
static func _within(it: Item, o: Item) -> bool:
	if not it.card.solid[0].has("wall") and not it.card.has("tray"):
		return false
	if it.global_basis.y.y < -0.2:                            # it has come to lie upside down: what is under it stays there
		return false
	var p := it.global_transform.affine_inverse() * (o.global_position + o.global_basis.y * 0.01)
	if o is Food and o.skin.mesh and Plates.is_one(it):       # a whole breast is held by its end, and that is over the rim: its middle counts
		var mid := it.global_transform.affine_inverse() * (o.global_transform * o.shapes_middle())
		if Vector2(p.x - mid.x, p.z - mid.z).length() > 0.06:
			p = mid
	if o.kind == it.kind and p.y < 0.012:                     # plates in a stack: the lower one doesn't lie in the upper one
		return false
	var first: Dictionary = it.card.solid[0]
	if first.has("wall"):
		var w: Array = first.wall[-1]
		if it.global_basis.y.y < 0.3 and o.wide() > float(w[0]) or o.card.solid[0].has("wall") and o.round_part() > float(w[0]) * 1.3 and p.y < float(w[1]) * 0.5:
			return false                                         # a pot or a tray doesn't fit into a bowl: that one lies on its side in the pot
		var lean := 0.02 if o.card.solid[-1].has("bar") else 0.0      # a ladle that lies across it, its bowl on the rim
		return Vector2(p.x, p.z).length() < float(w[0]) + lean and p.y > -0.01 and p.y < float(w[1]) + float(it.card.get("heaped", 0.05)) + lean
	var t: Vector3 = it.card.tray
	var lip := 0.012 if it.card.has("heaped") else 0.0         # what leans on the edge of a tray comes along
	return absf(p.x) < t.x + lip and absf(p.z) < t.z + lip and p.y > t.y - 0.01 and p.y < t.y + float(it.card.get("heaped", 0.06))


## the vessel whose opening this point is over (or in), if any. Of two that stand in each other the upper one
func vessel_at(p: Vector3, but: Item, more := 0.0) -> Item:
	var best: Item = null
	for o in items:
		if o != but and o.is_vessel():
			var r: float = o.card.solid[0].wall[-1][0]
			if Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() < r + more and p.y > o.global_position.y - 0.02:
				if best == null or o.global_position.y > best.global_position.y:
					best = o
	return best


func rim_of(o: Item) -> float:
	var first: Dictionary = o.card.solid[0]
	return o.global_position.y + (float(first.wall[-1][1]) if first.has("wall") else 0.08)      # a cruet has no rim: a hand's breadth over it


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	var me := my_cook()
	if me:
		for h in me.hands:
			if h.held:
				h.held.stay()
	if flat and me:
		flat.look_round(dt)
	for c in cooks.values():
		c.frame(dt)
	if flat and my_cook():
		flat.view_size = view.view.size
		flat.frame(dt)
	for it in in_hands():
		if it.mine():
			it.follow(dt)
	for c in cooks.values():
		c.after(dt)
		_hear_ladle(c, dt)


func _physics_process(dt: float) -> void:
	var c := my_cook()
	if c:
		for h in c.hands:
			if h.held and h.held.kind == "ladle":
				_stir(h.held, dt)
			elif h.held == null and h.mood == "press" and h.push > 0.05 and (Engine.get_physics_frames() + h.number) % 3 == 0:      # two hands take turns
				for it in items:
					if it is Dough and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(h.aim.origin) < 0.30:
						it.feel(h.press_points(), h.number)
	_send += dt
	if _send >= SEND:
		_send = 0.0
		if linked() and multiplayer.get_peers():
			_tell_hands()
			_tell_items()


## metal on metal: a ladle going round in a dry pot, your own or a friend's
func _hear_ladle(c: Cook, dt: float) -> void:
	for h in c.hands:
		if h.held == null or h.held.kind != "ladle":
			continue
		var p := h.held.global_position
		var was: Vector3 = _rubs.get(c.peer, p)
		_rubs[c.peer] = p
		_rub_t = maxf(0.0, _rub_t - dt)
		var speed := (p - was).length() / maxf(dt, 0.001)
		if speed < 0.10 or speed > 3.0 or _rub_t > 0.0:
			continue
		var v := vessel_at(p, h.held)
		if v and p.y < rim_of(v) - 0.02 and not ask("wet", v):
			_rub_t = 0.34
			Sfx.play("stir", p, clampf(speed * 0.45, 0.08, 0.35))


## a ladle going round takes everything in the pot along with it
func _stir(ladle: Item, dt: float) -> void:
	var p := ladle.global_position
	var v := vessel_at(p, ladle)
	if v == null or p.y > rim_of(v):
		_spoon = Vector3.INF
		_swirl = 0.0
		return
	var vel := (p - _spoon) / dt if _spoon != Vector3.INF else Vector3.ZERO
	_spoon = p
	var r := p - v.global_position
	var spin := (vel.x * r.z - vel.z * r.x) / maxf(r.x * r.x + r.z * r.z, 0.0025)
	_swirl = lerpf(_swirl, clampf(spin, -10.0, 10.0), 0.16)
	stirred.emit(v, ladle, _swirl)
	if ask("wet", v):
		return
	for o in riders(v):
		if o.kind == "lid":
			continue
		if not o.mine():
			claim(o)
			continue
		if absf(_swirl) < 0.4 and vel.length() < 0.05:
			continue
		var q := o.global_position - v.global_position
		var want := Vector3(q.z, 0, -q.x) * _swirl * 0.9
		var near := 1.0 - smoothstep(0.03, 0.07, Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length())
		want = want.lerp(vel * 0.9, near * 0.6)
		o.sleeping = false
		o.linear_velocity = Vector3(lerpf(o.linear_velocity.x, want.x, 0.35), o.linear_velocity.y, lerpf(o.linear_velocity.z, want.z, 0.35))


func fell_out(it: Item) -> void:
	Sfx.buzz(10)
	it.quiet = 0.0
	_still[it.id] = false
	if linked() and multiplayer.get_peers():
		_say_out.rpc(it.id)


## a friend has tipped it out of what they carry
@rpc("any_peer", "reliable")
func _say_out(id: int) -> void:
	var it := thing(id)
	if it and it.boss == multiplayer.get_remote_sender_id():
		it.ride(null)


# ---------------------------------------------------------------- holding

func grab(h: Hand, it: Item, g: Transform3D) -> void:
	if Glide.lost(g, "the hand on " + it.kind):
		g = it.easy_grip(h.side, Vector3.ZERO, Vector3.BACK)
	_hold(me(), h.number, it.id, g)
	Sfx.play("grab", it.global_position, 0.5)
	Sfx.buzz(18)
	if host():
		_say_hold.rpc(me(), h.number, it.id, g, it.boss, _ids(it.cargo))
	elif linked():
		_ask_hold.rpc_id(1, h.number, it.id, g, _ids(it.cargo))


## the hand takes another grip on what it already holds. `turns`: the hand stays, the thing turns in it
func shift(h: Hand, g: Transform3D, secs: float, turns := false) -> void:
	if Glide.lost(g, "the hand that wanders"):
		return
	if h.held == null or g.is_equal_approx(h.use):
		return
	h.shift(g, secs, turns)
	if host():
		_say_shift.rpc(me(), h.number, g, secs, turns)
	elif linked():
		_ask_shift.rpc_id(1, h.number, g, secs, turns)


@rpc("any_peer", "reliable")
func _ask_shift(n: int, g: Transform3D, secs: float, turns: bool) -> void:
	var who := multiplayer.get_remote_sender_id()
	if host() and cooks.has(who) and n >= 0 and n <= 1 and g.is_finite():
		cooks[who].hands[n].shift(g, secs, turns)
		_say_shift.rpc(who, n, g, secs, turns)


@rpc("authority", "reliable")
func _say_shift(who: int, n: int, g: Transform3D, secs: float, turns: bool) -> void:
	if who != me() and cooks.has(who):
		cooks[who].hands[n].shift(g, secs, turns)


func release(h: Hand) -> void:
	var it := h.held
	if it == null:
		return
	_unhold(me(), h.number)
	Sfx.buzz(8)
	if host():
		_say_unhold.rpc(me(), h.number, it.boss)
	elif linked():
		_ask_unhold.rpc_id(1, h.number)


func _hold(who: int, n: int, id: int, g: Transform3D) -> void:
	var c: Cook = cooks.get(who)
	if c == null:
		return
	var h := c.hands[n]
	if h.held:
		_unhold(who, n)
	var it := thing(id)
	if it == null:
		return
	for o in it.holders.duplicate():                         # taken out of a friend's hand: that is how things are passed on
		if o.cook != c:
			_unhold(o.cook.peer, o.number)
	if it.inside:                                            # taken out of what a friend is carrying, or off your own tray: a bowl with all that is in it
		var from := it.inside
		from.cargo.erase(it)
		it.inside = null
		if it.is_vessel() and not from.is_vessel():
			for o in from.cargo.duplicate():
				if not o.afloat and _lies_in(it, o):
					from.cargo.erase(o)
					o.inside = null
	it.ride(null)
	var fast := it.pace().length() if it.holders.is_empty() else 0.0
	if it.holders.is_empty():
		var full := riders(it)
		it.set_boss(who)
		if who == me():
			for o in full:
				o.set_boss(who)
			it.fill(full)
	it.holders.append(h)
	it.hold_changed()
	h.hold(it, g, fast)


static func _ids(what: Array[Item]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for o in what:
		out.append(o.id)
	return out


## what a friend has in the bowl they just took goes with it, all of it at once: told, not guessed
func _load(it: Item, who: int, full: PackedInt32Array) -> void:
	for i in full:
		var o := thing(i)
		if o and o.inside and o.inside != it and not o.afloat:   # it was on my tray with that bowl
			o.inside.cargo.erase(o)
			o.inside = null
		if o and o.holders.is_empty() and o.inside == null:
			o.set_boss(who)
			o.ride(it)


func _unhold(who: int, n: int) -> void:
	var c: Cook = cooks.get(who)
	if c == null or c.hands[n].held == null:
		return
	var h := c.hands[n]
	var it := h.held
	h.let_go()
	it.holders.erase(h)
	if it.holders.is_empty():
		it.unload()
	it.hold_changed()
	if it.holders:
		it.set_boss(it.holders[0].cook.peer)            # the other one has it now


@rpc("any_peer", "reliable")
func _ask_hold(n: int, id: int, g: Transform3D, full: PackedInt32Array) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not host() or not cooks.has(who) or thing(id) == null or n < 0 or n > 1:
		return
	_hold(who, n, id, g)
	_load(thing(id), who, full)
	_say_hold.rpc(who, n, id, g, thing(id).boss, full)


@rpc("authority", "reliable")
func _say_hold(who: int, n: int, id: int, g: Transform3D, boss: int, full: PackedInt32Array) -> void:
	if who != me() and cooks.has(who):
		_hold(who, n, id, g)
		if thing(id):
			_load(thing(id), who, full)
	if thing(id):
		thing(id).set_boss(boss)


@rpc("any_peer", "reliable")
func _ask_unhold(n: int) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not host() or not cooks.has(who) or n < 0 or n > 1:
		return
	var it: Item = cooks[who].hands[n].held
	_unhold(who, n)
	if it:
		_say_unhold.rpc(who, n, it.boss)


@rpc("authority", "reliable")
func _say_unhold(who: int, n: int, boss: int) -> void:
	if not cooks.has(who):
		return
	var it: Item = cooks[who].hands[n].held
	if who != me():
		_unhold(who, n)
	if it:
		it.set_boss(boss)


# ---------------------------------------------------------------- pushing

func claim(it: Item) -> void:
	if it.mine() or it.holders or it.inside or Time.get_ticks_msec() - int(_claimed.get(it.id, -999)) < 250:
		return
	_claimed[it.id] = Time.get_ticks_msec()
	it.set_boss(me())
	if host():
		_say_boss.rpc(it.id, me())
	elif linked():
		_ask_boss.rpc_id(1, it.id)


@rpc("any_peer", "reliable")
func _ask_boss(id: int) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not host() or not cooks.has(who) or thing(id) == null:
		return
	var it := thing(id)
	if it.holders.is_empty() and it.inside == null and it.carrier == null:      # not what rides on somebody's knife
		it.set_boss(who)
	_say_boss.rpc(id, it.boss)


@rpc("authority", "reliable")
func _say_boss(id: int, who: int) -> void:
	if thing(id):
		thing(id).set_boss(who)


# ---------------------------------------------------------------- telling each other where things are

func _tell_hands() -> void:
	if my_cook():
		_hear_hands.rpc(hands_news(my_cook()))


func hands_news(c: Cook) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	for f in [c.head.x, c.head.y, c.head.z]:                 # whole numbers of 4 bytes: half ones jump by 6 cm out in the village
		b.put_float(f)
	for f in [wrapf(c.yaw, -PI, PI), c.pitch, c.air]:        # who turns round and round has a bigger and bigger yaw
		b.put_half(f)
	for h in c.hands:
		_put_place(b, h.aim)
		b.put_u8(int(clampf(h.squeeze, 0, 1) * 15) | int(clampf(h.push, 0, 1) * 15) << 4)
		b.put_u8(Hand.MOODS.find("busy" if flat and flat.busy(h) else h.mood) | (128 if c.stride.walks() else 0))
	return b.data_array


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _hear_hands(data: PackedByteArray) -> void:
	var c: Cook = cooks.get(multiplayer.get_remote_sender_id())
	if c == null or data.size() != 18 + 2 * 22:
		return
	var n := read_hands(data)
	if not n.head.is_finite() or Glide.lost(n.aim[0], "a friend's hand") or Glide.lost(n.aim[1], "a friend's hand"):
		return
	c.news = n
	c.news_age = 0.0


static func read_hands(data: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var n := {head = Vector3(b.get_float(), b.get_float(), b.get_float()), yaw = b.get_half(), pitch = b.get_half(), air = b.get_half(), aim = [], squeeze = [], push = [], mood = [], walks = false}
	for k in 2:
		n.aim.append(_get_place(b))
		var s := b.get_u8()
		n.squeeze.append((s & 15) / 15.0)
		n.push.append((s >> 4) / 15.0)
		var m := b.get_u8()
		n.walks = m > 127                                    # with its own feet, not pushed by somebody
		n.mood.append(clampi(m & 127, 0, Hand.MOODS.size() - 1))
	return n


func _put_place(b: StreamPeerBuffer, t: Transform3D) -> void:
	b.put_float(t.origin.x)
	b.put_float(t.origin.y)
	b.put_float(t.origin.z)
	var q := t.basis.orthonormalized().get_rotation_quaternion()
	for f in [q.x, q.y, q.z, q.w]:
		b.put_half(f)


static func _get_place(b: StreamPeerBuffer) -> Transform3D:
	var o := Vector3(b.get_float(), b.get_float(), b.get_float())
	var q := Quaternion(b.get_half(), b.get_half(), b.get_half(), b.get_half())
	return Transform3D(Basis(q.normalized()) if q.length_squared() > 0.1 else Basis(), o)


func _tell_items() -> void:
	var b := StreamPeerBuffer.new()
	var rest := StreamPeerBuffer.new()
	for it in items:
		if not it.mine():
			continue
		if it.quiet > 0.4:
			if not _still[it.id]:                          # say once, for sure, where it came to rest
				_still[it.id] = true
				_put_item(rest, it)
			continue
		_still[it.id] = false
		_put_item(b, it)
		if b.get_size() > 1100:
			_hear_items.rpc(b.data_array)
			b = StreamPeerBuffer.new()
	if b.get_size():
		_hear_items.rpc(b.data_array)
	if rest.get_size():
		_hear_rest.rpc(rest.data_array)


func _put_item(b: StreamPeerBuffer, it: Item) -> void:
	b.put_u16(it.id)
	_put_place(b, it.global_transform)
	for f in [it.linear_velocity.x, it.linear_velocity.y, it.linear_velocity.z]:
		b.put_half(f)


@rpc("any_peer", "unreliable_ordered", "call_remote", 2)
func _hear_items(data: PackedByteArray) -> void:
	_read_items(data, multiplayer.get_remote_sender_id())


@rpc("any_peer", "reliable", "call_remote", 3)
func _hear_rest(data: PackedByteArray) -> void:
	_read_items(data, multiplayer.get_remote_sender_id())


func _read_items(data: PackedByteArray, who: int) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var heard: Array[Item] = []
	while b.get_position() + 28 <= data.size():
		var id := b.get_u16()
		var t := _get_place(b)
		var vel := Vector3(b.get_half(), b.get_half(), b.get_half())
		var it := thing(id)
		if it and it.boss == who and vel.is_finite() and not Glide.lost(t, it.kind + " from a friend"):      # only the one who has it may move it
			it.hear(t, vel)
			heard.append(it)
	for it in heard:
		if it.carrier and it.carrier in heard:                              # both from the same moment: this is how it lies in there
			it.sits(it.carrier)


## "Tidy the table" on the slate: what lies about goes back to its place. Nothing else changes, see Homeward.everything()
func straighten() -> void:
	if host():
		Homeward.at(self).everything()
	elif linked():
		_ask_tidy.rpc_id(1)


## what Homeward sends home: friends see it fly by and leave it alone
func tell_homing(ids: PackedInt32Array, secs: float) -> void:
	if linked() and multiplayer.get_peers():
		_say_homing.rpc(ids, secs)


@rpc("authority", "reliable", "call_remote", 4)
func _say_homing(ids: PackedInt32Array, secs: float) -> void:
	for id in ids:
		if thing(id):
			thing(id).homes_by = Time.get_ticks_msec() + int(clampf(secs, 0.0, 5.0) * 1000.0)


## The whole kitchen as on the first morning: full pots, new fires, whole food, the first day. Only for checks and the machine that practises:
## no player ever gets this, for everything they cooked would be gone. What they press is straighten()
func tidy() -> void:
	if not host():
		return
	for p in parts:
		if p.has_method("tidy"):
			p.tidy()
	_lay_again()
	if linked() and multiplayer.get_peers():
		_lay_again.rpc()
	for it in items:
		if it.holders.is_empty() and it.inside == null and not it.shelved:
			it.set_boss(1)
			_say_boss.rpc(it.id, 1)
			if it is Dough:
				it.fresh()
				_say_dough.rpc(it.id, it.pack())
			it.global_transform = it.home
			it.linear_velocity = Vector3.ZERO
			it.angular_velocity = Vector3.ZERO
			it.reset_physics_interpolation()
			it.quiet = 0.0
			_still[it.id] = false
	Sfx.play("puff", Vector3(0, 1.1, 0), 0.6)


## what was eaten is there again
@rpc("authority", "reliable", "call_remote", 4)
func _lay_again() -> void:
	for p: Array in _laid:
		if thing(p[1]) == null and not _belongs_away(p[0]):
			make(p[0], p[1], p[2])


## a thing of a piece that this cart doesn't have (yet)
func _belongs_away(kind: String) -> bool:
	return Plugs.all().any(func(p: RefCounted) -> bool: return p.get("node") and p.get("cards") and p.cards.has(kind) and not has_node(str(p.title)))


@rpc("any_peer", "reliable")
func _ask_tidy() -> void:
	if host() and cooks.has(multiplayer.get_remote_sender_id()):
		straighten()


func go_home(it: Item) -> void:
	var t := it.home
	t.origin.y += 0.12
	it.global_transform = t
	it.linear_velocity = Vector3.ZERO
	it.angular_velocity = Vector3.ZERO
	it.reset_physics_interpolation()
	Sfx.play("puff", t.origin, 0.5)


func knock(it: Item, other: String, loud: float) -> void:
	Sfx.hit(it.card.sound, other, it.global_position, loud, it.mass)
	if it.holders and it.holders[0].cook == my_cook() and loud > 0.2:
		Sfx.buzz(int(6 + loud * 16))
	if linked() and multiplayer.get_peers():
		_hear_knock.rpc(it.id, other, loud)


@rpc("any_peer", "unreliable", "call_remote", 1)
func _hear_knock(id: int, other: String, loud: float) -> void:
	var it := thing(id)
	if it and other in Sfx.STUFF:
		Sfx.hit(it.card.sound, other, it.global_position, clampf(loud, 0, 1), it.mass)


# ---------------------------------------------------------------- dough: only the presses travel

func press(d: Dough, points: Array) -> void:
	d.press(points)
	if linked() and multiplayer.get_peers():
		_hear_press.rpc(d.id, points)


func press_end(food: Item) -> void:
	if food is Dough:
		if host():
			_say_dough.rpc(food.id, food.pack())
		elif linked():
			_ask_dough.rpc_id(1, food.id)


@rpc("any_peer", "reliable", "call_remote", 4)
func _hear_press(id: int, points: Array) -> void:
	if not (thing(id) is Dough) or points.size() > 12:
		return
	for p in points:
		if not (p is Array) or p.size() != 6 or not is_finite(p[0] + p[1] + p[2] + p[3] + p[4] + p[5]) or p[3] < 0.004 or p[3] > 0.08:
			return
	(thing(id) as Dough).press(points)


## after each press the host's lump counts, so two lumps can never drift apart for long
@rpc("any_peer", "reliable", "call_remote", 4)
func _ask_dough(id: int) -> void:
	if host() and thing(id) is Dough:
		_say_dough.rpc(id, (thing(id) as Dough).pack())


@rpc("authority", "reliable", "call_remote", 4)
func _say_dough(id: int, data: PackedByteArray) -> void:
	if thing(id) is Dough:
		thing(id).unpack(data)


# ---------------------------------------------------------------- fun between friends

## a friend flies: `push` in metres a second
func shove(o: Cook, push: Vector2) -> void:
	push = push.limit_length(8.0)
	_feel_shove(o.peer, push)
	if linked() and multiplayer.get_peers():
		_say_shove.rpc(o.peer, push)


@rpc("any_peer", "reliable")
func _say_shove(who: int, push: Vector2) -> void:
	if cooks.has(multiplayer.get_remote_sender_id()) and push.is_finite():
		_feel_shove(who, push.limit_length(8.0))


func _feel_shove(who: int, push: Vector2) -> void:
	var c: Cook = cooks.get(who)
	if c == null:
		return
	Sfx.play("slap", c.head + Vector3.DOWN * 0.4, clampf(push.length() * 0.2, 0.3, 1.0), 0.8)
	c.shoved(push)
	if c.local:
		Sfx.buzz(30)


## Out of the hand through the air. It is yours until somebody else has it
func toss(h: Hand, v: Vector3, spin: Vector3) -> void:
	var it := h.held
	if it == null:
		return
	var with := it.cargo.duplicate() + it.train.duplicate()
	release(h)
	it.fly(v, spin)
	for o: Variant in with:                                     # what lay on it flies too, each piece its own way
		if is_instance_valid(o) and o.mine() and o.holders.is_empty() and o.inside == null:
			o.fly(v * randf_range(0.80, 1.02) + Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.5), randf_range(-0.4, 0.4)), Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)))
	Sfx.play("grab", it.global_position, 0.7, 0.8)


# ---------------------------------------------------------------- coming and going

## everything a late friend needs to see the same table
func whole() -> Dictionary:
	var out := {cooks = [], items = [], holds = [], rides = [], parts = {}, tables = tables.slice(1).map(func(t: Table) -> String: return t.spot).filter(func(s: String) -> bool: return Table.SPOTS.has(s))}
	out.titles = parts.map(func(p: Node) -> String: return str(p.name))
	for p in parts:
		if p.has_method("pack"):
			out.parts[p.name] = p.pack()
	for c in cooks.values():
		out.cooks.append([c.peer, c.seat, c.title])
		for h in c.hands:
			if h.held:
				out.holds.append([c.peer, h.number, h.held.id, h.use])
	for it in items:
		out.items.append([it.id, it.global_transform, it.boss, it.pack(), "" if it is Food and it.root != it.id else it.kind, it.home])
		if (it.inside or it.carrier) and not it.afloat:
			out.rides.append([it.id, (it.inside if it.inside else it.carrier).id])
	return out


func become(w: Dictionary) -> void:
	my_id = multiplayer.get_unique_id()
	if w.has("titles"):
		only_parts(w.titles)
	for p in parts.duplicate():                              # what decides how everything else stands: a journey or not
		if p.has_method("unpack_first"):
			p.unpack_first(w.get("parts", {}).get(p.name, {}))
	for t in tables.slice(1):
		if Table.SPOTS.has(t.spot) and t.spot not in w.get("tables", []):      # any other belongs to its station
			take_table(t.spot)
	for spot: String in w.get("tables", []):
		bring_table(spot)
	for n in w.items:                                        # what came since the table was laid. Pieces come with their cuts
		if thing(n[0]) == null and n[4] != "":
			make(n[4], n[0], n[5])
	for p in parts:
		if p.has_method("unpack") and w.get("parts", {}).has(p.name):
			p.unpack(w.parts[p.name])
	var there := {}
	for n in w.items:
		there[n[0]] = true
	for it in items.duplicate():
		if not there.has(it.id) and not it.card.has("hangs") and not it is Hung and not it.has_meta("stays"):    # the pot on its chain belongs to the place, also when a journey took it off
			remove_item(it.id)
	for n in w.items:
		var it := thing(n[0])
		if it == null:
			continue
		for h in it.holders.duplicate():
			h.let_go()
		it.holders.clear()
		it.empty_out()
		it.unload()
		it.hold_changed()
		it.set_boss(n[2])
		it.global_transform = n[1]
		it.reset_physics_interpolation()
		it.hear(n[1], Vector3.ZERO)
		it.unpack(n[3])
	for c in w.cooks:
		if not cooks.has(c[0]):
			add_cook(c[0], c[1], c[2])
	for h in w.holds:
		_hold(h[0], h[1], h[2], h[3])
	for n in w.items:
		if thing(n[0]):
			thing(n[0]).set_boss(n[2])
	for n in w.get("rides", []):
		if thing(n[0]) and thing(n[1]):
			thing(n[0]).ride(thing(n[1]))


func clear_cooks() -> void:
	for c in cooks.values():
		for h in c.hands:
			if h.held:
				_unhold(c.peer, h.number)
		c.queue_free()
	cooks.clear()
	flat = null
	my_id = 1
	for it in items:
		it.set_boss(1)


func _gone(who: int) -> void:
	if who != me():                                          # your own old line, after a cut: you are back already, `become` makes you a new cook
		drop_cook(who)


func drop_cook(who: int) -> void:
	var c: Cook = cooks.get(who)
	if c == null:
		return
	for n in 2:
		_unhold(who, n)
	cooks.erase(who)
	c.queue_free()
	for it in items:
		if it.boss == who:                                   # nobody moves these any more: the host does
			it.set_boss(1)
	cooks_changed.emit()
