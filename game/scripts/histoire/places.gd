extends RefCounted
# Every named place of the story: those the town was built with (town.gd, spots), those added here, and
# those of the Underground, which is the Salon of the arcade (its own decor, west of the island).
# A place: [where, degrees one looks at: 0 towards +z].

const Roads := preload("res://scripts/histoire/roads.gd")
const UNDER := 1.01  # the floor of the Underground
const MORE := {
	"beach_b": [Vector3(101.5, -0.32, 205.4), -100], "beach_c": [Vector3(98.4, -0.34, 206.0), 60],
	"pier_wheel_b": [Vector3(141.3, 0.42, 242.6), -60], "arcade_date_b": [Vector3(146.6, 0.17, 160.2), -90],
	"park_bench_b": [Vector3(149.15, 0.16, 108.1), -112], "flat_window": [Vector3(44.6, 0.17, 91.6), 0],
	"flat_door_b": [Vector3(48.6, 0.17, 95.2), 200], "flat_gate": [Vector3(47.0, 0.05, 129.2), 0],
	"airport_car": [Vector3(93.4, 0.07, 81.25), 90], "airport_view": [Vector3(99.6, 0.0, 84.0), -116], "airport_see": [Vector3(93.6, -0.8, 80.9), 0], "faculty_b": [Vector3(207.4, 0.14, 116.6), 60], "faculty_c": [Vector3(212.0, 0.14, 116.4), -40],
	"pier_b": [Vector3(139.2, 0.14, 188.6), 0], "pier_c": [Vector3(135.6, 0.14, 188.4), 30], "pier_d": [Vector3(141.4, 0.14, 189.6), -40],
	"dock_b": [Vector3(219.0, 0.14, 71.6), 120], "dock_c": [Vector3(225.4, 0.14, 67.6), -90], "dock_d": [Vector3(217.6, 0.14, 65.6), 90],
	"garage_b": [Vector3(262.4, 0.17, 117.0), 60], "stage_b": [Vector3(204.6, 0.96, 205.4), 180], "stage_c": [Vector3(211.4, 0.96, 205.4), 180],
	"stage_d": [Vector3(206.2, 0.96, 207.0), 180], "stage_e": [Vector3(209.8, 0.96, 207.0), 180], "stage_f": [Vector3(202.8, 0.96, 206.8), 180], "stage_g": [Vector3(213.2, 0.96, 206.8), 180],
	"crowd_a": [Vector3(206.0, 0.0, 197.2), 0], "crowd_b": [Vector3(210.4, 0.0, 196.6), 0], "crowd_c": [Vector3(203.2, 0.0, 196.0), 0], "crowd_d": [Vector3(213.2, 0.0, 197.0), 0],
	"crowd_e": [Vector3(208.4, 0.0, 194.4), 0], "crowd_f": [Vector3(200.8, 0.0, 194.4), 10], "crowd_g": [Vector3(215.6, 0.0, 194.6), -10], "crowd_h": [Vector3(205.0, 0.0, 192.6), 0],
	"stage_road": [Vector3(208.0, 0.14, 190.0), 0], "brigade_b": [Vector3(269.4, 0.14, 73.4), 120], "brigade_c": [Vector3(274.4, 0.14, 73.6), -120],
	"kiosk_b": [Vector3(138.4, 0.14, 121.6), -110], "cafe_counter": [Vector3(37.4, 0.17, 155.4), 180], "journal_b": [Vector3(161.2, 0.14, 170.0), 90], "pizza_guest": [Vector3(196.6, 0.17, 158.4), 180],
	"statue_b": [Vector3(220.4, 0.14, 124.6), 90], "station_b": [Vector3(288.6, 0.14, 121.6), 90], "pizza_door_b": [Vector3(196.6, 0.14, 169.8), -90],
	"wedding": [Vector3(140.0, 0.14, 192.0), 180], "wedding_b": [Vector3(141.6, 0.14, 192.0), -90], "wedding_she": [Vector3(140.1, 0.14, 192.0), 90], "wedding_maud": [Vector3(140.8, 0.14, 190.2), 0],
	"wedding_1": [Vector3(138.4, 0.14, 190.6), 45], "wedding_2": [Vector3(143.3, 0.14, 190.8), -45], "wedding_3": [Vector3(137.6, 0.14, 191.8), 80], "wedding_4": [Vector3(144.2, 0.14, 192.0), -90], "wedding_5": [Vector3(138.6, 0.14, 188.9), 35],
	"wedding_6": [Vector3(142.6, 0.14, 189.2), -30], "wedding_7": [Vector3(136.6, 0.14, 190.2), 65], "wedding_8": [Vector3(144.6, 0.14, 190.0), -60], "wedding_9": [Vector3(140.4, 0.14, 188.4), 0], "wedding_10": [Vector3(136.4, 0.14, 188.2), 45],
	"crate_b": [Vector3(220.0, 0.14, 64.5), 200], "station_c": [Vector3(291.0, 0.14, 118.7), 0], "casino_b": [Vector3(126.3, 0.14, 169.6), -90], "journal_c": [Vector3(164.7, 0.14, 169.6), -100],
	"pizza_side": [Vector3(194.6, 0.17, 160.2), 160], "crowd_view": [Vector3(201.4, 2.3, 188.6), 0], "stage_view": [Vector3(210.6, 3.2, 207.6), 180], "stage_me": [Vector3(206.3, 0.96, 204.1), 180], "garage_pet": [Vector3(263.3, 0.17, 114.5), 60],
	"garage_row": [Vector3(258.2, 0.25, 117.6), 180], "garage_view": [Vector3(258.2, 2.6, 116.45), 180], "garage_see": [Vector3(258.2, -0.3, 113.2), 0], "garage_r1": [Vector3(255.2, 0.17, 113.5), 20], "garage_r2": [Vector3(256.2, 0.17, 113.1), 14], "garage_r3": [Vector3(257.2, 0.17, 112.9), 7], "garage_r4": [Vector3(258.2, 0.17, 112.9), 0],
	"garage_r5": [Vector3(259.2, 0.17, 112.9), -7], "garage_r6": [Vector3(260.2, 0.17, 113.1), -14], "garage_r7": [Vector3(261.2, 0.17, 113.5), -20],
	"crate_c": [Vector3(217.6, 0.14, 63.6), 70], "caisse": [Vector3(219.28, 0.14, 62.47), 20], "crate_box": [Vector3(219.0, 0.14, 61.72), 20], "caisse_view": [Vector3(218.75, 0.1, 66.9), 170], "caisse_see": [Vector3(219.5, 0.25, 62.8), 0],
	"pizza_door_c": [Vector3(192.3, 0.14, 169.9), 90], "hug_a": [Vector3(196.3, 0.14, 169.26), 0], "hug_b": [Vector3(196.3, 0.14, 169.84), 180], "hug_view": [Vector3(192.7, 0.0, 170.3), 90], "hug_near": [Vector3(193.6, 0.0, 170.7), 90], "hug_see": [Vector3(196.3, -0.1, 169.55), 0],
	"bougies_1": [Vector3(190.4, 0.94, 158.4), 0], "bougies_2": [Vector3(190.4, 0.94, 161.6), 10], "bougies_3": [Vector3(190.4, 0.94, 164.8), -10], "bougies_4": [Vector3(198.8, 0.94, 159.2), 5],
	"bougies_5": [Vector3(198.8, 0.94, 163.6), -5], "bougies_6": [Vector3(202.5, 0.94, 159.2), 0], "bougies_7": [Vector3(191.8, 1.28, 155.4), 0], "bougies_8": [Vector3(195.6, 1.28, 155.4), 0], "noel_a": [Vector3(220.9, 0.14, 61.0), 0], "noel_b": [Vector3(218.5, 0.14, 60.9), 25], "noel_c": [Vector3(220.3, 0.14, 61.9), -30], "noel_d": [Vector3(217.4, 0.14, 62.2), 60], "noel_e": [Vector3(218.0, 0.14, 61.5), 10],
	"noel_view": [Vector3(222.4, 0.0, 67.0), 180], "noel_see": [Vector3(219.2, -0.3, 61.8), 0], "noel_renne": [Vector3(230.75, 0.05, 74.8), 90], "noel_traineau": [Vector3(233.3, 0.05, 74.8), 90], "noel_street": [Vector3(227.5, -0.1, 78.0), 0], "noel_sleigh": [Vector3(232.0, -0.2, 74.6), 0],
	"pizza_padoru": [Vector3(201.2, 0.17, 163.0), -120], "pizza_tree": [Vector3(202.6, 0.17, 165.4), 0], "pizza_gift": [Vector3(201.6, 0.17, 165.2), 20], "pizza_gift_b": [Vector3(202.4, 0.17, 164.3), -35], "pizza_feast": [Vector3(194.4, 0.17, 163.2), 180], "pizza_view": [Vector3(186.6, 0.7, 164.4), 90], "pizza_see": [Vector3(199.0, -0.5, 163.4), 0],
	"neo_front": [Vector3(37.4, 0.14, 185.4), 0], "neo": [Vector3(37.4, 0.14, 187.4), 180], "neo_b": [Vector3(37.4, 0.14, 188.3), 180], "cafe_b": [Vector3(39.0, 0.17, 155.4), -120], "cafe_barista": [Vector3(36.0, 0.17, 152.4), 0], "cafe_view": [Vector3(34.2, 0.1, 157.4), 180], "cafe_see": [Vector3(38.0, -0.3, 152.6), 0],
	"peche_b": [Vector3(133.7, 0.42, 226.0), -90], "clinique_b": [Vector3(239.5, 0.14, 152.6), 0], "clinique_c": [Vector3(239.8, 0.14, 155.3), -90], "neo_view": [Vector3(33.6, 0.14, 182.4), 0], "clinique_view": [Vector3(245.4, 0.0, 154.2), -90],
	"alley_b": [Vector3(207.6, 0.14, 146.6), 60], "warehouse_in": [Vector3(232.0, 0.14, 72.6), 180], "bridge_view": [Vector3(20.0, 0.14, 133.0), -90],
	"u_start": [Vector3(-56.25, UNDER, 42.6), 180], "u_lift": [Vector3(-56.25, UNDER, 44.2), 0],
	"u_bar": [Vector3(-59.9, UNDER, 34.2), 90], "u_maud": [Vector3(-55.6, UNDER, 38.0), -120], "u_stage": [Vector3(-61.4, UNDER, 28.6), 75], "u_bass": [Vector3(-62.6, UNDER, 26.6), 80],
	"u_dance": [Vector3(-57.8, UNDER, 28.9), -90], "u_table": [Vector3(-59.7, UNDER, 24.8), -100], "u_curtain": [Vector3(-62.4, UNDER, 22.2), 60], "u_door": [Vector3(-58.5, UNDER, 43.1), 120], "u_coats": [Vector3(-60.7, UNDER, 43.5), 110],
	"u_floor": [Vector3(-55.6, UNDER, 28.0), -90], "u_floor_b": [Vector3(-57.0, UNDER, 27.4), 90], "u_talk": [Vector3(-55.6, UNDER, 26.6), 150],
	"u_view": [Vector3(-54.9, 2.35, 42.4), 200],
	"u_serve": [Vector3(-60.6, UNDER, 36.4), 90], "u_mix": [Vector3(-62.4, UNDER, 36.2), -90],
	"u_seat1": [Vector3(-57.5, UNDER, 34.3), -90], "u_seat2": [Vector3(-57.5, UNDER, 36.3), -90], "u_seat3": [Vector3(-57.5, UNDER, 38.3), -90],
	"u_seat4": [Vector3(-60.7, UNDER, 30.3), 0], "u_seat5": [Vector3(-61.2, UNDER, 41.9), 180],
}

