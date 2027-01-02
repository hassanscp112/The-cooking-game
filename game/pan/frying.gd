class_name Frying
extends Node3D
## The frying pan: Tumble moves what lies in it, Skillet knows the iron, the fat and what they do to the food, PanPool shows the oil.
## Everything whose card says `fries` is such a pan: the one with the handle, and flat iron plates.
## Here they come together: what goes in and out, what one sees and hears, and what the others are told.
##
## Playing together: whoever has the pan decides. Everybody works out alone how the food slides and flies, from the pan they see.
## Only three things are told: what went in or out, how a throw left the pan, and how everything lies when it has come to rest.

const PAN := "frypan"
const BEAT := 0.12               # seconds between two sums about browning
const WIDER := 0.05              # so far a rack of ribs may reach over the hoop of a grate

var kitchen: Kitchen
var coals := PanCoals.new()
var pans := {}                   # number of the pan -> Tumble
var irons := {}                  # number of the pan -> Skillet
var sears := {}                  # number of a piece -> Skillet.Sear
var tossing := {}                # number of the pan -> who is tossing it
var sounds := PanSounds.new()
var shards := Shards.new()
var falafels := Falafels.new()
var chips := PanChips.new()
var holds := EggHolds.new()
var blaze := PanBlaze.new()
var lids := {}                   # number of the pan -> number of what covers it
var _steam := Wisps.new()
var _smoke := Wisps.new()
var _tell := 0.0
var _told := {}                  # number of the pan -> its food had come to rest, and all know how it lies
var _beat := 0.0
var _greet := 0.0
var _hiss := {}                  # number of the pan -> how loud it sizzles, and how much wet food has just come down
var _rng := RandomNumberGenerator.new()

static var _iron: ShaderMaterial
var _raw := Skillet.Sear.new()
var _thud := 0.0


static func iron() -> ShaderMaterial:
	if _iron == null:
		_iron = ShaderMaterial.new()
		_iron.shader = preload("res://pan/pan.gdshader")
		_iron.set_shader_parameter("paint", preload("res://pan/pan.png"))
		_iron.set_meta("aimed", true)                        # aimed at, it stays iron
	return _iron


## Food fries in this. It has to be round, and its first solid is its inside
## it lies in a hot pan, or has set in an egg that came out of one
static func lies_in(o: Item) -> bool:
	return o.afloat and is_instance_valid(o.inside) and (o.inside is Egg or fries(o.inside))


static func fries(o: Item) -> bool:
	return o != null and o.card.get("fries", false)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(coals)
	add_child(_steam)
	var m: ShaderMaterial = _smoke.material_override
	m.shader = preload("res://pan/smoke.gdshader")
	m.set_shader_parameter("lamp", Color(0.50, 0.53, 0.58))
	add_child(_smoke)
	add_child(sounds)
	shards.kitchen = kitchen
	add_child(shards)
	falafels.kitchen = kitchen
	falafels.fry = self
	falafels.name = "Falafels"
	add_child(falafels)
	holds.kitchen = kitchen
	holds.fry = self
	holds.name = "Holds"
	add_child(holds)
	blaze.kitchen = kitchen
	blaze.fry = self
	blaze.name = "Blaze"
	add_child(blaze)
	kitchen.cooks_changed.connect(func() -> void: _greet = 1.2)
	_bring(PAN, Places.on_counter("pan", PanCoals.TALL + 0.001) * Transform3D(Basis(Vector3.UP, PI + 0.10)))
	_bring("falafel_mould", Places.on_counter("falafel", 0.001))
	_bring("pan_turner", Places.on_counter("turner", 0.015) * Transform3D(Basis(Vector3.UP, PI - 0.06) * Basis(Vector3.RIGHT, deg_to_rad(25.5))))
	_store("egg", "Nest", Places.on_counter("eggs"), [Transform3D(Basis.from_euler(Vector3(0.10, 0.8, 0.0)), Vector3(0.0, 0.066, 0.004))], Vector3(0.080, 0.022, 0.080))
	_store("dihn", "Butter_Pot", Places.on_counter("butter", Places.tray_floor()), [Transform3D(Basis.from_euler(Vector3(0.22, 0.7, 0.10)), Vector3(-0.006, 0.039, -0.004))], Vector3(0.044, 0.026, 0.044))
	_look()


var stores: Array[PanStore] = []

func _store(kind: String, model: String, at: Transform3D, places: Array, half: Vector3) -> void:
	var s := PanStore.new()
	add_child(s)
	s.setup(kitchen, kind, model, at, places, half, stores.size())
	stores.append(s)


## one more thing on the counter, if it isn't there yet. Their numbers count down from the last one of ours, the same for everybody
func _bring(kind: String, at: Transform3D) -> void:
	if kitchen.items.all(func(o: Item) -> bool: return o.kind != kind):
		kitchen.make(kind, PanStore.LAST - _brought, at)
	_brought += 1


var _brought := 0


## every pan there is
func _look() -> void:
	for it: Item in kitchen.having("fries"):
		if fries(it) and not pans.has(it.id):
			var i: Skillet = Grate.new(it) if it.card.get("open", false) else Skillet.new(it)
			irons[it.id] = i
			pans[it.id] = i.t
			i.t.pool = i.pool
			add_child(i.pool)
			add_child(i.thick)
			_hiss[it.id] = Vector2.ZERO
			if i.open:                                          # it has a look of its own
				continue
			var m := iron().duplicate() as ShaderMaterial
			if it.card.has("paint"):
				m.set_shader_parameter("paint", load(it.card.paint))
			m.set_shader_parameter("shine", it.card.get("shine", 1.0))
			m.set_shader_parameter("edge", Vector2(i.t.plain + 0.007, maxf(i.t.plain + 0.010, i.t.brim.x - 0.023)))
			it.skin.material_override = m
	for id: int in pans.keys():
		if kitchen.thing(id) == null:
			irons[id].pool.queue_free()
			irons[id].thick.queue_free()
			for m: Dictionary in [pans, irons, _hiss, _told, tossing, _calm]:
				m.erase(id)


# ---------------------------------------------------------------- what the others ask, see PARTS in core/kitchen.gd

func heat_under(v: Item) -> float:
	return smoothstep(0.3, 0.8, coals.at(v.global_position + Vector3.UP * 0.01))


func heat_at(place: Vector3, facing := Vector3.ZERO) -> float:
	return coals.at(place, facing)


## pressing over a bowl tips it out
func pours(held: Item) -> bool:
	return pans.has(held.id) and (not pans[held.id].bits.is_empty() or irons[held.id].fat() + irons[held.id].water() > 3.0)


## what is in the pan as food, see cooking/dish.gd. The oil that stays in the pan is not eaten
func eats(thing: Item) -> Dictionary:
	var all := Morsels.at(kitchen)
	if all == null:
		return {}
	if thing is Egg or thing is Curd:                        # served by itself, with all that has set in it
		return {what = "fried", how = "pan", bites = [all.bite(thing)] + holds.bites(thing)}
	if not pans.has(thing.id) or irons[thing.id].open:
		return {}
	var bites := []
	for b: Tumble.Bit in pans[thing.id].bits:
		if kitchen.thing(b.id):
			bites.append(all.bite(kitchen.thing(b.id)))
			bites.append_array(holds.bites(kitchen.thing(b.id)))
	var said := {what = "fried", how = "pan", bites = bites}
	var i: Skillet = irons[thing.id]
	if i.brew and i.brew.amount() - i.fat() > 0.5:           # and the sauce it lies in, without the fat that stays in the pan
		said.brew = OneDish.lean(i.brew)
	return said if bites or said.has("brew") else {}


func seat(v: Item, at: Vector3) -> Vector3:
	var mid := coals.global_position
	return mid if v.kind == PAN and Vector2(at.x - mid.x, at.z - mid.z).length() < PanCoals.WIDE + 0.12 else at


## its fire can be moved, see moves/on_cart.gd
func counter_pieces() -> Dictionary:
	var out := {pan = {at = coals.global_transform, round = PanCoals.WIDE, high = PanCoals.TALL, body = coals.body}}
	for s in stores:
		if s.kind == "egg":
			out.eggs = {at = s.crate.global_transform, round = s.crate.half.x, high = s.crate.half.y * 2.0, body = s.crate}
	return out


func counter_piece_at(piece: String, to: Transform3D) -> void:
	if piece == "pan":
		coals.global_transform = to
	else:
		_nest().crate.global_transform = to


func _nest() -> PanStore:
	return stores.filter(func(s: PanStore) -> bool: return s.kind == "egg")[0]


## the butter goes along with the tray
func counter_takes() -> Array:
	return stores.filter(func(s: PanStore) -> bool: return s.kind != "egg").map(func(s: PanStore) -> Node3D: return s.crate)


## where the next egg, the next butter comes up
func counter_moved(_piece: String, _by: Transform3D) -> void:
	for s in stores:
		s.moved()


## a station was moved with this pan on it, see Burgers.stand_at(): what lies in it comes along and doesn't slide
func carried(pan: Item) -> void:
	if pans.has(pan.id):
		(pans[pan.id] as Tumble).carried(pan.global_transform)


## how hot the iron is at this place, 0 to 1, for whatever lies on it and browns by itself. 0 where there is no pan
func iron_at(place: Vector3) -> float:
	for id: int in pans:
		var pan := kitchen.thing(id)
		if pan == null:
			continue
		var l := pan.drawn().affine_inverse() * place
		if l.y > -0.02 and l.y < 0.05 and Vector2(l.x, l.z).length() < (pans[id] as Tumble).brim.x:
			return (irons[id] as Skillet).heat
	return 0.0


func in_pan(id: int) -> int:
	for p: int in pans:
		if pans[p].find(id):
			return p
	return -1


func pack() -> Dictionary:
	var out := {irons = {}, lies = {}, sears = {}, stores = stores.map(func(s: PanStore) -> Array: return s.pack()), holds = holds.all.duplicate(true), blaze = blaze.pack()}
	for id: int in pans:
		var i: Skillet = irons[id]
		out.irons[id] = [i.heat, i.juice, i.greased, i.crusts, i.scorch, i.specks]
		out.lies[id] = _how_it_lies(id)
	for id: int in sears:
		out.sears[id] = [sears[id].brown, sears[id].wet, sears[id].done, sears[id].gone, sears[id].melted, sears[id].ran, sears[id].gave]
	return out


