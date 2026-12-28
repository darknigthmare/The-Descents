"""Alex's gloved hand and sleeve, from the same anatomical body as the people.

    python build_hands.py <mpfb user folder> <asset data folder>

Same needs as build_people.py, plus `pip install fast-simplification`. Writes
prototype/content/descente/formes/mains.glb: a right hand around an upright handle
at the origin (+Y the thumb's side, -Z the fingers, +X the back), fingers straight,
one bone per phalanx, and the forearm that follows it. scripts/mains.gd bends the
fingers and mirrors the hand; it holds the constants this prints.
"""
import numpy as np

import build_people as people
import bpy, bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402
from build_creatures import write

FAN = (7.0, 2.0, -3.0, -9.0)
FINGERS = ("index", "middle", "ring", "pinky")
SIZE = 1.13
KNUCKLE = Vector((0.036, 0.0, -0.012))
GLOVE, LEATHER, GUARD, SEAM, JACKET, BAND, HEM = "8b989f", "5d6468", "33393d", "4a5257", "d08250", "d4d6bd", "474e52"


def linear(code):
    c = np.array([int(code[i:i + 2], 16) for i in (0, 2, 4)]) / 255
    return np.where(c < 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normals(pos, tri):
    n = np.zeros_like(pos)
    face = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    for k in range(3):
        np.add.at(n, tri[:, k], face)
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]


def shade(pos, normal, tri, reach=0.03, rays=48):
    """How open each point is, so that folds and finger roots stay dark."""
    tree = BVHTree.FromPolygons([Vector(p) for p in pos], [tuple(map(int, t)) for t in tri])
    rng = np.random.default_rng(3)
    ways = rng.normal(size=(rays, 3)); ways /= np.linalg.norm(ways, axis=1)[:, None]
    out = np.ones(len(pos))
    for i, (p, n) in enumerate(zip(pos, normal)):
        w = ways * np.sign(ways @ n)[:, None]
        hits = sum(tree.ray_cast(Vector(p + n * 0.0008), Vector(d), reach)[0] is not None for d in w)
        out[i] = 1 - 0.75 * hits / rays
    return out


def body():
    macro = people.TargetService.get_default_macro_info_dict()
    macro.update(gender=0.7, age=0.5, muscle=0.62, weight=0.5, height=0.55, proportions=0.6)
    macro["race"] = {"asian": 0.33, "caucasian": 0.33, "african": 0.34}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    people.addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
    ob = people.HumanService.create_human(macro_detail_dict=macro, scale=0.1)
    people.TargetService.bake_targets(ob)
    return ob, people.HumanService.add_builtin_rig(ob, "game_engine")


