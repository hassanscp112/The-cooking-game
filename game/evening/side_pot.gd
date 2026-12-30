class_name SidePot
extends Node3D
## The pot over the campfire is there for everybody: whatever the cooks have made in it, each traveler takes a cup of it besides its own order,
## without anybody serving it. Is it good, it lays some coins more on the counter; is it not, it pays nothing for it and tips it into the
## fire, and the steam over the pot draws what was wrong. Its own order is never paid less because of that.
##
## The host watches the pot, says who goes, tastes for them and takes out what they drink. How they do it is travelers/cup.gd.
## Nobody touches it while a cook is still at it, while something in it is raw, or when there is only water in it.

const PLACES := [234.0, 112.0]                               # where one stands to dip, degrees round the fire: beside the poles, so that the cooks see its face,
const BEHIND := 186.0                                        # and there when fish roast in the second place
const ASKS := 0.4                                            # seconds
const CLOSE := 0.42                                          # what a cook holds so near to the pot is meant for it
const LASTS := 3.4                                           # the pictures in the steam
const FAR := 1.0                                             # who is so far from its place has left it for the next one

var kitchen: Kitchen
var evening: Evening
var at := [0, 0]                                             # who has these two places,
var stands := [PLACES[0], PLACES[1]]                         # and where they are. The host's, like all the rest
var had := {}                                                # traveler -> the state of the soup it didn't like, or LIKED
var state := 0                                               # goes up whenever a cook has changed something
var _calm := 0.0                                             # seconds since then
var _was := [0.0, 0, 0.0, 0.0]                               # millilitres, pieces, salt, and all other tastes
var _on_way := {}                                            # traveler -> true until it has tasted
var _dish := {}                                              # for whoever goes next
var _ask := 0.0
var _shown := -1                                             # for this state of the soup there was a heart already
var _fog: MeshInstance3D
var _t := INF
var _drew := 0

const LIKED := -1
const NOT_YET := -2


func _process(dt: float) -> void:
	_steam(dt)
	if not kitchen.host() or not evening.on:
		return
	_calm += dt
	_ask -= dt
	if _ask > 0.0:
		return
	_ask = ASKS
	var pot := the_pot()
	var g := evening.guests()
	if pot == null or g == null:
		return
	_watch(pot)
	for i in 2:
		if at[i] and _is_done(g.who.get(at[i]), i):
			at[i] = 0
	for n: int in _on_way.keys():                            # something came in between, before it had any
		if not g.who.has(n) or g.who[n].state != "helping":
			_on_way.erase(n)
	for n: int in had.keys():
		if not g.who.has(n):
			had.erase(n)
	if _calm < Worth.SIDE_REST or 0 not in at or evening.dark:
		return
	var n := _next(g)
	if n == 0:
		return
	_dish = Dish.of(kitchen, pot)
	if not fit(_dish) or not _may_have(n, _dish):
		return
	var i := at.find(0)
	at[i] = n
	stands[i] = PLACES[i] if i == 0 or not kitchen.has_node("Seafood") else BEHIND
	_on_way[n] = true
	evening._all(_goes, [n, stands[i]])


## the one that hangs over the fire. A cart without it has no side dish
func the_pot() -> Item:
	if Clearing.FIRE.z < 0.0:                                # it hangs behind the counter: only the cooks go there (Hassan, 2026-12-27)
		return null
	var there := kitchen.get_node_or_null("Tripod")
	return there.pot if there and is_instance_valid(there.pot) else null


## is this something one would dip a cup into? Good or bad is another question
static func fit(d: Dictionary) -> bool:
	return not d.is_empty() and Meal.real(d) and d.grams >= Worth.SIDE_LEAST and d.bad != "raw" and d.raw <= Worth.RAW and d.heat >= Worth.COLD


## Has a cook done something to it? Travelers only ever take from it, and the fire only makes it less
func _watch(pot: Item) -> void:
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups == null or not soups.brews.has(pot.id):
		return
	var b: Brew = soups.brews[pot.id]
	var tastes := 0.0
	for k: String in b.melted:
		tastes += float(b.melted[k])
	var now := [b.amount(), b.pieces() + soups.bits.of_things(pot.id).size(), float(b.melted.get("~salt", 0.0)), tastes]
	var hands := false
	for it in kitchen.items:
		if it.holders and Vector2(it.global_position.x - pot.global_position.x, it.global_position.z - pot.global_position.z).length() < CLOSE and it.global_position.y > 0.5:
			hands = true
	if now[0] > _was[0] + 12.0 or now[1] > _was[1] or now[2] > _was[2] + 0.15 or hands and now[3] > _was[3] + 0.15:
		state += 1                                           # stirring alone makes no other soup
		_calm = 0.0
	if hands:
		_calm = 0.0
	_was = now