func unpack(w: Dictionary) -> void:
	_look()
	for i in mini(stores.size(), w.stores.size()):
		_shelve_late.call_deferred(i, w.stores[i])
	for id: int in w.irons:
		if irons.has(id):
			var i: Skillet = irons[id]
			i.heat = w.irons[id][0]
			i.juice = w.irons[id][1]
			i.greased = w.irons[id][2]
			i.crusts.assign(w.irons[id][3])
			i.scorch = clampf(w.irons[id][4], 0.0, 1.0)
			i.specks = w.irons[id][5]
	for id: int in w.sears:
		var s := Skillet.Sear.new()
		s.brown = w.sears[id][0]
		s.wet = w.sears[id][1]
		s.done = w.sears[id][2]
		if w.sears[id].size() > 6:                            # older games don't know it
			s.gone = w.sears[id][3]
			s.melted = w.sears[id][4]
			s.ran = w.sears[id][5]
			s.gave = w.sears[id][6]
		sears[id] = s
	_late = w.lies.duplicate()
	holds._late = w.holds.duplicate(true)
	blaze.unpack(w.blaze)
	_greet = 0.0


func _shelve_late(i: int, ids: Array) -> void:
	if is_inside_tree():                                     # the kitchen may have been cleared meanwhile
		stores[i].unpack(ids)


var _late := {}                  # how it lies in the pans, for things that are still being made


func tidy() -> void:
	for s in stores:
		s.tidy()
	holds.let_all_go()
	for it in kitchen.items.duplicate():
		if it is Egg or it is Curd or it is Falafel:
			kitchen.vanish(it)
	_empty()
	if kitchen.linked() and multiplayer.get_peers():
		_empty.rpc()


## the pan leaves the cart: whatever is in it is a loose thing again
func _exit_tree() -> void:
	for id: int in pans:
		for b: Tumble.Bit in pans[id].bits.duplicate():
			_free(pans[id], b.id)
	chips.forget()


@rpc("authority", "reliable", "call_remote", 6)
func _empty() -> void:
	holds.let_all_go()
	blaze.all_out()
	for id: int in pans:
		for b: Tumble.Bit in pans[id].bits.duplicate():
			_free(pans[id], b.id)
		irons[id].juice = 0.0
		irons[id].due.clear()
		irons[id].scorch = 0.0
		irons[id].specks = 0.0
		irons[id].greased = 0.40
		irons[id].crusts.clear()
	sears.clear()
	chips.all.clear()


# ---------------------------------------------------------------- in and out

## the box around a thing: [half its size, where and how it lies in the thing]
static func box_of(o: Item) -> Array:
	if o.has_method("in_pan_box"):                          # it knows by itself: an egg, curd, butter, a patty
		return o.in_pan_box()
	if o is Food:
		var b: Array = o.box()
		return [b[0], Transform3D(b[1], o.heart())]
	var a := o.skin.mesh.get_aabb()
	return [a.size * 0.5, Transform3D(Basis(), a.get_center())]


func _take_in(pan: Item, o: Item, v: Vector3, w: Vector3) -> void:
	var t: Tumble = pans[pan.id]
	var b := box_of(o)
	var bit := t.add(o.id, b[0], b[1], o.global_transform, v, w)
	bit.wet = o is Egg and o.wet and o.landed
	bit.slick = 0.16 if o is ButterLump else 1.0
	o.ride(null)
	o.inside = pan
	o.afloat = true                                        # somebody else moves it, everywhere alike
	o.by_spoon = not by_hand(pan)                          # hot: a hand means the pan, not what is in it
	o.settle()
	_shaded(o, not irons[pan.id].open)
	if not sears.has(o.id):
		sears[o.id] = Skillet.Sear.new()
		var m := Morsels.at(kitchen)
		if m and m.all.has(o.id):                            # it has been in a pot or on a skewer before
			sears[o.id].done = m.all[o.id].done
			sears[o.id].brown.fill(m.all[o.id].brown)
			sears[o.id].gone = m.all[o.id].gone
			sears[o.id].melted = m.all[o.id].melted
			sears[o.id].gave = m.all[o.id].gone * o.mass * 1000.0 * float(Larder.line(o.larder() if o is Curd else o.kind).wet) / 100.0 * 0.28
			sears[o.id].ran = Nature.fat(o.kind) * o.mass * 10.0 * maxf(m.all[o.id].ran, smoothstep(0.15, 1.35, m.all[o.id].done))
	_told[pan.id] = false


## the coals under a pan don't shine through the iron
static func _shaded(o: Item, yes: bool) -> void:
	for n: Node in o.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if yes and g.layers == 1:
			g.layers = Item.IN_A_POT | 4
		elif not yes and g.layers == Item.IN_A_POT | 4:
			g.layers = 1


## An iron that stays where it is, a grate or the burgers' plate: nobody lifts that, so a hand there means what lies on it, and takes it
static func by_hand(pan: Item) -> bool:
	return pan.card.get("hangs", false)


func _free(t: Tumble, id: int) -> void:
	t.drop(id)
	var o := kitchen.thing(id)
	_hangs.erase(id)
	_wore.erase(id)
	if o is Food:
		chips.leave(o)
		o.drape(Transform3D(), PackedVector2Array(), PackedVector4Array(), 0.0)
	if o:
		o.afloat = false
		o.by_spoon = false
		o.inside = null
		_shaded(o, false)
		o.settle()
		o.reset_physics_interpolation()


## What fell into a pan. Whoever moves the piece says so. Dough, and what says `bakes` on its card, browns by itself: it asks iron_at()
func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 2:
		return
	for id: int in pans:
		var pan := kitchen.thing(id)
		if pan == null or pan.global_basis.y.y < 0.75:
			continue
		var t: Tumble = pans[id]
		var inv := pan.global_transform.affine_inverse()
		var mid := pan.global_position
		for o: Item in kitchen.free_ones():
			if o.position.distance_squared_to(mid) > 0.16 or not o.card.get("food", false) or o.freeze or o.inside or o.carrier or o.holders or o.afloat or o is Dough or o.card.has("bakes"):
				continue
			var p := inv * o.global_position
			if pan.holders and o.linear_velocity.y > -0.3:         # what was just tipped out isn't scooped up again on the way back
				continue
			if p.y < 0.075 and p.y > -0.01 and Vector2(p.x, p.z).length() < t.brim.x and o.wide() < (t.brim.x + WIDER if irons[id].open else t.brim.x if o.card.get("long", false) else t.plain + 0.002) and o.linear_velocity.y < 0.6:
				var v := o.linear_velocity
				var w := o.angular_velocity
				_take_in(pan, o, v, w)
				if _others():
					_hear_in.rpc(id, o.id, inv * o.global_transform, v, w)


func _others() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_in(pan_id: int, id: int, at: Transform3D, v: Vector3, w: Vector3) -> void:
	var o := kitchen.thing(id)
	var pan := kitchen.thing(pan_id)
	if o == null or pan == null or not pans.has(pan_id) or not at.is_finite() or not v.is_finite() or not w.is_finite() or o.holders or pans[pan_id].find(id):
		return
	o.set_boss(multiplayer.get_remote_sender_id())
	o.global_transform = pan.drawn() * at.orthonormalized()
	_take_in(pan, o, v.limit_length(6.0), w.limit_length(30.0))


## over the rim: a thing like any other again
func _spill(pan: Item, b: Tumble.Bit) -> void:
	var t: Tumble = pans[pan.id]
	var o := kitchen.thing(b.id)
	_free(t, b.id)
	if o == null:
		return
	o.global_transform = t.place(b).orthonormalized()
	var into := _under(o.global_position, pan)
	if pan.mine():
		o.set_boss(kitchen.me())
		var v := b.v.limit_length(3.0)
		if into and v.y < 0.5:                               # a cook's aim: what is tipped over a bowl lands in the bowl
			var flat := flat_of(into)
			var fall := sqrt(2.0 * maxf(0.02, o.global_position.y - into.global_position.y - flat.y) / 9.8)
			var to := into.global_position - o.global_position
			var room := maxf(0.0, flat.x - o.wide() - 0.02)
			var off := Vector3(to.x, 0, to.z)
			off = off.limit_length(maxf(0.0, off.length() - room * 0.6)) if o.wide() < 0.035 or flat.y > 0.035 else off + _beside(o, into, flat.x, t.bits.any(func(x: Tumble.Bit) -> bool: var y := kitchen.thing(x.id); return y != null and y.wide() >= 0.035))
			v = (off / fall).limit_length(1.2) + Vector3.UP * minf(v.y, 0.0) * 0.5
		o.fly(v, b.w.limit_length(12.0))
		kitchen._still[o.id] = false
		kitchen.left.emit(o, pan, into)
		if _others():
			_hear_out.rpc(pan.id, o.id, o.global_transform, v)


var _put := {}                   # number of a wide piece -> [the plate, where on it, seen from its middle]


## Two fried eggs share a plate instead of lying on top of each other: the next one goes to the emptier side. A single one lies in the middle
func _beside(o: Item, on: Item, wide: float, more: bool) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for id: int in _put.keys():
		var other := kitchen.thing(id)
		if other == null or other.holders or other.global_position.distance_to(on.global_position) > wide + 0.12:
			_put.erase(id)
		elif _put[id][0] == on.id and id != o.id:
			sum += _put[id][1]
			n += 1
	var most := maxf(0.0, wide - o.wide() * 0.85)
	var from := o.global_position - on.global_position
	var way := Vector3(from.x, 0, from.z) if sum.length() < 0.004 else -sum
	var at := way.normalized() * most * (0.75 if n or more else 0.0)
	_put[o.id] = [on.id, at]
	return at


## How wide a thing is on which food can be laid, and how high over its own middle that is: a vessel, a tray, a bread. Zero: nothing for food
static func flat_of(o: Item) -> Vector2:
	if o.is_vessel():
		return Vector2(o.round_part(), o.card.solid[0].wall[-1][1])
	if o is Dough:
		return Vector2(o.radius, o.tall) if o.tall < 0.035 else Vector2.ZERO
	if o.card.has("tray") and not o.card.has("points") and o.global_basis.y.y > 0.9:
		return Vector2(minf(o.card.tray.x, o.card.tray.z), o.card.tray.y)
	return Vector2.ZERO


## the vessel that is meant: the nearest one below
func _under(p: Vector3, pan: Item) -> Item:
	var best: Item = null
	var least := 0.13
	var high := -INF
	for o in kitchen.items:
		var wide := flat_of(o).x
		if o != pan and wide > 0.045 and p.y > o.global_position.y - 0.02:
			var far := Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() - wide
			var top := o.global_position.y + flat_of(o).y
			if maxf(far, 0.0) < least or far <= 0.0 and least <= 0.0 and top > high:      # of a plate on a tray, the plate
				least = maxf(far, 0.0)
				best = o
				high = top
	return best


