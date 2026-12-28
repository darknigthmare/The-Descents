"""Realistic people, built in Blender with MPFB (MakeHuman) from CC0 assets.

    python build_people.py <mpfb user folder> <asset data folder> [id ...]

Needs `pip install bpy numpy pillow scipy`, the MPFB extension under
<mpfb user folder>/extensions/user_default/mpfb and the MakeHuman packs unzipped in
<asset data folder>. Writes prototype/assets/models/personnes/<id>.glb: one
skeleton, two meshes, materials named after the pictures `texture` prepares.
See docs/PERSONNAGES.md.
"""
import json, os, random, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../prototype/assets/models/personnes")
sys.path.insert(0, HERE)
from people_catalogue import CREATURES, PEOPLE  # noqa: E402

EVERYONE = {**PEOPLE, **CREATURES}

os.environ["BLENDER_USER_RESOURCES"] = os.path.abspath(sys.argv[1])
DATA = os.path.abspath(sys.argv[2])
import bpy, bmesh, addon_utils  # noqa: E402
from mathutils import Matrix, Vector, kdtree
from mathutils.bvhtree import BVHTree  # noqa: E402

addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
from bl_ext.user_default.mpfb.services import HumanService, TargetService  # noqa: E402

TARGETS = os.path.join(os.environ["BLENDER_USER_RESOURCES"], "extensions/user_default/mpfb/data/targets")


def asset(kind, name):
    folder = os.path.join(DATA, kind, name)
    return os.path.join(folder, next(f for f in sorted(os.listdir(folder)) if f.endswith(".mhclo")))


def target(body, path, weight):
    if abs(weight) > 0.02:
        TargetService.load_target(body, path, weight=weight, name=os.path.basename(path).split(".")[0])


def face(body, who, spec):
    """Small, bounded departures from the average head: nobody shares a face."""
    dice = random.Random(who)
    pairs = {"head": ["head-scale-horiz", "head-scale-vert", "head-fat"],
             "nose": ["nose-hump", "nose-scale-depth", "nose-scale-horiz", "nose-scale-vert", "nose-volume", "nose-point-width", "nose-width2", "nose-flaring"],
             "mouth": ["mouth-scale-horiz", "mouth-upperlip-height", "mouth-lowerlip-height", "mouth-cupidsbow"],
             "chin": ["chin-width", "chin-height", "chin-prominent", "chin-bones", "chin-jaw-drop"],
             "forehead": ["forehead-scale-vert", "forehead-temple"]}
    both = {"eyes": ["eye-scale", "eye-height2", "eye-bag"], "cheek": ["cheek-bones", "cheek-volume"], "ears": ["ear-scale", "ear-wing"]}
    chosen = {}
    for folder, names in pairs.items():
        for name in names:
            chosen[(folder, name)] = dice.gauss(0, 0.30)
    for folder, names in both.items():
        for name in names:
            chosen[(folder, name)] = dice.gauss(0, 0.26)
    if not spec["gender"]:
        for name in ("chin-width", "chin-bones", "chin-prominent", "chin-jaw-drop"):
            chosen[("chin", name)] = -abs(chosen[("chin", name)])
    # At rest, not at war: brows eased, mouth soft.
    for unit, much in (("browInnerUp", 0.55), ("mouthSmileLeft", 0.20), ("mouthSmileRight", 0.16), ("eyeWideLeft", 0.12), ("eyeWideRight", 0.12)):
        target(body, f"{DATA}/targets/faceunits/{unit}.target", much * dice.uniform(0.7, 1.2))
    shape = dice.choice(["oval", "round", "square", "triangular", "diamond", "rectangular"] if spec["gender"] else ["oval", "round", "triangular", "diamond"])
    target(body, f"{TARGETS}/head/head-{shape}.target.gz", dice.uniform(0.15, 0.5))
    for (folder, name), value in chosen.items():
        value = max(-0.65, min(0.65, spec.get("face", {}).get(name, value)))
        end = "incr" if value > 0 else "decr"
        for side in ("l-", "r-") if folder in both else ("",):
            # No face is quite symmetrical.
            target(body, f"{TARGETS}/{folder}/{side}{name}-{end}.target.gz", abs(value) * (dice.uniform(0.85, 1.0) if side else 1))


def world(ob):
    me = ob.data
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def drop_hidden(ob):
    """Remove the helpers and the skin under the clothes, which MPFB only masks."""
    names = [m.vertex_group for m in ob.modifiers if m.type == "MASK" and m.invert_vertex_group]
    keep = [m.vertex_group for m in ob.modifiers if m.type == "MASK" and not m.invert_vertex_group]
    gone = {ob.vertex_groups[n].index for n in names if n in ob.vertex_groups}
    held = {ob.vertex_groups[n].index for n in keep if n in ob.vertex_groups}
    bm = bmesh.new(); bm.from_mesh(ob.data)
    layer = bm.verts.layers.deform.active
    dead = [v for v in bm.verts if any(g in gone and w > 0.5 for g, w in v[layer].items()) or (held and not any(g in held and w > 0.5 for g, w in v[layer].items()))]
    bmesh.ops.delete(bm, geom=dead, context="VERTS")
    bm.to_mesh(ob.data); bm.free()


def aim(rig, bone, direction):
    pb = rig.pose.bones[bone]
    bpy.context.view_layer.update()
    turn = (pb.tail - pb.head).normalized().rotation_difference(Vector(direction).normalized())
    pivot = Matrix.Translation(pb.head)
    pb.matrix = pivot @ turn.to_matrix().to_4x4() @ pivot.inverted() @ pb.matrix
    bpy.context.view_layer.update()


def misshape(rig, spec):
    """A back that bends and limbs that outgrew the rest, before the arms fall."""
    for bone, much in spec.get("swell", {}).items():
        for name in (bone, bone + "_l", bone + "_r"):
            if name in rig.pose.bones:
                rig.pose.bones[name].scale = (much,) * 3
    for bone, degrees in spec.get("bend", {}).items():
        bpy.context.view_layer.update()
        pb = rig.pose.bones[bone]; pivot = Matrix.Translation(pb.head)
        pb.matrix = pivot @ Matrix.Rotation(np.radians(degrees), 4, "X") @ pivot.inverted() @ pb.matrix


def relax(rig):
    for side, x in (("l", 1), ("r", -1)):
        bone = rig.pose.bones[f"clavicle_{side}"]
        aim(rig, f"clavicle_{side}", (bone.tail - bone.head).normalized() + Vector((0, 0, -0.10)))
        aim(rig, f"upperarm_{side}", (x * 0.13, 0.03, -1))
        aim(rig, f"lowerarm_{side}", (x * 0.07, -0.22, -1))
        aim(rig, f"hand_{side}", (x * -0.02, -0.20, -1))
        aim(rig, f"thigh_{side}", (x * 0.02, 0.0, -1))
        aim(rig, f"calf_{side}", (x * 0.005, 0.035, -1))
        # Curl each finger towards the palm, more for the little finger.
        for n, finger in enumerate(("index", "middle", "ring", "pinky")):
            for k in (1, 2, 3):
                pb = rig.pose.bones.get(f"{finger}_0{k}_{side}")
                if pb:
                    bpy.context.view_layer.update()
                    inward = Vector((-x, 0, 0))
                    along = (pb.tail - pb.head).normalized()
                    axis = along.cross(inward)
                    if axis.length > 0.01:
                        pivot = Matrix.Translation(pb.head)
                        pb.matrix = pivot @ Matrix.Rotation(0.17 + 0.05 * n, 4, axis.normalized()) @ pivot.inverted() @ pb.matrix


