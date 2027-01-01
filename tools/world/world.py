"""One world and its layers. Every step reads and writes only through this. What each layer is: LAYERS below.

    w = World('earth', use='real')      # test one step: what comes before it is the real Earth, measured
    w = World('earth', use='ours')      # the whole system: what comes before it is what our own steps made
    w = World('first')                  # a world of ours
    rain = w.get('rain'); w.put('biome', b)

Two grids, row 0 is the north, column 0 begins at 180 degrees west, months go from January (0) to December (11):
    f  1024 x 2048   land       c  256 x 512   air and sea
East and west meet, always. All lengths are the Earth's: metres up, kilometres along, 40,000 km round.
Step 6 also writes fine.npy, the ground in cells of 5 km (4096 x 8192), and fine_more.npz (its rivers, lakes, sea): w.fine() gives the ground.
The game makes it smaller at the very end (GAME_ALONG, GAME_UP)."""
import json, os
import numpy as np

SHARED = os.environ.get('WORLDS', '/mnt/project-files/world-system/worlds')         # read only, the director writes here
MINE = os.environ.get('WORLDS_MINE', os.path.expanduser('~/.cache/worlds'))         # what this machine makes
H, W, CH, CW = 1024, 2048, 256, 512
ROUND = 40075.0                                                                     # km
GAME_ALONG, GAME_UP = 300 / 40075, 1 / 8                                            # 300 km round; heights 1 : 8, not judged yet

