"""Creatures and large scenery of the descent, sculpted from blended volumes.

    pip install numpy
    python3 tools/build_creatures.py

Each part is a signed distance field meshed on a grid (surface nets) and written
with its own pivot, so the game can swing it. +Y up, -Z front, metres.
"""
import json
import struct
from pathlib import Path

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


def box(c, s, r=0.02, col=0, yaw=0.0):
    c, h = np.array(c, float), np.array(s, float) / 2 - r
    ca, sa = np.cos(yaw), np.sin(yaw)

    def d(p):
        q = p - c
        q = np.stack([q[:, 0] * ca - q[:, 2] * sa, q[:, 1], q[:, 0] * sa + q[:, 2] * ca], 1)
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


def mesh(parts, step, k=0.04, rough=0.0, cut=()):
    lo = np.min([p[2] for p in parts], 0) - step * 3 - rough
    hi = np.max([p[3] for p in parts], 0) + step * 3 + rough
    n = np.ceil((hi - lo) / step).astype(int) + 1
    grid = np.stack(np.meshgrid(*[np.arange(m) for m in n], indexing="ij"), -1).reshape(-1, 3) * step + lo

    def field(p):
        ds = np.stack([f(p) for f, *_ in parts])
        m = ds.min(0)
        d = m - k * np.log(np.exp(-(ds - m) / k).sum(0))
        for f, *_ in cut:
            d = np.maximum(d, -f(p))
        return d + rough * noise(p)
    v = field(grid).reshape(n)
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


