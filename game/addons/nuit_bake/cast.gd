extends SceneTree
# Prepares the characters of Nuit Blanche (dev tool; bake.gd does the decors). An imported character
# holds hundreds of thousands of triangles, all its outfits at once, 2048-pixel pictures and hundreds
# of bones: a second or more to read, and far too much for a phone. Out of it comes one light scene
# per outfit: one mesh, one picture, only the bones that move, and the moves the game uses, looping.
# What should never show is left out: tongues hanging out, second copies of an accessory, the skin
# drawn a second time over itself, thirty heads at once on the avatar.
#   godot --headless --path game --script res://addons/nuit_bake/cast.gd [-- --only=bonfie,endo] [--all-moves]

const List := preload("res://addons/nuit_bake/cast_list.gd")
const Geo := preload("res://addons/nuit_bake/geo.gd")
const Atlas := preload("res://addons/nuit_bake/atlas.gd")
const People := preload("res://addons/nuit_bake/cast_people.gd")
const GlbLoader := preload("res://scripts/glb_loader.gd")
const OUT := "res://assets/baked/%s/cast"
const ERROR := {"pc": 0.0015, "mobile": 0.009}  # metres a lighter mesh may differ from the original
const DENSITY := {"pc": 1000.0, "mobile": 700.0}  # texels per metre worth keeping
const ATLAS := {"pc": Vector2i(2048, 2048), "mobile": Vector2i(1024, 2048)}
const PLACE := "Place"  # the bone added above all the others (one of these skeletons has its own "Root")

var _sources := {}  # catalog id -> loaded model
var _all_moves := false


func _initialize() -> void:
	await process_frame
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1).split(",")
		elif arg == "--all-moves":
			_all_moves = true
	var failed := 0
	var cast := List.all()
	for id: String in cast:
		if only.is_empty() or Array(only).any(func(o): return id == o or id.begins_with(o + "-")):
			failed += 0 if _prepare(id, cast[id]) else 1
	for id in _sources:
		_sources[id].free()
	quit(failed)


func _source(id: String) -> Node3D:
	if not _sources.has(id):
		for old in _sources.keys():  # one at a time (hundreds of MB each), but the ones moves come from
			if not old in List.MOVE_SOURCES:
				_sources[old].free()
				_sources.erase(old)
		_sources[id] = GlbLoader.load_glb(root.get_node("Catalog").get_entry(id)["glb"])
	return _sources[id]


static func _to_root(node: Node3D, top: Node3D) -> Transform3D:
	var out := Transform3D()
	var at: Node = node
	while at != top and at is Node3D:
		if at is BoneAttachment3D and at.get_parent() is Skeleton3D:  # not placed yet: the model is in no scene
			out = (at.get_parent() as Skeleton3D).get_bone_global_rest((at.get_parent() as Skeleton3D).find_bone(at.bone_name)) * out
		else:
			out = (at as Node3D).transform * out
		at = at.get_parent()
	return out


