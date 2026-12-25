class_name Shards
extends Node3D
## Empty egg shells: they hop aside, roll over and lie there a while. Nobody has to clear them away, and nobody has to be told where they are.

const STAYS := 14.0
const MOST := 12

var kitchen: Kitchen
var _all := []                   # [node, speed, spin, seconds, how it wants to lie or null]
var _rng := RandomNumberGenerator.new()


func fling(which: String, at: Transform3D, v: Vector3) -> void:
	if _all.size() >= MOST:
		(_all.pop_front()[0] as Node3D).queue_free()
	var m := EggShell.half(which)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(m)
	m.global_transform = at
	_all.append([m, v, Vector3(_rng.randfn(0, 6), _rng.randfn(0, 4), _rng.randfn(0, 6)), 0.0, false, Vector3.UP])


func _process(dt: float) -> void:
	for i in range(_all.size() - 1, -1, -1):
		var s: Array = _all[i]
		var m: MeshInstance3D = s[0]
		s[3] += dt
		if s[3] > STAYS:
			m.scale = m.scale * exp(-dt * 6.0)
			if s[3] > STAYS + 0.6:
				m.queue_free()
				_all.remove_at(i)
			continue
		if s[4]:
			continue
		s[1].y -= 9.8 * dt
		var p: Vector3 = m.global_position + s[1] * dt
		var floor_: float = kitchen.top_at(Vector2(p.x, p.z)) + 0.017 if kitchen.table_gap(Vector2(p.x, p.z)) <= 0.0 else kitchen.floor_at(Vector2(p.x, p.z), 0.0) + 0.017
		if p.y < floor_ and m.global_position.y > floor_ - 0.10:
			p.y = floor_
			if s[1].y < -0.5:
				Sfx.play("clay", p, 0.05, _rng.randf_range(1.9, 2.3))
			s[1] = Vector3(s[1].x * 0.5, -s[1].y * 0.32, s[1].z * 0.5)
			s[2] *= 0.6
			if s[1].length() < 0.16:
				s[4] = true
		var w: Vector3 = s[2]
		m.global_transform = Transform3D(Basis(w.normalized(), w.length() * dt) * m.global_basis if w.length() > 0.01 else m.global_basis, p)
