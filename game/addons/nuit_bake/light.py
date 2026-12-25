# Light of a level, computed by Cycles for bake.gd:
#   blender --background --factory-startup --python light.py -- <folder with scene.json, scene.bin>
# Out: map.bin (the lightmap), vertex.bin and vertex_ghost.bin (RGBA8 per vertex), probe.bin (floats).
# RGBA8 = square root of light / 4; alpha holds the lamps that flicker, which the game dims by itself.
import json, os, sys, time
import bpy
import numpy as np

folder = sys.argv[sys.argv.index("--") + 1]
info = json.load(open(folder + "/scene.json"))
raw = np.memmap(folder + "/scene.bin", dtype=np.uint8, mode="r")
W, H = info["size"]
start = time.time()

scene = bpy.context.scene
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.render.threads_mode = "FIXED"
scene.render.threads = max(2, (os.cpu_count() or 4) - 3)  # the computer stays usable
scene.cycles.max_bounces = 5
scene.cycles.diffuse_bounces = 5
scene.cycles.sample_clamp_indirect = 3.0
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs[0].default_value = (*info["sky"], 1)

image = bpy.data.images.new("map", W, H, float_buffer=True)
places = bpy.data.images.new("places", W, H, float_buffer=True)
materials = []
for i, m in enumerate(info["materials"]):
    mat = bpy.data.materials.new("m%d" % i)
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    if max(m["emit"]) > 0.01:
        node = tree.nodes.new("ShaderNodeEmission")
        node.inputs["Color"].default_value = (*m["emit"], 1)
        node.inputs["Strength"].default_value = 1.0
        # what a surface that shines lights must be bakeable too: a diffuse one underneath
        diffuse = tree.nodes.new("ShaderNodeBsdfDiffuse")
        diffuse.inputs["Color"].default_value = (*[min(0.85, c) for c in m["color"]], 1)
        both = tree.nodes.new("ShaderNodeAddShader")
        tree.links.new(node.outputs[0], both.inputs[0])
        tree.links.new(diffuse.outputs[0], both.inputs[1])
        node = both
    else:
        node = tree.nodes.new("ShaderNodeBsdfDiffuse")
        node.inputs["Color"].default_value = (*[min(0.85, c) for c in m["color"]], 1)
    tree.links.new(node.outputs[0], out.inputs[0])
    target = tree.nodes.new("ShaderNodeTexImage")
    target.image = image
    tree.nodes.active = target
    materials.append((mat, target))


def flip(a):  # Godot's y up to Blender's z up
    a = a.reshape(-1, 3)
    return np.stack([a[:, 0], -a[:, 2], a[:, 1]], axis=1)


def spread(uv, idx):
    # The outermost texels of a chart have their middle right on its edge, and Blender takes half of these
    # for empty ones: every chart grows by a hair, and has them all.
    tri = idx.reshape(-1, 3)
    chart = np.arange(len(uv))
    while True:
        new = chart.copy()
        for k in range(3):
            np.minimum.at(new, tri[:, k], chart[tri].min(axis=1))
        new = new[new]
        if (new == chart).all():
            break
        chart = new
    low, high = np.full_like(uv, np.inf), np.full_like(uv, -np.inf)
    np.minimum.at(low, chart, uv)
    np.maximum.at(high, chart, uv)
    middle, size = ((low + high) / 2)[chart], (high - low)[chart]
    texel = 1.0 / np.array([W, H])
    return middle + (uv - middle) * (1 + np.where(size > 0.1 * texel, 0.04 * texel / np.maximum(size, 1e-9), 0))


