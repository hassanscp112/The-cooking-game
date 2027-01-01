class_name CampTripod
extends Tripod
## The travelers' own pot, over the fire between the logs. There is soup in it from the start, and everybody takes a cup of it: evening/side_pot.gd.
## The words of the menu swim in it (ui/title.gd), so what one sees there has to stand here in every game, also on a journey: it can't be bought,
## packed or taken along, and nothing of it is hidden.
## Hassan, 2027-01-01: "the camp one where the logs are have the soup, and the one in the kitchen should be empty so the chef can cook whatever he wants".

const BIG := 39806               # the number of its pot, after the cooks' own: so it is the second one for START in liquid/liquids.gd
const LADLE := 39807
const KEEPS := 0.30              # so much fire this pot gets: it just stirs, hardly anything of it boils away and nothing burns. The travelers see to their fire themselves

var _paints: Array[ShaderMaterial] = []
var _night: Night


func _init() -> void:
	place = Clearing.CAMP
	number = BIG
	turned = Tripod.TURNED + 191.0                           # the wide gap looks to the cart here, too, and from there no pole hides who sits on the logs
	pot.waits_to = Vector3(-1, 0, -0.8)                      # at the right hand of a cook who comes from there


func _ready() -> void:
	for n in kitchen.get_parent().get_children():
		if n is Clearing:
			_night = n.night
	super()
	_fire = _night.camp if _night else null


## one of its own: the other one belongs to the cart
func _ladle() -> void:
	var it := kitchen.make("ladle", LADLE, pot.global_transform)
	it.home = pot.global_transform * pot.leaning(it, pot.waits())
	it.global_transform = it.home
	it.set_meta("stays", true)                               # a cart that was saved before there was this pot knows nothing of it
	var wood: ShaderMaterial = it.skin.material_override.duplicate()
	it.skin.material_override = wood
	_paints = [pot.skin.material_override, wood]
	if _night:
		_night.lit(wood)
	wood.set_shader_parameter("fire_at", position + Vector3(0, 0.30, 0))


func _process(dt: float) -> void:
	super(dt)
	for m in _paints:                                        # this fire burns as well as it can, whatever the cooks' own does
		m.set_shader_parameter("share", _night.share() if _night else 1.0)


func heat_under(v: Item) -> float:
	return KEEPS * 2.0 * Hung.heat(pot.lift) if is_instance_valid(pot) and v == pot else 0.0
