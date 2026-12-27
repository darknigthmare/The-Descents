"""Creatures and large scenery of the descent, sculpted from blended volumes.

    pip install numpy fast-simplification
    python3 tools/build_creatures.py [furniture mountain ...]

Each part is a signed distance field meshed on a grid (surface nets) and written
with its own pivot, so the game can swing it. +Y up, -Z front, metres.
"""
import json
import struct
import sys
from pathlib import Path

import fast_simplification
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "prototype/content/descente/formes"
rng = np.random.default_rng(66)
WAVES = [(rng.normal(size=3) * f, rng.uniform(0, 7), 1 / f ** 0.75) for f in (3, 5, 8, 13, 21, 34) for _ in range(3)]


def noise(p):
    return sum(a * np.sin(p @ k + o) for k, o, a in WAVES) / 1.4


def cap(a, b, ra, rb=None, col=0, flat=(1, 1, 1)):
    """Tapered capsule, optionally flattened along the axes."""
    a, b, f = np.array(a, float), np.array(b, float), np.array(flat, float)
    rb = ra if rb is None else rb

    def d(p):
        q, u, v = p / f, a / f, b / f
        ab = v - u
        t = np.clip(((q - u) @ ab) / max(ab @ ab, 1e-9), 0, 1)
        return (np.linalg.norm(q - u - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)) * f.min()
    lo, hi = np.minimum(a, b) - max(ra, rb) * f, np.maximum(a, b) + max(ra, rb) * f
    return d, col, lo, hi


def box(c, s, r=0.02, col=0, yaw=0.0, roll=0.0):
    c, h = np.array(c, float), np.array(s, float) / 2 - r
    ca, sa = np.cos(yaw), np.sin(yaw)

    def d(p):
        q = p - c
        q = np.stack([q[:, 0] * ca - q[:, 2] * sa, q[:, 1], q[:, 0] * sa + q[:, 2] * ca], 1)
        if roll:
            q = np.stack([q[:, 0] * np.cos(roll) + q[:, 1] * np.sin(roll), q[:, 1] * np.cos(roll) - q[:, 0] * np.sin(roll), q[:, 2]], 1)
        q = np.abs(q) - h
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
    e = np.linalg.norm(np.array(s) / 2) * np.ones(3)
    return d, col, c - e, c + e


def ring(c, R, r, axis, col=0, stretch=1.0):
    c, axis = np.array(c, float), np.array(axis, float) / np.linalg.norm(axis)
    side = np.cross(axis, [0, 1, 0] if abs(axis[1]) < 0.9 else [1, 0, 0])
    side /= np.linalg.norm(side)
    up = np.cross(axis, side)

    def d(p):
        q = p - c
        x, y, z = q @ side, (q @ up), q @ axis
        y = np.sign(y) * np.maximum(np.abs(y) - R * (stretch - 1), 0)
        return np.hypot(np.hypot(x, y) - R, z) - r
    return d, col, c - R * stretch - r, c + R * stretch + r


def mesh(parts, step, k=0.04, rough=0.0, cut=(), fold=None, crisp=()):
    whole = parts + list(crisp)
    lo = np.min([p[2] for p in whole], 0) - step * 3 - rough
    hi = np.max([p[3] for p in whole], 0) + step * 3 + rough
    n = np.ceil((hi - lo) / step).astype(int) + 1
    grid = np.stack(np.meshgrid(*[np.arange(m) for m in n], indexing="ij"), -1).reshape(-1, 3) * step + lo

    def field(p):
        ds = np.stack([f(p) for f, *_ in parts])
        m = ds.min(0)
        d = m - k * np.log(np.exp(-(ds - m) / k).sum(0))
        for f, *_ in cut:
            d = np.maximum(d, -f(p))
        d = d + rough * noise(p) + (fold(p) if fold else 0)
        # Teeth, claws and feelers keep their own edges.
        return np.min([d] + [f(p) for f, *_ in crisp], axis=0)
    v = np.concatenate([field(grid[i:i + 150000]) for i in range(0, len(grid), 150000)]).reshape(n)
    # Surface nets: one vertex per crossed cell, placed at the mean crossing.
    inside = v < 0
    total, count = np.zeros((*(n - 1), 3)), np.zeros(n - 1)
    corner = np.array([[i, j, l] for i in (0, 1) for j in (0, 1) for l in (0, 1)])
    at = lambda a, c: a[c[0]:n[0] - 1 + c[0], c[1]:n[1] - 1 + c[1], c[2]:n[2] - 1 + c[2]]
    for i in range(8):
        for j in range(i + 1, 8):
            if np.abs(corner[i] - corner[j]).sum() == 1:
                a, b = at(v, corner[i]), at(v, corner[j])
                hit = (a < 0) != (b < 0)
                t = np.where(hit, a / np.where(hit, a - b, 1), 0)
                total += (corner[i] + t[..., None] * (corner[j] - corner[i])) * hit[..., None]
                count += hit
    live = count > 0
    index = np.full(n - 1, -1)
    index[live] = np.arange(live.sum())
    pos = (np.argwhere(live) + total[live] / count[live][:, None]) * step + lo
    faces = []
    for ax in range(3):
        u, w = (ax + 1) % 3, (ax + 2) % 3
        s0, s1 = [slice(1, -1)] * 3, [slice(1, -1)] * 3
        s0[ax], s1[ax] = slice(0, -1), slice(1, None)
        a, b = inside[tuple(s0)], inside[tuple(s1)]
        cells = np.argwhere(a != b)
        flip = a[a != b]
        off = np.ones(3, int)
        off[ax] = 0
        cells = cells + off
        eu, ew = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[w]
        q = np.stack([index[tuple((cells - o).T)] for o in (0 * eu, eu, eu + ew, ew)], 1)
        q[~flip] = q[~flip][:, ::-1]
        faces.append(q)
    q = np.concatenate(faces)
    q = q[(q >= 0).all(1)]
    tri = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    e = step * 0.7
    grad = np.stack([field(pos + e * a) - field(pos - e * a) for a in np.eye(3)], 1)
    normal = grad / np.maximum(np.linalg.norm(grad, axis=1), 1e-9)[:, None]
    cross = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    if (cross * normal[tri[:, 0]]).sum() > 0:  # glTF: counter-clockwise outside.
        pass
    else:
        tri = tri[:, ::-1]
    return pos, normal, tri


def paint(parts, palette, pos, normal, grime):
    ds = np.stack([f(pos) for f, *_ in parts])
    w = np.exp(-(ds - ds.min(0)) / 0.012)
    cols = np.array([[int(palette[p[1]][i:i + 2], 16) / 255 for i in (0, 2, 4)] for p in parts])
    c = (w[..., None] * cols[:, None]).sum(0) / w.sum(0)[:, None]
    shade = 1 - grime * np.clip(noise(pos * 1.7) * 0.5 + 0.35, 0, 1) - 0.18 * np.clip(-normal[:, 1], 0, 1)
    return np.clip(c * shade[:, None], 0, 1) ** 2.2


def write(name, nodes, bones=()):
    """bones: (name, parent index, place) for the first node, whose tuple then ends
    with the four bones of each vertex and their weights. A node may end instead with
    one shape: (name, how far each vertex goes)."""
    blob, views, access, meshes, gl = b"", [], [], [], []
    for title, pivot, (pos, normal, tri), color, *hung in nodes:
        def put(a, target, kind, comp):
            nonlocal blob
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
            entry = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a) if kind != "SCALAR" else a.size, "type": kind}
            if kind == "VEC3" and comp == 5126:
                entry.update(min=a.min(0).tolist(), max=a.max(0).tolist())
            if comp == 5121:
                entry["normalized"] = True
            access.append(entry)
            blob += a.tobytes() + b"\0" * (-a.nbytes % 4)
            return len(access) - 1
        rgba = np.concatenate([color, np.ones((len(color), 1))], 1)
        attrs = {"POSITION": put((pos - pivot).astype("<f4"), 34962, "VEC3", 5126), "NORMAL": put(normal.astype("<f4"), 34962, "VEC3", 5126),
                 "COLOR_0": put((rgba * 255).round().astype("u1"), 34962, "VEC4", 5121)}
        if len(hung) == 2:
            attrs["JOINTS_0"] = put(hung[0].astype("<u2"), 34962, "VEC4", 5123)
            attrs["WEIGHTS_0"] = put(hung[1].astype("<f4"), 34962, "VEC4", 5126)
        shape = {}
        if len(hung) == 1:
            shape = {"extras": {"targetNames": [hung[0][0]]}, "weights": [0.0]}
        meshes.append({"name": title, **shape, "primitives": [{**({"targets": [{"POSITION": put(hung[0][1].astype("<f4"), 34962, "VEC3", 5126)}]} if shape else {}), "attributes": attrs, "indices": put(tri.astype("<u4").ravel(), 34963, "SCALAR", 5125), "material": 0}]})
        gl.append({"name": title, "mesh": len(meshes) - 1, "translation": [float(x) for x in pivot]})
    scene, extra = list(range(len(gl))), {}
    if bones:
        first = len(gl)
        gl[0]["skin"] = 0
        scene.append(first)
        for i, (title, parent, place) in enumerate(bones):
            local = np.array(place) - (np.array(bones[parent][2]) if parent >= 0 else 0)
            gl.append({"name": title, "translation": [float(x) for x in local]})
            if parent >= 0:
                gl[first + parent].setdefault("children", []).append(first + i)
        back = np.tile(np.eye(4), (len(bones), 1, 1))
        back[:, 3, :3] = -np.array([b[2] for b in bones])
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": back.size * 4})
        access.append({"bufferView": len(views) - 1, "componentType": 5126, "count": len(bones), "type": "MAT4"})
        blob += back.astype("<f4").tobytes()
        extra["skins"] = [{"joints": list(range(first, first + len(bones))), "skeleton": first, "inverseBindMatrices": len(access) - 1}]
    doc = {**extra, "asset": {"version": "2.0", "generator": "build_creatures.py"}, "scene": 0, "scenes": [{"nodes": scene}], "nodes": gl, "meshes": meshes,
           "materials": [{"name": "chair", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.8}}],
           "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (name + ".glb")).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x4E4942) + blob)
    print("%-12s %6d triangles" % (name, sum(len(m[2][2]) for m in nodes)))