objects = {}
for o in info["objects"]:
    at, nv, nt = o["offset"], o["vertices"], o["triangles"]

    def take(count, kind):
        global at
        size = count * 4
        part = np.frombuffer(raw[at:at + size].tobytes(), dtype=kind)
        at += size
        return part

    v, n = flip(take(nv * 3, np.float32)), flip(take(nv * 3, np.float32))
    uv2 = take(nv * 2, np.float32).reshape(-1, 2) if o["uv2"] else None
    idx = take(nt * 3, np.int32).reshape(-1, 3)[:, ::-1]  # clockwise fronts to counterclockwise
    mats = take(nt, np.int32)
    used, slot = np.unique(mats, return_inverse=True)
    # only the vertices in use: the map arrays are shared by two objects
    kept, idx = np.unique(idx.ravel(), return_inverse=True)
    idx = idx.ravel()
    v, n = v[kept], n[kept]
    # The two faces of a thin wall share the same spot, and each would shade the other: every face
    # comes forward by a hair.
    side = np.cross(v[idx[1::3]] - v[idx[0::3]], v[idx[2::3]] - v[idx[0::3]])
    out_ = np.zeros_like(v)
    for k in range(3):
        for c in range(3):
            out_[:, c] += np.bincount(idx[k::3], weights=side[:, c], minlength=len(v))
    out_ /= np.maximum(np.linalg.norm(out_, axis=1, keepdims=True), 1e-9)
    v = v + out_ * 0.0012
    mesh = bpy.data.meshes.new(o["name"])
    mesh.vertices.add(len(v))
    mesh.vertices.foreach_set("co", v.astype(np.float32).ravel())
    mesh.loops.add(nt * 3)
    mesh.loops.foreach_set("vertex_index", idx.astype(np.int32))
    mesh.polygons.add(nt)
    mesh.polygons.foreach_set("loop_start", np.arange(0, nt * 3, 3, dtype=np.int32))
    mesh.polygons.foreach_set("material_index", slot.astype(np.int32))
    for m in used:
        mesh.materials.append(materials[m][0])
    if uv2 is not None:
        layer = mesh.uv_layers.new(name="light")
        c = spread(uv2[kept].astype(np.float64), idx)[idx].astype(np.float32)
        c[:, 1] = 1.0 - c[:, 1]  # images start at the bottom in Blender
        layer.data.foreach_set("uv", c.ravel())
    mesh.update(calc_edges=True)
    length = np.linalg.norm(n, axis=1, keepdims=True)
    mesh.normals_split_custom_set_from_vertices((n / np.maximum(length, 1e-6)).tolist())
    ob = bpy.data.objects.new(o["name"], mesh)
    scene.collection.objects.link(ob)
    if "ghost" in o["name"] or o["name"] == "probe":
        ob.visible_shadow = ob.visible_diffuse = ob.visible_glossy = ob.visible_transmission = False
    objects[o["name"]] = (ob, kept, nv)

lights = {False: [], True: []}
for i, l in enumerate(info["lamps"]):
    data = bpy.data.lights.new("l%d" % i, "POINT" if l["ball"] else "AREA")
    if l["ball"]:
        data.shadow_soft_size = max(l["size"]) / 2
    else:
        data.shape = "RECTANGLE"
        data.size, data.size_y = l["size"]
    data.energy = l["power"]
    data.color = l["color"]
    ob = bpy.data.objects.new("l%d" % i, data)
    ob.location = flip(np.array(l["at"], dtype=np.float32))[0]
    scene.collection.objects.link(ob)
    lights[l["flicker"]].append(ob)

bake = scene.render.bake
bake.use_pass_direct = bake.use_pass_indirect = True
bake.use_pass_color = False
bake.margin = 0  # two objects share the map, and the margins of one would cover the edges of the other
bake.use_clear = False
bake.normal_space = "OBJECT"
print("LIGHT scene ready in %.1f s, %d lamps" % (time.time() - start, len(info["lamps"])))


