class_name Moods
## What a traveler's whole body does with a taste, and at the end of a meal. The face says it too, but from the cart one sees the body first.
## Everything here only sets the goals in body.gd; seconds are before Traveler.TEMPO.


static func _cook(t: Traveler) -> Variant:
	return t.cook if t.cook.is_valid() else null


static func _still(t: Traveler) -> void:
	t.lean = Vector3.ZERO
	t.shift = Vector3.ZERO
	t.shrug = Vector2.ZERO
	t.tilt = Vector3.ZERO


## the first bite, and why. False: something else has begun meanwhile
static func react(t: Traveler, what: String, run: int) -> bool:
	var stands := not t.is_down()
	match what:
		"delighted":
			t.shrug = Vector2(0.05, 0.05)
			t.tilt = Vector3(0.22, 0, 0)
			if not await t.rest(0.32, run): return false
			t.see(_cook(t))
			t.tilt = Vector3(0.05, 0, 0)
			for i in 8:                                                 # bounces from one leg to the other
				var k := 1.0 if i % 2 else -1.0
				t.lean = Vector3(-0.02, 0, 0.21 * k)
				t.tilt.z = -0.34 * k
				t.shift = Vector3(0.050 * k, -0.075 if stands else 0.0, 0)
				t.shrug = Vector2(0.055, 0.0) if k > 0 else Vector2(0.0, 0.055)
				if not await t.rest(0.20, run): return false
				t.shift.y = 0.012 if stands else 0.0
				if not await t.rest(0.20, run): return false
		"pleased":                                                      # looks up, and nods to itself
			t.tilt = Vector3(0.16, 0, 0.06)
			if not await t.rest(0.40, run): return false
			t.see(_cook(t))
			for i in 2:
				t.tilt = Vector3(-0.26, 0, 0.04)
				t.lean = Vector3(0.06, 0, 0)
				if not await t.rest(0.30, run): return false
				t.tilt = Vector3(0.04, 0, 0.04)
				t.lean = Vector3.ZERO
				if not await t.rest(0.36, run): return false
		"unsure":
			t.lean = Vector3(-0.05, 0, 0.05)
			t.tilt = Vector3(0.04, 0.0, 0.34)
			if not await t.rest(1.1, run): return false
			t.tilt = Vector3(-0.26, 0, -0.26)                                # down to the bowl
			if not await t.rest(1.0, run): return false
			t.see(_cook(t))
			t.tilt = Vector3(0, 0, 0.12)
			t.shrug = Vector2(0.055, 0.055)
			if not await t.rest(0.6, run): return false
		"bland":                                                        # was there anything in it? looks for it
			t.see(t._at_bowl)
			t.tilt = Vector3(-0.10, 0, 0.16)
			t.lean = Vector3(0.12, 0, 0)
			if not await t.rest(0.75, run): return false
			t.tilt.z = -0.20
			if not await t.rest(0.60, run): return false
			t.see(_cook(t))
			t.lean = Vector3.ZERO
			t.tilt = Vector3(0, 0, 0.20)
			t.shrug = Vector2(0.080, 0.080)
			if not await t.rest(0.75, run): return false
			t.shrug = Vector2(-0.02, -0.02)
			if not await t.rest(0.35, run): return false
		"disgusted":
			t.lean = Vector3(-0.24, 0, 0)
			t.shift = Vector3(0, 0, 0.05)
			t.tilt = Vector3(0.14, 0.42, 0.1)                                # turns away, but never so far that its face can't be read
			t.shrug = Vector2(0.06, 0.06)
			t._push_away(0.22)
			if not await _shudder(t, 5, 0.09, run): return false
			if not await t.rest(0.7, run): return false
			t.tilt = Vector3(-0.20, 0.05, 0.20)
			if not await t.rest(0.8, run): return false
		"bitter":                                                       # one long shudder, and the tongue doesn't want back in
			t.tilt = Vector3(0.10, -0.30, -0.12)
			t.lean = Vector3(-0.12, 0, 0)
			t.shrug = Vector2(0.075, 0.075)
			t._push_away(0.25)
			if not await _shudder(t, 8, 0.05, run): return false
			t.tilt = Vector3(-0.14, 0.24, 0.14)
			if not await t.rest(0.55, run): return false
			t.tilt = Vector3(-0.14, -0.20, 0.0)
			if not await t.rest(0.55, run): return false
		"sour":                                                         # everything draws together
			t.shrug = Vector2(0.10, 0.10)
			t.tilt = Vector3(-0.18, 0, 0.10)
			t.lean = Vector3(0.10, 0, 0)
			t.shift = Vector3(0, -0.035 if stands else 0.0, 0)
			if not await t.rest(0.30, run): return false
			for i in 10:
				t.tilt.y = 0.13 if i % 2 else -0.13
				if not await t.rest(0.075, run): return false
			t.shrug = Vector2.ZERO
			t.shift = Vector3.ZERO
			t.lean = Vector3(-0.06, 0, 0)
			t.tilt = Vector3(0.22, 0, 0)                                     # and lets go
			if not await t.rest(0.60, run): return false
		"hot", "spicy":
			var quick := 0.32 if what == "hot" else 0.21
			t.lean = Vector3(-0.16, 0, 0)
			t.tilt = Vector3(0.34, 0, 0)
			t.shrug = Vector2(0.06, 0.06)
			t._push_away(0.20)
			_one_hand(t, t._fan, 0.28)
			t.close = Vector2(0.0, 0.5)
			for i in (6 if what == "hot" else 11):
				if stands:
					t.shuffle(i % 2)
				t.tilt = Vector3(0.22, 0.22 if i % 2 else -0.22, 0)
				if what == "spicy" and i % 4 == 1:
					t.puffs.emit(false)
				if not await t.rest(quick, run): return false
			_both_back(t)
		"salty":
			t.shrug = Vector2(0.085, 0.085)
			t.lean = Vector3(0.10, 0, 0)
			t.tilt = Vector3(-0.12, 0, 0)
			if not await t.rest(0.35, run): return false
			for i in 9:
				t.tilt = Vector3(-0.05, (0.30 - 0.026 * i) * (1.0 if i % 2 else -1.0), 0.05)
				if not await t.rest(0.10, run): return false
			t.tilt = Vector3(0.10, 0, 0.12)
			if not await t.rest(0.6, run): return false
		"muddled":                                                      # its head goes round with all of it
			for i in 14:
				var a := i * TAU / 6.0
				t.tilt = Vector3(0.17 * cos(a) - 0.05, 0.10 * sin(a), 0.27 * sin(a))
				t.lean = Vector3(0.06 * cos(a), 0, 0.07 * sin(a))
				if not await t.rest(0.15, run): return false
			_still(t)
			if not await t.rest(0.5, run): return false
		"hard":                                                         # stops in the middle of it, and holds its jaw
			t._hear("nut", t.puppet.joint("head"), 1.0)
			if not await t.rest(0.45, run): return false
			_one_hand(t, t._at_jaw, 0.30)
			t.shrug = Vector2(0.07, 0.02)
			t.lean = Vector3(-0.06, 0, 0.06)
			for i in 4:
				t.tilt = Vector3(0.02, 0.05, 0.16 if i % 2 else -0.04)
				if not await t.rest(0.26, run): return false
			t.see(t._at_bowl)                                                # what WAS that?
			t.tilt = Vector3(-0.08, 0, 0.12)
			if not await t.rest(0.85, run): return false
			_both_back(t)
		"burnt":                                                        # coughs, and it smokes
			t._push_away(0.25)
			for i in 3:
				t.lean = Vector3(-0.05, 0, 0)
				t.tilt = Vector3(0.12, 0.10, 0)
				if not await t.rest(0.24, run): return false
				t.lean = Vector3(0.17, 0, 0)
				t.shrug = Vector2(0.06, 0.06)
				t.tilt = Vector3(-0.16, 0.10, 0)
				t._hear("puff", t.puppet.joint("head"), 1.0)
				t.puffs.emit(true)
				if not await t.rest(0.20, run): return false
				t.shrug = Vector2.ZERO
			t.lean = Vector3(-0.08, 0, 0)
			t.tilt = Vector3(0.10, 0, 0)
			if not await t.rest(0.8, run): return false
	_still(t)
	return true


