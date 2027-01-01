"""The real Earth as step 1 would have described it, so that step 2 can be tried on it:   python3 s2_earth.py RAWFOLDER OUTFOLDER
Writes edge, push, torn, hot, base and crust_age (now also on the continents), for World('earth', use='real'). Everything here is measured or known from geology, nothing is tuned.

RAWFOLDER holds   tectonicplates/   github.com/fraxen/tectonicplates: PB2002, edges of the plates, their kind and speed (Bird 2003)
                  global_tectonics/ github.com/dhasterok/global_tectonics: provinces of the continents with their last collision (Hasterok and others 2022), lava fields with age (Johansson and others 2018)
                  volcano.csv       volcanoes of the last 10,000 years (Smithsonian, from rfordatascience/tidytuesday 2020-05-12)
Ages of collisions and rifts by name stand below; they are round textbook numbers."""
import csv, json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from scipy.ndimage import distance_transform_edt, gaussian_filter, maximum_filter
from world import *

COLLISION = {'Cordilleran': 50, 'Alpine-Himalayan': 8, 'Tasmanides': 260, 'Tasmanide': 260, 'cratonic': 2600, 'Trans Hudson': 1800, 'Grenvillian': 980, 'East African': 550, 'Caledonian': 400, 'Kazakh': 300, 'Mongol': 150, 'Kuunga': 520,
             'Indo-Sinian': 210, 'Variscan-Hercynian': 290, 'Brasiliano': 560, 'Yavapai-Mazatzal': 1650, 'Antilles': 40, 'Birimian': 2050, 'Saharide': 600, 'Wopmay': 1850, 'Afar': 550, 'Picuris': 1450, 'Uralian': 260, 'Scotian': 20, 'Limpopo': 2600, 'Baikal': 550, 'failed rift': 1000}
# the last collision of a few belts is not the one the map names: it gives the Appalachians (last 270) and Verkhoyansk (last 110) to the Caledonian family
LATER = {'Southern and Central Applachian': 270, 'Carolina Terrane': 280, 'Pedmontia': 280, 'Avalonia Terrane': 300, 'Verkhoyansk Fold Belt': 110, 'Kular-Nera-Polousnyi Fold Belt': 110, 'Omulevka Terrane': 120, 'Kolyma Accretionary Prism': 130, 'Oloi-Yarakvaam Terrane': 120, 'South Anyui-Oloi Zone': 120,
         'Innuitian Orogen': 40, 'Atlas Mountains': 5, 'Jiangnan Orogen': 220, 'East Cathaysia': 220, 'West Cathaysia': 220, 'North Slope': 50, 'Kara Block': 290, 'Tamir Fold and Thrust Belt': 220}
ANDES = 15   # the Andes are folded to this day and got their height in the last 25 million years (Garzione 2008)
RIFT = {'Ethiopian Rift': 0, 'East African Rift-west': 0, 'East African Rift-east': 0, 'Red Sea': 0, 'Lambert Rift': 110, 'Ruker Rift': 110, 'Vostok Rift': 110, 'Baikal Rift': 0, 'Bass Straight': 95, 'Dneipr-Donets Basin': 360, 'Mahanadi Rift': 120, 'Godavari Rift': 200, 'Mid-continent Rift': 1100,
        'Rio Grande Rift': 2, 'Lomonosov Ridge': 56, 'Amazonian Graben': 200, 'Central Indian Tectonic Zone': 250, 'West Antarctic Rift': 30, 'Ronne Basin': 170, 'Ross Rift': 25, 'West Siberian Basin': 240, 'West Siberian Rift': 240, 'Panonian Basin': 12, 'Mesa Central': 20, 'Northern Basin and Range': 2, 'Columbia Basin and Range': 5,
        'Southern Basin and Range': 10, 'Gulf of California Coast': 3, 'Okinawa Trough': 0, 'Adaman Sea': 0, 'Yellow Sea': 40, 'Sea of Okhotsk': 20, 'South China Sea Basins': 20, 'Woodlark Rift': 0, 'Banda Sea': 4, 'Sea of Japan': 15, 'Taupo Volcanic Zone': 0, 'Cycladian Back-arc': 4, 'Tyrrehenian Basin': 3, 'Balearic Basin': 16,
        'New Caledonian Trough': 75, 'Norfolk Basin': 25, 'Bransfield Strait Basin': 0, 'Lord Howe Rise': 80, 'Challenger Plateau': 80, 'Queensland-Marion Plateau': 65, 'Tshiluba Province': 600}


def cells(lon, lat): return np.clip(((90 - np.asarray(lat)) / 180 * H).astype(int), 0, H - 1), ((np.asarray(lon) + 180) / 360 * W).astype(int) % W


def fill_polygon(geo):
    """Cells inside a polygon, lon and lat in degrees."""
    from PIL import Image, ImageDraw
    im = Image.new('1', (W, H)); d = ImageDraw.Draw(im)
    for poly in (geo['coordinates'] if geo['type'] == 'MultiPolygon' else [geo['coordinates']]):
        for i, ring in enumerate(poly): p = [((x + 180) / 360 * W - .5, (90 - y) / 180 * H - .5) for x, y, *_ in ring]; d.polygon(p, fill=int(i == 0)) if len(p) > 2 else None
    return np.array(im)


