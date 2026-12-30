extends Node3D

const DECK_TOP := 8.0

var _origin := Vector3.ZERO
var _radar_pivot: Node3D


func _ready() -> void:
	_origin = global_position
	var hull_mat := _steel_material(Color(0.20, 0.24, 0.27), 1.0, 1.0)
	var island_mat := _steel_material(Color(0.29, 0.32, 0.35), 0.55, 0.8)
	var island_light_mat := _steel_material(Color(0.37, 0.41, 0.44), 0.45, 0.8)
	var funnel_mat := _steel_material(Color(0.18, 0.21, 0.23), 0.8, 0.9)
	var deck_mat := _deck_material()
	var gallery_mat := _plain(Color(0.115, 0.13, 0.14), 0.2, 0.85)
	var glass_mat := _glass_material()
	var metal_mat := _plain(Color(0.42, 0.45, 0.47), 0.85, 0.32)
	var dark_mat := _plain(Color(0.085, 0.095, 0.105), 0.7, 0.42)
	var mast_mat := _plain(Color(0.52, 0.56, 0.58), 0.55, 0.42)
	var white_paint := _paint_material(Color(0.86, 0.86, 0.80), 0.8)
	var cream_paint := _paint_material(Color(0.85, 0.80, 0.58), 1.0)
	var yellow_paint := _paint_material(Color(0.85, 0.66, 0.16), 0.85)
	var red_light := _plain(Color(1.0, 0.16, 0.10), 0.0, 0.3, Color(1.0, 0.12, 0.06), 3.0)
	var green_light := _plain(Color(0.14, 0.95, 0.40), 0.0, 0.3, Color(0.10, 0.9, 0.32), 3.0)
	var white_light := _plain(Color(0.95, 0.97, 1.0), 0.0, 0.3, Color(0.88, 0.94, 1.0), 2.6)
	var radome_mat := _plain(Color(0.70, 0.73, 0.74), 0.1, 0.55)

	# --- Hull and flight deck (dimensions match the flight and landing logic) ---
	_add_box(self, "Hull", Vector3(26.0, 7.0, 148.0), Vector3(0.0, 3.5, 0.0), hull_mat)
	_add_box(self, "FlightDeck", Vector3(36.0, 1.2, 176.0), Vector3(0.0, 7.4, 0.0), deck_mat)

	# Deck markings (worn paint with chipped edges).
	_add_box(self, "PortDeckEdge", Vector3(0.28, 0.07, 166.0), Vector3(-17.25, DECK_TOP + 0.04, 0.0), cream_paint)
	_add_box(self, "StarboardDeckEdge", Vector3(0.28, 0.07, 166.0), Vector3(17.25, DECK_TOP + 0.04, 0.0), cream_paint)
	_add_box(self, "IslandTaxiLine", Vector3(0.24, 0.06, 42.0), Vector3(6.25, DECK_TOP + 0.04, 24.0), yellow_paint)

	for index in 12:
		var dash_z := -73.0 + index * 7.2
		_add_box(self, "RunwayDash", Vector3(0.38, 0.08, 3.8), Vector3(0.0, DECK_TOP + 0.055, dash_z), white_paint)

	for index in 5:
		var bar_z := -63.0 + index * 5.0
		_add_box(self, "LandingAimBar", Vector3(7.5, 0.08, 0.65), Vector3(0.0, DECK_TOP + 0.06, bar_z), white_paint)

	# Catapult tracks: dark recessed channel with steel rails and flanking stripes.
	for side in [-1.0, 1.0]:
		var track_x: float = side * 2.2
		_add_box(self, "CatapultChannel", Vector3(0.62, 0.03, 92.0), Vector3(track_x, DECK_TOP + 0.015, -31.0), dark_mat)
		_add_box(self, "CatapultRailPort", Vector3(0.075, 0.055, 92.0), Vector3(track_x - 0.30, DECK_TOP + 0.045, -31.0), metal_mat)
		_add_box(self, "CatapultRailStbd", Vector3(0.075, 0.055, 92.0), Vector3(track_x + 0.30, DECK_TOP + 0.045, -31.0), metal_mat)
		_add_box(self, "CatapultShuttle", Vector3(0.52, 0.16, 0.9), Vector3(track_x, DECK_TOP + 0.11, -73.5), metal_mat)
		_add_box(self, "CatapultHoldback", Vector3(0.36, 0.10, 0.5), Vector3(track_x, DECK_TOP + 0.08, -77.6), dark_mat)
		for edge in [-1.0, 1.0]:
			_add_box(self, "CatapultStripe", Vector3(0.10, 0.055, 88.0), Vector3(track_x + edge * 0.72, DECK_TOP + 0.042, -31.0), white_paint)

	# Arresting wires: steel cables on deck sheaves.
	var wire_mat := _plain(Color(0.48, 0.51, 0.53), 0.9, 0.28)
	for index in 5:
		var wire_z := -32.0 + index * 9.0
		_add_cyl(self, "ArrestingWire", Vector3(0.0, DECK_TOP + 0.20, wire_z), 0.055, 29.0, wire_mat, Vector3(0.0, 0.0, 90.0), -1.0, 8)
		for support_x in [-13.2, -4.4, 4.4, 13.2]:
			_add_box(self, "WireSheave", Vector3(0.42, 0.26, 0.5), Vector3(support_x, DECK_TOP + 0.13, wire_z), dark_mat)

	# --- Island superstructure ---
	_add_box(self, "IslandBase", Vector3(11.0, 5.2, 33.0), Vector3(13.5, 10.6, 29.0), island_mat)

	# Gallery deck with guard rails.
	_add_box(self, "IslandGallery", Vector3(12.6, 0.35, 35.6), Vector3(13.2, 13.375, 29.0), gallery_mat)
	var gallery_top := 13.55
	_add_railing(self, "GalleryRailPort", Vector3(7.05, gallery_top, 11.5), Vector3(7.05, gallery_top, 46.5), 1.05, 2.6, metal_mat)
	_add_railing(self, "GalleryRailAft", Vector3(7.05, gallery_top, 46.6), Vector3(19.35, gallery_top, 46.6), 1.05, 2.6, metal_mat)
	_add_railing(self, "GalleryRailFront", Vector3(7.05, gallery_top, 11.4), Vector3(19.35, gallery_top, 11.4), 1.05, 2.9, metal_mat)

	# Port-side scuttles, watertight door and access ladder on the island base.
	for z in [15.5, 18.8, 22.1, 25.4, 28.7]:
		_add_box(self, "IslandScuttleFrame", Vector3(0.06, 0.86, 1.26), Vector3(7.98, 11.6, z), island_light_mat)
		_add_box(self, "IslandScuttleGlass", Vector3(0.06, 0.68, 1.08), Vector3(7.94, 11.6, z), glass_mat)
	_add_box(self, "IslandDoorFrame", Vector3(0.07, 2.25, 1.15), Vector3(7.99, 9.16, 33.0), island_light_mat)
	_add_box(self, "IslandWatertightDoor", Vector3(0.10, 2.05, 0.95), Vector3(7.97, 9.08, 33.0), dark_mat)
	_add_beam(self, "IslandLadderRailA", Vector3(7.86, 8.05, 35.4), Vector3(7.86, 13.45, 35.4), 0.035, metal_mat, 4)
	_add_beam(self, "IslandLadderRailB", Vector3(7.86, 8.05, 36.1), Vector3(7.86, 13.45, 36.1), 0.035, metal_mat, 4)
	for rung in 10:
		var rung_y := 8.35 + rung * 0.52
		_add_beam(self, "IslandLadderRung", Vector3(7.86, rung_y, 35.4), Vector3(7.86, rung_y, 36.1), 0.028, metal_mat, 4)

	# Aft face scuttles and door (facing the parked jet and chase camera).
	for wx in [11.3, 15.7]:
		_add_box(self, "IslandAftWindowFrame", Vector3(1.5, 0.9, 0.06), Vector3(wx, 11.6, 45.52), island_light_mat)
		_add_box(self, "IslandAftWindowGlass", Vector3(1.32, 0.72, 0.06), Vector3(wx, 11.6, 45.56), glass_mat)
	_add_box(self, "IslandAftDoor", Vector3(0.95, 2.05, 0.10), Vector3(13.5, 9.08, 45.53), dark_mat)

	var number := Label3D.new()
	number.name = "HullNumber"
	number.text = "10"
	number.font_size = 128
	number.pixel_size = 0.026
	number.modulate = Color(0.86, 0.86, 0.80)
	number.outline_size = 0
	number.shaded = true
	number.double_sided = false
	number.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	number.position = Vector3(7.93, 11.15, 39.8)
	number.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	add_child(number)

	# Bridge block with wraparound window bands, mullions and visors.
	_add_box(self, "IslandBridge", Vector3(9.0, 3.7, 20.0), Vector3(13.6, 15.4, 25.0), island_mat)
	_add_box(self, "BridgeWindowPort", Vector3(0.10, 1.15, 17.6), Vector3(9.05, 16.05, 25.0), glass_mat)
	for i in 7:
		_add_box(self, "BridgeMullionPort", Vector3(0.14, 1.25, 0.26), Vector3(8.99, 16.05, 25.0 + (float(i) - 3.0) * 2.9), island_light_mat)
	_add_box(self, "BridgeVisorPort", Vector3(0.62, 0.14, 18.4), Vector3(8.80, 16.82, 25.0), island_light_mat)
	_add_box(self, "BridgeSillPort", Vector3(0.44, 0.12, 18.4), Vector3(8.88, 15.38, 25.0), island_mat)

	_add_box(self, "BridgeWindowStbd", Vector3(0.10, 1.15, 17.6), Vector3(18.15, 16.05, 25.0), glass_mat)
	for i in 7:
		_add_box(self, "BridgeMullionStbd", Vector3(0.14, 1.25, 0.26), Vector3(18.21, 16.05, 25.0 + (float(i) - 3.0) * 2.9), island_light_mat)
	_add_box(self, "BridgeVisorStbd", Vector3(0.62, 0.14, 18.4), Vector3(18.40, 16.82, 25.0), island_light_mat)
	_add_box(self, "BridgeSillStbd", Vector3(0.44, 0.12, 18.4), Vector3(18.32, 15.38, 25.0), island_mat)

	_add_box(self, "BridgeWindowAft", Vector3(7.8, 1.15, 0.10), Vector3(13.6, 16.05, 35.05), glass_mat)
	for i in 5:
		_add_box(self, "BridgeMullionAft", Vector3(0.24, 1.25, 0.14), Vector3(13.6 + (float(i) - 2.0) * 1.95, 16.05, 35.08), island_light_mat)
	_add_box(self, "BridgeVisorAft", Vector3(8.2, 0.14, 0.62), Vector3(13.6, 16.82, 35.33), island_light_mat)
	_add_box(self, "BridgeSillAft", Vector3(8.2, 0.12, 0.44), Vector3(13.6, 15.38, 35.24), island_mat)

	_add_box(self, "BridgeWindowFront", Vector3(7.8, 1.15, 0.10), Vector3(13.6, 16.05, 14.95), glass_mat)
	for i in 5:
		_add_box(self, "BridgeMullionFront", Vector3(0.24, 1.25, 0.14), Vector3(13.6 + (float(i) - 2.0) * 1.95, 16.05, 14.92), island_light_mat)
	_add_box(self, "BridgeVisorFront", Vector3(8.2, 0.14, 0.62), Vector3(13.6, 16.82, 14.67), island_light_mat)
	_add_box(self, "BridgeSillFront", Vector3(8.2, 0.12, 0.44), Vector3(13.6, 15.38, 14.76), island_mat)

	# Bridge wings with guard rails and navigation lights.
	for side in [-1.0, 1.0]:
		var wing_x: float = 13.6 + side * 5.22
		_add_box(self, "BridgeWing", Vector3(2.3, 0.25, 4.0), Vector3(wing_x, 14.45, 20.0), island_mat)
		_add_box(self, "BridgeWingSponson", Vector3(1.2, 0.8, 2.6), Vector3(13.6 + side * 4.9, 13.95, 20.0), island_mat)
		var outer_x: float = wing_x + side * 1.03
		_add_railing(self, "BridgeWingRailOuter", Vector3(outer_x, 14.575, 18.2), Vector3(outer_x, 14.575, 21.8), 1.0, 1.8, metal_mat)
		_add_railing(self, "BridgeWingRailFront", Vector3(13.6 + side * 4.15, 14.575, 18.15), Vector3(outer_x, 14.575, 18.15), 1.0, 1.8, metal_mat)
		_add_railing(self, "BridgeWingRailAft", Vector3(13.6 + side * 4.15, 14.575, 21.85), Vector3(outer_x, 14.575, 21.85), 1.0, 1.8, metal_mat)
		_add_sphere(self, "BridgeWingNavLight", Vector3(outer_x, 15.05, 18.35), 0.17, red_light if side < 0.0 else green_light, Vector3.ONE, 8)

	# Upper bridge / flag bridge with window bands.
	_add_box(self, "IslandUpper", Vector3(6.4, 2.7, 11.0), Vector3(13.9, 18.6, 23.0), island_mat)
	_add_box(self, "IslandRoof", Vector3(7.0, 0.28, 11.6), Vector3(13.9, 20.09, 23.0), island_light_mat)

	_add_box(self, "UpperWindowPort", Vector3(0.10, 0.95, 9.0), Vector3(10.65, 18.95, 23.0), glass_mat)
	for i in 4:
		_add_box(self, "UpperMullionPort", Vector3(0.14, 1.05, 0.22), Vector3(10.63, 18.95, 23.0 + (float(i) - 1.5) * 2.2), island_light_mat)
	_add_box(self, "UpperVisorPort", Vector3(0.55, 0.12, 9.4), Vector3(10.40, 19.62, 23.0), island_light_mat)
	_add_box(self, "UpperSillPort", Vector3(0.36, 0.10, 9.4), Vector3(10.50, 18.40, 23.0), island_mat)

	_add_box(self, "UpperWindowStbd", Vector3(0.10, 0.95, 9.0), Vector3(17.15, 18.95, 23.0), glass_mat)
	for i in 4:
		_add_box(self, "UpperMullionStbd", Vector3(0.14, 1.05, 0.22), Vector3(17.17, 18.95, 23.0 + (float(i) - 1.5) * 2.2), island_light_mat)
	_add_box(self, "UpperVisorStbd", Vector3(0.55, 0.12, 9.4), Vector3(17.40, 19.62, 23.0), island_light_mat)
	_add_box(self, "UpperSillStbd", Vector3(0.36, 0.10, 9.4), Vector3(17.30, 18.40, 23.0), island_mat)

	_add_box(self, "UpperWindowAft", Vector3(5.4, 0.95, 0.10), Vector3(13.9, 18.95, 28.55), glass_mat)
	for i in 2:
		_add_box(self, "UpperMullionAft", Vector3(0.22, 1.05, 0.14), Vector3(13.9 + (float(i) - 0.5) * 2.2, 18.95, 28.58), island_light_mat)
	_add_box(self, "UpperVisorAft", Vector3(5.8, 0.12, 0.55), Vector3(13.9, 19.62, 28.84), island_light_mat)
	_add_box(self, "UpperSillAft", Vector3(5.8, 0.10, 0.36), Vector3(13.9, 18.40, 28.72), island_mat)

	_add_box(self, "UpperWindowFront", Vector3(5.4, 0.95, 0.10), Vector3(13.9, 18.95, 17.45), glass_mat)
	for i in 2:
		_add_box(self, "UpperMullionFront", Vector3(0.22, 1.05, 0.14), Vector3(13.9 + (float(i) - 0.5) * 2.2, 18.95, 17.42), island_light_mat)
	_add_box(self, "UpperVisorFront", Vector3(5.8, 0.12, 0.55), Vector3(13.9, 19.62, 17.16), island_light_mat)
	_add_box(self, "UpperSillFront", Vector3(5.8, 0.10, 0.36), Vector3(13.9, 18.40, 17.28), island_mat)

	# Roof equipment: radome, fixed search radar dish, ESM mast.
	_add_cyl(self, "RadomePedestal", Vector3(16.1, 20.60, 26.3), 0.45, 0.75, mast_mat, Vector3.ZERO, -1.0, 10)
	_add_sphere(self, "Radome", Vector3(16.1, 21.05, 26.3), 0.78, radome_mat, Vector3(1.0, 0.82, 1.0), 14)
	_add_cyl(self, "SearchRadarPedestal", Vector3(11.9, 20.80, 19.2), 0.24, 1.15, mast_mat, Vector3.ZERO, -1.0, 8)
	_add_cyl(self, "SearchRadarDish", Vector3(11.9, 21.72, 19.1), 1.0, 0.42, mast_mat, Vector3(-64.0, 20.0, 0.0), 0.30, 16)
	_add_cyl(self, "SearchRadarFeed", Vector3(11.9, 22.15, 18.78), 0.05, 0.95, dark_mat, Vector3(-64.0, 20.0, 0.0), -1.0, 6)
	_add_cyl(self, "EsmMast", Vector3(16.5, 20.95, 19.8), 0.09, 1.6, mast_mat, Vector3.ZERO, 0.05, 6)

	# Funnel casing with dark cap and exhaust uptakes.
	_add_box(self, "IslandFunnel", Vector3(2.7, 5.7, 5.0), Vector3(14.3, 16.4, 37.6), funnel_mat)
	_add_box(self, "FunnelCap", Vector3(2.82, 1.35, 5.12), Vector3(14.3, 19.92, 37.6), dark_mat)
	_add_cyl(self, "FunnelExhaustA", Vector3(13.5, 21.15, 36.7), 0.44, 1.3, dark_mat, Vector3.ZERO, -1.0, 12)
	_add_cyl(self, "FunnelExhaustB", Vector3(15.1, 21.15, 38.4), 0.44, 1.3, dark_mat, Vector3.ZERO, -1.0, 12)

	# Main mast with yardarms, stays, whip antennas and rotating radar.
	_add_box(self, "MastBaseHouse", Vector3(1.9, 1.25, 2.5), Vector3(13.9, 20.85, 21.5), island_light_mat)
	_add_cyl(self, "MastColumn", Vector3(13.9, 25.55, 21.5), 0.34, 8.2, mast_mat, Vector3.ZERO, 0.16, 10)
	_add_beam(self, "MastYardArmLower", Vector3(11.1, 24.8, 21.5), Vector3(16.7, 24.8, 21.5), 0.09, mast_mat)
	_add_beam(self, "MastYardArmUpper", Vector3(12.0, 26.9, 21.5), Vector3(15.8, 26.9, 21.5), 0.07, mast_mat)
	_add_beam(self, "MastBraceA", Vector3(11.5, 24.75, 21.5), Vector3(13.75, 22.4, 21.5), 0.04, mast_mat)
	_add_beam(self, "MastBraceB", Vector3(16.3, 24.75, 21.5), Vector3(14.05, 22.4, 21.5), 0.04, mast_mat)
	_add_beam(self, "MastStayA", Vector3(13.9, 28.9, 21.5), Vector3(11.0, 20.25, 18.0), 0.025, dark_mat, 4)
	_add_beam(self, "MastStayB", Vector3(13.9, 28.9, 21.5), Vector3(16.8, 20.25, 28.0), 0.025, dark_mat, 4)
	_add_beam(self, "MastStayC", Vector3(13.9, 28.9, 21.5), Vector3(11.0, 20.25, 28.0), 0.025, dark_mat, 4)
	_add_beam(self, "MastStayD", Vector3(13.9, 28.9, 21.5), Vector3(16.8, 20.25, 18.0), 0.025, dark_mat, 4)
	_add_beam(self, "WhipAntennaPort", Vector3(11.1, 24.8, 21.5), Vector3(10.6, 28.6, 21.9), 0.04, dark_mat, 4)
	_add_beam(self, "WhipAntennaStbd", Vector3(16.7, 24.8, 21.5), Vector3(17.2, 28.4, 21.1), 0.04, dark_mat, 4)
	_add_beam(self, "WhipAntennaTop", Vector3(13.9, 29.6, 21.5), Vector3(13.9, 33.2, 21.9), 0.035, dark_mat, 4)
	_add_sphere(self, "MastTopLight", Vector3(13.9, 29.85, 21.5), 0.16, white_light, Vector3.ONE, 8)

	_add_beam(self, "RadarSupportArm", Vector3(13.9, 25.4, 21.5), Vector3(13.9, 25.4, 23.3), 0.07, mast_mat)
	_radar_pivot = Node3D.new()
	_radar_pivot.name = "RadarPivot"
	_radar_pivot.position = Vector3(13.9, 25.75, 23.3)
	add_child(_radar_pivot)
	_add_cyl(_radar_pivot, "RadarPedestal", Vector3(0.0, -0.25, 0.0), 0.16, 0.5, mast_mat, Vector3.ZERO, -1.0, 8)
	_add_box(_radar_pivot, "RadarArray", Vector3(4.2, 0.36, 0.30), Vector3(0.0, 0.15, 0.0), mast_mat, Vector3(-8.0, 0.0, 0.0))
	_add_box(_radar_pivot, "RadarReflector", Vector3(4.0, 0.95, 0.10), Vector3(0.0, -0.20, 0.22), island_light_mat)
	_add_box(_radar_pivot, "RadarFeed", Vector3(4.1, 0.10, 0.85), Vector3(0.0, 0.32, 0.10), metal_mat)

	# Aft pole mast.
	_add_cyl(self, "AftMastPole", Vector3(10.9, 17.6, 43.3), 0.11, 8.1, mast_mat, Vector3.ZERO, 0.06, 8)
	_add_beam(self, "AftMastYard", Vector3(9.6, 19.6, 43.3), Vector3(12.2, 19.6, 43.3), 0.06, mast_mat)
	_add_beam(self, "AftMastWhip", Vector3(10.9, 21.6, 43.3), Vector3(10.8, 25.0, 43.6), 0.035, dark_mat, 4)
	_add_sphere(self, "AftMastLight", Vector3(10.9, 21.75, 43.3), 0.13, white_light, Vector3.ONE, 8)