def lighten(built, keep):
    """Drops the triangles that flat areas do not need; normals are made again."""
    pos, _, tri = built
    small, faces = fast_simplification.simplify(pos.astype("f4"), tri.astype("i4"), 1 - keep)
    small = small.astype(float)
    # Normals of what is left: the nearest old vertex may face the other way on a thin rib.
    flat = np.cross(small[faces[:, 1]] - small[faces[:, 0]], small[faces[:, 2]] - small[faces[:, 0]])
    turned = np.zeros_like(small)
    for corner in faces.T:
        np.add.at(turned, corner, flat)
    return small, turned / np.maximum(np.linalg.norm(turned, axis=1), 1e-12)[:, None], faces


def sculpt(name, palette, parts, step, k=0.04, rough=0.0, grime=0.45, keep=1.0):
    nodes = []
    for title, spec in parts.items():
        cut = spec.get("cut", ())
        m = mesh(spec["add"], spec.get("step", step), spec.get("k", k), spec.get("rough", rough), cut, spec.get("fold"), spec.get("crisp", ()))
        if keep < 1:
            m = lighten(m, keep)
        nodes.append((title, np.array(spec["at"], float), m, paint(spec["add"] + list(spec.get("crisp", ())), palette, m[0], m[1], grime)))
    write(name, nodes)


def both(make):
    return {("Left" if s < 0 else "Right"): make(s) for s in (-1, 1)}


def limbs(arm, leg):
    out = {}
    for side, s in (("Left", -1), ("Right", 1)):
        out[side + "Arm"], out[side + "Leg"] = arm(s), leg(s)
    return out


def digger():
    """A blind burrower: naked folded hide, spade hands, a star of feelers round the nose."""
    body = [cap((0, .30, .30), (0, .34, .08), .095, .115, 0, (1.1, .85, 1)), cap((0, .34, .10), (0, .33, -.16), .12, .125, 0, (1.1, .85, 1)), cap((0, .32, -.16), (0, .27, -.36), .115, .082, 0, (1.1, .8, 1)),
            cap((0, .265, -.36), (0, .225, -.49), .068, .036, 1, (1.1, .85, 1)), cap((0, .205, -.36), (0, .185, -.47), .045, .024, 1, (1.2, .7, 1))]
    body += [cap((0, .28 - .012 * i - .0012 * i * i, .34 + .028 * i), (0, .268 - .012 * i - .0014 * i * i, .36 + .028 * i), .044 - .0036 * i, .036 - .0034 * i, 1) for i in range(10)]
    body += [cap((0, .435 - .0055 * (i - 4) ** 2 * .5, .26 - .055 * i), (0, .447 - .0055 * (i - 4) ** 2 * .5, .27 - .055 * i), .017, .012, 1) for i in range(10)]
    # Ribs under the hide, shoulder blades, haunches.
    for q in (-1, 1):
        for i in range(6):
            z = .13 - .045 * i
            arc = [(q * (.03 + .10 * np.sin(t)), .33 + .09 * np.cos(t), z - .02 * t) for t in np.linspace(.35, 2.2, 6)]
            body += [cap(a, b, .0105, .0105) for a, b in zip(arc, arc[1:])]
        body += [cap((q * .07, .405, -.12), (q * .115, .33, -.21), .050, .045), cap((q * .08, .33, .22), (q * .11, .28, .17), .070, .055), cap((q * .045, .300, -.40), (q * .062, .292, -.36), .013, .010), cap((q * .085, .34, -.31), (q * .10, .345, -.295), .020, .009, 1)]
        body += [cap((q * .010, .196, -.505), (q * .009, .168, -.512), .0075, .005, 2)]
    star = []
    for i in range(16):
        a = i * 2 * np.pi / 16 + .2
        c, h = np.cos(a), np.sin(a)
        star += [cap((c * .024, .225 + h * .022, -.515), (c * .050, .225 + h * .046, -.552 + .006 * (i % 3)), .0072, .0050, 3), cap((c * .050, .225 + h * .046, -.552 + .006 * (i % 3)), (c * .066, .225 + h * .060, -.548), .0050, .0024, 3)]
    mouth = [cap((-.036, .197, -.46), (.036, .197, -.46), .0065), cap((0, .197, -.46), (0, .195, -.52), .013, .02)] + [cap((q * .011, .232, -.53), (q * .012, .230, -.50), .006) for q in (-1, 1)]
    wrinkle = lambda p: .0021 * np.sin(p[:, 2] * 235 + 5 * noise(p * .8) + p[:, 1] * 40) * np.clip(1.2 - np.abs(p[:, 2] + .27) * 6, .22, 1)
    out = {"Body": {"at": (0, .3, 0), "add": body, "crisp": star, "cut": mouth, "fold": wrinkle}}
    for side, s in (("Left", -1), ("Right", 1)):
        arm = [cap((s * .10, .33, -.2), (s * .20, .30, -.22), .058, .047), cap((s * .19, .31, -.21), (s * .27, .24, -.27), .046, .042), cap((s * .27, .24, -.27), (s * .265, .10, -.33), .043, .034, 1), cap((s * .25, .24, -.25), (s * .25, .13, -.31), .020, .012, 1),
               cap((s * .235, .062, -.35), (s * .295, .062, -.345), .036, .034, 1, (1, .6, 1.25))]
        for i in range(5):
            x, z = .205 + .030 * i, -.392 + .012 * abs(i - 2)
            arm += [cap((s * x, .060, z + .03), (s * (x + .006 * (i - 2)), .050, z - .015), .0155, .0125, 1), cap((s * (x + .006 * (i - 2)), .050, z - .015), (s * (x + .010 * (i - 2)), .036, z - .055), .0105, .0070, 2), cap((s * (x + .010 * (i - 2)), .036, z - .055), (s * (x + .012 * (i - 2)), .010, z - .092), .0070, .0018, 2)]
        out[side + "Arm"] = {"at": (s * .11, .32, -.2), "add": arm, "k": .010, "fold": lambda p: .0013 * np.sin(p[:, 1] * 260 + 5 * noise(p))}
        leg = [cap((s * .09, .30, .22), (s * .21, .28, .15), .064, .043), cap((s * .21, .28, .15), (s * .215, .13, .25), .038, .024, 1), cap((s * .215, .13, .25), (s * .215, .045, .25), .024, .022, 1), cap((s * .215, .030, .255), (s * .222, .026, .16), .025, .022, 1, (1.2, .8, 1))]
        for i in range(4):
            x = .192 + .020 * i
            leg += [cap((s * x, .024, .155), (s * (x + .004 * (i - 1.5)), .020, .118), .0100, .0075, 1), cap((s * (x + .004 * (i - 1.5)), .020, .118), (s * (x + .006 * (i - 1.5)), .006, .092), .0055, .0014, 2)]
        out[side + "Leg"] = {"at": (s * .09, .30, .22), "add": leg, "k": .010}
    sculpt("e06", ["7d6c61", "94796c", "b9ae92", "8e5a52"], out, .0075, .013, .0016, .42, .42)


def chain(points, col, size=.055):
    links = []
    for i in range(len(points) - 1):
        a, b = np.array(points[i], float), np.array(points[i + 1], float)
        n = max(1, round(np.linalg.norm(b - a) / (size * 2.1)))
        for j in range(n):
            c = a + (b - a) * (j + .5) / n
            links.append(ring(c, size, size * .3, (1, 0, .1) if (i + j) % 2 else (.1, 0, 1), col, 1.35))
    return links


def twist(a, b, r, turn, col=0, steps=9, wide=1.0):
    """A muscle or a root that winds from a to b."""
    a, b = np.array(a, float), np.array(b, float)
    along = (b - a) / np.linalg.norm(b - a)
    side = np.cross(along, [0, 0, 1] if abs(along[2]) < .9 else [1, 0, 0])
    side /= np.linalg.norm(side)
    up = np.cross(along, side)
    path = [a + (b - a) * t + (side * np.cos(turn[0] + turn[1] * t) + up * np.sin(turn[0] + turn[1] * t)) * turn[2] * np.sin(np.pi * t) for t in np.linspace(0, 1, steps)]
    thick = [r * (.62 + .38 * np.sin(np.pi * t)) * wide for t in np.linspace(0, 1, steps)]
    return [cap(p, q, u, v, col) for p, q, u, v in zip(path, path[1:], thick, thick[1:])]


def collar(c, R, r, axis, col, bolts=10):
    """An iron band with its bolts."""
    c, axis = np.array(c, float), np.array(axis, float) / np.linalg.norm(axis)
    side = np.cross(axis, [0, 1, 0] if abs(axis[1]) < .9 else [1, 0, 0])
    side /= np.linalg.norm(side)
    up = np.cross(axis, side)
    out = [ring(c + axis * h, R, r, axis, col) for h in (-r * .9, r * .9)]
    for i in range(bolts):
        o = side * np.cos(i * 2 * np.pi / bolts) + up * np.sin(i * 2 * np.pi / bolts)
        out.append(cap(c + o * (R + r * .8), c + o * (R + r * 1.7), r * .42, r * .36, col))
    return out


