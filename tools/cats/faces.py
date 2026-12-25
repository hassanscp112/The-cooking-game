"""Draws what the kitten shows in the dark of its jug, cell by cell: thin white lines, as in every hood here (Hassan, 2026-12-24: "only white").
    python3 tools/cats/faces.py game/assets/cat/faces.png [PREVIEW.png]
A row is a face, its two moments stand side by side. # is light. No eye and no mouth may look like a cross or a plus sign, not even in dots.
Order and names must match FACES in game/cat/kitten_face.gd."""
import sys

from PIL import Image

N = 18
ROUND = ['..###...', '.#...#..', '#.....#.', '#..##.#.', '#..##.#.', '.#...#..', '..###...']
AWAY = ['..###...', '.#...#..', '#.....#.', '#.##..#.', '#.##..#.', '.#...#..', '..###...']
FLAT = ['', '', '', '.#####..', '', '', '']
SHUT = ['', '', '', '#.....#.', '.#...#..', '..###...', '']
GLAD = ['', '', '..###...', '.#...#..', '#.....#.', '', '']
HALF = ['', '', '#######.', '#.##..#.', '.#...#..', '..###...', '']
HALF2 = ['', '', '', '#######.', '.#...#..', '..###...', '']
BIG = ['.#####..', '#.....#.', '#.##..#.', '#.##..#.', '#....##.', '#.....#.', '.#####..']
BIG2 = ['.#####..', '#.....#.', '#..##.#.', '#..##.#.', '##....#.', '#.....#.', '.#####..']
SLY_L = ['', '##......', '#.###...', '#..####.', '#..##.#.', '.#...#..', '..###...']
SLY_R = ['', '.....##.', '..###.#.', '####..#.', '#.##..#.', '.#...#..', '..###...']
TIGHT_L = ['', '##......', '..##....', '....##..', '..##....', '##......', '']
TIGHT_R = ['', '....##..', '..##....', '##......', '..##....', '....##..', '']
CAT = ['#..#..#', '.##.##.']
WEE = ['.......', '..#.#..']
OPEN = ['#..#..#', '.#####.', '.#...#.', '..###..']
FLATM = ['.......', '.#####.']
WAVE = ['.##...#', '#..###.']
OH = ['..###..', '..#.#..', '..###..']
FACES = [
    ('looks', (ROUND, ROUND, CAT), (AWAY, AWAY, CAT)),
    ('blinks', (FLAT, FLAT, CAT), (FLAT, FLAT, CAT)),
    ('happy', (GLAD, GLAD, CAT), (GLAD, GLAD, CAT)),
    ('drowsy', (HALF, HALF, CAT), (HALF2, HALF2, CAT)),
    ('asleep', (SHUT, SHUT, WEE), (SHUT, SHUT, WEE)),
    ('hunts', (SLY_L, SLY_R, CAT), (SLY_L, SLY_R, CAT)),
    ('begs', (BIG, BIG, OH), (BIG2, BIG2, OH)),
    ('eats', (GLAD, GLAD, OPEN), (GLAD, GLAD, FLATM)),
    ('snubs', (TIGHT_L, TIGHT_R, WAVE), (TIGHT_L, TIGHT_R, WAVE)),
]


def cells(left, right, mouth):
    out = set()
    for art, x0, y0 in ((left, 1, 3), (right, 10, 3), (mouth, 5, 12)):
        for y, r in enumerate(art):
            out |= {(x0 + x, y0 + y) for x, c in enumerate(r) if c == '#'}
    return out


if __name__ == '__main__':
    C = N + 2
    im = Image.new('L', (C * 2, C * len(FACES)))
    for k, (name, *moments) in enumerate(FACES):
        for m, art in enumerate(moments):
            for x, y in cells(*art):
                assert 0 <= x < N and 0 <= y < N, name
                im.putpixel((m * C + x + 1, k * C + y + 1), 255)
    im.convert('RGB').save(sys.argv[1])
    if len(sys.argv) > 2:
        im.transpose(Image.ROTATE_90).resize((C * len(FACES) * 8, C * 16), Image.NEAREST).save(sys.argv[2])
        w = Image.new('L', (C * len(FACES) * 8, C * 16))
        for k in range(len(FACES)):
            w.paste(im.crop((0, k * C, C * 2, k * C + C)).crop((0, 0, C, C)).resize((C * 8, C * 8), 0), (k * C * 8, 0))
            w.paste(im.crop((C, k * C, C * 2, k * C + C)).resize((C * 8, C * 8), 0), (k * C * 8, C * 8))
        w.save(sys.argv[2])
