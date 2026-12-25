"""The knight's face: his eyes sit in the slit (rows 0 to 8), his mouth is made of the breathing holes that are lit (7 x 4, corners missing).
    python3 tools/travelers/faceless/faces.py game/assets/travelers/ [PREVIEW.png]
Same sheet as ../faces.py: 22 cells wide with the dark rim, two moments side by side, faces below each other in Face.FACES' order.
No cross, plus sign or T, not even in lit holes."""
import importlib.util
import os
import sys

from PIL import Image

spec = importlib.util.spec_from_file_location('all_faces', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'faces.py'))
A = importlib.util.module_from_spec(spec)
spec.loader.exec_module(A)                        # the eyes come from the same drawings as everybody's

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


def eyes(*pieces):
    """a slit full of eyes, out of the small pictures in ../faces.py: (from the left, from the top, picture)"""
    rows = [['.'] * 22 for _ in range(9)]
    for x, y, art in pieces:
        for j, r in enumerate(art.split()):
            for i, c in enumerate(r):
                if c == '#':
                    rows[y + j][x + i] = c
    return '\n' + '\n'.join(''.join(r) for r in rows)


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
    ('pleased', eyes((1, 3, A.SMILING), (13, 3, A.SMILING)), """
.......
#.....#
##...##
 .###.""", eyes((1, 2, A.SMILING), (13, 2, A.SMILING)), """
.......
#.....#
##...##
 .###."""),
    ('hard', eyes((2, 2, A.WIDE), (14, 1, A.SHUT_R)), """
.......
##.##.#
.##.##.
 .....""", eyes((2, 2, A.WIDE), (14, 1, A.SHUT_R)), """
.......
#.##.##
.##.##.
 ....."""),
    ('burnt', eyes((1, 2, A.SAD_L), (13, 2, A.SAD_R)), """
.......
.###...
.#.#...
 ###..""", eyes((1, 3, A.SAD_L), (13, 3, A.SAD_R)), """
......#
.###...
.#.#..#
 ###.."""),
    ('asleep', eyes((1, 3, A.CLOSED), (13, 3, A.CLOSED)), """
.......
.......
...##..
 .....""", eyes((1, 3, A.CLOSED), (13, 3, A.CLOSED)), """
.......
..####.
..#..#.
 .###."""),
    ('sour', eyes((2, 1, A.SHUT_L), (15, 2, A.WIDE)), """
..#....
...#...
..#....
 ..#..""", eyes((2, 1, A.SHUT_L), (15, 3, '##### ##### #####')), """
....#..
...#...
....#..
 ..#.."""),                                                  # one hole a row: two make an upright line with arms
    ('spicy', eyes((1, 1, A.RING), (13, 1, A.RING)), """
#######
....###
.......
 .....""", eyes((1, 1, A.RING), (13, 1, A.RING)), """
#######
....###
....###
 ..###"""),
    ('bitter', eyes((1, 2, A.SAD_L), (13, 2, A.SAD_R)), """
.......
.#####.
#.....#
 .....""", eyes((1, 2, A.SAD_L), (13, 2, A.SAD_R)), """
.......
..###..
##...##
 ....."""),
    ('bland', eyes((2, 4, '###### ######'), (14, 4, '###### ######')), """
.......
.......
.#####.
 .....""", eyes((2, 4, '###### ...###'), (14, 4, '###### ...###')), """
.......
.......
.#####.
 ....."""),
    ('muddled', eyes((1, 1, A.RING), (16, 3, '### ### ###')), """
.##....
#..#..#
....##.
 .....""", eyes((3, 3, '### ### ###'), (13, 1, A.RING)), """
....##.
#..#..#
.##....
 ....."""),
]

if __name__ == '__main__':
    C = 22
    im = Image.new('L', (C * 2, C * len(FACES)))
    assert [f[0] for f in FACES] == [f[0] for f in A.FACES], 'another order than ../faces.py'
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