# The nodes from the model down to its skeleton. The hips are one of them in most of these files, not
# a bone: a move that only turned the bones would leave the body nailed in the air.
static func _chain(skeleton: Skeleton3D, model: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var node: Node = skeleton
	while node != model:
		out.push_front(node as Node3D)
		node = node.get_parent()
	return out


func _prepare(id: String, spec: Dictionary) -> bool:
	var clock := Time.get_ticks_msec()
	for role: String in spec.moves:  # first: _source makes room by letting go of the last model
		if spec.moves[role].has("from"):
			_source(spec.moves[role].from)
	var model := _source(spec.from)
	var entry: Dictionary = root.get_node("Catalog").get_entry(spec.from)
	var wanted := {}
	var any := {}  # meshes that belong to an outfit
	for label in entry.get("outfits", {}):
		for n in entry.outfits[label]:
			any[n] = true
	for n in entry.get("hidden", []):
		any[n] = true
	for n in entry.get("outfits", {}).get(spec.get("outfit", ""), []):
		wanted[n] = true
	var pieces_re := RegEx.create_from_string(spec.get("pieces", "."))
	var drop_re := RegEx.create_from_string("Tongue_Tongue$" + ("|" + spec.drop if spec.has("drop") else ""))
	var pieces: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var here: bool = pieces_re.search(n) != null if spec.has("pieces") else (wanted.has(n) or not any.has(n))
		if here and (drop_re.search(n) == null or wanted.has(n)):
			pieces.append(mi)
	if pieces.is_empty():
		push_error("%s: nothing to show" % id)
		return false
	var skeleton: Skeleton3D
	for mi in pieces:
		if mi.skin != null:
			skeleton = mi.get_node(mi.skeleton)
			break
	var place := _to_root(skeleton, model)
	var pose: Dictionary = spec.get("pose", {})  # bones that never move, turned once and for all

	# The moves, then the bones they use: the others hang on their nearest moving ancestor.
	var moves := _moves(spec, model, skeleton)
	var keep := {}
	for role in moves:
		for bone in moves[role].bones:
			var b := skeleton.find_bone(bone)
			while b >= 0 and not keep.has(b):
				keep[b] = true
				b = skeleton.get_bone_parent(b)
	var depth := func(b: int) -> int:
		var d := 0
		while skeleton.get_bone_parent(b) >= 0:
			b = skeleton.get_bone_parent(b)
			d += 1
		return d
	var bones: Array = keep.keys()
	bones.sort_custom(func(a, b): return depth.call(a) < depth.call(b) or (depth.call(a) == depth.call(b) and a < b))
	var out_skeleton := Skeleton3D.new()
	out_skeleton.add_bone(PLACE)  # where the skeleton stands in the model
	out_skeleton.set_bone_rest(0, place)
	out_skeleton.reset_bone_pose(0)
	var new_bone := {-1: 0}
	for b: int in bones:
		new_bone[b] = out_skeleton.get_bone_count()
		out_skeleton.add_bone(skeleton.get_bone_name(b))
		out_skeleton.set_bone_parent(new_bone[b], new_bone[skeleton.get_bone_parent(b)])
		out_skeleton.set_bone_rest(new_bone[b], skeleton.get_bone_rest(b))
		out_skeleton.reset_bone_pose(new_bone[b])

	for role: String in spec.moves:
		if not moves.has(role) and spec.moves[role].has("pose"):
			var stage: Skeleton3D = out_skeleton.duplicate()
			root.add_child(stage)
			moves[role] = {"animation": People.posed(moves[spec.moves[role].of].animation, spec.moves[role].pose, out_skeleton, stage, _hold, spec.get("limbs", {})), "bones": []}
			stage.free()
	for role: String in spec.moves:
		if spec.moves[role].has("like"):
			moves[role] = {"animation": _remade(moves[spec.moves[role].like].animation, spec.moves[role], out_skeleton), "bones": []}
	for role: String in spec.moves:
		if spec.moves[role].has("upright") and not spec.moves[role].has("like"):
			moves[role].animation = _remade(moves[role].animation, spec.moves[role], out_skeleton)
	for role in ["walk", "run"]:
		if moves.has(role):
			moves[role].animation.set_meta("pace", _pace(moves[role].animation, out_skeleton))

	# Every triangle of the outfit in one list, in the skeleton's space.
	var binds := {}  # [bone, quantised transform] -> index
	var skin := Skin.new()
	var all := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "mat": PackedInt32Array(), "bones": PackedInt32Array(), "weights": PackedFloat32Array(), "idx": PackedInt32Array()}
	var materials: Array[Dictionary] = []
	var bind_of := func(b: int, m: Transform3D) -> int:
		while b >= 0 and not keep.has(b):
			var turned := Quaternion()
			for pattern: String in pose:
				if skeleton.get_bone_name(b).match(pattern):
					turned = Quaternion.from_euler(pose[pattern] * (PI / 180.0))
			m = skeleton.get_bone_rest(b) * Transform3D(Basis(turned)) * m
			b = skeleton.get_bone_parent(b)
		var key := [b]
		for axis: Vector3 in [m.basis.x, m.basis.y, m.basis.z, m.origin]:
			key.append(axis.snappedf(0.0005))
		if not binds.has(key):
			binds[key] = skin.get_bind_count()
			skin.add_bind(new_bone[b], m)
		return binds[key]
	for mi in pieces:
		if mi.mesh == null:
			continue
		var count := mi.mesh.get_surface_count()
		var lengths := range(count).map(func(s): return mi.mesh.surface_get_array_index_len(s))
		var total: int = lengths.reduce(func(a, b): return a + b, 0)
		# Where the mesh stands once in its bones, and what each bone does from there.
		var settle := Transform3D()
		var from_skin := {}
		if mi.skin != null:
			var votes := {}
			for i in mi.skin.get_bind_count():
				var bone_name := String(mi.skin.get_bind_name(i))
				var b := skeleton.find_bone(bone_name) if bone_name != "" else mi.skin.get_bind_bone(i)
				var m := mi.skin.get_bind_pose(i)
				from_skin[i] = [b, m]
				if b >= 0:
					var at: Transform3D = skeleton.get_bone_global_rest(b) * m
					var key := [at.basis.x.snappedf(0.001), at.basis.y.snappedf(0.001), at.origin.snappedf(0.001)]
					if not votes.has(key):
						votes[key] = [0, at]
					votes[key][0] += 1
			var most := 0
			for key in votes:
				if votes[key][0] > most:
					most = votes[key][0]
					settle = votes[key][1]
		else:  # an accessory hanging on a bone
			settle = place.affine_inverse() * _to_root(mi, model)
		var back := settle.affine_inverse()
		var turn := settle.basis.inverse().transposed()
		var flip := settle.basis.determinant() * place.basis.determinant() < 0.0
		var hang := 0
		if mi.skin == null:
			var holder: Node = mi.get_parent()
			while holder != null and not holder is BoneAttachment3D:
				holder = holder.get_parent()
			var b: int = skeleton.find_bone(holder.bone_name) if holder != null else -1
			hang = bind_of.call(b, skeleton.get_bone_global_rest(b).affine_inverse() if b >= 0 else Transform3D())
		var new_bind := {}
		for i in from_skin:
			if from_skin[i][0] >= 0:
				new_bind[i] = bind_of.call(from_skin[i][0], (from_skin[i][1] as Transform3D) * back)
		for s in count:
			if count > 1 and lengths[s] * 2 == total:
				continue  # the whole mesh once more, over itself
			var arrays := mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var mat := _material(materials, mi.get_active_material(s) if mi.get_active_material(s) != null else mi.mesh.surface_get_material(s), spec, String(mi.name))
			if materials[mat].skip:
				continue
			var per := 0
			if arrays[Mesh.ARRAY_BONES] != null and mi.skin != null:
				per = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() / v.size()
			var remap := {}
			for k in range(0, idx.size() - 2, 3):
				var tri := [idx[k], idx[k + 1], idx[k + 2]]
				if flip:
					tri = [tri[0], tri[2], tri[1]]
				for old: int in tri:
					if not remap.has(old):
						remap[old] = all.v.size()
						all.v.append(settle * v[old])
						all.n.append((turn * n[old]).normalized())
						all.uv.append(uv[old] if not uv.is_empty() else Vector2.ZERO)
						all.mat.append(mat)
						var got := {}
						for j in per:
							var w: float = arrays[Mesh.ARRAY_WEIGHTS][old * per + j]
							var from: int = arrays[Mesh.ARRAY_BONES][old * per + j]
							if w > 0.0 and new_bind.has(from):
								got[new_bind[from]] = got.get(new_bind[from], 0.0) + w
						if got.is_empty():
							got[hang] = 1.0
						var best: Array = got.keys()
						best.sort_custom(func(a, b): return got[a] > got[b])
						best = best.slice(0, 4)
						var sum: float = best.reduce(func(a, b): return a + got[b], 0.0)
						for j in 4:
							all.bones.append(best[j] if j < best.size() else 0)
							all.weights.append(got[best[j]] / sum if j < best.size() else 0.0)
					all.idx.append(remap[old])
	var before: int = all.idx.size() / 3
	var scale := place.basis.get_scale().x
	if spec.has("hair"):
		var head := skeleton.find_bone("mixamorig_Head")
		var back := skeleton.find_bone("mixamorig_Spine2")
		materials.append({"source": spec, "dye": Color.WHITE, "kind": 3, "name": "hair", "image": People.hair_picture(), "tint": spec.hair[1], "shine": 0.0, "skip": false, "dyed": true})
		People.hair(all, spec.hair[0], materials.size() - 1, place, bind_of.call(head, skeleton.get_bone_global_rest(head).affine_inverse()), bind_of.call(back, skeleton.get_bone_global_rest(back).affine_inverse()), id.hash() % 1000)
	if spec.get("woman", false):
		People.reshape(all, skin, out_skeleton, place, moves)
	if spec.has("shorts"):
		_mark_shorts(all, spec.shorts, place, skeleton, out_skeleton, skin)
	all.idx = _without_hulls(all, 0.006 / scale)
	var alone: int = all.idx.size() / 3
	_put_down(all, moves, skin, out_skeleton)
	var head_at := People.measure(all, skin, out_skeleton, place, spec.get("limbs", {}))
	var report := []
	for platform: String in ["pc", "mobile"]:
		var tris := _save(id, platform, all, materials, skin, out_skeleton, moves, scale, spec, head_at)
		report.append("%s %d tris %.1f MB" % [platform, tris, FileAccess.get_file_as_bytes("%s/%s.scn" % [OUT % platform, id]).size() / 1048576.0])
	var out_bones := out_skeleton.get_bone_count()
	out_skeleton.free()
	print("CAST %s: %d pieces, %d materials, %d -> %d bones, %d binds, %d tris, %d without their contours -> %s; moves %s (%.1f s)" % [id, pieces.size(), materials.size(),
		skeleton.get_bone_count(), out_bones, skin.get_bind_count(), before, alone, ", ".join(report),
		",".join(moves.keys().map(func(r): return r + (" %.2f m/s" % moves[r].animation.get_meta("pace") if moves[r].animation.has_meta("pace") else "") + " raised %.2f" % moves[r].animation.get_meta("raised"))), (Time.get_ticks_msec() - clock) / 1000.0])
	return true