def slag(p, much, size):
    """Cooled plates: cells pushed out, seams sunk between them."""
    q = p * size + .35 * noise(p * .9)[:, None]
    base, first, second = np.floor(q), np.full(len(p), 9.), np.full(len(p), 9.)
    for i in np.ndindex(3, 3, 3):
        cell = base + np.array(i) - 1
        jitter = np.modf(np.sin(cell @ np.array([[127.1, 269.5, 113.5], [311.7, 183.3, 271.9], [74.7, 246.1, 124.6]])) * 43758.5)[0] * .5 + .5
        gap = np.linalg.norm(cell + jitter - q, axis=1)
        second = np.where(gap < first, first, np.minimum(second, gap))
        first = np.minimum(first, gap)
    return much * (np.exp(-((second - first) / .10) ** 2) - .35 * np.clip(second - first, 0, .6))


def blower():
    """Rooted muscle grown round an extraction pipe: lips, rows of teeth, a furnace for a throat."""
    r = np.random.default_rng(15)
    body = [cap((0, .5, .25), (0, 1.2, .1), .86, .74, 0, (1.05, 1, .95)), cap((0, 1.66, -.05), (0, 1.70, -.42), .56, .50, 0)]
    for i in range(16):
        a = i * 2 * np.pi / 16
        body += twist((np.cos(a) * .98, .18, .25 + np.sin(a) * .92), (np.cos(a) * .50, 1.95 - .25 * np.sin(a), -.05 + np.sin(a) * .42), .125, (a, 2.2, .16), i % 3 == 0)
    for i in range(13):
        a = .15 + i * 5.9 / 13
        far = r.uniform(1.35, 1.75)
        foot = np.array((np.cos(a) * far, .03, .25 + np.sin(a) * far * .9))
        body += twist((np.cos(a) * .85, .42, .25 + np.sin(a) * .8), foot, .17, (a, 3, .10), 0) + [cap(foot, foot + (np.cos(a) * .22, -.02, np.sin(a) * .2), .10, .03, 3)]
    # The lips, swollen and split, folded back over the rim.
    for i in range(18):
        a = i * 2 * np.pi / 18
        body.append(cap((np.cos(a) * .47, 1.69 + np.sin(a) * .47, -.72), (np.cos(a + .25) * .44, 1.69 + np.sin(a + .25) * .44, -.84), .105 + .02 * (i % 2), .085, 1))
    teeth = []
    for n, z, R, long in ((20, -.80, .40, .17), (17, -.66, .37, .15)):
        for i in range(n):
            a = i * 2 * np.pi / n
            if np.sin(a) > -.35:
                teeth.append(cap((np.cos(a) * R, 1.69 + np.sin(a) * R, z), (np.cos(a) * (R - long), 1.69 + np.sin(a) * (R - long), z - .07), .032, .006, 2))
    for i in range(9):
        a = .15 + i * 2.85 / 8
        foot = np.array((np.cos(a) * .62, 1.62, .22 + np.sin(a) * .42))
        tip = foot * (1.3, 1, 1.3) + (0, r.uniform(.55, 1.0), .15)
        body += twist(foot, tip, .10, (a, 2, .07), 3, 6)
    for s in (-1, 1):
        body += [cap((s * .62, .95, .62), (s * 1.02, 1.30, .98), .125, .125, 4), cap((s * 1.02, 1.30, .98), (s * 1.12, 2.15, 1.10), .125, .125, 4)] + collar((s * .84, 1.12, .80), .155, .036, (s * .40, .35, .36), 4) + collar((s * 1.08, 1.75, 1.05), .155, .036, (s * .10, .85, .12), 4)
    hole = [cap((0, 1.69, -.35), (0, 1.69, -.62), .26, .36), cap((0, 1.69, -.62), (0, 1.69, -1.4), .37, .42)]
    hide = lambda p: slag(p, .030, 5.5) * np.clip(1.5 - np.abs(p[:, 1] - .7), .25, 1) + .008 * np.sin(p[:, 1] * 46 + 6 * noise(p * .5))
    glow = {"at": (0, 1.68, -.5), "add": [cap((0, 1.69, -.40), (0, 1.69, -.47), .25, .28, 5)], "rough": .03, "step": .05}
    jaw = [cap((-.36, 1.36, -.70), (0, 1.24, -.92), .12, .13, 1), cap((.36, 1.36, -.70), (0, 1.24, -.92), .12, .13, 1), cap((-.2, 1.30, -.62), (.2, 1.30, -.62), .15, .15, 1), cap((0, 1.33, -.62), (0, 1.36, -.98), .10, .055, 0, (1.5, .7, 1))]
    fangs = [cap((x, 1.36 - .10 * (1 - abs(x) / .4), -.78 - .22 * (1 - abs(x) / .4)), (x * .86, 1.56 - .06 * (1 - abs(x) / .4), -.80 - .20 * (1 - abs(x) / .4)), .034, .006, 2) for x in np.linspace(-.38, .38, 11)]
    sculpt("e15", ["4a3630", "7a4236", "b9a888", "241a18", "7d7a70", "ff7a2a"], {"Body": {"at": (0, 0, .2), "add": body, "crisp": teeth, "cut": hole, "fold": hide, "k": .035}, "Glow": glow, "Jaw": {"at": (0, 1.42, -.55), "add": jaw, "crisp": fangs, "k": .025, "step": .022, "fold": lambda p: .006 * np.sin(p[:, 0] * 90 + 5 * noise(p))}}, .034, .04, .012, .5, .34)


def guardian():
    """Three limbs under one ribcage, and a skull that hangs between the shoulders."""
    r = np.random.default_rng(16)
    body = [cap((0, 2.15, .12), (0, 2.70, 0), .46, .50, 0, (1.15, 1, 1)), cap((-.50, 2.95, .02), (.50, 2.95, .02), .27, .27, 0)]
    for s in (-1, 1):
        body += twist((0, 3.16, .15), (s * .66, 2.80, -.05), .17, (0, 2, .05)) + twist((s * .12, 3.05, -.28), (s * .62, 2.78, -.18), .12, (1, 2, .04), 1) + twist((s * .10, 2.86, -.42), (s * .58, 2.66, -.22), .13, (2, 2, .04), 1)
        # Ribs that no longer hold anything in.
        for i in range(6):
            arc = [(s * (.10 + .50 * np.sin(t)), 2.72 - .12 * i - .05 * t, .10 - .62 * np.cos(t - .35) * (1 - .05 * i)) for t in np.linspace(.12, 2.1, 7)]
            body += [cap(a, b, .042 - .003 * i, .042 - .003 * i, 2) for a, b in zip(arc, arc[1:])]
        body += twist((s * .22, 2.0, .05), (s * .34, 2.55, .32), .13, (0, 2, .05), 1)
    teeth = []
    # Neck and skull, thrust forward.
    body += twist((0, 2.98, -.10), (0, 3.02, -.60), .17, (0, 3, .03), 1) + [cap((0, 3.10, -.66), (0, 3.06, -.84), .185, .150, 2, (.92, 1, 1)), cap((0, 2.97, -.92), (0, 2.90, -1.00), .085, .070, 2)]
    for s in (-1, 1):
        body += [cap((s * .055, 3.125, -.985), (s * .145, 3.12, -.90), .030, .030, 2), cap((s * .15, 3.04, -.86), (s * .09, 2.97, -.97), .030, .026, 2), cap((s * .13, 2.98, -.72), (s * .085, 2.83, -.93), .040, .034, 2), cap((s * .085, 2.83, -.93), (0, 2.80, -1.00), .036, .036, 2)]
        teeth += [cap((s * (.018 + .030 * i), 2.885, -1.045 + .022 * i), (s * (.018 + .028 * i), 2.835, -1.040 + .022 * i), .0135, .008, 2) for i in range(3)]
        horn = [(s * .13, 3.20, -.72), (s * .27, 3.34, -.62), (s * .36, 3.40, -.42), (s * .37, 3.50, -.22)]
        body += [cap(a, b, u, v, 3) for a, b, u, v in zip(horn, horn[1:], (.062, .050, .034), (.050, .034, .008))]
    for i in range(9):
        z = -.30 + .085 * i
        body.append(cap((0, 3.17 - .035 * max(0, i - 4) ** 1.6, z), (0, 3.36 - .035 * max(0, i - 4) ** 1.6 - .012 * i, z + .10), .060, .010, 3))
    for x, y, z in [(.35, 2.95, .18), (-.38, 2.92, .2), (.2, 2.72, .46), (-.22, 2.66, .46)]:
        body += twist((x, y, z), (x * 1.9, y + r.uniform(.3, .55), z + .32), .085, (x, 2, .04), 3, 6)
    eyes = [cap((s * .072, 3.075, -1.06), (s * .068, 3.075, -.90), .043) for s in (-1, 1)] + [cap((s * .014, 3.005, -1.07), (s * .014, 3.03, -.96), .015) for s in (-1, 1)] + [cap((0, 2.55, -.62), (0, 2.30, -.58), .19, .15)]
    glow = {"at": (0, 2.45, -.4), "add": [cap((0, 2.58, -.34), (0, 2.28, -.32), .16, .12, 5)] + [cap((s * .070, 3.075, -.945), (s * .070, 3.075, -.950), .022, .022, 5) for s in (-1, 1)], "rough": .012, "step": .018, "k": .02}
    hide = lambda p: slag(p, .020, 7) + .005 * np.sin(p[:, 1] * 70 + 6 * noise(p * .7))
    out = {"Body": {"at": (0, 2.3, 0), "add": body, "crisp": teeth, "cut": eyes, "fold": lambda p: hide(p) * np.where((p[:, 1] > 2.75) & (p[:, 2] < -.5), .12, 1), "k": .026, "step": .026}, "Glow": glow}
    for title, a in (("LeftLeg", 2.5), ("RightLeg", .64), ("BackLeg", 4.71)):
        c, z = np.cos(a), -np.sin(a)
        at = lambda R, y: np.array((c * R, y, z * R * .9 + .1))
        t = np.array((-z, 0, c))
        leg = twist(at(.40, 2.15), at(1.18, 1.78), .19, (0, 2, .05), 0) + twist(at(.45, 2.02), at(1.15, 1.62), .14, (2, 2, .05), 1) + [cap(at(1.18, 1.80), at(1.27, 1.62), .20, .19, 3)]
        leg += twist(at(1.25, 1.66), at(1.14, .42), .15, (0, 2.5, .04), 0) + twist(at(1.10, 1.60), at(1.06, .75), .11, (1, 2, .05), 1) + twist(at(1.16, .55), at(1.14, .16), .13, (0, 1, .01), 0, 4)
        leg += [box(at(1.37, 1.28), (.20, .46, .20), .05, 3, 0, 0), box(at(1.33, .82), (.18, .36, .18), .05, 3)] + collar(at(1.15, .50), .175, .040, (0, 1, 0), 4)
        for i in (-1, 0, 1):
            toe = at(1.20, .12) + t * .13 * i
            tip = at(1.52 - .06 * abs(i), .07) + t * .24 * i
            leg += [cap(toe, tip, .105, .070, 1), cap(tip, tip * (1.13, 0, 1.13) + (0, .012, 0), .060, .010, 3)]
        out[title] = {"at": at(.45, 2.15), "add": leg, "fold": hide}
    for side, s in (("Left", -1), ("Right", 1)):
        arm = twist((s * .58, 2.86, -.05), (s * 1.04, 2.22, -.42), .17, (0, 2, .05), 0) + twist((s * .66, 2.70, -.16), (s * 1.02, 2.24, -.50), .12, (2, 2, .05), 1) + [cap((s * 1.04, 2.24, -.44), (s * 1.05, 2.14, -.50), .15, .15, 3)]
        arm += twist((s * 1.05, 2.18, -.47), (s * .88, 1.50, -.92), .145, (0, 2, .04), 0) + twist((s * .98, 2.10, -.46), (s * .84, 1.60, -.84), .10, (2, 2, .04), 1) + collar((s * .895, 1.56, -.88), .165, .036, (-s * .17, -.68, -.45), 4)
        # The fists have set into hammers of slag.
        arm += [box((s * .84, 1.36, -1.00), (.36, .34, .36), .07, 3, .3 * s, .2), box((s * .80, 1.14, -1.05), (.42, .26, .42), .06, 3, -.3 * s, -.15)] + [cap((s * (.68 + .085 * i), 1.24, -1.22), (s * (.68 + .085 * i), 1.10, -1.24), .055, .048, 3) for i in range(4)]
        out[side + "Arm"] = {"at": (s * .6, 2.75, -.1), "add": arm, "fold": hide}
    sculpt("e16", ["3d2d2d", "74443a", "b3a286", "211a1a", "6b645c", "ff5a22"], out, .027, .024, .006, .5, .30)