## This one goes out of the pan in a ladle
func spoon_up(pan: Item, o: Item, ladle: Item) -> void:
	_free(pans[pan.id], o.id)
	_told[pan.id] = false
	o.set_boss(kitchen.me())
	o.global_position = ladle.global_position
	kitchen._still[o.id] = false
	if _others():
		_hear_out.rpc(pan.id, o.id, o.global_transform, Vector3.ZERO)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_out(pan_id: int, id: int, at: Transform3D, v: Vector3) -> void:
	var o := kitchen.thing(id)
	if o == null or not pans.has(pan_id) or not at.is_finite() or not v.is_finite():
		return
	if pans[pan_id].find(id):
		_free(pans[pan_id], id)
	o.set_boss(multiplayer.get_remote_sender_id())
	o.global_transform = at.orthonormalized()
	o.hear(at.orthonormalized(), v)


# ---------------------------------------------------------------- every frame

var tell_now := false
var _now_and_then := 0.0


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_look()
	coals.frame(dt)
	_thud -= dt
	if _late:
		_lay_late()
	if _greet > 0.0:
		_greet -= dt
		if _greet <= 0.0:
			_told.clear()
	var hot := []
	var smoky := []
	_beat += dt
	var beat := 0.0
	if _beat > BEAT:
		beat = _beat
		_beat = 0.0
	_tell += dt
	var tell := _tell > 0.5
	if tell:
		_tell = 0.0
	_now_and_then += dt
	tell_now = _now_and_then > 1.3
	if tell_now:
		_now_and_then = 0.0
	_find_blades(dt)
	_look_after_splats(dt)
	_find_lids(dt)
	for id: int in pans:
		var pan := kitchen.thing(id)
		if pan:
			_pan(pan, dt, beat, hot, smoky)
	holds.frame()
	blaze.frame(dt)
	_limp -= dt
	if _limp < 0.0:
		_limp = 0.2
		_hang_down()
	if tell and kitchen.host():
		_report()
	_looked += dt
	if _looked > 0.2 and kitchen.host():
		_find_batter(_looked)
		_looked = 0.0
	_steam.frame(hot, dt)
	_smoke.frame(smoky, dt)
	sounds.frame(dt)


func _pan(pan: Item, dt: float, beat: float, hot: Array, smoky: Array) -> void:
	var iron_: Skillet = irons[pan.id]
	var t := iron_.t
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	iron_.brew = soups.brews.get(pan.id) if soups else null
	if not kitchen.host():
		iron_.arrived()
	iron_.above = 0.0
	for p in kitchen.who("from_above"):
		iron_.above = maxf(iron_.above, p.from_above(pan.global_position))
	iron_.warm(maxf(Heat.at(kitchen, pan.global_position + Vector3.UP * 0.004, -pan.global_basis.y), iron_.above), dt)      # in an oven its rim gets as hot as its bottom
	if iron_.brew:
		iron_.brew.heat = iron_.degrees() if iron_.water() < 2.0 else minf(iron_.degrees(), 100.0)
		if tossing.has(pan.id) or t.awake and pan.holders and pan.drawn().basis.y.y > 0.93:      # a toss keeps the oil in the pan
			soups.calm(pan, 0.12)
	blaze.pan(pan, iron_, dt)
	iron_.flames = blaze.burns.get(pan.id, 0.0)
	var was := t.speed
	for i in range(t.bits.size() - 1, -1, -1):               # taken away, eaten, or cut by somebody
		var o := kitchen.thing(t.bits[i].id)
		if o == null or o.inside != pan or not o.afloat:
			if o:
				o.afloat = false
				o.by_spoon = false
				o.settle()
				_shaded(o, false)
				if o is Food:
					chips.leave(o)
					o.drape(Transform3D(), PackedVector2Array(), PackedVector4Array(), 0.0)
			_hangs.erase(t.bits[i].id)
			_wore.erase(t.bits[i].id)
			t.drop(t.bits[i].id)
	if t.bits.is_empty() and not t.awake:
		t.frame(pan.drawn(), dt)
		iron_.fizz.clear()
		_wet_iron(pan, iron_, was, dt)
		_boils(pan, iron_, dt, hot)
		_smokes(pan, iron_, dt, smoky)
		return
	t.feel = 1.0 if tossing.has(pan.id) or pan.holders.is_empty() or pan.drawn().basis.y.y < 0.90 else 0.0
	if not tossing.has(pan.id):
		t.home = pan.drawn().origin
	t.guided = pan.mine()
	t.blades = _in_here(pan)
	t.keeps = pan.card.get("keeps", false) or not t.blades.is_empty() and not tossing.has(pan.id)
	_run_eggs(pan, iron_, was, dt)
	falafels.look_after(pan, iron_, dt)
	_melt(iron_, dt)
	t.frame(pan.drawn(), dt)
	for b in t.bits:
		var o := kitchen.thing(b.id)
		o.global_transform = t.place(b).orthonormalized()
		if o is Egg and (o as Egg).on_sauce > 0.0:
			o.global_position += t.now.basis.y * (o as Egg).on_sauce
		if o is Handful:
			(o as Handful).tumbles = b.air > Tumble.LEFT and not b.rests
	chips.frame(pan, iron_, sears, dt)
	_lie_down(pan, iron_, dt)
	if t.flown:
		blaze.tossed(pan, iron_)
	if pan.mine():
		_hops(pan, iron_, dt)
		if t.flown and _others():
			_hear_flown.rpc(pan.id, _throw(t, t.flown))
		for b in t.out.duplicate():
			_spill(pan, b)
		if t.awake:
			_told[pan.id] = false
			if tell_now and not tossing.has(pan.id) and pan.holders.is_empty() and t.flying() == 0 and _others():      # butter keeps it going for long
				_hear_lies.rpc(pan.id, _how_it_lies(pan.id))
		elif not _told.get(pan.id, false):
			_told[pan.id] = true
			if _others():
				_hear_lies.rpc(pan.id, _how_it_lies(pan.id))
	else:
		for b in t.out:                                      # the one who has the pan will say so. Until then it goes on falling
			t.bits.append(b)
		_is_it_so(pan, t, dt)
	for b in t.torn:
		iron_.tear(b, sears.get(b.id, _raw))
		sounds.shot("spit", pan.global_position, 0.35, _rng.randf_range(0.9, 1.1))
	for k: Array in t.blades:
		_scrape(pan, iron_, k, dt)
	if beat > 0.0:
		iron_.cook(beat, sears, kitchen, _show)
	_wet_iron(pan, iron_, was, dt)
	_boils(pan, iron_, dt, hot)
	_sizzle(pan, iron_, dt, hot)
	_smokes(pan, iron_, dt, smoky)


## Nuts and corn in a hot pan that is nearly dry: now and then one jumps, turns over and lies down on another side
func _hops(pan: Item, i: Skillet, dt: float) -> void:
	if i.heat < 0.42 or i.water() > 2.0 or i.fat() > 12.0:
		return
	for b in i.t.bits:
		if b.rests and not b.under and not b.glued and b.flat < 0.03:
			var n: float = Nature.of(kitchen.thing(b.id).kind).toasts
			if n > 0.0 and _rng.randf() < dt * 0.5 * n * smoothstep(0.42, 0.70, i.heat):
				i.t.turn_over(b, Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU), _rng.randf_range(0.40, 0.62))
				Sfx.play("grain_tick", b.at.origin, _rng.randf_range(0.20, 0.45), _rng.randf_range(0.55, 0.85))


var _hangs := {}                 # number of a limp piece -> how far it lies down over what is under it, 0 to 1
var _bed := {}                   # number of a pan -> where it was when they were last told

## what has gone soft lies down: over the iron, up its wall, over the pieces under it
func _lie_down(pan: Item, i: Skillet, dt: float) -> void:
	var t := i.t
	var moved: bool = t.awake or _bed.get(pan.id, Transform3D()) != t.now
	_bed[pan.id] = t.now
	var inv := t.now.affine_inverse()
	for b in t.bits:
		var o := kitchen.thing(b.id) as Food
		if o == null or o.dice or o.limp < 0.08:
			continue
		var was: float = _hangs.get(b.id, -1.0)
		var goal := 1.0 if b.rests or b.air < 0.03 else 0.0
		var now := move_toward(maxf(was, 0.0), goal, dt * (5.0 if goal > 0.0 else 12.0))
		if now == was and not moved and _wore.get(b.id, -1.0) == o.limp:
			continue
		_hangs[b.id] = now
		_wore[b.id] = o.limp
		var l := inv * b.at.origin
		var others: Array[Vector4] = []
		for x in t.bits:
			if x == b or x.wet:
				continue
			var p := inv * x.at.origin
			if p.y < l.y - 0.0008 and Vector2(p.x - l.x, p.z - l.z).length() < b.flat + x.flat:
				others.append(Vector4(p.x, p.z, x.flat, p.y + x.tall))
		if others.size() > Food.BUMPS:
			others.sort_custom(func(m: Vector4, n: Vector4) -> bool: return Vector2(m.x - l.x, m.y - l.z).length_squared() < Vector2(n.x - l.x, n.y - l.z).length_squared())
		var bumps := PackedVector4Array(others.slice(0, Food.BUMPS))
		bumps.resize(Food.BUMPS)
		o.drape(t.now, chips._inside(pan, t), bumps, now)


var _wore := {}


# ---------------------------------------------------------------- telling the others

## how each of them left the pan: number, place in the pan, turn, speed, spin
func _throw(t: Tumble, some: Array[Tumble.Bit]) -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	var inv := t.now.affine_inverse()
	for b in some:
		s.put_u16(b.id)
		var l := inv * b.at
		var q := l.basis.orthonormalized().get_rotation_quaternion()
		for f in [l.origin.x, l.origin.y, l.origin.z, q.x, q.y, q.z, q.w, b.v.x, b.v.y, b.v.z, b.w.x, b.w.y, b.w.z]:
			s.put_half(f)
	return s.data_array


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_flown(pan_id: int, data: PackedByteArray) -> void:
	if not _from_boss(pan_id) or data.size() % 28:
		return
	var t: Tumble = pans[pan_id]
	var s := StreamPeerBuffer.new()
	s.data_array = data
	while s.get_position() < data.size():
		var b := t.find(s.get_u16())
		var f := PackedFloat32Array()
		for i in 13:
			f.append(s.get_half())
		if b == null or Array(f).any(func(x: float) -> bool: return not is_finite(x)):
			continue
		t.wake()
		b.at = t.now * Transform3D(Basis(Quaternion(f[3], f[4], f[5], f[6]).normalized()), Vector3(f[0], f[1], f[2]))
		b.v = Vector3(f[7], f[8], f[9]).limit_length(6.0)
		b.w = Vector3(f[10], f[11], f[12]).limit_length(40.0)
		b.air = Tumble.LEFT + 0.01


func _from_boss(pan_id: int) -> bool:
	var pan := kitchen.thing(pan_id)
	return pan != null and pans.has(pan_id) and (pan.boss == multiplayer.get_remote_sender_id() or multiplayer.get_remote_sender_id() == 1)


