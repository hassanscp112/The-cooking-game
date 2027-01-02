class_name Fritters
## Batter that falls into something hot and deep doesn't mix with it: from a spoon it becomes one lump, from a bowl many of them, and they swim. In oil they
## fry golden (fritters, pakora, doughnut balls), in boiling water they are soft dumplings. What counts as batter, Batter says. Lumps are Curds, like
## those of a scrambled egg. The host works it out, everybody sees the same.

const ONE := 16.0                # millilitres of a lump
const MOST := 14                 # so many of them at once
const IN_WATER := 0.30           # a batter that is to hold in water has at least this much flour in it by weight. Thinner, it thickens the soup
const HOT_OIL := 0.34            # so hot the iron under the oil has to be, see Morsels.iron_of()
const WAITS := 0.35              # seconds without a new drop: then that was all of it

var l: Liquids
var _came := {}                  # number of a vessel -> [what of batter fell in there, seconds since, where]


func _init(of: Liquids) -> void:
	l = of


## something was poured or ladled in there
func came(to: int, what: Dictionary) -> void:
	var v := l.kitchen.thing(to)
	if v == null or v.card.has("pool") or v.card.has("dips"):
		return
	var b: Brew = l.brews[to]
	if b.amount() < 60.0 or not _hot(v, b):
		return
	var some := Batter.of(what, true)
	if some.is_empty() or not OneDish.in_oil(b) and Batter.dry(Batter.told(some)) < IN_WATER:
		return
	if not _came.has(to):
		_came[to] = [{}, 0.0, Vector3.INF]
	l.out_of(v, some)                                        # before anything else can happen to it in there
	Flavour.add(_came[to][0], some)
	_came[to][1] = 0.0
	_came[to][2] = l.fell_at().get(to, v.global_position)


func _hot(v: Item, b: Brew) -> bool:
	if OneDish.in_oil(b):
		var all := Morsels.at(l.kitchen)
		return all != null and all.iron_of(v) > HOT_OIL
	return b.heat > 88.0


func step(dt: float) -> void:
	for id: int in _came.keys():
		var w: Array = _came[id]
		var v := l.kitchen.thing(id)
		if v == null or not l.brews.has(id):
			_came.erase(id)
			continue
		w[1] += dt
		var ml := Brew.amount_of(w[0])
		if w[1] < WAITS and ml < ONE * 1.5:
			continue
		if ml > 1.5:
			_lumps(v, w[0], w[2])
		else:                                                # a last drop
			l.fill(v, {"%flour": Batter.flour_in(w[0])}, l.brews[id].heat)
		_came.erase(id)


func _lumps(v: Item, what: Dictionary, at: Vector3) -> void:
	var b: Brew = l.brews[v.id]
	var got := Batter.told(what)
	var n := clampi(roundi(Batter.room(got) / ONE), 1, MOST)
	var ids := PackedInt32Array()
	var places := PackedVector3Array()
	var r := v.round_part() * 0.75
	var mid := v.global_position
	var high := Hollow.of(v).level(b.amount(), 0.0) + mid.y
	for i in n:
		var id := l.kitchen.new_id() if i == 0 else ids[-1] + 1
		while l.kitchen.by_id.has(id):
			id += 1
		ids.append(id)
		var p := Vector2(at.x - mid.x, at.z - mid.z) + Vector2.from_angle(i * 2.4) * 0.018 * sqrt(float(i))
		p = p.limit_length(r)
		places.append(Vector3(mid.x + p.x, high + 0.012, mid.z + p.y))
	l._lumps_now(v.id, ids, places, got)
	if l.kitchen.linked() and l.multiplayer.get_peers():
		l._hear_lumps.rpc(v.id, ids, places, got)


## for everybody: here they are
static func make(kitchen: Kitchen, ids: PackedInt32Array, places: PackedVector3Array, got: Dictionary) -> void:
	var all := Morsels.at(kitchen)
	for i in ids.size():
		if kitchen.thing(ids[i]):
			continue
		var c := kitchen.make("curd", ids[i], Transform3D(Basis.from_euler(Vector3(0.0, i * 1.7, 0.0)), places[i])) as Curd
		c.set_boss(1)
		c.yellow = 0.7
		c.out_of(got, 1.0 / ids.size())
		if all and kitchen.host():
			all.tell(c, {mix = c.mix(), how = "pan"})
			var tastes := {}
			var wet := {}
			for k: String in got.with:
				if k.begins_with("~"):
					tastes[k.substr(1)] = float(got.with[k]) / ids.size()
				else:
					wet[k] = float(got.with[k]) / ids.size()
			all.season(c, tastes)
			all.soak(c, wet)