def singer(who):
    """The front of one person's head, eyes shut: points, faces, colour, and the way the mouth opens."""
    raw = (OUT.parents[2] / f"assets/models/personnes/{who}.glb").read_bytes()
    size = int.from_bytes(raw[12:16], "little")
    doc = json.loads(raw[20:20 + size])

    def table(index):
        a = doc["accessors"][index]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        def view(v, kind, count, more=0):
            return np.frombuffer(raw, kind, count, 28 + size + doc["bufferViews"][v].get("byteOffset", 0) + more)
        out = view(a["bufferView"], {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]], a["count"] * wide, a.get("byteOffset", 0)).reshape(-1, wide).copy() if "bufferView" in a else np.zeros((a["count"], wide), "<f4")
        if "sparse" in a:
            sp = a["sparse"]
            where = view(sp["indices"]["bufferView"], {5123: "<u2", 5125: "<u4", 5121: "u1"}[sp["indices"]["componentType"]], sp["count"])
            out[where] = view(sp["values"]["bufferView"], "<f4", sp["count"] * wide).reshape(-1, wide)
        return out
    skin = next(m for m in doc["meshes"] if m["name"] == "Corps")
    part = next(p for p in skin["primitives"] if doc["materials"][p["material"]]["name"].startswith("peau_"))
    pos, uv, tri = (table(i) for i in (part["attributes"]["POSITION"], part["attributes"]["TEXCOORD_0"], part["indices"]))
    move = {n: table(t["POSITION"]) for n, t in zip(skin["extras"]["targetNames"], part["targets"])}
    # The picture's seams split points the sculpture wants whole.
    _, first, same = np.unique((pos * 8192).round().astype(int), axis=0, return_index=True, return_inverse=True)
    pos, uv, tri = pos[first].astype(float), uv[first], same.ravel()[tri.reshape(-1, 3)]
    move = {n: m[first].astype(float) for n, m in move.items()}
    top, front = pos[:, 1].max(), pos[pos[:, 1] > pos[:, 1].max() - .2][:, 2].min()
    pos = pos + .94 * move["Clin"] + .30 * move["Rond"] + .20 * move["Douleur"]
    keep = (pos[:, 1] > top - .275) & (pos[:, 2] < front + .135)
    tri = tri[keep[tri].all(1)]
    tri = tri[(tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])]
    used, at = np.unique(tri, return_inverse=True)
    dark = (uv[used, 0] > .764) & (uv[used, 1] > .863)
    middle = np.array([0, top - .125, front + .10])
    full, sing = pos[used] - middle, (.62 * move["Ouvre"] + .30 * move["Rond"])[used]
    # Seen from the floor below: a quarter of a portrait's triangles is enough.
    small, faces = fast_simplification.simplify(full.astype("f4"), at.reshape(-1, 3).astype("i4"), target_count=1400)
    near = np.concatenate([np.linalg.norm(full - p, axis=1).argmin(keepdims=True) for p in small])
    return small.astype(float), faces, dark[near], sing[near]


def choir():
    """A trunk of braided muscle. The people it kept lean out of it, eyes shut, and sing."""
    r = np.random.default_rng(6)
    R = lambda y: 1.02 - .30 * np.clip(y / 3.2, 0, 1) + .34 * np.clip((y - 4.4) / 2.0, 0, 1) ** 2
    add = [cap((0, 0, 0), (0, 4.4, 0), .84, .52), cap((0, 4.4, 0), (0, 6.3, 0), .52, .74)]
    for i in range(15):
        a = i * 2 * np.pi / 15
        last = None
        for y in np.linspace(.1, 6.5, 17):
            w = a + .42 * y + .12 * np.sin(y * 2.1 + i)
            p = np.array([np.cos(w) * (R(y) - .10), y, np.sin(w) * (R(y) - .10)])
            if last is not None:
                add.append(cap(last, p, .115 + .03 * np.sin(y * 3 + i), .115 + .03 * np.sin(y * 3 + .4 + i), i % 3 == 0))
            last = p
    # Roots, and the ragged rim it breathes through.
    for i in range(11):
        a = i * 2 * np.pi / 11 + .2
        far = r.uniform(2.0, 2.9)
        foot = np.array([np.cos(a) * far, .02, np.sin(a) * far])
        add += twist((np.cos(a) * .72, .75, np.sin(a) * .72), foot, .24, (a, 3, .12), i % 2) + [cap(foot, foot * 1.22, .11, .02)]
    for i in range(14):
        a = i * 2 * np.pi / 14
        add.append(cap((np.cos(a) * .92, 6.35, np.sin(a) * .92), (np.cos(a) * r.uniform(1.0, 1.35), r.uniform(6.6, 7.1), np.sin(a) * 1.1), .12, .015, 1))
    voices = [singer(who) for who in ("ana", "marc", "jeanne", "samuel", "mina", "veilleur", "sofia", "varga", "salome", "magasinier")]
    crowd = [[[], [], [], []] for _ in range(3)]
    placed = []
    for i in range(400):
        if len(placed) == 36:
            break
        y = r.uniform(.8, 5.9)
        a = r.uniform(np.pi * .98, np.pi * 2.02) if r.random() < .82 else r.uniform(0, np.pi)
        s = r.uniform(2.1, 4.2) if len(placed) > 5 else r.uniform(3.9, 4.6)
        out = np.array([np.cos(a), 0, np.sin(a)])
        at = out * (R(y) + .012 * s) + (0, y, 0)
        if any(np.linalg.norm(at - q) < .100 * (s + z) for q, z in placed):
            continue
        placed.append((at, s))
        # Heads thrown back, each towards the opening above.
        lift, roll = r.uniform(-.10, .38), r.uniform(-.35, .35)
        ahead = out + (0, 0, -.45) if out[2] < 0 else out
        ahead = ahead / np.linalg.norm(ahead) * np.cos(lift) + np.array([0, np.sin(lift), 0])
        side = np.cross(ahead, [0, 1, 0]); side /= np.linalg.norm(side)
        up = np.cross(side, ahead)
        side, up = side * np.cos(roll) + up * np.sin(roll), up * np.cos(roll) - side * np.sin(roll)
        turn = np.stack([side, up, -ahead]) * s
        pos, tri, dark, sing = voices[(len(placed) - 1) % len(voices)]
        # What holds a head: a neck of the same flesh, and folds closing round the face.
        root = out * (R(y) - .30) + (0, y - .28 * s, 0)
        add += [cap(root, at - ahead * .050 * s, .100 * s, .066 * s, 1), cap(at - ahead * .02 * s + up * .025 * s, at - ahead * .02 * s - up * .05 * s, .062 * s, .048 * s, 1)]
        for k in range(12):
            b, c = k * np.pi / 6, (k + 1) * np.pi / 6
            p, q = (at - ahead * (.012 + .014 * np.sin(3 * w + i)) * s + (side * np.cos(w) * .080 + up * (np.sin(w) * .112 - .005)) * s for w in (b, c))
            add.append(cap(p, q, .021 * s, .021 * s, k % 2))
        group = crowd[len(placed) % 3]
        start = sum(map(len, group[0]))
        group[0].append(pos @ turn + at)
        group[1].append(tri + start)
        # Skin turns into trunk before the cut edge is reached.
        edge = np.clip((np.maximum(np.hypot(pos[:, 0] / .078, (pos[:, 1] + .004) / .118), .55 + pos[:, 2] / .075) - .62) / .38, 0, 1)[:, None] ** 1.5
        tone = np.array([(.72, .58, .52), (.60, .47, .42), (.80, .68, .61), (.54, .43, .39)][len(placed) % 4]) * r.uniform(.85, 1.1)
        hollow = np.exp(-((np.abs(pos[:, 0]) - .032) ** 2 + (pos[:, 1] - .018) ** 2) / .0004) * .45
        rough = .5 + .5 * np.clip(noise(pos * 9 + i), -1, 1)
        group[2].append(np.where(dark[:, None], (.035, .006, .004), (tone * (1 - edge) + np.array((.44, .34, .31)) * edge) * ((1 - hollow) * (.72 + .28 * rough))[:, None]) ** 2.2)
        group[3].append(sing @ turn)
    body = lighten(mesh(add, .058, .035, .010, fold=lambda p: .010 * np.sin(p[:, 1] * 38 + 5 * noise(p * .6))), .30)
    nodes = [("Body", np.zeros(3), body, paint(add, ["6a544d", "94776c"], body[0], body[1], .5))]
    for i, (pos, tri, color, sing) in enumerate(crowd):
        pos, tri = np.concatenate(pos), np.concatenate(tri)
        flat = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
        normal = np.zeros_like(pos)
        for corner in tri.T:
            np.add.at(normal, corner, flat)
        nodes.append((f"Voix{i + 1}", np.zeros(3), (pos, normal / np.maximum(np.linalg.norm(normal, axis=1), 1e-12)[:, None], tri), np.concatenate(color), ("Chant", np.concatenate(sing))))
    write("e10", nodes)