# Shorts painted on a body whose outfit leaves the hips bare: which vertices follow the hips and the
# thighs, how high each stands, and between which heights the cloth goes (metres above the top of the
# thigh, share of the thigh). _paint_shorts puts it on the picture.
func _mark_shorts(all: Dictionary, wanted: Array, place: Transform3D, skeleton: Skeleton3D, bones: Skeleton3D, skin: Skin) -> void:
	var at := func(bone: String) -> float: return (place * skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin).y
	var hips: float = at.call("mixamorig_LeftUpLeg")  # the hips themselves are a node, not a bone
	var knee: float = at.call("mixamorig_LeftLeg")
	var near := {}
	for i in skin.get_bind_count():
		var bone := bones.get_bone_name(skin.get_bind_bone(i))
		near[i] = bone == PLACE or bone.contains("Hips") or bone.contains("UpLeg") or bone.ends_with("Spine")
	var high := PackedFloat32Array()
	high.resize(all.v.size())
	var out_of_it := -100.0
	for i in all.v.size():
		var w := 0.0
		for j in 4:
			w += all.weights[i * 4 + j] if near.get(all.bones[i * 4 + j], false) else 0.0
		high[i] = (place * (all.v[i] as Vector3)).y if w > 0.5 else out_of_it
	all.shorts = {"high": high, "top": hips + float(wanted[0]), "hem": lerpf(hips, knee, wanted[1]), "color": wanted[2]}


# Texel by texel, so that the edges of the cloth are straight whatever the triangles are.
func _paint_shorts(sheet: Image, all: Dictionary, idx: PackedInt32Array, uv: PackedVector2Array) -> void:
	var s: Dictionary = all.shorts
	var size := Vector2(sheet.get_size())
	for k in range(0, idx.size() - 2, 3):
		var y := Vector3(s.high[idx[k]], s.high[idx[k + 1]], s.high[idx[k + 2]])
		if minf(y.x, minf(y.y, y.z)) < -50.0 or maxf(y.x, maxf(y.y, y.z)) < s.hem or minf(y.x, minf(y.y, y.z)) > s.top:
			continue
		var a := uv[idx[k]] * size
		var b := uv[idx[k + 1]] * size
		var c := uv[idx[k + 2]] * size
		var area := (b - a).cross(c - a)
		if absf(area) < 0.0001:
			continue
		var low := a.min(b).min(c) - Vector2(1.5, 1.5)
		var far := a.max(b).max(c) + Vector2(1.5, 1.5)
		for px in range(maxi(0, floori(low.x)), mini(sheet.get_width(), ceili(far.x))):
			for py in range(maxi(0, floori(low.y)), mini(sheet.get_height(), ceili(far.y))):
				var q := Vector2(px + 0.5, py + 0.5)
				var share := Vector3((b - q).cross(c - q), (c - q).cross(a - q), (a - q).cross(b - q)) / area
				if minf(share.x, minf(share.y, share.z)) < 0.0:  # just outside: the nearest point of an edge
					var best := INF
					var found := Vector3.ZERO
					for side: Array in [[a, b, Vector3(1, 0, 0), Vector3(0, 1, 0)], [b, c, Vector3(0, 1, 0), Vector3(0, 0, 1)], [c, a, Vector3(0, 0, 1), Vector3(1, 0, 0)]]:
						var on := Geometry2D.get_closest_point_to_segment(q, side[0], side[1])
						if on.distance_to(q) < best:
							best = on.distance_to(q)
							found = (side[2] as Vector3).lerp(side[3], (on - side[0]).length() / maxf((side[1] - side[0]).length(), 0.0001))
					if best > 1.5:
						continue
					share = found
				var h := share.dot(y)
				if h > s.hem and h < s.top:
					var seam: bool = h > s.top - 0.025 or h < s.hem + 0.012
					sheet.set_pixel(px, py, (s.color as Color).lightened(0.12) if seam else s.color)


# Many of these models carry their own dark contour: a copy of every part, inside out and a hair
# larger. Half of the triangles, and the outline shader draws them in front of the clothes: black
# all over. The triangles without those copies.
static func _without_hulls(all: Dictionary, reach: float) -> PackedInt32Array:
	var v: PackedVector3Array = all.v
	var n: PackedVector3Array = all.n
	var idx: PackedInt32Array = all.idx
	var parent := PackedInt32Array(range(v.size()))
	var top := func(x: int) -> int:
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	var weld := {}
	for i in v.size():
		var key := [v[i].snappedf(reach * 0.002), n[i].round()]
		if weld.has(key):
			parent[top.call(i)] = top.call(weld[key])
		else:
			weld[key] = i
	for k in range(0, idx.size() - 2, 3):
		parent[top.call(idx[k + 1])] = top.call(idx[k])
		parent[top.call(idx[k + 2])] = top.call(idx[k])
	var parts := {}  # root vertex -> {members, middle, volume}
	var near := {}  # cell -> vertices
	for i in v.size():
		var part := parts.get_or_add(top.call(i), {"members": [], "sum": Vector3.ZERO, "volume": 0.0}) as Dictionary
		part.members.append(i)
		part.sum += v[i]
		near.get_or_add(Vector3i((v[i] / reach).floor()), []).append(i)
	for k in range(0, idx.size() - 2, 3):
		var part: Dictionary = parts[top.call(idx[k])]
		var c: Vector3 = part.sum / part.members.size()
		part.volume -= (v[idx[k]] - c).dot((v[idx[k + 1]] - c).cross(v[idx[k + 2]] - c))
	var hull := {}
	for r: int in parts:
		var part: Dictionary = parts[r]
		if part.volume >= 0.0:
			continue
		var step := maxi(1, part.members.size() / 150)
		var tried := 0
		var facing := 0
		for m in range(0, part.members.size(), step):
			var q: int = part.members[m]
			var cell := Vector3i((v[q] / reach).floor())
			tried += 1
			var found := false
			for x in range(-1, 2):
				for y in range(-1, 2):
					for z in range(-1, 2):
						for i: int in near.get(cell + Vector3i(x, y, z), []):
							if not found and n[i].dot(n[q]) < -0.6 and v[i].distance_to(v[q]) < reach and (v[i] - v[q]).dot(n[q]) > -reach * 0.02 and top.call(i) != r:
								found = true
			facing += 1 if found else 0
		if facing >= tried * 0.4:
			hull[r] = true
	var out := PackedInt32Array()
	for k in range(0, idx.size() - 2, 3):
		if not hull.has(top.call(idx[k])):
			out.append_array([idx[k], idx[k + 1], idx[k + 2]])
	return out