def bake_pose(rig, meshes):
    """Make the relaxed stance the rest pose, facing +Y (glTF -Z)."""
    bpy.context.view_layer.update()
    turn = Matrix.Rotation(np.pi, 4, "Z")
    move = {pb.name: np.array(turn @ pb.matrix @ pb.bone.matrix_local.inverted()) for pb in rig.pose.bones}
    for ob in meshes:
        names = {g.index: g.name for g in ob.vertex_groups}
        total = np.zeros((len(ob.data.vertices), 4, 4)); weight = np.zeros(len(ob.data.vertices))
        for v in ob.data.vertices:
            for g in v.groups:
                m = move.get(names[g.group])
                if m is not None:
                    total[v.index] += m * g.weight; weight[v.index] += g.weight
        total /= np.maximum(weight, 1e-6)[:, None, None]
        total[weight < 1e-6] = np.array(turn)
        def through(points):
            return (np.einsum("nij,nj->ni", total[:, :3, :3], points) + total[:, :3, 3]).ravel()
        base = world(ob)
        if ob.data.shape_keys:
            for key in ob.data.shape_keys.key_blocks:
                co = np.empty(len(base) * 3); key.data.foreach_get("co", co)
                key.data.foreach_set("co", through(co.reshape(-1, 3)))
        ob.data.vertices.foreach_set("co", through(base))
        ob.data.update()
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.data.transform(turn)


def paint(ob, waist):
    """Vertex red: the garment that takes the colour the game asks for."""
    me = ob.data
    layer = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER") if "Color" not in me.color_attributes else me.color_attributes["Color"]
    # Shirt and trousers may share one mesh, never one island of the picture.
    uv = me.uv_layers[0].data
    corner = [(l.vertex_index, round(uv[l.index].uv[0], 5), round(uv[l.index].uv[1], 5)) for l in me.loops]
    parent = {c: c for c in corner}
    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]; i = parent[i]
        return i
    for p in me.polygons:
        first = root(corner[p.loop_start])
        for i in p.loop_indices:
            parent[root(corner[i])] = first
    zs = {}
    for c in corner:
        zs.setdefault(root(c), []).append(me.vertices[c[0]].co.z)
    # The jacket's low pockets hang under the waist; trousers reach the ankle.
    low = waist * 0.75 if "casualsuit05" in me.name + ob.name else waist
    top = {r for r, z in zs.items() if np.mean(z) > waist or min(z) > low}
    for i, c in enumerate(corner):
        layer.data[i].color = (1.0 if root(c) in top else 0.0, 0, 0, 1)


def slot(ob, name):
    ob.data.materials.clear()
    ob.data.materials.append(bpy.data.materials.get(name) or bpy.data.materials.new(name))


# colour, metal, roughness; the lamp is the only thing this smooth, and it glows
KIT = {"mat_coque": ("e9e6dc", 0.0, 0.28), "mat_caoutchouc": ("15181b", 0.0, 0.62), "mat_sangle": ("22272d", 0.0, 0.92),
       "mat_secours": ("d85f1e", 0.0, 0.85), "mat_acier": ("b9c0c5", 0.9, 0.34), "mat_bande": ("d9dfbf", 0.1, 0.30), "mat_sac": ("c8461f", 0.0, 0.80),
       "mat_dents": ("b9a18c", 0.0, 0.60), "mat_lampe": ("d8f3ff", 0.0, 0.08), "mat_monture": ("1b1c20", 0.1, 0.30), "mat_botte": ("1d1a18", 0.0, 0.55), "mat_gant": ("22262a", 0.0, 0.80),
       "mat_rouille": ("4a3026", 0.55, 0.62), "mat_braise": ("ff5a18", 0.0, 0.05), "mat_boitier": ("8d938e", 0.35, 0.42), "mat_oeilleton": ("ffd9a0", 0.0, 0.05),
       "mat_valise": ("5c3a22", 0.0, 0.58), "mat_malle": ("2c3a35", 0.0, 0.66), "mat_carton": ("7d6242", 0.0, 0.92), "mat_corde": ("9a8a66", 0.0, 0.95)}


def ob_kind(ob):
    return ob.data.materials[0].name.partition("_")[0]


def pieces(bm):
    """The connected parts of a mesh, as lists of vertex indices."""
    bm.verts.ensure_lookup_table()
    seen = set()
    for v in bm.verts:
        if v.index in seen:
            continue
        piece, todo = {v.index}, [v]
        while todo:
            for e in todo.pop().link_edges:
                for n in e.verts:
                    if n.index not in piece:
                        piece.add(n.index); todo.append(n)
        seen |= piece
        yield list(piece)


def still_pieces(body):
    """Everything below the face needs none of its shapes: they are paid for vertex by vertex."""
    keys = body.data.shape_keys.key_blocks
    at = [np.array([p.co for p in key.data]) for key in keys]
    moved = sum(np.abs(a - at[0]).sum(axis=1) for a in at[1:]) > 1e-4  # a tenth of a millimetre
    still = [p.index for p in body.data.polygons if not moved[list(p.vertices)].any()]
    if not still:
        return []
    for group in (body.data.polygons, body.data.edges, body.data.vertices):
        group.foreach_set("select", [False] * len(group))
    for i in still:
        body.data.polygons[i].select = True
    before = set(bpy.data.objects)
    bpy.ops.object.select_all(action="DESELECT"); body.select_set(True); bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_mode(type="FACE"); bpy.ops.mesh.separate(type="SELECTED"); bpy.ops.object.mode_set(mode="OBJECT")
    made = list(set(bpy.data.objects) - before)
    for ob in made:
        ob.shape_key_clear()
    return made


def mend(path):
    """The skin was cut below the face: both sides of the cut get one normal back."""
    raw = bytearray(open(path, "rb").read())
    size = int.from_bytes(raw[12:16], "little")
    doc = json.loads(raw[20:20 + size])
    def table(index):
        a = doc["accessors"][index]; v = doc["bufferViews"][a["bufferView"]]
        return np.frombuffer(raw, "<f4", a["count"] * 3, 28 + size + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 3)
    skins = [(table(p["attributes"]["POSITION"]), table(p["attributes"]["NORMAL"])) for m in doc["meshes"] for p in m["primitives"] if doc["materials"][p["material"]]["name"].startswith(("peau_", "cuir_"))]
    sums = {}
    for at, normal in skins:
        for key, n in zip(map(bytes, at), normal):
            sums.setdefault(key, []).append(n)
    for at, normal in skins:
        for i, key in enumerate(map(bytes, at)):
            whole = np.sum(sums[key], axis=0)
            normal[i] = whole / max(np.linalg.norm(whole), 1e-9)
    open(path, "wb").write(raw)


