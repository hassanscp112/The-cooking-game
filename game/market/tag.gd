extends Item
## The tag of a whole animal: the same wood as a station's, with the animal burnt into it (tools/art/market_tags.py). The animal itself comes to the meat cart.

const PICTURE := "res://market/art/tags.png"
const ALL := ["sheep", "goat", "calf", "hen", "duck", "turkey"]      # as they lie in the picture, three beside each other

const BIG := 1.6                 # than a station's: it lies alone in a wide box

static var _made := {}


func _dress() -> void:
	super()
	var i := ALL.find(str(card.sells))
	if i < 0:
		return
	if not _made.has(i):                                     # its own picture is the upper right quarter of the shop's, and there is one for each in the new one
		var a: Array = skin.mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for k in uv.size():
			uv[k] = Vector2((i % 3 + uv[k].x * 2.0 - 1.0) / 3.0, (i / 3 + uv[k].y * 2.0) / 2.0)
		a[Mesh.ARRAY_TEX_UV] = uv
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for k in at.size():
			at[k] *= BIG
		a[Mesh.ARRAY_VERTEX] = at
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_made[i] = m
	skin.mesh = _made[i]
	skin.material_override = Paint.mat(PICTURE)