# The index of a source material in `materials`: {image, tint, shine, skip}.
# What its colour can be changed for while playing (actor.gd, wear): 1 the clothes, 2 the skin, 3 the hair.
static func _kind(name: String, piece: String, spec: Dictionary) -> int:
	if name in ["hair", "IDIOT CABELLO"] or "PELUCA" in piece:
		return 3
	if spec.from != "avatar":
		return 1 if "Clothes" in name else 0
	if name == "IDIOT PIEL":
		return 2
	return 1 if RegEx.create_from_string("shirt|ROPAS|PAYASO_body|POSTAL_body").search(piece) != null and not "BOCA" in name else 0


func _material(materials: Array[Dictionary], source: Material, spec: Dictionary, piece := "") -> int:
	var dye := Color(0, 0, 0, 0)  # a colour of its own for this piece, whatever it was
	for pattern: String in spec.get("dye", {}):
		if RegEx.create_from_string(pattern).search(piece) != null:
			dye = spec.dye[pattern]
	for i in materials.size():
		if materials[i].source is Material and materials[i].source == source and materials[i].dye == dye and materials[i].kind == _kind(materials[i].name, piece, spec):
			return i
	var name := source.resource_name if source != null else ""
	var m := {"source": source, "dye": dye, "kind": _kind(name, piece, spec), "name": name, "image": null, "tint": Color.WHITE, "shine": 0.0, "skip": false}
	if source is BaseMaterial3D:
		m.tint = source.albedo_color
		if source.albedo_texture != null:
			var image: Image = source.albedo_texture.get_image()
			if image.is_compressed():
				image.decompress()
			image.convert(Image.FORMAT_RGBA8)
			image.clear_mipmaps()
			m.image = image
			if name == "IDIOT PIEL" and spec.get("woman", false):
				m.image = image.duplicate()
				People.womans_face(m.image, spec.get("lips", Color(0.80, 0.42, 0.42)))
			elif name == "IDIOT PIEL" and spec.get("shaved", false):
				m.image = image.duplicate()
				People.shave(m.image)
	if name.begins_with("IMAGEN") and spec.has("print"):  # a picture of ours, on the colour of the shirt
		var motifs := Image.load_from_file("res://assets/textures/ville/motifs.png")
		var side := motifs.get_width() / 2
		var shirt := Image.create(side, side, false, Image.FORMAT_RGBA8)
		shirt.fill(Color(dye.r, dye.g, dye.b) * 0.66 + Color(0, 0, 0, 1))
		shirt.blend_rect(motifs, Rect2i(Vector2i(int(spec.print) % 2, int(spec.print) / 2) * side, Vector2i(side, side)), Vector2i.ZERO)
		m.image = shirt
		m.kind = 0
	elif dye.a > 0.0 and m.image != null:  # grey, as bright as the dye wants it, then the dye
		if name == "IDIOT CABELLO":
			m.image = _brown_hair(source)
		m.image = m.image.duplicate()
		m.image.adjust_bcs(1.0, 1.0, 0.0)
		m.dyed = true
		m.tint = Color(dye.r, dye.g, dye.b)
	for pattern: String in spec.get("recolor", {}):
		if m.image != null and RegEx.create_from_string(pattern).search(name) != null:
			m.image = m.image.duplicate()
			m.image.adjust_bcs(spec.recolor[pattern][0], spec.recolor[pattern][1], spec.recolor[pattern][2])
	for pattern: String in spec.get("tint", {}):
		if RegEx.create_from_string(pattern).search(name) != null:
			m.tint = m.tint * (spec.tint[pattern] as Color)
	for pattern: String in spec.get("shine", {}):
		if RegEx.create_from_string(pattern).search(name) != null:
			m.shine = spec.shine[pattern]
	if spec.has("skip") and RegEx.create_from_string(spec.skip).search(name) != null:
		m.skip = true
	materials.append(m)
	return materials.size() - 1


# --- moves ---

# role -> {bones: names, make: Callable(Animation)}: read once, written for each platform.
func _moves(spec: Dictionary, model: Node3D, skeleton: Skeleton3D) -> Dictionary:
	var out := {}
	var list: Dictionary = spec.moves
	if _all_moves:
		list = {}
		for ap: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
			for a in ap.get_animation_list():
				list[a.replace("/", "-")] = {"anim": a}
	for role: String in list:
		var move: Dictionary = list[role]
		if move.has("like") or move.has("pose"):
			continue
		var origin := model if not move.has("from") else _source(move.from)
		var source: Animation
		var from: Node
		for ap: AnimationPlayer in origin.find_children("*", "AnimationPlayer", true, false):
			if ap.has_animation(move.anim):
				source = ap.get_animation(move.anim)
				from = ap.get_node(ap.root_node)
		if source == null:
			push_error("%s has no animation %s" % [spec.from, move.anim])
			continue
		var made := _move(source, move, from, origin, model, skeleton)
		out[role] = {"animation": made[0], "bones": made[1]}
	return out