static func _shudder(t: Traveler, times: int, far: float, run: int) -> bool:
	if not await t.rest(0.45, run): return false
	for i in times:
		t.lean.y = far if i % 2 else -far
		if not await t.rest(0.085, run): return false
	t.lean.y = 0.0
	return true


## its right hand goes somewhere else, the left one keeps what it has
static func _one_hand(t: Traveler, where: Callable, secs: float) -> void:
	if t.how == "sip" and t._holding:
		t.hands[1].go(t._under_saucer if is_instance_valid(t._saucer) else t._under_bowl.bind(1), 0.15)
	elif t.how == "bite" and t._holding:
		return                                                          # it has the bread in it
	t.hands[0].go(where, secs, Vector3(0, 0.05, -0.05))


static func _both_back(t: Traveler) -> void:
	for s in 2:
		t.hands[s].go(t._on_it.bind(s), 0.5)
	t.close = Vector2(0.42, 0.42)


## can't be eaten: out with it, to the side, away from the cook
static func spit(t: Traveler, run: int) -> bool:
	t.see(null)
	t._push_away(0.25)
	t.shrug = Vector2(0.07, 0.07)
	t.tilt = Vector3(0.14, 0, 0)
	t.lean = Vector3(-0.10, 0, 0)
	if not await t.rest(0.42, run): return false
	t.tilt = Vector3(-0.10, -0.95, 0)
	t.lean = Vector3(0.24, -0.30, 0.10)
	if not await t.rest(0.20, run): return false
	t._hear("puff", t.puppet.joint("head"), 1.2)
	t.spits.emit()
	if not await t.rest(0.45, run): return false
	for i in 4:                                                         # and the rest of it
		t.tilt.y = -0.95 + (0.12 if i % 2 else -0.06)
		if not await t.rest(0.09, run): return false
	_still(t)
	return await t.rest(0.35, run)


