"""Puts the colour pictures into a finished GLB again without colour squeezing.
Blender's JPEGs keep colour at half size, which leaves green and pink specks on small dark iron pieces."""
import io
import json
import struct

from PIL import Image


def sharpen_colours(path, pictures, quality=92):
    """pictures: {word in the picture's name inside the GLB: painted PNG}"""
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j, body = json.loads(b[20:20 + n]), b[28 + n:]
    new = {}
    for im in j.get('images', []):
        f = next((p for w, p in pictures.items() if w in im['name']), None)
        if f:
            o = io.BytesIO()
            Image.open(f).convert('RGB').save(o, 'JPEG', quality=quality, subsampling=0, optimize=True)
            new[im['bufferView']] = o.getvalue()
            im['mimeType'] = 'image/jpeg'
    out = b''
    for i, v in enumerate(j['bufferViews']):
        d = new.get(i, body[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])
        v['byteOffset'], v['byteLength'] = len(out), len(d)
        out += d + b'\0' * (-len(d) % 4)
    j['buffers'][0]['byteLength'] = len(out)
    t = json.dumps(j, separators=(',', ':')).encode()
    t += b' ' * (-len(t) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(out)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(out), b'BIN\0') + out)
    return len(new)
