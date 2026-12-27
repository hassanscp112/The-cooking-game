class_name Savour
## What the steam over the tasting spoon draws: small coloured pictures, never a word and never a face. Thirteen dots by thirteen, two for each,
## which take turns; every letter is a colour of PAINT. Look at them for crosses before you add one.
##   salt      there is hardly any salt in it: pour some          sea      far too much
##   food      there is hardly anything in it                     time     not done yet
##   heart, hearts    good, very good                             the rest is too much of it: lemon, chili, honey, oil, leaf (bitter), fire (burnt), tangle

const DOTS := 13
const PAINT := {
	w = Color("f4f0e6"), b = Color("9a6236"), c = Color("c98a55"), g = Color("6fae3a"), G = Color("3f7a2a"), v = Color("b4d77c"), o = Color("f08a2c"), O = Color("c65a16"), p = Color("ffbd6e"), s = Color("ecc36a"), r = Color("e2382a"), R = Color("a81a16"), i = Color("ffb0a0"), y = Color("ffdc4a"), Y = Color("dba51c"), l = Color("fff3a6"), h = Color("f2a51e"), a = Color("b98a1a"), e = Color("ecc94a"), f = Color("f0641e"), m = Color("8d7350"), n = Color("b79a66"),
}
const PICTURES := {
	salt = [["........bb...", "......bbwwb..", "....bbwwwwb..", "..bbwwwwwbb..", ".bwwwwwwbb...", ".bwwwwwbb....", "..bbbbb......", ".w...........", "...w.........", ".w...........", "....w........", ".w...........", "...w........."],
		["........bb...", "......bbwwb..", "....bbwwwwb..", "..bbwwwwwbb..", ".bwwwwwwbb...", ".bwwwwwbb....", "..bbbbb......", "..w..........", ".............", "...w.........", ".w...........", "...w.........", ".w...w......."]],
	sea = [["......w......", ".....www.....", "....wwwww....", "...wwwwwww...", "..wwwwwwwww..", ".wwwwwwwwwww.", "bbbbbbbbbbbbb", "b...........b", ".b.........b.", "wb.........b.", "..b.......b.w", "...bbbbbbb...", ".w..........."],
		["......w......", ".....www.....", "....wwwww....", "...wwwwwww...", "..wwwwwwwww..", ".wwwwwwwwwww.", "bbbbbbbbbbbbb", "b...........b", "wb.........b.", ".b.........bw", "..b.......b..", "w..bbbbbbb...", "............w"]],
	food = [[".......g..g..", "........gg.gg", ".........ggg.", ".....OooopO..", "....OopoooO..", "....OooopoO..", "...OooooO....", "...OopoO.....", "..OooooO.....", "..OooO.......", ".OooO........", ".OpO.........", "O............"],
		["........g..g.", ".......gg.gg.", "........gggg.", ".....OooopO..", "....OopoooO..", "....OooopoO..", "...OooooO....", "...OopoO.....", "..OooooO.....", "..OooO.......", ".OooO........", ".OpO.........", "O............"]],
	time = [[".bbbbbbbbbbb.", "..b.......b..", "..bsssssssb..", "..b.sssss.b..", "...b.sss.b...", "....b.s.b....", ".....bsb.....", "....b.s.b....", "...b..s..b...", "..b...s...b..", "..b..sss..b..", "..b.sssss.b..", ".bbbbbbbbbbb."],
		[".bbbbbbbbbbb.", "..b.......b..", "..b.......b..", "..b.sssss.b..", "...b.sss.b...", "....b.s.b....", ".....bsb.....", "....b.s.b....", "...b..s..b...", "..b..sss..b..", "..b.sssss.b..", "..bsssssssb..", ".bbbbbbbbbbb."]],
	heart = [[".............", "..rrr...rrr..", ".rrrrr.rrrrr.", ".rirrrrrrrrr.", ".rirrrrrrrrr.", ".rrrrrrrrrrr.", "..rrrrrrrrr..", "...rrrrrrr...", "....rrrrr....", ".....rrr.....", "......r......", ".............", "............."],
		[".............", ".............", "...rr...rr...", "..rrrr.rrrr..", "..rirrrrrrr..", "..rrrrrrrrr..", "...rrrrrrr...", "....rrrrr....", ".....rrr.....", "......r......", ".............", ".............", "............."]],
	hearts = [["..........r.r", "..rr.rr...rrr", ".rrrrrrr...r.", ".rirrrrr.....", ".rirrrrr.....", ".rrrrrrr.....", "..rrrrr......", "...rrr..r.r..", "....r...rrr..", ".........r...", ".............", ".............", "............."],
		[".............", ".........r.r.", "..rr.rr..rrr.", ".rrrrrrr..r..", ".rirrrrr.....", ".rrrrrrr.....", "..rrrrr......", "...rrr.......", "....r....r.r.", ".........rrr.", "..........r..", ".............", "............."]],
	lemon = [["......YY.....", "....YYYYYY...", "..YYyyyyyyY..", ".YyyyyyyyyYY.", ".YylyyyyyyyYY", "YYylyyyyyyyY.", ".YYyyyyyyyY..", "..YYyyyyYY...", "....YYYY.....", ".............", "..l....l.....", ".ll...ll.....", "............."],
		["......YY.....", "....YYYYYY...", "..YYyyyyyyY..", ".YyyyyyyyyYY.", ".YylyyyyyyyYY", "YYylyyyyyyyY.", ".YYyyyyyyyY..", "..YYyyyyYY...", "....YYYY.....", "..l..........", "......l......", "..l..ll......", ".ll.........."]],
	chili = [["...........gg", "..........g..", "........RRR..", ".......RrrRR.", "..O....RrrrR.", ".O....RrrrR..", "..O...RrrR...", ".O...RrrR....", "....RrrR.....", "...RrrR......", "..RrRR.......", "RRR..........", "............."],
		["...........gg", "..........g..", "........RRR..", ".......RrrRR.", ".O.....RrrrR.", "..O...RrrrR..", ".O....RrrR...", "..O..RrrR....", "....RrrR.....", "...RrrR......", "..RrRR.......", "RRR..........", "............."]],
	honey = [["...ccccccc...", "..ccccccccc..", "...bbbbbbb...", "..hhhhhhhhh..", ".chhhbhhhhcc.", ".cbhhbbbhhbbc", ".cbhbbbbhhbbc", ".cbhbbbbbhbbc", ".cbbbbbbbbbbc", ".cbbbbbbbbbbc", "..cbbbbbbbbc.", "...cccccccc..", "............."],
		["...ccccccc...", "..ccccccccc..", "...bbbbbbb...", "..hhhhhhhhh..", ".chhhbhhhhcc.", ".cbhhbbbhhbbc", ".cbhhbbbhhbbc", ".cbhbbbbhhbbc", ".cbhbbbbbhbbc", ".cbbbbbbbbbbc", "..cbbbbbbbbc.", "...cccccccc..", "............."]],
	oil = [["......a......", ".....aa......", ".....aaa.....", "....aeea.....", "...aeeeea....", "..aeeeeeea...", "..aeleeeea...", "..aeleeeea...", "..aeeleeea...", "...aeeeea....", "....aaaa...a.", "..........aaa", "..........aaa"],
		["......a......", ".....aa......", ".....aaa.....", "....aeea.....", "...aeeeea....", "..aeeeeeea...", "..aeleeeea...", "..aeleeeea...", "..aeeleeea.a.", "...aeeeel.aaa", "....aaaa..aaa", ".............", "............."]],
	leaf = [["..........GG.", "........GvgG.", "......GvggG..", ".....GggvgG..", "....GggvggG..", "...GggvgggG..", "...GgvgggG...", "...GvggggG...", "...GgggvG....", "...GGGG......", "..G..........", ".G...........", "............."],
		["...........G.", ".........GvgG", ".......GvggG.", ".....GvgvggG.", "....GggvgggG.", "...GggvggggG.", "...GgvggggG..", "...GvggggG...", "...GggvvG....", "...GGG.......", "..G..........", ".G...........", "............."]],
	fire = [[".......f.....", "......ff.....", ".....fff..f..", ".....ffff.f..", "..f.fffyfff..", "..f.ffyyfff..", ".fffffyyyff..", ".fffyyyyyfff.", ".ffyyyyyy.ff.", ".ffyyyyyyyff.", ".ffyyyyyyyff.", "..ffyyyyyff..", "...fffffff..."],
		["......f......", "......ff.....", "..f..fff.....", "..f..ffff..f.", ".ff.fffyff.f.", ".ff.ffyyyff..", ".ffffyyyyfff.", ".fffyyyyyfff.", ".ffyyyyyy.ff.", ".ffyyyyyyyff.", ".ffyyyyyyyff.", "..ffyyyyyff..", "...fffffff..."]],
	tangle = [["...mnmnm.....", "..n.....mn...", ".n..mnm...n..", ".n.m...mn..n.", ".m.m.m...n.n.", "..m..n.n.m..n", "..m.m..m..n.m", "...m..n.m.m.m", "...m.n...n..n", "..m...mm...m.", "..m.....n.m..", "...mn....n...", ".....nmnm...."],
		[".....mnmm....", "...mm....n...", "..m...mm..n..", ".n..nm..n..n.", ".m.m..m.m..n.", "n..n.n...m.m.", "m.m..m.m.m..m", "m.n.n..m.n..m", "n..m..m..n.m.", ".n...n..n..m.", "..m.n.....m..", "...m....mn...", "....mnmn....."]],
}
const WORDS := {bland = "salt", salty = "sea", sour = "lemon", spicy = "chili", sweet = "honey", fatty = "oil", bitter = "leaf", smoky = "fire", muddy = "tangle"}