def spanner():
    """The Foreman's pipe wrench, held where its handle begins: it points away from the hand."""
    steel = [cap((0, 0, .10), (0, 0, -.30), .016, .019, 0, (.62, 1, 1)), box((0, .004, -.335), (.026, .066, .075), .008), cap((0, .030, -.36), (0, .046, -.455), .017, .013, 0, (.8, 1, 1)), box((0, .034, -.452), (.024, .060, .026), .005)]
    jaw = [cap((0, -.034, -.30), (0, -.034, -.415), .010, .010, 1), box((0, -.018, -.418), (.022, .052, .024), .005, 1)] + [ring((0, -.034, z), .013, .0035, (0, 0, 1), 1) for z in np.linspace(-.375, -.325, 5)]
    eye = [ring((0, 0, .112), .015, .007, (1, 0, 0), 0)]
    sculpt("cle", ["8d8c86", "5d5a55"], {"Cle": {"at": (0, 0, 0), "add": steel + eye, "crisp": jaw}}, .0052, .006, .0006, .55, .45)


def scenery():
    # Saloon car, about 4.3 m. Glass and tyres come from the vertex colours.
    car = [box((0, .62, 0), (1.72, .44, 4.2), .08, 0), box((0, .74, -.1), (1.66, .34, 3.7), .07, 0), box((0, 1.08, .25), (1.40, .46, 1.9), .09, 1), box((0, 1.33, .28), (1.34, .07, 1.5), .03, 0)]
    car += [cap((s * .70, .9, z0), (s * .64, 1.33, z1), .035, .035, 0) for s in (-1, 1) for z0, z1 in ((-.68, -.42), (.3, .3), (1.18, 1.0))]
    car += [box((s * .55, .72, z), (.36, .13, .06), .02, c) for s in (-1, 1) for z, c in ((-2.09, 3), (2.09, 4))] + [box((0, .42, z), (1.6, .16, .12), .04, 2) for z in (-2.08, 2.08)]
    wheels = [ring((s * .78, .33, z), .22, .115, (1, 0, 0), 2) for s in (-1, 1) for z in (-1.32, 1.3)] + [cap((s * .72, .33, z), (s * .83, .33, z), .14, .14, 5) for s in (-1, 1) for z in (-1.32, 1.3)]
    arches = [cap((s * .55, .33, z), (s * 1.0, .33, z), .40) for s in (-1, 1) for z in (-1.32, 1.3)]
    sculpt("voiture", ["d9d9d9", "1c262b", "16181a", "f4efdc", "7d1f1a", "9aa0a3"], {"Body": {"at": (0, 0, 0), "add": car, "cut": arches, "k": .015}, "Wheels": {"at": (0, 0, 0), "add": wheels, "k": .008}}, .04, .012, 0, .12)
    # Palm: ringed trunk, eleven drooping fronds.
    trunk = [cap((.22 * np.sin(i * .16), i * .3, 0), (.22 * np.sin(i * .16 + .16), i * .3 + .27, 0), .135 - .004 * i, .105 - .004 * i) for i in range(16)]
    trunk_mesh = mesh(trunk, .04, .012, .01)
    # Fronds are thin blades, so they are drawn directly, both faces.
    top = np.array([.22 * np.sin(2.56), 4.75, 0])
    pos, normal, tri = [], [], []

    def blade(a, b, c, e):
        for order in ((a, b, c, e), (e, c, b, a)):
            n = np.cross(order[1] - order[0], order[2] - order[0])
            k = len(pos)
            pos.extend(order)
            normal.extend([n / max(np.linalg.norm(n), 1e-9)] * 4)
            tri.extend([[k, k + 1, k + 2], [k, k + 2, k + 3]])
    for i in range(15):
        a, lift = i * 2.4, .62 - .055 * i
        d = np.array([np.cos(a), 0, np.sin(a)])
        t = np.array([-d[2], 0, d[0]])
        spine = [top + d * (.17 * j) + np.array([0, lift * .17 * j - .0125 * j * j, 0]) for j in range(16)]
        for j in range(15):
            w = .022 * (1 - j / 17)
            blade(spine[j] - t * w, spine[j + 1] - t * w, spine[j + 1] + t * w, spine[j] + t * w)
            if j > 1:
                long = .62 * np.sin(np.pi * (j + 1.5) / 17.5) + .06
                for q in (-1, 1):
                    tip = spine[j] + t * q * long + d * .30 * long - np.array([0, .34 * long, 0])
                    mid = (spine[j] + tip) * .5
                    blade(spine[j], mid - d * .038 + np.array([0, .03, 0]), tip, mid + d * .038 + np.array([0, .03, 0]))
    pos, normal, tri = np.array(pos), np.array(normal), np.array(tri)
    shade = .75 + .25 * np.clip(noise(pos * 2.0) + .5, 0, 1)
    green = np.clip(np.array([.33, .47, .22]) * shade[:, None], 0, 1) ** 2.2
    write("palmier", [("Body", np.zeros(3), trunk_mesh, paint(trunk, ["7a6248"], trunk_mesh[0], trunk_mesh[1], .4)), ("Leaves", np.zeros(3), (pos, normal, tri), green)])
    sculpt("concretion", ["ffffff"], {"Body": {"at": (0, 0, 0), "add": [cap((0, -.1, 0), (.03, 1.5, .02), .38, .05), cap((.3, -.1, .12), (.33, .7, .14), .22, .04), cap((-.24, -.1, -.2), (-.27, .95, -.18), .24, .04), cap((.05, -.1, -.35), (.05, .35, -.36), .2, .06)]}}, .035, .06, .022, .35)
    sculpt("aiguille", ["ffffff"], {"Body": {"at": (0, 0, 0), "add": [cap((0, -.5, 0), (.7, 7.5, .3), 1.3, .08), cap((.9, -.5, .7), (1.9, 4.4, 1.2), .8, .06), cap((-1.0, -.5, -.3), (-1.7, 3.2, -.5), .7, .05), cap((.2, 2.6, .1), (-.9, 4.6, .2), .35, .03)]}}, .16, .22, .11, .4)
    arch = []
    for i in range(12):
        a, b = np.pi * i / 12, np.pi * (i + 1) / 12
        arch.append(cap((-4.2 * np.cos(a), 5.2 * np.sin(a) ** .8 if i else -.6, .3 * np.sin(3 * a)), (-4.2 * np.cos(b), 5.2 * np.sin(b) ** .8 if i < 11 else -.6, .3 * np.sin(3 * b)), .95 - .4 * np.sin(a), .95 - .4 * np.sin(b)))
    arch += [cap((-4.2 * np.cos(a), 5.2 * np.sin(a) ** .8, 0), (-5.4 * np.cos(a), 6.6 * np.sin(a) ** .8, .5), .22, .02) for a in (.7, 1.1, 1.5, 1.95, 2.4)]
    sculpt("arche", ["ffffff"], {"Body": {"at": (0, 0, 0), "add": arch}}, .15, .18, .09, .4)


def drum(c, r, h, r2=None, col=0, edge=.02, flat=(1, 1)):
    """Upright turned piece standing on c, optionally tapered or oval."""
    c, r2 = np.array(c, float), r if r2 is None else r2

    def d(p):
        q = p - c
        y = q[:, 1]
        rad = np.hypot(q[:, 0] / flat[0], q[:, 2] / flat[1])
        side = (rad - (r + (r2 - r) * np.clip(y / h, 0, 1))) * min(flat) + edge
        end = np.abs(y - h / 2) - h / 2 + edge
        return np.hypot(np.maximum(side, 0), np.maximum(end, 0)) + np.minimum(np.maximum(side, end), 0) - edge
    m = max(r, r2)
    return d, col, c - (m * flat[0], 0, m * flat[1]), c + (m * flat[0], h, m * flat[1])


def piece(name, palette, step, k=.012, grime=.18, rough=0.0, **parts):
    """A piece of furniture: every part turns with the whole, so pivots stay at 0."""
    sculpt(name, palette, {t: {"at": (0, 0, 0), "add": a} for t, a in parts.items()}, step, k, rough, grime, .22)