func _process(delta: float) -> void:
	if _radar_pivot != null:
		_radar_pivot.rotate_y(delta * 1.1)


func _steel_material(paint: Color, rust_strength: float, seam_scale: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;

uniform vec3 paint_color : source_color = vec3(0.30, 0.34, 0.37);
uniform vec3 origin = vec3(0.0);
uniform float rust_strength = 1.0;
uniform float seam_scale = 1.0;

varying vec3 local_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y);
}

void vertex() {
	local_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = local_pos;
	vec3 n = normalize(world_normal);
	float horizontal = smoothstep(0.55, 0.8, abs(n.y));
	float along = abs(n.x) > abs(n.z) ? p.z : p.x;
	float height = p.y;

	float patina = noise2(vec2(along * 0.26, height * 0.42)) * 0.6
		+ noise2(vec2(along * 0.85 + 5.0, height * 1.2)) * 0.4;
	vec3 albedo = paint_color * (0.80 + patina * 0.32);

	// Welded plate seams and rivet rows.
	float plate_w = 3.4 * seam_scale;
	float plate_h = 1.9 * seam_scale;
	float seam_a = 1.0 - smoothstep(0.0, 0.035, abs(fract(along / plate_w + 0.5) - 0.5) * plate_w);
	float seam_h = 1.0 - smoothstep(0.0, 0.035, abs(fract(height / plate_h + 0.5) - 0.5) * plate_h);
	float vertical_mask = 1.0 - horizontal * 0.88;
	float seams = max(seam_a * 0.85, seam_h * 0.65) * vertical_mask;
	float rivet_a = abs(fract(along / (plate_w * 0.25) + 0.5) - 0.5) * (plate_w * 0.25);
	float rivet_h = abs(fract(height / plate_h + 0.5) - 0.5) * plate_h - 0.09;
	float rivet = (1.0 - smoothstep(0.03, 0.06, length(vec2(rivet_a, rivet_h)))) * vertical_mask;
	albedo *= 1.0 - seams * 0.32 - rivet * 0.22;

	// Salt streaks bleeding down from upper decks.
	float salt_n = noise2(vec2(along * 1.5 + 9.0, height * 0.09));
	float salt = smoothstep(0.56, 0.84, salt_n) * (1.0 - horizontal * 0.8)
		* smoothstep(3.0, 9.0, height) * (1.0 - smoothstep(17.0, 27.0, height));
	albedo = mix(albedo, vec3(0.62, 0.66, 0.68), salt * 0.22 * rust_strength);

	// Muted rust: waterline band plus patchy streaks bleeding upward.
	float wet_band = 1.0 - smoothstep(0.6, 2.6, height);
	float streak = noise2(vec2(along * 1.7, height * 0.22)) * 0.6
		+ noise2(vec2(along * 4.6 + 2.0, height * 0.5)) * 0.4;
	float patch_mask = smoothstep(0.34, 0.68, noise2(vec2(along * 0.4, 5.0)));
	float streak_up = smoothstep(0.60, 0.86, streak) * (1.0 - smoothstep(0.8, 6.2, height)) * patch_mask;
	float rust = clamp(wet_band * (0.28 + 0.72 * streak) * 0.68 + streak_up * 0.50, 0.0, 1.0);
	rust = clamp(rust * rust_strength * 0.72, 0.0, 1.0) * (1.0 - horizontal * 0.6);
	vec3 rust_col = mix(vec3(0.165, 0.075, 0.038), vec3(0.27, 0.125, 0.06),
		noise2(vec2(along * 5.0, height * 1.8)));
	albedo = mix(albedo, rust_col, rust);

	// Grime runs under gallery overhangs and deck edges.
	float grime = smoothstep(0.52, 0.84, noise2(vec2(along * 3.2 + 2.0, height * 0.22))) * (1.0 - horizontal) * 0.18;
	albedo *= 1.0 - grime;

	ALBEDO = albedo;
	METALLIC = 0.12 * (1.0 - rust);
	ROUGHNESS = clamp(0.66 + patina * 0.20 + rust * 0.16 - salt * 0.05, 0.40, 0.95);
	SPECULAR = 0.38;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("paint_color", paint)
	material.set_shader_parameter("origin", _origin)
	material.set_shader_parameter("rust_strength", rust_strength)
	material.set_shader_parameter("seam_scale", seam_scale)
	return material


func _deck_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 deck_color : source_color = vec3(0.105, 0.125, 0.145);
uniform vec3 grain_color : source_color = vec3(0.25, 0.275, 0.30);
uniform vec3 rubber_color : source_color = vec3(0.032, 0.033, 0.035);
uniform vec3 oil_color : source_color = vec3(0.035, 0.033, 0.031);

varying vec3 local_pos;
varying vec3 local_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y);
}

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 n = normalize(local_normal);
	float top = step(0.5, n.y);
	vec2 p = local_pos.xz;

	// Abrasive non-skid grain.
	float grain = noise2(p * 34.0) * 0.55 + noise2(p * 95.0 + 4.0) * 0.45;
	float coarse = noise2(p * 0.55);
	vec3 albedo = deck_color * (0.80 + coarse * 0.24 + grain * 0.26);
	float speck = smoothstep(0.80, 0.94, noise2(p * 140.0 + 17.0));
	albedo = mix(albedo, grain_color, speck * 0.28);

	// Deck plate seams.
	float seam_z = 1.0 - smoothstep(0.0, 0.055, abs(fract(local_pos.z / 11.0 + 0.5) - 0.5) * 11.0);
	float seam_x = 1.0 - smoothstep(0.0, 0.055, abs(fract(local_pos.x / 6.0 + 0.5) - 0.5) * 6.0);
	float seam = max(seam_z * 0.85, seam_x * 0.55);
	albedo *= 1.0 - seam * 0.30;
	float seam_rough = seam;

	// Recessed tie-down points on a 2.4 m grid.
	vec2 tie_cell = fract(p / 2.4 + 0.5) - 0.5;
	float tie_d = length(tie_cell * 2.4);
	float tie_disc = 1.0 - smoothstep(0.055, 0.095, tie_d);
	float tie_ring = (1.0 - smoothstep(0.085, 0.115, tie_d)) * (1.0 - tie_disc);
	albedo = mix(albedo, vec3(0.055, 0.06, 0.065), tie_disc * 0.65 + tie_ring * 0.30);

	// Tyre marks: arrested landings from the stern, catapult launches, brake skid arc.
	float wobble = sin(local_pos.z * 0.09) * 0.28 + sin(local_pos.z * 0.031 + 1.7) * 0.35;
	float track_x = abs(abs(local_pos.x) - 1.65 - wobble);
	float landing_zone = smoothstep(88.0, 66.0, local_pos.z) * (1.0 - smoothstep(-30.0, -8.0, local_pos.z));
	float track_noise = noise2(vec2(local_pos.z * 0.55, local_pos.x * 9.0));
	float tyre_land = (1.0 - smoothstep(0.10, 0.44, track_x)) * landing_zone * smoothstep(0.22, 0.68, track_noise);
	float cat_zone = smoothstep(16.0, 10.0, local_pos.z) * smoothstep(-80.0, -74.0, local_pos.z);
	float cat_x = min(abs(local_pos.x - 2.2), abs(local_pos.x + 2.2));
	float tyre_cat = (1.0 - smoothstep(0.55, 1.05, cat_x)) * cat_zone
		* (0.30 + 0.40 * noise2(vec2(local_pos.z * 0.8, local_pos.x * 6.0)));
	float skid_r = length(vec2(local_pos.x + 6.0, local_pos.z - 26.0));
	float skid = (1.0 - smoothstep(0.25, 0.80, abs(skid_r - 8.5)))
		* smoothstep(0.5, 0.8, noise2(vec2(local_pos.z * 0.4, local_pos.x * 0.4) + 7.0)) * 0.55;
	float rubber = clamp(max(tyre_land, tyre_cat) + skid, 0.0, 1.0);

	// Oil and fluid stains around the parking bay and island approach.
	float oil_n = noise2(p * 0.33 + vec2(4.0, 9.0)) * 0.65 + noise2(p * 0.9 + 2.0) * 0.35;
	float oil_zone = clamp(
		(1.0 - smoothstep(5.0, 14.0, length(p - vec2(-2.0, 26.0))))
		+ 0.7 * (1.0 - smoothstep(4.0, 12.0, length(p - vec2(6.0, 8.0)))), 0.0, 1.0);
	float oil = smoothstep(0.52, 0.72, oil_n) * oil_zone;

	albedo = mix(albedo, rubber_color, rubber * 0.55);
	albedo = mix(albedo, oil_color, oil * 0.60);

	float rough = 0.92 - speck * 0.04 - rubber * 0.16 - oil * 0.32 - seam_rough * 0.10;
	float metal = 0.04 + tie_disc * 0.55 + tie_ring * 0.35 - rubber * 0.03;

	if (top < 0.5) {
		albedo = vec3(0.095, 0.105, 0.115) * (0.82 + grain * 0.22);
		rough = 0.80;
		metal = 0.2;
	}
	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.30, 0.98);
	METALLIC = clamp(metal, 0.0, 1.0);
	SPECULAR = 0.22;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _paint_material(paint: Color, wear: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 paint_color : source_color = vec3(0.86, 0.84, 0.74);
uniform vec3 grime_color : source_color = vec3(0.16, 0.17, 0.18);
uniform vec3 origin = vec3(0.0);
uniform float wear = 1.0;

varying vec3 carrier_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y);
}

