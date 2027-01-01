"""Helper of s7_soil: the soils, what they look like, and the limits each of them lives in.

Groups of the World Reference Base (WRB 2022). A limit is soft: near it both neighbours can lie. The soil that suffers least wins (the same way step 8 finds the biomes).
The limits are written down from books (FAO 2001, Lecture notes on the major soils of the world; Jenny 1941; WRB 2022). Learned on the Americas: only the first number of each line, how common the soil is."""
import numpy as np
ln = np.log

# number: (WRB, name, colour of the ground when it is bare and moist, what one sees in a cut bank)
SOILS = {
    1: ('CR', 'frozen ground', '5b5348', 'a dark peaty skin over grey frozen mud, ice in lenses, bumps and rings of stones'), 2: ('HS', 'peat', '2a211b', 'brown to black moss and roots, soft and wet, no stones'),
    3: ('PZ', 'podsol', '8d8378', 'needles and dark litter, then ash-grey sand, then a rust-brown band'), 4: ('RT', 'pale forest loam', '7c6a50', 'thin dark top, pale bleached loam that reaches down in tongues into brown clay'),
    5: ('UM', 'dark sour mountain earth', '3f3529', 'deep dark brown, crumbly and sour, stones below'), 6: ('CM', 'brown earth', '6a4e33', 'brown from top to bottom, crumbly, full of worms and roots'),
    7: ('LV', 'brown clay forest earth', '7a5536', 'brown top, reddish-brown clay below; bright red over limestone in the sunny hills'), 8: ('PH', 'prairie earth', '3a2d22', 'deep and dark, soft crumbs, no lime'),
    9: ('CH', 'black earth', '211b17', 'black for a metre, crumbly like cake, burrows of hamsters, white lime threads below'), 10: ('KS', 'chestnut steppe earth', '5d4430', 'chestnut brown, lime close below the grass roots'),
    11: ('CL', 'pale lime earth', 'b39a74', 'pale grey-brown, white nodules or a white crust of lime near the top'), 12: ('GY', 'gypsum earth', 'cdbd98', 'pale dust, glittering gypsum below'),
    13: ('SC', 'salt ground', 'c9c2b2', 'white salt skin over grey mud'), 14: ('SN', 'hard soda clay', '857762', 'thin grey top, then columns of hard dark clay with round heads'),
    15: ('AR', 'sand', 'd0a468', 'sand all the way down; white in the wet tropics, yellow to red in the dry'), 16: ('RG', 'raw stony ground', 'a88f6c', 'loose rubble and dust with hardly any dark top'),
    17: ('LP', 'thin stony soil', '82786a', 'a hand of earth over bare rock'), 18: ('AN', 'volcanic ash earth', '33291f', 'black and fluffy, light as flour, layers of ash and pumice'),
    19: ('AC', 'sour red-yellow earth', 'a8683a', 'thin grey-brown top, then sticky orange to red clay'), 20: ('FR', 'deep red earth', '9a3f24', 'rust red for many metres, no layers, light and crumbly'),
    21: ('NT', 'shiny red clay', '7a3424', 'deep dark red, nutty crumbs with shiny faces'), 22: ('LX', 'savanna red-brown earth', 'a5683f', 'sandy grey-brown top over red-brown clay'),
    23: ('PT', 'laterite', 'a5532f', 'red and white mottles that turn to iron-hard crust where they dry'), 24: ('VR', 'black cracking clay', '3b3733', 'dark heavy clay, cracks a hand wide in the dry season'),
    25: ('FL', 'river earth', '7d6a4d', 'thin layers of silt and sand, one for every flood'), 26: ('GL', 'wet grey earth', '6b6d64', 'dark top, then blue-grey mud with rust along the roots'),
    27: ('PL', 'pale puddle clay', '9b8f79', 'pale washed-out top that stands under water in the rains, dense clay below'), 30: ('GG', 'ice', 'eef4f6', 'ice'), 31: ('WR', 'water', '2f5f78', 'water')}
CODE = {v[0]: k for k, v in SOILS.items()}