static var _town := {}  # the spots of the town
static var _homes: Array = []  # [pavement, degrees, floors] of every house
static var _here := {}  # places made for the moment (put)


# Besides those names: "home:12", the door of a house, and "beach~3~14", the third of the scattered points within 14 m of one.
static func setup(spots: Dictionary, homes: Array = []) -> void:
	_town = spots
	_homes = homes


# A place that exists for a while: where someone happens to stand.
static func put(name: String, where: Vector3, radians: float) -> void:
	_here[name] = [where, rad_to_deg(radians)]


static func has(name: String) -> bool:
	if name.begins_with("home:"):
		return not _homes.is_empty()
	return _here.has(name) or MORE.has(name) or _town.has(name) or name.contains("~") and has(name.get_slice("~", 0))


static func at(name: String) -> Vector3:
	if name.begins_with("home:"):
		if _homes.is_empty():
			return Vector3.INF
		var door: Vector3 = _homes[int(name.trim_prefix("home:")) % _homes.size()][0]
		var by := Roads.near_free(Roads.flat(door), 6)  # a hedge stands before one of them
		var gap := Vector2(by.x + 0.5 - door.x, by.y + 0.5 - door.z).length()
		return Vector3(by.x + 0.5, door.y, by.y + 0.5) if by != Roads.NONE and gap > 1.6 else door
	if name.contains("~"):
		var middle := at(name.get_slice("~", 0))
		if middle == Vector3.INF:
			return middle
		var k := int(name.get_slice("~", 1))
		var out := middle + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * float(name.get_slice("~", 2)) * sqrt(fmod(0.2 + k * 0.618, 1.0))
		var flat := Vector2(out.x, out.z)
		var free := Roads.near_free(flat, 9)
		return out if Roads.can_stand(flat) or free == Roads.NONE else Vector3(free.x + 0.5, middle.y, free.y + 0.5)
	return _here[name][0] if _here.has(name) else MORE[name][0] if MORE.has(name) else _town[name][0] if _town.has(name) else Vector3.INF


# In radians.
static func facing(name: String) -> float:
	if name.begins_with("home:"):
		return deg_to_rad(_homes[int(name.trim_prefix("home:")) % _homes.size()][1]) if not _homes.is_empty() else 0.0
	return deg_to_rad(_here[name][1] if _here.has(name) else MORE[name][1] if MORE.has(name) else _town[name][1] if _town.has(name) else 0.0)


# "ville", "underground", "bureau", or one of the four places to burgle: "c1" to "c4".
static func land(name: String) -> String:
	if name.begins_with("u_"):
		return "underground"
	if name.begins_with("bureau"):
		return "bureau"
	return name.substr(0, 2) if name.length() > 3 and name[0] == "c" and name[1] in "1234" and name[2] == "_" else "ville"


# Every place of the town's file inside "bureau", or one of the four one burgles; not the cameras.
static func inside(where: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in _town:
		if land(name) == where and not name.contains("camera"):
			out.append(name)
	return out


# Every spot whose name is this followed by a number, in order: c1_butin1, c1_butin2...
static func numbered(name: String) -> Array[String]:
	var out: Array[String] = []
	var k := 1
	while has(name + str(k)):
		out.append(name + str(k))
		k += 1
	return out
