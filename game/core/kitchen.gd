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

const SEND := 1.0 / 25.0
const TOP := 1.0                                     # height of the table
const TABLE := Vector2(1.72, 0.74)                   # half sizes

var items: Array[Item] = []
var cooks := {}
var flat: FlatHands
var view: PixelView
var pusher: AnimatableBody3D
var _send := 0.0
var _claimed := {}
var _still := {}                                     # things whose resting place has been told to everyone


var my_id := 1


func me() -> int:
	return my_id


func host() -> bool:
	return my_id == 1


## false while the connection is cut: you can go on cooking, and get the host's table back afterwards
func linked() -> bool:
	return Net.hosting if host() else Net.online


func _ready() -> void:
	_lay_table()
	pusher = AnimatableBody3D.new()
	pusher.sync_to_physics = false
	pusher.collision_layer = 0
	pusher.collision_mask = 0
	var b := BoxShape3D.new()
	b.size = Vector3(0.088, 0.034, 0.13)
	var c := CollisionShape3D.new()
	c.shape = b
	c.position = Vector3(0, 0, -0.03)
	pusher.add_child(c)
	add_child(pusher)
	multiplayer.peer_disconnected.connect(_gone)


func _lay_table() -> void:
	var t := func(px: float, pz: float, turn := 0.0, py := 0.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(px, TOP + 0.002 + py, pz))
	var side := Basis(Vector3.UP, 2.1) * Basis(Vector3.BACK, PI / 2)
	var plan := [
		["board", t.call(-0.42, -0.36, 90)], ["dough", t.call(-0.38, -0.36, 0, 0.034)],
		["knife", Transform3D(side, Vector3(-0.80, TOP + 0.014, -0.30))],
		["bowl", t.call(-0.02, -0.02)], ["bowl", t.call(0.34, -0.42)],
		["pot", t.call(0.44, 0.00, 0)], ["lid", t.call(0.86, -0.22)],
		["ladle", Transform3D(Basis(Vector3.UP, PI * 0.86) * Basis(Vector3.RIGHT, 0.10), Vector3(0.40, TOP + 0.040, 0.05))],
		["jug", t.call(-0.98, 0.02, 200)], ["mortar", t.call(-0.68, 0.10)],
		["pestle", Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.60, TOP + 0.022, 0.26))],
		["pan", t.call(0.42, 0.45, 60)], ["basket", t.call(-0.34, 0.42)], ["loaf_1", t.call(-0.42, 0.40, 20, 0.02)], ["loaf_2", t.call(-0.23, 0.44, 80, 0.02)],
		["onion", t.call(0.02, -0.40, 40)], ["onion", t.call(0.10, -0.33, 160)], ["onion", t.call(0.02, 0.36, 90)],
		["carrot", t.call(-0.06, -0.24, 70)], ["carrot", t.call(0.12, 0.46, -50)],
	]
	for k in 8:
		var a := TAU * k / 8.0
		var r := 0.030 if k % 2 else 0.018
		plan.append(["walnut", t.call(0.34 + cos(a) * r, -0.42 + sin(a) * r, k * 77.0, 0.03 + 0.012 * k)])
	for p in plan:
		var it: Item = Dough.new() if p[0] == "dough" else Item.new()
		it.setup(p[0], items.size(), p[1], self)
		add_child(it)
		items.append(it)
		_still[it.id] = false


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
		flat.at = Vector2(view.view.size) * Vector2(0.52, 0.62)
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


func toggle_lean(c: Cook) -> void:
	if c.leaning:
		c.leaning = false
	elif table_gap(c.place) < 0.75:
		c.leaning = true
		c.pitch = clampf(c.pitch, -0.95, -0.6)


## how far a pair of feet is from the table's edge
func table_gap(p: Vector2) -> float:
	return (p.abs() - TABLE).max(Vector2.ZERO).length()


