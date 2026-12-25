# Light of the town, computed by Cycles for town_bake.gd:
#   blender --background --factory-startup --python light_town.py -- <folder with town.json and its .bin files>
# In: quads (four corners each), some with a rectangle of the light map, the others with one texel.
# Out: lamps.bin (RGBA8 per texel: the lamps, and the sun in alpha), sky.bin (one byte per texel),
# probe.bin (per probe, six faces of five bytes: lamps r g b, sun, sky). All: square root of light / 4.
import json, os, sys, time
import bpy
import numpy as np

folder = sys.argv[sys.argv.index("--") + 1]
info = json.load(open(folder + "/town.json"))
SIZE = info["size"]
start = time.time()


def load(name, kind, width):
    return np.fromfile(folder + "/" + name + ".bin", dtype=kind).reshape(-1, width)


def flip(a):  # Godot's y up to Blender's z up
    a = np.asarray(a).reshape(-1, 3)
    return np.stack([a[:, 0], -a[:, 2], a[:, 1]], axis=1)


pos = flip(load("pos", np.float32, 3)).reshape(-1, 4, 3)  # bottom left, bottom right, top right, top left
nor = flip(load("nor", np.float32, 3)).reshape(-1, 4, 3)
uvs = load("uv", np.float32, 2).reshape(-1, 4, 2)
albedo = load("albedo", np.float32, 3)
flags = load("flags", np.uint8, 1)[:, 0]  # 1 casts a shadow, 2 is cut out by the leaves' picture
chart = load("chart", np.int32, 5)  # x, y, columns, rows (0: one texel, at x, y), turned
probes = flip(load("probes", np.float32, 3))

scene = bpy.context.scene
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.render.threads_mode = "FIXED"
scene.render.threads = max(2, (os.cpu_count() or 4) - info.get("spare", 3))
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 4
scene.cycles.transparent_max_bounces = 12
scene.cycles.sample_clamp_indirect = 3.0
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
background = scene.world.node_tree.nodes["Background"]

image = bpy.data.images.new("map", SIZE, SIZE, float_buffer=True)


