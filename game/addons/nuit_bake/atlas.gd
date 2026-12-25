extends RefCounted
# Several pictures on one sheet: the graphics chip draws all that uses it at once, instead of once
# per picture (what costs a phone the most).

const MARGIN := 8  # texels around each picture: they do not run into each other seen from afar


# Where pictures of these sizes go: [{page, rect}] in their order, in rows, tallest first.
static func pack(sizes: Array, sheet: Vector2i) -> Array:
	var order := range(sizes.size())
	order.sort_custom(func(a, b): return sizes[a].y > sizes[b].y or (sizes[a].y == sizes[b].y and a < b))
	var out := []
	out.resize(sizes.size())
	var rows := []  # {page, y, height, x}
	var tops := []  # page -> first free line
	for i: int in order:
		var need: Vector2i = (sizes[i] + Vector2i.ONE * (MARGIN * 2 + 3)) / 4 * 4  # whole 4x4 blocks: compressed together
		var spot := {}
		for row: Dictionary in rows:
			if row.height >= need.y and row.x + need.x <= sheet.x:
				spot = row
				break
		if spot.is_empty():
			var page := -1
			for p in tops.size():
				if tops[p] + need.y <= sheet.y:
					page = p
					break
			if page < 0:
				page = tops.size()
				tops.append(0)
			spot = {"page": page, "y": tops[page], "height": need.y, "x": 0}
			tops[page] += need.y
			rows.append(spot)
		out[i] = {"page": spot.page, "rect": Rect2i(Vector2i(spot.x, spot.y) + Vector2i.ONE * MARGIN, sizes[i])}
		spot.x += need.x
	return out


# The part `box` of a picture (in UV, past 1 it repeats) grown to whole texels.
static func whole(image: Image, box: Rect2) -> Rect2:
	var full := Vector2(image.get_size())
	var from := (box.position * full + Vector2.ONE * 0.01).floor()
	var to := (box.end * full - Vector2.ONE * 0.01).ceil().max(from + Vector2.ONE)
	return Rect2(from / full, (to - from) / full)


# Draws that part at `rect` of the sheet, its borders going on into the margin.
static func draw(sheet: Image, image: Image, box: Rect2, rect: Rect2i, tint := Color.WHITE) -> void:
	var tile := image
	var full := Vector2(image.get_size())
	while box.size.x * full.x > rect.size.x * 2.0 and box.size.y * full.y > rect.size.y * 2.0 and minf(full.x, full.y) > 16.0:
		full /= 2.0  # a large picture repeated: made smaller first
	if Vector2i(full) != image.get_size():
		tile = image.duplicate()
		tile.resize(int(full.x), int(full.y), Image.INTERPOLATE_TRILINEAR)
	var from := Vector2i((box.position * full).round())
	var size := Vector2i((box.size * full).round()).max(Vector2i.ONE)
	var part := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for tx in range(floori(from.x / full.x), ceili((from.x + size.x) / full.x)):
		for ty in range(floori(from.y / full.y), ceili((from.y + size.y) / full.y)):
			part.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i(tx * int(full.x), ty * int(full.y)) - from)
	part.resize(rect.size.x, rect.size.y, Image.INTERPOLATE_LANCZOS)
	if not tint.is_equal_approx(Color.WHITE):
		var data := part.get_data()
		for i in range(0, data.size(), 4):
			data[i] = int(minf(255.0, data[i] * tint.r))
			data[i + 1] = int(minf(255.0, data[i + 1] * tint.g))
			data[i + 2] = int(minf(255.0, data[i + 2] * tint.b))
		part.set_data(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8, data)
	var all := Rect2i(Vector2i.ZERO, rect.size)
	var frame := Image.create(rect.size.x + MARGIN * 2, rect.size.y + MARGIN * 2, false, Image.FORMAT_RGBA8)
	for r in range(MARGIN, 0, -1):
		for shift: Vector2i in [Vector2i(-r, -r), Vector2i(r, -r), Vector2i(-r, r), Vector2i(r, r)]:
			frame.blit_rect(part, all, Vector2i.ONE * MARGIN + shift)
	for r in range(MARGIN, 0, -1):
		for shift: Vector2i in [Vector2i(-r, 0), Vector2i(r, 0), Vector2i(0, -r), Vector2i(0, r)]:
			frame.blit_rect(part, all, Vector2i.ONE * MARGIN + shift)
	frame.blit_rect(part, all, Vector2i.ONE * MARGIN)
	sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), rect.position - Vector2i.ONE * MARGIN)


# UV of a point of the picture once it is on the sheet.
static func place(uv: Vector2, box: Rect2, rect: Rect2i, sheet: Vector2i) -> Vector2:
	return (Vector2(rect.position) + (uv - box.position) / box.size * Vector2(rect.size)) / Vector2(sheet)