def select(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


# The light that comes from everywhere, less of it in corners and under furniture.
ambient = np.array(info["ambient"], dtype=np.float32)
scene.world.light_settings.distance = 2.2


def run(kind, samples):
    scene.cycles.samples = samples
    for name in ["map", "map_ghost"]:
        if name in objects:
            select(objects[name][0])
            bpy.ops.object.bake(type=kind, target="IMAGE_TEXTURES")


def read(im):
    a = np.empty(W * H * 4, dtype=np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(H, W, 4)[::-1, :, :3].copy()  # first row on top


ring8 = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]


def extend(light, steps=4):
    # What lies between the charts takes the light of the nearest edge.
    out, known = light * owned[..., None], owned.copy()
    for _ in range(steps):
        total, count = np.zeros_like(out), np.zeros((H, W, 1), dtype=np.float32)
        for shift in ring8:
            total += np.roll(out, shift, (0, 1))
            count += np.roll(known, shift, (0, 1))[..., None]
        new = ~known & (count[..., 0] > 0)
        out[new] = (total[new] / count[new])
        known |= new
    return out


def fill(light, covered, place, steps=4):
    # What is behind something (a wall under its door frame, the floor under a wall) got no light, and the
    # edge of it only a part: between two texels that would draw a black line along whatever covers them.
    # They take the light of the nearest texels in the open on the same surface; where the two sides differ
    # (a lit room and a dark one share a floor) the darker one, so that no light shows through a wall.
    edge = np.zeros_like(covered)
    for shift in ring8:
        edge |= np.roll(covered, shift, (0, 1))
    edge &= owned & ~covered
    known = owned & ~covered & ~edge
    ys, xs = np.nonzero(covered | edge)
    out, lum = light.copy(), light.max(axis=2)
    for step in range(steps * 2):
        if step == steps:  # nothing in the open near these, as on a thin frame: the best that is left
            alone = edge[ys, xs]
            known[ys[alone], xs[alone]] = True
            ys, xs = ys[~alone], xs[~alone]
        total = np.zeros((len(ys), 3), dtype=np.float32)
        weight = np.zeros(len(ys), dtype=np.float32)
        least = np.full(len(ys), np.inf, dtype=np.float32)
        dark = np.zeros((len(ys), 3), dtype=np.float32)
        for dy, dx in ring8:
            ny, nx = (ys + dy) % H, (xs + dx) % W
            ok = known[ny, nx] & (np.linalg.norm(place[ny, nx] - place[ys, xs], axis=1) < 0.2)
            w = ok * (1.0 if dy == 0 or dx == 0 else 0.7)
            total += out[ny, nx] * w[:, None]
            weight += w
            less = ok & (lum[ny, nx] < least)
            least[less] = lum[ny, nx][less]
            dark[less] = out[ny, nx][less]
        new = weight > 0
        mean = total[new] / weight[new][:, None]
        mean = np.where((mean.max(axis=1) > 2.0 * least[new] + 0.01)[:, None], dark[new], mean)
        y, x = ys[new], xs[new]
        mean = np.where(edge[y, x][:, None], np.maximum(mean, light[y, x]), mean)
        out[y, x] = mean
        lum[y, x] = mean.max(axis=1)
        known[y, x] = True
        ys, xs = ys[~new], xs[~new]
    return out


def calm(light, place, block=256):
    # A ray that hits a lamp by chance leaves a bright point, which the smoothing would keep: no texel
    # is much brighter than the fourth brightest of its 24 neighbours on the same surface.
    lum = light.max(axis=2)
    out = light.copy()
    ring = [(dy, dx) for dy in range(-2, 3) for dx in range(-2, 3) if dy or dx]
    tamed = 0
    for top in range(0, H, block):
        rows = np.arange(top, min(top + block, H))
        near = np.empty((len(ring), len(rows), W), dtype=np.float32)
        for k, (dy, dx) in enumerate(ring):
            r = (rows + dy) % H
            d = np.linalg.norm(np.roll(place[r], dx, 1) - place[rows], axis=2)
            near[k] = np.where(d < 0.32, np.roll(lum[r], dx, 1), -1.0)
        enough = (near >= 0).sum(axis=0) >= 8
        most = np.partition(near, len(ring) - 4, axis=0)[len(ring) - 4]
        limit = 1.5 * np.maximum(most, 0) + 0.003
        hot = enough & (lum[rows] > limit)
        tamed += int(hot.sum())
        out[rows] *= np.where(hot, np.maximum(most, 0) / np.maximum(lum[rows], 1e-6), 1.0)[..., None]
    print("LIGHT %d bright points calmed" % tamed)
    return out


def beside(what, place):
    # The neighbours of these texels on the same surface.
    out = np.zeros_like(what)
    for shift in ring8:
        out |= np.roll(what, shift, (0, 1)) & (np.linalg.norm(np.roll(place, shift, (0, 1)) - place, axis=2) < 0.2)
    return out


def in_doubt(covered, nearly, place, steps=8):
    # With few rays, one now and then finds its way out of a hollow column: what is nearly in the dark and
    # touches what is covered may be covered too.
    found = covered
    for _ in range(steps):
        new = beside(found, place) & nearly & ~found
        if not new.any():
            break
        found = found | new
    return found & ~covered


def uncover(first, light, covered, doubt, place):
    # `first`: the light with what is covered filled in, but not what is in doubt. Where that leaves a black
    # point right beside the open, it was covered. Further in nobody sees it, and in the depth of a shelf,
    # where the light goes down little by little, everything keeps its own.
    under = covered | doubt
    second = fill(light, under, place)
    open_ = owned & ~under
    sudden = under & beside(open_, place) & (first.max(axis=2) < 0.3 * second.max(axis=2) - 0.003)
    take = sudden | (open_ & beside(sudden, place))
    print("LIGHT %d texels in doubt, %d taken for covered" % (doubt.sum(), sudden.sum()))
    return np.where(take[..., None], np.maximum(first, second), first)


def lift(light, place, block=256):
    # The same for a dark point: a texel half under a column got next to no light, and the smoothing, which
    # respects shadows, keeps it. No texel is much darker than the fourth darkest of its 24 neighbours.
    lum = light.max(axis=2)
    out = light.copy()
    ring = [(dy, dx) for dy in range(-2, 3) for dx in range(-2, 3) if dy or dx]
    lifted = 0
    for top in range(0, H, block):
        rows = np.arange(top, min(top + block, H))
        near = np.empty((len(ring), len(rows), W), dtype=np.float32)
        total = np.zeros((len(rows), W, 3), dtype=np.float32)
        for k, (dy, dx) in enumerate(ring):
            r = (rows + dy) % H
            ok = np.linalg.norm(np.roll(place[r], dx, 1) - place[rows], axis=2) < 0.32
            near[k] = np.where(ok, np.roll(lum[r], dx, 1), np.inf)
            total += np.where(ok[..., None], np.roll(light[r], dx, 1), 0.0)
        least = np.partition(near, 3, axis=0)[3]
        dark = owned[rows] & (np.isfinite(near).sum(axis=0) >= 8) & (lum[rows] < np.where(np.isfinite(least), least, 0) / 1.5 - 0.002)
        lifted += int(dark.sum())
        around = total[dark]
        out[rows[np.nonzero(dark)[0]], np.nonzero(dark)[1]] = around * (least[dark] / np.maximum(around.max(axis=1), 1e-6))[:, None]
    print("LIGHT %d dark points lifted" % lifted)
    return out


def smooth(light, place, passes=2):
    # Rays are few: neighbours on the same surface share their light, shadows keep their edges.
    for step in range(passes):
        total = np.zeros_like(light)
        weight = np.zeros(light.shape[:2] + (1,), dtype=np.float32)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                l = np.roll(light, (dy, dx), (0, 1))
                p = np.roll(place, (dy, dx), (0, 1))
                d = np.linalg.norm(p - place, axis=2, keepdims=True)
                a, b = l.mean(2, keepdims=True), light.mean(2, keepdims=True)
                w = np.exp(-(dx * dx + dy * dy) / 4.0) * (d < 0.32) * np.exp(-np.abs(a - b) / (0.02 + 0.35 * b))
                total += l * w
                weight += w
        light = total / np.maximum(weight, 1e-6)
    return light


def encode(rgb, flicker):
    a = np.concatenate([np.clip(rgb, 0, 4), np.clip(flicker.max(axis=-1, keepdims=True), 0, 4)], axis=-1)
    return np.round(np.sqrt(a / 4.0) * 255.0).astype(np.uint8)


def shine(which):
    for f, list_ in lights.items():
        for ob in list_:
            ob.hide_render = f != which


# Where each texel is, so that the smoothing never crosses from one surface to another: a step out of
# the surface, for the two sides of a door are a hair apart and have nothing to share.
for _, target in materials:
    target.image = places
places.pixels.foreach_set(np.zeros(W * H * 4, dtype=np.float32))
run("POSITION", 1)
place = read(places)
alpha = np.empty(W * H * 4, dtype=np.float32)
places.pixels.foreach_get(alpha)
owned = alpha.reshape(H, W, 4)[::-1, :, 3] > 0.5  # the texels that show a point of the level
for _, target in materials:
    target.image = image
image.pixels.foreach_set(np.zeros(W * H * 4, dtype=np.float32))
run("NORMAL", 1)
place += (read(image) * 2.0 - 1.0) * 0.25
place[~owned] = 1e6

# What something lies on (a wall under its door frame, a floor that goes on under the next one) gets no
# light: there, most rays end within five centimetres, which they do in no corner.
image.pixels.foreach_set(np.zeros(W * H * 4, dtype=np.float32))
scene.world.light_settings.distance = 0.05
run("AO", 64)
covered = (read(image).mean(axis=2) < 0.33) & owned
image.pixels.foreach_set(np.zeros(W * H * 4, dtype=np.float32))
scene.world.light_settings.distance = 2.2
run("AO", 20)
shade = read(image)
sky = shade.mean(axis=2)
covered |= (sky < 0.03) & owned
doubt = in_doubt(covered, (sky < 0.12) & owned, place)
shade = uncover(fill(shade, covered, place), shade, covered, doubt, place)
shade = smooth(shade, place).mean(axis=2, keepdims=True)
print("LIGHT %d texels of the map, %d of them covered by something" % (owned.sum(), covered.sum()))

parts = {}
for flicker in [False, True]:
    t = time.time()
    if flicker and not lights[True]:
        parts[flicker] = np.zeros((H, W, 3), dtype=np.float32)
        continue
    shine(flicker)
    if flicker:  # the glow of signs counts once
        for mat, _ in materials:
            for node in mat.node_tree.nodes:
                if node.type == "EMISSION":
                    node.inputs["Strength"].default_value = 0.0
    image.pixels.foreach_set(np.zeros(W * H * 4, dtype=np.float32))
    run("DIFFUSE", info["samples"] if not flicker else max(16, info["samples"] // 2))
    got = read(image)
    got = uncover(fill(got, covered, place), got, covered, doubt, place)
    parts[flicker] = smooth(calm(calm(got, place), place), place)
    if not flicker:
        parts[flicker] += shade * ambient
    parts[flicker] = lift(lift(parts[flicker], place), place)
    print("LIGHT map %s in %.1f s, mean %.3f, most %.2f" % ("flicker" if flicker else "steady", time.time() - t, parts[flicker].mean(), parts[flicker].max()))
    for name in ["vertex", "vertex_ghost", "probe"]:
        if name not in objects:
            continue
        t = time.time()
        ob, kept, nv = objects[name]
        layer = ob.data.color_attributes.new("light%d" % flicker, "FLOAT_COLOR", "POINT")
        ob.data.color_attributes.active_color = layer
        select(ob)
        scene.cycles.samples = 128 if name == "probe" else (20 if flicker else 40)
        bpy.ops.object.bake(type="DIFFUSE", target="VERTEX_COLORS")
        c = np.empty(len(kept) * 4, dtype=np.float32)
        layer.data.foreach_get("color", c)
        c = c.reshape(-1, 4)[:, :3].copy()
        if not flicker and ambient.max() > 0:
            if name == "probe":
                c += ambient * 0.8
            else:
                scene.cycles.samples = 12
                bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
                shade = np.empty(len(kept) * 4, dtype=np.float32)
                layer.data.foreach_get("color", shade)
                c += shade.reshape(-1, 4)[:, :3].mean(axis=1, keepdims=True) * ambient
        if name != "probe":  # vertices at the same place, facing the same way, get the same light
            co = np.empty(len(kept) * 3, dtype=np.float32)
            ob.data.vertices.foreach_get("co", co)
            no = np.empty(len(ob.data.loops) * 3, dtype=np.float32)
            ob.data.corner_normals.foreach_get("vector", no)
            vi = np.empty(len(ob.data.loops), dtype=np.int32)
            ob.data.loops.foreach_get("vertex_index", vi)
            normal = np.zeros((len(kept), 3), dtype=np.float32)
            normal[vi] = no.reshape(-1, 3)
            key = np.concatenate([np.round(co.reshape(-1, 3) * 250), np.round(normal * 2)], axis=1).astype(np.int64)
            _, group = np.unique(key, axis=0, return_inverse=True)
            group = group.ravel()
            count = np.bincount(group).astype(np.float32)
            for k in range(3):
                c[:, k] = (np.bincount(group, weights=c[:, k]) / count)[group]
        full = np.zeros((nv, 3), dtype=np.float32)
        full[kept] = c
        parts[(name, flicker)] = full
        print("LIGHT %s in %.1f s, mean %.3f" % (name, time.time() - t, c.mean()))

encode(extend(parts[False]), extend(parts[True])).tofile(folder + "/map.bin")
for name in ["vertex", "vertex_ghost"]:
    if name in objects:
        a = parts[(name, False)]
        encode(a, parts.get((name, True), np.zeros_like(a))).tofile(folder + "/%s.bin" % name)
    else:
        open(folder + "/%s.bin" % name, "wb").close()
probe = parts[("probe", False)] + parts.get(("probe", True), 0)
probe.reshape(-1, 6, 4, 3).mean(axis=2).astype(np.float32).tofile(folder + "/probe.bin")
print("LIGHT done in %.1f s" % (time.time() - start))