const EACH := 24                 # bytes for one piece

## where every piece lies: number, place in the pan, turn, how brown it is on its six sides and how well done, and which side is down
func _how_it_lies(pan_id: int) -> PackedByteArray:
	var t: Tumble = pans[pan_id]
	var s := StreamPeerBuffer.new()
	var inv := t.now.affine_inverse()
	for b in t.bits:
		s.put_u16(b.id)
		var l := b.seat if b.rests else inv * b.at
		var q := l.basis.orthonormalized().get_rotation_quaternion()
		for f in [l.origin.x, l.origin.y, l.origin.z, q.x, q.y, q.z, q.w]:
			s.put_half(f)
		var r: Skillet.Sear = sears.get(b.id, _raw)
		for i in 6:
			s.put_u8(roundi(clampf(r.brown[i], 0.0, 1.0) * 255.0))
		s.put_u8(roundi(clampf(r.done * 0.5, 0.0, 1.0) * 255.0))
		s.put_u8(b.side)
	return s.data_array


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_lies(pan_id: int, data: PackedByteArray) -> void:
	if _from_boss(pan_id) and data.size() % EACH == 0:
		_lay(pan_id, data)
		var c: Calm = _calm.get_or_add(pan_id, Calm.new())
		c.said.clear()
		for b in (pans[pan_id] as Tumble).bits:
			c.said[b.id] = b.goal.origin


## a pan that somebody else has: how they said it lies, and whether it still does here
class Calm:
	var said := {}                      # number of a piece -> its place in the pan
	var wait := 0.0                     # seconds until one may ask again
	var asked := 0

var _calm := {}                  # number of the pan -> Calm

## An egg that ran, a turner that came by: what moves the food moves it a little differently at every table. When it has come to rest somewhere else
## than its owner said, one asks
func _is_it_so(pan: Item, t: Tumble, dt: float) -> void:
	var c: Calm = _calm.get_or_add(pan.id, Calm.new())
	c.wait = maxf(0.0, c.wait - dt)
	if t.awake or c.wait > 0.0 or t.bits.any(func(b: Tumble.Bit) -> bool: return b.glides > 0.0):
		return
	c.wait = 0.5
	var same := t.bits.size() == c.said.size() and t.bits.all(func(b: Tumble.Bit) -> bool: return c.said.has(b.id) and (b.seat.origin as Vector3).distance_to(c.said[b.id]) < 0.006)
	if same:
		c.asked = 0
	elif c.asked < 4 and _others():                           # not for ever: a piece may have found no room where it should be
		c.asked += 1
		_ask_lies.rpc_id(pan.boss, pan.id)


## somebody's food has come to rest: does it lie there as it does here?
@rpc("any_peer", "reliable", "call_remote", 6)
func _ask_lies(pan_id: int) -> void:
	var pan := kitchen.thing(pan_id)
	if pan == null or not pans.has(pan_id) or not pan.mine():
		return
	if not (pans[pan_id] as Tumble).awake:                    # while it moves here too, they hear it as soon as it lies
		_hear_lies.rpc_id(multiplayer.get_remote_sender_id(), pan_id, _how_it_lies(pan_id))


func _lay(pan_id: int, data: PackedByteArray) -> bool:
	if data.size() % EACH:                                 # saved by an older game: then it falls in by itself
		return true
	var pan := kitchen.thing(pan_id)
	var t: Tumble = pans[pan_id]
	var s := StreamPeerBuffer.new()
	s.data_array = data
	var there := {}
	var whole := true
	while s.get_position() < data.size():
		var id := s.get_u16()
		var f := PackedFloat32Array()
		for i in 7:
			f.append(s.get_half())
		var seen := PackedFloat32Array()
		for i in 7:
			seen.append(s.get_u8() / 255.0)
		var side := mini(s.get_u8(), 5)
		var o := kitchen.thing(id)
		if o == null:
			whole = false
			continue
		there[id] = true
		var seat := Transform3D(Basis(Quaternion(f[3], f[4], f[5], f[6]).normalized()), Vector3(f[0], f[1], f[2]))
		var b := t.find(id)
		if b == null:
			if o.holders:
				continue
			_take_in(pan, o, Vector3.ZERO, Vector3.ZERO)
			b = t.find(id)
			b.at = t.now * seat
		b.goal = seat                                      # it slides there, nobody sees a jump
		b.glides = 0.35
		b.side = side
		b.ends = side
		var r: Skillet.Sear = sears.get(id)
		if r:                                              # brown never goes back
			for i in 6:
				r.brown[i] = maxf(r.brown[i], seen[i])
			r.done = maxf(r.done, seen[6] * 2.0)
			_show(id, r)
	for b: Tumble.Bit in t.bits.duplicate():
		if not there.has(b.id) and whole:
			_free(t, b.id)
	return whole


## a friend has just come in, and the cut pieces may still be on their way
func _lay_late() -> void:
	for id: int in _late.keys():
		if not pans.has(id):
			continue
		pans[id].now = kitchen.thing(id).global_transform
		if _lay(id, _late[id]):
			_late.erase(id)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_toss(pan_id: int, on: bool) -> void:
	if on:
		tossing[pan_id] = multiplayer.get_remote_sender_id()
	else:
		tossing.erase(pan_id)


func toss(pan: Item, on: bool) -> void:
	if on == tossing.has(pan.id):
		return
	if on:
		tossing[pan.id] = kitchen.me()
	else:
		tossing.erase(pan.id)
	if _others():
		_hear_toss.rpc(pan.id, on)


# ---------------------------------------------------------------- the turner

## Everybody sees where a turner is and works out alone what it pushes. Only what it turns over or picks up has to be told
var _blades := {}                # number of the turner -> [where its blade was, how fast it goes]

func _find_blades(dt: float) -> void:
	for it: Item in kitchen.having("flips") + kitchen.having("stirs"):
		var at := it.drawn()
		var was: Array = _blades.get(it.id, [at, Vector3.ZERO])
		var v: Vector3 = (at.origin - (was[0] as Transform3D).origin) / maxf(dt, 0.001)
		_blades[it.id] = [at, v if v.length() < 4.0 and it.holders else Vector3.ZERO]


var also := {}                   # number of a pan -> [[where, how fast] ...]: whatever else somebody pushes through it just now, as if it were a turner

## those that are down on the iron of this pan. A finger above the food they only wait to see what is meant
func _in_here(pan: Item) -> Array:
	var out: Array = also.get(pan.id, []).duplicate()
	var inv := pan.drawn().affine_inverse()
	var t: Tumble = pans[pan.id]
	for id: int in _blades:
		var it := kitchen.thing(id)
		if it and it.holders and it.cargo.is_empty() and it.train.is_empty():
			var l: Vector3 = inv * (_blades[id][0] as Transform3D).origin
			var r := Vector2(l.x, l.z).length()
			if r < t.brim.x and l.y > -0.02 and l.y - maxf(t.ground(r).x, t.ground(minf(r + 0.03, t.brim.x - 0.011)).x * 0.8) < 0.014:
				out.append(_blades[id])
	return out


func _scrape(pan: Item, i: Skillet, k: Array, dt: float) -> void:
	var v: Vector3 = k[1] - i.t.speed
	if v.length() < 0.03:
		return
	sounds.keep("scrape", pan.id, pan.global_position, clampf(v.length() * 0.8, 0.08, 0.42), clampf(1.15 + v.length() * 0.25, 1.1, 1.5))
	var l: Vector3 = i.t.now.affine_inverse() * (k[0] as Transform3D).origin
	i.scrape(l, 0.040, v.length() * dt * 0.10)
	if pan.mine():                                            # rice and whatever else lies loose in there is stirred as well
		var g := Grains.at(kitchen)
		if g and g.ml(pan) > 1.0:
			var way := i.t.now.basis.inverse() * v * dt
			g.stir(pan, Vector2(l.x, l.z), 0.050, clampf(v.length() * dt * 14.0, 0.05, 0.55), Vector2(way.x, way.z))
	for b in i.t.bits:
		if (b.at.origin - (k[0] as Transform3D).origin).length() < b.flat + 0.045:
			chips.stir(b.id, v.length() * dt)
			_mash(i, b, v.length() * dt)
	for b in i.t.bits:                                        # through an egg that is still soft
		var e := kitchen.thing(b.id) as Egg
		if e and e.landed and e.mid < 0.75:
			var p := i.t.now.affine_inverse() * b.at.origin
			if Vector2(p.x - l.x, p.z - l.z).length() < b.flat + 0.030:
				e.stir(v.length() * dt)
				b.wet = b.wet or e.mid < 0.5
				if pan.mine() and e.crumbles():
					_scramble(pan, b, e)
					return


## a turner that goes over a soft potato makes mash of it, and helps a tomato to fall apart. `much`: metres it went
func _mash(i: Skillet, b: Tumble.Bit, much: float) -> void:
	var o := kitchen.thing(b.id) as Food
	var s: Skillet.Sear = sears.get(b.id)
	if o == null or s == null or o is Falafel or b.air > 0.03:
		return
	o.unring(much * 1.5)
	var n := Nature.of(o.kind)
	var soft := Nature.soft(o.kind, s.done) if n.melts <= 0.0 else smoothstep(0.4, 1.0, s.done)
	if n.mashes <= 0.0 or soft < 0.75 or s.melted >= 1.0:
		return
	i.crush(b, o, s, minf(1.0 - s.melted, much * 0.55 * (soft - 0.5)) * float(n.mashes), i.t.now.affine_inverse() * b.at.origin)
	s.shown = -1.0


## The turner has gone through it: it is soft lumps from now on. Whoever has the pan says into which
func _scramble(pan: Item, b: Tumble.Bit, e: Egg) -> void:
	var n := clampi(roundi(Batter.room(e) / lerpf(6.5, 11.0, Batter.floury(e))), 5, 18)
	var ids := PackedInt32Array()
	var places := PackedVector2Array()
	var c := i_at(pan, b)
	for k in n:
		ids.append(kitchen.new_id() if ids.is_empty() else _after(ids[-1]))
		var a := k * 2.4 + _rng.randf_range(-0.3, 0.3)
		places.append(c + Vector2.from_angle(a) * e.broad() * 0.82 * sqrt((k + 0.4) / n))
	_scramble_now(pan.id, e.id, ids, places, kitchen.me())
	if _others():
		_hear_scramble.rpc(pan.id, e.id, ids, places)
	kitchen.vanish(e)


func i_at(pan: Item, b: Tumble.Bit) -> Vector2:
	var p: Vector3 = pans[pan.id].now.affine_inverse() * b.at.origin
	return Vector2(p.x, p.z)