# how soft a limit is, in its own unit
SOFT = dict(mean=2., cold=3., frost=.04, moist=.2, through=.5, dry=1.5, relief=.5, age=.3, weather=.3, flow=.5, fire=.4, humus=.15, summer=.4, swing=4., low=20., old=.3, dune=.25, marsh=.25, river=.25, salt=.25, scour=.25, basalt=.25, flood=.15, dust=.12)
# mean, cold: C, year and coldest month. frost: 0 never, 1 always. moist: ln of rain against thirst. through: ln of mm a year that run through the ground. dry: months with empty ground. relief: ln of m inside 20 km
# age: power of ten of years. weather: power of ten of (years x m of water x warmth). flow: power of ten of m3/s. fire: ln of km to a young volcano. summer: ln of summer rain against winter rain. low: m below the country around
# dust: 1 where ice-age dust lies thick. flood: 1 beside a big river and hardly above it. old: power of ten of million years since the land was last folded. dune, marsh, river, salt, scour, basalt: 1 where step 2 or 6 found that ground
NICHES = [
    ('CR', -2.6, dict(frost=(.60, None))),
    ('HS', -2.3, dict(frost=(None, .62), moist=(.1, None), humus=(-.6, None), relief=(None, ln(70)), low=(0, None), dry=(None, 1))), ('HS', -3.7, dict(mean=(20, None), moist=(.5, None), relief=(None, ln(20)), low=(5, None), dry=(None, 0))),
    ('PZ', -2.2, dict(mean=(None, 7), frost=(None, .58), moist=(.15, None), through=(ln(140), None))),
    ('RT', -3.3, dict(mean=(0, 7), moist=(0, .5), age=(4.1, None), through=(ln(60), ln(260)), relief=(None, ln(120)), frost=(.25, None), swing=(22, None))),
    ('UM', -2.3, dict(mean=(3, 18), moist=(.4, None), relief=(ln(250), None), frost=(None, .4))),
    ('CM', -4.9, dict(mean=(4, 16), moist=(0, None), age=(None, 4.6), frost=(None, .45))), ('CM', -2.7, dict(relief=(ln(200), None), moist=(-.1, None), frost=(None, .6))), ('CM', -2.3, dict(mean=(16, None), moist=(0, None), old=(None, 2.))),
    ('LV', -1.8, dict(mean=(7, 19), moist=(.15, .45), age=(4.1, None), through=(ln(80), ln(350)))), ('LV', -2.6, dict(mean=(11, 20), summer=(None, -.5), moist=(-.9, .2))), ('LV', -1.4, dict(mean=(-2, 6), moist=(-.1, .4), age=(None, 4.3), relief=(None, ln(150)), frost=(None, .57))), ('LV', -2.6, dict(mean=(18, None), moist=(-.9, .2), dry=(3, None), old=(None, 2.7), relief=(ln(30), ln(400)))),
    ('PH', -1, dict(mean=(6, 11), moist=(.15, .4), age=(4.4, None), relief=(None, ln(120)), cold=(None, -3), swing=(26, None), dry=(None, 2))), ('PH', 0, dict(mean=(13, 21), moist=(-.15, .2), age=(4.4, None), relief=(None, ln(120)), weather=(None, 4.1), dry=(2, None))),
    ('CH', -2.7, dict(mean=(1, 11), moist=(-.4, .1), age=(4.2, None), relief=(None, ln(120)), cold=(None, -2), dry=(None, 5))), ('CH', -2.5, dict(mean=(1, 12), moist=(-.4, .1), age=(4.2, None), relief=(None, ln(120)), cold=(None, -2), dry=(None, 6), dust=(.35, None))),
    ('KS', -0.7, dict(mean=(2, 16), moist=(-1., -.3), age=(4.2, None), cold=(None, 4), dry=(5, None))),
    ('CL', -3.5, dict(mean=(4, 24), moist=(-2.4, -.7))), ('GY', -6, dict(mean=(8, None), moist=(None, -1.3), low=(0, None))),
    ('SC', -3.6, dict(moist=(None, -.9), relief=(None, ln(30)), low=(35, None))), ('SC', -4.1, dict(salt=(.5, None), moist=(None, -.2))),
    ('SN', -2.3, dict(moist=(-1.4, 0), relief=(None, ln(40)), through=(None, ln(60)), low=(0, None))),
    ('AR', -3.8, dict(moist=(None, -1.3), relief=(None, ln(70)), low=(-20, None), old=(2.5, None))), ('AR', -4.6, dict(dune=(.5, None))), ('AR', -3.4, dict(mean=(18, None), moist=(-1.5, .4), relief=(None, ln(100)), old=(2.7, None))),
    ('RG', -4.2, dict(moist=(None, -1.), old=(None, 2.7))), ('RG', -2.6, dict(moist=(None, -.2), relief=(ln(250), None))),
    ('LP', -3, dict(relief=(ln(500), None))), ('LP', -3.1, dict(scour=(.5, None), frost=(None, .7))), ('LP', -4.7, dict(moist=(None, -1.2), relief=(ln(90), None), low=(None, 0))),
    ('AN', -2.1, dict(fire=(None, ln(60)), moist=(-.1, None))),
    ('AC', -2, dict(mean=(14, None), moist=(.1, None), weather=(4., None), through=(ln(180), None))), ('FR', -1.3, dict(mean=(19, None), moist=(-.1, None), weather=(4.3, None), old=(2.75, None), relief=(None, ln(300)))),
    ('NT', -2.2, dict(mean=(16, None), moist=(-.1, .7), weather=(4., None), basalt=(.5, None), relief=(ln(70), None))), ('NT', -2.4, dict(mean=(17, None), moist=(0, .8), weather=(4., None), old=(None, 2.3), fire=(None, ln(300)))),
    ('LX', -2.8, dict(mean=(20, None), moist=(-.7, .1), weather=(3.3, None), dry=(4, None), old=(2.6, None))), ('PT', -1, dict(mean=(23, None), weather=(4.8, None), relief=(None, ln(40)), old=(2.7, None), dry=(.5, None))),
    ('VR', -2, dict(mean=(16, None), moist=(-1., .1), dry=(4, None), basalt=(.5, None), relief=(None, ln(250)))), ('VR', -2.8, dict(mean=(17, None), moist=(-1.6, 0), dry=(4, None), relief=(None, ln(30)), low=(5, None), flow=(1, None))),
    ('FL', -4.2, dict(river=(.5, None))), ('FL', -3.5, dict(flood=(.5, None), relief=(None, ln(60)))),
    ('GL', -3.3, dict(marsh=(.5, None))), ('GL', -2.2, dict(moist=(.15, None), through=(ln(80), None), relief=(None, ln(40)), low=(5, None))),
    ('PL', -2.2, dict(mean=(10, None), moist=(-.2, .35), dry=(1, 7), relief=(None, ln(40)), age=(4.6, None)))]


