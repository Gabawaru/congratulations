extends Control
# Spawn menu (Q): one button per sandbox catalog entry, in "Objets" / "Personnages" / "Scènes" / "Maps" tabs.
# Entries whose glb is missing stay visible but disabled. Emits spawn_requested(id).

signal spawn_requested(id: String)

const TABS := {"prop": "Objets", "character": "Personnages", "scene": "Scènes", "map": "Maps"}

var catalog: Node  # defaults to the Catalog autoload; tests inject their own


func _ready() -> void:
	if catalog == null:
		catalog = get_node("/root/Catalog")
	var half := Vector2(360, 230)  # centred with explicit half-size offsets
	anchor_left = 0.5; anchor_right = 0.5; anchor_top = 0.5; anchor_bottom = 0.5
	offset_left = -half.x; offset_right = half.x; offset_top = -half.y; offset_bottom = half.y
	visible = false
	build()


func build() -> void:
	for child in get_children():
		child.free()
	var tabs := TabContainer.new()
	tabs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tabs)
	var grids := {}
	for kind in TABS:
		var scroll := ScrollContainer.new()
		scroll.name = TABS[kind]
		var grid := GridContainer.new()
		grid.columns = 4
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(grid)
		tabs.add_child(scroll)
		grids[kind] = grid
	for entry in catalog.sandbox_entries():
		var b := Button.new()
		b.text = entry["name"]
		b.custom_minimum_size = Vector2(160, 64)
		b.set_meta("catalog_id", entry["id"])
		if catalog.is_available(entry["id"]):
			b.pressed.connect(func(): spawn_requested.emit(entry["id"]))
		else:
			b.disabled = true
			b.tooltip_text = "fichier introuvable : %s" % entry.get("glb")
		grids.get(entry["kind"], grids["prop"]).add_child(b)


func toggle() -> void:
	visible = not visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
