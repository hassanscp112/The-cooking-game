class_name Frying
extends Node3D
## The frying pan: Tumble moves what lies in it, Skillet knows the iron, the fat and what they do to the food, PanPool shows the oil.
## Here they come together: what goes in and out, what one sees and hears, and what the others are told.
##
## Playing together: whoever has the pan decides. Everybody works out alone how the food slides and flies, from the pan they see.
## Only three things are told: what went in or out, how a throw left the pan, and how everything lies when it has come to rest.

const PAN := "frypan"
const BEAT := 0.12               # seconds between two sums about browning

var kitchen: Kitchen
var coals := PanCoals.new()
var pans := {}                   # number of the pan -> Tumble
var irons := {}                  # number of the pan -> Skillet
var sears := {}                  # number of a piece -> Skillet.Sear
var tossing := {}                # number of the pan -> who is tossing it
var sounds := PanSounds.new()
var _steam := Steam.new()
var _smoke := Steam.new()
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


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(coals)
	add_child(_steam)
	var m: ShaderMaterial = _smoke.material_override
	m.set_shader_parameter("lamp", Color(0.42, 0.50, 0.62))
	add_child(_smoke)
	add_child(sounds)
	kitchen.cooks_changed.connect(func() -> void: _greet = 1.2)
	if kitchen.items.all(func(o: Item) -> bool: return o.kind != PAN):
		var n: int = kitchen.new_id() if kitchen.by_id.has(kitchen.items.size()) else kitchen.items.size()
		kitchen.make(PAN, n, Transform3D(Basis(Vector3.UP, PI + 0.10), PanCoals.AT + Vector3.UP * (PanCoals.TALL + 0.001)))
	_look()


## every pan there is
func _look() -> void:
	for it in kitchen.items:
		if it.kind == PAN and not pans.has(it.id):
			var i := Skillet.new(it)
			irons[it.id] = i
			pans[it.id] = i.t
			i.t.pool = i.pool
			add_child(i.pool)
			_hiss[it.id] = Vector2.ZERO
			it.skin.material_override = iron().duplicate()
	for id: int in pans.keys():
		if kitchen.thing(id) == null:
			irons[id].pool.queue_free()
			for m: Dictionary in [pans, irons, _hiss, _told, tossing]:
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
	if all == null or not pans.has(thing.id) or pans[thing.id].bits.is_empty():
		return {}
	var bites := []
	for b: Tumble.Bit in pans[thing.id].bits:
		if kitchen.thing(b.id):
			bites.append(all.bite(kitchen.thing(b.id)))
	return {what = "fried", how = "pan", bites = bites}


func seat(v: Item, at: Vector3) -> Vector3:
	var near := Vector2(at.x - PanCoals.AT.x, at.z - PanCoals.AT.z).length() < PanCoals.WIDE + 0.12
	return PanCoals.AT if v.kind == PAN and near else at


func in_pan(id: int) -> int:
	for p: int in pans:
		if pans[p].find(id):
			return p
	return -1


func pack() -> Dictionary:
	var out := {irons = {}, lies = {}, sears = {}}
	for id: int in pans:
		var i: Skillet = irons[id]
		out.irons[id] = [i.heat, i.juice, i.greased, i.crusts]
		out.lies[id] = _how_it_lies(id)
	for id: int in sears:
		out.sears[id] = [sears[id].brown, sears[id].wet, sears[id].done]
	return out


func unpack(w: Dictionary) -> void:
	_look()
	for id: int in w.irons:
		if irons.has(id):
			var i: Skillet = irons[id]
			i.heat = w.irons[id][0]
			i.juice = w.irons[id][1]
			i.greased = w.irons[id][2]
			i.crusts.assign(w.irons[id][3])
	for id: int in w.sears:
		var s := Skillet.Sear.new()
		s.brown = w.sears[id][0]
		s.wet = w.sears[id][1]
		s.done = w.sears[id][2]
		sears[id] = s
	_late = w.lies.duplicate()
	_greet = 0.0


var _late := {}                  # how it lies in the pans, for things that are still being made


func tidy() -> void:
	_empty()
	if kitchen.linked() and multiplayer.get_peers():
		_empty.rpc()


@rpc("authority", "reliable", "call_remote", 6)
func _empty() -> void:
	for id: int in pans:
		for b: Tumble.Bit in pans[id].bits.duplicate():
			_free(pans[id], b.id)
		irons[id].juice = 0.0
		irons[id].greased = 0.40
		irons[id].crusts.clear()
	sears.clear()


# ---------------------------------------------------------------- in and out

## the box around a thing: [half its size, where and how it lies in the thing]
static func box_of(o: Item) -> Array:
	if o is Food:
		var b: Array = o.box()
		return [b[0], Transform3D(b[1], o.lump.middle - o.mid)]
	var a := o.skin.mesh.get_aabb()
	return [a.size * 0.5, Transform3D(Basis(), a.get_center())]