# what the rock below adds or takes (log of the odds), by the numbers of step 2. Signs from the books, sizes from the Americas on the measured rock map (GLiM 2012), made smaller where there was little to learn from
ROCK = {
    1: dict(PZ=.4, LP=.3, AC=.3, LX=.4, CL=-.4, VR=-.7, CH=-.4, FL=-.6, SN=-.5, GL=-.4, KS=-.5, NT=-.3),                        # granite and gneiss: sour, sandy, hard
    2: dict(LP=.4, PZ=.3, AC=.3, FR=.2, LX=.2, CL=-.8, VR=-.8, FL=-.7, SC=-.7, SN=-.6, AR=-.5, GL=-.5, KS=-.5, RG=-.4),       # folded hard rock
    3: dict(AR=.3, RG=.3, SN=.2, AC=.1, LP=-.2, NT=-.3, FL=-.2, PT=-.2),                                                      # sandstone: sand
    4: dict(LP=.4, CL=.4, RT=.0, LV=.1, VR=.1, AR=-.8, PZ=-.6, FR=-.6, LX=-.6, UM=-.6, AN=-.5, SC=-.5, SN=-.6, FL=-.3),        # limestone: thin earth over rock, red clay in the cracks
    5: dict(CM=.2, LV=.2, FL=.2, VR=.1, PL=.1, AR=-.3, PZ=-.5, RG=-.4, SN=-.5, NT=-.5, CL=-.3),                                # clay and shale: heavy
    6: dict(VR=.7, NT=.7, PH=.5, AN=.3, FR=.3, UM=.2, AC=-.7, FL=-.5, CM=-.3, SC=-.4),                                         # basalt: dark clay
    7: dict(AN=.6, PH=.8, UM=.4, PL=.6, NT=.3, LX=.3, CM=-.3, AR=-.7, AC=-.5, CR=-.5, FL=-.5, GL=-.5, PZ=-.5, PT=-.4),          # young lava and ash
    8: dict(FL=.6, GL=.4, AR=.4, SC=.4, SN=.2, KS=.3, CL=.2, RG=.2, PZ=.2, CH=.3, VR=.2, LP=-.5, LX=-.5, FR=-.5, AC=-.3, HS=-.4, CR=-.3),   # loose ground
    9: dict(SC=1.5, GY=1., SN=.3, AC=-.5, FR=-.5, PZ=-.5, AR=-.5, VR=-.5)}                                                    # salt and gypsum