## has eaten what it wanted. Half: shows once more why. The cook may have looked elsewhere the first time
## the face it has at the end
static func last(t: Traveler) -> String:
	return {half = t.why, bounce = "delighted"}.get(t.eats, "pleased")


static func ends(t: Traveler, eats: String, why: String, run: int) -> bool:
	t.see(_cook(t))
	match eats:
		"half":
			t._show(last(t))
			for i in 6:
				t.tilt = Vector3(-0.10, 0.24 if i % 2 else -0.24, 0)
				if not await t.rest(0.24, run): return false
			t.shrug = Vector2(0.05, 0.05)
			if not await t.rest(0.5, run): return false
		"bounce":
			t._show(last(t))
			t._hear("rustle", t.puppet.joint("chest"), 1.0)
			for i in 6:
				t.tilt = Vector3(0.10, 0, 0.26 if i % 2 else -0.26)
				t.lean = Vector3(-0.04, 0, 0.12 if i % 2 else -0.12)
				if not await t.rest(0.22, run): return false
		_:
			t._show(last(t))
			t.tilt = Vector3(-0.24, 0, 0)
			if not await t.rest(0.40, run): return false
			t.tilt = Vector3(0.06, 0, 0)
			if not await t.rest(0.55, run): return false
	_still(t)
	return true


# ------------------------------------------------------------ what only one of them does. Nobody explains it, the cooks see it

## before the first sip: the tall one holds its lantern over the bowl to see the bottom
static func peers(t: Traveler, run: int) -> bool:
	if t.kind != "lantern" or t.how != "sip":
		return true
	t.see(t._at_bowl)
	t._bowl_way.go(func() -> Transform3D: return Transform3D(Basis(), Vector3(0, -0.07, -0.27)) * t._carry(), 0.5)      # out to where the lantern hangs
	t.lean = Vector3(0.20, 0, 0)
	t.tilt = Vector3(-0.26, 0, 0.0)
	if not await t.rest(0.55, run): return false
	for side: float in [0.22, -0.20]:                                    # and round the edge
		t.tilt = Vector3(-0.30, 0.10 * signf(side), side)
		t.lean = Vector3(0.28, 0, side * 0.35)
		if not await t.rest(0.62, run): return false
	t.see(null)
	_still(t)
	t._keep_close(0.4, Vector3(0, 0.05, 0))
	return await t.rest(0.25, run)


