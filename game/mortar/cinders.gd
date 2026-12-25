class_name Cinders
extends Node
## Vegetables that lie right in the raked embers beside the fire, see fire/fire.gd: an aubergine until its skin is black and its inside soft,
## and in the same way an onion, a pepper, a potato. What touches the embers burns first, so it has to be turned: take it and lay it down again.
## A child of the Mortars. Everybody works it out by the same rules; the host decides how done it is and tells it now and then.

const STEP := 0.25
const TELL := 1.5
const SIDES := 0.72              # so much of the heat below reaches what looks to the side
const TOP := 0.16                # and what looks up
const DEEP := 0.007              # so far it sinks in
const ASHES := 6.0               # seconds a thin slice of coal keeps its shape; what is thick keeps it longer
const POPS := 0.88               # so done, its skin bursts

var kitchen: Kitchen
var lying := {}                  # number -> its place in the world
var sears := {}                  # number -> Irons.Sear: how brown it is on each side of its box
var _t := 0.0
var _tell := 0.0
var _smoke := 0.0


func _ready() -> void:
	name = "Cinders"
	_listen.call_deferred()


func _listen() -> void:
	var cuts := kitchen.get_node_or_null("Cuts")
	if cuts:
		cuts.turned.connect(func(food: Food) -> void: sears.erase(food.id))      # a new skin


func fire() -> Fire:
	return kitchen.get_node_or_null("Fire") as Fire


## may this go into the embers? The open carp has its own place there, see Seafood
static func burns(it: Item) -> bool:
	return it is Food and not it is Carp and not it.traits.get("never", false)


## over the embers, or so near that one means them
static func over(p: Vector3, more := 0.05) -> bool:
	return absf(p.x - Fire.PATCH.x) < Fire.HALF.x + more and absf(p.z - Fire.PATCH.z) < Fire.HALF.y + more and p.y < 0.45


func sear(it: Item) -> Irons.Sear:
	if not sears.has(it.id):
		var irons := _irons()
		if irons:
			sears[it.id] = irons.sear(it)                    # the same one: it may go from here over the coals and back
		else:
			var m := Morsels.at(kitchen)
			sears[it.id] = Irons.Sear.new(m.of(it).brown if m else 0.0)
	return sears[it.id]


func _irons() -> Irons:
	var m := kitchen.get_node_or_null("Manqal")
	return m.irons if m else null


## what part of its skin is black
func black(it: Item) -> float:
	var irons := _irons()
	var a: Irons.Sear = sears.get(it.id, irons.sears.get(it.id) if irons else null)
	var all := Morsels.at(kitchen)
	var known: float = all.of(it).black if all else 0.0
	return maxf(known, Browning.share(a.brown, Browning.DARK) if a else 0.0)


# ---------------------------------------------------------------- laid down, taken away

## How it would lie if it was put down there: lengthwise as you hold it, the palest side in the embers, beside whatever lies there already
func place_for(it: Food, at: Vector3, yaw: float) -> Transform3D:
	var box := it.box()
	var half: Vector3 = box[0]
	var own: Basis = box[1]
	var a := sear(it)
	var far := half.max_axis_index()
	var down := -1
	for k in 6:
		if k % 3 != far and (down < 0 or a.brown[k] < a.brown[down] - 0.02):
			down = k
	var d: Vector3 = own[down % 3] * (1.0 if down < 3 else -1.0)
	var l: Vector3 = own[far]
	var side := Basis(Vector3.UP, yaw).x
	if (it.global_basis * l).dot(side) < 0.0:
		l = -l
	var from := Basis(l, d, l.cross(d))
	var to := Basis(side, Vector3.DOWN, side.cross(Vector3.DOWN))
	var b := (to * from.transposed()).orthonormalized()
	var heart := it.heart()
	var low := INF
	for q in it._pts:
		low = minf(low, (b * (q - heart)).y)
	var reach := Vector2(maxf(0.02, Fire.HALF.x - half[far] * absf(side.x) - 0.01), maxf(0.02, Fire.HALF.y - half[far] * absf(side.z) - 0.02))
	var p := Vector2(clampf(at.x - Fire.PATCH.x, -reach.x, reach.x), clampf(at.z - Fire.PATCH.z, -reach.y, reach.y))
	p = _room(it, p, reach, Vector2(side.x, side.z), half)
	var y := Clearing.high(Vector2(Fire.PATCH.x, Fire.PATCH.z)) + 0.045 - DEEP - low
	return Transform3D(b, Vector3(Fire.PATCH.x + p.x, y, Fire.PATCH.z + p.y) - b * heart)


