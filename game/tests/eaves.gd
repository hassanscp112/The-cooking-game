extends "res://tests/drive.gd"
## What hangs or stands in the village at the height of the carts' roofs: eaves, signs, washing lines. The village's own tables only say where feet can't go, and feet
## go under all of it. This measures it on the real shapes, once, and writes how much room horses and carts have there into assets/travel/eaves.json
## (travel/coachman.gd reads it). To be done again whenever something in the village has moved:
##   godot --headless res://tests/eaves.tscn -- bake journey      and   -- check_ journey   says whether what is written there is still true

const CELL := 0.5
const FAR := 1.3                    # more room than this is not told
const SKIP := ["Crowns_", "Plants_", "Tufts_", "Ground_", "Street_", "/Inside", "Inside_", "Sleeper"]      # leaves give way, and there is nothing with wheels in a room


func bake() -> void:
	var d := await _measured()
	var f := FileAccess.open(Coachman.EAVES, FileAccess.WRITE)
	f.store_string(JSON.stringify({cell = CELL, x = d.from.x, z = d.from.y, wide = d.wide, long = d.long, d = Marshalls.raw_to_base64(d.room)}))
	f.close()
	print("written: %d x %d, %d bytes" % [d.wide, d.long, d.room.size()])


func check_() -> void:
	var d := await _measured()
	Coachman._eaves = PackedByteArray()                       # and now what is written
	Coachman.eaves(Vector2.ZERO)
	var off_ := 0
	var most := 0
	for i in d.room.size():
		var e := absi(int(d.room[i]) - int(Coachman._eaves[i])) if i < Coachman._eaves.size() else 255
		off_ += int(e > 10)
		most = maxi(most, e)
	check("the eaves are where they were", off_ == 0, "%d places are different, by %d cm at most: run -- bake" % [off_, most])


func _measured() -> Dictionary:
	var there := lane(24.0, 150.0)
	await at_place(there[-3], there[-2] - there[-3])
	await secs(1.5)                                           # the houses are there once one comes near
	Coachman._eaves = PackedByteArray([255])                  # without what is written now
	Coachman._solid.clear()
	var v: Node = main.find_child("Village", true, false)
	var hits := {}                                            # squares of 25 cm: [the middle, how far one has to stay]
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		var called := str(v.get_path_to(m))
		if m.mesh == null or m.skin or SKIP.any(func(w: String) -> bool: return called.contains(w)):
			continue
		for i in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(i)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(at.size()))
			for k in range(0, ix.size(), 3):
				var p := [m.global_transform * at[ix[k]], m.global_transform * at[ix[k + 1]], m.global_transform * at[ix[k + 2]]]
				var n := clampi(ceili(maxf(p[0].distance_to(p[1]), maxf(p[1].distance_to(p[2]), p[2].distance_to(p[0]))) / 0.25), 1, 40)
				for b in n + 1:
					for c_ in n + 1 - b:
						_hit(p[0] + (p[1] - p[0]) * (b / float(n)) + (p[2] - p[0]) * (c_ / float(n)), hits)
	var box := Rect2()
	for h: Array in hits.values():
		box = Rect2(h[0], Vector2.ZERO) if box == Rect2() else box.expand(h[0])
	box = box.grow(2.6)
	var from := (box.position / CELL).floor() * CELL
	var wide := ceili(box.size.x / CELL) + 1
	var long := ceili(box.size.y / CELL) + 1
	var room := PackedByteArray()
	room.resize(wide * long)
	room.fill(255)
	var reach := ceili((FAR + Coachman.TALL) / CELL)
	for h: Array in hits.values():
		var mid := Vector2i(((h[0] - from) / CELL).round())
		for x in range(maxi(0, mid.x - reach), mini(wide, mid.x + reach + 1)):
			for y in range(maxi(0, mid.y - reach), mini(long, mid.y + reach + 1)):
				var r: float = (from + Vector2(x, y) * CELL).distance_to(h[0]) - h[1]
				var i := y * wide + x
				room[i] = mini(room[i], clampi(roundi((r + Coachman.LOWEST) * 100.0), 0, 255))
	print("   %d places hang or stand in the way" % hits.size())
	return {from = from, wide = wide, long = long, room = room}


func _hit(p: Vector3, hits: Dictionary) -> void:
	var q := Vector2(p.x, p.z)
	var cell := Vector2i((q * 4.0).floor())
	if hits.has(cell) and hits[cell][1] == Coachman.TALL or not VillageLand.has(q):
		return
	var up := p.y - Clearing.high(q)
	if up < 0.45 or up > 2.45 or Coachman.land(q) < -1.3:     # what stands behind a wall is no matter
		return
	hits[cell] = [(Vector2(cell) + Vector2.ONE * 0.5) * 0.25, Coachman.TALL if up > 1.25 else Coachman.LOW]