def furniture():
    # Hospital bed, head towards +Z.
    bed = [box((0, .52, 0), (.92, .14, 1.96), .06, 0), box((0, .60, -.25), (.95, .07, 1.35), .035, 1), box((0, .66, .68), (.6, .12, .36), .055, 0), box((0, .40, 0), (.9, .06, 1.9), .02, 2)]
    bed += [box((0, .66, s * 1.02), (.94, .46, .05), .025, 3) for s in (-1, 1)] + [cap((x, .36, z), (x, .10, z), .03, .03, 2) for x in (-.4, .4) for z in (-.82, .82)] + [cap((x - .02, .06, z), (x + .02, .06, z), .055, .055, 4) for x in (-.4, .4) for z in (-.82, .82)]
    bed += [cap((s * .49, .84, -.45), (s * .49, .84, .45), .018, .018, 2) for s in (-1, 1)] + [cap((s * .49, .84, z), (s * .49, .5, z), .014, .014, 2) for s in (-1, 1) for z in (-.45, 0, .45)]
    piece("lit", ["dde3df", "8fb3aa", "9aa3a5", "c9d4cf", "2b2e30"], .03, .010, .16, Body=bed)
    # Club chair, back towards +Z.
    chair = [box((0, .30, -.02), (.78, .26, .74), .09, 0), box((0, .45, -.06), (.56, .14, .60), .06, 1), box((0, .62, .34), (.80, .66, .20), .09, 0)]
    chair += [cap((s * .40, .56, -.32), (s * .40, .60, .30), .095, .10, 0) for s in (-1, 1)] + [box((s * .40, .36, -.02), (.16, .36, .68), .06, 0) for s in (-1, 1)] + [cap((x, .16, z), (x * 1.04, .02, z * 1.04), .035, .02, 2) for x in (-.33, .33) for z in (-.3, .32)]
    piece("fauteuil", ["ffffff", "dcd6cc", "3a261a"], .028, .02, .25, Body=chair)
    # Bentwood dining chair.
    seat = [drum((0, .43, 0), .21, .05, .21, 1, .02)] + [cap((x, .44, z), (x * 1.2, .01, z * 1.2), .02, .014, 0) for x in (-.15, .15) for z in (-.15, .15)] + [cap((s * .17, .44, .16), (s * .15, .92, .24), .018, .016, 0) for s in (-1, 1)]
    seat += [cap((-.15, .92, .24), (0, .97, .26), .018, .018, 0), cap((0, .97, .26), (.15, .92, .24), .018, .018, 0)] + [cap((x, .5, .17), (x * .7, .93, .25), .010, .010, 0) for x in (-.07, 0, .07)] + [ring((0, .2, 0), .16, .011, (0, 1, 0), 0)]
    piece("chaise", ["4a2f1e", "7c2f2a"], .02, .008, .2, Body=seat)
    # Round table under its cloth, laid for people who left.
    pleats = [cap((np.cos(a) * .50, .70, np.sin(a) * .50), (np.cos(a) * .57, .06, np.sin(a) * .57), .05, .075, 0) for a in np.linspace(0, 2 * np.pi, 15)[:-1]]
    laid = [drum((0, .72, 0), .56, .05, .56, 0, .02), drum((0, .05, 0), .50, .68, .48, 0, .03)] + pleats
    laid += [drum((.27 * np.cos(a), .765, .27 * np.sin(a)), .115, .018, .125, 1, .006) for a in (.3, 2.3, 4.3)] + [drum((.40 * np.cos(a), .765, .40 * np.sin(a)), .03, .13, .036, 2, .008) for a in (.9, 2.9, 4.9)] + [drum((0, .765, 0), .05, .10, .035, 3, .01), cap((0, .85, 0), (0, 1.02, 0), .012, .010, 1)]
    piece("gueridon", ["d8cfb8", "eceae2", "a9c0bd", "a8843f"], .026, .010, .22, Body=laid)
    # Grand piano, keyboard towards -Z.
    grand = [box((-.05, .84, -.35), (1.44, .30, .62), .04, 0), drum((-.18, .69, .28), .56, .30, .56, 0, .04, (1, 1.25)), box((-.46, .84, .3), (.62, .30, 1.1), .06, 0), box((-.05, .80, -.74), (1.36, .07, .24), .02, 0), box((-.05, .845, -.75), (1.22, .03, .16), .008, 1)]
    grand += [box((-.60 + .049 * i, .868, -.71), (.022, .022, .10), .004, 0) for i in range(23) if i % 7 not in (2, 6)] + [cap((x, .70, z), (x, .06, z), .06, .035, 0) for x, z in ((-.62, -.5), (.52, -.5), (-.2, .72))] + [box((-.05, 1.12, -.30), (.7, .24, .03), .01, 0), box((-.05, 1.13, -.325), (.42, .2, .01), .004, 1)]
    lid = [box((-.20, 1.32, .38), (1.22, .045, 1.1), .02, 0, 0, .55)] + [cap((.36, .98, .1), (.22, 1.62, .15), .012, .012, 2)]
    piece("piano", ["1b1512", "e9e3d2", "b48a3e"], .026, .008, .1, Body=grand, Couvercle=lid)
    # Long-case clock, stopped at 02:17. Dial towards -Z.
    clock = [box((0, .22, 0), (.50, .44, .34), .02, 0), box((0, .92, 0), (.36, 1.05, .26), .015, 0), box((0, 1.70, 0), (.50, .52, .32), .02, 0), box((0, 1.98, 0), (.56, .07, .37), .02, 0), cap((0, 2.0, 0), (0, 2.14, 0), .09, .03, 1), box((0, .92, -.135), (.24, .86, .02), .008, 3)]
    clock += [cap((0, 1.70, -.155), (0, 1.70, -.168), .19, .19, 2, (1, 1, .12)), cap((0, 1.70, -.19), (.085, 1.735, -.19), .010, .007, 3), cap((0, 1.70, -.19), (.145, 1.69, -.19), .008, .005, 3), cap((0, 1.24, -.155), (0, .72, -.155), .010, .010, 1), cap((0, .70, -.156), (0, .70, -.162), .062, .062, 1, (1, 1, .3))]
    piece("horloge", ["4b2d1c", "b48a3e", "e8dfc6", "17110d"], .018, .006, .22, Body=clock)
    # Chandelier, hung from the origin.
    arms, flames = [cap((0, 0, 0), (0, -.55, 0), .018, .018, 0), drum((0, -.62, 0), .07, .12, .04, 0), cap((0, -.70, 0), (0, -1.0, 0), .06, .10, 0), cap((0, -1.08, 0), (0, -1.16, 0), .05, .02, 0)], []
    for a in np.linspace(0, 2 * np.pi, 9)[:-1]:
        c, z = np.cos(a), np.sin(a)
        way = [(.06, -.95), (.24, -1.10), (.44, -1.06), (.56, -.90)]
        arms += [cap((c * u[0], u[1], z * u[0]), (c * v[0], v[1], z * v[0]), .017, .015, 0) for u, v in zip(way, way[1:])] + [drum((c * .56, -.90, z * .56), .02, .03, .06, 0, .008), cap((c * .50, -1.16, z * .50), (c * .50, -1.23, z * .50), .016, .006, 1), cap((c * .3, -1.18, z * .3), (c * .3, -1.27, z * .3), .018, .006, 1)]
        flames.append(cap((c * .56, -.84, z * .56), (c * .56, -.74, z * .56), .024, .018, 2))
    piece("lustre", ["b48a3e", "d9e4e4", "ffdca0"], .018, .008, .15, Body=arms, Glow=flames)
    # Infusion stand.
    piece("potence", ["a9b1b3", "cfe0da", "2b2e30"], .016, .006, .1, Body=[cap((0, .08, 0), (0, 1.92, 0), .014, .012, 0), cap((-.18, 1.92, 0), (.18, 1.92, 0), .010, .010, 0), box((.17, 1.68, 0), (.13, .26, .05), .022, 1), box((-.17, 1.72, 0), (.12, .20, .05), .022, 1), cap((.17, 1.55, 0), (.05, 1.0, .05), .006, .006, 1), box((0, 1.12, .03), (.17, .24, .11), .02, 0), box((0, 1.15, -.03), (.12, .08, .02), .004, 2)] + [cap((0, .10, 0), (.27 * np.cos(a), .06, .27 * np.sin(a)), .014, .012, 0) for a in np.linspace(0, 6.28, 6)[:-1]] + [cap((.27 * np.cos(a) - .012, .035, .27 * np.sin(a)), (.27 * np.cos(a) + .012, .035, .27 * np.sin(a)), .032, .032, 2) for a in np.linspace(0, 6.28, 6)[:-1]])
    # Exposure ring: the machine of the clinic. The couch slides through along Z.
    shell = [ring((0, 1.32, 0), .92, .30, (0, 0, 1), 0), box((0, .22, 0), (1.9, .44, .74), .12, 0), box((0, .46, -.2), (.62, .12, 2.9), .05, 1), box((0, .54, -.2), (.54, .06, 2.7), .028, 2), box((0, .22, -1.15), (.42, .44, .5), .06, 0), box((0, .61, .86), (.4, .10, .3), .045, 2)] + [box((s * 1.02, 1.2, -.24), (.2, .3, .05), .02, 3) for s in (-1, 1)]
    halo = [ring((0, 1.32, z), .655, .022, (0, 0, 1), 4) for z in (-.17, .17)]
    piece("anneau", ["dfe6e3", "a8b3b2", "6f9d93", "20282b", "8effe0"], .036, .02, .12, Body=shell, Glow=halo)
    # Playground slide, high end towards +Z.
    run = [(1.35, .85), (1.28, .55), (.92, .1), (.52, -.45), (.24, -.95), (.18, -1.3)]
    slide = [cap((x, u[0], u[1]), (x, v[0], v[1]), .035, .035, 0) for u, v in zip(run, run[1:]) for x in np.linspace(-.22, .22, 8)] + [cap((s * .27, u[0] + .13, u[1]), (s * .27, v[0] + .13, v[1]), .045, .045, 1) for u, v in zip(run, run[1:]) for s in (-1, 1)] + [cap((s * .27, u[0] + .05, u[1]), (s * .27, v[0] + .05, v[1]), .035, .035, 0) for u, v in zip(run, run[1:]) for s in (-1, 1)]
    slide += [box((0, 1.33, 1.05), (.62, .06, .5), .02, 2)] + [cap((s * .28, 0, 1.3), (s * .28, 1.9, 1.25), .03, .03, 1) for s in (-1, 1)] + [cap((s * .28, 0, .8), (s * .28, 1.9, .85), .03, .03, 1) for s in (-1, 1)] + [cap((-.28, y, 1.29), (.28, y, 1.29), .022, .022, 2) for y in (.28, .56, .84, 1.12)] + [cap((s * .28, 1.88, .85), (s * .28, 1.88, 1.25), .028, .028, 1) for s in (-1, 1)] + [cap((s * .25, .18, -1.15), (s * .25, .0, -1.2), .03, .03, 1) for s in (-1, 1)]
    piece("toboggan", ["d9a92e", "b8402f", "3f7f86"], .028, .012, .28, Body=slide)
    # A telephone handset at the end of its cord, hung from the origin.
    cord = [cap((.022 * np.cos(i * 2.1), -.055 * i, .022 * np.sin(i * 2.1)), (.022 * np.cos(i * 2.1 + 2.1), -.055 * i - .055, .022 * np.sin(i * 2.1 + 2.1)), .007, .007, 0) for i in range(24)]
    grip = [cap((0, -1.36, 0), (0, -1.54, .025), .022, .022, 0), cap((0, -1.54, .025), (0, -1.60, .0), .024, .03, 0), cap((0, -1.60, -.01), (0, -1.60, -.05), .045, .052, 0), cap((0, -1.35, -.01), (0, -1.35, -.05), .045, .052, 0), cap((0, -1.60, -.095), (0, -1.60, -.10), .036, .036, 1), cap((0, -1.35, -.095), (0, -1.35, -.10), .036, .036, 1)]
    piece("combine", ["17181a", "6b6d6c"], .012, .006, .1, Body=cord + grip)
    # Listening horn on a post: ear and mouth of the old stations. Opens towards -Z.
    bell = [cap((0, 1.30 + .02 * i, .42 - .11 * i), (0, 1.32 + .02 * i, .31 - .11 * i), .05 + .036 * i + .0045 * i * i, .055 + .042 * i + .006 * i * i, 0) for i in range(8)]
    mouth = [cap((0, 1.40 + .02 * i, -.52 - .1 * i), (0, 1.42 + .02 * i, -.62 - .1 * i), .34 + .1 * i, .42 + .1 * i) for i in range(3)]
    post = [drum((0, 0, .1), .42, .16, .34, 1, .03), drum((0, .14, .1), .15, 1.0, .10, 1, .02), ring((0, .62, .1), .14, .035, (0, 1, 0), 2), ring((0, 1.0, .1), .13, .03, (0, 1, 0), 2), cap((0, 1.1, .1), (0, 1.32, .3), .07, .07, 2)]
    sculpt("pavillon", ["8d6a3c", "57504a", "a9804a"], {"Body": {"at": (0, 0, 0), "add": bell + post, "cut": mouth}}, .035, .02, .006, .5, .25)
    # Bath-house column, 6 m, with a shell capital.
    shaft = [drum((0, 0, 0), .46, .34, .42, 1, .04), drum((0, .3, 0), .33, 5.1, .29, 0, .02), ring((0, .42, 0), .34, .05, (0, 1, 0), 2), ring((0, 5.3, 0), .31, .045, (0, 1, 0), 2), drum((0, 5.35, 0), .30, .5, .58, 1, .04), drum((0, 5.82, 0), .64, .18, .64, 1, .03)] + [ring((0, y, 0), .327 - .008 * y, .012, (0, 1, 0), 3) for y in np.arange(.9, 5.2, .45)] + [cap((np.cos(a) * .32, 5.4, np.sin(a) * .32), (np.cos(a) * .58, 5.78, np.sin(a) * .58), .035, .06, 2) for a in np.linspace(0, 6.28, 13)[:-1]]
    piece("colonne", ["7fa595", "c9bfa4", "b8894c", "4c6f63"], .05, .015, .38, .004, Body=shaft)
    # Broken lump of the tower: slab, columns, twisted bars.
    lump = [box((0, 0, 0), (3.2, .42, 2.4), .04, 0, .3), box((-.7, -.65, .2), (.5, 1.2, .5), .04, 0, .5), box((.9, .45, -.3), (1.4, .7, .3), .03, 1, .9)] + [cap((x, 0, z), (x * 1.5, -.5 - .3 * abs(z), z * 1.6), .022, .018, 2) for x, z in ((-1.5, -.8), (-1.2, .9), (1.4, .7), (1.6, -.5), (.6, 1.2), (-.2, -1.2))]
    piece("morceau", ["8b8a84", "7d8f97", "5a3a26"], .055, .02, .5, .03, Body=lump)


