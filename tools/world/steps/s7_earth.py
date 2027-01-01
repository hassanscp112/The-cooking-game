"""The real soils of the Earth on our grid, to compare with:   python3 steps/s7_earth.py RAWFOLDER OUTFOLDER
Source: Harmonized World Soil Database 2 (FAO and IIASA 2023), about 1 km, every map unit a mixture of up to 12 soils with their share and what was measured in them.
RAWFOLDER holds HWSD2.bil (from s3.eu-west-1.amazonaws.com/data.gaezdev.aws.fao.org/HWSD/HWSD2_RASTER.zip) and HWSD2_LAYERS.csv, HWSD2_SMU.csv (from HWSD2_DB.zip with mdb-export).
Writes  share.npy    (34, 1024, 2048) u1, % of the ground of every cell, groups in the order of GROUPS
        ground.npz   means over the cell: sand, clay, coarse, carbon, ph, cec, bases (base saturation), teb, lime, gypsum, salt (EC), sodium (ESP) of the top 20 cm, and lime, clay, ph, gypsum, salt of 40 to 100 cm as *_low
"""
import csv, os, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from world import *

GROUPS = 'AC AL AN AR AT CH CL CM CR FL FR GL GY HS KS LP LV LX NT PH PL PT PZ RG RT SC SN ST TC UM VR GG WR DS'.split()      # DS: moving dunes, rock, no soil
TOP = dict(sand='SAND', clay='CLAY', silt='SILT', coarse='COARSE', carbon='ORG_CARBON', ph='PH_WATER', cec='CEC_SOIL', bases='BSAT', teb='TEB', lime='TCARBON_EQ', gypsum='GYPSUM', salt='ELEC_COND', sodium='ESP', alu='ALUM_SAT')
LOW = dict(lime_low='TCARBON_EQ', clay_low='CLAY', ph_low='PH_WATER', gypsum_low='GYPSUM', salt_low='ELEC_COND', sodium_low='ESP')


def main(raw, out):
    os.makedirs(out, exist_ok=True); N = 65536; S = np.zeros((N, len(GROUPS)), 'f4'); num = lambda x: float(x) if x not in ('', None) else np.nan
    smu = {}                                                    # (unit, sequence) -> share, group
    P = {k: np.zeros((N, 2)) for k in TOP | LOW}
    for r in csv.DictReader(open(f'{raw}/HWSD2_LAYERS.csv')):
        u, s, g, l = int(r['HWSD2_SMU_ID']), num(r['SHARE']), (r['WRB2'] or r['FAO90'][:2]).upper(), r['LAYER']
        if l == 'D1': smu[u, r['SEQUENCE']] = (s, g if g in GROUPS else 'DS' if g in ('DS', 'RK', 'SH') else None)
        for k, f in (TOP if l == 'D1' else LOW if l in ('D3', 'D4', 'D5') else {}).items():
            v = num(r[f])
            if v == v and v >= 0 and s == s: P[k][u] += (s * v, s)
    for (u, _), (s, g) in smu.items():
        if g: S[u, GROUPS.index(g)] += s
    print({g: int(v) for g, v in zip(GROUPS, (S > 0).sum(0))}); V = {k: np.where(p[:, 1] > 0, p[:, 0] / np.maximum(p[:, 1], 1e-9), np.nan) for k, p in P.items()}
    a = np.memmap(f'{raw}/HWSD2.bil', '<u2', 'r', shape=(21600, 43200)); col = ((np.arange(43200) + .5) * W / 43200).astype('i8'); row = ((np.arange(21600) + .5) * H / 21600).astype('i8')
    share = np.zeros((len(GROUPS), H, W), 'f4'); known = np.zeros((H, W), 'f4'); G = {k: np.full((H, W), np.nan, 'f4') for k in V}
    def one(i):
        b = np.asarray(a[np.where(row == i)[0]]).astype('i8'); code, n = np.unique(col[None] * N + b, return_counts=True); c, u = code // N, code % N; ok = S[u].sum(1) > 0; c, u, n = c[ok], u[ok], n[ok]
        if not len(c): return
        known[i] = np.bincount(c, n, W) / (b.size / W)
        for g in range(len(GROUPS)): share[g, i] = np.bincount(c, n * S[u, g], W)
        for k, v in V.items():
            x = v[u]; f = x == x; t = np.bincount(c[f], n[f], W); G[k][i] = np.where(t > 0, np.bincount(c[f], (n * np.nan_to_num(x))[f], W) / np.maximum(t, 1), np.nan)
    with ThreadPoolExecutor(4) as pool: list(pool.map(one, range(H)))
    s = share.sum(0); share = np.where(s > 0, 100 * share / np.maximum(s, 1e-9), 0); np.save(f'{out}/share.npy', np.round(share).astype('u1')); np.savez_compressed(f'{out}/ground.npz', known=known, **{k: v.astype('f2') for k, v in G.items()})
    A = np.broadcast_to(World('earth').area()[:, None], (H, W)) * known
    for g, x in sorted(zip(GROUPS, [(A * s).sum() / 100 / 1e6 for s in share]), key=lambda q: -q[1]): print(f'{g} {x:6.2f} million km2')


if __name__ == '__main__': main(*sys.argv[1:3])
