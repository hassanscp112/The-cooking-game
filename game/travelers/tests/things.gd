extends Object
## Things to eat from until the real ones are here: a tea glass with saucer and spoon, a round tray, a plate of rice, a skewer.

class Thing extends Item:
	func _dress() -> void:
		skin = MeshInstance3D.new()
		mass = card.mass
		_look()
		add_child(skin)
		ShapeMath.add_bodies(card.solid, self)
		var b := skin.mesh.get_aabb()
		_wide = maxf(b.size.x, b.size.z) * 0.5

	func _look() -> void:
		pass


class SomeGlass extends Thing:
	func _dress() -> void:
		card = {mass = 0.25, sound = "clay", solid = [{wall = [[0.020, 0.004], [0.026, 0.018], [0.020, 0.045], [0.027, 0.095]], thick = 0.002, floor = 0.006}], grips = [{rim = 0.029, y = 0.07}]}
		super()

	func _look() -> void:
		skin.mesh = Things.turned([[0.0, 0.004], [0.022, 0.0], [0.029, 0.018], [0.022, 0.045], [0.029, 0.095], [0.027, 0.095], [0.020, 0.045], [0.026, 0.018], [0.0, 0.006]], Color(0.55, 0.20, 0.06, 1.0))
		skin.name = "glass"
		var s := MeshInstance3D.new()
		s.name = "saucer"
		s.mesh = Things.turned([[0.0, -0.005], [0.030, -0.005], [0.052, 0.009], [0.050, 0.010], [0.029, -0.001], [0.0, -0.001]], Color(0.85, 0.82, 0.74))
		add_child(s)
		var p := MeshInstance3D.new()
		p.name = "spoon"
		p.mesh = Things.stick(0.105, 0.0025, 0.008, Color(0.75, 0.70, 0.62))
		p.transform = Transform3D(Basis(Vector3.UP, 1.1) * Basis(Vector3.RIGHT, 0.10), Vector3(0.040, 0.008, 0.010))
		add_child(p)


class SomeTray extends Thing:
	func _dress() -> void:
		card = {mass = 0.8, sound = "copper", solid = [{can = 0.0, to_y = 0.012, r = 0.19}], tray = Vector3(0.18, 0.012, 0.18), grips = [{edge = Vector2(0.19, 0.19), y = 0.010}], two = true}
		super()

	func _look() -> void:
		skin.mesh = Things.turned([[0.0, 0.0], [0.19, 0.0], [0.20, 0.018], [0.19, 0.018], [0.18, 0.012], [0.0, 0.012]], Color(0.60, 0.36, 0.20))


class SomePlate extends Thing:
	func _dress() -> void:
		card = {mass = 0.5, sound = "clay", solid = [{can = 0.0, to_y = 0.020, r = 0.11}], grips = [{rim = 0.11, y = 0.015}], eaten = {how = "scoop", high = 0.030, wide = 0.110, lump = Color(0.88, 0.84, 0.72)}}
		super()

	func _look() -> void:
		skin.mesh = Things.turned([[0.0, 0.0], [0.06, 0.0], [0.115, 0.018], [0.112, 0.021], [0.06, 0.006], [0.0, 0.006]], Color(0.50, 0.33, 0.24))
		var heap := MeshInstance3D.new()
		heap.name = "heap"
		heap.mesh = Things.turned([[0.080, 0.010], [0.060, 0.030], [0.030, 0.046], [0.0, 0.050]], Color(0.88, 0.84, 0.72))
		skin.add_child(heap)

	func eaten_to(share: float) -> void:
		var h: Node3D = skin.get_node("heap")
		h.scale = Vector3.ONE * maxf(0.001, pow(1.0 - share, 0.4))


## a real plate for whatever another part puts on it: empty from the start
class SomeFlatPlate extends Thing:
	func _dress() -> void:
		card = {mass = 0.5, sound = "clay", solid = [{wall = [[0.060, 0.004], [0.115, 0.020]], thick = 0.006, floor = 0.006}], grips = [{rim = 0.11, y = 0.015}], eaten = {how = "scoop", high = 0.030, wide = 0.110}}
		super()

	func _look() -> void:
		skin.mesh = Things.turned([[0.0, 0.0], [0.06, 0.0], [0.115, 0.018], [0.112, 0.021], [0.06, 0.006], [0.0, 0.006]], Color(0.50, 0.33, 0.24))