def row_below(ob):
    """1 for each vertex of a lower tooth or gum, by whole pieces."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    z = world(ob)[:, 2]; middle = (z.min() + z.max()) / 2
    below = np.zeros(len(z))
    for piece in pieces(bm):
        below[piece] = float(z[piece].mean() < middle)
    bm.free()
    return below


SHAPES = {"Clin": {"eyeBlinkLeft": 1, "eyeBlinkRight": 1},
          "Ouvre": {"jawOpen": 0.75, "mouthLowerDownLeft": 0.06, "mouthLowerDownRight": 0.06, "mouthUpperUpLeft": 0.10, "mouthUpperUpRight": 0.10},
          "Rond": {"jawOpen": 0.28, "mouthFunnel": 0.18, "mouthPucker": 0.85}}
SIDED = lambda much, **more: {**{unit + side: v for unit, v in much.items() for side in ("Left", "Right")}, **more}
MOODS = {"Peur": SIDED({"eyeWide": 0.75, "browOuterUp": 0.25, "mouthStretch": 0.45, "mouthFrown": 0.15}, browInnerUp=0.75, jawOpen=0.06),
         "Douleur": SIDED({"browDown": 0.75, "eyeSquint": 0.80, "cheekSquint": 0.55, "noseSneer": 0.45, "mouthStretch": 0.30, "mouthUpperUp": 0.18, "mouthFrown": 0.20}, browInnerUp=0.35),
         "Soulagement": SIDED({"mouthSmile": 0.50, "cheekSquint": 0.35, "eyeSquint": 0.25}, browInnerUp=0.35)}


def kit(ob):
    """Everything without a picture shares one surface: vertex colours, and metal and roughness in the UV."""
    colour, metal, rough = KIT[ob.data.materials[0].name]
    me = ob.data
    layer = me.color_attributes.get("Color") or me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    rgb = [int(colour[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    for i in range(len(me.loops)):
        layer.data[i].color_srgb = (*rgb, 1)
        me.uv_layers[0].data[i].uv = (metal, 1 - rough)
    slot(ob, "equipement")


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    objects[0].name = objects[0].data.name = name
    return objects[0]


def build(who):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
    spec = EVERYONE[who]
    macro = TargetService.get_default_macro_info_dict()
    macro.update({k: spec[k] for k in ("gender", "age", "muscle", "weight", "height") if k in spec})
    macro["proportions"] = spec.get("proportions", 0.75)
    macro["race"] = {k: spec["race"].get(k, 0.0) for k in ("asian", "caucasian", "african")}
    body = HumanService.create_human(macro_detail_dict=macro, scale=0.1)
    face(body, who, spec)
    TargetService.bake_targets(body)
    rig = HumanService.add_builtin_rig(body, "game_engine")
    parts = {}
    def wear(kind, name, asset_type, material):
        ob = HumanService.add_mhclo_asset(asset(kind, name), body, asset_type=asset_type, subdiv_levels=0, material_type="MAKESKIN")
        parts[ob] = material
        return ob
    eyes = wear("eyes", "high-poly", "Eyes", "oeil_" + spec["eyes"])
    lashes = wear("eyelashes", spec.get("lashes", "eyelashes01"), "Eyelashes", "cils_" + spec.get("lashes", "eyelashes01"))
    wear("eyebrows", spec["brows"], "Eyebrows", "sourcils_" + spec["brows"])
    if spec.get("hair"):
        wear("hair", spec["hair"], "Hair", "cheveux_" + spec["hair"])
    if spec.get("glasses"):
        wear("clothes", "spamrakuen_tbm_glasses_frames_01", "Clothes", "mat_monture")
    boots = [wear("clothes", name, "Clothes", mat) for name, mat in (("toigo_ankle_boots_male", "mat_botte"), ("toigo_gloves_short", "mat_gant"))] if spec.get("crew") else []
    clothes = [wear("clothes", name, "Clothes", "habit_" + name) for name in spec["clothes"]]
    for ob in list(parts) + [body]:
        for m in list(ob.modifiers):
            if m.type == "SUBSURF":
                ob.modifiers.remove(m)
    # The eyes' clear outer shell has no picture: the glint is the shader's.
    clear = bmesh.new(); clear.from_mesh(eyes.data); uv = clear.loops.layers.uv.active
    bmesh.ops.delete(clear, geom=[f for f in clear.faces if all(l[uv].uv.x > 0.87 and l[uv].uv.y < 0.13 for l in f.loops)], context="FACES")
    clear.to_mesh(eyes.data); clear.free()
    # Only the front teeth are ever seen, and only while someone speaks.
    teeth = wear("teeth", "teeth_base", "Teeth", "mat_dents")
    front = world(teeth)[:, 1].min()
    bm = bmesh.new(); bm.from_mesh(teeth.data)
    bmesh.ops.delete(bm, geom=[v for v, p in zip(bm.verts, world(teeth)) if p[1] > front + 0.022], context="VERTS")
    # Just in front of the skin that closes the mouth, behind the lips.
    bmesh.ops.translate(bm, vec=teeth.matrix_world.inverted().to_3x3() @ Vector((0, -0.004, 0.002)), verts=bm.verts)
    bm.to_mesh(teeth.data); bm.free()
    m = teeth.modifiers.new("Alleger", "DECIMATE"); m.ratio = 0.30
    bpy.context.view_layer.objects.active = teeth
    bpy.ops.object.modifier_move_to_index(modifier=m.name, index=0)
    bpy.ops.object.modifier_apply(modifier=m.name)
    # The blink and the two mouths of speech, on the skin and on what rides it.
    body.shape_key_add(name="Basis") if not body.data.shape_keys else None
    base = world(body)
    units = os.path.join(DATA, "targets/faceunits")
    moves = {}
    for key, files in (SHAPES if who in CREATURES else {**SHAPES, **MOODS}).items():
        d = np.zeros_like(base)
        for f, much in files.items():
            with open(f"{units}/{f}.target") as lines:
                for line in lines:
                    p = line.split()
                    if len(p) == 4 and p[0].isdigit():
                        x, y, z = map(float, p[1:])
                        d[int(p[0])] += np.array([x, -z, y]) * 0.1 * much
        moves[key] = d
    for ob in (body, lashes, teeth):
        if not ob.data.shape_keys:
            ob.shape_key_add(name="Basis")
        here = world(ob)
        if ob is body:
            near = None
        elif ob is lashes:
            tree = kdtree.KDTree(len(base))
            for i, p in enumerate(base):
                if np.abs(moves["Clin"][i]).sum() > 0:
                    tree.insert(p, i)
            tree.balance()
            near = [[(i, 1 / (dist + 1e-4)) for _, i, dist in tree.find_n(p, 4)] for p in here]
        if ob is teeth:
            # Teeth are hard: the upper row stays, the lower one goes with the jaw.
            lower = row_below(ob)
        for key, d in moves.items():
            jaw = {**SHAPES, **MOODS}[key].get("jawOpen", 0) / SHAPES["Ouvre"]["jawOpen"]
            shift = np.outer(lower, moves["Ouvre"][np.linalg.norm(moves["Ouvre"], axis=1).argmax()] * 0.85 * jaw) if ob is teeth else d if near is None else np.array([sum(d[i] * w for i, w in n) / sum(w for _, w in n) for n in near])
            block = ob.shape_key_add(name=key)
            block.data.foreach_set("co", (here + shift).ravel())
    slot(body, ("cuir_" if who in CREATURES else "peau_") + spec["skin"])
    for ob, name in parts.items():
        slot(ob, name)
    drop_hidden(body)
    outfit = clothes + boots
    # Folds live in the relief picture: dense cloth can lose vertices. Stripes cannot.
    for ob in outfit:
        keep = 0.62 if ob in clothes[:1] and len(ob.data.vertices) > 6000 else 0.5 if ob not in clothes[:1] and len(ob.data.vertices) > 900 else 1
        if keep < 1:
            m = ob.modifiers.new("Alleger", "DECIMATE"); m.ratio = keep
            bpy.context.view_layer.objects.active = ob
            bpy.ops.object.modifier_move_to_index(modifier=m.name, index=0)
            bpy.ops.object.modifier_apply(modifier=m.name)
    for ob in outfit + [body]:
        ob.data.update()
    if spec.get("crew"):
        # The boot shaft never shows under the trousers: it could only poke through.
        for ob in boots:
            bm = bmesh.new(); bm.from_mesh(ob.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if (ob.matrix_world @ v.co).z > 0.14], context="VERTS")
            bm.to_mesh(ob.data); bm.free()
    for i, under in enumerate(outfit):
        for over in outfit[:i]:
            settle(under, over, 0.009, 1)
    for over in outfit:
        settle(body, over, 0.005, 3)
    misshape(rig, spec)
    relax(rig)
    everything = [body] + list(parts)
    hip = rig.data.bones["thigh_l"].head_local.z
    for ob in everything:
        paint(ob, 99 if ob not in clothes else 0.16 if spec.get("crew") else -1 if any(k in ob.data.name + ob.name for k in ("sweater", "t-shirt")) else hip * 1.06)
        for m in list(ob.modifiers):
            if m.type != "ARMATURE":
                ob.modifiers.remove(m)
        me = ob.data
        for i in range(len(me.uv_layers) - 1, 0, -1):
            me.uv_layers.remove(me.uv_layers[i])
        me.uv_layers[0].name = "UVMap"
        bpy.context.view_layer.objects.active = ob
        for poly in me.polygons:
            poly.use_smooth = True
    used = {ob.data.materials[0].name for ob in everything}
    for ob, name in parts.items():
        if name.startswith("cheveux"):
            TONES[name] = mean_light(ob, lambda p: True, name)
        elif name.startswith("habit"):
            tinted = ob.data.color_attributes["Color"].data
            if any(c.color[0] > 0.5 for c in tinted):
                TONES[name] = mean_light(ob, lambda p: tinted[p.loop_start].color[0] > 0.5, name)
    for ob in everything:
        matrix = ob.matrix_world.copy()
        ob.parent = None; ob.matrix_world = Matrix()
        if matrix != Matrix():
            ob.data.transform(matrix, shape_keys=True)
    bake_pose(rig, everything)
    if spec.get("crew"):
        gear = Gear(rig, clothes[0], body)
        gear.helmet(); gear.harness("mat_sangle", True); gear.bands()
        parts.update((ob, "") for ob in gear.made)
    slings = []
    if spec.get("gear"):
        gear = Gear(rig, clothes[0], body)
        glow = getattr(gear, spec["gear"])(parts, eyes)
        parts.update((ob, "") for ob in gear.made if ob is not glow)
        if glow:
            kit(glow)
            glow.name = glow.data.name = "Glow"
            slings = [glow]
    if spec.get("rescued"):
        gear = Gear(rig, clothes[0], body)
        gear.harness("mat_secours", False)
        for ob in gear.made:
            kit(ob)
        slings = [join(gear.made, "Harnais")]
    for ob in parts:
        if ob.data.materials[0].name in KIT:
            kit(ob)
    limbs = still_pieces(body)
    skin = join([body, lashes, teeth], "Corps")
    rest = join([p for p in parts if p not in (lashes, teeth)] + limbs, "Habits")
    for ob in (skin, rest, *slings):
        ob.parent = rig
        for m in list(ob.modifiers):
            ob.modifiers.remove(m)
        ob.modifiers.new("Armature", "ARMATURE").object = rig
    rig.name = rig.data.name = "Squelette"
    # The figure has its own height, and stands on its soles.
    size = Matrix.Scale(spec["tall"] / (world(skin)[:, 2].max() - min(world(ob)[:, 2].min() for ob in (skin, rest, *slings))), 4)
    rig.data.transform(size)
    for ob in (skin, rest, *slings):
        ob.data.transform(size, shape_keys=True)
    low = min(world(ob)[:, 2].min() for ob in (skin, rest, *slings))
    lift = Matrix.Translation((0, 0, -low))
    rig.data.transform(lift)
    for ob in (skin, rest, *slings):
        ob.data.transform(lift, shape_keys=True)
    for ob in (skin, rest, *slings):
        # A sixteenth of a millimetre is plenty, and packs into two thirds of the bytes.
        for block in (ob.data.shape_keys.key_blocks if ob.data.shape_keys else [ob.data]):
            points = block.data if hasattr(block, "data") else block.vertices
            co = np.empty(len(points) * 3); points.foreach_get("co", co)
            points.foreach_set("co", np.round(co * 16384) / 16384)
        uv = ob.data.uv_layers[0].data
        at = np.empty(len(uv) * 2); uv.foreach_get("uv", at); uv.foreach_set("uv", np.round(at * 8192) / 8192)
        for v in ob.data.vertices:
            held = sorted(v.groups, key=lambda g: -g.weight)[:4]
            whole = sum(g.weight for g in held) or 1
            share = [round(g.weight / whole * 32) for g in held[1:]]
            for g in v.groups:
                g.weight = 0
            for g, w in zip(held, [32 - sum(share)] + share):
                g.weight = w / 32
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{who}.glb", export_format="GLB", export_image_format="NONE", export_skins=True,
                              export_morph=True, export_morph_normal=False, export_animations=False, export_vertex_color="ACTIVE", export_def_bones=False,
                              export_all_influences=False, export_influence_nb=4, export_yup=True)
    mend(f"{OUT}/{who}.glb")
    tall = max(world(ob)[:, 2].max() for ob in (skin, rest, *slings))
    print(f"BUILT {who} {tall:.2f} m, {len(skin.data.vertices)}+{len(rest.data.vertices)} vertices, {os.path.getsize(f'{OUT}/{who}.glb') // 1024} KiB", flush=True)
    return used


def mean_light(ob, faces, name):
    """Average brightness of the cloth that takes a colour: the shader divides by it."""
    texture = bpy.data.images.load(source(name)[0], check_existing=True)
    w, h = texture.size
    px = np.empty(w * h * 4, dtype=np.float32); texture.pixels.foreach_get(px); px = px.reshape(h, w, 4)
    uv = ob.data.uv_layers[0].data
    at = [(int(uv[l].uv[1] * h) % h, int(uv[l].uv[0] * w) % w) for p in ob.data.polygons if faces(p) for l in p.loop_indices]
    seen = np.array([px[a] for a in at]) if at else np.ones((1, 4))
    seen = seen[seen[:, 3] > 0.5] if (seen[:, 3] > 0.5).any() else seen
    return round(PALE.get(name, 1) * float((seen[:, :3] @ np.array([0.2126, 0.7152, 0.0722])).mean()), 4)


def settle(under, over, gap, edge):
    """Tuck one layer beneath another, and drop what can no longer be seen."""
    tree = BVHTree.FromObject(over, bpy.context.evaluated_depsgraph_get())
    me = under.data; hidden = np.zeros(len(me.vertices), bool); moves = {}
    for v in me.vertices:
        out = v.normal
        hit = tree.ray_cast(v.co - out * 0.02, out, 0.065)
        if hit[0] is None or abs(hit[1].dot(out)) < 0.35:
            continue
        depth = (hit[0] - v.co).dot(out)
        hidden[v.index] = True
        if depth < gap:
            moves[v.index] = out * (depth - gap)
    near = {v.index: [] for v in me.vertices}
    for e in me.edges:
        a, b = e.vertices; near[a].append(b); near[b].append(a)
    # Only where the cover is certain all around: hems and collars keep their edge.
    inner = hidden.copy()
    for _ in range(edge):
        inner = np.array([inner[i] and all(inner[n] for n in near[i]) for i in range(len(inner))])
    for i, shift in moves.items():
        me.vertices[i].co += shift
        if me.shape_keys:
            for key in me.shape_keys.key_blocks:
                key.data[i].co += shift
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.flatnonzero(inner)], context="VERTS")
    bm.to_mesh(me); bm.free()


class Gear:
    """What a rescue crew carries, laid on the cloth it is worn over."""

    def __init__(self, rig, cloth, skin):
        self.rig, self.cloth, self.made = rig, cloth, []
        # The arms hang in front of the flanks: each region is probed alone.
        names = {g.index: g.name for g in cloth.vertex_groups}
        heavy = [names[max(v.groups, key=lambda g: g.weight).group] if v.groups else "" for v in cloth.data.vertices]
        def part(test):
            faces = [tuple(p.vertices) for p in cloth.data.polygons if all(test(heavy[i]) for i in p.vertices)]
            return BVHTree.FromPolygons([v.co for v in cloth.data.vertices], faces)
        self.trunk = self.tree = part(lambda n: not any(k in n for k in ("arm", "hand")))
        self.limbs = {side + kind: part(lambda n, s=side, k=kind: n.endswith(s) and any(w in n for w in (("arm", "hand") if k == "arm" else ("thigh", "calf", "foot")))) for side in "lr" for kind in ("arm", "leg")}
        self.skin = skin
        self.kd = kdtree.KDTree(len(cloth.data.vertices))
        for v in cloth.data.vertices:
            if not any(k in heavy[v.index] for k in ("arm", "hand")):
                self.kd.insert(v.co, v.index)
        self.kd.balance()

    def bone(self, name, along=0.0):
        b = self.rig.data.bones[name]
        return b.head_local.lerp(b.tail_local, along)

    def mesh(self, name, material, verts, faces, bone=None, uv=None):
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        return self.dress(ob, material, bone, uv)

    def dress(self, ob, material, bone=None, uv=None):
        me = ob.data
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
            for loop in me.loops:
                me.uv_layers[0].data[loop.index].uv = uv[loop.vertex_index] if uv else (me.vertices[loop.vertex_index].co.x * 8, me.vertices[loop.vertex_index].co.z * 8)
        me.uv_layers[0].name = "UVMap"
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=0.7)
        slot(ob, material)
        if bone:
            ob.vertex_groups.new(name=bone).add(range(len(me.vertices)), 1.0, "REPLACE")
        else:
            names = {g.index: g.name for g in self.cloth.vertex_groups}
            groups = {}
            for v in me.vertices:
                total = {}
                for _, i, dist in self.kd.find_n(v.co, 3):
                    for g in self.cloth.data.vertices[i].groups:
                        total[names[g.group]] = total.get(names[g.group], 0) + g.weight / (dist + 0.002)
                whole = sum(total.values()) or 1
                for n, w in total.items():
                    if n not in groups:
                        groups[n] = ob.vertex_groups.new(name=n)
                    groups[n].add([v.index], w / whole, "REPLACE")
        self.made.append(ob)
        return ob

    def solid(self, material, bone, at, size, bevel=0.2, turn=None):
        """A rounded box."""
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(size) * bevel, segments=3, profile=0.6, affect="EDGES")
        if turn:
            bmesh.ops.transform(bm, matrix=turn, verts=bm.verts)
        bmesh.ops.translate(bm, vec=at, verts=bm.verts)
        me = bpy.data.meshes.new("Solide"); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new("Solide", me); bpy.context.collection.objects.link(ob)
        for p in me.polygons:
            p.use_smooth = True
        return self.dress(ob, material, bone)

    def ribbon(self, path, width, material, closed=False, lift=0.006, thick=0.004, bone=None):
        """Webbing along points already on the cloth."""
        n = len(path); verts, faces, uv = [], [], []
        far = 0.0
        for i, (p, normal) in enumerate(path):
            a = path[(i - 1) % n if closed else max(i - 1, 0)][0]; b = path[(i + 1) % n if closed else min(i + 1, n - 1)][0]
            across = normal.cross((b - a).normalized()).normalized() * width * 0.5
            far += (p - path[i - 1][0]).length if i else 0
            for side, out in ((-1, 0), (-1, 1), (1, 1), (1, 0)):
                verts.append(p + across * side * (1 if not out else 0.94) + normal * (lift - 0.004 + thick * out)); uv.append((side * 0.5 + 0.5, far / width))
        for i in range(n if closed else n - 1):
            for k in range(4):
                a, b, c, d = i * 4 + k, i * 4 + (k + 1) % 4, ((i + 1) % n) * 4 + (k + 1) % 4, ((i + 1) % n) * 4 + k
                faces.append((a, b, c, d))
        return self.mesh("Sangle", material, verts, faces, bone, uv)

    def ring(self, centre, axis, reach, steps=40, only=None):
        """The cloth around an axis, seen from `reach` away."""
        axis = axis.normalized(); u = axis.orthogonal().normalized(); w = axis.cross(u); found = []
        for i in range(steps):
            out = u * np.cos(i * 2 * np.pi / steps) + w * np.sin(i * 2 * np.pi / steps)
            hit = self.tree.ray_cast(centre + out * reach, -out, reach)
            if hit[0]:
                found.append((hit[0].copy(), out))
        # A strap pulled tight bridges the folds.
        away = [(p - centre).dot(o) for p, o in found]; n = len(found)
        smooth = [max(away[i], sum(away[(i + k) % n] for k in range(-3, 4)) / 7) for i in range(n)]
        return [(centre + (p - centre - o * (p - centre).dot(o)) + o * smooth[i], o) for i, (p, o) in enumerate(found)]

    def lay(self, points, steps=26):
        """A strap through rough points, dropped on the cloth."""
        points = [Vector(p) for p in points]; laid = []
        for i in range(steps + 1):
            t = i / steps * (len(points) - 1); k = min(int(t), len(points) - 2)
            p = points[k].lerp(points[k + 1], t - k)
            axis = Vector((p.x, points[3].y, p.z)); way = axis - p
            where, normal, _, _ = self.tree.ray_cast(p, way.normalized(), way.length) if way.length > 0.2 else self.tree.find_nearest(p)
            if where is None:
                continue
            laid.append((where, (p - where).normalized() if (p - where).length > 0.004 else normal))
        for _ in range(3):
            laid = [laid[0]] + [((laid[i - 1][0] + laid[i][0] * 2 + laid[i + 1][0]) / 4, (laid[i - 1][1] + laid[i][1] + laid[i + 1][1]).normalized()) for i in range(1, len(laid) - 1)] + [laid[-1]]
        return laid

    def helmet(self):
        co = world(self.skin); neck = self.bone("head").z
        head = co[co[:, 2] > neck + 0.03]
        top = head[:, 2].max(); front = head[head[:, 2] > top - 0.09]
        centre = Vector((0, (front[:, 1].max() + front[:, 1].min()) / 2, top - 0.105))
        size = Vector(((front[:, 0].max() - front[:, 0].min()) / 2 + 0.012, (front[:, 1].max() - front[:, 1].min()) / 2 + 0.016, 0.116))
        rows, cols = 18, 56; verts, faces = [], []
        for r in range(rows + 1):
            for c in range(cols):
                a = c * 2 * np.pi / cols; ahead = np.cos(a)
                # The rim rides above the brow and drops behind the ears and nape.
                low = np.interp(ahead, [-1, -0.4, 0.3, 1], [-0.62, -0.50, -0.06, 0.16])
                up = low + (np.pi / 2 - low) * (r / rows)
                ridge = 1 + 0.022 * max(0, np.cos(up)) * (np.exp(-((abs(np.sin(a) * np.cos(up)) - 0.28) / 0.06) ** 2)) * np.sin(max(up, 0))
                flare = 1 + 0.05 * max(0, 1 - r / 2.0) * max(0, ahead)
                p = Vector((np.sin(a) * np.cos(up) * size.x, ahead * np.cos(up) * size.y, np.sin(up) * size.z)) * ridge
                p.x *= flare; p.y *= flare
                verts.append(centre + p)
        for r in range(rows):
            for c in range(cols):
                faces.append((r * cols + c, r * cols + (c + 1) % cols, (r + 1) * cols + (c + 1) % cols, (r + 1) * cols + c))
        shell = self.mesh("Casque", "mat_coque", verts, faces, "head")
        bpy.context.view_layer.objects.active = shell
        for kind, values in (("SOLIDIFY", dict(thickness=0.006, offset=1)),):
            m = shell.modifiers.new(kind, kind)
            for k, v in values.items():
                setattr(m, k, v)
            bpy.ops.object.modifier_apply(modifier=m.name)
        rim = [(Vector(verts[c]), (Vector(verts[c]) - centre).normalized()) for c in range(cols)]
        self.ribbon(rim, 0.012, "mat_caoutchouc", True, 0.004, 0.007, "head")
        band = []
        for c in range(cols):
            p = Vector(verts[5 * cols + c]); band.append((p, (p - centre).normalized()))
        self.ribbon(band, 0.022, "mat_bande", True, 0.0125, 0.002, "head")
        brow = Vector((0, centre.y + size.y + 0.018, centre.z + 0.060))
        self.solid("mat_caoutchouc", "head", brow, (0.062, 0.030, 0.040), 0.3)
        self.solid("mat_lampe", "head", brow + Vector((0, 0.0155, 0)), (0.046, 0.004, 0.026), 0.3)
        for side in (-1, 1):
            ear = Vector((side * (size.x - 0.004), centre.y - 0.012, centre.z - 0.062))
            self.solid("mat_caoutchouc", "head", ear, (0.026, 0.058, 0.076), 0.42)
            self.solid("mat_sac", "head", ear + Vector((side * 0.013, 0, 0)), (0.010, 0.042, 0.058), 0.45)
        # Chin strap, from the rim behind each temple to under the jaw.
        jaw = co[(co[:, 2] > neck - 0.03) & (co[:, 2] < neck + 0.07) & (np.abs(co[:, 0]) < 0.02)]
        chin = Vector((0, jaw[:, 1].max() - 0.026, jaw[jaw[:, 1] > jaw[:, 1].max() - 0.035][:, 2].min()))
        face_tree = BVHTree.FromObject(self.skin, bpy.context.evaluated_depsgraph_get())
        for side in (-1, 1):
            start = Vector((side * size.x, centre.y + 0.030, centre.z - 0.050)); path = []
            for i in range(17):
                p = start.lerp(chin, i / 16); away = Vector((side * (1.05 - i / 16), 0, -(i / 16) ** 2)).normalized()
                where, normal, _, _ = face_tree.ray_cast(p + away * 0.12, -away, 0.2)
                if where:
                    path.append((where, normal))
            self.ribbon(path, 0.013, "mat_sangle", False, 0.005, 0.002, "head")

    def harness(self, webbing, loaded):
        hip, chest = self.bone("pelvis"), self.bone("spine_03", 0.5)
        up = Vector((0, 0, 1)); waist = self.ring(Vector((0, self.bone("spine_01").y, hip.z + 0.085)), up, 0.4, 56)
        self.ribbon(waist, 0.050, webbing, True, 0.009, 0.006)
        z = self.bone("upperarm_l").z; mid = chest.y
        strap = {}
        for side in (-1, 1):
            strap[side] = self.lay([(side * 0.105, mid + 0.30, hip.z + 0.10), (side * 0.105, mid + 0.30, z - 0.14), (side * 0.095, mid + 0.16, z + 0.09), (side * 0.095, mid, z + 0.16), (side * 0.095, mid - 0.16, z + 0.09), (side * 0.10, mid - 0.30, z - 0.14), (side * 0.10, mid - 0.30, hip.z + 0.10)], 44)
            self.ribbon(strap[side], 0.046, webbing, False, 0.008, 0.005)
            leg = self.bone("thigh_l" if side < 0 else "thigh_r", 0.17); leg.x = side * abs(leg.x)
            self.tree = self.limbs["lleg" if side < 0 else "rleg"]
            loop = self.ring(leg, Vector((side * 0.55, 0, 1)), 0.18, 40)
            self.ribbon(loop, 0.042, webbing, True, 0.008, 0.005, "thigh_l" if side < 0 else "thigh_r")
            self.tree = self.trunk
            y = max(p.y for p, _ in strap[side])
            self.solid("mat_acier", "spine_03", Vector((side * 0.105, y + 0.008, z - 0.10)), (0.054, 0.007, 0.030), 0.35)
        bar = [(p, o) for p, o in self.ring(Vector((0, mid, z - 0.135)), up, 0.4, 56) if o.y > 0.35]
        self.ribbon(sorted(bar, key=lambda e: e[0].x), 0.030, webbing, False, 0.011, 0.005)
        belly = max(waist, key=lambda e: e[1].y)[0]
        self.solid("mat_acier", "pelvis", belly + Vector((0, 0.017, 0)), (0.060, 0.012, 0.044), 0.35)
        # A ring and a carabiner hang from the ventral point.
        for centre_z, radius, thin, wide in ((-0.040, 0.021, 0.0042, 1.0), (-0.092, 0.036, 0.0050, 0.62)):
            verts, faces = [], []
            for i in range(28):
                a = i * 2 * np.pi / 28
                for k in range(8):
                    b = k * np.pi / 4; r = radius + thin * np.cos(b)
                    verts.append(belly + Vector((np.sin(a) * r * wide, 0.024 + thin * np.sin(b), centre_z + np.cos(a) * r)))
                    faces.append((i * 8 + k, i * 8 + (k + 1) % 8, ((i + 1) % 28) * 8 + (k + 1) % 8, ((i + 1) % 28) * 8 + k))
            self.mesh("Anneau", "mat_acier", verts, faces, "pelvis")
        if not loaded:
            return
        # Radio on the strap, pouches on the belt.
        where = strap[-1][10][0]
        self.solid("mat_caoutchouc", "spine_03", where + Vector((0, 0.028, -0.015)), (0.056, 0.034, 0.105), 0.18)
        self.solid("mat_acier", "spine_03", where + Vector((0, 0.046, 0.005)), (0.036, 0.003, 0.022), 0.3)
        self.solid("mat_caoutchouc", "spine_03", where + Vector((-0.019, 0.024, 0.085)), (0.009, 0.009, 0.11), 0.35)
        for a in (0.9, -0.9, 1.6, -1.6):
            p, o = min(waist, key=lambda e: abs(np.arctan2(e[1].x, e[1].y) - a))
            self.solid("mat_sangle", "pelvis", p + o * 0.030 - Vector((0, 0, 0.030)), (0.082, 0.044, 0.105), 0.22, Matrix.Rotation(-a, 4, "Z"))
        back = min(self.ring(Vector((0, mid, z - 0.22)), up, 0.4, 56), key=lambda e: e[1].y)[0]
        self.solid("mat_sac", "spine_03", back + Vector((0, -0.078, 0.0)), (0.29, 0.155, 0.44), 0.30)
        self.solid("mat_sac", "spine_03", back + Vector((0, -0.160, -0.075)), (0.215, 0.052, 0.20), 0.34)
        self.solid("mat_sac", "spine_03", back + Vector((0, -0.080, 0.215)), (0.255, 0.150, 0.070), 0.45)
        for x in (-0.088, 0.088):
            self.solid("mat_sangle", "spine_03", back + Vector((x, -0.080, 0.0)), (0.026, 0.166, 0.455), 0.25)
        self.solid("mat_bande", "spine_03", back + Vector((0, -0.157, 0.105)), (0.215, 0.006, 0.026), 0.3)

    def links(self, path, bone=None, size=0.038, material="mat_rouille"):
        """A chain along a path: every other link turned a quarter."""
        far = [0.0]
        for a, b in zip(path, path[1:]):
            far.append(far[-1] + (Vector(b) - Vector(a)).length)
        count = int(far[-1] / (size * 1.5)); verts, faces = [], []
        for n in range(count):
            at = (n + 0.5) / count * far[-1]; k = max(1, int(np.searchsorted(far, at)))
            a, b = Vector(path[k - 1]), Vector(path[k]); c = a.lerp(b, (at - far[k - 1]) / max(far[k] - far[k - 1], 1e-6))
            along = (b - a).normalized(); side = along.orthogonal().normalized(); up = along.cross(side)
            if n % 2:
                side, up = up, side
            first = len(verts)
            for i in range(10):
                t = i * 2 * np.pi / 10; out = along * np.cos(t) + side * np.sin(t)
                middle = c + along * np.cos(t) * size + side * np.sin(t) * size * 0.62
                for j in range(5):
                    u = j * 2 * np.pi / 5
                    verts.append(middle + (out * np.cos(u) + up * np.sin(u)) * size * 0.21)
                    faces.append((first + i * 5 + j, first + i * 5 + (j + 1) % 5, first + (i + 1) % 10 * 5 + (j + 1) % 5, first + (i + 1) % 10 * 5 + j))
        return self.mesh("Chaine", material, verts, faces, bone)

    def tube(self, path, radius, material, bone, sides=10):
        """A pipe through points, with a radius for each when a list is given."""
        verts, faces = [], []
        radii = radius if isinstance(radius, (list, tuple)) else [radius] * len(path)
        side = None
        for i, p in enumerate(path):
            along = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
            side = (along.orthogonal() if side is None else side - along * side.dot(along)).normalized(); up = along.cross(side)
            for k in range(sides):
                a = k * 2 * np.pi / sides
                verts.append(Vector(p) + (side * np.cos(a) + up * np.sin(a)) * radii[i])
        for i in range(len(path) - 1):
            for k in range(sides):
                faces.append((i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k))
        faces += [tuple(range(sides)), tuple(range((len(path) - 1) * sides, len(path) * sides))]
        return self.mesh("Tube", material, verts, faces, bone)

    def without_head(self, parts, eyes):
        """Nothing above the collar: what a machine or a mask replaces."""
        neck = self.bone("neck_01", 0.45).z
        for ob in [self.skin] + [p for p in parts if ob_kind(p) in ("oeil", "cils", "sourcils", "cheveux", "mat")]:
            bm = bmesh.new(); bm.from_mesh(ob.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > neck], context="VERTS")
            bm.to_mesh(ob.data); bm.free()

    def camera(self, parts, eyes):
        """The Watchers look through a survey camera."""
        self.without_head(parts, eyes)
        n = self.bone("neck_01"); h = self.bone("head"); at = Vector((0, h.y + 0.035, h.z + 0.115))
        self.tube([n + Vector((0, -0.005, -0.02)), h, at - Vector((0, 0.02, 0.07))], [0.066, 0.050, 0.040], "mat_caoutchouc", "neck_01", 18)
        rim = self.bone("neck_01", 0.45)
        self.tube([rim + Vector((0, 0.004, z)) for z in (-0.030, -0.026, 0.004, 0.010)], [0.074, 0.082, 0.080, 0.060], "mat_acier", "neck_01", 28)
        for k in range(7):
            p = n.lerp(at - Vector((0, 0.02, 0.07)), 0.2 + 0.11 * k)
            self.tube([p - Vector((0, 0, 0.004)), p, p + Vector((0, 0, 0.004))], [0.045, 0.054, 0.045], "mat_caoutchouc", "head" if k > 3 else "neck_01", 14)
        self.solid("mat_boitier", "head", at, (0.170, 0.290, 0.150), 0.12)
        self.solid("mat_boitier", "head", at + Vector((0, 0.050, 0.086)), (0.196, 0.330, 0.012), 0.35)
        self.solid("mat_caoutchouc", "head", at + Vector((0, -0.150, 0)), (0.140, 0.020, 0.120), 0.25)
        for side in (-1, 1):
            self.solid("mat_acier", "head", at + Vector((side * 0.088, -0.02, 0.0)), (0.010, 0.150, 0.090), 0.3)
            for z in (-0.045, 0.045):
                self.tube([at + Vector((side * 0.052, 0.140, z)), at + Vector((side * 0.052, 0.156, z))], 0.013, "mat_acier", "head", 12)
            down = self.bone("spine_02")
            self.tube([at + Vector((side * 0.045, -0.155, -0.03)), at + Vector((side * 0.060, -0.215, -0.10)), Vector((side * 0.075, n.y - 0.13, n.z - 0.02)), Vector((side * 0.06, down.y - 0.155, down.z + 0.10)), Vector((side * 0.045, down.y - 0.10, down.z - 0.04))], 0.0085, "mat_caoutchouc", None, 8)
        f = at + Vector((0, 0.145, 0))
        self.tube([f, f + Vector((0, 0.020, 0)), f + Vector((0, 0.022, 0)), f + Vector((0, 0.060, 0)), f + Vector((0, 0.062, 0)), f + Vector((0, 0.084, 0)), f + Vector((0, 0.080, 0)), f + Vector((0, 0.050, 0))], [0.062, 0.062, 0.055, 0.055, 0.060, 0.060, 0.050, 0.046], "mat_caoutchouc", "head", 28)
        return self.tube([f + Vector((0, 0.050, 0)), f + Vector((0, 0.060, 0)), f + Vector((0, 0.066, 0)), f + Vector((0, 0.069, 0))], [0.045, 0.040, 0.026, 0.008], "mat_oeilleton", "head", 24)

    def bagages(self, parts, eyes):
        """Everything he was ever asked to carry, tied to his back."""
        low, top = self.bone("spine_01"), self.bone("upperarm_l"); axis = self.bone("spine_03")
        back = min(self.ring(Vector((0, axis.y, axis.z)), Vector((0, 0, 1)), 0.7, 56), key=lambda e: e[1].y)[0]
        lean = 0.42
        def bag(material, x, y, z, size, turn=0.0, straps=2, corners=True):
            m = Matrix.Rotation(-lean, 4, "X") @ Matrix.Rotation(turn, 4, "Y")
            at = back + Vector((x, y, z)); self.solid(material, "spine_03", at, size, 0.16, m)
            for i in range(straps):
                o = (i - (straps - 1) / 2) * size[0] * 0.5
                self.solid("mat_sangle", "spine_03", at + m @ Vector((o, 0, 0)), (0.030, size[1] + 0.010, size[2] + 0.010), 0.16, m)
                self.solid("mat_rouille", "spine_03", at + m @ Vector((o, -size[1] / 2 - 0.006, size[2] * 0.2)), (0.044, 0.008, 0.034), 0.3, m)
            if corners:
                for a in (-1, 1):
                    for b in (-1, 1):
                        self.solid("mat_rouille", "spine_03", at + m @ Vector((a * (size[0] / 2 - 0.022), 0, b * (size[2] / 2 - 0.022))), (0.052, size[1] + 0.006, 0.052), 0.3, m)
        bag("mat_malle", 0.0, -0.16, -0.10, (0.62, 0.24, 0.42), 0.03)
        bag("mat_valise", -0.06, -0.10, 0.27, (0.50, 0.19, 0.32), -0.10)
        bag("mat_carton", 0.20, -0.36, -0.02, (0.30, 0.18, 0.30), 0.16, 1, False)
        bag("mat_valise", -0.17, -0.35, 0.10, (0.34, 0.15, 0.26), 0.22)
        bag("mat_malle", 0.10, -0.04, 0.50, (0.40, 0.20, 0.20), 0.08, 2, False)
        for side in (-1, 1):
            z = top.z; y = axis.y
            strap = self.lay([(side * 0.20, y + 0.45, low.z), (side * 0.20, y + 0.45, z - 0.16), (side * 0.19, y + 0.30, z + 0.14), (side * 0.19, y, z + 0.28), (side * 0.19, y - 0.28, z + 0.14), (side * 0.22, y - 0.45, z - 0.2), (side * 0.22, y - 0.45, low.z)], 40)
            self.tube([p + o * 0.016 for p, o in strap], 0.017, "mat_corde", None, 8)
        belt = self.ring(Vector((0, low.y, low.z + 0.06)), Vector((0, 0, 1)), 0.7, 48)
        self.tube([p + o * 0.015 for p, o in belt + belt[:1]], 0.018, "mat_corde", None, 8)

    def chaines(self, parts, eyes):
        """The Penitent: an iron face under the hood, chains round the robe and from the wrists."""
        co = world(self.skin); head = self.bone("head"); front = co[co[:, 2] > head.z][:, 1].max()
        me = self.skin.data; names = {g.index: g.name for g in self.skin.vertex_groups}
        sight = world(eyes); pupils = [Vector(sight[sight[:, 0] * s > 0].mean(axis=0)) for s in (-1, 1)]
        def masked(v):
            p = v.co
            return p.z > head.z - 0.01 and p.y > front - 0.115 and abs(v.normal.x) < 0.93 and p.z < co[:, 2].max() - 0.05 and all((Vector((p.x, 0, p.z)) - Vector((e.x, 0, e.z))).length > 0.021 for e in pupils)
        use = {v.index: i for i, v in enumerate(v for v in me.vertices if masked(v))}
        verts = [me.vertices[i].co + me.vertices[i].normal * 0.009 for i in use]
        faces = [tuple(use[i] for i in p.vertices) for p in me.polygons if all(i in use for i in p.vertices)]
        plate = self.mesh("Masque", "mat_rouille", verts, faces, "head")
        bpy.context.view_layer.objects.active = plate
        for kind, values in (("SMOOTH", dict(factor=0.6, iterations=6)), ("SOLIDIFY", dict(thickness=0.007, offset=1))):
            m = plate.modifiers.new(kind, kind)
            for k, v in values.items():
                setattr(m, k, v)
            bpy.ops.object.modifier_apply(modifier=m.name)
        slot(eyes, "mat_braise")
        hip, chest = self.bone("pelvis"), self.bone("spine_03", 0.5); up = Vector((0, 0, 1)); y = chest.y; z = self.bone("upperarm_l").z
        for height, tilt, reach in ((hip.z + 0.10, 0.10, 0.6), (hip.z + 0.17, -0.12, 0.6), (chest.z - 0.02, 0.22, 0.6)):
            loop = self.ring(Vector((0, y, height)), Vector((tilt, 0.1, 1)), reach, 44)
            self.links([p + o * 0.018 for p, o in loop + loop[:1]])
        for side in (-1, 1):
            strap = self.lay([(side * -0.20, y + 0.45, hip.z + 0.05), (side * -0.08, y + 0.45, z - 0.25), (side * 0.12, y + 0.28, z + 0.08), (side * 0.13, y, z + 0.22), (side * 0.12, y - 0.28, z + 0.08), (side * -0.06, y - 0.45, z - 0.25), (side * -0.20, y - 0.45, hip.z + 0.05)], 44)
            self.links([p + o * 0.018 for p, o in strap])
        for tag in "lr":
            self.tree = self.limbs[tag + "arm"]
            fore, hand = self.bone("lowerarm_" + tag, 0.82), self.bone("hand_" + tag, 0.6)
            along = self.bone("hand_" + tag) - self.bone("lowerarm_" + tag)
            for k in range(2):
                centre = fore - along.normalized() * 0.055 * k; axis = along.normalized(); u = axis.orthogonal().normalized(); w = axis.cross(u)
                self.tube([centre + (u * np.cos(a) + w * np.sin(a)) * 0.068 for a in np.linspace(0, 2 * np.pi, 21)], 0.013, "mat_rouille", "lowerarm_" + tag, 8)
            self.links([fore, hand + Vector((0, 0.03, -0.10)), hand + Vector((0, 0.05, -0.34)), hand + Vector((0, 0.03, -0.62))], "hand_" + tag, 0.042)
        return None

    def bands(self):
        for name in ("upperarm_l", "upperarm_r", "calf_l", "calf_r"):
            along = 0.60 if "arm" in name else 0.42
            b = self.rig.data.bones[name]
            self.tree = self.limbs[name[-1] + ("arm" if "arm" in name else "leg")]
            loop = self.ring(self.bone(name, along), b.tail_local - b.head_local, 0.16, 32)
            self.ribbon(loop, 0.048, "mat_bande", True, 0.010, 0.002, name)
        for name in ("calf_l", "calf_r"):
            top = self.bone(name, 0.02)
            hit = self.limbs[name[-1] + "leg"].ray_cast(top + Vector((0, 0.3, 0)), Vector((0, -1, 0)), 0.4)[0]
            if hit:
                self.solid("mat_caoutchouc", name, hit + Vector((0, 0.004, 0.0)), (0.100, 0.030, 0.140), 0.48)


KINDS = {"peau": "skins", "cuir": "skins", "oeil": "eyes/materials", "cils": "eyelashes", "sourcils": "eyebrows", "cheveux": "hair", "habit": "clothes"}


def source(name):
    """Colour, normal and occlusion pictures of a material, as its .mhmat says."""
    kind, _, which = name.partition("_")
    folder = os.path.join(DATA, KINDS[kind], "" if kind == "oeil" else which)
    sheet = which + ".mhmat" if kind == "oeil" else next(f for f in sorted(os.listdir(folder)) if f.endswith(".mhmat"))
    found = {}
    for line in open(os.path.join(folder, sheet), errors="replace"):
        p = line.split(maxsplit=1)
        if len(p) == 2 and p[0].lower() in ("diffusetexture", "normalmaptexture", "aomaptexture"):
            path = os.path.join(folder, os.path.basename(p[1].strip()))
            if os.path.exists(path):
                found[p[0].lower()] = path
    return [found.get(k) for k in ("diffusetexture", "normalmaptexture", "aomaptexture")]


PRINT = 18
PALE = {"habit_cortu_cargo_pants": 2.6, "habit_shoes04": 1.5, "habit_shoes03": 1.6, "habit_male_worksuit01": 0.62,
        **{f"habit_{n}": 0.66 for n in ("male_casualsuit03", "male_casualsuit05", "male_casualsuit06", "female_casualsuit01")}}
PLAIN = {
    "habit_male_casualsuit06": [(0.195, 0.11, 0.30, 0.17), (0.445, 0.12, 0.625, 0.205), (0.73, 0.15, 0.76, 0.18)],
    "habit_female_casualsuit01": [(0.70, 0.145, 0.88, 0.315)],
}
PARAMS = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

[params]

compress/mode=4
compress/rdo_quality_loss=%s
compress/normal_map=%d
mipmaps/generate=true
process/fix_alpha_border=true
detect_3d/compress_to=0
"""