void vertex() {
	carrier_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
}

void fragment() {
	vec2 p = carrier_pos.xz;
	float n = noise2(p * 1.7) * 0.55 + noise2(p * 5.3 + 3.1) * 0.30 + noise2(p * 17.0 + 7.7) * 0.15;
	float chips = n * (0.62 + 0.38 * wear);
	if (chips > 0.60) {
		discard;
	}
	float grime = smoothstep(0.40, 0.60, n);
	vec3 col = mix(paint_color, grime_color, grime * 0.58 * wear);
	ALBEDO = col;
	ROUGHNESS = 0.70 + grime * 0.18;
	METALLIC = 0.04;
	SPECULAR = 0.40;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("paint_color", paint)
	material.set_shader_parameter("origin", _origin)
	material.set_shader_parameter("wear", wear)
	return material


func _glass_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.025, 0.045, 0.06)
	material.metallic = 0.6
	material.roughness = 0.07
	material.emission_enabled = true
	material.emission = Color(0.075, 0.11, 0.14)
	material.emission_energy_multiplier = 0.4
	return material


func _plain(color: Color, metallic: float = 0.0, roughness: float = 0.72, emission: Color = Color(0.0, 0.0, 0.0), emission_energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if emission_energy > 0.001:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = emission_energy
	return material


func _add_box(parent: Node3D, node_name: String, box_size: Vector3, box_position: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = box_size
	mesh_instance.mesh = box
	mesh_instance.position = box_position
	mesh_instance.rotation_degrees = rot_deg
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, material: Material, rot_deg: Vector3 = Vector3.ZERO, top_radius: float = -1.0, radial: int = 12) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = radius
	cyl.top_radius = radius if top_radius < 0.0 else top_radius
	cyl.height = height
	cyl.radial_segments = radial
	cyl.rings = 1
	mesh_instance.mesh = cyl
	mesh_instance.material_override = material
	mesh_instance.position = pos
	mesh_instance.rotation_degrees = rot_deg
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_sphere(parent: Node3D, node_name: String, pos: Vector3, radius: float, material: Material, scale: Vector3 = Vector3.ONE, radial: int = 10) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = radial
	sphere.rings = maxi(4, radial / 2)
	mesh_instance.mesh = sphere
	mesh_instance.material_override = material
	mesh_instance.position = pos
	mesh_instance.scale = scale
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_beam(parent: Node3D, node_name: String, a: Vector3, b: Vector3, radius: float, material: Material, radial: int = 5) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = radius
	cyl.top_radius = radius
	cyl.height = maxf(a.distance_to(b), 0.01)
	cyl.radial_segments = radial
	cyl.rings = 1
	mesh_instance.mesh = cyl
	mesh_instance.material_override = material
	var direction := (b - a).normalized()
	mesh_instance.transform = Transform3D(Basis(Quaternion(Vector3.UP, direction)), (a + b) * 0.5)
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_railing(parent: Node3D, node_name: String, a: Vector3, b: Vector3, height: float, spacing: float, material: Material) -> void:
	var span := a.distance_to(b)
	var count := maxi(2, int(ceil(span / spacing)))
	var up := Vector3(0.0, height, 0.0)
	var mid := Vector3(0.0, height * 0.55, 0.0)
	for i in count + 1:
		var point := a.lerp(b, float(i) / float(count))
		_add_beam(parent, node_name + "Stanchion", point, point + up, 0.042, material, 5)
	_add_beam(parent, node_name + "Top", a + up, b + up, 0.052, material, 5)
	_add_beam(parent, node_name + "Mid", a + mid, b + mid, 0.036, material, 5)
