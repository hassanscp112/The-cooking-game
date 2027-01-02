"""What one sees in an open bag, a jug or a flask from the shop: game/market/art/full.png, and where in it what lies: full.json.
The bag's, the jug's and the flask's own pictures are copied into it, so that all of it is one shape with one picture: that is how a basket, a shelf and the
trader's cart draw them. Used by game/market/filled.gd.      python3 -I tools/art/market_full.py"""
import json, os, struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/")
WIDE = 1024
GAP = 5                                                     # so many points of the same colour round everything, for the smaller pictures of far away
# what, its picture of grains, metres that picture covers, its colour (game/grains/grain.gd, heap_view.gd), and the cloth's tint, which is taken out of it again
GRAINS = dict(
    lentils=("round", 0.16 * 0.95, (0.78, 0.36, 0.14), (1.0, 0.86, 0.74), 1), peas=("round", 0.16 * 1.6, (0.50, 0.56, 0.26), (0.88, 0.95, 0.80), 1),
    chickpeas=("chickpeas", 0.20, (0.74, 0.60, 0.38), (1.0, 0.93, 0.80), 1), rice=("grains", 0.175, (0.80, 0.735, 0.60), (1, 1, 1), 1),
    flour=("grains", 0.16, (0.86, 0.82, 0.73), (1.08, 1.06, 1.02), 0))
ACROSS = 0.100                                              # metres of a bag's mouth, as large as one sees it
WET = dict(tahini_jug=(0.76, 0.62, 0.42), yogurt_jug=(0.90, 0.88, 0.82), oil=(0.62, 0.50, 0.12), tamarind_bowl=(0.30, 0.15, 0.07), amba_bowl=(0.80, 0.60, 0.14),
    sauce_pot=(0.74, 0.48, 0.20), bbq_pot=(0.36, 0.11, 0.05), saffron_cup=(0.90, 0.58, 0.06), sauce_crock=(0.72, 0.20, 0.08))


def uvs(glb, name):
    b = open(GAME + glb, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n]); data = b[28 + n:]
    p = next(m for m in j["meshes"] if m["name"] == name)["primitives"][0]
    def read(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0); step = v.get("byteStride", 0) or np.dtype(t).itemsize * k
        return np.array([np.frombuffer(data, t, k, at + i * step) for i in range(a["count"])])
    return read(p["attributes"]["TEXCOORD_0"])[read(p["indices"]).reshape(-1, 3)]


def island(size, tris, shift=(0, 0)):
    m = Image.new("L", (size, size)); d = ImageDraw.Draw(m)
    for t in tris:
        d.polygon([tuple(q * size + np.array(shift)) for q in t], fill=255, outline=255)
    return np.array(m.filter(ImageFilter.MaxFilter(GAP * 2 + 1))) > 0


def grains(pic, metres, colour, tint, single):
    g = np.array(Image.open(GAME + f"grains/{pic}.png").convert("RGB")).astype(float) / 255
    px = round(256 * ACROSS / metres)
    at = (np.arange(px)[:, None] % 256, np.arange(px)[None] % 256)
    g = g[at]
    own = np.modf(g[..., 1] * 31.7)[0][..., None] if single else 0.5
    c = lin(np.array(colour)) * (0.90 + 0.20 * own) * (0.22 + 0.86 * (g[..., :1] if single else 0.84 + 0.10 * g[..., :1])) / lin(np.array(tint))
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - 0.055)


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def main():
    out = np.zeros((WIDE, WIDE, 3)); used = np.zeros((WIDE, WIDE), bool); said = {}
    kit = np.array(Image.open(GAME + "dolma/kit.png").convert("RGB")) / 255.0
    for part in ("Rice_Sack", "Cup", "Flat_Basket"):                                        # these lie where they always lay
        own = island(WIDE, uvs("dolma/kit.glb", part))
        out[own] = kit[own]; used |= own
    def room(h, w):
        full = np.pad(np.cumsum(np.cumsum(used, 0), 1), ((1, 0), (1, 0)))
        for y in range(0, WIDE - h, 4):
            s = full[y + h, w:] - full[y, w:] - full[y + h, :-w] + full[y, :-w]
            x = np.argmax(s == 0)
            if s[x] == 0: return y, int(x)
        raise SystemExit("no room left")
    def put(name, pic):
        h, w = pic.shape[:2]; y, x = room(h + 2 * GAP, w + 2 * GAP)
        out[y:y + h + 2 * GAP, x:x + w + 2 * GAP] = np.pad(pic, ((GAP, GAP), (GAP, GAP), (0, 0)), mode="edge")
        used[y:y + h + 2 * GAP, x:x + w + 2 * GAP] = True
        said[name] = [(x + GAP) / WIDE, (y + GAP) / WIDE, w / WIDE, h / WIDE]
    for n, g in GRAINS.items(): put(n, grains(*g))
    for n, c in WET.items(): put(n, np.ones((24, 24, 3)) * np.array(c))
    for n, glb, png, part in (("Small_Jug", "mortar/art/mortar.glb", "mortar/art/mortar.png", "Small_Jug"), ("Oil_Cruet", "pantry/art/spices.glb", "pantry/art/spices.png", "Oil_Cruet"),
            ("Coal_Basket", "kebab/kebab.glb", "kebab/kebab.png", "Coal_Basket"), ("Bowl", "seafood/art/gear.glb", "seafood/art/gear.png", "Bowl"),
            ("Sauce_Pot", "seafood/art/gear.glb", "seafood/art/gear.png", "Sauce_Pot"), ("Crock", "pizza/pizza.glb", "pizza/pots.png", "Crock")):
        pic = np.array(Image.open(GAME + png).convert("RGB")) / 255.0; size = np.array(pic.shape[1::-1])
        t = uvs(glb, part); a = np.floor(t.reshape(-1, 2).min(0) * size).astype(int); b = np.ceil(t.reshape(-1, 2).max(0) * size).astype(int) + 1
        a = np.maximum(a, 0); b = np.minimum(b, size)
        put(n, pic[a[1]:b[1], a[0]:b[0]])
        x, y = said[n][:2]
        said[n] = [float(x - a[0] / WIDE), float(y - a[1] / WIDE), float(size[0] / WIDE), float(size[1] / WIDE)]      # where its whole old picture would begin, and how large it is
    coal = lin(np.array(Image.open(GAME + "liquid/art/coals.png").convert("RGB").resize((96, 96), Image.LANCZOS)) / 255.0) * lin([0.42, 0.40, 0.41])
    put("charcoal", np.where(coal <= 0.0031308, coal * 12.92, 1.055 * np.maximum(coal, 1e-6) ** (1 / 2.4) - 0.055))
    bun = np.array(Image.open(GAME + "burger/art/buntop.png").convert("RGB").resize((160, 160), Image.LANCZOS)) / 255.0
    put("bun_bottom", bun)
    wood = np.array(Image.open(GAME + "assets/scans/wood.png").convert("RGB").resize((128, 128), Image.LANCZOS)) / 255.0
    put("Rub_Bowl", wood * np.array([0.50, 0.44, 0.38]))
    put("rub_bowl", grains("grains", 0.30, (0.45, 0.17, 0.07), (1, 1, 1), 0))
    Image.fromarray((out * 255 + 0.5).astype(np.uint8)).save(GAME + "market/art/full.png", optimize=True)
    json.dump(said, open(GAME + "market/art/full.json", "w"), indent=1)
    print(said, os.path.getsize(GAME + "market/art/full.png"), "%.0f %% used" % (used.mean() * 100))


main()