func room_for(_from: Vector2, to: Vector2) -> Vector2:
	var half := TABLE + Vector2(0.38, 0.38)
	var q := to
	if absf(q.x) < half.x and absf(q.y) < half.y:      # keep out of the cart, slide along it
		if half.x - absf(q.x) < half.y - absf(q.y):
			q.x = half.x * signf(q.x)
		else:
			q.y = half.y * signf(q.y)
	return q.limit_length(6.0)


## what lies in a carried vessel, or on a carried board
## now: ask the physics itself. In the middle of a step some things have moved on and others have not yet
func riders(it: Item, now := false) -> Array[Item]:
	var out: Array[Item] = []
	var first: Dictionary = it.card.solid[0]
	if not first.has("wall") and not it.card.has("tray"):
		return out
	var inv := (it.exact() if now else it.global_transform).affine_inverse()
	for o in items:
		if o == it or o.holders:
			continue
		var p := inv * ((o.exact().origin if now else o.global_position) + Vector3.UP * 0.01)
		if first.has("wall"):
			var w: Array = first.wall[-1]
			if Vector2(p.x, p.z).length() < float(w[0]) and p.y > -0.01 and p.y < float(w[1]) + 0.05:
				out.append(o)
		else:
			var t: Vector3 = it.card.tray
			if absf(p.x) < t.x and absf(p.z) < t.z and p.y > t.y - 0.01 and p.y < t.y + 0.06:
				out.append(o)
	return out


## the vessel whose opening this point is over (or in), if any
func vessel_at(p: Vector3, but: Item, more := 0.0) -> Item:
	for o in items:
		if o != but and o.is_vessel():
			var r: float = o.card.solid[0].wall[-1][0]
			if Vector2(p.x - o.global_position.x, p.z - o.global_position.z).length() < r + more and p.y > o.global_position.y - 0.02:
				return o
	return null


func rim_of(o: Item) -> float:
	return o.global_position.y + float(o.card.solid[0].wall[-1][1])


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	for c in cooks.values():
		c.frame(dt)
	if flat and my_cook():
		flat.view_size = view.view.size
		flat.frame(dt)
	for c in cooks.values():
		c.after(dt)


func _physics_process(dt: float) -> void:
	var c := my_cook()
	if c and flat:
		var h := flat.hand()
		var pressing := flat.state == FlatHands.PRESSING
		pusher.collision_layer = 4 if pressing and not (flat._press_food is Dough) else 0
		pusher.global_transform = Transform3D(h.aim.basis.orthonormalized(), h.aim.origin)
		if pusher.collision_layer:
			_claim_near(h.aim.origin)
		for it in items:
			if it is Dough and pressing and it.holders.is_empty() and it.global_position.distance_to(h.aim.origin) < 0.30:
				if Engine.get_physics_frames() % 2 == 0:
					it.feel(h.press_points())
	_send += dt
	if _send >= SEND:
		_send = 0.0
		if linked() and multiplayer.get_peers():
			_tell_hands()
			_tell_items()


## what lies in a bowl goes along with it, as long as the bowl is held level
func carry_along(it: Item, st: PhysicsDirectBodyState3D, dv: Vector3, dw: Vector3) -> void:
	var level := smoothstep(0.80, 0.95, st.transform.basis.y.y)
	if level > 0.0:
		for o in riders(it, true):
			if o.mine():
				var arm := o.exact().origin - st.transform.origin
				var own := o.linear_velocity - (st.linear_velocity - dv) - (st.angular_velocity - dw).cross(arm)   # how it moves inside
				own = own * 0.90
				own.y = minf(own.y, 0.15)
				o.linear_velocity = o.linear_velocity.lerp(st.linear_velocity + st.angular_velocity.cross(arm) + own, level)
				o.angular_velocity *= 0.9
				o.ride()


func _claim_near(p: Vector3) -> void:
	for it in items:
		if not it.mine() and it.holders.is_empty() and it.global_position.distance_to(p) < 0.24:
			claim(it)


# ---------------------------------------------------------------- holding

