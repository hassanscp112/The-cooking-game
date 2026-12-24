"""The few surfaces only the helmets and hats need, from the shared CC0 photo scans, made the same way as ../scans.py.
    python3 tools/travelers/faceless/scans.py /mnt/project-files/cc0/scans/"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(os.path.join(HERE, '..'))
import importlib.util
spec = importlib.util.spec_from_file_location('all_scans', os.path.join(HERE, '..', 'scans.py'))
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)

USE = dict(
    iron=('iron_worn-dark', 256, .5, .6, 1., 1.5, False),
    straw=('reed_thatch', 256, .3, .7, 1., 1.3, False),
    clay=('clay_fired-pot', 256, .6, .5, .6, 1., False),
)
if __name__ == '__main__':
    src = sys.argv[1]
    out = os.path.join(HERE, 'scans')
    os.makedirs(out, exist_ok=True)
    rows = {l.split('|')[1].strip(): l.strip() for l in open(os.path.join(src, 'SOURCES.md')) if l.startswith('| ') and ' | ' in l}
    text = ['# Where these surfaces come from', '', 'Real CC0 photo scans, made small and graded by `../scans.py`.', '',
            '| Tile | Folder | What it is | Id | Title | Author | How | Link | Licence |', '|---|---|---|---|---|---|---|---|---|']
    for k, v in USE.items():
        base.tile(os.path.join(src, v[0]), *v[1:]).save(os.path.join(out, k + '.png'))
        text.append(f'| {k} ' + rows[v[0]])
    open(os.path.join(out, 'SOURCES.md'), 'w').write('\n'.join(text) + '\n')
