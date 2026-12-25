class_name Marks
## Small pictures in chalk, drawn dot by dot like those on the slate on the cart. Nothing here may look like a cross:
## an arrow is only its head, a solid one, because with a line behind it it becomes one at this size. tests/menu.gd looks at every picture.

const CHALK := Color(0.90, 0.88, 0.80)
const PICTURES := {
	back = ["....##", "...###", "..####", ".#####", "######", ".#####", "..####", "...###", "....##"],
	pot = ["..#####..", ".#.....#.", "#########", ".#######.", ".#######.", ".#######.", "..#####.."],
	hood = ["...###...", "..#####..", ".##...##.", ".#.....#.", ".#.#.#.#.", ".#.....#.", ".##...##.", "#########"],
	free = ["...###...", "..#...#..", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", ".#.....#.", "#.#.#.#.#"],
	ladle = [".......##", "......#..", ".....#...", "....#....", ".###.....", "#####....", "#####....", ".###....."],
	broom = [".......##", "......##.", ".....##..", "..####...", ".#####...", "######...", "#.#.#...."],
	leave = ["####.....", "#...#....", "#...##...", "#...###..", "#...##...", "#...#....", "####....."],
	mouse = ["..#####..", ".####..#.", "#####...#", "#####...#", "#####...#", "#.......#", "#.......#", "#.......#", "#.......#", ".#.....#.", "..#####.."],
	bare = ["..#####..", ".#.....#.", "#.......#", "#.......#", "#.......#", "#.......#", "#.......#", "#.......#", "#.......#", ".#.....#.", "..#####.."],
	ear = ["....#....", "...##..#.", ".####...#", ".####.#.#", ".####...#", "...##..#.", "....#...."],
	tree = ["...###...", "..#####..", ".#######.", ".#######.", "..#####..", "....#....", "....#....", "...###..."],
	turn = ["..#...#..", ".##...##.", "###...###", ".##...##.", "..#...#.."],
	eye = ["..#####..", ".#.....#.", "#..###..#", "#..###..#", ".#.....#.", "..#####.."],
	flame = ["....#....", "...##....", "...###...", "..#####..", "..##.##..", "..#...#..", "...###..."],
	picture = ["#########", "#.......#", "#...#...#", "#..###..#", "#.#####.#", "#########"],
	corners = ["###...###", "#.......#", "#.......#", ".........", "#.......#", "#.......#", "###...###"],
	button = ["..#####..", ".#.....#.", "#..###..#", "#..###..#", "#..###..#", ".#.....#.", "..#####.."],
	mitten = ["..###....", ".#####...", ".#####.##", ".########", ".#######.", ".#####...", ".#####..."],
	battery = ["########.", "#......#.", "#.###..##", "#.###..##", "#......#.", "########."],
	clock = ["..#####..", ".#..#..#.", "#...#...#", "#...###.#", "#.......#", ".#.....#.", "..#####.."],
	finger = ["...##....", "...##....", "...##....", "...####..", ".########", ".########", "..######.", "..######."],
	heart = [".##.##.", "#######", "#######", "#######", ".#####.", "..###..", "...#..."],
	pencil = [".....##..", "....####.", "...####..", "..####...", ".####....", "####.....", "##.......", "#........"],
	letter = ["#########", "##.....##", "#.#...#.#", "#..#.#..#", "#...#...#", "#.......#", "#########"],
	coin = ["..####..", ".######.", "########", "########", "########", "########", ".######.", "..####.."],
}
const COLORS := {
	pot = Color(0.86, 0.52, 0.26), tree = Color(0.55, 0.62, 0.36), flame = Color(0.93, 0.62, 0.28), broom = Color(0.80, 0.68, 0.44),
	picture = Color(0.60, 0.72, 0.72), coin = Color(0.90, 0.50, 0.20), leave = Color(0.80, 0.46, 0.40),
}


static func size(what: String, dot: float) -> Vector2:
	var rows: Array = PICTURES[what]
	return Vector2(rows[0].length(), rows.size()) * dot


## draws one with its middle there. Dots that belong together become one stroke, so a picture is a handful of rectangles
static func draw(on: CanvasItem, what: String, middle: Vector2, dot := 3.0, c := Color(0, 0, 0, 0), fade := 1.0) -> void:
	var rows: Array = PICTURES[what]
	if c.a == 0.0:
		c = COLORS.get(what, CHALK)
	c.a *= fade
	var from := (middle - size(what, dot) * 0.5).round()
	for y in rows.size():
		var x := 0
		var row: String = rows[y]
		while x < row.length():
			if row[x] != "#":
				x += 1
				continue
			var start := x
			while x < row.length() and row[x] == "#":
				x += 1
			on.draw_rect(Rect2(from + Vector2(start, y) * dot, Vector2(x - start, 1) * dot), c)


## a line as a hand draws it with chalk: never quite straight, thinner here and there
static func line(on: CanvasItem, a: Vector2, b: Vector2, c: Color, thick := 3.0, seed_ := 1) -> void:
	var n := maxi(2, int(a.distance_to(b) / 22.0))
	var side := (b - a).normalized().orthogonal()
	var p := PackedVector2Array()
	for i in n + 1:
		var h := sin(i * 12.9898 + seed_ * 78.233) * 43758.5453
		p.append(a.lerp(b, float(i) / n) + side * (fposmod(h, 1.0) - 0.5) * 2.2)
	on.draw_polyline(p, c, thick)