## whoever has waited longest. Not who sleeps, or has its food already or on its way, and children stay on the log
func _next(g: Guests) -> int:
	var best := 0
	var most := -1.0
	for n: int in g.who:
		var t: Traveler = g.who[n]
		if t is Little or t.asleep or t._holding or is_instance_valid(t.cup) or n in at or g._meals.has(n) or g._asked.has(n) or not evening._seen.get(n, {}).get("slip", false):
			continue
		if had.get(n, NOT_YET) in [state, LIKED] or evening.slips.get(n, {}).has("verdict"):
			continue
		var kids := t.here()
		var ready := t.state == "waiting" and t.sitting >= 1.0 and kids.all(func(k: Traveler) -> bool: return k.sitting >= 1.0)
		if not ready and not (t.state == "coming" and t.laid and kids.is_empty() and t.sitting == 0.0):      # on its way from the counter it passes the fire anyway
			continue
		var long := t.waited + (1000.0 if t.state == "coming" else 0.0)
		if long > most:
			most = long
			best = n
	return best


## what it has asked not to have, it doesn't take by itself either
func _may_have(n: int, d: Dictionary) -> bool:
	var want: Dictionary = evening.slips.get(n, {}).get("want", {})
	if want.has("none") and Judge.misses(d, {none = want.none}):
		had[n] = state
		return false
	return true


func _is_done(t: Variant, i: int) -> bool:
	return t == null or t.state != "helping" or not _on_way.has(t.number) and t.spot.distance_to(Cup.place(stands[i])) > FAR


@rpc("authority", "reliable")
func _goes(n: int, degrees: float) -> void:
	var t := evening.traveler(n)
	var pot := the_pot()
	if t and pot:
		Cup.go(t, pot, degrees)


## it says so on every device, and only the host does something about it
func on_helps(what: String, child: int, n: int) -> void:
	if what == "pours":
		var in_ := Clearing.FIRE + Vector3(0, 0.35, 0)
		Sfx.play("hiss", in_, 0.7)
		var soups := kitchen.get_node_or_null("Liquids") as Liquids
		if soups:
			soups.puff(in_ + Vector3(0, 0.15, 0), 0.10, 1.6, 1.8)
	if not kitchen.host() or evening.traveler(n) == null:
		return
	match what:
		"dips":
			_tastes_of(n)
		"tastes":
			_on_way.erase(n)
			_pays(n, evening.traveler(n).pot_said.get("good", false), Worth.SIDE)
		"child":
			for one: Array in evening.traveler(n).pot_said.get("kids", []):
				if one[0] == child:
					_pays(child, one[2], Kids.pays(Worth.SIDE))


## the cup is in the pot: so much less in there, and here is what it will think of it
func _tastes_of(n: int) -> void:
	var pot := the_pot()
	var t := evening.traveler(n)
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if pot == null or t == null or soups == null:
		return
	var d := Dish.of(kitchen, pot)
	if not fit(d):
		evening._all(_said, [n, {face = "", good = false}, PackedStringArray()])
		return
	var v := opinion(d)
	had[n] = LIKED if v.good else state
	if v.good:
		v.kids = t.here().map(func(k: Traveler) -> Array:
			var w := opinion(d, k.kind)
			return [k.number, w.face, w.good])
	soups.drink(pot, Worth.SIDE_CUP * (1.0 + 0.4 * v.get("kids", []).size()) / Hollow.of(pot).room, randf())
	var pictures := PackedStringArray()
	if not v.good:
		pictures = [WRONG[v.why]] if WRONG.has(v.why) else []
	elif _shown != state:                                    # one heart, and then everybody knows
		_shown = state
		pictures = ["hearts" if v.face == "delighted" else "heart"]
	v.erase("why")
	evening._all(_said, [n, v, pictures])


const WRONG := {water = "food", bland = "salt", salty = "sea", salt = "sea", black = "fire", burnt = "fire", smoky = "fire", muddy = "tangle", sour = "lemon", spicy = "chili", sweet = "honey", fatty = "oil", bitter = "leaf"}
## what has simmered over the fire all day may fall to pieces: that is what such a pot is for
const FINE := ["mush"]