def mountain():
    # Expedition tent: opening towards -Z.
    tent = [cap((x0, y0, z), (x1, y1, z), .05, .05, 0) for z in np.linspace(-1.3, 1.3, 27) for x0, y0, x1, y1 in ((-1.25, .02, -.95, 1.1), (-.95, 1.1, 0, 1.75), (0, 1.75, .95, 1.1), (.95, 1.1, 1.25, .02))]
    tent += [cap((-1.2 + .1 * i, .02, 1.3), (-1.2 + .1 * i, 1.75 - abs(-1.2 + .1 * i) * .72 - max(0, abs(-1.2 + .1 * i) - .95) * 2.2, 1.3), .05, .05, 0) for i in range(25)]
    tent += [cap((x0, y0, z), (x1, y1, z), .065, .065, 1) for z in (-1.32, 0, 1.32) for x0, y0, x1, y1 in ((-1.28, .02, -.98, 1.12), (-.98, 1.12, 0, 1.79), (0, 1.79, .98, 1.12), (.98, 1.12, 1.28, .02))] + [cap((s * 1.25, .5, z), (s * 2.0, .0, z * 1.15), .012, .012, 2) for s in (-1, 1) for z in (-1.2, 1.2)]
    piece("tente", ["c9622a", "3a3f42", "d8d2c0"], .055, .02, .25, Body=tent)
    # Mountain pine, built like the palm: a trunk and drooping blades.
    pos, normal, tri, r = [], [], [], np.random.default_rng(12)
    for i in range(170):
        y = .8 + 5.6 * (i / 170) ** .9
        a, long = i * 2.399, (1.55 * (1 - (y - .8) / 5.9) + .12) * r.uniform(.8, 1.15)
        d, t = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
        base, tip = np.array([0, y, 0]), np.array([0, y - .34 * long, 0]) + d * long
        mid = (base + tip) / 2 + np.array([0, .10 * long, 0])
        for order in ((base, mid - t * .30 * long, tip, mid + t * .30 * long), (mid + t * .30 * long, tip, mid - t * .30 * long, base)):
            k = len(pos)
            pos.extend(order)
            normal.extend([(np.array([0, .8, 0]) + d * .6)] * 4)
            tri.extend([[k, k + 1, k + 2], [k, k + 2, k + 3]])
    pos, normal, tri = np.array(pos), np.array(normal), np.array(tri)
    snow = np.clip((noise(pos * 1.3) + .35) * 1.6, 0, 1)[:, None] * np.clip(np.hypot(pos[:, 0], pos[:, 2]) * 1.4, 0, 1)[:, None]
    tint = np.clip(np.array([.14, .23, .17]) * (1 - snow) + np.array([.82, .86, .90]) * snow, 0, 1) ** 2.2
    trunk = [cap((0, 0, 0), (.04, 6.5, 0), .15, .02, 0)]
    bark = mesh(trunk, .06, .012, .012)
    write("sapin", [("Body", np.zeros(3), bark, paint(trunk, ["4a382b"], bark[0], bark[1], .5)), ("Leaves", np.zeros(3), (pos, normal, tri), tint)])
    sculpt("cairn", ["ffffff"], {"Body": {"at": (0, 0, 0), "add": [cap((r.uniform(-.05, .05), .1 + .135 * i, r.uniform(-.05, .05)), (r.uniform(-.09, .09), .1 + .135 * i, r.uniform(-.09, .09)), .30 - .033 * i, .28 - .033 * i, 0, (1.2, .5, 1)) for i in range(7)]}}, .035, .012, .012, .3, .25)
    mast = [cap((0, 0, 0), (0, 3.4, 0), .035, .025, 0)] + [cap((0, 2.3, 0), (np.cos(a) * 1.2, .02, np.sin(a) * 1.2), .010, .010, 0) for a in (.4, 2.5, 4.6)] + [cap((-.4, 2.9 + .15 * i, 0), (.4, 2.9 + .15 * i, 0), .012, .012, 0) for i in range(3)] + [box((0, 1.1, .12), (.34, .44, .2), .03, 1), box((0, 1.16, .0), (.24, .18, .02), .006, 2)]
    piece("relais", ["b8bfc0", "d06b34", "16201f"], .025, .008, .15, Body=mast)
    # Great drum of the forgotten station: a rotor sunk in its cradle.
    wheel = [ring((0, 1.7, 0), 1.35, .22, (0, 0, 1), 0), ring((0, 1.7, -.45), 1.15, .12, (0, 0, 1), 1), ring((0, 1.7, .45), 1.15, .12, (0, 0, 1), 1), cap((0, 1.7, -1.1), (0, 1.7, 1.1), .24, .24, 1)] + [cap((0, 1.7, 0), (1.3 * np.cos(a), 1.7 + 1.3 * np.sin(a), 0), .10, .07, 1) for a in np.linspace(0, 6.28, 7)[:-1]]
    cradle = [box((0, .2, 0), (3.2, .4, 1.8), .06, 2)] + [box((0, .95, z), (.7, 1.5, .26), .05, 2) for z in (-.95, .95)]
    piece("rotor", ["7c4b2c", "5d6668", "6a6c66"], .06, .02, .5, .008, Body=cradle, Wheel=wheel)


