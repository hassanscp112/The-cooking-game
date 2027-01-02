class_name Basin
extends Item
## The wide wooden bowl minced meat is worked in. `size` on its card: the same bowl, smaller, such as the burgers' own beside their iron.

const WIDE := 0.122              # how far the meat may reach in it
const BALL := Vector2(0.1992, 0.1855)      # its inside is part of a ball: how high the middle of that is, and how big, see bowl() in tools/art/kebab.py
const MOST := 2600.0             # grams: more would fall over the rim

var mix := Mix.new()
var size := 1.0
var mound: Mound


func _dress() -> void:
	super._dress()
	size = card.get("size", 1.0)
	skin.scale = Vector3.ONE * size
	_wide *= size
	mound = Mound.new(WIDE * size, BALL * size)
	skin.material_override = Paint.mat(card.paint)
	add_child(mound)
	redraw()


func take(g: float) -> Mix:
	var out := mix.take(g)
	mound.scoop(out.volume())
	redraw()
	return out


## All of this falls in. `at`: where, seen from its middle; `heap`: how it lay before, or null
func pour_in(what: Mix, at: Vector2, heap: Mound = null) -> void:
	at = mound.own(at)
	var c: Array = heap.mean() if heap else [what.colour(), what.fine]
	var vol := what.volume()
	for i in 3 if vol > 6e-5 else 1:                         # in a few lumps
		var a := i * 2.1 + at.x * 30.0
		var one := vol / 3.0 if vol > 6e-5 else vol
		mound.drop(at + Vector2(cos(a), sin(a)) * size * (0.035 if vol > 6e-5 else 0.0), one, c[0], c[1])
	var g := mix.grams()
	var was := mix.mixed
	mix.add(what)
	if g > 0.0:                                               # what is new lies beside the rest until somebody mixes it
		mix.mixed = was * g / (g + what.grams() * 3.0)
	mound.dome(0.25)
	redraw()


## so many grams go in
func most() -> float:
	return MOST * size * size * size


## is this place of the world over what lies in it?
func over(p: Vector3) -> bool:
	var q := to_local(p)
	return Vector2(q.x, q.z).length() < 0.118 * size and mix.grams() > 1.0


func pack() -> PackedByteArray:
	return var_to_bytes([mix.pack(), mound.pack()])


func unpack(data: PackedByteArray) -> void:
	if data.size():
		var w: Array = bytes_to_var(data)
		mix = Mix.from(w[0])
		mound.unpack(w[1])
		redraw(0.0)


## a whole new filling, evenly spread. `secs`: so slowly it comes up
func fill_with(what: Mix, secs := 0.0) -> void:
	mix = what
	mound.empty()
	if mix.grams() > 1.0:
		mound.drop(Vector2.ZERO, mix.volume(), mix.colour(), mix.fine)
		for k in 6:
			mound.press(Vector2(cos(k * 2.4), sin(k * 2.4)) * 0.05 * size, Vector2(-sin(k * 2.4), cos(k * 2.4)), 0.5)
	redraw(secs)


func redraw(secs := 0.16) -> void:
	mound.wet = mix.wet() * 0.6
	mound.worked = mix.worked
	mound.redraw(secs)


func _process(_dt: float) -> void:
	if kitchen and mix.grams() > 1.0:
		mound.feel(kitchen)