func _take_in(pan: Item, o: Item, v: Vector3, w: Vector3) -> void:
	var t: Tumble = pans[pan.id]
	var b := box_of(o)
	t.add(o.id, b[0], b[1], o.global_transform, v, w)
	o.ride(null)
	o.inside = pan
	o.afloat = true                                        # somebody else moves it, everywhere alike
	o.by_spoon = true                                      # hot: a hand means the pan, not what is in it
	o.settle()
	if not sears.has(o.id):
		sears[o.id] = Skillet.Sear.new()
		var m := Morsels.at(kitchen)
		if m and m.all.has(o.id):                            # it has been in a pot or on a skewer before
			sears[o.id].done = m.all[o.id].done
			sears[o.id].brown.fill(m.all[o.id].brown)
	_told[pan.id] = false


func _free(t: Tumble, id: int) -> void:
	t.drop(id)
	var o := kitchen.thing(id)
	if o:
		o.afloat = false
		o.by_spoon = false
		o.inside = null
		o.settle()
		o.reset_physics_interpolation()


## what fell into a pan. Whoever moves the piece says so
func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 2:
		return
	for id: int in pans:
		var pan := kitchen.thing(id)
		if pan == null or pan.global_basis.y.y < 0.75:
			continue
		var inv := pan.global_transform.affine_inverse()
		for o in kitchen.items:
			if not o.card.get("food", false) or o.freeze or o.inside or o.carrier or o.holders or o.afloat or o is Dough or o.card.has("bulk"):
				continue
			var p := inv * o.global_position
			if p.y < 0.075 and p.y > -0.01 and Vector2(p.x, p.z).length() < 0.150 and o.wide() < 0.10 and o.linear_velocity.y < 0.6:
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
			var fall := sqrt(2.0 * maxf(0.02, o.global_position.y - kitchen.rim_of(into)) / 9.8)
			var to := into.global_position - o.global_position
			var room := maxf(0.0, into.round_part() - o.wide() - 0.02)
			var off := Vector3(to.x, 0, to.z)
			v = (off.limit_length(maxf(0.0, off.length() - room * 0.6)) / fall).limit_length(1.2) + Vector3.UP * minf(v.y, 0.0) * 0.5
		o.fly(v, b.w.limit_length(12.0))
		kitchen._still[o.id] = false
		kitchen.left.emit(o, pan, into)
		if _others():
			_hear_out.rpc(pan.id, o.id, o.global_transform, v)


## the vessel that is meant: the nearest one below
func _under(p: Vector3, pan: Item) -> Item:
	var best: Item = null
	var least := 0.13
	for o in kitchen.items:
		if o != pan and o.is_vessel() and p.y > o.global_position.y - 0.02:
			var far := Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() - o.round_part()
			if far < least:
				least = far
				best = o
	return best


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
	for id: int in pans:
		var pan := kitchen.thing(id)
		if pan:
			_pan(pan, dt, beat, hot, smoky)
	if tell and kitchen.host():
		_report()
	_steam.frame(hot, dt)
	_smoke.frame(smoky, dt)
	sounds.frame(dt)


func _pan(pan: Item, dt: float, beat: float, hot: Array, smoky: Array) -> void:
	var iron_: Skillet = irons[pan.id]
	var t := iron_.t
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	iron_.brew = soups.brews.get(pan.id) if soups else null
	iron_.warm(Heat.at(kitchen, pan.global_position + Vector3.UP * 0.004, -pan.global_basis.y), dt)
	if iron_.brew:
		iron_.brew.heat = iron_.degrees() if iron_.water() < 2.0 else minf(iron_.degrees(), 100.0)
		if tossing.has(pan.id) or t.awake and pan.holders and pan.drawn().basis.y.y > 0.93:      # a toss keeps the oil in the pan
			soups.calm(pan, 0.12)
	var was := t.speed
	for i in range(t.bits.size() - 1, -1, -1):               # taken away, eaten, or cut by somebody
		var o := kitchen.thing(t.bits[i].id)
		if o == null or o.inside != pan or not o.afloat:
			if o:
				o.afloat = false
				o.by_spoon = false
				o.settle()
			t.drop(t.bits[i].id)
	if t.bits.is_empty() and not t.awake:
		t.frame(pan.drawn(), dt)
		_wet_iron(pan, iron_, was, dt)
		_smokes(pan, iron_, dt, smoky)
		return
	t.feel = 1.0 if tossing.has(pan.id) or pan.holders.is_empty() or pan.drawn().basis.y.y < 0.90 else 0.0
	if not tossing.has(pan.id):
		t.home = pan.drawn().origin
	t.guided = pan.mine()
	t.frame(pan.drawn(), dt)
	for b in t.bits:
		kitchen.thing(b.id).global_transform = t.place(b).orthonormalized()
	if pan.mine():
		if t.flown and _others():
			_hear_flown.rpc(pan.id, _throw(t, t.flown))
		for b in t.out.duplicate():
			_spill(pan, b)
		if t.awake:
			_told[pan.id] = false
		elif not _told.get(pan.id, false):
			_told[pan.id] = true
			if _others():
				_hear_lies.rpc(pan.id, _how_it_lies(pan.id))
	else:
		for b in t.out:                                      # the one who has the pan will say so. Until then it goes on falling
			t.bits.append(b)
	for b in t.torn:
		iron_.tear(b, sears.get(b.id, _raw))
		sounds.shot("spit", pan.global_position, 0.35, _rng.randf_range(0.9, 1.1))
	if beat > 0.0:
		iron_.cook(beat, sears, kitchen, _show)
	_wet_iron(pan, iron_, was, dt)
	_sizzle(pan, iron_, dt, hot)
	_smokes(pan, iron_, dt, smoky)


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


