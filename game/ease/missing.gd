class_name Missing
## Where is the cleaver? Look at the empty place of a tool, and the small word under the dot says what belongs there and who has it or where it
## lies, with a sign on it in the picture or at its edge. hud.gd writes the word, signs.gd draws the sign.
## Of several that are the same, such as the kitchen knives, none is missed as long as another one lies in that rest.

const TOOLS := ["cleaver", "long_knife", "knife", "ladle", "bigladle", "tasting_spoon", "mixing_spoon", "sauce_spoon", "sack_scoop", "scoop", "flour_scoop", "turner", "pan_turner", "smasher",
	"pin", "peel", "tannour_hook", "tannour_cushion", "rake", "fan", "stone_pestle", "noodle_sticks", "fire_iron", "fire_iron_short", "roast_hook", "axe", "saw", "long_saw", "rod",
	"lid", "board", "bucket", "jug", "salt_cellar", "herb_brush", "falafel_mould", "carry_tray", "trug", "oven_door"]
const NEAR := 0.085              # so close to the middle of its place one has to look, metres
const AWAY := 0.35               # only moved a little it isn't missed
const REACH := 3.2               # nobody looks for a tool's place from the other end of the camp

static var now: Item             # what you look for right now, or null. Main asks look() in every picture


## {} or {word, more, cook}: what belongs to where the dot is, where it is, and who has it
static func look(f: FlatHands) -> Dictionary:
	now = null
	if f == null or f._hit and not is_instance_valid(f._hit.collider):      # what the dot was on has just been taken away
		return {}
	if f.state != FlatHands.FREE or f.over or f._job and not f._job.get("seeks") or f.job != "" or f._touched:
		return {}
	var k := f.cook.kitchen
	var rest := k.get_node_or_null("Tools") as ToolRest
	var it: Item = in_rest(rest, f._hit) if rest and f._hit and rest.is_wood(f._hit.collider) else _bare(f)
	if it == null:
		return {}
	now = it
	if it.holders:
		var c := it.holders[0].cook
		return {word = Names.of(it), more = "%s has it" % c.title, cook = c}
	var more := "Over there"
	if it.inside:
		more = "In the " + Names.of(it.inside).to_lower() if Names.of(it.inside) else more
	elif it.carrier:
		more = "It travels"
	elif Item.near_ground(it.global_position, 0.12):
		more = "On the ground"
	return {word = Names.of(it), more = more, cook = null}


## the tool of the notch under the dot, if that is empty and no other of the same lies in this rest
static func in_rest(rest: ToolRest, hit: Dictionary) -> Item:
	var k := rest.kitchen
	var back: Transform3D = hit.collider.global_transform.affine_inverse()
	var x: float = (back * (hit.position as Vector3)).x
	var best: Item = null
	var near := 0.03
	for kind: String in ToolRest._kinds():
		for it: Item in k.of(kind):
			if not ToolRest.belongs(it):
				continue
			var q := back * ToolRest.home_of(it).origin
			if absf(q.x) < ToolRest.WIDE * 0.5 and absf(q.z) < 0.3 and absf(q.x - x) < near:
				near = absf(q.x - x)
				best = it
	if best == null or best.shelved or _gone_a_little(best, ToolRest.home_of(best)):
		return null
	for o: Item in k.of(best.kind):
		if o.shelved and ToolRest.belongs(o) and hit.collider.global_position.distance_to(o.global_position) < 0.4:
			return null
	return best


## a tool that has no notch: the place where it always lies or hangs
static func _bare(f: FlatHands) -> Item:
	var c := f.cook
	var a := c.camera.project_ray_origin(f.at)
	var n := c.camera.project_ray_normal(f.at)
	var far := minf(REACH, a.distance_to(f._hit.position) + 0.12) if f._hit else REACH
	var best: Item = null
	var near := NEAR
	for kind: String in TOOLS:
		for it: Item in c.kitchen.of(kind):
			if it.shelved or ToolRest.belongs(it) or it.id >= 7000 and it.id < 35000:      # made while you play: it has no place
				continue
			var along := (it.home.origin - a).dot(n)
			if along < 0.2 or along > far:
				continue
			var off := it.home.origin.distance_to(a + n * along)
			if off < near and not _gone_a_little(it, it.home):
				near = off
				best = it
	return best


static func _gone_a_little(it: Item, home: Transform3D) -> bool:
	return it.homes_by > Time.get_ticks_msec() or it.holders.any(func(h: Hand) -> bool: return h.cook.local) or not it.holders and it.global_position.distance_to(home.origin) < AWAY
