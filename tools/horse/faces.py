"""What the horse thinks: the travelers' white lines, on a long face. Eyes far up, nose and mouth far down, and a lot of nothing between.
    python3 tools/horse/faces.py game/assets/horse/faces.png [PREVIEW.png]
Two moments side by side, one face per row, in the order of FACES in game/horse/horse.gd. Nothing may look like a cross or a plus sign:
no line crosses another, and the gaps between teeth never meet a level gap (Hassan, 2026-12-24)."""
import sys
from PIL import Image

W, H = 20, 44
EYE = """
.##.
####
####
####
####
.##."""
ARCH = """
..###..
.#####.
###.###
##...##"""
SHUT = """
##...##
###.###
.#####.
..###.."""
BIG = """
.####.
######
##..##
#...##
##.###
######
.####."""
LEFT = """
##....
####..
..####
....##
..####
####..
##...."""
HOLE = """
.##
##.
##."""
WIDE = """
.###
##.#
#..#
####"""
MOUTH = """
########
########"""
SMILE = """
##........##
###......###
.##########.
...######..."""
TEETH = """
###.###.###.###
###.###.###.###
###.###.###.###
###.###.###.###
###.###.###.###
...............
##...........##
####.......####
..###########..
....#######...."""
CURL = """
....########....
..####....####..
.##..........##.
###.###..###.###
....###..###....
....###..###....
....###..###...."""
SMALL = """
.####.
##..##
.####."""


def flip(s):
    return '\n'.join(r[::-1] for r in s.strip('\n').split('\n'))


def pair(s, y, x=1):
    """one on each side"""
    n = len(s.strip('\n').split('\n')[0])
    return [(s, x, y), (flip(s), W - x - n, y)]


def mid(s, y, dx=0):
    n = len(s.strip('\n').split('\n')[0])
    return [(s, (W - n) // 2 + dx, y)]


FACES = [
    ('calm', pair(EYE, 6) + pair(HOLE, 31, 5) + mid(MOUTH, 38, -1), pair(EYE, 6) + pair(HOLE, 31, 5) + mid(MOUTH, 38, 2)),                # chews
    ('happy', pair(ARCH, 6, 0) + pair(HOLE, 27, 5) + mid(TEETH, 33), pair(ARCH, 5, 0) + pair(HOLE, 26, 5) + mid(TEETH, 32)),
    ('begging', pair(BIG, 5) + pair(HOLE, 31, 5) + mid(SMALL, 38), pair(BIG, 5) + pair(HOLE, 30, 5) + mid(SMALL, 38)),
    ('asleep', pair(SHUT, 8, 0) + pair(HOLE, 31, 5) + mid(SMALL, 38), pair(SHUT, 8, 0) + pair(HOLE, 32, 5) + mid(MOUTH, 39)),
    ('sniffing', pair(EYE, 9, 3) + pair(WIDE, 30, 4) + mid(MOUTH, 38), pair(EYE, 9, 3) + pair(HOLE, 30, 5) + mid(MOUTH, 38)),
    ('yuck', pair(LEFT, 6) + pair(WIDE, 26, 4) + mid(CURL, 33), pair(LEFT, 6) + pair(WIDE, 25, 4) + mid(CURL, 32)),
]

if __name__ == '__main__':
    im = Image.new('L', ((W + 2) * 2, (H + 2) * len(FACES)))
    for k, (name, *moments) in enumerate(FACES):
        for m, stamps in enumerate(moments):
            for s, x0, y0 in stamps:
                for y, r in enumerate(s.strip('\n').split('\n')):
                    for x, c in enumerate(r):
                        if c == '#':
                            assert 0 <= x0 + x < W and 0 <= y0 + y < H, (name, x0 + x, y0 + y)
                            im.putpixel((m * (W + 2) + x0 + x + 1, k * (H + 2) + y0 + y + 1), 255)
    im.save(sys.argv[1])
    if len(sys.argv) > 2:
        big = Image.new('L', ((W + 2) * 2 * len(FACES), H + 2))
        for k in range(len(FACES)):
            big.paste(im.crop((0, k * (H + 2), (W + 2) * 2, (k + 1) * (H + 2))), (k * (W + 2) * 2, 0))
        big.resize((big.width * 7, big.height * 7), 0).save(sys.argv[2])