## a number of my own that isn't used yet. new_id() only knows the things that are already there
func _after(id: int) -> int:
	id += 1
	while kitchen.by_id.has(id):
		id += 1
	return id


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_scramble(pan_id: int, egg: int, ids: PackedInt32Array, places: PackedVector2Array) -> void:
	if pans.has(pan_id) and kitchen.thing(egg) is Egg and ids.size() == places.size() and ids.size() < 20 and Array(places).all(func(p: Vector2) -> bool: return p.is_finite()):
		_scramble_now(pan_id, egg, ids, places, multiplayer.get_remote_sender_id())


func _scramble_now(pan_id: int, egg: int, ids: PackedInt32Array, places: PackedVector2Array, who: int) -> void:
	var pan := kitchen.thing(pan_id)
	var t: Tumble = pans[pan_id]
	var e := kitchen.thing(egg) as Egg
	var was: Skillet.Sear = sears.get(egg, _raw)
	var all := Morsels.at(kitchen)
	var had := {tastes = {}, soaked = {}}
	if all:
		Flavour.add(had.tastes, all.of(e).tastes, 1.0 / ids.size())
		Flavour.add(had.soaked, all.of(e).soaked, 1.0 / ids.size())
	holds.open(egg, pan)
	t.drop(egg)
	e.afloat = false
	e.skin.visible = false
	for k in ids.size():
		if kitchen.thing(ids[k]):
			continue
		var at := t.now * Transform3D(Basis.from_euler(Vector3(0.3 * sin(k * 3.0), k * 1.7, 0.3 * cos(k * 5.0))), Vector3(places[k].x, t.ground(places[k].length()).x + 0.010 + 0.002 * (k % 3), places[k].y))
		var c := kitchen.make("curd", ids[k], at) as Curd
		c.set_boss(who)
		c.yellow = clampf(0.30 + 0.36 * e.beaten + 0.14 * sin(k * 2.1), 0.2, 0.85)
		c.out_of(e, 1.0 / ids.size())
		if all and kitchen.host():                           # and the salt, and the milk
			all.season(c, had.tastes)
			all.soak(c, had.soaked)
		c.reset_physics_interpolation()
		_take_in(pan, c, t.speed, Vector3.ZERO)
		var s: Skillet.Sear = sears[c.id]
		s.done = clampf(was.done * 0.7, 0.15, 0.6)
		s.brown[4] = e.under * 0.7
		_show(c.id, s)


## whoever has the pan decides; if nobody holds it, it is whoever works in it
func _mine(pan: Item) -> void:
	if not pan.mine() and pan.holders.is_empty():
		kitchen.claim(pan)


## the blade slides under these
func under(pan: Item, ids: PackedInt32Array) -> void:
	_mine(pan)
	_under_now(pan.id, ids)
	if _others():
		_hear_under.rpc(pan.id, ids)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_under(pan_id: int, ids: PackedInt32Array) -> void:
	if pans.has(pan_id):
		_under_now(pan_id, ids)


func _under_now(pan_id: int, ids: PackedInt32Array) -> void:
	var t: Tumble = pans[pan_id]
	for id in ids:
		var b := t.find(id)
		if b:
			if b.stuck > 0.45:                                # it had to be scraped off
				irons[pan_id].tear(b, sears.get(id, _raw))
				_show(id, sears.get(id, _raw))
			b.over_blade = 0.45
			b.stuck = 0.0
			b.glued = false
	t.wake()
	t.make_room(ids)


## and turns them over
func turn(pan: Item, ids: PackedInt32Array, axis: Vector3) -> void:
	_turn_now(pan.id, ids, axis)
	if _others():
		_hear_turn.rpc(pan.id, ids, axis)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_turn(pan_id: int, ids: PackedInt32Array, axis: Vector3) -> void:
	if pans.has(pan_id) and axis.is_finite() and axis.length() > 0.5:
		_turn_now(pan_id, ids, axis)


func _turn_now(pan_id: int, ids: PackedInt32Array, axis: Vector3) -> void:
	var t: Tumble = pans[pan_id]
	for id in ids:
		var b := t.find(id)
		if b:
			t.turn_over(b, axis)


## Up they go on the blade, and stay there until they are laid down. `seats`: where each lies on it
func lift(pan: Item, turner: Item, ids: PackedInt32Array, seats: Array[Transform3D]) -> void:
	_lift_now(pan.id if pan else -1, turner, ids, seats, kitchen.me())
	if _others():
		_hear_lift.rpc(pan.id if pan else -1, turner.id, ids, seats)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_lift(pan_id: int, turner_id: int, ids: PackedInt32Array, seats: Array[Transform3D]) -> void:
	var turner := kitchen.thing(turner_id)
	if turner and ids.size() == seats.size() and ids.size() <= Tumble.FULL and seats.all(func(s: Transform3D) -> bool: return s.is_finite()):
		_lift_now(pan_id, turner, ids, seats, multiplayer.get_remote_sender_id())


func _lift_now(pan_id: int, turner: Item, ids: PackedInt32Array, seats: Array[Transform3D], who: int) -> void:
	for i in ids.size():
		var o := kitchen.thing(ids[i])
		if o == null:
			continue
		if pans.has(pan_id) and pans[pan_id].find(ids[i]):
			_free(pans[pan_id], ids[i])
			_told[pan_id] = false
		o.set_boss(who)
		if who == kitchen.me():
			turner.cargo.append(o)
			o.inside = turner
			o._slid = 0.0
			o._slide = 0.0
		else:
			o.ride(turner)
		o.seat = seats[i]
		o.settle()
	turner.piled = who == kitchen.me()


## They come off the blade. `places`: where each of them is then
func lay(turner: Item, places: Array[Transform3D], into: Item) -> void:
	var ids := PackedInt32Array()
	var all := turner.cargo.duplicate()
	turner.cargo.clear()
	turner.piled = false
	for i in all.size():
		var o: Item = all[i]
		o.inside = null
		o.settle()
		o.global_transform = places[i].orthonormalized()
		o.fly(Vector3.DOWN * 0.15, Vector3.ZERO)
		kitchen._still[o.id] = false
		ids.append(o.id)
		kitchen.left.emit(o, turner, into)
	if _others():
		_hear_lay.rpc(turner.id, ids, places)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_lay(turner_id: int, ids: PackedInt32Array, places: Array[Transform3D]) -> void:
	if ids.size() != places.size() or ids.size() > Tumble.FULL:
		return
	for i in ids.size():
		var o := kitchen.thing(ids[i])
		if o and places[i].is_finite() and o.boss == multiplayer.get_remote_sender_id():
			o.ride(null)
			o.global_transform = places[i].orthonormalized()
			o.hear(places[i].orthonormalized(), Vector3.ZERO)


# ---------------------------------------------------------------- eggs

## it knocked on the rim
func crack(egg: EggShell, v: Item) -> void:
	var on: String = v.card.get("sound", "clay") if not v is Dough else "wood"      # of the table beside it
	_crack_now(egg, on)
	if _others():
		_hear_crack.rpc(egg.id, on)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_crack(id: int, on: String) -> void:
	if kitchen.thing(id) is EggShell:
		_crack_now(kitchen.thing(id), on)


func _crack_now(egg: EggShell, on: String) -> void:
	egg.crack()
	sounds.shot("crack", egg.global_position, 0.7, _rng.randf_range(0.95, 1.08))
	Sfx.play(on, egg.global_position, 0.22, 1.3)


## It is open, and what was in it falls into this vessel. The shells fly aside. `broken`: the yolk too
func open_egg(shell: EggShell, v: Item, at: Vector3, broken: bool) -> void:
	var id := kitchen.new_id() if pans.has(v.id) or v is Dough else -1
	var yaw := _rng.randf() * TAU
	if pans.has(v.id):
		_mine(v)
	_open_now(shell.id, v.id, id, at, yaw, broken, kitchen.me())
	if _others():
		_hear_open.rpc(shell.id, v.id, id, at, yaw, broken)
	if id < 0:
		var soups := kitchen.get_node_or_null("Liquids") as Liquids
		if soups and (broken or not soups.egg_in(v, at)):           # into hot soup: it stays an egg
			soups.fill(v, {egg_white = Egg.WHITE, egg_yolk = Egg.YOLK}, 18.0)
	kitchen.vanish(shell)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_open(shell: int, vessel: int, id: int, at: Vector3, yaw: float, broken: bool) -> void:
	var s := kitchen.thing(shell)                            # the shell is thrown away in the same breath, and that news goes another way: it can be here first
	if at.is_finite() and is_finite(yaw) and (s == null or s is EggShell) and kitchen.thing(vessel) and (id < 0 or (pans.has(vessel) or kitchen.thing(vessel) is Dough) and kitchen.thing(id) == null):
		_open_now(shell, vessel, id, at, yaw, broken, multiplayer.get_remote_sender_id())


func _open_now(shell: int, vessel: int, id: int, at: Vector3, yaw: float, broken: bool, who: int) -> void:
	var s := kitchen.thing(shell) as EggShell
	if s:
		s.crack()
		var side := s.global_basis.z
		for k: float in [-1.0, 1.0]:
			shards.fling("Shell_A" if k < 0.0 else "Shell_B", s.global_transform * EggShell.opened(k, 0.9, 0.004), side * k * 0.35 + s.global_basis.x * 0.95 + Vector3.UP * 1.25)
		s.skin.visible = false
	if id < 0:
		sounds.shot("plop", at, 0.4)
		return
	var pan := kitchen.thing(vessel)
	var e := _new_egg(id, Transform3D(Basis(Vector3.UP, yaw), at), who)
	e.broken = broken
	if pan is Dough:                                         # an egg on a pizza, it bakes with it
		e.pours_out()
		(kitchen.get_node("Pizzas") as Pizzas).opened_on(pan, e)
		sounds.shot("plop", at, 0.4)
		return
	_take_in(pan, e, Vector3.DOWN * 0.3, Vector3.ZERO)


func _new_egg(id: int, at: Transform3D, who: int) -> Egg:
	var e := kitchen.make("fried_egg", id, at) as Egg
	e.set_boss(who)
	e.reset_physics_interpolation()
	return e


## it came down too hard: whatever is under it has egg on it
func smash(shell: EggShell) -> void:
	if not is_instance_valid(shell) or kitchen.thing(shell.id) != shell:
		return
	var v := kitchen.vessel_at(shell.global_position, shell)
	crack(shell, v if v else shell)
	if v:
		open_egg(shell, v, shell.global_position + Vector3.UP * 0.02, true)
		return
	var id := kitchen.new_id()
	var yaw := _rng.randf() * TAU
	var at := shell.global_position + Vector3.DOWN * 0.022
	_splat_now(shell.id, id, at, yaw, kitchen.me())
	if _others():
		_hear_splat.rpc(shell.id, id, at, yaw)
	kitchen.vanish(shell)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_splat(shell: int, id: int, at: Vector3, yaw: float) -> void:
	if at.is_finite() and is_finite(yaw) and kitchen.thing(shell) is EggShell and kitchen.thing(id) == null:
		_splat_now(shell, id, at, yaw, multiplayer.get_remote_sender_id())