class SomeSkewer extends Thing:
	func _dress() -> void:
		card = {mass = 0.2, sound = "soft", solid = [{box = Vector3(0, 0.012, 0), half = Vector3(0.015, 0.012, 0.12)}], grips = [{bar = Vector3(0, 0.012, 0.05), to = Vector3(0, 0.012, 0.0), r = 0.012, back = Vector3(0, 1, 0), diag = 0.0}], eaten = {how = "bite"}}
		super()

	func _look() -> void:
		skin.mesh = Things.stick(0.24, 0.017, 0.017, Color(0.36, 0.20, 0.11))


## a long piece that is eaten from one end, stands in for a kebab
class SomeLongOne extends Thing:
	var least := 0.0

	func _dress() -> void:
		card = {mass = 0.1, sound = "soft", solid = [{box = Vector3(0, 0.012, 0), half = Vector3(0.012, 0.012, 0.07)}], grips = [{bar = Vector3(0, 0.012, 0.03), to = Vector3(0, 0.012, 0.0), r = 0.012, back = Vector3(0, 1, 0), diag = 0.0}], eaten = {how = "bite"}}
		super()

	func _look() -> void:
		skin.mesh = Things.stick(0.14, 0.012, 0.012, Color(0.36, 0.20, 0.11))

	func eaten_to(share: float) -> void:
		least = share
		skin.scale.z = maxf(0.001, 1.0 - share)


## stands in for game/evening/: every traveler lays a slip at its own place, and is judged as told
class SomeTill extends Node3D:
	var says := {face = "pleased", eats = "all", coins = 4, line = ""}
	var on := true
	var slips := {}                          # the notebook looks into it
	var laid: Array[int] = []
	var paid: Array[int] = []
	var asked := 0
	var _papers := {}

	func _init() -> void:
		name = "Evening"

	func pack() -> Dictionary:
		return {}

	func meant_for(_n: int, _it: Item) -> bool:
		return true

	func judge(_n: int, _it: Item) -> Dictionary:
		asked += 1
		return says

	func other_spot(_n: int, _fits: Callable) -> float:
		return INF

	func slip_place(n: int) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, 0.12 * sin(n * 2.0)), Vector3(-0.75 + 0.35 * (n % 5), 1.001, 0.62))

	func paper_of(n: int) -> MeshInstance3D:
		if not _papers.has(n):
			var m := MeshInstance3D.new()
			m.mesh = Things.sheet(0.15, 0.11, Color(0.80, 0.72, 0.55))
			add_child(m)
			_papers[n] = m
		return _papers[n]

	func lay_slip(n: int) -> void:
		laid.append(n)
		paper_of(n).global_transform = slip_place(n)

	func coins_place(n: int) -> Vector3:
		return slip_place(n) * Vector3(0.12, 0.0, 0.0)

	func coins_in(_n: int) -> int:
		return says.coins

	var size := Vector3(0.66, 0.80, 0.46)
	var _bundles := {}
	var down: Array[String] = []

	func bundle(gift: String) -> Node3D:
		if not _bundles.has(gift):
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = size
			m.mesh = b
			m.position.y = size.y * 0.5
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color(0.34, 0.27, 0.19)
			m.material_override = paint
			var n := Node3D.new()
			n.add_child(m)
			n.visible = false
			add_child(n)
			_bundles[gift] = n
		return _bundles[gift]

	func bundle_place(_gift: String) -> Transform3D:
		var p := Vector2(-2.5, 8.7)
		return Transform3D(Basis(Vector3.UP, 0.3), Vector3(p.x, Clearing.high(p), p.y))

	func lay_bundle(gift: String) -> void:
		down.append(gift)
		_bundles[gift].global_transform = bundle_place(gift)

	func lay_coins(n: int) -> void:
		paid.append(n)
		for i: int in says.coins:
			var m := MeshInstance3D.new()
			m.mesh = Things.turned([[0.0, 0.0], [0.010, 0.0], [0.010, 0.002], [0.0, 0.002]], Color(0.75, 0.52, 0.22))
			add_child(m)
			m.global_position = coins_place(n) + Vector3(0.012 * cos(i * 2.4), 0.0021 * i, 0.012 * sin(i * 2.4))


static func add(k: Kitchen, kind: String, at: Vector3) -> Item:
	var it: Item = {glass = SomeGlass, tray = SomeTray, plate = SomePlate, dish = SomeFlatPlate, skewer = SomeSkewer, long_one = SomeLongOne, big_tray = SomeBigTray}[kind].new()
	it.setup(kind, k.new_id(), Transform3D(Basis(), at), k)
	k.add_item(it)
	return it