def hand():
    ob, rig = body()
    bone = rig.pose.bones
    bpy.context.view_layer.objects.active = rig
    head = lambda name: (rig.matrix_world @ bone[name].head).copy()
    wrist, first, last = head("hand_r"), head("index_01_r"), head("pinky_01_r")
    ahead = (head("middle_01_r") - wrist).normalized()
    side = (first - last); side = (side - ahead * side.dot(ahead)).normalized()
    back = side.cross(-ahead)
    # Straight fingers, fanned as mains.gd bends them; a thumb at rest beside the index.
    for i, finger in enumerate(FINGERS):
        fan = np.radians(FAN[i])
        for j in (1, 2, 3):
            people.aim(rig, f"{finger}_0{j}_r", ahead * float(np.cos(fan)) + side * float(np.sin(fan)))
    for j, (a, u, b) in enumerate(((0.72, 0.62, -0.32), (0.90, 0.36, -0.24), (0.96, 0.18, -0.20))):
        people.aim(rig, f"thumb_0{j + 1}_r", ahead * a + side * u + back * b)
    bpy.context.view_layer.update()
    turn = Matrix((back, side, -ahead)).to_4x4()
    middle = (head("index_01_r") + head("pinky_01_r")) * 0.5
    level = turn.to_3x3() @ (head("middle_01_r"))
    centre = turn.to_3x3() @ middle
    place = Matrix.Translation(KNUCKLE) @ Matrix.Scale(SIZE, 4) @ Matrix.Translation(-Vector((level.x, centre.y, level.z))) @ turn
    names = {f"{f}_0{j + 1}_r": 1 + i * 4 + j for i, f in enumerate(FINGERS) for j in range(3)}
    names.update({f"thumb_0{j + 1}_r": 17 + j for j in range(3)})
    joints = [("Palm", -1, (0, 0, 0))]
    for i, f in enumerate(FINGERS):
        at = [place @ head(f"{f}_0{j}_r") for j in (1, 2, 3)] + [place @ (rig.matrix_world @ bone[f"{f}_03_r"].tail)]
        joints += [(f"Finger{i}{j}", 0 if j == 0 else len(joints) + j - 1, tuple(p)) for j, p in enumerate(at)]
    thumb = [place @ head(f"thumb_0{j}_r") for j in (1, 2, 3)] + [place @ (rig.matrix_world @ bone["thumb_03_r"].tail)]
    joints += [(f"Thumb{j}", 0 if j == 0 else 17 + j - 1, tuple(thumb[j])) for j in range(3)]
    print("WRIST", [round(x, 3) for x in place @ wrist])
    print("THUMB_OPEN", [[round(x, 3) for x in thumb[j + 1] - thumb[j]] for j in range(3)])
    for title, _, at in joints[1:]:
        print(title, [round(x, 3) for x in at], end="  ")
    print()
    # The posed skin, one level smoother, and a little thicker: it is a glove.
    for m in list(ob.modifiers):
        if m.type in ("SUBSURF", "MASK"):
            ob.modifiers.remove(m)
    sub = ob.modifiers.new("Lisse", "SUBSURF"); sub.levels = 1
    keep = {g.index: names.get(g.name, 0) for g in ob.vertex_groups if g.name in names or g.name == "hand_r" or g.name.startswith("lowerarm") and g.name.endswith("_r")}
    solid = {g.index: g.name for g in ob.vertex_groups}
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()), preserve_all_data_layers=True, depsgraph=bpy.context.evaluated_depsgraph_get())
    me.transform(place @ ob.matrix_world)
    bm = bmesh.new(); bm.from_mesh(me)
    layer = bm.verts.layers.deform.active
    far = (place @ wrist).z + 0.030
    held = lambda v: sum(w for g, w in v[layer].items() if g in keep) > 0.5 and v.co.z < far and v.co.length < 0.25
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not held(v)], context="VERTS")
    # The largest piece: nothing of the body's hidden helpers.
    parts = sorted(people.pieces(bm), key=len)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for p in parts[:-1] for i in p], context="VERTS")
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=bm.verts[:], factor=0.35, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.verts.ensure_lookup_table(); bm.normal_update()
    pos = np.array([v.co for v in bm.verts]); tri = np.array([[v.index for v in f.verts] for f in bm.faces])
    weight = np.zeros((len(pos), len(joints)))
    for v in bm.verts:
        for g, w in v[bm.verts.layers.deform.active].items():
            if g in keep:
                weight[v.index, keep[g]] += w
    normal = normals(pos, tri)
    owner = weight.argmax(1)
    pos = pos + normal * np.where(owner == 0, 0.0022, 0.0016)[:, None]
    normal = normals(pos, tri)
    # Its end tucks into the cuff, however the wrist bends.
    root = np.array(place @ wrist)
    tuck = 1 - 0.45 * smooth(root[2] - 0.006, root[2] + 0.024, pos[:, 2])
    pos[:, :2] = root[:2] + (pos[:, :2] - root[:2]) * tuck[:, None]
    normal = normals(pos, tri)
    # Colours: knit back, leather palm and fingertips, ribbed guards over the knuckles.
    x = normal[:, 0]
    tone = np.tile(linear(GLOVE), (len(pos), 1))
    def lay(code, much):
        nonlocal tone
        tone = tone + (linear(code) - tone) * np.clip(much, 0, 1)[:, None]
    lay(LEATHER, smooth(0.05, -0.30, x))
    at = np.array([j[2] for j in joints])
    for i in range(4):
        a, b, c, d = at[1 + i * 4:5 + i * 4]
        mine = (owner >= 1 + i * 4) & (owner < 5 + i * 4)
        along = np.linalg.norm(pos - a, axis=1)
        lay(LEATHER, mine * smooth(np.linalg.norm(c - a) - 0.004, np.linalg.norm(c - a) + 0.002, along))
        for lo, hi in ((0.012, np.linalg.norm(b - a) - 0.010),):
            pad = mine * smooth(0.45, 0.62, x) * smooth(lo, lo + 0.003, along) * smooth(hi, hi - 0.003, along)
            lay(GUARD, pad)
            pos = pos + normal * (pad * (0.0014 + 0.0007 * np.sign(np.sin(along * 1250))))[:, None]
        over = np.linalg.norm(pos - (a + np.array([0.012, 0, 0.002])), axis=1)
        pad = smooth(0.0125, 0.0105, over) * (x > 0.2)
        lay(GUARD, pad); pos = pos + normal * (pad * 0.0022)[:, None]
        lay(SEAM, 0.8 * mine * smooth(0.10, 0.03, np.abs(x)))
    normal = normals(pos, tri)
    tone = tone * shade(pos, normal, tri)[:, None]
    top = np.argsort(-weight, 1)[:, :4]
    share = np.take_along_axis(weight, top, 1)
    return ("Hand", np.zeros(3), (pos, normal, tri), tone, top, share / share.sum(1)[:, None]), joints