var _splats := {}                # number of an egg on the table or on the ground -> seconds it has been there

func _splat_now(shell: int, id: int, at: Vector3, yaw: float, who: int) -> void:
	_open_now(shell, -1, -1, at, yaw, true, who)
	var e := _new_egg(id, Transform3D(Basis(Vector3.UP, yaw), at), who)
	e.break_yolk()
	e.landed = true
	_splats[id] = 0.0


## The raw ones run, the set ones hold together from now on. Everybody alike
func _run_eggs(pan: Item, i: Skillet, was: Vector3, dt: float) -> void:
	var t := i.t
	var some := []
	for b in t.bits:
		var e := kitchen.thing(b.id) as Egg
		if e:
			some.append([b, e])
	if some.is_empty():
		return
	var inv := t.now.affine_inverse()
	var push := (t.speed - was) / maxf(dt, 0.001) if tossing.has(pan.id) else Vector3.ZERO
	for x: Array in some:
		var b: Tumble.Bit = x[0]
		var e: Egg = x[1]
		var l: Transform3D = inv * t.place(b)
		if not e.landed and b.air < 0.02 and l.origin.y < 0.03:
			e.landed = true
			b.wet = true
			var y := atan2(-l.basis.x.z, l.basis.x.x)
			l = Transform3D(Basis(Vector3.UP, y), Vector3(l.origin.x, t.ground(Vector2(l.origin.x, l.origin.z).length()).x, l.origin.z))
			b.hold = l * b.box
			b.v = t.speed
			e.lands(0.9)
			if e.broken:
				e.break_yolk()
			sounds.shot("plop", pan.global_position, 0.5, _rng.randf_range(0.95, 1.1))
			var h: Vector2 = _hiss[pan.id]
			_hiss[pan.id] = Vector2(h.x, minf(1.0, h.y + 0.5))
		e.wobble(dt, t.now.basis.inverse() * push if b.wet else (t.now.basis.inverse() * b.v - _egg_was.get(b.id, Vector3.ZERO)) / maxf(dt, 0.001) * 0.4)
		_egg_was[b.id] = t.now.basis.inverse() * b.v
		e.lies_in(i.sauce_is if e.on_sauce > 0.0015 or i.sauce > 0.5 and e.bound > 0.1 else Color(0.20, 0.14, 0.09), smoothstep(0.0, 0.0025, maxf(e.on_sauce, 0.004 * e.bound)), dt)
		var way := b.at.basis.y.y
		if not b.wet and (b.rests or b.air < 0.03) and absf(way) > 0.7 and e.turned != (way < 0.0):
			e.set_turned(way < 0.0)
			if pan.mine() and e.firm < 0.35 and b.flew > 0.40 and not e.broken:       # thrown high it comes down hard
				break_yolk(e)
		if not e.landed:
			continue
		if b.wet:
			_puddle(pan, i, x, some, push, dt)
			if e.holds():
				b.wet = false
				e.wet = false
				b.stuck = 0.0
				b.glued = false
				var c := e.in_pan_box()
				b.half = c[0]
				b.box = c[1]
				b.flat = c[0].x
				e.on_sauce = _carries(i, Vector2(l.origin.x, l.origin.z), e.broad())
				b.at = t.now * l.translated(Vector3.DOWN * e.on_sauce) * b.box
				t.wake()
				if pan.mine():
					e.global_transform = (t.now * l).orthonormalized()
					holds.close(pan, i, e)
		else:
			var lies := b.air < 0.03 and absf(way) > 0.7
			e.on_sauce = lerpf(e.on_sauce, _carries(i, Vector2(l.origin.x, l.origin.z), e.broad()) if lies else 0.0, 1.0 - exp(-dt * (12.0 if lies else 30.0)))


const SINKS := 0.80              # the sauce comes up round it a little

## so high over the iron the sauce in the pan carries something broad and light, metres
func _carries(i: Skillet, at: Vector2, wide: float) -> float:
	if i.sauce < 0.5:
		return 0.0
	var high := 0.0
	for k in 7:
		var p := at + Vector2.from_angle(TAU * k / 6.0) * wide * 0.6 * float(k > 0)
		high += minf(i.thick.depth(p.x, p.y), PanSauce.MOST) / 7.0
	return high


var _egg_was := {}


func _puddle(pan: Item, i: Skillet, x: Array, some: Array, push: Vector3, dt: float) -> void:
	var t := i.t
	var b: Tumble.Bit = x[0]
	var e: Egg = x[1]
	var l: Transform3D = (b.hold if b.glued else t.now.affine_inverse() * b.at) * b.box.affine_inverse()
	var up := ((Vector3.UP * 9.8 + push.limit_length(12.0) * 0.6) * t.now.basis)
	var lean := -Vector2(up.x, up.z) / maxf(up.y, 2.0)
	lean = lean.limit_length(1.5)
	var c := Vector2(l.origin.x, l.origin.z)
	# as a whole it creeps to the low side as long as it is not set
	var free := (1.0 - smoothstep(0.15, 0.55, e.edge())) * smoothstep(0.03, 0.12, lean.length())
	c += lean * free * dt * lerpf(0.16, 0.42, smoothstep(0.5, 1.2, lean.length()))
	if t.now.basis.y.y > 0.85:
		c = c.limit_length(t.plain - 0.010)
	var near: Array[Vector3] = []                             # which way the others lie, and how far this one may go there
	for o: Array in some:
		if o[0] == b or not (o[1] as Egg).landed:
			continue
		var p := t.now.affine_inverse() * (o[0] as Tumble.Bit).at.origin
		var to := Vector2(p.x, p.z) - c
		var gap := maxf(to.length(), 0.001)
		to = to / gap if gap > 0.002 else Vector2.from_angle(b.id * 2.4)
		if gap < 0.076 and e.edge() < 0.6:                     # and give way
			c -= to * minf(0.076 - gap, 0.25 * dt)
		var mine_ := gap * 0.5 if (o[0] as Tumble.Bit).wet else gap - (o[1] as Egg).broad()
		if gap < 0.15:
			near.append(Vector3(to.x, to.y, mine_ - 0.002))
	var sauce := _carries(i, c, e.broad())                    # opened over a sauce it lies on top of it
	e.bound = maxf(e.bound, smoothstep(0.003, 0.009, sauce)) if e.edge() < 0.5 else e.bound
	l.origin = Vector3(c.x, t.ground(c.length()).x + sauce, c.y)
	b.hold = l * b.box
	b.seat = b.hold
	b.glued = true
	b.at = t.now * b.hold
	if t.now.basis.y.y < 0.85 and c.length() > t.brim.x - 0.012:        # over the rim with it
		b.wet = false
		b.glued = false
		b.wild = true
		b.at.origin += t.now.basis * Vector3(c.x, 0, c.y).normalized() * 0.035 + t.now.basis.y * 0.03
		return
	var turn := l.basis.x
	var yaw := atan2(turn.z, turn.x)
	var room := PackedFloat32Array()
	var wide := t.plain + (0.008 if t.now.basis.y.y > 0.93 else 0.026)
	for k in Egg.RAYS:
		var d := Vector2.from_angle(TAU * k / Egg.RAYS + yaw)
		var along := c.dot(d)
		var far := -along + sqrt(maxf(0.0, along * along - c.length_squared() + wide * wide))
		for o: Vector3 in near:                                # they leave each other room: round eggs, no straight seams between them
			var side := d.x * o.x + d.y * o.y
			far = minf(far, o.z * lerpf(1.0, 1.22 if near.size() > 1 else 1.7, smoothstep(0.75, -0.05, side)))
		room.append(maxf(far, 0.015))
	e.run(dt, lean.rotated(-yaw), room)
	b.flat = e.broad()
	b.half = Vector3(b.flat, 0.0042, b.flat)


var _looked := 0.0
var _stood := {}                 # number of a pan -> what stood in it when the host last looked

## Beaten eggs that somebody poured into a pan are an omelette, batter is a pancake: what sets at all, and how, says Batter. The host finds them, twice a second
func _find_batter(dt: float) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups == null:
		return
	for id: int in pans:
		var i: Skillet = irons[id]
		var pan := kitchen.thing(id)
		var b: Brew = i.brew
		if b == null or i.open:
			_stood.erase(id)
			continue
		var now := b.everything()
		var was: Dictionary = _stood.get(id, {})
		var new := {}
		for k: String in now:
			if float(now[k]) - float(was.get(k, 0.0)) > 0.02:
				new[k] = float(now[k]) - float(was.get(k, 0.0))
		var at := _fell_in(pan, soups)
		var to := _wet_one(pan, at)
		var what := Batter.of(new, to != null)               # somebody mixed it in a bowl and pours it out
		if what.is_empty() and Brew.amount_of(new) < 0.5 and not soups.streams_into(id):      # or right here in the pan, and has done with it
			what = Batter.of(now) if Batter.flour_in(now) > i.fat() * 1.4 or Batter.egg_in(now) > 3.0 else {}      # flour in so much fat is a roux, and a sauce with what comes to it
			at = Vector2.ZERO
		if what:
			soups.out_of(pan, what)
			for k: String in what:
				now[k] = maxf(0.0, float(now[k]) - float(what[k]))
			var got := Batter.told(what)
			var e := to.id if to else kitchen.new_id()
			_batter_now(id, e, got, at)
			if _others():
				_hear_batter.rpc(id, e, got, at)
			var all := Morsels.at(kitchen)
			if all and kitchen.thing(e):
				var tastes := {}
				var with := {}
				for k: String in got.with:
					if k.begins_with("~"):
						tastes[k.substr(1)] = got.with[k]
					else:
						with[k] = got.with[k]
				all.season(kitchen.thing(e), tastes)
				all.soak(kitchen.thing(e), with)
		else:
			PanStew.step(self, pan, i, soups, dt)
			now = b.everything()
		_stood[id] = now


## where in the pan the last stream came down
func _fell_in(pan: Item, soups: Liquids) -> Vector2:
	if not soups.fell_at().has(pan.id):
		return Vector2.ZERO
	var p: Vector3 = (pans[pan.id].now as Transform3D).affine_inverse() * (soups.fell_at()[pan.id] as Vector3)
	return Vector2(p.x, p.z).limit_length(maxf(0.0, pans[pan.id].plain - 0.045))