#        name: (step, grid, leading axes, type, unit, what it is)
LAYERS = {
    'plate':      (1, 'f', (), 'i2', '', 'number of the plate'),
    'crust':      (1, 'f', (), 'u1', '', '0 sea floor, 1 continent (shelves too)'),
    'crust_age':  (1, 'f', (), 'f2', 'million years', 'age of the sea floor; on continents time since the last collision'),
    'edge':       (1, 'f', (), 'u1', '', 'what plates do here: 0 nothing, 1 collide, 2 sea floor dives under land, 3 dives under sea floor, 4 pull apart, 5 slide past'),
    'push':       (1, 'f', (), 'f2', 'mm a year', 'how fast they come together (+) or part (-), fading away from the edge'),
    'base':       (1, 'f', (), 'f4', 'm', 'height before mountains: plains, shelves, deep sea'),
    'thick':      (1, 'f', (), 'f2', 'km', 'thickness of the crust with all that was pushed together or added by volcanoes: where ranges, plateaus and worn old mountains belong'),
    'torn':       (1, 'f', (), 'f2', 'million years', 'time since the ground was last stretched (rifts, basins); 9999 never'),
    'hot':        (1, 'f', (), 'f2', 'million years', 'time since a hot spot passed below (basalt fields, volcanoes); 9999 never'),
    'place':      (1, 'f', (), 'u1', '', '1 to 9 continents, 11 to 19 continents kept for later, 20 and up islands (255: every one too small for a number), 0 open sea'),
    'raw':        (2, 'f', (), 'f4', 'm', 'height with mountains, before water and ice work on it'),
    'uplift':     (2, 'f', (), 'f2', 'm in a million years', 'how fast the ground still rises'),
    'rock':       (2, 'f', (), 'u1', '', '1 granite and gneiss, 2 folded hard rock, 3 sandstone, 4 limestone, 5 clay and shale, 6 basalt, 7 young lava and ash, 8 loose sediment, 9 salt and gypsum'),
    'hard':       (2, 'f', (), 'f2', '0 to 1', 'how well it withstands water'),
    'volcano':    (2, 'f', (), 'u1', '', '0 none, 1 old, 2 young, 3 alive'),
    'sst':        (3, 'c', (12,), 'f4', 'C', 'heat of the sea\'s surface; on land filled from the nearest sea'),
    'ice':        (3, 'c', (12,), 'f4', '0 to 1', 'sea covered by ice'),
    'current':    (3, 'c', (12, 2), 'f4', 'm/s', 'sea current, to the east and to the north'),
    'tide':       (3, 'f', (), 'f2', 'm', 'between low and high water at spring tide'),
    'wind':       (4, 'c', (12, 2), 'f4', 'm/s', 'wind near the ground, to the east and to the north'),
    'wind_up':    (4, 'c', (12, 2, 2), 'f4', 'm/s', 'wind at 1500 m (850 hPa) and at 3000 m (700 hPa), to the east and to the north; it carries the water'),
    'wind_top':   (4, 'c', (12, 2), 'f4', 'm/s', 'wind at 12 km (200 hPa), to the east and to the north; great tropical storms need it to agree with the wind below'),
    'pressure':   (4, 'c', (12,), 'f4', 'hPa', 'pressure at the height of the sea'),
    'air':        (4, 'c', (12,), 'f4', 'C', 'heat of the air 2 m above ground, brought down to the height of the sea (6.0 C a km)'),
    'rain_rough': (4, 'c', (12,), 'f4', 'mm a month', 'rain as the winds\' step sees it'),
    'storms':     (4, 'c', (12,), 'f4', 'hPa', 'change of the daily mean pressure from one day to the next, root of the mean square, divided by root 2'),
    'temp':       (5, 'f', (12,), 'f2', 'C', 'heat of the air 2 m above the real ground'),
    'rain':       (5, 'f', (12,), 'f4', 'mm a month', 'rain and snow'),
    'snow':       (5, 'f', (12,), 'f2', 'mm of water', 'snow lying, mean of the month (real: glaciers hold a fixed 10,000)'),
    'evap':       (5, 'f', (12,), 'f2', 'mm a month', 'water that goes back to the air'),
    'wet':        (5, 'f', (12,), 'f2', '0 to 1', 'water in the ground, 1 is full'),
    'runoff':     (5, 'f', (12,), 'f2', 'mm a month', 'what runs off or sinks deep'),
    'fog':        (5, 'f', (12,), 'u1', '% of days', 'fog'),
    'thunder':    (5, 'f', (12,), 'u1', '% of days', 'thunderstorms'),
    'dust':       (5, 'f', (12,), 'u1', '% of days', 'sandstorms and dust'),
    'blizzard':   (5, 'f', (12,), 'u1', '% of days', 'snowstorms'),
    'cyclone':    (5, 'f', (12,), 'u1', '% of years', 'great tropical storms'),
    'monsoon':    (5, 'f', (), 'u1', '', '1 where the wind turns with the seasons and brings the rain'),
    'height':     (6, 'f', (), 'f4', 'm', 'the ground after rivers, ice and wind; sea floor below 0'),
    'land':       (6, 'f', (), 'u1', '', '0 sea, 1 land, 2 lake'),
    'flow':       (6, 'f', (), 'f4', 'm3/s', 'water that passes here in an average year'),
    'down':       (6, 'f', (), 'i4', '', 'row * 2048 + column of the cell it flows to, -1 at the end'),
    'lake':       (6, 'f', (), 'u1', '', '0 none, 1 fresh, 2 salt, 3 dry salt flat'),
    'glacier':    (6, 'f', (), 'f2', 'm', 'ice on land'),
    'sediment':   (6, 'f', (), 'f2', 'm', 'loose ground laid down by water, ice and wind'),
    'form':       (6, 'f', (), 'u1', '', 'shape of the land, codes in steps/s6_rivers.py: plain, delta, canyon, fjord, dunes, cave land, stone towers ...'),
    'shore':      (6, 'f', (), 'u1', '', 'kind of coast, codes in steps/s6_rivers.py: cliff, beach, mud, delta, fjord ...'),
    'deep_water': (6, 'f', (), 'f2', 'm', 'how far below the ground there is water; 0 is a spring or an oasis'),
    'valley':     (6, 'f', (), 'f4', 'm', 'lowest ground inside the cell'),
    'peaks':      (6, 'f', (), 'f4', 'm', 'highest ground inside the cell'),
    'icy':        (6, 'f', (), 'f4', 'm', 'ice that lay here in the greatest ice age'),
    'soil':       (7, 'f', (), 'u1', '', 'codes in steps/s7_soil.py'),
    'fertile':    (7, 'f', (), 'f2', '0 to 1', 'how well plants grow on it, if there is water'),
    'biome':      (8, 'f', (), 'u1', '', 'codes BIOMES below, the same as in the real data'),
    'realm':      (8, 'f', (), 'u1', '', 'whose plants and animals live here, one number for lands that have long been joined'),
    'kind':       (8, 'f', (), 'u1', '', 'which of our own lands it is, codes in steps/s8_life.py'),
}
BIOMES = {1: 'rainforest', 2: 'dry warm forest', 3: 'warm pine forest', 4: 'leafy forest', 5: 'mild conifer forest', 6: 'northern pine forest', 7: 'savanna', 8: 'steppe',
          9: 'flooded grassland', 10: 'high meadow', 11: 'tundra', 12: 'sunny dry hills', 13: 'desert', 14: 'mangrove', 15: 'ice'}


