class_name Skewer
extends Item
## The Iraqi sheesh: one long, wide, flat strip of iron. Zero is where the hand's end begins, the tip looks to -Z.
## On it is minced meat, see Meat, or pieces of any food one behind the other, see Irons.

const LONG := 0.46               # the iron
const FULL := 360.0              # grams of meat it holds
const TIP := 0.425               # so far pieces may go

var meat := Meat.new()
var owed := PackedFloat32Array() # fat that has run together but not dripped yet, for every cooking ring
var pieces := Stowed.new(self)


func _init() -> void:
	owed.resize(Meat.CR)


func _dress() -> void:
	super._dress()
	skin.material_override = Paint.mat(card.paint)
	add_child(meat)


func bare() -> bool:
	return meat.bare() and pieces.empty()


## do pieces of food go on it the way Irons does it? The narrow iron for shrimps has a way of its own
func spears() -> bool:
	return true


## how far along the iron it is taken: the next piece goes on from there
func end() -> float:
	var s := Meat.START if meat.bare() else meat.span().y + 0.012
	for e in pieces.all:
		s += float(e.long)
	return s


func shapes() -> Array:
	var from := 0.0
	var to := 0.0
	var t := Vector2(0.03, 0.03)
	if not meat.bare():
		var s := meat.span()
		from = s.x
		to = s.y
		t = meat.thick((s.x + s.y) * 0.5) * 0.9
	elif not pieces.empty():
		from = Meat.START
		to = end()
	else:
		return card.solid
	return card.solid + [{box = Vector3(0, 0, -(from + to) * 0.5), half = Vector3(t.x, t.y, (to - from) * 0.5)}]


## In its notch or its rack nobody sees its shadow, on glowing coals least of all: that saves a phone two draws for each
func shelve(on: bool) -> void:
	super.shelve(on)
	var shade := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	skin.cast_shadow = shade
	meat.cast_shadow = shade
	for it in pieces.things():
		if it.skin:
			it.skin.cast_shadow = shade


func room() -> float:
	return FULL - meat.grams() if pieces.empty() else 0.0


## in your own hand: exactly there, in the same frame
func follow(dt: float) -> void:
	super.follow(dt)
	pieces.carry(dt, global_transform)


func _process(dt: float) -> void:
	if pieces.all and not (mine() and holders):
		pieces.carry(dt, drawn())


func pack() -> PackedByteArray:
	return var_to_bytes([meat.pack(), pieces.pack()])


func unpack(data: PackedByteArray) -> void:
	if data.size():
		var w: Variant = bytes_to_var(data)
		if w is Array and w.size() == 2:
			meat.unpack(w[0])
			pieces.unpack(w[1])