## a puddle near there that is still wet enough to take more
func _wet_one(pan: Item, at: Vector2) -> Egg:
	for x: Tumble.Bit in pans[pan.id].bits:
		var e := kitchen.thing(x.id) as Egg
		if e and e.beaten > 0.9 and e.wet and e.edge() < 0.6 and i_at(pan, x).distance_to(at) < e.broad() + 0.022:
			return e
	return null


@rpc("authority", "reliable", "call_remote", 6)
func _hear_batter(pan_id: int, id: int, got: Dictionary, at: Vector2) -> void:
	if pans.has(pan_id) and at.is_finite() and got.get("tone") is Color and ["white", "yolk", "flour", "more", "plain"].all(func(k: String) -> bool: return got.get(k) is float and is_finite(got[k]) and got[k] >= 0.0 and got[k] < 5000.0):
		_batter_now(pan_id, id, got, at)


func _batter_now(pan_id: int, id: int, got: Dictionary, at: Vector2) -> void:
	var pan := kitchen.thing(pan_id)
	var e := kitchen.thing(id) as Egg
	if e == null:
		if kitchen.thing(id):
			return
		e = _new_egg(id, pan.global_transform * Transform3D(Basis(), Vector3(at.x, 0.012, at.y)), pan.boss)
		e.white = 0.0
		e.yolk = 0.0
		e.beaten = 1.0
		_take_in(pan, e, Vector3.ZERO, Vector3.ZERO)
	e.pour_in(got)


var _limp := 0.0

## set eggs that are not in a pan lie on whatever there is
func _hang_down() -> void:
	for it: Egg in kitchen.every(Egg):
		if not it.wet:
			if it.inside and pans.has(it.inside.id):
				it.flat()
			elif it.holders or it.inside or it.carrier or it.pace().length() < 0.05:
				it.drape()


## a yolk breaks: whoever has the pan, or works in it, says so
func break_yolk(e: Egg) -> void:
	e.break_yolk()
	if _others():
		_hear_break.rpc(e.id)


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_break(id: int) -> void:
	var e := kitchen.thing(id) as Egg
	if e:
		e.break_yolk()


## eggs that fell on the table or on the ground: they run a little and are gone after a while
func _look_after_splats(dt: float) -> void:
	for id: int in _splats.keys():
		var e := kitchen.thing(id) as Egg
		if e == null or e.inside:
			_splats.erase(id)
			continue
		_splats[id] += dt
		if _splats[id] < 2.5:
			var room := PackedFloat32Array()
			room.resize(Egg.RAYS)
			room.fill(0.085)
			e.run(dt, Vector2.ZERO, room)
		if _splats[id] > 15.0 and e.mine():
			kitchen.vanish(e)


# ---------------------------------------------------------------- hot iron

## the film of fat, the oil that stands in it, and what has burnt on
## butter gets small while it lies there, and wanders about on its own film: the same way for everybody
func _melt(i: Skillet, dt: float) -> void:
	for b in i.t.bits:
		var o := kitchen.thing(b.id) as ButterLump
		if o == null or o.warm <= 0.0:
			continue
		var c := o.in_pan_box()
		if absf(c[0].x - b.half.x) > 0.0003:
			var l := b.at * b.box.affine_inverse()
			b.half = c[0]
			b.box = c[1]
			b.flat = c[0].x
			b.at = l * b.box
			i.t.wake()
		if b.air < 0.05 and i.t.speed.length() < 0.05 and i.t.spin.length() < 0.1:
			var a := o.id * 2.4 + o.left * 9.0
			var l := i.t.now.affine_inverse() * b.at.origin
			b.v += (i.t.now.basis * (Vector3(cos(a), 0, sin(a)) * 0.030 - Vector3(l.x, 0, l.z) * 0.35) - b.v) * minf(1.0, o.warm * dt * 40.0) * Vector3(1, 0, 1)


func _wet_iron(pan: Item, i: Skillet, was: Vector3, dt: float) -> void:
	var b := i.brew
	_settle_sauce(pan, i, dt)
	var ml := i.fat() - Skillet.bound(b) + i.free_water()
	i.pool.frame(pan.drawn(), ml, (i.t.speed - was) / maxf(dt, 0.001) * (0.55 if tossing.has(pan.id) else 0.25), dt)
	if i.pool.visible:
		var wet := i.free_water() / maxf(ml, 0.01)
		var c := b.colour() if b and b.amount() > 0.5 else i.juice_is
		if b and i.juice > 0.0:
			c = c.lerp(i.juice_is, minf(i.juice / maxf(ml, 0.01), 1.0) * 0.8)      # the sauce holds most of the juice, so there can be more of it than runs free
		if i.sauce > 0.5:
			c = c.lerp(i.sauce_is.lerp(Color(0.86, 0.42, 0.10), 0.45), (0.35 + 0.45 * wet) * clampf(i.sauce / 25.0, 0.0, 1.0))
		c = c.lerp(Color(0.95, 0.36, 0.06), 0.7 * i.flames)
		i.pool.look(c, lerpf(0.10, 0.45, wet), smoothstep(0.45, 0.75, i.heat) * (1.0 - wet), i.fizz, wet, i.specks, 0.30 * wet * clampf(i.sauce / 25.0, 0.0, 1.0))
	_spatter(pan, i, (i.t.speed - was).y / maxf(dt, 0.001))
	var m: ShaderMaterial = pan.skin.material_override
	m.set_shader_parameter("fat", 0.25 + 0.75 * i.greased)
	var spots := PackedVector4Array(i.crusts)
	spots.resize(Skillet.CRUSTS)
	m.set_shader_parameter("crusts", spots)


## The thick part of it: where it lies, and who goes through it
func _settle_sauce(pan: Item, i: Skillet, dt: float) -> void:
	if i.sauce < 0.3 and i.thick.ml <= 0.0:
		return
	var inv := i.t.now.affine_inverse()
	for k: Array in i.t.blades:
		var at := inv * (k[0] as Transform3D)
		var v: Vector3 = inv.basis * ((k[1] as Vector3) - i.t.speed)
		i.thick.plough(Transform2D(atan2(at.basis.x.z, at.basis.x.x), Vector2(at.origin.x, at.origin.z)), Vector2(v.x, v.z) * dt, Vector2(0.040, 0.046))
		i.scorch = maxf(0.0, i.scorch - Vector2(v.x, v.z).length() * dt * 0.5)
	if i.t.awake:
		for b in i.t.bits:
			var v := inv.basis * (b.v - i.t.speed - i.t.spin.cross(b.at.origin - i.t.now.origin))
			if b.air < 0.03 and v.length() > 0.02:
				var l := inv * b.at.origin
				i.thick.plough(Transform2D(0.0, Vector2(l.x, l.z)), Vector2(v.x, v.z) * dt, Vector2(b.flat, b.flat) * 0.8, 0.5)
	var up := i.pool.up if i.pool.visible else (Vector3.UP * i.t.now.basis)
	var lean := Vector2(up.x, up.z) / maxf(up.y, 0.3)
	var wells := PackedVector4Array()                        # an egg presses a hollow into it
	for b in i.t.bits:
		var e := kitchen.thing(b.id) as Egg
		if e and e.landed and b.air < 0.03 and wells.size() < PanSauce.WELLS:
			var l := inv * i.t.place(b)
			wells.append(Vector4(l.origin.x, l.origin.z, e.broad(), l.origin.y - i.t.ground(Vector2(l.origin.x, l.origin.z).length()).x + e.on_sauce))
	i.thick.wells(wells)
	i.thick.frame(i.t.now, i.sauce, i.runny, -lean, smoothstep(0.24, 0.42, i.heat) * (0.35 + 0.65 * i.runny), i.sauce_is, i.scorch, clampf((i.fat() - Skillet.bound(i.brew)) / 14.0, 0.0, 1.0), i.smooth, dt)


var _threw := {}                 # number of a pan -> how fast it went up

## The pan goes up and stops: what is in it flies on. A few golden drops leave the oil and fall back into it. Everybody sees their own
func _spatter(pan: Item, i: Skillet, _push: float) -> void:
	var up := i.t.speed.y
	var had: float = _threw.get(pan.id, 0.0)
	_threw[pan.id] = maxf(up, had - 0.02) if up > 0.05 else 0.0
	if had < 0.45 or up > had * 0.45 or not tossing.has(pan.id):
		return
	_threw[pan.id] = 0.0
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	var ml := i.fat() + i.free_water() + i.sauce
	if soup == null or ml < 4.0:
		return
	var c := Color(1.0, 0.80, 0.34).lerp(i.sauce_is, clampf(i.sauce * 1.6 / ml, 0.0, 0.95))
	var low := Vector3(i.pool.up.x, 0.0, i.pool.up.z)          # it stands where the level is high above the iron: against the lean
	for k in int(clampf(3.0 + ml * 0.10, 3.0, 11.0)):
		var a := _rng.randf() * TAU
		var r := i.t.brim.x * 0.55 * sqrt(_rng.randf())
		var p := pan.drawn() * (Vector3(cos(a) * r, i.pool.high + 0.006, sin(a) * r) - low.limit_length(0.5) * i.t.brim.x * 0.8)
		soup.drops.drop(p, Vector3(_rng.randfn(0, 0.10), had * _rng.randf_range(0.75, 1.35), _rng.randfn(0, 0.10)), _rng.randf_range(0.0016, 0.0036), c)


## oil that is too hot, and what burns
func _smokes(pan: Item, i: Skillet, dt: float, smoky: Array) -> void:
	var much := smoothstep(Skillet.SMOKES, 0.92, i.heat) * (0.9 if i.fat() > 0.5 else 0.35 * i.greased)
	for b in i.t.bits:
		var s: Skillet.Sear = sears.get(b.id)
		if s and (b.rests or b.air < 0.05) and i.heat > 0.5:
			much = maxf(much, smoothstep(0.80, 1.05, s.brown[b.side]) * 0.8)
	much = maxf(maxf(much, i.drift), maxf(blaze.risk(pan.id), 0.5 * i.flames)) * (1.0 - 0.75 * i.steam)
	if _soot.has(pan.id):
		much = maxf(much, _soot[pan.id])
		_soot[pan.id] -= dt * 0.16
		if _soot[pan.id] <= 0.0:
			_soot.erase(pan.id)
	i.smoke = lerpf(i.smoke, much, 1.0 - exp(-dt * (6.0 if much > i.smoke else 1.6)))
	if i.smoke > 0.04:
		smoky.append([pan.drawn().origin + Vector3.UP * 0.03, 0.12, i.smoke])


## a cloud all at once: a lid is lifted, or a fire has gone out
func puff(pan: int, much: float) -> void:
	_soot[pan] = much
	var h: Vector2 = _hiss[pan]
	_hiss[pan] = Vector2(h.x, maxf(h.y, much * 0.6))


var _soot := {}                  # number of the pan -> how much it still smokes after that