## after it: this isn't for one like me, see TASTES in evening/judge.gd
static func minds(t: Traveler, run: int) -> bool:
	match t.kind:
		"wanderer":                                                     # up at its big spoon, down into the small bowl, up again
			for i in 2:
				t.see(func() -> Variant: return t.global_transform * (t.puppet.joint("chest") + Vector3(0.75, 0.55, 0.10)))
				t.tilt = Vector3(0.10, 0, 0.10)
				if not await t.rest(0.85, run): return false
				t.see(t._at_bowl)
				t.tilt = Vector3(-0.16, 0, 0)
				if not await t.rest(0.70, run): return false
			t.shrug = Vector2(0.06, 0.06)                                    # ah well
			if not await t.rest(0.35, run): return false
			t.shrug = Vector2(-0.03, -0.03)
			t.lean = Vector3(0.10, 0, 0)
			if not await t.rest(0.6, run): return false
		"nest":                                                         # are they all still there? A hand up to its nest, and away from that bowl
			t.see(t._at_bowl)
			t.lean = Vector3(-0.16, 0, 0)
			t.shrug = Vector2(0.06, 0.06)
			if not await t.rest(0.55, run): return false
			t.hands[0].go(t._on_nest, 0.45, Vector3(0.10, 0, -0.10))
			t.see(null)
			t.tilt = Vector3(0.05, 0, 0)
			if not await t.rest(0.60, run): return false
			for i in 3:                                                      # one, two, three
				t.pat = 0.030
				if not await t.rest(0.13, run): return false
				t.pat = 0.0
				if not await t.rest(0.22, run): return false
			t.hands[0].go(t._on_it.bind(0), 0.6, Vector3(0.10, 0, -0.10))
			if not await t.rest(0.65, run): return false
	_still(t)
	return true


## at the counter, before it lays its slip there: the small one knocks on its own door
static func knocks(t: Traveler, run: int) -> bool:
	if t.kind != "door":
		return true
	t.see(_cook(t))
	t.close = Vector2(t.close.x, 0.85)
	t.hands[1].go(t._at_door, 0.45, Vector3(-0.08, 0, 0))
	if not await t.rest(0.50, run): return false
	for i in 3:
		t.pat = -0.075
		if not await t.rest(0.13, run): return false
		t._hear("knock", t.hands[1].now.origin, 1.2)
		t.pat = 0.0
		if not await t.rest(0.15, run): return false
	t.tilt = Vector3(0, 0, 0.16)                                         # anybody home?
	if not await t.rest(0.45, run): return false
	t.tilt = Vector3.ZERO
	t.close = Vector2(t.close.x, 0.35)
	t.hands[1].go(t.hang.bind(1), 0.5)
	return true


## a good meal in its belly, and warm feet: the sleeper is gone for a moment, with the bowl in its lap
static func drops_off(t: Traveler, run: int) -> bool:
	if t.kind != "sleeper" or t.sitting < 1.0:
		return true
	t.see(null)
	t.tilt = Vector3(-0.30, 0, 0.10)
	t.lean = Vector3(0.05, 0, 0.04)
	if not await t.rest(0.8, run): return false
	t.face.say("asleep")
	for i in 2:
		t._hear("snore", t.puppet.joint("head"), 0.8)
		t.tilt = Vector3(-0.38, 0.05, 0.16)
		t.shrug = Vector2(0.02, 0.02)
		if not await t.rest(1.9, run): return false
		t.tilt.x = -0.48
		t.shrug = Vector2(-0.018, -0.018)
		if not await t.rest(2.2, run): return false
	if not await t._startle(run): return false
	t._show("pleased")
	return true


## the best thing it ate in weeks: two hops before it goes
static func hop(t: Traveler, run: int) -> bool:
	t._show("delighted")
	t.see(_cook(t))
	for i in 2:
		t.shift = Vector3(0, -0.09, 0)
		t.shrug = Vector2(-0.02, -0.02)
		if not await t.rest(0.17, run): return false
		t.shift = Vector3.ZERO
		t.shrug = Vector2(0.07, 0.07)
		t.tilt = Vector3(0.10, 0, 0.12 if i else -0.12)
		t.jump(0.13)
		if not await t.rest(0.62, run): return false
	_still(t)
	return true