## rice or dolma in a bowl or on a flat plate, stands in for game/dolma/: not things of their own, only this part knows of them
class SomeRolls extends Node:
	var on := {}                             # a thing's number -> how many
	var least := {}
	var fetched := 0

	func eats(thing: Item) -> Dictionary:
		if on.get(thing.id, 0) == 0:
			return {}
		return {what = "dolma", how = "pot", heat = 60.0, bites = [Morsel.new().bite("carrot", 30.0 * on[thing.id], 3.0, 0.0)]}

	func eaten_from(thing: Item, share: float) -> void:
		if on.has(thing.id):
			least[thing.id] = share
			if share > 0.99:
				on[thing.id] = 0
		for o in thing.cargo:
			if o is SomeLongOne:
				o.eaten_to(share)

	func handful(thing: Item) -> Node3D:
		if not on.has(thing.id):
			return null
		fetched += 1
		var m := MeshInstance3D.new()
		m.mesh = Things.stick(0.06, 0.010, 0.010, Color(0.22, 0.26, 0.12))
		return m


## a fish for all of them on one tray, and a low table, stand in for game/seafood/
class SomeBigTray extends Thing:
	func _dress() -> void:
		card = {mass = 1.2, sound = "soft", solid = [{can = 0.0, to_y = 0.012, r = 0.24}], grips = [{edge = Vector2(0.24, 0.24), y = 0.010}], two = true, eaten = {how = "share"}}
		super()

	func _look() -> void:
		skin.mesh = Things.turned([[0.0, 0.0], [0.24, 0.0], [0.25, 0.018], [0.24, 0.018], [0.23, 0.012], [0.0, 0.012]], Color(0.40, 0.22, 0.12))


class SomeCarp extends Node3D:
	const EACH := 0.030                  # a handful of the whole
	var gone := 0

	func left() -> float:
		return maxf(0.0, 1.0 - gone * EACH)

	func next_bite(from: Vector3) -> Vector2:
		if left() < 0.01:
			return Vector2(-1, -1)
		var p := global_transform.affine_inverse() * from
		return Vector2(p.x, p.z).limit_length(0.12)

	func flat_spot(p: Vector2) -> Vector3:
		return Vector3(p.x, 0.03, p.y)

	func flake_colour(_p: Vector2) -> Color:
		return Color(0.86, 0.78, 0.62)


class SomeFishery extends Node:
	var on := {}                             # a tray's number -> SomeCarp
	var raw := 0.0
	var bites := []

	func fish_on(tray: Item) -> Node3D:
		return on.get(tray.id)

	func bite(food: SomeCarp, place: Vector2, wide: float) -> void:
		food.gone += 1
		bites.append([place, wide])

	func eats(thing: Item) -> Dictionary:
		if not on.has(thing.id):
			return {}
		var m := Morsel.new()
		m.done = 1.0 - raw
		m.brown = 0.4
		return {what = "carp", how = "fireside", heat = 60.0, bites = [m.bite("carp", 900.0 * on[thing.id].left(), 3.0, 0.0)]}

	func lay(tray: Item) -> SomeCarp:
		var c := SomeCarp.new()
		c.position.y = 0.012
		tray.add_child(c)
		on[tray.id] = c
		return c


## the real one: a grilled carp on the big tray of game/seafood/
static func grilled(k: Kitchen, done := 1.0, brown := 0.5) -> void:
	var tray: Item = k.items.filter(func(it: Item) -> bool: return it.kind == "fish_tray")[0]
	var it: Variant = k.make("carp_open", k.new_id(), tray.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0.03, 0)))
	it.pressed = 1.0
	for i: int in it.done.size():
		it.done[i] = done
		it.brown[0][i] = brown * (0.75 + 0.5 * fposmod(i * 0.618, 1.0))
		it.brown[1][i] = 0.5
		it.wet[0][i] = 0.1
	it.changed = true
	Morsels.at(k).tell(it, {done = done, brown = 0.5, how = "fireside"})


static func low_table(k: Kitchen) -> Table:
	var t := Table.new()
	t.spot = "low"
	t.at = Vector2(2.12, 3.62)
	t.half = Vector2(0.64, 0.25)
	t.turn = deg_to_rad(78.5)
	t.top = 0.62
	k.add_child(t)
	k.tables.append(t)
	return t


## the camp fire of game/fire/, as long as that isn't here
class SomeLowFire extends Node:
	var camp := {flame = 1.0}
	var gifts := []

	func gift(from: Vector3) -> void:
		gifts.append(from)