# One animation on the new skeleton (node "Skeleton"), looping without a jump.
func _move(source: Animation, move: Dictionary, from: Node, origin: Node3D, model: Node3D, skeleton: Skeleton3D) -> Array:
	var out := Animation.new()
	var speed: float = move.get("speed", 1.0)
	var start: float = move.get("start", 0.0)
	var end: float = move.get("end", source.length)
	out.length = maxf((end - start) / speed, 0.05)
	out.loop_mode = Animation.LOOP_LINEAR if move.get("loop", true) else Animation.LOOP_NONE
	var other := skeleton  # the skeleton the move was made for
	if origin != model:
		for s: Skeleton3D in origin.find_children("*", "Skeleton3D", true, false):
			if s.find_bone("mixamorig_Spine") >= 0:
				other = s
	var frames := maxi(1, roundi(out.length * 30.0))
	var times := range(frames + 1).map(func(f): return minf(start + f / 30.0 * speed, end))

	# The root: every node above the skeleton at each moment, one transform.
	var chain := _chain(other, origin)
	var on := {}  # node of the chain -> [track of its position, rotation, scale]
	var bones := []
	var tracks := []  # [path, type, values]
	for t in source.get_track_count():
		var path := source.track_get_path(t)
		var type := source.track_get_type(t)
		if not type in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		if path.get_subname_count() == 0:
			var node := from.get_node_or_null(NodePath(String(path.get_concatenated_names())))
			if node in chain:
				var list: Array = on.get_or_add(node, [-1, -1, -1])
				list[[Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D].find(type)] = t
			continue
		var bone := String(path.get_concatenated_subnames())
		var b := skeleton.find_bone(bone)
		if b < 0 or from.get_node_or_null(NodePath(String(path.get_concatenated_names()))) != other:
			continue
		var rest := skeleton.get_bone_rest(b)
		var values := []
		for at: float in times:
			match type:
				Animation.TYPE_POSITION_3D:
					values.append(source.position_track_interpolate(t, at))
				Animation.TYPE_ROTATION_3D:
					values.append(source.rotation_track_interpolate(t, at))
				_:
					values.append(source.scale_track_interpolate(t, at))
		if type == Animation.TYPE_SCALE_3D and values.all(func(v): return v.is_equal_approx(rest.basis.get_scale())):
			continue
		if type == Animation.TYPE_POSITION_3D and values.all(func(v): return v.distance_to(rest.origin) < 0.0005):
			continue
		if origin != model:  # a move borrowed from someone else: the turns only, on one's own bones
			if type == Animation.TYPE_SCALE_3D:
				continue
			if type == Animation.TYPE_POSITION_3D:
				if not bone.ends_with("Hips"):
					continue
				var lift := rest.origin.length() / maxf(other.get_bone_rest(other.find_bone(bone)).origin.length(), 0.0001)
				values = values.map(func(v): return v * lift)
		tracks.append([bone, type, values])
	if not on.is_empty():
		var own := _to_root(skeleton, model)
		var theirs := _to_root(other, origin)
		var place := []
		var turn := []
		var size := []
		for at: float in times:
			var all := Transform3D()
			for node in chain:
				var t := node.transform
				if on.has(node):
					var list: Array = on[node]
					var q := source.rotation_track_interpolate(list[1], at) if list[1] >= 0 else t.basis.get_rotation_quaternion()
					var scale := source.scale_track_interpolate(list[2], at) if list[2] >= 0 else t.basis.get_scale()
					t = Transform3D(Basis(q).scaled_local(scale), source.position_track_interpolate(list[0], at) if list[0] >= 0 else t.origin)
				all = all * t
			if origin != model:
				all.origin *= own.origin.y / maxf(theirs.origin.y, 0.001)
			place.append(all.origin)
			turn.append(all.basis.get_rotation_quaternion())
			size.append(all.basis.get_scale() if origin == model else own.basis.get_scale())
		tracks.append([PLACE, Animation.TYPE_POSITION_3D, place])
		tracks.append([PLACE, Animation.TYPE_ROTATION_3D, turn])
		tracks.append([PLACE, Animation.TYPE_SCALE_3D, size])

	for item in tracks:
		var values: Array = item[2]
		if item[1] == Animation.TYPE_ROTATION_3D:  # the short way round from one key to the next
			for f in range(1, values.size()):
				if (values[f] as Quaternion).dot(values[f - 1]) < 0.0:
					values[f] = -(values[f] as Quaternion)
		if item[1] == Animation.TYPE_POSITION_3D and item[0] in [PLACE, "mixamorig_Hips"] and move.get("in_place", false):
			var drift: Vector3 = values[-1] - values[0]
			drift.y = 0.0
			for f in values.size():
				values[f] -= drift * (float(f) / frames)
		if out.loop_mode == Animation.LOOP_LINEAR and frames > 6:
			var ease_in := mini(int(move.get("ease", 8)), frames / 3)  # the last frames come back to the first one
			for f in range(frames - ease_in, frames + 1):
				var k := smoothstep(0.0, 1.0, float(f - (frames - ease_in)) / ease_in)
				values[f] = (values[f] as Quaternion).slerp(values[0], k) if values[f] is Quaternion else (values[f] as Vector3).lerp(values[0], k)
		var track := out.add_track(item[1])
		out.track_set_path(track, NodePath("Skeleton:" + item[0]))
		var still: bool = values.all(func(x): return x.is_equal_approx(values[0]))
		for f in (1 if still else values.size()):
			match item[1]:
				Animation.TYPE_POSITION_3D:
					out.position_track_insert_key(track, f / 30.0, values[f])
				Animation.TYPE_ROTATION_3D:
					out.rotation_track_insert_key(track, f / 30.0, values[f])
				_:
					out.scale_track_insert_key(track, f / 30.0, values[f])
		if item[0] != PLACE and not item[0] in bones:
			bones.append(item[0])
	return [out, bones]