def lats(n): return 90 - (np.arange(n) + .5) * 180 / n
def lons(n): return (np.arange(n) + .5) * 360 / n - 180


class World:
    def __init__(self, name, use='ours'):
        self.name, self.use, self.memory = name, use, {}
        self.flat = name not in ('earth', 'mirror')        # ours is a flat map with square cells everywhere; the Earth's get narrow to the poles

    def _where(self, name, end='.npy'):
        real = [f'{SHARED}/{self.name}/real/{name}{end}']
        ours = [f'{MINE}/{self.name}/{name}{end}', f'{SHARED}/{self.name}/{name}{end}']
        for p in (real + ours if self.use == 'real' else ours):
            if os.path.exists(p): return p
        return None

    def has(self, name): return name in self.memory or self._where(name) is not None

    def get(self, name):
        """A layer. With use='real' what was measured on the Earth comes first. height falls back to raw, land to where height is above 0."""
        if name not in self.memory:
            p = self._where(name)
            if p: self.memory[name] = np.load(p)
            elif name == 'height' and self.has('raw'): return self.get('raw')
            elif name == 'land': return (self.get('height') > 0).astype('u1')
            else: raise FileNotFoundError(f'{self.name} ({self.use}) has no layer {name}: step {LAYERS[name][0]} makes it. {LAYERS[name][5]}')
        return self.memory[name]

    def real(self, name):
        """What was measured, to compare with. None if we have no data."""
        p = f'{SHARED}/{self.name}/real/{name}.npy'
        return np.load(p) if os.path.exists(p) else None

    def put(self, name, a):
        step, grid, lead, kind, *_ = LAYERS[name]
        want = lead + ((H, W) if grid == 'f' else (CH, CW))
        a = np.asarray(a)
        assert a.shape == want, f'{name}: {a.shape}, must be {want}'
        assert a.dtype.kind != 'f' or np.isfinite(a).all(), f'{name}: holes (nan or inf) in it'
        a = a.astype(kind)
        os.makedirs(f'{MINE}/{self.name}', exist_ok=True)
        np.save(f'{MINE}/{self.name}/{name}.npy', a)
        self.memory[name] = a

    def tell(self, name, data):
        """Anything that is no picture (lists, names, numbers) as json."""
        os.makedirs(f'{MINE}/{self.name}', exist_ok=True)
        json.dump(data, open(f'{MINE}/{self.name}/{name}.json', 'w'), indent=1)

    def told(self, name):
        p = self._where(name, '.json')
        return json.load(open(p)) if p else None

    def fine(self):
        """Ground in cells of 5 km, 4096 x 8192, in metres; None if step 6 hasn't run"""
        p = self._where('fine')
        return np.load(p) if p else None

    def cell(self, n=H):
        """Size of the cells in km: (north to south, west to east for every row)."""
        d = ROUND / (2 * n)
        return d, np.full(n, d) if self.flat else d * np.cos(np.radians(lats(n)))

    def area(self, n=H):
        """km2 of a cell, by row, to weigh means with: (self.area()[:, None] * x).sum()"""
        d, x = self.cell(n)
        return d * x


def to_f(a):
    """From grid c to grid f, smooth. Works on any leading axes."""
    from scipy.ndimage import map_coordinates
    a = np.asarray(a, 'f4'); y = np.clip((np.arange(H) + .5) / 4 - .5, 0, CH - 1); x = (np.arange(W) + .5) / 4 - .5 + 2
    Y, X = np.meshgrid(y, x, indexing='ij')
    return np.stack([map_coordinates(np.pad(b, ((0, 0), (2, 2)), mode='wrap'), [Y, X], order=1) for b in a.reshape(-1, CH, CW)]).reshape(a.shape[:-2] + (H, W))


def to_c(a):
    """From grid f to grid c, means of 4 x 4."""
    a = np.asarray(a, 'f4')
    return a.reshape(a.shape[:-2] + (CH, 4, CW, 4)).mean((-3, -1))
