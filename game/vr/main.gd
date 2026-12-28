class_name VrMain
extends Main
## The first small VR test: the cart in the evening, two real hands, cutting, stirring and pouring. No menu, no guests, no friends, and nothing is saved.
## The flat game knows nothing of this folder. It is started by vr/vr.tscn, which the "Windows VR" build opens first.

const HOUR := 18.2                       # the lanterns are just being lit

var source: VrSource
var me: VrCook


func _init() -> void:
	Vulkan.mix_as_before()
	kitchen.free()
	kitchen = VrKitchen.new()


func _ready() -> void:
	(kitchen as VrKitchen).source = source
	lively = false
	super()
	Settings.now.hush = false                                 # with a headset on, another window is often in front
	if source is Glasses:                                     # its picture has two layers, one for each eye: a window can't show that
		view.texture = null
		view.hide()
	Net.search(false)


## without opening the kitchen to anybody
func start() -> void:
	Net.search(false)
	kitchen.add_cook(1, 0, Net.my_name())
	me = kitchen.my_cook()
	var day: Day = kitchen.get_node("Day")
	day.running = false
	day.set_to(HOUR, 1)
	_sit_down()
	var cuts := kitchen.get_node("Cuts")
	cuts.bites.connect(_felt.bind(0.35, 0.02).unbind(1))
	cuts.through.connect(_felt.bind(0.75, 0.04).unbind(2))
	kitchen.stirred.connect(_stirs)


## the hand with the knife feels it
func _felt(strong: float, secs: float) -> void:
	for h in me.hands:
		if h.held and h.held.kind in kitchen.get_node("Cuts").BLADES:
			source.buzz(h.number, strong, secs)


var _hum := 0.0

func _stirs(_v: Item, ladle: Item, turn: float) -> void:
	_hum -= get_physics_process_delta_time()
	if _hum <= 0.0 and absf(turn) > 1.0 and ladle.holders:
		_hum = 0.05
		source.buzz(ladle.holders[0].number, clampf(absf(turn) * 0.018, 0.03, 0.16), 0.03)


func _capture() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(_e: InputEvent) -> void:
	pass