# A move made from another. A run from a walk (none of these files has one that fits its character):
# the limbs swing wider about their middle, the elbows are bent, the body leans, and it is as high as
# when the foot that carries it is straight below: both feet leave the ground in between.
#   swing: how much wider; lean, elbows: degrees; upright: {bones: how much they come back to the way
#   they stand at rest} (the only walk of the girls hangs its head: they looked at their feet);
#   arms: {swing, bend, out: degrees}: made anew, each going with the leg of the other side (once the
#   back is straight, those of that walk stick out like wings)
func _remade(walk: Animation, move: Dictionary, bones: Skeleton3D) -> Animation:
	var out: Animation = walk.duplicate(true)
	var limb := RegEx.create_from_string("(?i)(upleg|leftleg|rightleg|^leg_|knee|thigh|foot|arm|elbow|shoulder_)")
	var elbow := RegEx.create_from_string("(?i)(forearm|elbow)")
	var by_bone := {}  # bone -> {type: track}
	for t in out.get_track_count():
		by_bone.get_or_add(String(out.track_get_path(t).get_concatenated_subnames()), {})[out.track_get_type(t)] = t
	for bone: String in by_bone:
		var t: int = by_bone[bone].get(Animation.TYPE_ROTATION_3D, -1)
		if t < 0 or limb.search(bone) == null:
			continue
		var first: Quaternion = out.track_get_key_value(t, 0)
		var sum := Vector4()
		for f in out.track_get_key_count(t):
			var q: Quaternion = out.track_get_key_value(t, f)
			q = -q if q.dot(first) < 0.0 else q
			sum += Vector4(q.x, q.y, q.z, q.w)
		sum = sum.normalized()
		var middle := Quaternion(sum.x, sum.y, sum.z, sum.w)
		for f in out.track_get_key_count(t):
			var away: Quaternion = middle.inverse() * (out.track_get_key_value(t, f) as Quaternion)
			away = -away if away.w < 0.0 else away
			if away.get_angle() > 0.0001:
				away = Quaternion(away.get_axis().normalized(), away.get_angle() * float(move.get("swing", 1.0)))
			out.track_set_key_value(t, f, (middle * away).normalized())
	var stage: Skeleton3D = bones.duplicate()
	root.add_child(stage)  # out of the tree a skeleton keeps its first pose
	var pose := func(at: float) -> void:
		for b in stage.get_bone_count():
			var on: Dictionary = by_bone.get(stage.get_bone_name(b), {})
			if on.has(Animation.TYPE_POSITION_3D):
				stage.set_bone_pose_position(b, out.position_track_interpolate(on[Animation.TYPE_POSITION_3D], at))
			if on.has(Animation.TYPE_ROTATION_3D):
				stage.set_bone_pose_rotation(b, out.rotation_track_interpolate(on[Animation.TYPE_ROTATION_3D], at))
			if on.has(Animation.TYPE_SCALE_3D):
				stage.set_bone_pose_scale(b, out.scale_track_interpolate(on[Animation.TYPE_SCALE_3D], at))
	if move.has("elbows"):
		pose.call(0.0)
		for b in stage.get_bone_count():
			var bone := stage.get_bone_name(b)
			var t: int = by_bone.get(bone, {}).get(Animation.TYPE_ROTATION_3D, -1)
			if elbow.search(bone) == null or t < 0 or stage.get_bone_children(b).is_empty():
				continue
			var straight := stage.get_bone_pose_rotation(b)
			var hand := stage.get_bone_children(b)[0]
			var best := Quaternion()
			var high := -INF
			for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
				var bend := Quaternion(axis, deg_to_rad(move.elbows))
				stage.set_bone_pose_rotation(b, straight * bend)
				var to := stage.get_bone_global_pose(hand).origin - stage.get_bone_global_pose(b).origin
				var score := to.normalized().z * 1.2 + to.normalized().y - absf(to.normalized().x) * 0.5  # the hand forward and up
				if score > high:
					high = score
					best = bend
			stage.set_bone_pose_rotation(b, straight)
			for f in out.track_get_key_count(t):
				out.track_set_key_value(t, f, (out.track_get_key_value(t, f) as Quaternion) * best)
	# The whole body, over its feet.
	var place: Dictionary = by_bone.get(PLACE, {})
	var rest := bones.get_bone_rest(0)
	if not place.has(Animation.TYPE_POSITION_3D):
		var t := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(t, NodePath("Skeleton:" + PLACE))
		out.position_track_insert_key(t, 0.0, rest.origin)
		place[Animation.TYPE_POSITION_3D] = t
	if not place.has(Animation.TYPE_ROTATION_3D):
		var t := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(t, NodePath("Skeleton:" + PLACE))
		out.rotation_track_insert_key(t, 0.0, rest.basis.get_rotation_quaternion())
		place[Animation.TYPE_ROTATION_3D] = t
	by_bone[PLACE] = place
	var lean := Quaternion(Vector3.RIGHT, deg_to_rad(move.get("lean", 0.0)))
	for type: int in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
		for f in out.track_get_key_count(place[type]):
			var value: Variant = out.track_get_key_value(place[type], f)
			out.track_set_key_value(place[type], f, lean * value)
	for pattern: String in move.get("upright", {}):
		for b in stage.get_bone_count():  # parents come first
			var on: Dictionary = by_bone.get(stage.get_bone_name(b), {})
			if not stage.get_bone_name(b).match(pattern) or not on.has(Animation.TYPE_ROTATION_3D):
				continue
			var t: int = on[Animation.TYPE_ROTATION_3D]
			var up := bones.get_bone_global_rest(b).basis.get_rotation_quaternion()
			var made := []
			for f in out.track_get_key_count(t):
				pose.call(out.track_get_key_time(t, f))
				var parent := stage.get_bone_global_pose(stage.get_bone_parent(b)).basis.get_rotation_quaternion()
				var now := parent * stage.get_bone_pose_rotation(b)
				made.append((parent.inverse() * now.slerp(up, move.upright[pattern])).normalized())
			for f in made.size():
				out.track_set_key_value(t, f, made[f])
	if move.has("arms"):
		_swing_arms(out, move.arms, bones, stage, by_bone, pose)
	var ground := func(a: Animation) -> float:  # the lowest a foot goes
		var low := INF
		var keep := out
		out = a
		for f in roundi(a.length * 30.0) + 1:
			pose.call(minf(f / 30.0, a.length))
			for b in stage.get_bone_count():
				var bone := stage.get_bone_name(b).to_lower()
				if "foot" in bone or "toe" in bone or "leg" in bone or "thigh" in bone:
					low = minf(low, stage.get_bone_global_pose(b).origin.y)
		out = keep
		return low
	var lift: float = float(ground.call(walk)) - float(ground.call(out))
	var high: int = by_bone[PLACE][Animation.TYPE_POSITION_3D]
	for f in out.track_get_key_count(high):
		out.track_set_key_value(high, f, (out.track_get_key_value(high, f) as Vector3) + Vector3.UP * lift)
	stage.free()
	return out


static func _swing_arms(out: Animation, arms: Dictionary, bones: Skeleton3D, stage: Skeleton3D, by_bone: Dictionary, pose: Callable) -> void:
	var find := func(end: String) -> int:
		for b in bones.get_bone_count():
			if bones.get_bone_name(b).ends_with(end):
				return b
		return -1
	var frames := roundi(out.length * 30.0)
	var ahead := []  # how far the left leg is before the right one
	for f in frames + 1:
		pose.call(minf(f / 30.0, out.length))
		var knee := func(side: String) -> Vector3:
			return stage.get_bone_global_pose(find.call(side + "Leg")).origin - stage.get_bone_global_pose(find.call(side + "UpLeg")).origin
		ahead.append((knee.call("Left") as Vector3).normalized().z - (knee.call("Right") as Vector3).normalized().z)
	var most: float = ahead.reduce(func(a, v): return maxf(a, absf(v)), 0.01)
	for side: Array in [["Left", 1.0, -1.0], ["Right", -1.0, 1.0]]:
		var upper: int = find.call(side[0] + "Arm")
		var fore: int = find.call(side[0] + "ForeArm")
		var hand: int = find.call(side[0] + "Hand")
		var turns := {upper: [], fore: []}
		for f in frames + 1:
			pose.call(minf(f / 30.0, out.length))
			var forward: float = ahead[f] / most * side[2]
			var a := deg_to_rad(float(arms.swing) * forward - 4.0)
			var o := deg_to_rad(float(arms.out))
			var along := Vector3(side[1] * sin(o), -cos(o) * cos(a), cos(o) * sin(a))
			var bend := deg_to_rad(float(arms.bend) * (1.0 + 0.22 * forward))
			var inward := Vector3(-side[1] * 0.3, 0.0, 1.0)
			var from_elbow := along * cos(bend) + (inward - along * inward.dot(along)).normalized() * sin(bend)
			var over := stage.get_bone_global_pose(bones.get_bone_parent(upper)).basis.get_rotation_quaternion()
			for part: Array in [[upper, fore, along], [fore, hand, from_elbow]]:
				var rest := over * bones.get_bone_rest(part[0]).basis.get_rotation_quaternion()
				var points := (rest * bones.get_bone_rest(part[1]).origin).normalized()
				var turned := Quaternion(points, part[2]) * rest
				turns[part[0]].append((over.inverse() * turned).normalized())
				over = turned
		for b: int in turns:
			var bone := bones.get_bone_name(b)
			if by_bone.get(bone, {}).has(Animation.TYPE_ROTATION_3D):
				out.remove_track(by_bone[bone][Animation.TYPE_ROTATION_3D])
			var t := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(t, NodePath("Skeleton:" + bone))
			for f in turns[b].size():
				out.rotation_track_insert_key(t, minf(f / 30.0, out.length), turns[b][f])
			by_bone.clear()  # the tracks changed places
			for k in out.get_track_count():
				by_bone.get_or_add(String(out.track_get_path(k).get_concatenated_subnames()), {})[out.track_get_type(k)] = k


