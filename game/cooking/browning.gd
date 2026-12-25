class_name Browning
## How the outside of any food turns brown over fire. One rule for the whole game: kebab, fish, roast, bread, onions in a pan.
##
## A place on the surface has three numbers:
##   brown   0 raw, 0.35 golden, 0.6 brown, 0.85 dark, 1 burnt, up to 1.25 coal. It never goes back
##   wet     1 fresh out of the bowl or dripping, 0 dry. Nothing browns while it is wet
##   sugar   0 none, 1 honey or tamarind. Sweet things brown and burn sooner
## and the heat that reaches it, 0 to 1, see Heat.at(). This file knows no shapes: how many places a food has, and where, is its own business.
## The colours are in cooking/browning.gdshaderinc, so that all food has the same brown.
##
## At a heat of 0.8 a dry place is golden after 8 seconds, brown after 12, dark after 16 and burnt after 18.

const GOLDEN := 0.35
const BROWN := 0.6
const DARK := 0.85
const BURNT := 1.0
const COAL := 1.25

const STARTS := 0.30             # less heat than this only warms and dries
const SPEED := 0.075             # a second, at full heat
const DRIES := 0.32              # and so much wetness goes in a second


## how brown it is `dt` seconds later
static func brown(now: float, heat: float, wet: float, dt: float, sugar := 0.0) -> float:
	if heat <= STARTS or wet >= 1.0:
		return now
	var h := (heat - STARTS) / (1.0 - STARTS)
	var dry := 1.0 - maxf(wet, 0.0)
	return minf(COAL, now + SPEED * h * sqrt(h) * dry * dry * (1.0 + 1.5 * sugar) * (0.8 + now) * dt)


## how wet it is `dt` seconds later
static func dry(wet: float, heat: float, dt: float) -> float:
	return maxf(0.0, wet - DRIES * heat * dt)


## The same for many places at once. `browns` and `wets` are changed in place, all arrays are equally long (`sugar` may be empty).
## Gives back the largest change, so a food knows whether its picture has to be made again
static func step(browns: PackedFloat32Array, wets: PackedFloat32Array, heats: PackedFloat32Array, dt: float, sugar := PackedFloat32Array()) -> float:
	var most := 0.0
	var sweet := not sugar.is_empty()
	for i in browns.size():
		var heat := heats[i]
		if heat <= 0.02:
			continue
		var w := wets[i]
		if w > 0.0:
			w = maxf(0.0, w - DRIES * heat * dt)
			wets[i] = w
		if heat <= STARTS or w >= 1.0:
			continue
		var was := browns[i]
		if was >= COAL:
			continue
		var h := (heat - STARTS) / (1.0 - STARTS)
		var more := SPEED * h * sqrt(h) * (1.0 - w) * (1.0 - w) * (0.8 + was) * dt
		if sweet:
			more *= 1.0 + 1.5 * sugar[i]
		browns[i] = minf(COAL, was + more)
		most = maxf(most, more)
	return most


## the share of the places that lies between two browns, for whoever judges the dish
static func share(browns: PackedFloat32Array, from: float, to := INF) -> float:
	var n := 0
	for b in browns:
		n += int(b >= from and b < to)
	return n / maxf(1.0, browns.size())


## The colour of a place, the same as in the shader. `done`: what it looks like cooked but not browned
static func colour(done: Color, now: float) -> Color:
	var c := done
	c = c.lerp(done * Color(1.02, 0.80, 0.50), smoothstep(0.05, GOLDEN, now))
	c = c.lerp(Color(0.40, 0.19, 0.070).lerp(done, 0.18), smoothstep(GOLDEN * 0.8, BROWN, now))
	c = c.lerp(Color(0.135, 0.062, 0.030), smoothstep(BROWN, DARK + 0.05, now))
	return c.lerp(Color(0.030, 0.026, 0.024), smoothstep(DARK, BURNT + 0.05, now))