func grab(h: Hand, it: Item, g: Transform3D) -> void:
	_hold(me(), h.number, it.id, g)
	Sfx.play("grab", it.global_position, 0.5)
	Sfx.buzz(18)
	if host():
		_say_hold.rpc(me(), h.number, it.id, g, it.boss)
	elif linked():
		_ask_hold.rpc_id(1, h.number, it.id, g)


func release(h: Hand) -> void:
	var it := h.held
	if it == null:
		return
	var vel := it.linear_velocity
	_unhold(me(), h.number)
	Sfx.buzz(8)
	if host():
		_say_unhold.rpc(me(), h.number, it.boss)
	elif linked():
		_ask_unhold.rpc_id(1, h.number)
	it.linear_velocity = vel.limit_length(4.5) if it.mine() else it.linear_velocity


func _hold(who: int, n: int, id: int, g: Transform3D) -> void:
	var c: Cook = cooks.get(who)
	if c == null:
		return
	var h := c.hands[n]
	if h.held:
		_unhold(who, n)
	var it := items[id]
	if it.holders.is_empty():
		it.set_boss(who)
		if who == me():
			for o in riders(it):
				claim(o)
	it.holders.append(h)
	it.hold_changed()
	h.hold(it, g)


func _unhold(who: int, n: int) -> void:
	var c: Cook = cooks.get(who)
	if c == null or c.hands[n].held == null:
		return
	var h := c.hands[n]
	var it := h.held
	h.let_go()
	it.holders.erase(h)
	it.hold_changed()
	if it.holders:
		it.set_boss(it.holders[0].cook.peer)            # the other one has it now


@rpc("any_peer", "reliable")
func _ask_hold(n: int, id: int, g: Transform3D) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not host() or not cooks.has(who) or id < 0 or id >= items.size() or n < 0 or n > 1:
		return
	_hold(who, n, id, g)
	_say_hold.rpc(who, n, id, g, items[id].boss)


@rpc("authority", "reliable")
func _say_hold(who: int, n: int, id: int, g: Transform3D, boss: int) -> void:
	if who != me() and cooks.has(who):
		_hold(who, n, id, g)
	items[id].set_boss(boss)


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
	if it.mine() or it.holders or Time.get_ticks_msec() - int(_claimed.get(it.id, -999)) < 250:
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
	if not host() or not cooks.has(who) or id < 0 or id >= items.size():
		return
	var it := items[id]
	if it.holders.is_empty():
		it.set_boss(who)
	_say_boss.rpc(id, it.boss)


@rpc("authority", "reliable")
func _say_boss(id: int, who: int) -> void:
	items[id].set_boss(who)


# ---------------------------------------------------------------- telling each other where things are

func _tell_hands() -> void:
	var c := my_cook()
	if c == null:
		return
	var b := StreamPeerBuffer.new()
	for f in [c.place.x, c.place.y, c.yaw, c.pitch]:
		b.put_half(f)
	b.put_u8(1 if c.leaning else 0)
	for h in c.hands:
		_put_place(b, h.aim)
		b.put_u8(int(clampf(h.squeeze, 0, 1) * 15) | int(clampf(h.push, 0, 1) * 15) << 4)
		b.put_u8(["rest", "press", "reach", "fist"].find(h.mood))
	_hear_hands.rpc(b.data_array)


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _hear_hands(data: PackedByteArray) -> void:
	var c: Cook = cooks.get(multiplayer.get_remote_sender_id())
	if c == null or data.size() != 9 + 2 * 22:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var n := {place = Vector2(b.get_half(), b.get_half()), yaw = b.get_half(), pitch = b.get_half(), leaning = b.get_u8() == 1, aim = [], squeeze = [], push = [], mood = []}
	for k in 2:
		n.aim.append(_get_place(b))
		var s := b.get_u8()
		n.squeeze.append((s & 15) / 15.0)
		n.push.append((s >> 4) / 15.0)
		n.mood.append(clampi(b.get_u8(), 0, 3))
	c.news = n
	c.news_age = 0.0