## where every piece lies: number, place in the pan, turn, how brown it is on its six sides and how well done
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
	return s.data_array


@rpc("any_peer", "reliable", "call_remote", 6)
func _hear_lies(pan_id: int, data: PackedByteArray) -> void:
	if _from_boss(pan_id) and data.size() % 23 == 0:
		_lay(pan_id, data)


func _lay(pan_id: int, data: PackedByteArray) -> bool:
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
		b.side = Tumble._side_down(b, seat.basis, Vector3.UP)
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


# ---------------------------------------------------------------- hot iron

## the film of fat, the oil that stands in it, and what has burnt on
func _wet_iron(pan: Item, i: Skillet, was: Vector3, dt: float) -> void:
	var b := i.brew
	var ml := (b.amount() if b else 0.0) + i.juice
	i.pool.frame(pan.drawn(), ml, (i.t.speed - was) / maxf(dt, 0.001) * (1.0 if tossing.has(pan.id) else 0.25), dt)
	if i.pool.visible:
		var wet := i.water() / maxf(ml, 0.01)
		var c := b.colour() if b and b.amount() > 0.5 else JUICE
		if b and i.juice > 0.0:
			c = c.lerp(JUICE, i.juice / ml * 0.8)
		i.pool.look(c, lerpf(0.10, 0.45, wet), smoothstep(0.45, 0.75, i.heat) * (1.0 - wet), i.fizz, wet)
	var m: ShaderMaterial = pan.skin.material_override
	m.set_shader_parameter("fat", 0.25 + 0.75 * i.greased)
	var spots := PackedVector4Array(i.crusts)
	spots.resize(Skillet.CRUSTS)
	m.set_shader_parameter("crusts", spots)


const JUICE := Color(0.66, 0.50, 0.30)


## oil that is too hot, and what burns
func _smokes(pan: Item, i: Skillet, dt: float, smoky: Array) -> void:
	var much := smoothstep(Skillet.SMOKES, 0.92, i.heat) * (0.9 if i.fat() > 0.5 else 0.35 * i.greased)
	for b in i.t.bits:
		var s: Skillet.Sear = sears.get(b.id)
		if s and (b.rests or b.air < 0.05) and i.heat > 0.5:
			much = maxf(much, smoothstep(0.80, 1.05, s.brown[b.side]) * 0.8)
	i.smoke = lerpf(i.smoke, much, 1.0 - exp(-dt * 1.6))
	if i.smoke > 0.04:
		smoky.append([pan.drawn().origin + Vector3.UP * 0.03, 0.12, i.smoke])


## what the food has become, for whoever eats it. The host, twice a second
func _report() -> void:
	var all := Morsels.at(kitchen)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	for id: int in pans:
		var i: Skillet = irons[id]
		var pan := kitchen.thing(id)
		var off := i.steamed()
		if soups and off > 0.0 and i.brew:
			for k: String in i.brew.parts.keys():
				if k not in Skillet.FAT:
					soups.steam_off(pan, k, off)
					break
		if all == null:
			continue
		var greedy := 1.0 + 2.0 * (1.0 - smoothstep(0.35, 0.6, i.heat))      # in oil that is not hot enough it only gets greasy
		for b in i.t.bits:
			var o := kitchen.thing(b.id)
			var s: Skillet.Sear = sears.get(b.id)
			if o == null or s == null:
				continue
			var drinks := all.thirst(o, 0.5) * greedy
			if drinks > 0.05 and i.fat() > 1.0 and i.pool.depth(0, 0) >= 0.0:
				all.soak(o, soups.soak(pan, minf(drinks, i.fat() * 0.2)))
			var now := s.done + s.average() * 3.0 + s.black()
			if absf(now - s.told) < 0.02:
				continue
			s.told = now
			all.tell(o, {done = s.done, brown = s.average(), black = s.black(), how = "pan", dry = clampf((s.done - 1.0) * 0.9, 0.0, 1.0), heat = lerpf(20.0, 95.0, minf(s.done * 1.5, 1.0))})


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
	if now.x > 0.05:
		hot.append([at, 0.11, clampf(now.x * (0.62 + 0.75 * now.y), 0.0, 1.1)])
	# fat spits
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	if soup and _rng.randf() < dt * (now.x * 7.0 + now.y * now.x * 40.0):
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 0.105
		var p := t.now * Vector3(cos(a) * r, 0.012, sin(a) * r)
		soup.drops.drop(p, Vector3(_rng.randfn(0, 0.12), _rng.randf_range(0.35, 0.95 + 0.5 * now.y), _rng.randfn(0, 0.12)), _rng.randf_range(0.0012, 0.0022), Color(0.93, 0.70, 0.26))
