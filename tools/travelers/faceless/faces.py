"""The knight's face: his eyes sit in the slit (rows 0 to 8), his mouth is made of the breathing holes that are lit (7 x 4, corners missing).
    python3 tools/travelers/faceless/faces.py game/assets/travelers/ [PREVIEW.png]
Same sheet as ../faces.py: 22 cells wide with the dark rim, two moments side by side, faces below each other in Face.FACES' order."""
import sys

from PIL import Image

LAUGH = """
......................
...###..........###...
..#####........#####..
.###.###......###.###.
.##...##......##...##.
......................
......................
......................
......................"""
SQUEEZE = """
......................
.###..............###.
..####..........####..
....###........###....
..####..........####..
.###..............###.
......................
......................
......................"""


def open_eyes(x):
    e = [list('.' * 22) for _ in range(9)]
    for y in range(2, 7):
        for i in (3, 4, 5, 15, 16, 17):
            e[y][i + x] = '#'
    return '\n' + '\n'.join(''.join(r) for r in e)


DOUBT = """
...............####...
......................
...............####...
.#######.......####...
...####........####...
...####........####...
......................
......................
......................"""
DOUBT2 = """
......................
................####..
......................
.#######........####..
....####........####..
....####........####..
......................
......................
......................"""
FACES = [
    ('waiting', open_eyes(0), """
.......
..###..
.......
 .....""", open_eyes(1), """
.......
..###..
.......
 ....."""),
    ('delighted', LAUGH, """
#######
#.....#
##...##
 #####""", LAUGH, """
.......
#######
#.....#
 #####"""),
    ('unsure', DOUBT, """
.......
....###
.###...
 .....""", DOUBT2, """
.......
...####
###....
 ....."""),
    ('disgusted', SQUEEZE, """
.......
.#.#.#.
#.#.#.#
 .....""", SQUEEZE, """
.......
#.#.#.#
.#.#.#.
 ....."""),
    ('hot', SQUEEZE, """
.#####.
##...##
#.....#
 .....""", SQUEEZE, """
.#####.
#.....#
#.....#
 #...#"""),
    ('salty', SQUEEZE, """
.......
..###..
..#.#..
 .###.""", SQUEEZE, """
.......
.......
..###..
 .###."""),
]

if __name__ == '__main__':
    C = 22
    im = Image.new('L', (C * 2, C * len(FACES)))
    for k, (name, *m) in enumerate(FACES):
        for i in range(2):
            eyes, mouth = m[2 * i].strip('\n').split('\n'), m[2 * i + 1].strip('\n').split('\n')
            assert len(eyes) == 9 and all(len(r) == 22 for r in eyes), (name, [len(r) for r in eyes])
            for y, r in enumerate(eyes):
                for x, c in enumerate(r):
                    if c == '#':
                        im.putpixel((i * C + x, k * C + y), 255)
            for y, r in enumerate(mouth):
                for x, c in enumerate(r):
                    if c == '#':
                        for a in range(4):
                            im.putpixel((i * C + 1 + 3 * x + a % 2, k * C + 10 + 3 * y + a // 2), 255)
    im.save(sys.argv[1] + 'faces_knight.png')
    if len(sys.argv) > 2:
        im.resize((C * 2 * 12, C * len(FACES) * 12), 0).save(sys.argv[2])