def sleeve():
    """The jacket's forearm along +Z: a strapped cuff, creases that gather at both ends."""
    around, along = 56, 84
    t, z = np.meshgrid(np.arange(around) / around * 2 * np.pi, np.linspace(0, 1, along) ** 1.15 * 0.52 - 0.006)
    radius = 0.0365 + 0.030 * smooth(0.0, 0.40, z) + 0.004 * smooth(0.02, 0.05, z)
    rng = np.random.default_rng(12)
    fold = np.zeros_like(z)
    for k in range(9):
        # A crease is a short soft ridge that leans, not a ring.
        at, lean, turn, wide = rng.uniform(0.045, 0.46), rng.uniform(-0.035, 0.035), rng.uniform(0, 6.28), rng.uniform(0.007, 0.015)
        here = z - at - lean * np.sin(t - turn)
        fold += rng.uniform(0.0022, 0.0046) * np.exp(-(here / wide) ** 2) * (0.35 + 0.65 * np.cos((t - turn) / 2) ** 2)
        fold -= 0.0016 * np.exp(-((here - wide * 1.5) / wide) ** 2)
    fold += 0.0009 * np.sin(3 * t + 40 * z + 1.3 * np.sin(23 * z)) + 0.0006 * np.sin(5 * t - 71 * z)
    band = smooth(0.128, 0.130, z) * smooth(0.166, 0.164, z)
    strap = smooth(0.012, 0.0135, z) * smooth(0.036, 0.0345, z)
    hem = smooth(0.010, 0.008, z)
    radius = radius + fold * smooth(0.036, 0.065, z) * (1 - 0.7 * band) + 0.0012 * band + 0.0018 * strap * (0.75 + 0.25 * np.sign(np.cos(t - 1.0)))
    # The cuff closes on the glove.
    radius = radius - 0.013 * smooth(0.0, -0.006, z)
    pos = np.stack([radius * np.cos(t) * 1.04, radius * np.sin(t) * 0.94, z], -1).reshape(-1, 3)
    i = np.arange(along - 1)[:, None] * around + np.arange(around)[None]
    j = np.arange(along - 1)[:, None] * around + (np.arange(around)[None] + 1) % around
    tri = np.concatenate([np.stack([i, j, j + around], -1).reshape(-1, 3), np.stack([i, j + around, i + around], -1).reshape(-1, 3)])
    normal = normals(pos, tri)
    tone = np.tile(linear(JACKET), (len(pos), 1))
    for code, much in ((HEM, np.maximum(hem, strap)), (BAND, band)):
        tone = tone + (linear(code) - tone) * much.reshape(-1, 1)
    hollow = (1 + np.clip(fold, -0.002, 0.004) * 90).reshape(-1, 1)
    return ("Arm", np.zeros(3), (pos, normal, tri), np.clip(tone * hollow * shade(pos, normal, tri)[:, None], 0, 1))


if __name__ == "__main__":
    right, joints = hand()
    write("mains", [right, sleeve()], joints)