def texture(name):
    from PIL import Image, ImageChops, ImageFilter
    from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter
    folder = os.path.join(OUT, "textures"); os.makedirs(folder, exist_ok=True)
    def save(picture, name, normal=0):
        path = f"{folder}/{name}.webp"
        picture.save(path, quality=90 if not normal else 84, method=6)
        if not os.path.exists(path + ".import"):
            open(path + ".import", "w").write(PARAMS % (12.0, normal))
    if name.startswith("cuir_") or name.endswith("_hood"):
        return  # person.gd reads the skin and the robe they come from.
    colour, normal, shade = source(name)
    kind = name.partition("_")[0]
    size = {"peau": 1280, "oeil": 512, "cils": 512, "sourcils": 512, "cheveux": 768}.get(kind, 512 if any(k in name for k in ("shoe", "flats", "boots")) else 1024)
    picture = Image.open(colour)
    if name == "habit_male_casualsuit05" or kind == "habit" and picture.mode == "RGBA":
        # Nothing shows through a garment: cut-outs take the cloth beside them.
        px = np.array(picture.convert("RGBA")); hole = (px[..., 3] < 128) | (px[..., :3].max(axis=2) < 12)
        hole = binary_dilation(hole)
        row, col = distance_transform_edt(hole, return_distances=False, return_indices=True)
        picture = Image.fromarray(px[row, col, :3])
    for box in PLAIN.get(name, ()):
        # A printed emblem has no place on Nacre: the cloth around it closes over.
        px = np.array(picture.convert("RGB")).astype(np.float32); n = px.shape[0]
        x0, y0, x1, y1 = (int(v * n) for v in box); part = px[y0:y1, x0:x1]
        soft = np.median(part.reshape(-1, 3), axis=0)
        printed = binary_dilation(np.abs(part - soft).max(axis=2) > PRINT, iterations=n // 220)
        row, col = distance_transform_edt(printed, return_distances=False, return_indices=True)
        filled = part[row, col]; smooth = np.stack([gaussian_filter(filled[..., c], n / 160) for c in range(3)], -1)
        part[printed] = smooth[printed]
        picture = Image.fromarray(px.astype(np.uint8))
    picture = picture.convert("RGBA" if kind in ("cils", "sourcils", "cheveux") else "RGB").resize((size, size), Image.LANCZOS)
    if name in PALE:
        picture = picture.point(lambda v, k=PALE[name]: min(255, int(v * k)))
    if kind == "peau":
        # Only head, forearms and hands are ever bare: the rest keeps its tone, no detail.
        soft = picture.resize((64, 64), Image.BOX).filter(ImageFilter.GaussianBlur(3)).resize((size, size), Image.BICUBIC)
        box = (int(size * 0.13), 0, int(size * 0.62), int(size * 0.85))
        picture.paste(soft.crop(box), box)
    if shade:
        shadow = Image.open(shade).convert("RGB").resize((size, size), Image.LANCZOS)
        picture = Image.composite(picture, ImageChops.multiply(picture, shadow), Image.new("L", (size, size), 90))
    save(picture, name)
    if normal and kind in ("habit",):
        save(Image.open(normal).convert("RGB").resize((size // 2 if size > 512 else 256,) * 2, Image.LANCZOS), name + "_relief", 1)


def save_tones():
    with open(TONES_FILE, "w") as f:
        f.write("extends RefCounted\n## Written by tools/build_people.py: mean brightness of each cloth and hair picture.\nconst LIGHT := {\n")
        f.writelines(f'\t"{k}": {v},\n' for k, v in sorted(TONES.items()))
        f.write("}\n## What the picture of each person takes: skin tint and hair dye.\nconst PEOPLE := {\n")
        f.writelines(f'\t"{k}": {{"tone": "{v.get("tone", "ffffff")}", "dye": "{v.get("dye")}"}},\n' for k, v in PEOPLE.items())
        f.write("}\n## Threats on a human body: tint, dye, then the colour, the share and the embers of their deposit.\nconst CREATURES := {\n")
        f.writelines(f'\t"{k}": {{"tone": "{v["tone"]}", "dye": "{v["dye"]}", "crust": "{v["crust"][0]}", "share": {v["crust"][1]}, "ember": {v["crust"][2]}}},\n' for k, v in CREATURES.items())
        f.write("}\n")


TONES = {}
TONES_FILE = os.path.join(HERE, "../prototype/scripts/people_tones.gd")
if __name__ == "__main__":
    wanted = sys.argv[3:] or list(EVERYONE)
    used = set()
    if os.environ.get("PEOPLE_WORKER") or len(wanted) < 4:
        for person in wanted:
            used |= build(person)
    else:
        jobs = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:3], *wanted[i::4]], env={**os.environ, "PEOPLE_WORKER": "1"}, stdout=subprocess.PIPE, text=True) for i in range(4)]
        for job in jobs:
            for line in job.communicate()[0].splitlines():
                if line.startswith("BUILT"):
                    print(line)
                elif line.startswith("USED"):
                    names, tones = json.loads(line[5:]); used |= set(names); TONES.update(tones)
            assert job.returncode == 0
    if os.environ.get("PEOPLE_WORKER"):
        print("\nUSED " + json.dumps([sorted(used), TONES]))
    else:
        with ThreadPoolExecutor(4) as pool:
            list(pool.map(texture, sorted(n for n in used if n not in KIT)))
        if len(wanted) == len(EVERYONE):
            save_tones()