def near(mask):
    """Distance in km to the nearest cell of `mask` and which one (row, column), on the globe's own lengths as well as rows allow."""
    from scipy.spatial import cKDTree
    la, lo = np.meshgrid(np.radians(lats(H)), np.radians(lons(W)), indexing='ij'); x = np.stack([np.cos(la) * np.cos(lo), np.cos(la) * np.sin(lo), np.sin(la)], -1).astype('f4'); i = np.argwhere(mask); d, k = cKDTree(x[mask]).query(x.reshape(-1, 3), workers=-1)
    return (2 * np.arcsin(np.minimum(d / 2, 1)) * ROUND / 2 / np.pi).reshape(H, W), i[k, 0].reshape(H, W), i[k, 1].reshape(H, W)


def main(raw, out):
    import shapefile
    w = World('earth', use='real'); crust, z, land, floor = w.get('crust') > 0, w.get('height'), w.get('land'), np.load(f'{SHARED}/earth/real/crust_age.npy').astype('f4'); os.makedirs(out, exist_ok=True); keep = lambda n, a: np.save(f'{out}/{n}.npy', np.asarray(a).astype(LAYERS[n][3]))
    # edges of plates
    edge = np.zeros((H, W), 'u1'); v = np.zeros((H, W)); n = np.zeros((H, W)); wide = maximum_filter(crust, (7, 9), mode=('nearest', 'wrap')); kind = {'CCB': 1, 'SUB': 2, 'OCB': 3, 'CRB': 4, 'OSR': 4, 'CTF': 5, 'OTF': 5}
    for f in json.load(open(f'{raw}/tectonicplates/GeoJSON/PB2002_steps.json'))['features']:
        q, p = f['properties'], np.array(f['geometry']['coordinates']); p = p[:, :2]; m = max(2, int(np.hypot(*np.ptp(p, 0)) * 12)); t = np.linspace(0, len(p) - 1, m); lon = np.interp(t, range(len(p)), np.unwrap(p[:, 0], period=360)); r, c = cells(lon, np.interp(t, range(len(p)), p[:, 1])); k = kind[q['STEPCLASS']]
        if k in (2, 3): k = np.where(wide[r, c], 2, 3)
        edge[r, c] = k; v[r, c] += -q['VELOCITYDI']; n[r, c] += 1
    v = np.where(n > 0, v / np.maximum(n, 1), 0); keep('edge', edge); d, i, j = near(edge > 0); push = gaussian_filter(v[i, j] * np.exp(-np.maximum(d - 20, 0) / 260), 1.2, mode=('nearest', 'wrap')); keep('push', push)
    # ages of the continents, rifts
    age = np.full((H, W), np.nan); torn = np.full((H, W), 9999.); r = shapefile.Reader(f'{raw}/global_tectonics/plates&provinces/shp/global_gprv.shp')
    for s in r.iterShapeRecords():
        q = s.record.as_dict(); m = fill_polygon(s.shape.__geo_interface__); a = LATER.get(q['prov_name'], COLLISION.get(q['lastorogen'], np.nan)); a = ANDES if q['lastorogen'] == 'Cordilleran' and s.shape.bbox[3] < 14 else a; age[m] = np.where(np.isnan(a), age[m], a) if a == a else age[m]
        if q['prov_name'] in RIFT: torn[m] = np.minimum(torn[m], RIFT[q['prov_name']])
    i = distance_transform_edt(np.isnan(np.pad(age, ((0, 0), (100, 100)), mode='wrap')), return_distances=False, return_indices=True); age = np.pad(age, ((0, 0), (100, 100)), mode='wrap')[tuple(i)][:, 100:-100]
    active, _, _ = near(np.isin(edge, (1, 2)) & (v > 12)); age = np.where((active < 230), 0, age); keep('crust_age', np.where(crust, age, floor))
    # quiet coasts were torn when the sea floor beside them was born
    d, i, j = near(~crust); dc, _, _ = near(np.isin(edge, (1, 2, 3)) & (v > 5)); oldest = maximum_filter(np.where(crust, 0, floor), (13, 15), mode=('nearest', 'wrap')); calm = crust & (d < 260) & (dc > 350); torn = np.where(calm, np.minimum(torn, oldest[i, j]), torn); torn = np.where(crust, torn, 9999); keep('torn', torn)
    # lava fields and tracks of hot spots
    hot = np.full((H, W), 9999.); r = shapefile.Reader(f'{raw}/global_tectonics/polygon_data/Johansson_etal_2018_EarthByte_LIPs_v2')
    for s in r.iterShapeRecords():
        a = s.record.as_dict()['FROMAGE']
        if s.shape.shapeType in (5, 15) and a < 1000: m = fill_polygon(s.shape.__geo_interface__); hot[m] = np.minimum(hot[m], a)
    keep('hot', hot)
    # the ground before mountains: an even plain that rises from the coast; the sea floor as it is
    c = near(land == 0)[0]; keep('base', np.where(land > 0, np.where(crust, 5 + 200 * (1 - np.exp(-c / 150)), np.minimum(z, 300)), z))
    # where volcanoes are awake
    q = [(float(x['longitude']), float(x['latitude'])) for x in csv.DictReader(open(f'{raw}/volcano.csv'))]; m = np.zeros((H, W), 'u1'); m[cells(*np.array(q).T)] = 3; keep('volcano', m)


if __name__ == '__main__': main(*sys.argv[1:3])
