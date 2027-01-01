class_name SmallDetails extends RefCounted
## The small details of nature in the game: reads details.json of the world system and says what is true at one spot at one hour.
##
##   var d := SmallDetails.new("res://details.json", "green forest", "europe")
##   d.next_day({rain0 = 12., high = 20., low = 8., cloud = .6, wind = 2., dew_point = 9., rain_from = 14., rain_hours = 3.})    # once every game day; what is left out takes its usual value
##   for r in d.true_here(6.5, {hollow = 3., water = 20., trees = .8}): print(r.id, r.strength, r.numbers)                       # strongest first; ground: what differs from open flat ground
##   d.now.mist, d.now.dew, d.now.stars ...        every quantity of the last asked hour (units and meaning: d.book.quantities)
##
## Hours are by the sun: at 12 it stands highest. Days count from 0, the 1st of January. Same numbers as steps/s9_details.py (tested against it, see the test beside this file).

var book: Dictionary
var place: Dictionary           ## what the big map says of this land
var day: Dictionary = {}        ## what has grown from day to day: snow, damp of the soil, warmth of the year, leaves, moon ...
var now: Dictionary = {}        ## everything at the last asked hour
var rules: Array = []           ## those that can be true in this land
var lasting: Array = []         ## those that are placed once with the ground
var _ready_made: Dictionary = {}


func _init(path: String, land := "green forest", family := "europe", first_day := 0) -> void:
	book = JSON.parse_string(FileAccess.get_file_as_string(path))
	for l in book.lands:
		if l.land == land and l.family == family: place = l.spot; break
	assert(not place.is_empty(), "no such land in details.json")
	for r in book.rules:
		if r.biomes and not r.biomes.has(place.biome): continue
		if r.kinds and not r.kinds.has(place.kind): continue
		if r.who and not book.cast.get(r.who, {}).has(place.family): continue
		(lasting if r.lasts else rules).append(r)
	for q in book.each_day: day[q[0]] = 0.
	day.merge({soil = .5, pond = maxf(place.mean, 0.), week = place.mean, day = float(first_day - 1), dt = 1., high = place.mean, low = place.mean}, true)


## One more day. Ask it for a whole year before the first day of play (any weather), so that snow, soil and the warmth of the year have a past.
func next_day(weather: Dictionary, which := -1) -> void:
	var before: float = day.high
	for k in book.weather:
		if book.weather[k] != null: day[k] = float(book.weather[k])
	day.merge(weather, true); day.high_last = weather.get("high_last", before); day.low_next = weather.get("low_next", day.low); day.dew_point = weather.get("dew_point", day.low - 1.)
	day.day = float(which) if which >= 0 else fmod(day.day + 1., 365.)
	for q in book.each_day: day[q[0]] = work(q[1], [day, place])
	for k in ["rain_tomorrow", "dry_tomorrow"]: day[k] = float(weather.get(k, 0.))


## Works out everything at this hour on this ground.
func at(hour: float, ground := {}) -> Dictionary:
	now = {}
	for k in book.ground: now[k] = float(book.ground[k])
	now.merge(day, true); now.merge(ground, true); now.hour = hour
	for q in book.each_hour: now[q[0]] = work(q[1], [now, place])
	return now


func true_here(hour: float, ground := {}, least := .5, of := rules) -> Array:
	at(hour, ground); var out := []
	for r in of:
		if r.who: now.reach = float(book.cast[r.who][place.family].reach)
		var s := strength(r)
		if s >= least:
			var n := {}
			for k in r.numbers: n[k] = work(r.numbers[k], [now, place])
			out.append({id = r.id, name = r.name, strength = s, numbers = n, who = book.cast[r.who][place.family].who if r.who else ""})
	out.sort_custom(func(a, b): return a.strength > b.strength); return out


func strength(rule: Dictionary) -> float:
	var s := 1.
	for k in rule.when:
		s *= _line(rule.when[k], now[k] if now.has(k) else place[k])
		if s <= 0.: return 0.
	return s


static func _line(points: Array, x: float) -> float:
	if x <= points[0][0]: return points[0][1]
	for i in range(1, points.size()):
		if x <= points[i][0]: return lerpf(points[i - 1][1], points[i][1], (x - points[i - 1][0]) / maxf(points[i][0] - points[i - 1][0], 1e-9))
	return points[-1][1]


## One sentence of details.json with the values of the first of these dictionaries that knows the name.
func work(text: String, from: Array) -> float:
	if not _ready_made.has(text):
		var names: Array = []; var re := RegEx.create_from_string("[A-Za-z_][A-Za-z_0-9]*(?!\\w*\\()")
		for m in re.search_all(text):
			var n := m.get_string()
			if n != "PI" and not names.has(n): names.append(n)
		var e := Expression.new(); var t := RegEx.create_from_string("(?<![\\w.])wrap\\(").sub(text, "turn(", true)
		var bad := e.parse(t, PackedStringArray(names)); assert(bad == OK, text + ": " + e.get_error_text()); _ready_made[text] = [e, names]
	var made: Array = _ready_made[text]; var v := []
	for n in made[1]:
		for d in from:
			if d.has(n): v.append(float(d[n])); break
	return float(made[0].execute(v, self))


func ramp(x: float, a: float, b: float) -> float: return clampf((x - a) / (b - a), 0., 1.)
func over(a: float, b: float) -> float: return 1. if a > b else 0.
func pick(c: float, a: float, b: float) -> float: return a if c > 0. else b
func turn(x: float, n: float) -> float: return fposmod(x, n)
func vapour(t: float) -> float: return .6108 * exp(17.27 * maxf(t, -80.) / (maxf(t, -80.) + 237.3))