def arms():
    """Other tools for the same four jobs. A node is one material, named after it
    (scripts/loadout.gd); the handle stands on Y as in rescue_asset_catalog.gd."""
    global OUT
    keep, OUT = OUT, OUT.parents[2] / "assets/models/outils"
    P, A, C, B, L = "Peinture", "Acier", "Caoutchouc", "Bois", "Laiton"

    def tool(name, step=.0032, k=.004, **parts):
        nodes = []
        for title, add in parts.items():
            m = lighten(mesh(add, step, k), .16)
            nodes.append((title, np.zeros(3), m, np.ones((len(m[0]), 3))))
        write(name, nodes)

    def rings(ys, r, t=.0035, x=0.0):
        return [ring((x, y, 0), r, t, (0, 1, 0)) for y in ys]
    grip = lambda a, b, r: [cap((0, a, 0), (0, b, 0), r, r, 0, (1, 1, .84))] + rings(np.arange(a + .015, b, .022), r * .93, .0032)
    # Sledge: a square head with worn faces on a glass-fibre handle.
    tool("masse", **{P: [cap((0, .30, 0), (0, .74, 0), .0165, .0175, 0, (1, 1, .82)), box((0, .765, 0), (.050, .050, .048), .008)],
                     A: [box((0, .800, 0), (.128, .062, .062), .010), box((-.070, .800, 0), (.020, .054, .054), .008), box((.070, .800, 0), (.020, .054, .054), .008), drum((0, .828, 0), .016, .012, .012, edge=.003)],
                     C: grip(.02, .32, .0190) + [cap((0, .012, 0), (0, .020, 0), .024, .021)]})
    # Pick mattock: a drawn point, a flat adze, an ash handle that flares at the eye.
    arc = lambda x: .800 - 1.55 * x * x
    pick = [cap((x, arc(x), 0), (x + .02, arc(x + .02), 0), .0155 - .056 * (x - .02), .0155 - .056 * x, 0, (1, 1, .9)) for x in np.arange(.02, .215, .02)]
    adze = [box((-x, arc(x) - .001, 0), (.030, .020 - .055 * x, .026 + .27 * x), .003, 0, 0, 3.1 * x) for x in np.arange(.03, .185, .018)]
    tool("pioche", k=.009, **{A: pick + adze + [box((0, .795, 0), (.062, .058, .046), .010)],
                      B: [cap((0, .02, 0), (0, .55, 0), .0165, .0160, 0, (1, 1, .80)), cap((0, .55, 0), (0, .83, 0), .0160, .0205, 0, (1, 1, .84)), cap((0, .012, 0), (0, .03, 0), .022, .018)],
                      P: [ring((0, .752, 0), .0215, .007, (0, 1, 0)), ring((0, .700, 0), .0185, .0045, (0, 1, 0)), ring((0, .30, 0), .0170, .0040, (0, 1, 0)), ring((0, .315, 0), .0170, .0040, (0, 1, 0))]})
    # Crowbar: hexagonal bar, swan neck, split claw.
    neck = [(-.062 * (1 - np.cos(a)), .735 + .062 * np.sin(a), 0) for a in np.linspace(0, 3.0, 13)]
    claw = [cap((-.124, .728, z * .5), (-.150, .678, z * 1.5), .0085, .0035) for z in (-.009, .009)]
    tool("pied_de_biche", **{A: [cap(a, b, .0125, .0125 if i < 11 else .010) for i, (a, b) in enumerate(zip(neck, neck[1:]))] + claw + [cap((0, .66, 0), (0, .74, 0), .0125), cap((0, .10, 0), (0, .05, 0), .0125, .012), box((0, .028, 0), (.034, .058, .010), .003)],
                             P: [cap((0, .10, 0), (0, .67, 0), .0145, .0145, 0)], C: grip(.24, .46, .0170)})
    # Wrecking bar: long, one chisel, one rolling heel, a striking collar.
    tool("barre_mine", **{A: [cap((0, .03, 0), (0, .60, 0), .0140), cap((0, .60, 0), (0, .88, 0), .0150, .0165), box((0, .915, 0), (.052, .075, .018), .004), box((0, .958, 0), (.062, .026, .008), .003), cap((.018, .846, 0), (.052, .862, 0), .014, .018), drum((0, .010, 0), .017, .035, .022, edge=.004)],
                          P: [drum((0, .640, 0), .026, .030, edge=.006), cap((0, .665, 0), (0, .80, 0), .0185, .0185)] + rings((.10, .12), .015, .004),
                          C: grip(.22, .52, .0185)})
    # Carbon dioxide: slim steel bottle and its black horn.
    tool("co2", **{P: [drum((0, .010, 0), .062, .420, edge=.03), drum((0, .40, 0), .058, .065, .024, edge=.012)],
                   A: [drum((0, .455, 0), .019, .055, edge=.004), box((.0, .500, 0), (.050, .030, .034), .006), cap((-.052, .530, 0), (.056, .550, 0), .0075), cap((-.056, .572, 0), (.050, .568, 0), .0070), cap((.034, .500, 0), (.048, .560, 0), .007)],
                   C: [cap((0, .495, -.020), (0, .485, -.072), .010), cap((0, .485, -.072), (0, .40, -.092), .0095), cap((0, .40, -.092), (0, .33, -.092), .013, .017), cap((0, .33, -.092), (0, .17, -.094), .017, .036), drum((0, .004, 0), .064, .020, edge=.005), cap((-.050, .572, 0), (.044, .569, 0), .0095)],
                   L: [ring((0, .468, 0), .021, .004, (0, 1, 0)), drum((.026, .492, -.016), .007, .018, edge=.002)]})
    # Water mist: wide pale bottle, gauge, short lance clipped to its side.
    tool("brouillard", **{P: [drum((0, .012, 0), .082, .400, edge=.045), box((0, .23, -.079), (.090, .130, .010), .004)],
                          A: [drum((0, .40, 0), .024, .075, edge=.004), box((0, .492, 0), (.054, .036, .038), .008), cap((-.052, .528, 0), (.058, .548, 0), .0075), cap((-.056, .572, 0), (.050, .568, 0), .0070), cap((.036, .495, 0), (.050, .558, 0), .007), cap((.098, .15, -.012), (.098, .37, -.012), .0085), drum((.098, .110, -.012), .015, .045, .010, edge=.003)],
                          C: [cap((.022, .485, 0), (.070, .470, -.006), .0085), cap((.070, .470, -.006), (.098, .430, -.012), .0085), cap((.098, .430, -.012), (.098, .34, -.012), .0095, .012), drum((0, .004, 0), .084, .026, edge=.008), cap((-.050, .572, 0), (.044, .569, 0), .0095)],
                          L: [ring((0, .492, -.022), .016, .0045, (0, 0, 1)), cap((0, .492, -.016), (0, .492, -.024), .015, .015, 0, (1, 1, .4))]})
    # Hydraulic shears: two hooked blades, a pinned yoke, a battery at the heel.
    jaw = lambda s: [cap((s * .018, .455, 0), (s * .062, .515, 0), .020, .017, 0, (1, 1, .55)), cap((s * .062, .515, 0), (s * .060, .575, 0), .017, .012, 0, (1, 1, .5)), cap((s * .060, .575, 0), (s * .016, .628, 0), .012, .005, 0, (1, 1, .5))]
    tool("cisaille", **{A: jaw(-1) + jaw(1) + [cap((0, .455, -.030), (0, .455, .030), .015), drum((0, .335, 0), .020, .100, edge=.004), box((0, .425, 0), (.060, .055, .044), .008)],
                        P: [drum((0, .235, 0), .036, .120, edge=.010), drum((0, .345, 0), .031, .040, .025, edge=.006), box((0, .046, .010), (.078, .072, .096), .010)],
                        C: grip(.085, .235, .0195) + [ring((.0, .290, 0), .037, .004, (0, 1, 0)), ring((.0, .310, 0), .037, .004, (0, 1, 0)), box((.0, .195, -.024), (.014, .040, .016), .005), box((0, .008, .010), (.082, .012, .100), .005)]})
    # Cut-off saw: a guarded disc on a gearbox, a long body to hold it by.
    disc = [drum((0, 0, 0), .064, .003, edge=.0008)]
    turned = [(lambda p, f=disc[0][0]: f(np.stack([p[:, 0], p[:, 2] + .040, p[:, 1] - .525], 1)), 0, np.array((-.068, .455, -.046)), np.array((.068, .595, -.032)))]
    tool("disqueuse", step=.0026, k=.003, **{A: turned + [cap((0, .525, -.048), (0, .525, .0), .010), box((0, .505, .004), (.052, .070, .050), .010)],
                           P: [drum((0, .225, 0), .031, .250, .029, edge=.008), box((0, .046, .012), (.072, .070, .100), .010)] + [ring((0, .525, -.040), .066, .008, (0, 0, 1))],
                           C: grip(.085, .235, .0200) + [cap((.026, .470, 0), (.105, .485, 0), .012, .014), box((0, .195, -.025), (.015, .050, .016), .005), box((0, .008, .012), (.076, .012, .104), .005)] + [ring((0, y, 0), .031, .003, (0, 1, 0)) for y in (.34, .355, .37, .385)]})
    OUT = keep


if __name__ == "__main__":
    # Names on the command line limit the work to those families.
    for make in (digger, blower, guardian, choir, spanner, scenery, furniture, mountain, arms):
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            make()
