extends "res://tests/soup_play.gd"
## soup_play.gd with some commands for noodles:
## noodles X Z GRAMS [THICK_MM WIDE_MM], boiled DONE,
## pulls N [S] (while the hands have the dough: N times apart and together, S seconds each), bundles (every bundle there is)
## fast 1: only pictures are drawn, not what is between them (the soup's colours need that)

var _fast := false


func _process(dt: float) -> void:
	super(dt)
	if _tells and main.kitchen.my_cook():
		var f := main.kitchen.flat
		var now := "%s %s over %s, right %s, left %s, lead %d" % [FlatHands.WORDS[f.state], f.job, f.over, main.kitchen.my_cook().hands[0].held, main.kitchen.my_cook().hands[1].held, f.lead]
		if now != _said:
			print("HANDS ", Engine.get_process_frames(), " ", now)
			_said = now
	if _fast and not _shooting:
		RenderingServer.render_loop_enabled = false


var _shooting := false
var _tells := false             # follow: says what the hands do whenever it changes
var _said := ""


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	match w[0]:
		"fast":
			_fast = w[1] == "1"
		"shot":
			_shooting = true
			await super(c)
			_shooting = false
		"pulls":
			var secs := float(w[2]) if w.size() > 2 else 1.1
			for i in int(w[1]):
				await _do("drag %f 0 %f" % [0.50 if i % 2 == 0 else -0.50, secs * 0.55])
				await _do("drag %f 0 %f" % [-0.34 if i % 2 == 0 else 0.34, secs * 0.45])
		"noodles":                                          # noodles X Z GRAMS [THICK_MM WIDE_MM]: a bundle lies there
			var at := Vector2(float(w[1]), float(w[2]))
			Noodles.make(main.kitchen, Transform3D(Basis(), Vector3(at.x, main.kitchen.top_at(at) + 0.003, at.y)), {grams = float(w[3]), thick_m = (float(w[4]) if w.size() > 4 else 2.4) * 0.001, wide_m = (float(w[5]) if w.size() > 5 else 0.0) * 0.001, length_m = 0.3 if w.size() > 5 else 0.9})
		"intopot":                                          # every bundle that lies about goes into the pot
			for it in main.kitchen.items.duplicate():
				if it is NoodleBundle and it.on == 0:
					Noodles.at(main.kitchen).say("into", [it.id, thing("pot").id])
		"boiled":                                           # boiled DONE: all noodles are so well done
			for it in main.kitchen.items:
				if it is NoodleBundle:
					Morsels.at(main.kitchen).tell(it, {done = float(w[1])})
					it.set_cooked(float(w[1]))
		"inbowl":                                           # inbowl N: a bundle that lies about goes into noodle_bowl#N
			for it in main.kitchen.items.duplicate():
				if it is NoodleBundle and it.on == 0:
					Noodles.at(main.kitchen).say("into", [it.id, thing("noodle_bowl#" + w[1]).id])
		"judge":                                            # judge N: what noodle_bowl#N is worth
			print("JUDGE ", Dish.of(main.kitchen, thing("noodle_bowl#" + w[1])))
		"slices":                                           # slices KIND N X Z DONE [FROM TO] (KIND also fillet: half a leg of chicken without its bone): a new one is cut into N, the pieces lie from X Z on to the right. FROM TO: only this part of it, 0..1
			var at := Vector2(float(w[3]), float(w[4]))
			var fd: Food = main.kitchen.make("chicken" if w[1] == "fillet" else w[1], main.kitchen.new_id(), Transform3D(Basis(), Vector3(at.x, 3.0, at.y)))
			fd.freeze = true
			if w[1] == "fillet":                                 # a leg without its bone, one half of it
				var pair := PackedInt32Array([main.kitchen.new_id(), main.kitchen.new_id()])
				main.kitchen.get_node("Cuts").boning.apart(fd, pair, main.kitchen.me())
				main.kitchen.vanish(main.kitchen.thing(pair[0]))
				main.kitchen.vanish(main.kitchen.thing(pair[1]))
			var axis := Vector3.UP if Foods.ALL[fd.kind].axis == 1 else Vector3.BACK
			var span: Vector2 = fd.lump.along(axis)
			var lo := float(w[6]) if w.size() > 7 else 0.0
			var hi := float(w[7]) if w.size() > 7 else 1.0
			var all: Array[Food] = [fd]
			for i in range(0 if lo > 0.0 else 1, int(w[2]) + (1 if hi < 1.0 else 0)):
				var pc: Food = main.kitchen.get_node("Cuts")._split(fd, axis, lerpf(span.x, span.y, lerpf(lo, hi, float(i) / int(w[2]))), main.kitchen.new_id(), true, main.kitchen.me())
				if pc:
					all.append(pc)
			if lo > 0.0:
				main.kitchen.vanish(all.pop_at(1))
			if hi < 1.0:
				main.kitchen.vanish(all.pop_front())
			for i in all.size():
				var b := Toppings.box_of(all[i])
				var y := main.kitchen.top_at(at) + (b[0] as Vector3).y + 0.002
				all[i].freeze = false
				all[i].global_transform = Transform3D(Basis(), Vector3(at.x - i * ((b[0] as Vector3).x * 2.0 + 0.006), y, at.y)) * (b[1] as Transform3D)
				all[i].linear_velocity = Vector3.ZERO
				all[i].reset_physics_interpolation()
				Morsels.at(main.kitchen).tell(all[i], {done = float(w[5])})
				all[i].set_cooked(float(w[5]))
		"egg":                                              # egg X Z DONE [SHELL]: a boiled one lies there
			var id := main.kitchen.new_id()
			Noodles.at(main.kitchen).say("egg", [id, Transform3D(Basis(Vector3.UP, 1.4), Vector3(float(w[1]), main.kitchen.top_at(Vector2(float(w[1]), float(w[2]))) + 0.03, float(w[2])))])
			Noodles.at(main.kitchen).say("peel", [id, 1.0 - (float(w[4]) if w.size() > 4 else 0.0)])
			Morsels.at(main.kitchen).tell(main.kitchen.thing(id), {done = float(w[3]), how = "pot", mix = {egg_white = 60.0, egg_yolk = 33.0}})
		"eggs":                                             # every egg there is, and how far it is
			for it in main.kitchen.items:
				if it is BoiledEgg or it.kind == "egg" and not it.shelved:
					var m: Variant = Morsels.at(main.kitchen).of(it).done if it is BoiledEgg else 0.0
					print("EGG %d %s at (%.2f, %.2f, %.2f) in %s afloat %s shell %s cracked %s %s" % [it.id, it.kind, it.global_position.x, it.global_position.y, it.global_position.z, it.inside.kind if it.inside else "-", it.afloat, it.get("shell"), it.get("cracked"), m])
		"halve":                                            # halve X Z: the boiled egg there is cut lengthwise, both halves lie face up
			for it in main.kitchen.items.duplicate():
				if it is BoiledEgg and Vector2(it.global_position.x - float(w[1]), it.global_position.z - float(w[2])).length() < 0.04:
					var pc: Food = main.kitchen.get_node("Cuts")._split(it, Vector3.UP, 0.0, main.kitchen.new_id(), true, main.kitchen.me())
					for k in 2:
						var h: Food = [it, pc][k]
						var bx := Toppings.box_of(h)
						h.global_transform = Transform3D(Basis(Vector3.UP, 0.4 * k), Vector3(float(w[1]) - 0.03 + 0.07 * k, main.kitchen.top_at(Vector2(float(w[1]), float(w[2]))) + bx[0].y + 0.001, float(w[2]))) * (bx[1] as Transform3D)
						h.linear_velocity = Vector3.ZERO
						h.reset_physics_interpolation()
		"known":                                            # no little moving pictures: the player knows it all
			for j in main.kitchen.flat.jobs:
				main.kitchen.flat.done[j.title()] = true
			for k: StringName in [&"take", &"put", &"pour", &"stir", &"throw"]:
				main.kitchen.flat.done[k] = true
		"glide":                                            # glide S X Y Z LX LY LZ FOV: the camera goes there slowly, after `cam`
			var eye := main.title_cam
			var from := eye.global_transform
			var wide := eye.fov
			var to := Transform3D(Basis(), Vector3(float(w[2]), float(w[3]), float(w[4]))).looking_at(Vector3(float(w[5]), float(w[6]), float(w[7])))
			var t := 0.0
			while t < float(w[1]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var k := smoothstep(0.0, 1.0, t / float(w[1]))
				eye.global_transform = from.interpolate_with(to, k)
				eye.fov = lerpf(wide, float(w[8]), k)
		"follow":
			_tells = not _tells
		"ramen":                                            # ramen SECONDS: at that time (as in `date +%s`), all of it in one line, to compare players
			while Time.get_unix_time_from_system() < float(w[1]):
				await get_tree().process_frame
			var said := {bundles = {}, tops = {}, strewn = {}, eggs = {}}
			var nn := Noodles.at(main.kitchen)
			for it in main.kitchen.items:
				if it is NoodleBundle:
					said.bundles[str(it.id)] = [it.count, snappedf(it.long, 0.01), snappedf(it.grams, 0.1), snappedf(it.cooked, 0.01), it.on, snappedf(it.global_position.x, 0.01), snappedf(it.global_position.z, 0.01)]
				elif it is BoiledEgg:
					said.eggs[str(it.id)] = [snappedf(it.shell, 0.01), snappedf(it.global_position.x, 0.01), snappedf(it.global_position.y, 0.01), snappedf(it.global_position.z, 0.01)]
			for id: int in nn.toppings.laid:
				var o: Vector3 = nn.toppings.laid[id].at.origin
				var g := main.kitchen.thing(id).global_position
				said.tops[str(id)] = [main.kitchen.thing(id).kind, nn.toppings.laid[id].v, snappedf(o.x, 0.001), snappedf(o.y, 0.001), snappedf(o.z, 0.001), snappedf(g.x, 0.01), snappedf(g.y, 0.01), snappedf(g.z, 0.01)]
			for id: int in nn.garnish.beds:
				said.strewn[str(id)] = nn.garnish.beds[id].bits.size()
			print("RAMEN ", JSON.stringify(said))
		"tops":
			var t := Noodles.at(main.kitchen).toppings
			for id: int in t.laid:
				print("TOP %d %s in %d at %s half %s" % [id, main.kitchen.thing(id).kind, t.laid[id].v, t.laid[id].at.origin.snappedf(0.001), t.laid[id].half.snappedf(0.001)])
		"bundles":
			for it in main.kitchen.items:
				if it is NoodleBundle:
					print("BUNDLE %d how %s count %d long %.2f thick %.2f mm grams %.0f cooked %.2f wet %.2f on %d live %d at %s" % [it.id, it._how, it.count, it.long, it.thick() * 1000.0, it.grams, it.cooked, it.wet, it.on, it.strands.live, it.global_position.snappedf(0.01)])
		_:
			await super(c)
