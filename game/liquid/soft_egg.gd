class_name SoftEgg
extends Item
## An egg that was opened into hot soup, and nobody stirred: its white closes round the yolk and it swims, a soft white cloud with a
## golden middle. As long as it is not set (`runs`) the ladle tears it into ribbons, see Stew._eggs().
## How well done it is, Morsels keeps like for any other piece.

const WIDE := 0.037
const YOLK := 0.0165             # half as wide as its yolk
const RINGS := 9
const SIDES := 28

static var _shape: ArrayMesh

var done := 0.0                  # 0 raw .. 1 set, the yolk just soft .. 2 rubber
var _open := 0.0                 # it has only just fallen in: its white is still spreading


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	if _shape == null:
		_shape = _make()
	skin = MeshInstance3D.new()
	skin.mesh = _shape
	var m := ShaderMaterial.new()
	m.shader = preload("res://liquid/soft_egg.gdshader")
	m.set_shader_parameter("seed", float(id % 97))
	m.set_meta("plain", true)
	skin.material_override = m
	add_child(skin)
	_wide = WIDE


func _process(dt: float) -> void:
	if _open < 1.0:
		_open = minf(1.0, _open + dt / 0.9)
		skin.material_override.set_shader_parameter("spread", 1.0 - (1.0 - _open) * (1.0 - _open))
	if done < 0.8 and inside:                                # its white is like glass: you see the soup
		var soups := kitchen.get_node_or_null("Liquids") as Liquids
		if soups and soups.brews.has(inside.id):
			skin.material_override.set_shader_parameter("soup", soups.brews[inside.id].colour())


## still soft enough to be stirred to ribbons
func runs() -> bool:
	return done < 0.75


func set_cooked(much: float) -> void:
	done = much
	skin.material_override.set_shader_parameter("done", much)


func box() -> Array:
	return [Vector3(WIDE, 0.013, WIDE), Basis()]


## its middle, over the top of the soup: the white lies in it, the yolk looks out
func rides() -> float:
	return 0.0045


static func _high(p: Vector2, r: float) -> Vector2:      # over and under
	var a := p.angle()
	var q := p.length() / r
	var folds := 0.0015 * sin(a * 5.0 + q * 4.0) + 0.0008 * sin(a * 8.0 - q * 6.0 + 1.0) + 0.0007 * sin(p.x * 250.0) * cos(p.y * 220.0)
	var white := 0.0068 * (1.0 - pow(q, 2.6)) + folds * smoothstep(0.45, 0.85, q) * (1.0 - 0.5 * q)
	var y := (p - Vector2(0.002, -0.0015)).length() / YOLK
	return Vector2(white + 0.0095 * sqrt(maxf(0.0, 1.0 - y * y)) + 0.0014 * exp(-(y - 1.0) * (y - 1.0) * 14.0), -0.010 * (1.0 - q * q))


static func _far(a: float) -> float:
	return WIDE * (0.90 + 0.09 * sin(a * 2.0 + 0.7) + 0.07 * sin(a * 3.0 + 2.1) + 0.05 * sin(a * 7.0) + 0.03 * sin(a * 11.0 + 0.4))


static func _make() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in 2:
		for i in RINGS:
			for j in SIDES:
				var pts := []
				for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					var a := TAU * (c.y % SIDES) / SIDES
					var r := _far(a)
					var q := float(c.x) / RINGS
					q = q * (0.75 + 0.25 * q)                # closer together where the yolk is
					var at := func(p: Vector2) -> Vector3: return Vector3(p.x, (_high(p, maxf(r, p.length() * 1.0001)) as Vector2)[side], p.y)
					var p := Vector2.from_angle(a) * r * minf(q, 0.999)
					var e := 0.0012
					var n := ((at.call(p + Vector2(0, e)) as Vector3) - (at.call(p - Vector2(0, e)) as Vector3)).cross((at.call(p + Vector2(e, 0)) as Vector3) - (at.call(p - Vector2(e, 0)) as Vector3)).normalized()
					pts.append([at.call(p), n * (1.0 if side == 0 else -1.0), Vector2(q, (p - Vector2(0.002, -0.0015)).length() / YOLK)])
				for c: int in ([0, 1, 2, 0, 2, 3] if side == 0 else [0, 2, 1, 0, 3, 2]):
					s.set_normal(pts[c][1])
					s.set_uv(pts[c][2])
					s.set_uv2(Vector2(1.0 - side, 0))
					s.add_vertex(pts[c][0])
	s.index()
	return s.commit()