static var _sheet: ImageTexture


## what the steam says about a dish: one picture, or two. What matters most comes first
static func about(d: Dictionary) -> PackedStringArray:
	if d.is_empty() or d.kinds.is_empty():
		return ["sea", "food"] if d.get("word", "") == "salty" or d.get("bad", "") == "salt" else ["food", "salt"] if d.get("word", "bland") == "bland" else ["food"]
	var out := PackedStringArray()
	if d.bad == "burnt" or d.burnt > Worth.BURNT:              # the same limits as whoever pays for it has
		out.append("fire")
	elif d.bad == "raw" or d.raw > Worth.RAW:
		out.append("time")
	if d.bad == "salt":
		out.append("sea")
	elif WORDS.has(d.word) and not WORDS[d.word] in out:
		out.append(WORDS[d.word])
	if out.is_empty():
		out.append("hearts" if d.kinds.size() >= 3 and d.muddy < 0.3 and d.over < 0.3 and d.raw < 0.1 and d.burnt < 0.05 else "heart")
	return out.slice(0, 2)


## which line of the sheet, -1 for none
static func line(name_: String) -> int:
	return PICTURES.keys().find(name_)


## all of them, two beside each other in every line
static func sheet() -> ImageTexture:
	if _sheet == null:
		var img := Image.create_empty(DOTS * 2, DOTS * PICTURES.size(), false, Image.FORMAT_RGBA8)
		for n in PICTURES.size():
			for k in 2:
				var rows: Array = PICTURES.values()[n][k]
				for y in DOTS:
					for x in DOTS:
						img.set_pixel(k * DOTS + x, n * DOTS + y, PAINT.get(rows[y][x], Color(0, 0, 0, 0)))
		_sheet = ImageTexture.create_from_image(img)
	return _sheet