# His hair is nearly black, which takes no dye: the picture of his mouth holds the same hair in brown.
func _brown_hair(black: Material) -> Image:
	for mi: MeshInstance3D in _sources.avatar.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m != null and m.resource_name == "IDIOT BOCA":
				var image: Image = m.albedo_texture.get_image()
				if image.is_compressed():
					image.decompress()
				image.convert(Image.FORMAT_RGBA8)
				image.clear_mipmaps()
				return image
	return (black as BaseMaterial3D).albedo_texture.get_image()


func _hold(stage: Skeleton3D, move: Animation, at: float) -> void:
	for t in move.get_track_count():
		var b := stage.find_bone(String(move.track_get_path(t).get_concatenated_subnames()))
		match move.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				stage.set_bone_pose_position(b, move.position_track_interpolate(t, at))
			Animation.TYPE_ROTATION_3D:
				stage.set_bone_pose_rotation(b, move.rotation_track_interpolate(t, at))
			Animation.TYPE_SCALE_3D:
				stage.set_bone_pose_scale(b, move.scale_track_interpolate(t, at))


# Every move with its feet on the floor: the soles of some shoes went 18 cm through it. The bone above all the
# others is raised by what the lowest point of the body misses, so that one move still melts into the next.
func _put_down(all: Dictionary, moves: Dictionary, skin: Skin, bones: Skeleton3D) -> void:
	var stage: Skeleton3D = bones.duplicate()
	root.add_child(stage)
	var seen := {}
	for i: int in all.idx:
		seen[i] = true
	var points: Array = seen.keys()
	for role: String in moves:
		var move: Animation = moves[role].animation
		var binds: Array[Transform3D] = []
		binds.resize(skin.get_bind_count())
		var feet := points  # what is near the floor at the first moment; the rest of the body never gets there
		if role in ["sit", "drive"]:  # a coat or long hair may hang lower than the feet
			feet = points.filter(func(i: int) -> bool:
				var most := 0
				for j in 4:
					most = j if all.weights[i * 4 + j] > all.weights[i * 4 + most] else most
				var bone := bones.get_bone_name(skin.get_bind_bone(all.bones[i * 4 + most])).to_lower()
				return "foot" in bone or "toe" in bone or "heel" in bone)
			if feet.is_empty():
				feet = points
		var low := INF
		for f in 25:
			_hold(stage, move, move.length * f / 24.0)
			for b in binds.size():
				binds[b] = stage.get_bone_global_pose(skin.get_bind_bone(b)) * skin.get_bind_pose(b)
			var heights := PackedFloat32Array()
			for i: int in feet:
				var y := 0.0
				for j in 4:
					var w: float = all.weights[i * 4 + j]
					if w > 0.0:
						y += (binds[all.bones[i * 4 + j]] * (all.v[i] as Vector3)).y * w
				heights.append(y)
			var least: float = Array(heights).min()
			low = minf(low, least)
			if f == 0 and feet == points:
				feet = range(points.size()).filter(func(k): return heights[k] < least + 0.6).map(func(k): return points[k])
		var path := NodePath("Skeleton:" + PLACE)
		var t := move.find_track(path, Animation.TYPE_POSITION_3D)
		if t < 0:
			t = move.add_track(Animation.TYPE_POSITION_3D)
			move.track_set_path(t, path)
			move.position_track_insert_key(t, 0.0, bones.get_bone_rest(0).origin)
		for k in move.track_get_key_count(t):
			move.track_set_key_value(t, k, (move.track_get_key_value(t, k) as Vector3) + Vector3.UP * -low)
		move.set_meta("raised", -low)
		if role in ["sit", "drive"]:  # how high the hips are then: chairs and car seats have their own height
			_hold(stage, move, 0.0)
			for b in stage.get_bone_count():
				if stage.get_bone_name(b).ends_with("LeftUpLeg"):
					move.set_meta("hips", stage.get_bone_global_pose(b).origin.y)
	stage.free()


# The speed a move walks at, in metres per second: how fast the foot on the ground goes back under
# the body (0 when it has no feet). The game plays the move faster or slower to match.
func _pace(move: Animation, bones: Skeleton3D) -> float:
	var stage: Skeleton3D = bones.duplicate()
	root.add_child(stage)  # out of the tree a skeleton keeps its first pose
	var feet := {}  # bone -> positions
	for b in stage.get_bone_count():
		var bone := stage.get_bone_name(b).to_lower()
		if "foot" in bone or "toe" in bone:
			feet[b] = []
	var frames := roundi(move.length * 60.0)
	for f in frames + 1:
		_hold(stage, move, minf(f / 60.0, move.length))
		for b: int in feet:
			feet[b].append(stage.get_bone_global_pose(b).origin)
	stage.free()
	var total := 0.0
	var count := 0
	for b: int in feet:
		var low: float = feet[b].reduce(func(a, p): return minf(a, p.y), INF)
		var speeds := []
		for f in range(1, frames):
			if feet[b][f].y < low + 0.03:
				speeds.append((feet[b][f - 1].z - feet[b][f + 1].z) * 30.0)
		speeds.sort()
		if speeds.size() > 2:
			total += speeds[speeds.size() / 2]
			count += 1
	return total / count if count > 0 else 0.0


# --- one scene ---

