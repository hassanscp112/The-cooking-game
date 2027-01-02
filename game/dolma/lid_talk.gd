class_name LidTalk
extends RefCounted
## What a lid says about what goes on under it. Nobody can look through it, so it has to tell: while it boils it hops and puffs steam at its
## edge, now here, now there; when the water is gone it only breathes; when all is done it lies still under one thin thread of steam. Then it
## begins to crackle, and before anything burns brown smoke comes out. Only to be seen and heard, every table for itself.

const SIDES := 5
const HOP := 0.0055              # metres it is lifted at most
var _all := {}                   # lid id -> {base, puffs, hop, side, next, breath}
var _rng := RandomNumberGenerator.new()


## `push` 0..1 how hard the steam lifts it, `thread` 0..1 what gets out all the time, `crisp` 0..1 how much it crackles, `smoke` 0..1
func frame(lid: Item, v: Item, rim: float, push: float, thread: float, crisp: float, smoke: float, dt: float, g: Grains) -> void:
	if not _all.has(lid.id):
		if push + thread + crisp + smoke < 0.03:
			return
		_all[lid.id] = {base = lid.skin.transform, puffs = PackedFloat32Array([0, 0, 0, 0, 0]), hop = 0.0, side = 0, next = 0.2, tick = 0.3, who = lid}
	var o: Dictionary = _all[lid.id]
	o.seen = true
	o.next -= dt * (0.35 + 1.0 * push)
	if push > 0.06 and o.next <= 0.0:
		o.next = _rng.randf_range(0.12, 0.42)
		o.side = (o.side + _rng.randi_range(1, SIDES - 1)) % SIDES
		o.hop = maxf(o.hop, _rng.randf_range(0.45, 1.0) * push)
		o.puffs[o.side] = maxf(o.puffs[o.side], 0.5 + 0.9 * push)
		if o.hop > 0.35:
			Sfx.play("soft", lid.global_position, 0.05 + 0.10 * o.hop, _rng.randf_range(1.5, 1.9))
	o.tick -= dt * crisp
	if crisp > 0.05 and o.tick <= 0.0:
		o.tick = _rng.randf_range(0.10, 0.55)
		Sfx.play("grain_tick", v.global_position, _rng.randf_range(0.10, 0.26), _rng.randf_range(0.7, 1.15))
	o.hop = maxf(0.0, o.hop - dt * 4.5)
	var a: float = TAU * o.side / SIDES
	var up: float = o.hop * (2.0 - o.hop) * HOP
	var base: Transform3D = o.base
	lid.skin.transform = Transform3D(Basis(Vector3(-sin(a), 0, cos(a)), up / maxf(rim, 0.05) * 0.8), Vector3(0, up * 0.6, 0)) * base
	for i in SIDES:
		o.puffs[i] = maxf(0.0, o.puffs[i] - dt * 0.9)
		var b := TAU * i / SIDES
		var at_ := lid.global_transform * Vector3(cos(b) * rim, 0.0, sin(b) * rim)
		var much: float = o.puffs[i] * 1.5 + (thread if i == 0 else 0.0)
		if much > 0.01:
			g.steams_there(at_, 0.030, minf(much, 2.2), 3)
	if smoke > 0.04:
		for i in 2:
			g.steams_there(lid.global_transform * Vector3(cos(0.8 + i * 2.6) * rim, 0.0, sin(0.8 + i * 2.6) * rim), 0.05, 0.3 + 1.5 * smoke, 4, 1.0)


## everybody nobody asked for since the last time lies still again
func rest() -> void:
	for id: int in _all.keys():
		var o: Dictionary = _all[id]
		if o.get("seen", false):
			o.seen = false
		else:
			if is_instance_valid(o.who):
				o.who.skin.transform = o.base
			_all.erase(id)
