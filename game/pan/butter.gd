class_name ButterLump
extends Item
## A spoonful of clarified butter, dihn hurr. On hot iron it glides on its own film, gets small and runs out into the pan;
## in a hot pot it melts into the soup. It is real fat then, like oil: the host says how much of it, everybody hears it.

const GRAMS := 16.0
const STEP := 1.6                # so many grams run out of it at once: often enough to look even, seldom enough to send
const SECS := 9.0                # as long it takes on a pan that is hot enough to fry
const LAST := 0.05               # and the last bit of it is gone all at once

var left := 1.0
var warm := 0.0
var _ran := 0.0                  # grams that are melted and not yet in the vessel


func _dress() -> void:
	super._dress()
	var m := ShaderMaterial.new()
	m.shader = preload("res://pan/butter.gdshader")
	m.set_shader_parameter("paint", load("res://pan/pan.png"))
	m.set_shader_parameter("seed", fposmod(id * 2.4, TAU))
	m.set_meta("plain", true)
	skin.material_override = m


## how big it is now, in all directions alike
func size() -> float:
	return pow(clampf(left, 0.02, 1.0), 0.40)


func in_pan_box() -> Array:
	var s := size()
	return [Vector3(0.0185, 0.0088, 0.0145) * s, Transform3D(Basis(), Vector3(0, 0.0088 * s, 0))]


## how fast it melts where it lies, parts of itself a second
func _rate() -> float:
	if inside == null or not holders.is_empty():
		return 0.0
	var f := kitchen.get_node_or_null("Frying") as Frying
	if f and f.irons.has(inside.id):
		return smoothstep(0.07, 0.42, f.irons[inside.id].heat) / SECS
	var soups := kitchen.get_node_or_null("Liquids") as Liquids
	if soups and soups.brews.has(inside.id) and soups.brews[inside.id].amount() > 5.0:
		return smoothstep(32.0, 85.0, soups.brews[inside.id].heat) / SECS
	return 0.0


func _physics_process(dt: float) -> void:
	super(dt)
	if shelved or inside == null and warm <= 0.0:
		return
	var fast := _rate()
	warm = move_toward(warm, smoothstep(0.0, 0.5 / SECS, fast), dt * 0.8)
	if fast > 0.0:
		var less := minf(left, fast * dt)
		left -= less
		_ran += less * GRAMS
		mass = maxf(0.001, left * GRAMS * 0.001)
	skin.scale = Vector3.ONE * size()
	skin.material_override.set_shader_parameter("left", left)
	skin.material_override.set_shader_parameter("warm", warm)
	if not kitchen.host() or inside == null:
		left = maxf(left, LAST * 0.5)                         # the host says when it is gone
		return
	var done := left < LAST
	if _ran > STEP or done:
		var soups := kitchen.get_node_or_null("Liquids") as Liquids
		if soups:
			soups.fill(inside, {dihn = _ran + (left * GRAMS if done else 0.0)}, soups.brews[inside.id].heat if soups.brews.has(inside.id) and soups.brews[inside.id].amount() > 1.0 else 90.0)
		_ran = 0.0
		if done:
			kitchen.vanish(self, true)


func pack() -> PackedByteArray:
	return var_to_bytes(left)


func unpack(data: PackedByteArray) -> void:
	var w: Variant = bytes_to_var(data)
	if w is float:
		left = clampf(w, 0.0, 1.0)
		skin.scale = Vector3.ONE * size()
		skin.material_override.set_shader_parameter("left", left)