func _save(id: String, platform: String, all: Dictionary, materials: Array[Dictionary], skin: Skin, skeleton: Skeleton3D, moves: Dictionary, scale: float, spec := {}, head_at := {}) -> int:
	var idx := _lighter(all, (float(spec.error[platform]) if spec.has("error") else float(ERROR[platform])) / scale)
	var atlas := _atlas(all, idx, materials, platform, scale, spec.get("sheet", {}).get(platform, ATLAS[platform]))
	var color := PackedColorArray()
	color.resize(all.v.size())
	for i in all.v.size():
		var m: Dictionary = materials[all.mat[i]]
		var c: Color = (m.tint as Color).srgb_to_linear()
		c.a = (roundi(m.shine * 63.0) + int(m.get("kind", 0)) * 64) / 255.0
		color[i] = c
	# Only the vertices still used.
	var remap := {}
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var out_idx := PackedInt32Array()
	for old in idx:
		if not remap.has(old):
			remap[old] = v.size()
			v.append(all.v[old])
			n.append(all.n[old])
			uv.append(atlas.uv[old])
			col.append(color[old])
			for j in 4:
				bones.append(all.bones[old * 4 + j])
				weights.append(all.weights[old * 4 + j])
		out_idx.append(remap[old])
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_BONES] = bones
	a[Mesh.ARRAY_WEIGHTS] = weights
	a[Mesh.ARRAY_INDEX] = out_idx
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	maker.generate_lods(60.0, 25.0, [])
	var mesh := maker.get_mesh()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/night_character%s.gdshader" % ("_phone" if platform == "mobile" else ""))
	material.set_shader_parameter("picture", atlas.texture)
	var outline := ShaderMaterial.new()
	outline.shader = load("res://shaders/night_outline.gdshader")
	material.next_pass = outline
	mesh.surface_set_material(0, material)

	var scene := Node3D.new()
	scene.name = id.to_pascal_case()
	if spec.has("size"):
		scene.set_meta("size", spec.size)
	if not head_at.is_empty():
		scene.set_meta("head", head_at)
	scene.set_meta("light", atlas.light)
	var sk: Skeleton3D = skeleton.duplicate()
	sk.name = "Skeleton"
	scene.add_child(sk)
	sk.owner = scene
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	body.skin = skin
	sk.add_child(body)
	body.owner = scene
	body.skeleton = NodePath("..")
	var player := AnimationPlayer.new()
	player.name = "Moves"
	var library := AnimationLibrary.new()
	for role in moves:
		library.add_animation(role, moves[role].animation)
	player.add_animation_library("", library)
	scene.add_child(player)
	player.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT % platform))
	var error := ResourceSaver.save(packed, "%s/%s.scn" % [OUT % platform, id], ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("%s: %s" % [id, error_string(error)])
	scene.free()
	return out_idx.size() / 3


# The lightest triangles within `error` of the originals.
func _lighter(all: Dictionary, error: float) -> PackedInt32Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = all.v
	a[Mesh.ARRAY_NORMAL] = all.n
	a[Mesh.ARRAY_TEX_UV] = all.uv
	a[Mesh.ARRAY_INDEX] = all.idx
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	maker.generate_lods(60.0, 25.0, [])
	var best: PackedInt32Array = all.idx
	for i in maker.get_surface_lod_count(0):
		if OS.has_environment("CAST_LODS"):
			print("   lighter: %d triangles for %.2f mm (asked %.2f)" % [maker.get_surface_lod_indices(0, i).size() / 3, maker.get_surface_lod_size(0, i) * 1000.0, error * 1000.0])
		if maker.get_surface_lod_size(0, i) <= error and maker.get_surface_lod_indices(0, i).size() < best.size():
			best = maker.get_surface_lod_indices(0, i)
	return best


# All the pictures of the outfit in one, each cut to what is used and no finer than can be seen.
func _atlas(all: Dictionary, idx: PackedInt32Array, materials: Array[Dictionary], platform: String, scale: float, most: Vector2i) -> Dictionary:
	var uv: PackedVector2Array = all.uv.duplicate()
	var used := {}  # material -> {box, texels, metres}
	for k in range(0, idx.size() - 2, 3):
		var i := [idx[k], idx[k + 1], idx[k + 2]]
		var m: int = all.mat[i[0]]
		var u := used.get_or_add(m, {"box": Rect2(), "first": true, "uv": 0.0, "area": 0.0}) as Dictionary
		for at: int in i:
			var q: Vector2 = all.uv[at]
			q = Vector2(q.x if q.x >= 0.0 and q.x <= 1.0 else fposmod(q.x, 1.0), q.y if q.y >= 0.0 and q.y <= 1.0 else fposmod(q.y, 1.0))
			uv[at] = q
			u.box = Rect2(q, Vector2.ZERO) if u.first else (u.box as Rect2).expand(q)
			u.first = false
		u.uv += absf((uv[i[1]] - uv[i[0]]).cross(uv[i[2]] - uv[i[0]])) / 2.0
		u.area += (all.v[i[1]] - all.v[i[0]]).cross(all.v[i[2]] - all.v[i[0]]).length() / 2.0 * scale * scale
	var cuts := []  # {m, image, box, size}
	for m: int in used:
		var u: Dictionary = used[m]
		var image: Image = materials[m].image
		if image == null:
			image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
			u.box = Rect2(0.25, 0.25, 0.5, 0.5)
			for i in all.uv.size():
				if all.mat[i] == m:
					uv[i] = Vector2(0.5, 0.5)
		var full := Vector2(image.get_size())
		var texels: float = sqrt(u.uv * full.x * full.y / maxf(u.area, 0.00001))
		var box := Atlas.whole(image, u.box)
		if materials[m].get("dyed", false):  # as bright as a dye needs: seven tenths on average
			var cut := image.get_region(Rect2i(box.position * full, (box.size * full).max(Vector2(4, 4))))
			var mean := cut.duplicate() as Image
			mean.resize(1, 1, Image.INTERPOLATE_TRILINEAR if mean.has_mipmaps() else Image.INTERPOLATE_LANCZOS)
			var bright := clampf(0.70 / maxf(mean.get_pixel(0, 0).get_luminance(), 0.05), 0.5, 5.0)
			image = image.duplicate()
			image.adjust_bcs(bright, 1.0, 1.0)
		cuts.append({"m": m, "image": image, "box": box, "size": box.size * full * minf(1.0, DENSITY[platform] / maxf(texels, 1.0))})
	var size := most
	var shrink := 1.0
	var spots := []
	while true:
		spots = Atlas.pack(cuts.map(func(c): return Vector2i((c.size * shrink).ceil()).max(Vector2i(8, 8))), size)
		if spots.all(func(s): return s.page == 0 and s.rect.end.x <= size.x):
			break
		shrink *= 0.95
	while size.y > 256 and spots.all(func(s): return s.rect.end.y + Atlas.MARGIN <= size.y / 2):
		size.y /= 2
	var sheet := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.5, 0.45, 0.45, 1.0))
	var seen_through := false
	var place := {}
	var light := {}  # kind -> how light it is, for the colours given while playing
	var weight := {}
	for c: Dictionary in cuts:
		var kind: int = materials[c.m].get("kind", 0)
		var mean: Image = (c.image as Image).get_region(Rect2i(c.box.position * Vector2(c.image.get_size()), (c.box.size * Vector2(c.image.get_size())).max(Vector2(2, 2))))
		mean.resize(1, 1, Image.INTERPOLATE_TRILINEAR if mean.has_mipmaps() else Image.INTERPOLATE_LANCZOS)
		var one := (mean.get_pixel(0, 0) * (materials[c.m].tint as Color)).srgb_to_linear().get_luminance()
		light[kind] = light.get(kind, 0.0) + one * used[c.m].area
		weight[kind] = weight.get(kind, 0.0) + used[c.m].area
	for kind: int in light:
		light[kind] /= maxf(weight[kind], 0.00001)
	for i in cuts.size():
		Atlas.draw(sheet, cuts[i].image, cuts[i].box, spots[i].rect)
		seen_through = seen_through or cuts[i].image.get_region(Rect2i(cuts[i].box.position * Vector2(cuts[i].image.get_size()), cuts[i].box.size * Vector2(cuts[i].image.get_size()))).detect_alpha() != Image.ALPHA_NONE
		place[cuts[i].m] = i
	for i in uv.size():
		if place.has(all.mat[i]):
			var k: int = place[all.mat[i]]
			uv[i] = Atlas.place(uv[i], cuts[k].box, spots[k].rect, size)
	if all.has("shorts"):
		_paint_shorts(sheet, all, idx, uv)
	return {"uv": uv, "texture": Geo.squeeze(sheet, platform, seen_through), "size": size, "light": light}