def write(name, nodes):
    blob, views, access, meshes, gl = b"", [], [], [], []
    for title, pivot, (pos, normal, tri), color in nodes:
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
        meshes.append({"name": title, "primitives": [{"attributes": attrs, "indices": put(tri.astype("<u4").ravel(), 34963, "SCALAR", 5125), "material": 0}]})
        gl.append({"name": title, "mesh": len(meshes) - 1, "translation": [float(x) for x in pivot]})
    doc = {"asset": {"version": "2.0", "generator": "build_creatures.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(gl)))}], "nodes": gl, "meshes": meshes,
           "materials": [{"name": "chair", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.8}}],
           "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (name + ".glb")).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x4E4942) + blob)
    print("%-12s %6d triangles" % (name, sum(len(m[2][2]) for m in nodes)))


def sculpt(name, palette, parts, step, k=0.04, rough=0.0, grime=0.45):
    nodes = []
    for title, spec in parts.items():
        cut = spec.get("cut", ())
        m = mesh(spec["add"], spec.get("step", step), spec.get("k", k), spec.get("rough", rough), cut)
        nodes.append((title, np.array(spec["at"], float), m, paint(spec["add"], palette, m[0], m[1], grime)))
    write(name, nodes)


def both(make):
    return {("Left" if s < 0 else "Right"): make(s) for s in (-1, 1)}


def limbs(arm, leg):
    out = {}
    for side, s in (("Left", -1), ("Right", 1)):
        out[side + "Arm"], out[side + "Leg"] = arm(s), leg(s)
    return out


def drowned():
    body = [cap((0, .95, 0), (0, 1.25, .02), .13, .15, 0, (1.2, 1, .8)), cap((0, 1.25, .02), (0, 1.47, .03), .16, .13, 0, (1.35, 1, .75)),
            cap((0, 1.5, .02), (0, 1.60, -.03), .055), cap((0, 1.70, -.06), (0, 1.77, -.03), .085, .1, 1), cap((0, 1.62, -.10), (0, 1.66, -.09), .045, .05, 1)]
    body += [cap((s * .05 * i, 1.10 + .075 * i, -.115), (s * .15, 1.08 + .08 * i, -.05), .014, .012, 1) for s in (-1, 1) for i in (1, 2, 3)]
    body += [cap((x, y, z), (x * 1.1, y - .02, z * 1.1), r, r * .6, 2) for x, y, z, r in [(.2, 1.42, .04, .06), (-.13, 1.35, .13, .08), (.09, 1.12, .12, .06), (-.17, 1.02, 0, .05), (.06, 1.80, .02, .05)]]
    eyes = [cap((s * .036, 1.705, -.16), (s * .036, 1.705, -.13), .022) for s in (-1, 1)] + [cap((-.02, 1.615, -.15), (.02, 1.615, -.15), .013)]
    arm = lambda s: {"at": (s * .22, 1.42, .03), "add": [cap((s * .22, 1.42, .03), (s * .27, 1.10, .04), .055, .04), cap((s * .27, 1.10, .04), (s * .27, .80, -.03), .042, .03)] +
                     [cap((s * .27, .80, -.03), (s * (.25 + .018 * i), .62, -.06 + .02 * i), .014, .008) for i in range(4)] + [cap((s * .27, 1.12, .07), (s * .28, 1.02, .07), .045, .02, 2)]}
    leg = lambda s: {"at": (s * .1, .93, 0), "add": [cap((s * .1, .93, 0), (s * .11, .5, -.02), .08, .055), cap((s * .11, .5, -.02), (s * .11, .09, .02), .055, .035), cap((s * .11, .045, .03), (s * .12, .035, -.14), .045, .035), cap((s * .13, .40, .03), (s * .13, .28, .04), .05, .03, 2)]}
    sculpt("e03", ["8d8a80", "a39e90", "d8d3c4"], {"Body": {"at": (0, .95, 0), "add": body, "cut": eyes}, **limbs(arm, leg)}, .017, .022, .006, .6)


def bearer():
    body = [cap((0, .95, .15), (0, 1.55, .05), .30, .42, 0, (1.15, 1, .95)), cap((-.42, 1.72, .02), (.42, 1.72, .02), .26, .26), cap((0, 1.62, -.30), (0, 1.52, -.48), .13, .12, 1), cap((0, 1.45, -.46), (0, 1.42, -.53), .07, .06, 1)]
    body += [cap((x, y, z), (x * .8, y + .1, z + .05), r, r * .85, 2, (1, .85, 1)) for x, y, z, r in [(-.25, 1.95, .28, .28), (.28, 1.98, .25, .26), (0, 2.12, .2, .22), (.02, 1.65, .5, .3)]]
    body += [ring((0, 1.62, .1), .52, .022, (0, .55, 1), 3, 1.0), ring((0, 1.35, .1), .46, .022, (0, 1, .35), 3, 1.0)]
    body += [cap((s * .05, 1.35 - .08 * i, -.33 + .02 * i), (s * .24, 1.32 - .08 * i, -.25), .03, .02, 1) for s in (-1, 1) for i in range(4)]
    eyes = [cap((s * .055, 1.56, -.62), (s * .055, 1.56, -.56), .026) for s in (-1, 1)]
    arm = lambda s: {"at": (s * .55, 1.72, 0), "add": [cap((s * .55, 1.72, 0), (s * .72, 1.12, -.08), .19, .14), cap((s * .72, 1.12, -.08), (s * .66, .5, -.25), .15, .12, 1), cap((s * .66, .42, -.27), (s * .64, .3, -.33), .13, .11, 1)] +
                     [cap((s * (.56 + .06 * i), .30, -.36), (s * (.55 + .065 * i), .12, -.40), .038, .02, 1) for i in range(4)]}
    leg = lambda s: {"at": (s * .22, .9, .15), "add": [cap((s * .22, .9, .15), (s * .28, .48, -.02), .19, .13), cap((s * .28, .48, -.02), (s * .28, .1, .12), .13, .09), cap((s * .28, .07, .13), (s * .3, .06, -.14), .09, .08, 1)]}
    sculpt("e04", ["4c463f", "6d6156", "7c6749", "2b2723"], {"Body": {"at": (0, .95, .1), "add": body, "cut": eyes}, **limbs(arm, leg)}, .032, .045, .012, .6)


def watcher():
    body = [cap((0, 1.0, 0), (0, 1.5, 0), .09, .13, 0, (1.15, 1, .8)), cap((-.14, 1.56, 0), (.14, 1.56, 0), .05), cap((0, 1.56, 0), (0, 1.80, -.05), .035, .03, 1),
            box((0, 1.90, -.06), (.24, .17, .30), .035, 2), cap((0, 1.90, -.2), (0, 1.90, -.27), .07, .075, 3), ring((0, 1.90, -.27), .072, .012, (0, 0, 1), 2)]
    body += [cap((s * .09, 1.98, .04), (s * .10, 2.16, .10), .006, .004, 3) for s in (-1, 1)] + [cap((.03, 1.8, .06), (.06, 1.45, .12), .012, .012, 3), cap((-.03, 1.8, .06), (-.05, 1.4, .12), .012, .012, 3)]
    glow = {"at": (0, 1.90, -.06), "add": [cap((0, 1.90, -.275), (0, 1.90, -.285), .045, .045, 4)], "step": .012, "rough": 0}
    arm = lambda s: {"at": (s * .17, 1.55, 0), "add": [cap((s * .17, 1.55, 0), (s * .22, 1.12, .05), .035, .028), cap((s * .22, 1.12, .05), (s * .2, .68, -.06), .028, .02)] + [cap((s * .2, .68, -.06), (s * (.18 + .017 * i), .46, -.09), .010, .006, 1) for i in range(4)]}
    leg = lambda s: {"at": (s * .07, 1.0, 0), "add": [cap((s * .07, 1.0, 0), (s * .09, .52, -.03), .055, .04), cap((s * .09, .52, -.03), (s * .09, .07, .02), .04, .028), cap((s * .09, .04, .03), (s * .09, .03, -.15), .035, .028, 3)]}
    sculpt("e05", ["2f363a", "8c8378", "aab0a8", "1b1f22", "ffd9a0"], {"Body": {"at": (0, 1.0, 0), "add": body}, "Glow": glow, **limbs(arm, leg)}, .015, .014, .003, .4)


def digger():
    body = [cap((0, .30, .30), (0, .34, -.05), .10, .14, 0, (1.1, .8, 1)), cap((0, .34, -.05), (0, .29, -.32), .135, .09, 0, (1.1, .8, 1)), cap((0, .27, -.36), (0, .22, -.50), .075, .035, 1), cap((0, .28, .32), (0, .16, .58), .05, .012, 1)]
    body += [cap((0, .43 - .03 * abs(i - 2), .22 - .12 * i), (0, .50 - .035 * abs(i - 2), .27 - .12 * i), .03, .008, 2) for i in range(5)]
    mouth = [cap((-.03, .205, -.54), (.03, .205, -.54), .016)]
    out = {"Body": {"at": (0, .3, 0), "add": body, "cut": mouth}}
    for side, s in (("Left", -1), ("Right", 1)):
        out[side + "Arm"] = {"at": (s * .11, .32, -.2), "add": [cap((s * .11, .32, -.2), (s * .27, .26, -.26), .055, .045), cap((s * .27, .26, -.26), (s * .26, .07, -.34), .05, .045, 1)] + [cap((s * (.21 + .04 * i), .06, -.36), (s * (.2 + .045 * i), .015, -.50), .02, .006, 2) for i in range(3)]}
        out[side + "Leg"] = {"at": (s * .09, .30, .22), "add": [cap((s * .09, .30, .22), (s * .22, .27, .16), .06, .04), cap((s * .22, .27, .16), (s * .21, .05, .26), .04, .03, 1), cap((s * .21, .03, .26), (s * .22, .025, .14), .028, .018, 2)]}
    sculpt("e06", ["6f655c", "9a8574", "d6cbb0"], out, .013, .018, .004, .5)


def chain(points, col, size=.055):
    links = []
    for i in range(len(points) - 1):
        a, b = np.array(points[i], float), np.array(points[i + 1], float)
        n = max(1, round(np.linalg.norm(b - a) / (size * 2.1)))
        for j in range(n):
            c = a + (b - a) * (j + .5) / n
            links.append(ring(c, size, size * .3, (1, 0, .1) if (i + j) % 2 else (.1, 0, 1), col, 1.35))
    return links


def penitent():
    body = [cap((0, 1.05, .05), (0, 1.62, 0), .17, .24, 0, (1.15, 1, .85)), cap((-.28, 1.84, .02), (.28, 1.80, .02), .13, .16), cap((0, 1.90, -.10), (0, 2.02, -.26), .07, .07, 1), cap((0, 2.1, -.3), (0, 2.22, -.22), .1, .12, 1), cap((0, 2.02, -.38), (0, 2.03, -.42), .055, .04, 1)]
    body += [cap((x, y, z), (x * 1.5, y + .22, z + .12), .045, .006, 3) for x, y, z in [(.2, 1.92, .1), (-.22, 1.90, .1), (.07, 1.85, .2), (-.08, 1.65, .22), (.09, 1.45, .2)]]
    body += [ring((0, 1.5, 0), .27, .024, (.2, 1, .1), 2), ring((0, 1.32, .02), .25, .024, (-.25, 1, 0), 2), box((0, 2.12, -.335), (.27, .07, .06), .012, 2)]
    arm = lambda s: {"at": (s * .36, 1.82, 0), "k": .02, "add": [cap((s * .36, 1.82, 0), (s * .52, 1.42, .04), .1, .075), cap((s * .52, 1.42, .04), (s * .52, 1.36, .02), .10, .10, 1), cap((s * .52, 1.36, .02), (s * .47, .93, -.12), .075, .06), cap((s * .47, .9, -.12), (s * .46, .82, -.15), .08, .06, 1), ring((s * .47, 1.0, -.09), .085, .025, (0, 1, .3), 2)] +
                     chain([(s * .46, .82, -.15), (s * .47, .45, -.2), (s * .52, .1, -.3), (s * .62, .06, -.75)], 2)}
    leg = lambda s: {"at": (s * .14, 1.05, .05), "add": [cap((s * .14, 1.05, .05), (s * .2, .6, -.08), .13, .09), cap((s * .2, .6, -.08), (s * .19, .56, -.06), .1, .1, 1), cap((s * .19, .55, -.05), (s * .19, .1, .06), .075, .055), cap((s * .19, .06, .07), (s * .21, .04, -.16), .06, .05, 1), ring((s * .19, .22, .03), .08, .024, (0, 1, 0), 2)]}
    sculpt("e14", ["3d2f2c", "7a4a3c", "6b6158", "1d1615"], {"Body": {"at": (0, 1.1, 0), "add": body}, **limbs(arm, leg)}, .023, .03, .012, .6)


def blower():
    body = [cap((0, .5, .25), (0, 1.2, .1), .95, .85, 0, (1.05, 1, .95)), cap((0, 1.7, -.1), (0, 1.75, -.55), .62, .55, 1)]
    body += [cap((np.cos(a) * .9, .3, .25 + np.sin(a) * .85), (np.cos(a) * 1.55, .02, .25 + np.sin(a) * 1.4), .26, .10, 0) for a in np.linspace(.2, 6.0, 9)]
    body += [cap((np.cos(a) * .7, 1.3, .3 + np.sin(a) * .5), (np.cos(a) * .95, 2.3 + .2 * np.sin(5 * a), .6 + np.sin(a) * .6), .12, .015, 3) for a in np.linspace(.1, 3.0, 6)]
    body += [cap((s * .75, .9, .7), (s * 1.3, 1.6, 1.3), .13, .13, 2) for s in (-1, 1)] + [ring((s * 1.02, 1.25, 1.0), .15, .05, (s * .55, .7, .6), 2) for s in (-1, 1)]
    hole = [cap((0, 1.68, -.55), (0, 1.66, -1.4), .30, .50)]
    glow = {"at": (0, 1.68, -.5), "add": [cap((0, 1.68, -.55), (0, 1.68, -.62), .27, .3, 4)], "rough": .02}
    jaw = {"at": (0, 1.42, -.55), "add": [cap((-.3, 1.34, -.72), (.3, 1.34, -.72), .15, .15, 1), cap((0, 1.28, -.6), (0, 1.32, -.98), .17, .13, 1)] + [cap((-.3 + .12 * i, 1.42, -.92 + .05 * abs(i - 2.5)), (-.3 + .12 * i, 1.60, -.96 + .05 * abs(i - 2.5)), .035, .008, 3) for i in range(6)]}
    sculpt("e15", ["40302c", "6e3f33", "7d7a70", "211817", "ff7a2a"], {"Body": {"at": (0, 0, .2), "add": body, "cut": hole}, "Glow": glow, "Jaw": jaw}, .05, .06, .03, .6)


def guardian():
    body = [cap((0, 2.2, .1), (0, 2.75, -.05), .62, .55, 0, (1.15, 1, 1)), cap((0, 3.1, -.35), (0, 3.3, -.45), .28, .22, 1), cap((0, 2.98, -.62), (0, 2.9, -.68), .13, .09, 1)]
    body += [cap((x, y, z), (x * 1.7, y + .55, z + .35), .11, .012, 3) for x, y, z in [(.35, 2.95, .1), (-.38, 2.9, .12), (.12, 3.05, .3), (-.16, 2.75, .5), (.3, 2.5, .5)]]
    body += [cap((s * .1 * i, 2.7 - .13 * i, -.52), (s * (.38 + .03 * i), 2.62 - .13 * i, -.38), .05, .03, 1) for s in (-1, 1) for i in range(4)]
    glow = {"at": (0, 2.45, -.4), "add": [cap((0, 2.62, -.50), (0, 2.25, -.48), .1, .07, 4)], "rough": .02, "step": .035}
    out = {"Body": {"at": (0, 2.3, 0), "add": body}, "Glow": glow}
    for title, a in (("LeftLeg", 2.5), ("RightLeg", .64), ("BackLeg", 4.71)):
        c, z = np.cos(a), -np.sin(a)
        out[title] = {"at": (c * .45, 2.15, z * .4 + .1), "add": [cap((c * .45, 2.15, z * .4 + .1), (c * 1.2, 1.75, z * 1.1 + .1), .26, .2), cap((c * 1.2, 1.75, z * 1.1 + .1), (c * 1.25, 1.62, z * 1.14 + .1), .25, .23, 1), cap((c * 1.24, 1.6, z * 1.14 + .1), (c * 1.12, .2, z * 1.0 + .1), .2, .16), cap((c * 1.12, .14, z + .1), (c * 1.3, .08, z * 1.2 + .1), .22, .12, 1), ring((c * 1.18, .9, z * 1.06 + .1), .21, .05, (0, 1, 0), 2)]}
    for side, s in (("Left", -1), ("Right", 1)):
        out[side + "Arm"] = {"at": (s * .6, 2.75, -.1), "add": [cap((s * .6, 2.75, -.1), (s * 1.05, 2.2, -.45), .2, .15), cap((s * 1.05, 2.2, -.45), (s * .85, 1.45, -.95), .15, .13), cap((s * .85, 1.4, -.98), (s * .78, 1.1, -1.05), .22, .26, 2)]}
    sculpt("e16", ["35282a", "74473b", "655c55", "1a1415", "ff5a22"], out, .05, .07, .03, .6)


def choir():
    r = np.random.default_rng(6)
    add = [cap((0, 0, 0), (0, 5.2, 0), 1.15, .5), cap((0, 5.0, 0), (0, 6.6, 0), .5, 1.0)]
    cut, voids = [], []
    for i in range(26):
        a, y = r.uniform(0, 6.28), .5 + i * .18
        R = 1.18 - .12 * y
        c, z = np.cos(a), np.sin(a)
        s = r.uniform(.8, 1.35)
        n = np.array([c, 0, z])
        t = np.array([-z, 0, c])
        f = np.array([c * R, y, z * R])
        add.append(cap(f - (0, .06 * s, 0), f + (0, .07 * s, 0), .115 * s, .125 * s, 1))
        add.append(cap(f + n * .1 * s, f + n * .14 * s - (0, .03 * s, 0), .03 * s, .035 * s, 1))
        for q in (-1, 1):
            cut.append(cap(f + n * .14 * s + t * q * .05 * s + (0, .05 * s, 0), f + n * .2 * s + t * q * .05 * s + (0, .05 * s, 0), .027 * s))
        cut.append(cap(f + n * .12 * s - (0, .10 * s, 0), f + n * .2 * s - (0, .13 * s, 0), .042 * s, .05 * s))
    for a in np.linspace(0, 5.5, 8):
        add.append(cap((np.cos(a) * .9, .4, np.sin(a) * .9), (np.cos(a) * 2.6, .02, np.sin(a) * 2.6), .3, .08))
    sculpt("e10", ["3a2b2c", "8a6a5c"], {"Body": {"at": (0, 0, 0), "add": add, "cut": cut}}, .055, .05, .015, .6)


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


if __name__ == "__main__":
    for make in (drowned, bearer, watcher, digger, penitent, blower, guardian, choir, scenery):
        make()