def material(name, attribute, leaves=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    node = tree.nodes.new("ShaderNodeBsdfDiffuse")
    if attribute:
        colour = tree.nodes.new("ShaderNodeAttribute")
        colour.attribute_name = attribute
        tree.links.new(colour.outputs["Color"], node.inputs["Color"])
    else:  # what receives: the light is divided by its colour, any but black
        node.inputs["Color"].default_value = (0.8, 0.8, 0.8, 1)
    if leaves:
        picture = tree.nodes.new("ShaderNodeTexImage")
        picture.image = leaves
        picture.interpolation = "Closest"
        hole = tree.nodes.new("ShaderNodeBsdfTransparent")
        both = tree.nodes.new("ShaderNodeMixShader")
        tree.links.new(picture.outputs["Alpha"], both.inputs[0])
        tree.links.new(hole.outputs[0], both.inputs[1])
        tree.links.new(node.outputs[0], both.inputs[2])
        node = both
    tree.links.new(node.outputs[0], out.inputs[0])
    target = tree.nodes.new("ShaderNodeTexImage")
    target.image = image
    tree.nodes.active = target
    return mat


def quads(name, corners, normals=None, uv=None, colours=None, mat=None, ghost=False):
    n = len(corners)
    mesh = bpy.data.meshes.new(name)
    mesh.vertices.add(n * 4)
    mesh.vertices.foreach_set("co", corners.astype(np.float32).ravel())
    # counterclockwise from the front: 0 1 2, 0 2 3
    base = np.arange(n, dtype=np.int32)[:, None] * 4
    idx = (base + np.array([[0, 1, 2, 0, 2, 3]], dtype=np.int32)).ravel()
    mesh.loops.add(n * 6)
    mesh.loops.foreach_set("vertex_index", idx)
    mesh.polygons.add(n * 2)
    mesh.polygons.foreach_set("loop_start", np.arange(0, n * 6, 3, dtype=np.int32))
    if mat:
        mesh.materials.append(mat)
    if uv is not None:
        layer = mesh.uv_layers.new(name="uv")
        layer.data.foreach_set("uv", uv.reshape(-1, 2)[idx].astype(np.float32).ravel())
    if colours is not None:
        for key, value in colours.items():
            a = mesh.attributes.new(key, "FLOAT_COLOR", "POINT")
            full = np.ones((n * 4, 4), dtype=np.float32)
            full[:, :3] = np.repeat(value, 4, axis=0)
            a.data.foreach_set("color", full.ravel())
    mesh.update(calc_edges=True)
    if normals is not None:
        length = np.linalg.norm(normals.reshape(-1, 3), axis=1, keepdims=True)
        mesh.normals_split_custom_set_from_vertices((normals.reshape(-1, 3) / np.maximum(length, 1e-6)).tolist())
    ob = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(ob)
    if ghost:
        ob.visible_shadow = ob.visible_diffuse = ob.visible_glossy = ob.visible_transmission = False
    return ob


leaves = bpy.data.images.load(info["leaves"])
albedo = np.clip(albedo, 0.02, 0.8)
grey = np.repeat(albedo.mean(axis=1, keepdims=True), 3, axis=1)
casts = (flags & 1) > 0
cut = (flags & 2) > 0
solid = quads("solid", pos[casts & ~cut], colours={"colour": albedo[casts & ~cut], "grey": grey[casts & ~cut]})
flip_v = uvs.copy()
flip_v[..., 1] = 1.0 - flip_v[..., 1]
foliage = quads("foliage", pos[casts & cut], uv=flip_v[casts & cut], colours={"colour": albedo[casts & cut], "grey": grey[casts & cut]})
mats = {k: (material("solid " + k, k), material("leaves " + k, k, leaves)) for k in ("colour", "grey")}

# What receives: a hair in front of what casts, and seen by no ray.
face = np.cross(pos[:, 1] - pos[:, 0], pos[:, 2] - pos[:, 0]) + np.cross(pos[:, 2] - pos[:, 0], pos[:, 3] - pos[:, 0])
face /= np.maximum(np.linalg.norm(face, axis=1, keepdims=True), 1e-9)
mapped = chart[:, 2] > 0
plain = material("map", None)
c = chart[mapped].astype(np.float64)
grow = 0.02  # a hair wider than the middle of its edge texels, or Blender takes half of these for empty ones
u0, v0 = c[:, 0] + 0.5 - grow, c[:, 1] + 0.5 - grow
u1, v1 = c[:, 0] + c[:, 2] - 0.5 + grow, c[:, 1] + c[:, 3] - 0.5 + grow
turned = c[:, 4] > 0
corner = np.stack([np.stack([u0, v1], 1), np.stack([u1, v1], 1), np.stack([u1, v0], 1), np.stack([u0, v0], 1)], 1)
other = np.stack([np.stack([u0, v1], 1), np.stack([u0, v0], 1), np.stack([u1, v0], 1), np.stack([u1, v1], 1)], 1)
corner = np.where(turned[:, None, None], other, corner) / SIZE
corner[..., 1] = 1.0 - corner[..., 1]
receiver = quads("map", pos[mapped] + face[mapped][:, None] * 0.006, nor[mapped], corner, None, plain, True)
points = ~mapped
middle = pos[points].mean(axis=1, keepdims=True)
RINGS = (0.6, 0.92)  # where a small quad is asked about its light: four points near its middle, four near its corners
small = quads("points", np.concatenate([middle + (pos[points] - middle) * r + face[points][:, None] * 0.012 for r in RINGS]), np.concatenate([nor[points]] * len(RINGS)), None, None, plain, True)
AXES = flip(np.array([[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]], dtype=np.float32))
cubes = np.zeros((len(probes), 6, 4, 3), dtype=np.float32)
for k, axis in enumerate(AXES):
    up = np.array([0, 0, 1.0]) if abs(axis[2]) < 0.5 else np.array([1.0, 0, 0])
    right = np.cross(up, axis)
    for j, (a, b) in enumerate([(-1, -1), (1, -1), (1, 1), (-1, 1)]):
        cubes[:, k, j] = probes + axis * 0.02 + (right * a + up * b) * 0.02
probe = quads("probe", cubes.reshape(-1, 4, 3), np.repeat(AXES[None], len(probes), 0).reshape(-1, 1, 3).repeat(4, 1), None, None, plain, True)

lamps = []
for i, l in enumerate(info["lamps"]):
    ball = l["size"][1] <= 0
    data = bpy.data.lights.new("l%d" % i, "POINT" if ball else "AREA")
    if ball:
        data.shadow_soft_size = l["size"][0] / 2
    else:
        data.shape = "RECTANGLE"
        data.size, data.size_y = l["size"]
    data.energy = l["power"]
    data.color = l["color"]
    ob = bpy.data.objects.new("l%d" % i, data)
    ob.location = flip(l["at"])[0]
    if not ball:
        import mathutils
        ob.rotation_euler = mathutils.Vector(flip(l["to"])[0].tolist()).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(ob)
    lamps.append(ob)
sun_data = bpy.data.lights.new("sun", "SUN")
sun_data.energy = np.pi
sun_data.angle = 0.03
sun_data.color = (1, 0, 0)
sun = bpy.data.objects.new("sun", sun_data)
import mathutils
sun.rotation_euler = mathutils.Vector((-flip(info["sun_from"])[0]).tolist()).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(sun)

bake = scene.render.bake
bake.use_pass_direct = bake.use_pass_indirect = True
bake.use_pass_color = False
bake.margin = 0
bake.use_clear = False
bake.normal_space = "OBJECT"
print("LIGHT scene ready in %.1f s: %d quads, %d on the map, %d lamps, %d probes" % (time.time() - start, len(pos), mapped.sum(), len(lamps), len(probes)), flush=True)

owner = np.full((SIZE, SIZE), -1, dtype=np.int32)
for i in np.nonzero(mapped)[0]:
    x, y, w, h, _ = chart[i]
    owner[y:y + h, x:x + w] = i
owned = owner >= 0


def select(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def on_map(kind, samples):
    image.pixels.foreach_set(np.zeros(SIZE * SIZE * 4, dtype=np.float32))
    scene.cycles.samples = samples
    select(receiver)
    bpy.ops.object.bake(type=kind, target="IMAGE_TEXTURES")
    a = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    image.pixels.foreach_get(a)
    return a.reshape(SIZE, SIZE, 4)[::-1, :, :3].copy()


def on_corners(ob, samples, name):
    layer = ob.data.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    ob.data.color_attributes.active_color = layer
    select(ob)
    scene.cycles.samples = samples
    bpy.ops.object.bake(type="DIFFUSE", target="VERTEX_COLORS")
    a = np.empty(len(ob.data.vertices) * 4, dtype=np.float32)
    layer.data.foreach_get("color", a)
    return a.reshape(-1, 4, 4)[:, :, :3]


def on_quads(ob, samples, name):
    return on_corners(ob, samples, name).mean(axis=1)


def on_small(samples, name, inside):  # the points that are inside something say nothing of the rest of their quad
    light = np.concatenate(np.split(on_corners(small, samples, name), len(RINGS)), axis=1)
    use = np.where(inside.all(axis=1, keepdims=True), True, ~inside)
    return (light * use[..., None]).sum(axis=1) / use.sum(axis=1)[:, None]


RING = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]


def fill(light, covered, steps=6):
    # What lies under something got no light, and its edge would show: it takes the light beside it.
    known = owned & ~covered
    out = light * known[..., None]
    for _ in range(steps):
        total, count = np.zeros_like(out), np.zeros((SIZE, SIZE), dtype=np.float32)
        for shift in RING:
            ok = np.roll(known, shift, (0, 1)) & (np.roll(owner, shift, (0, 1)) == owner)
            total += np.roll(out, shift, (0, 1)) * ok[..., None]
            count += ok
        new = owned & ~known & (count > 0)
        if not new.any():
            break
        out[new] = total[new] / count[new][:, None]
        known |= new
    left = owned & ~known
    out[left] = light[left]
    return out


def extend(light, steps=2):  # between the charts: the light of the nearest edge
    known, out = owned.copy(), light * owned[..., None]
    for _ in range(steps):
        total, count = np.zeros_like(out), np.zeros((SIZE, SIZE), dtype=np.float32)
        for shift in RING:
            ok = np.roll(known, shift, (0, 1))
            total += np.roll(out, shift, (0, 1)) * ok[..., None]
            count += ok
        new = ~known & (count > 0)
        out[new] = total[new] / count[new][:, None]
        known |= new
    return out


def calm(light):
    # A ray that hits a lamp by chance leaves a bright point: no texel is much brighter than the fourth
    # brightest of its neighbours.
    lum = light.max(axis=2)
    near = np.stack([np.where(np.roll(owner, s, (0, 1)) == owner, np.roll(lum, s, (0, 1)), -1.0) for s in RING])
    count, near = (near >= 0).sum(axis=0), np.sort(near, axis=0)
    # On an edge only two of its neighbours are in its row: if the next one is in the dark, that is no reason to be.
    most = np.where(count > 5, near[-3], near[-2])
    hot = owned & (count >= 5) & (lum > 1.5 * np.maximum(most, 0) + 0.004)
    print("LIGHT %d bright points calmed" % hot.sum(), flush=True)
    return light * np.where(hot, np.maximum(most, 0) / np.maximum(lum, 1e-6), 1.0)[..., None]


def lift(light, passes=2):
    # With hundreds of lamps, some texels were only asked about those they cannot see: dark points. None stays much
    # darker than the middle one of those around it (five by five); what is really in the dark is wider than that.
    for _ in range(passes):
        lum = light.max(axis=2)
        around = [(dy, dx) for dy in range(-2, 3) for dx in range(-2, 3)]
        near = np.stack([np.where(np.roll(owner, s, (0, 1)) == owner, np.roll(lum, s, (0, 1)), np.nan) for s in around]).astype(np.float32)
        middle = np.nanmedian(np.where(owned, near, 0.0), axis=0)
        dark = owned & (lum < 0.88 * middle)
        total, count = np.zeros_like(light), np.zeros((SIZE, SIZE), dtype=np.float32)
        for s, l in zip(around, near):  # its colour: that of those around that are not dark
            ok = (l >= 0.88 * middle).astype(np.float32)
            total += np.roll(light, s, (0, 1)) * ok[..., None]
            count += ok
        light = np.where((dark & (count > 0))[..., None], total / np.maximum(count, 1)[..., None], light)
        print("LIGHT %d dark points lifted" % dark.sum(), flush=True)
    return light


def smooth(light, passes=2, keep=0.3):
    for _ in range(passes):
        total, weight = np.zeros_like(light), np.zeros((SIZE, SIZE), dtype=np.float32)
        b = light.mean(axis=2)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                l = np.roll(light, (dy, dx), (0, 1))
                w = np.exp(-(dx * dx + dy * dy) / 4.0) * (np.roll(owner, (dy, dx), (0, 1)) == owner)
                w = (w * np.exp(-np.abs(l.mean(axis=2) - b) / (0.015 + keep * b))).astype(np.float32)
                total += l * w[..., None]
                weight += w
        light = total / np.maximum(weight, 1e-6)[..., None]
    return light


def back_material():  # shines on its wrong side only
    mat = bpy.data.materials.new("back")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    side = tree.nodes.new("ShaderNodeNewGeometry")
    shine = tree.nodes.new("ShaderNodeEmission")
    dark = tree.nodes.new("ShaderNodeBsdfDiffuse")
    dark.inputs["Color"].default_value = (0, 0, 0, 1)
    both = tree.nodes.new("ShaderNodeMixShader")
    tree.links.new(side.outputs["Backfacing"], both.inputs[0])
    tree.links.new(dark.outputs[0], both.inputs[1])
    tree.links.new(shine.outputs[0], both.inputs[2])
    tree.links.new(both.outputs[0], out.inputs[0])
    return mat


def dress(kind):
    for ob, mat in zip((solid, foliage), mats[kind]):
        ob.data.materials.clear()
        ob.data.materials.append(mat)


# --- what is hidden: against something, or inside a cornice, a step, a piece of furniture: from there one sees the
# wrong side of faces, and nothing else in the smallest of them ---
for ob in lamps:
    ob.hide_render = True
sun.hide_render = True
foliage.hide_render = True
background.inputs[0].default_value = (0, 0, 0, 1)
solid.data.materials.clear()
solid.data.materials.append(back_material())
t = time.time()
WRONG = 0.4
inside = on_map("DIFFUSE", 16)[..., 0] > WRONG
small_inside = np.concatenate(np.split(on_corners(small, 16, "inside")[..., 0], len(RINGS)), axis=1) > WRONG
foliage.hide_render = False
sun.hide_render = False
dress("grey")
scene.world.light_settings.distance = 0.06
under = ((on_map("AO", 24).mean(axis=2) < 0.33) | inside) & owned
print("LIGHT %d texels, %d covered (%d inside something), %d of %d small quads partly, %d wholly, in %.1f s" % (owned.sum(), under.sum(), (inside & owned).sum(),
    (small_inside.any(axis=1) & ~small_inside.all(axis=1)).sum(), len(small_inside), small_inside.all(axis=1).sum(), time.time() - t), flush=True)

# --- the day: the sun in red, the sky in green, everything grey ---
background.inputs[0].default_value = (0, 1, 0, 1)
t = time.time()
day = smooth(calm(fill(on_map("DIFFUSE", info["samples"]), under)))
day_points = on_small(info["samples"], "day", small_inside)
day_probes = on_quads(probe, info["samples"], "day")
print("LIGHT day in %.1f s, sun %.3f, sky %.3f" % (time.time() - t, day[owned][:, 0].mean(), day[owned][:, 1].mean()), flush=True)

# --- the lamps ---
dress("colour")
for ob in lamps:
    ob.hide_render = False
sun.hide_render = True
background.inputs[0].default_value = (0, 0, 0, 1)
t = time.time()
night = smooth(lift(calm(calm(fill(on_map("DIFFUSE", info["samples"]), under)))), 3, 0.45)
print("LIGHT lamps on the map in %.1f s" % (time.time() - t), flush=True)
night_points = on_small(info["samples"], "night", small_inside)
night_probes = on_quads(probe, info["samples"], "night")
print("LIGHT lamps in %.1f s, mean %.3f, most %.2f" % (time.time() - t, night[owned].mean(), night[owned].max()), flush=True)


def encode(a):
    return np.round(np.sqrt(np.clip(a, 0, 4) / 4.0) * 255.0).astype(np.uint8)


day, night = extend(day), extend(night)
x, y = chart[points][:, 0], chart[points][:, 1]
day[y, x], night[y, x] = day_points, night_points
encode(np.concatenate([night, day[..., :1]], axis=2)).tofile(folder + "/lamps.bin")
encode(day[..., 1]).tofile(folder + "/sky.bin")
# A probe inside a wall knows nothing: it takes what its neighbours know.
six = np.concatenate([night_probes, day_probes[:, :2]], axis=1).reshape(len(probes), 6, 5)
columns, rows = info["probe_grid"]
six = six.reshape(rows, columns, 6, 5)
blind = six[..., 4].max(axis=2) + six[..., :3].max(axis=(2, 3)) < 0.004
for _ in range(4):
    total, count = np.zeros_like(six), np.zeros((rows, columns), dtype=np.float32)
    for shift in RING:
        ok = ~np.roll(blind, shift, (0, 1))
        total += np.roll(six, shift, (0, 1)) * ok[..., None, None]
        count += ok
    new = blind & (count > 0)
    six[new] = total[new] / count[new][:, None, None]
    blind &= ~new
encode(six).tofile(folder + "/probe.bin")
print("LIGHT done in %.1f s" % (time.time() - start), flush=True)