## What lies on a pan as its lid. Under it the steam cooks from above, little boils away, and nothing burns
func _find_lids(dt: float) -> void:
	var was := lids.duplicate()
	lids.clear()
	for id: int in pans:
		var pan := kitchen.thing(id)
		if pan == null or not pan.card.has("lid"):
			continue
		for it: Item in kitchen.of(pan.card.lid):
			if it.holders or it.inside or it.afloat or it.carrier and not pans.has(it.carrier.id):
				continue
			var l := pan.drawn().affine_inverse() * it.drawn().origin
			var high: float = (pans[id] as Tumble).brim.y
			if Vector2(l.x, l.z).length() < 0.045 and l.y > high - 0.02 and l.y < high + 0.03:
				lids[id] = it.id
	for id: int in pans:
		var i: Skillet = irons[id]
		i.steam = move_toward(i.steam, 1.0 if lids.has(id) else 0.0, dt * (1.6 if lids.has(id) else 3.0))
		if was.has(id) and not lids.has(id) and i.heat > Skillet.BOILS and pans[id].bits:
			_puffs[id] = 1.0


var _puffs := {}                 # number of the pan -> steam that comes out when the lid is lifted


## can one get at what is in it?
func open(pan: Item) -> bool:
	return not lids.has(pan.id)


## Water that was poured in: it hisses on hot iron, and in hot oil it spits in all directions
func _boils(pan: Item, i: Skillet, dt: float, hot: Array) -> void:
	var at := pan.drawn().origin + Vector3.UP * 0.02
	if _puffs.has(pan.id):
		_puffs[pan.id] -= dt * 0.7
		hot.append([at + Vector3.UP * 0.03, 0.13, 1.2 * maxf(0.0, _puffs[pan.id])])
		if _puffs[pan.id] <= 0.0:
			_puffs.erase(pan.id)
	var wet := i.water() - i.juice
	if wet < 1.0 or i.heat < Skillet.BOILS - 0.02:
		return
	var lid := 1.0 - 0.8 * i.steam
	var angry := smoothstep(2.0, 12.0, i.fat()) * smoothstep(0.32, 0.50, i.heat)
	sounds.keep("fry", pan.id, pan.global_position, (0.14 + 0.45 * angry) * lid, 0.9 + 0.2 * angry)
	if i.t.bits.is_empty():
		hot.append([at, 0.11, (0.5 + 0.6 * angry) * lid])
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	if soup == null or angry < 0.05 or i.steam > 0.5:
		return
	if _rng.randf() < dt * 60.0 * angry:
		var a := _rng.randf() * TAU
		var p := i.t.now * Vector3(cos(a) * 0.07, 0.014, sin(a) * 0.07)
		soup.drops.drop(p, Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.1, 0.7) + Vector3.UP * _rng.randf_range(0.7, 1.7), _rng.randf_range(0.0009, 0.0018), Color(0.93, 0.70, 0.26))
	if _rng.randf() < dt * 3.0 * angry:
		sounds.shot("spit", pan.global_position, 0.5 * angry, _rng.randf_range(0.9, 1.2))


## Everybody works out by himself how hot the iron is and what has boiled away. So that it doesn't drift apart, the host says now and
## then how it is at his table: hot iron, juice, tomatoes that fell apart, crumbs, fat on the iron
var _agree := 0

func _compare() -> void:
	_agree += 1
	if _agree % 4 or not _others():
		return
	for id: int in irons:
		var i: Skillet = irons[id]
		if i.heat > 0.02:
			_hear_iron.rpc(id, PackedFloat32Array([i.heat, i.juice, i.scorch, i.specks, i.greased]))


@rpc("authority", "unreliable_ordered", "call_remote", 6)
func _hear_iron(id: int, w: PackedFloat32Array) -> void:
	if not irons.has(id) or w.size() != 5 or Array(w).any(func(x: float) -> bool: return not is_finite(x)):
		return
	var i: Skillet = irons[id]
	i.heat = lerpf(i.heat, clampf(w[0], 0.0, 1.0), 0.5)
	i.juice = lerpf(i.juice, clampf(w[1], 0.0, 300.0), 0.5)
	i.scorch = lerpf(i.scorch, clampf(w[2], 0.0, 1.0), 0.5)
	i.specks = clampf(w[3], 0.0, 1.0)
	i.greased = clampf(w[4], 0.0, 1.0)


## what the food has become, for whoever eats it. The host, twice a second
func _report() -> void:
	_compare()
	var all := Morsels.at(kitchen)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	for id: int in pans:
		var i: Skillet = irons[id]
		var pan := kitchen.thing(id)
		var off := i.steamed()
		if soups and off > 0.0 and i.brew:
			PanStew.steams_off(pan, i, soups, off)
		if soups and i.due and i.brew:                          # what came out of the food is in the pan for everybody: it can be poured out, and eaten
			var what := i.due.duplicate()
			i.due.clear()
			soups.fill(pan, what, i.brew.heat)
		for gone: int in i.empty:
			if kitchen.host() and kitchen.thing(gone):
				kitchen.vanish(kitchen.thing(gone), true)
		i.empty.clear()
		if soups and i.brew and i.scorch > 0.55 and i.heat > 0.42:
			for k: String in i.brew.parts.keys():
				if Skillet.sort(k) == Skillet.PULPY:
					soups.turn(pan, k, "burnt", float(i.brew.parts[k]) * 0.01 * i.scorch)
		if all == null:
			continue
		var greedy := 1.0 + 2.0 * (1.0 - smoothstep(0.35, 0.6, i.heat))      # in oil that is not hot enough it only gets greasy
		for b in i.t.bits:
			var o := kitchen.thing(b.id)
			var s: Skillet.Sear = sears.get(b.id)
			if o == null or s == null or o is ButterLump:
				continue
			s.crust = Crusts.hides(all.of(o), o)
			var drinks := 0.0 if o is Egg or o is Curd and o.kind == "curd" else (all.thirst(o, 0.5) + all.crusts.thirst(o, 0.5)) * greedy
			if drinks > 0.05 and i.fat() > 1.0 and i.pool.depth(0, 0) >= 0.0:
				all.soak(o, soups.soak(pan, minf(drinks, i.fat() * 0.2)))
			var now := s.done + s.average() * 3.0 + s.black() + s.melted + s.gone * 0.5
			if absf(now - s.told) < 0.02:
				continue
			s.told = now
			if i.open and o is Limb:                               # it knows itself what the fire did to it
				(o as Limb).judged(i.how)
				continue
			var what := {done = s.done, brown = s.average(), black = s.black(), gone = s.gone, melted = s.melted, how = i.how, dry = clampf((s.done - 1.0) * 0.9, 0.0, 1.0), heat = lerpf(20.0, 95.0, minf(s.done * 1.5, 1.0))}
			if o is Egg or o is Curd:
				what.mix = o.mix()
			elif o is Falafel:
				what.mix = o.mix
				what.fine = o.fine
			all.tell(o, what)


func _show(id: int, s: Skillet.Sear) -> void:
	var sum := s.done
	for b in s.brown:
		sum += b * 3.0
	if absf(sum - s.shown) < 0.02:
		return
	s.shown = sum
	var o := kitchen.thing(id)
	if o is Food:
		o.set_cooked(s.done)
		o.set_brown(s.brown)
	elif o.has_method("look"):
		o.look(s.done, s.brown)
	else:
		Nature.tan(o, s.average())
		Nature.wear(o)


## how loud it is, what spits and how it steams
func _sizzle(pan: Item, i: Skillet, dt: float, hot: Array) -> void:
	var t := i.t
	var h: float = i.heat
	var on := 0.0
	var wet := 0.0
	for b in t.bits:
		if (b.air < 0.05 or b.rests) and not b.under:
			var s: Skillet.Sear = sears.get(b.id)
			on += b.flat * b.flat
			wet += b.flat * b.flat * (0.30 + 0.70 * clampf(1.15 - (s.done if s else 0.0) * 0.8, 0.0, 1.0))
	var full := clampf(on / 0.0065, 0.0, 1.0)
	var now: Vector2 = _hiss[pan.id]
	var strong := smoothstep(0.27, 0.66, h) * (0.55 if i.water() > maxf(4.0, i.fat() * 0.5) else 1.0)
	now.x = lerpf(now.x, sqrt(full) * strong * (0.55 + 0.45 * clampf(wet / maxf(on, 0.0001), 0.0, 1.0)), 1.0 - exp(-dt * 14.0))
	var bang := 0.0
	for b in t.landed:
		bang += b.flat * 22.0 * clampf(b.flew * 3.0, 0.2, 1.0)
	if bang > 0.0:
		now.y = minf(1.0, now.y + bang * 0.35)
		if strong > 0.1 and bang > 0.15:
			sounds.shot("spit", pan.global_position, clampf(0.14 + bang * 0.18, 0.0, 0.42) * strong, _rng.randf_range(0.9, 1.15))
		if _thud <= 0.0:                                     # a whole pan of food comes down in many small steps: not each of them is heard
			_thud = 0.07
			Sfx.play("soft", pan.global_position, clampf(0.05 + bang * 0.07, 0.0, 0.20), _rng.randf_range(0.8, 1.0))
	now.y = maxf(0.0, now.y - dt * 0.9)
	_hiss[pan.id] = now
	var loud := now.x * (0.34 + 0.26 * now.y)
	if loud > 0.02:
		sounds.keep("fry", pan.id, pan.global_position, loud, 0.96 + 0.10 * now.y)
	var at := pan.drawn().origin + Vector3.UP * 0.02
	var where := Vector3.INF                                  # on a wide plate it steams and spits only where something fries
	if t.plain > 0.12:
		for b in t.bits:
			if (b.air < 0.05 or b.rests) and not b.under:
				if now.x > 0.05 and b.flat > 0.02:
					hot.append([Vector3(b.at.origin.x, at.y, b.at.origin.z), b.flat + 0.03, clampf(strong * (0.62 + 0.75 * now.y), 0.0, 1.1)])
				if where == Vector3.INF or _rng.randf() < 0.5:
					where = b.at.origin
	elif now.x > 0.05:
		hot.append([at, 0.11, clampf(now.x * (0.62 + 0.75 * now.y), 0.0, 1.1)])
	# fat spits
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	if soup and _rng.randf() < dt * (now.x * 2.2 + now.y * now.x * 30.0):
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 0.105
		var p := t.now * Vector3(cos(a) * r, 0.012, sin(a) * r)
		if where.is_finite():
			p = where + (p - t.now.origin) * 0.6
		soup.drops.drop(p, Vector3(_rng.randfn(0, 0.12), _rng.randf_range(0.35, 0.95 + 0.5 * now.y), _rng.randfn(0, 0.12)), _rng.randf_range(0.0007, 0.0013), Color(0.93, 0.70, 0.26))
