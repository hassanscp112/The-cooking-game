class_name Crusting
extends RefCounted
## How far a piece of bread is baked. Its skin has 40 places, 8 round it and 5 along it, each as brown as the heat made it there; its middle has one number.
## The leaven lifts it while the middle is still soft: a cut skin lets it rise further than a whole one.

const AROUND := 8                # 0 looks to its side, 2 up, 4 to the other side, 6 down
const ALONG := 5
const FROM := 0.18               # less heat than this does nothing
const SETS := 0.085              # a second at full heat: dough gets a skin
const THROUGH := 0.115           # and a bun is baked through, 5.5 cm high
const PACE := 2.0                # bread browns so much faster than what lies in a pan: hot air is all around it
const EVEN := 0.75               # and its crust leads some of the heat on
const COLOURS := 0.30            # in a middling heat it colours about as fast as it bakes: golden when it is done, burnt after twice the time
const KIND := 0.58               # see kinder()
const THICK := 0.055
const FIRM := 0.55               # its middle is so far: it won't change its shape any more, and a knife goes through it
const DONE := 0.92               # less than this and there is dough in it
const MOST := 1.6                # baked so far its middle is dry

var brown := PackedFloat32Array()
var wet := PackedFloat32Array()
var skin := 0.0                  # 0 dough .. 1 crust
var heart := 0.0                 # its middle: 0 dough .. 1 bread .. MOST
var rise := 0.0                  # how far the oven has blown it up
var hot := 0.0                   # how much heat it gets just now


func _init() -> void:
	brown.resize(AROUND * ALONG)
	wet.resize(AROUND * ALONG)
	wet.fill(0.75)                                           # its skin has to dry before it browns


## Bread is good for a while: once it is brown it goes on slowly, so there is time to look after something else. The same for flat bread and for
## bread on a stick. Gives back the heat that still counts there
static func kinder(heat: float, brown_: float) -> float:
	return heat if heat <= Browning.STARTS or brown_ < 0.40 else Browning.STARTS + (heat - Browning.STARTS) * lerpf(1.0, KIND, smoothstep(0.40, 0.66, brown_))


## nothing has happened to it yet
func raw() -> bool:
	return skin < 0.06


## Everybody works this out alike, and now and then the host says how it is. `sweet`: sugar in it, it browns sooner. `steam`: 0 to 1, it keeps
## the skin soft for longer. Gives back whether it looks different now
func step(kitchen: Kitchen, at: Transform3D, form: LoafForm, dt: float, sweet := 0.0, steam := 0.0) -> bool:
	hot = 0.0
	var mid := at * Vector3(0, form.half.y, 0)
	var some := Heat.at(kitchen, mid)
	if some < FROM:
		return false
	var ends := PackedFloat32Array()
	var mean := 0.0
	for j in ALONG:
		ends.append(Heat.at(kitchen, at * Vector3(form.long * (j / (ALONG - 1.0) - 0.5) * 0.9, form.half.y, 0)))
		mean += ends[j] / ALONG
	var heats := PackedFloat32Array()
	heats.resize(brown.size())
	var sum := 0.0
	for i in AROUND:
		var a := TAU * i / AROUND
		var h := Heat.at(kitchen, at * form.skin(0.0, a), at.basis * form.way(0.0, a))
		sum += h / AROUND
		for j in ALONG:
			heats[j * AROUND + i] = h * ends[j] / maxf(mean, 0.01) * (1.0 + 0.09 * sin(i * 2.4 + j * 1.9)) * 1.16
	var gentle := maxf(0.0, (0.3 + 0.7 * pow(COLOURS * maxf(sum - 0.1, 0.0), 0.667)) * smoothstep(0.18, 0.28, sum) - sum * 1.16)
	for i in heats.size():
		heats[i] = kinder(clampf(lerpf(heats[i], sum * 1.16, EVEN) + gentle, 0.0, 1.0), brown[i])
	hot = sum
	skin = minf(1.0, skin + SETS * maxf(hot - 0.1, 0.0) * dt * (1.0 - 0.45 * steam))
	heart = minf(MOST, heart + THROUGH * maxf(hot - 0.1, 0.0) * dt * clampf(pow(THICK / (2.0 * form.half.y), 1.35), 0.35, 2.6))
	var sugar := PackedFloat32Array()
	if sweet > 0.01:
		sugar.resize(brown.size())
		sugar.fill(sweet)
	Browning.step(brown, wet, heats, dt * PACE * clampf(pow(THICK / (2.0 * form.half.y), 0.6), 0.6, 1.4), sugar)      # a big one takes longer to get hot
	rise = smoothstep(0.02, 0.50, heart)
	return true


## how brown on the whole, and how much of it is burnt
func sum_up() -> Vector2:
	var b := 0.0
	var c := 0.0
	for x in brown:
		b += x
		c += smoothstep(Browning.DARK, Browning.COAL, x)
	return Vector2(b, c) / brown.size()


func show(m: ShaderMaterial) -> void:
	m.set_shader_parameter("crusts", brown.duplicate())      # a copy: the same array again would count as nothing new
	m.set_shader_parameter("baked", skin)
	m.set_shader_parameter("inner", heart)


func pack() -> Array:
	return [brown, wet, skin, heart, rise]


func unpack(a: Variant) -> bool:
	if not a is Array or a.size() != 5 or not a[0] is PackedFloat32Array or a[0].size() != brown.size() or not a[1] is PackedFloat32Array or a[1].size() != wet.size():
		return false
	for i in range(2, 5):
		if not a[i] is float or not is_finite(a[i]):
			return false
	brown = a[0]
	wet = a[1]
	skin = clampf(a[2], 0.0, 1.0)
	heart = clampf(a[3], 0.0, MOST)
	rise = clampf(a[4], 0.0, 1.0)
	return true