func _room(it: Food, p: Vector2, reach: Vector2, along: Vector2, half: Vector3) -> Vector2:
	var best := p
	var least := INF
	for n in 30:
		var q := p + Vector2.from_angle(n * 2.39996) * 0.022 * sqrt(float(n))
		q = Vector2(clampf(q.x, -reach.x, reach.x), clampf(q.y, -reach.y, reach.y))
		var close := 0.0
		for id: int in lying:
			var o := kitchen.thing(id) as Food
			if o == null or o == it:
				continue
			var c := o.global_transform * o.heart() - Fire.PATCH
			var d := Vector2(c.x, c.z) - q
			d -= along * clampf(d.dot(along), -half[half.max_axis_index()], half[half.max_axis_index()])
			close = maxf(close, o.round_part() * 0.8 + half[half.min_axis_index()] - d.length())
		var bad := close * 20.0 + q.distance_to(p)
		if bad < least:
			least = bad
			best = q
	return best


func lay(it: Food, at: Transform3D) -> void:
	_lay(it.id, at)
	if _friends():
		_say_lay.rpc(it.id, at)


@rpc("any_peer", "reliable", "call_remote", 4)
func _say_lay(id: int, at: Transform3D) -> void:
	if at.is_finite() and over(at.origin, 0.3):
		_lay(id, at)


func _lay(id: int, at: Transform3D) -> void:
	var it := kitchen.thing(id) as Food
	if it == null or it.inside:
		return
	lying[id] = at
	it.shelve(true)
	it.global_transform = at
	it.reset_physics_interpolation()
	Sfx.play("ember", at.origin, 0.55, randf_range(0.8, 1.0))
	if sear(it).wet[0] > 0.3:
		Sfx.play("hiss", at.origin, 0.25, 1.2)


# ---------------------------------------------------------------- burning

func _physics_process(dt: float) -> void:
	for id: int in lying.keys():
		var it := kitchen.thing(id) as Food
		if it == null or it.holders or it.inside or it.carrier or not it.shelved and it.mine() and it.global_position.distance_to(lying[id].origin) > 0.05:
			lying.erase(id)
			if it and it.shelved and it.holders.is_empty():
				it.shelve(false)
			continue
		if not it.shelved:
			it.shelve(true)
		it.global_transform = lying[id]
	_t += dt
	if _t < STEP:
		return
	_t -= STEP
	var f := fire()
	if f == null:
		return
	_catch()
	for id: int in lying.keys():
		_bake(kitchen.thing(id) as Food, f, STEP)
	if kitchen.host() and _friends():
		_tell += STEP
		if _tell > TELL and lying:
			_tell = 0.0
			var ids := PackedInt32Array(lying.keys())
			var b := PackedByteArray()
			for id in ids:
				b.append_array(Irons._small(sear(kitchen.thing(id))))
			_say_sears.rpc(ids, b)


## what was thrown there, or rolled in, stays and burns as well
func _catch() -> void:
	for it in kitchen.items:
		if it.shelved or not it.mine() or it.quiet < 0.25 or not burns(it) or it.holders or it.inside or it.carrier or it.afloat or not over(it.global_position, -0.01):
			continue
		lay(it, it.global_transform)


