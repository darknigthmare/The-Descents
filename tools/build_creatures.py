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


def write(name, nodes, bones=()):
    """bones: (name, parent index, place) for the first node, whose tuple then ends
    with the four bones of each vertex and their weights."""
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
        if hung:
            attrs["JOINTS_0"] = put(hung[0].astype("<u2"), 34962, "VEC4", 5123)
            attrs["WEIGHTS_0"] = put(hung[1].astype("<f4"), 34962, "VEC4", 5126)
        meshes.append({"name": title, "primitives": [{"attributes": attrs, "indices": put(tri.astype("<u4").ravel(), 34963, "SCALAR", 5125), "material": 0}]})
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
    """Drops the triangles that flat areas do not need; normals come from the field."""
    pos, normal, tri = built
    small, faces = fast_simplification.simplify(pos.astype("f4"), tri.astype("i4"), 1 - keep)
    near = np.concatenate([((small[i:i + 256, None] - pos[None]) ** 2).sum(-1).argmin(1) for i in range(0, len(small), 256)])
    return small.astype(float), normal[near], faces


def sculpt(name, palette, parts, step, k=0.04, rough=0.0, grime=0.45, keep=1.0):
    nodes = []
    for title, spec in parts.items():
        cut = spec.get("cut", ())
        m = mesh(spec["add"], spec.get("step", step), spec.get("k", k), spec.get("rough", rough), cut)
        if keep < 1:
            m = lighten(m, keep)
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


def hands():
    """Right hand around an upright handle at the origin, fingers straight, with a
    bone in every phalanx, and the forearm that follows it. scripts/mains.gd bends
    the fingers and mirrors the hand for the left: keep FAN there equal to it here."""
    # 0 glove, 1 leather, 2 armour, 3 jacket, 4 reflective band
    tones = ["7d8b94", "4b5358", "e0642f", "e2622c", "f0f4dc", "343a3d"]
    parts = [cap((.047, -.026, .052), (.043, .026, .012), .021, .019, 0), cap((.050, -.034, .040), (.040, -.022, -.006), .018, .018, 0), cap((.052, .012, .050), (.046, .036, .000), .019, .016, 0), cap((.040, .000, .040), (.034, .000, .008), .020, .018, 1),
             cap((.054, -.006, .062), (.060, -.012, .100), .028, .030, 0), ring((.060, -.012, .092), .029, .0055, (.05, -.06, 1), 5)]
    owner = [0] * len(parts)
    bones = [("Palm", -1, (0, 0, 0))]

    def chain(name, at, ways, radii, tips):
        parent = 0
        for j, (way, r) in enumerate(zip(ways, radii)):
            bones.append(("%s%d" % (name, j), parent, tuple(at)))
            parent = len(bones) - 1
            end = at + way
            parts.append(cap(at, end, r, r * .95, 1 if j in tips else 0))
            owner.append(parent)
            at = end
        return parent
    for i, (y, r, reach, fan) in enumerate(((.034, .0108, 1.0, 7), (.0115, .0115, 1.06, 2), (-.0115, .0110, 1.02, -3), (-.034, .0095, .92, -9))):
        way = np.array([0, np.sin(np.radians(fan)), -np.cos(np.radians(fan))])
        at = np.array([.046, y, -.004])
        last = chain("Finger%d" % i, at, [way * n * reach for n in (.036, .036, .032, .024)], [r * (1 - .05 * j) for j in range(4)], (3,))
        parts.append(cap(at + [.0105, 0, -.004], at + way * .024 + [.0095, 0, 0], .0085, .0080, 2, (1, .9, 1)))
        owner.append(last - 3)
    chain("Thumb", np.array([.044, .030, .044]), [np.array(w) for w in ((-.012, .026, -.022), (-.006, .012, -.0225), (-.004, .006, -.024))], (.0155, .0130, .0110), (2,))
    skin = lighten(mesh(parts, .0026, .0022, .0003), .42)
    # A vertex follows the nearest phalanx, and its neighbours across the joint.
    far = np.stack([f(skin[0]) for f, *_ in parts], 1)
    near = np.stack([far[:, [k for k, o in enumerate(owner) if o == b]].min(1) for b in range(len(bones))], 1)
    best = near.argmin(1)
    up = np.array([max(b[1], 0) for b in bones])
    own = np.arange(len(bones))
    kin = (own[None] == best[:, None]) | (own[None] == up[best][:, None]) | (up[None] == best[:, None])
    weight = np.where(kin, np.exp(-(near - near.min(1)[:, None]) / .0035), 0)
    top = np.argsort(-weight, 1)[:, :4]
    weight = np.take_along_axis(weight, top, 1)
    hand = ("Hand", np.zeros(3), skin, paint(parts, tones, skin[0], skin[1], .22), top, weight / weight.sum(1)[:, None])
    # Forearm from the wrist along +Z: cuff, sleeve folds, reflective band.
    sleeve = [cap((0, 0, .010), (0, 0, .05), .036, .040, 3), cap((0, 0, .05), (.004, -.004, .24), .041, .050, 3), cap((.004, -.004, .24), (0, 0, .52), .051, .062, 3), ring((0, 0, .014), .034, .0075, (0, 0, 1), 5), ring((0, 0, .120), .0415, .0065, (.05, .02, 1), 4), ring((0, 0, .131), .0420, .0065, (.05, .02, 1), 4)]
    sleeve += [ring((.002, -.002, z), .036 + .055 * z, .0085, (.25 * np.sin(z * 90), .3 * np.cos(z * 70), 1), 3) for z in (.055, .080, .175, .205, .245, .290, .345)]
    arm = lighten(mesh(sleeve, .006, .006, .0004), .35)
    write("mains", [hand, ("Arm", np.zeros(3), arm, paint(sleeve, tones, arm[0], arm[1], .22))], bones)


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
    for make in (drowned, bearer, watcher, digger, penitent, blower, guardian, choir, scenery, furniture, mountain, hands, arms):
        if len(sys.argv) < 2 or make.__name__ in sys.argv[1:]:
            make()
