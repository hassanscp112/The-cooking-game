"""The village's bread oven as one sees it: python bread_oven/make.py SCANS_DIR ../../../game/village/bread_oven (two minutes; what did not change is kept, see KEEP and REDO in carve.py)
masonry.py the oven, things.py bread, tools, wood and tables, hood.py the straw and what carries it, core.py what the village needs to know, carve.py how a shape becomes a mesh and two pictures."""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carve  # noqa: E402

if __name__ == '__main__':
    from PIL import Image
    SCANS, OUT = sys.argv[1:3]
    os.makedirs(OUT, exist_ok=True)
    import masonry
    masonry.make(SCANS)
    import things
    things.make(SCANS)
    import hood
    hood.wood(SCANS)
    all_ = carve.Thing.all
    size = (int(os.environ.get('WIDE', 1536)), int(os.environ.get('HIGH', 1536)))
    carve.unwrap(all_, size)
    col, nor = carve.bake(all_, size)
    pic = lambda n, a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, n), optimize=True)
    pic('bread_oven.png', col), pic('bread_oven_skin.png', np.stack([nor[i::2, j::2] for i in (0, 1) for j in (0, 1)]).mean(0) * .5 + .5)
    glb = carve.Glb(2048)
    m = glb.material('Oven')
    carve.join(glb, 'Oven', m, all_, masonry.inside, hood.daylight)
    hood.make(glb, SCANS, OUT)
    glb.save(os.path.join(OUT, 'bread_oven.glb'))
    import core
    core.save(os.path.join(HERE, 'stands.json'))