# what a soil holds, mean of the metre the roots live in: sour or not (pH), sand %, clay %, stones %, humus carbon %, how much food it can hold and how much it does (cmol a kg), lime %, salt (dS/m), soda %, and how much of the metre roots
# can use (thin, frozen, airless or dense ground: less). Means of the real soil map over the Americas, rounded; gypsum earth, peat and the roots from the books
HOLDS = {1: (6.5, 50, 15, 25, 5., 20, 11, 2, 0, 3, .4), 2: (5., 30, 20, 0, 9., 18, 7, 0, 0, 1, .5), 3: (4.7, 60, 6, 13, 4., 14, 3.5, 0, 0, 1, .8), 4: (5.6, 42, 20, 8, 1.6, 14, 8, 0, 0, 2, .85), 5: (5., 45, 25, 15, 4.4, 20, 7.5, 0, 0, 2, .9),
         6: (5.9, 42, 21, 12, 2.2, 17, 11, 0, 0, 2, 1.), 7: (6.3, 44, 21, 10, 1.8, 17, 14, 0, 0, 2, 1.), 8: (6.4, 29, 28, 7, 2.2, 23, 20, 0, 0, 1, 1.), 9: (7.1, 30, 27, 5, 3.1, 27, 27, 2, 0, 2, 1.), 10: (7.2, 38, 23, 10, 1.6, 20, 24, 4, 1, 4, 1.),
         11: (8.2, 50, 20, 14, .8, 14, 30, 15, 1, 8, .85), 12: (7.9, 48, 18, 12, .5, 11, 28, 10, 3, 6, .7), 13: (8.1, 45, 24, 8, .7, 15, 30, 8, 14, 30, .7), 14: (7.8, 38, 27, 5, 1.1, 18, 20, 3, 3, 30, .7), 15: (5.9, 84, 7, 6, .5, 4, 3, 0, 0, 3, 1.),
         16: (7.2, 58, 15, 20, .5, 11, 18, 4, 1, 6, .8), 17: (6.5, 50, 19, 28, 1.5, 14, 12, 3, 1, 3, .3), 18: (5.9, 46, 15, 12, 5., 24, 13, 0, 0, 2, 1.), 19: (4.9, 53, 25, 9, 1.1, 6.5, 1.7, 0, 0, 2, 1.), 20: (4.8, 45, 41, 6, 1.5, 7, 1.6, 0, 0, 2, 1.),
         21: (5.8, 32, 39, 9, 2.5, 19, 11, 0, 0, 2, 1.), 22: (6., 61, 23, 10, 1.1, 9, 6.5, 0, 0, 3, 1.), 23: (5.1, 56, 20, 20, .8, 5.7, 1.9, 0, 0, 2, .7), 24: (7.1, 25, 50, 6, 1.5, 36, 35, 3, 1, 6, .8), 25: (6.7, 42, 24, 5, 1.2, 16, 17, 2, 1, 4, 1.),
         26: (5.6, 34, 27, 5, 3., 20, 12, 0, 0, 3, .7), 27: (5.8, 48, 20, 7, 1.3, 13, 9, 0, 0, 6, .7)}


def food(ph, sand, clay, stones, carbon, holds, bases, lime, salt, soda, roots):
    """How well plants grow on it if there is water, 0 to 1: food and what holds it, less what hurts (Mengel; FAO 2007, land evaluation)."""
    up = lambda x, a: 1 - np.exp(-np.maximum(x, 0) / a); ramp = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)
    return (.45 * up(bases, 10) + .3 * up(holds, 14) + .25 * up(carbon, 1.2)) * (.35 + .65 * ramp(ph, 4.2, 6.)) * (1 - .5 * ramp(ph, 7.8, 8.8)) * (1 - .85 * ramp(salt, 2, 12)) * (1 - .5 * ramp(soda, 10, 35)) * (1 - .7 * ramp(stones, 12, 50)) * (1 - .35 * ramp(sand, 60, 95)) * roots


FOOD = {k: float(food(*v)) for k, v in HOLDS.items()}


def features(X, FORMS):
    """The numbers the limits speak of, out of s7_ground.grounds. FORMS: names of the shapes of the land (step 6)."""
    f = np.array([FORMS.get(i, '') for i in range(256)])[np.clip(X['form'], 0, 255)]; is_ = lambda *n: np.isin(f, n).astype('f4')
    return dict(mean=X['mean'], cold=X['cold'], frost=X['frost'], moist=ln(np.maximum(X['moist'], .02)), through=ln(X['through'] + 20), dry=X['dry_months'], relief=ln(X['relief']), age=X['age'], weather=X['weather'], flow=X['ln_flow'], fire=ln(X['fire'] + 5),
                humus=X['humus'], summer=X['summer_dry'], swing=X['hot'] - X['cold'], low=X['low'], old=X['old'], dune=is_('dunes'), marsh=is_('marsh', 'delta'), river=is_('river plain', 'delta'), salt=is_('salt flat'), scour=is_('lake land', 'fjord'), basalt=X['basalt'], flood=X['flood'], dust=X['dust'])


def wishes(F, niches=NICHES, rock=None):
    """How well every soil would do at every spot (log of its chances, not summed to 1): (n, 32), by code."""
    n = len(next(iter(F.values()))); S = np.full((n, 32), -60., 'f4'); soft = lambda x: np.logaddexp(0, x)
    for name, favour, limits in niches:
        s = np.full(n, favour, 'f4')
        for what, (least, most) in limits.items():
            x = F[what] / SOFT[what]
            if least is not None: s -= soft(least / SOFT[what] - x)
            if most is not None: s -= soft(x - most / SOFT[what])
        S[:, CODE[name]] = np.logaddexp(S[:, CODE[name]], s)
    if rock is not None:
        for r, odds in ROCK.items():
            for name, o in odds.items(): S[rock == r, CODE[name]] += o
    return S