func _bake(it: Food, f: Fire, dt: float) -> void:
	var all := Morsels.at(kitchen)
	var mid := it.global_transform * it.heart()
	var glow := f.on_patch(mid)
	var heat := minf(1.0, 1.02 * sqrt(glow))                 # it doesn't hang over them, it lies in them
	var a := sear(it)
	var turn := it.global_basis * (it.box()[1] as Basis)
	var heats := PackedFloat32Array()
	var mean := 0.0
	for k in 6:
		var up: float = turn[k % 3].y * (1.0 if k < 3 else -1.0)
		var h := heat * (lerpf(SIDES, 1.0, -up) if up < 0.0 else lerpf(SIDES, TOP, up))
		heats.append(h)
		mean += h / 6.0
	var was := Browning.share(a.brown, Browning.DARK)
	a.hot = heat
	Browning.step(a.brown, a.wet, heats, dt)
	if absf(a.sum() - a.shown) > 0.04:
		a.shown = a.sum()
		it.set_brown(a.brown)
	var now := Browning.share(a.brown, Browning.DARK)
	_smoke -= dt
	if now > was or a.brown[0] + a.brown[1] + a.brown[3] + a.brown[4] > 2.2 and _smoke < 0.0:
		_smoke = randf_range(0.9, 1.7)
		var sea := kitchen.get_node_or_null("Seafood")
		if sea:
			sea.fat.puff(mid + Vector3.UP * 0.03, 0.05 + 0.04 * now, 0.45 + 0.4 * now, 1.3)
	if randf() < dt * (0.4 + 0.9 * now):
		Sfx.play("ember", mid, randf_range(0.12, 0.30), randf_range(1.0, 1.4))
	if all == null:
		return
	var thick := all.thickness(it)
	if all.of(it).done > POPS and not a.popped:
		a.popped = true
		_pop(it, mid)
	if not kitchen.host():
		return
	var secs := 12.0 + 320.0 * minf(thick, 0.08)
	all.cook(it, mean / 0.60 * Larder.time(it.kind, thick) / secs, dt, "coals")
	var m := all.of(it)
	all.tell(it, {brown = a.sum() / 6.0, black = Browning.share(a.brown, Browning.DARK + 0.07), dry = minf(1.0, m.dry + dt * heat / 90.0) if m.done > 1.2 else m.dry,
		heat = lerpf(m.heat(all.now), 20.0 + 75.0 * minf(heat * 1.3, 1.0), 1.0 - exp(-dt / 10.0))})
	a.coal = a.coal + dt if a.sum() > 5.6 else 0.0
	if a.coal > ASHES * maxf(1.0, thick / 0.012):
		sears.erase(it.id)
		lying.erase(it.id)
		kitchen.vanish(it, true)


## its skin bursts, steam comes out, and it sinks into itself
func _pop(it: Food, mid: Vector3) -> void:
	if float(Larder.line(it.kind).wet) < 60.0:
		return
	Sfx.play("hiss", mid, 0.45, 0.9)
	Sfx.play("squish", mid, 0.30, 0.7)
	var sea := kitchen.get_node_or_null("Seafood")
	if sea:
		sea.fat.puff(mid + Vector3.UP * 0.03, 0.07, 1.0, 1.0)


# ---------------------------------------------------------------- friends

func _friends() -> bool:
	return kitchen.linked() and not multiplayer.get_peers().is_empty()


@rpc("authority", "reliable", "call_remote", 4)
func _say_sears(ids: PackedInt32Array, b: PackedByteArray) -> void:
	if b.size() != ids.size() * 12:
		return
	for i in ids.size():
		var it := kitchen.thing(ids[i]) as Food
		if it == null:
			continue
		var a := sear(it)
		for k in 6:
			a.brown[k] = b[i * 12 + k] / 255.0 * Browning.COAL
			a.wet[k] = b[i * 12 + 6 + k] / 255.0
		a.shown = a.sum()
		it.set_brown(a.brown)


func pack() -> Array:
	var ids := PackedInt32Array()
	var b := PackedByteArray()
	for id: int in sears:
		if kitchen.thing(id):
			ids.append(id)
			b.append_array(Irons._small(sears[id]))
	return [lying.duplicate(), ids, b]


func unpack(w: Array) -> void:
	wipe()
	if w.size() < 3:
		return
	_say_sears(w[1], w[2])
	for id: int in w[0]:
		_lay(id, w[0][id])


func wipe() -> void:
	for id: int in lying:
		if kitchen.thing(id):
			kitchen.thing(id).shelve(false)
	lying.clear()
	sears.clear()