## {good, face, why}. The same second question as for every dish, is it delicious? Nobody has asked for anything here, so there is no first one.
## It cools in the cup. Children have their own tastes, grown-ups all have the same here
static func opinion(d: Dictionary, who := "") -> Dictionary:
	var it := d.duplicate()
	it.heat = minf(d.heat, 70.0)
	var v := Judge.judge(it, {}, who)
	if v.why in FINE:
		v = {good = true, why = ""}
	return {good = v.good, why = v.why, face = v.face if not v.good else "delighted" if who or Meal.foods(d).size() >= 3 else "pleased"}


@rpc("authority", "reliable")
func _said(n: int, v: Dictionary, pictures: PackedStringArray) -> void:
	var t := evening.traveler(n)
	if t:
		t.pot_said = v
	if pictures:
		get_tree().create_timer(1.7, true, false, false).timeout.connect(_draw.bind(pictures))      # it has to get to its mouth first


func _pays(n: int, good: bool, coins: int) -> void:
	if evening.slips.has(n):
		evening._all(evening._had_some, [n, coins if good else 0])


# ------------------------------------------------------------ what the steam draws

const DOT := 0.0072                                          # of the way to your eyes: from everywhere it is as big


func _draw(pictures: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _fog == null:
		var q := QuadMesh.new()
		q.size = Tasting.FIELD * 0.01
		var fog := ShaderMaterial.new()
		fog.shader = preload("res://pantry/savour.gdshader")
		fog.set_shader_parameter("sheet", Savour.sheet())
		fog.set_shader_parameter("lines", float(Savour.PICTURES.size()))
		fog.set_shader_parameter("field", Tasting.FIELD)
		var wisp := ShaderMaterial.new()
		wisp.shader = preload("res://pantry/wisp.gdshader")
		wisp.set_shader_parameter("field", Tasting.FIELD)
		_fog = MeshInstance3D.new()
		_fog.mesh = q
		_fog.material_override = fog
		_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var thread := MeshInstance3D.new()
		thread.mesh = q
		thread.material_override = wisp
		thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fog.add_child(thread)
		add_child(_fog)
	_t = 0.0
	_fog.visible = true
	_fog.material_override.set_shader_parameter("which", Vector2(Savour.line(pictures[0]), Savour.line(pictures[1]) if pictures.size() > 1 else -1))


func _steam(dt: float) -> void:
	if _fog == null or not _fog.visible:
		return
	_t += dt
	var pot := the_pot()
	var eye := get_viewport().get_camera_3d()
	if _t > LASTS + 0.4 or pot == null or eye == null:
		_fog.visible = false
		return
	var foot := pot.global_position + ((eye.global_position - pot.global_position) * Vector3(1, 0, 1)).normalized() * 0.30 + Vector3(0, 0.30, 0)      # before the chain
	var dot := clampf(eye.global_position.distance_to(foot) * DOT, 0.006, 0.036)
	var q: QuadMesh = _fog.mesh
	if absf(q.size.x / Tasting.FIELD.x / dot - 1.0) > 0.04:  # the shader looks at nobody's scale
		q.size = Tasting.FIELD * dot
	dot = q.size.x / Tasting.FIELD.x
	_fog.global_position = foot + Vector3(0, Tasting.FIELD.y * dot * 0.5, 0)
	for m: ShaderMaterial in [_fog.material_override, _fog.get_child(0).material_override]:
		m.set_shader_parameter("t", _t)
		m.set_shader_parameter("gone", clampf((_t - LASTS) / 0.4, 0.0, 1.0))
	_fog.material_override.set_shader_parameter("here", smoothstep(0.15, 0.65, _t))


# ------------------------------------------------------------ for a friend who comes late, and for the save

func pack() -> Dictionary:
	var cups := {}
	var g := evening.guests()
	for n: int in g.who if g else {}:
		var t: Traveler = g.who[n]
		if is_instance_valid(t.cup) and t.sitting >= 1.0 and t.state != "helping":
			cups[n] = [t.cup.full, t.cup.colour]
	return {had = had.duplicate(), state = state, cups = cups}


func unpack(w: Dictionary) -> void:
	had = w.get("had", {}).duplicate()
	state = w.get("state", 0)
	at = [0, 0]
	_on_way.clear()
	_calm = 0.0


## when everybody sits where they sat
func hand_out(w: Dictionary) -> void:
	for n: int in w.get("cups", {}):
		var t := evening.traveler(n)
		if t:
			Cup.sits_with(t, w.cups[n][0], w.cups[n][1])