func _put_place(b: StreamPeerBuffer, t: Transform3D) -> void:
	b.put_float(t.origin.x)
	b.put_float(t.origin.y)
	b.put_float(t.origin.z)
	var q := t.basis.orthonormalized().get_rotation_quaternion()
	for f in [q.x, q.y, q.z, q.w]:
		b.put_half(f)


func _get_place(b: StreamPeerBuffer) -> Transform3D:
	var o := Vector3(b.get_float(), b.get_float(), b.get_float())
	var q := Quaternion(b.get_half(), b.get_half(), b.get_half(), b.get_half())
	return Transform3D(Basis(q.normalized()) if q.length_squared() > 0.1 else Basis(), o)


func _tell_items() -> void:
	var b := StreamPeerBuffer.new()
	var rest := StreamPeerBuffer.new()
	for it in items:
		if not it.mine():
			continue
		if it.quiet > 0.4 and it.holders.is_empty():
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
	b.put_u8(it.id)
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
	while b.get_position() + 27 <= data.size():
		var id := b.get_u8()
		var t := _get_place(b)
		var vel := Vector3(b.get_half(), b.get_half(), b.get_half())
		if id < items.size() and items[id].boss == who:    # only the one who has it may move it
			items[id].hear(t, vel)


## everything nobody holds goes back to its place, with a fresh lump of dough
func tidy() -> void:
	if not host():
		if linked():
			_ask_tidy.rpc_id(1)
		return
	for it in items:
		if it.holders.is_empty():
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


@rpc("any_peer", "reliable")
func _ask_tidy() -> void:
	if host() and cooks.has(multiplayer.get_remote_sender_id()):
		tidy()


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
	if id >= 0 and id < items.size() and other in Sfx.STUFF:
		Sfx.hit(items[id].card.sound, other, items[id].global_position, clampf(loud, 0, 1), items[id].mass)


# ---------------------------------------------------------------- dough: only the presses travel

func press(d: Dough, points: Array) -> void:
	d.press(points)
	if d.presses % 5 == 1:
		Sfx.play("squish", d.global_position, 0.35)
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
	if id < 0 or id >= items.size() or not (items[id] is Dough) or points.size() > 12:
		return
	for p in points:
		if not (p is Array) or p.size() != 4 or not is_finite(p[0] + p[1] + p[2] + p[3]) or p[3] < 0.004 or p[3] > 0.08:
			return
	(items[id] as Dough).press(points)


## after each press the host's lump counts, so two lumps can never drift apart for long
@rpc("any_peer", "reliable", "call_remote", 4)
func _ask_dough(id: int) -> void:
	if host() and id >= 0 and id < items.size() and items[id] is Dough:
		_say_dough.rpc(id, (items[id] as Dough).pack())


@rpc("authority", "reliable", "call_remote", 4)
func _say_dough(id: int, data: PackedByteArray) -> void:
	(items[id] as Dough).unpack(data)


# ---------------------------------------------------------------- coming and going

## everything a late friend needs to see the same table
func whole() -> Dictionary:
	var out := {cooks = [], items = [], holds = []}
	for c in cooks.values():
		out.cooks.append([c.peer, c.seat, c.title])
		for h in c.hands:
			if h.held:
				out.holds.append([c.peer, h.number, h.held.id, h.grip])
	for it in items:
		out.items.append([it.global_transform, it.boss, it.pack() if it is Dough else PackedByteArray()])
	return out


func become(w: Dictionary) -> void:
	my_id = multiplayer.get_unique_id()
	for i in items.size():
		var it := items[i]
		for h in it.holders.duplicate():
			h.let_go()
		it.holders.clear()
		it.hold_changed()
		it.set_boss(w.items[i][1])
		it.global_transform = w.items[i][0]
		it.reset_physics_interpolation()
		it.hear(w.items[i][0], Vector3.ZERO)
		if it is Dough:
			it.unpack(w.items[i][2])
	for c in w.cooks:
		if not cooks.has(c[0]):
			add_cook(c[0], c[1], c[2])
	for h in w.holds:
		_hold(h[0], h[1], h[2], h[3])
		items[h[2]].set_boss(w.items[h[2]][1])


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
