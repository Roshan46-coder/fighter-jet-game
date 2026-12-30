extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5505
	var asphalt: Material = w._mat(Color(0.16, 0.17, 0.18), 0.04, 0.90, Color.BLACK, 0.0, 1.0, false, true)
	var line_mat: Material = w._mat(Color(0.90, 0.84, 0.56), 0.0, 0.62)
	var concrete := Color(0.56, 0.57, 0.55)

	# Mountain highway hugging the eastern flank of the valley.
	var road_x := func(z: float) -> float: return w.path_x(z) + 235.0 + 18.0 * sin(z * 0.0042)
	var road_y := func(z: float) -> float: return w.get_height(float(road_x.call(z)), z) + 1.4
	var road_width := func(_z: float) -> float: return 24.0
	w._add_ribbon(root, "ValleyHighway", -14920.0, -18690.0, 46, road_x, road_y, road_width, asphalt)

	for z in range(-14990, -18620, -40):
		var zf := float(z)
		var rx: float = float(road_x.call(zf))
		var ry: float = w.get_height(rx, zf) + 1.82
		if absf(rx - float(road_x.call(zf - 8.0))) > 4.0:
			continue
		w._pbox(root, "HighwayCentreLine", Vector3(rx, ry, zf), Vector3(0.5, 0.06, 5.5), line_mat, 0.0, 0.62)
	for z in range(-15100, -18600, -180):
		var zf := float(z)
		for side in [-1.0, 1.0]:
			var px_side: float = float(road_x.call(zf)) + side * 13.4
			var ground: float = w.get_height(px_side, zf)
			w._pbox(root, "HighwayMarkerPost", Vector3(px_side, ground + 1.7, zf), Vector3(0.34, 2.4, 0.34), Color(0.86, 0.87, 0.84), 0.08, 0.55)
			w._mesh_sphere(root, "HighwayReflector", Vector3(px_side, ground + 2.55, zf + 0.22), 0.22, w._mat(Color(1.0, 0.55, 0.16), 0.0, 0.3, Color(1.0, 0.42, 0.10), 2.4), Vector3.ONE, 6)

	# Two road tunnels piercing rock spurs across the highway.
	_tunnel(w, root, -15900.0, road_x, "Tunnel Silvretta", Color(0.29, 0.32, 0.29), Color(0.34, 0.37, 0.33))
	_tunnel(w, root, -17750.0, road_x, "Tunnel Bernina", Color(0.32, 0.31, 0.28), Color(0.38, 0.36, 0.32))

	# Terraced alpine market town west of the highway.
	_town(w, root, rng)

	# Glass tree garden on a small knoll beside the town.
	var knoll_x := -420.0
	var knoll_z := -16820.0
	var knoll_top: float = w._add_platform(root, "AlpineGardenTerrace", knoll_x, knoll_z, 84.0, 84.0, Color(0.33, 0.38, 0.32), 7.0)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var bx := knoll_x + float(corner.x) * 32.0
		var bz := knoll_z + float(corner.y) * 32.0
		w._pprism(root, "GardenTopiaryRock", Vector3(bx, knoll_top + 1.6, bz), Vector3(10.0, 4.0, 8.0), Color(0.35, 0.38, 0.34), 0.05, 0.86, Vector3(0.0, rng.randf_range(0.0, 180.0), 0.0))
	w._spawn_glass_grove(root, "AlpineGardenGlassGrove", Vector2(knoll_x, knoll_z), 30.0, 7, knoll_top, 551)
	for side in [-1.0, 1.0]:
		w._spawn_glass_grove(root, "ValleyRoadsideGlass", Vector2(float(road_x.call(-15450.0)) + side * 46.0, -15450.0), 16.0, 3, w.get_height(float(road_x.call(-15450.0)) + side * 46.0, -15450.0), 560 + int(side))


static func _tunnel(w, root: Node3D, z: float, road_x: Callable, title: String, rock_a: Color, rock_b: Color) -> void:
	var rx: float = float(road_x.call(z))
	var ry: float = w.get_height(rx, z) + 1.4
	var rock_mat_a: Material = w._mat(rock_a, 0.04, 0.92)
	var rock_mat_b: Material = w._mat(rock_b, 0.04, 0.92)
	var depth := 78.0
	var half_open := 21.5
	for side in [-1.0, 1.0]:
		w._mesh_prism(root, "TunnelSpurFlank", Vector3(rx + side * 66.0, ry + 43.0, z), Vector3(88.0, 92.0, depth), rock_mat_a, Vector3(0.0, side * 4.0, 0.0))
		w._mesh_prism(root, "TunnelSpurShoulder", Vector3(rx + side * 108.0, ry + 26.0, z + depth * 0.35), Vector3(74.0, 58.0, depth * 0.6), rock_mat_b, Vector3(0.0, side * -14.0, 0.0))
		w._add_collider(root, Vector3(rx + side * 66.0, ry + 41.0, z), Vector3(88.0, 88.0, depth))
	w._mesh_prism(root, "TunnelSpurCrown", Vector3(rx, ry + 45.0, z), Vector3(208.0, 64.0, depth), rock_mat_b, Vector3.ZERO)
	w._mesh_prism(root, "TunnelSpurPeak", Vector3(rx, ry + 68.0, z - 8.0), Vector3(150.0, 46.0, depth * 0.72), rock_mat_a, Vector3(0.0, 3.0, 0.0))
	w._add_collider(root, Vector3(rx, ry + 45.0, z), Vector3(208.0, 64.0, depth))

	var liner: Material = w._mat(Color(0.15, 0.16, 0.17), 0.05, 0.9)
	w._mesh_box(root, "TunnelCeiling", Vector3(rx, ry + 13.1, z), Vector3(half_open * 2.0, 0.5, depth - 2.0), liner)
	for side in [-1.0, 1.0]:
		w._mesh_box(root, "TunnelWall", Vector3(rx + side * (half_open - 0.25), ry + 6.5, z), Vector3(0.5, 13.0, depth - 2.0), w._mat(Color(0.32, 0.33, 0.34), 0.05, 0.86))
	for portal_side in [-1.0, 1.0]:
		var pz: float = z + portal_side * (depth * 0.5 + 1.2)
		for side in [-1.0, 1.0]:
			w._pbox(root, "TunnelPortalPillar", Vector3(rx + side * (half_open + 0.6), ry + 6.8, pz), Vector3(4.0, 13.6, 3.2), Color(0.62, 0.63, 0.61), 0.08, 0.72)
			w._pbox(root, "TunnelPortalWing", Vector3(rx + side * (half_open + 6.0), ry + 5.6, pz), Vector3(7.4, 11.2, 2.4), Color(0.52, 0.54, 0.52), 0.06, 0.78)
		w._pbox(root, "TunnelPortalLintel", Vector3(rx, ry + 13.9, pz), Vector3(half_open * 2.0 + 9.0, 2.6, 3.4), Color(0.64, 0.65, 0.63), 0.08, 0.7)
		w._pbox(root, "TunnelPortalCornice", Vector3(rx, ry + 15.5, pz), Vector3(half_open * 2.0 + 12.0, 0.8, 4.2), Color(0.36, 0.38, 0.39), 0.12, 0.66)
		w._label3d(root, title.to_upper(), Vector3(rx, ry + 18.6, pz + 0.8), 0.08, Color(0.95, 0.90, 0.72), Vector3.ZERO, false, 48)
	for lz in [-24.0, 0.0, 24.0]:
		var lamp_mat: Material = w._mat(Color(1.0, 0.72, 0.34), 0.0, 0.35, Color(1.0, 0.58, 0.20), 3.2)
		w._mesh_box(root, "TunnelLamp", Vector3(rx, ry + 12.72, z + lz), Vector3(2.4, 0.18, 6.5), lamp_mat)


static func _town(w, root: Node3D, rng: RandomNumberGenerator) -> void:
	var town_x := -232.0
	var town_z := -17550.0
	var top: float = w._add_platform(root, "AlpineTownTerrace", town_x, town_z, 262.0, 820.0, Color(0.36, 0.37, 0.34), 16.0)
	var asphalt: Material = w._mat(Color(0.18, 0.19, 0.20), 0.04, 0.88)
	var sidewalk := Color(0.56, 0.55, 0.51)
	var plaza_color := Color(0.52, 0.50, 0.46)
	var plaza_z := -17524.0

	# Streets and plaza paving.
	w._mesh_box(root, "TownMainStreet", Vector3(town_x, top + 0.08, town_z), Vector3(9.4, 0.16, 690.0), asphalt)
	for side in [-1.0, 1.0]:
		w._pbox(root, "TownSidewalk", Vector3(town_x + side * 6.2, top + 0.2, town_z), Vector3(3.0, 0.4, 690.0), sidewalk, 0.05, 0.86)
	w._pbox(root, "TownPlaza", Vector3(town_x, top + 0.3, plaza_z), Vector3(98.0, 0.6, 74.0), plaza_color, 0.05, 0.84)
	for cross_z in [-17230.0, -17420.0, -17630.0, -17830.0]:
		w._mesh_box(root, "TownCrossStreet", Vector3(town_x, top + 0.10, cross_z), Vector3(250.0, 0.18, 7.0), asphalt)

	# Central fountain.
	w._pcyl(root, "FountainBasin", Vector3(town_x, top + 0.95, plaza_z), 7.6, 1.2, Color(0.56, 0.54, 0.50), 0.06, 0.8, Vector3.ZERO, 7.6, 20)
	w._pcyl(root, "FountainWater", Vector3(town_x, top + 1.5, plaza_z), 6.6, 0.2, w._mat(Color(0.12, 0.36, 0.46), 0.25, 0.1, Color(0.06, 0.22, 0.32), 0.35), 0.0, 0.1, Vector3.ZERO, 6.6, 20)
	w._pcyl(root, "FountainColumn", Vector3(town_x, top + 3.2, plaza_z), 1.15, 3.6, Color(0.62, 0.60, 0.56), 0.06, 0.78, Vector3.ZERO, 0.85, 14)
	w._pcyl(root, "FountainBowl", Vector3(town_x, top + 5.3, plaza_z), 3.0, 0.5, Color(0.58, 0.56, 0.52), 0.06, 0.78, Vector3.ZERO, 3.4, 18)
	w._mesh_sphere(root, "FountainSpire", Vector3(town_x, top + 6.6, plaza_z), 0.55, w._mat(Color(0.20, 0.55, 0.72), 0.3, 0.12, Color(0.10, 0.34, 0.46), 0.9), Vector3(0.8, 1.7, 0.8), 10)

	# Glass pavilion on the plaza with a crystal grove inside.
	var glass_mat: Material = w._mat(Color(0.56, 0.82, 0.90, 0.24), 0.15, 0.06, Color(0.18, 0.44, 0.52), 0.25, 0.24, false, true)
	var frame_mat: Material = w._mat(Color(0.18, 0.21, 0.22), 0.55, 0.38)
	var pav_w := 52.0
	var pav_d := 34.0
	var pav_h := 14.0
	var pav_z := plaza_z - 20.0
	w._spawn_glass_grove(root, "TownPlazaGlassGrove", Vector2(town_x, pav_z), 11.5, 6, top + 0.62, 552, 0.36, 0.48)
	w._mesh_box(root, "PavilionRoofGlass", Vector3(town_x, top + 0.6 + pav_h, pav_z), Vector3(pav_w, 0.35, pav_d), glass_mat)
	for side in [-1.0, 1.0]:
		w._mesh_box(root, "PavilionGlassSide", Vector3(town_x + side * pav_w * 0.5, top + 0.6 + pav_h * 0.5, pav_z), Vector3(0.28, pav_h, pav_d), glass_mat)
		w._mesh_box(root, "PavilionFrameRail", Vector3(town_x + side * pav_w * 0.5, top + 0.7 + pav_h, pav_z), Vector3(0.5, 0.5, pav_d + 0.5), frame_mat)
	w._mesh_box(root, "PavilionGlassBack", Vector3(town_x, top + 0.6 + pav_h * 0.5, pav_z - pav_d * 0.5), Vector3(pav_w, pav_h, 0.28), glass_mat)
	for px in [-pav_w * 0.5, -pav_w * 0.25, 0.0, pav_w * 0.25, pav_w * 0.5]:
		for pz in [-pav_d * 0.5, pav_d * 0.5]:
			w._pbox(root, "PavilionColumn", Vector3(town_x + px, top + 0.6 + pav_h * 0.5, pav_z + pz), Vector3(0.55, pav_h, 0.55), Color(0.24, 0.27, 0.28), 0.5, 0.42)
		w._pbox(root, "PavilionRoofRib", Vector3(town_x + px, top + 0.6 + pav_h, pav_z), Vector3(0.4, 0.45, pav_d + 0.4), Color(0.22, 0.25, 0.26), 0.5, 0.42)
	w._pbox(root, "PavilionFrontBeam", Vector3(town_x, top + 0.6 + pav_h - 1.1, pav_z + pav_d * 0.5), Vector3(pav_w, 0.8, 0.5), Color(0.22, 0.25, 0.26), 0.5, 0.42)
	w._label3d(root, "GLASSHOUSE PLAZA", Vector3(town_x, top + 0.6 + pav_h + 2.2, pav_z + pav_d * 0.5), 0.075, Color(0.78, 0.95, 1.0), Vector3.ZERO, true, 48)
	w._pbox(root, "GlasshousePlinth", Vector3(town_x, top + 0.75, pav_z), Vector3(pav_w + 4.0, 0.3, pav_d + 4.0), Color(0.44, 0.45, 0.43), 0.08, 0.7)

	# Alpine houses facing the main street.
	var wall_palette := [
		Color(0.82, 0.79, 0.71), Color(0.74, 0.65, 0.52), Color(0.88, 0.86, 0.81),
		Color(0.66, 0.57, 0.45), Color(0.77, 0.72, 0.63), Color(0.62, 0.64, 0.62),
	]
	var roof_palette := [Color(0.34, 0.19, 0.15), Color(0.24, 0.25, 0.27), Color(0.38, 0.26, 0.19), Color(0.20, 0.23, 0.27)]
	var house_index := 0
	for row in 9:
		var hz := -17280.0 - float(row) * 66.0
		if absf(hz - plaza_z) < 38.0:
			continue
		for side in [-1.0, 1.0]:
			if side < 0.0 and row == 8:
				continue
			var hx: float = town_x + side * 55.0
			var scale_value := rng.randf_range(1.75, 2.2)
			var wall: Color = wall_palette[(house_index * 2 + row) % wall_palette.size()]
			var roof: Color = roof_palette[(house_index + row) % roof_palette.size()]
			var rot := -90.0 if side < 0.0 else 90.0
			Kit.house(w, root, Vector3(hx, top + 0.12, hz), rot, scale_value, wall, roof)
			if house_index % 3 == 0:
				var truck_color: Color = [Color(0.76, 0.24, 0.18), Color(0.20, 0.38, 0.58), Color(0.82, 0.74, 0.30)][house_index % 3]
				Kit.truck(w, root, Vector3(town_x + side * 15.0, top + 0.16, hz + 22.0), 0.0 if side > 0.0 else 180.0, truck_color, 0.9)
			house_index += 1

	# Stone church with a slender spire at the southern end of town.
	var church_x: float = town_x - 55.0
	var church_z := -17910.0
	_church(w, root, Vector3(church_x, top + 0.12, church_z))

	# Town hall / clock building on the north side of the plaza.
	w._pbox(root, "TownHall", Vector3(town_x, top + 6.0 + 0.3, -17220.0), Vector3(64.0, 12.0, 26.0), Color(0.80, 0.77, 0.69), 0.06, 0.82)
	w._pprism(root, "TownHallRoof", Vector3(town_x, top + 14.4, -17220.0), Vector3(29.0, 5.0, 66.0), Color(0.28, 0.22, 0.18), 0.08, 0.72, Vector3(0.0, 90.0, 0.0))
	for col in 7:
		var cx := town_x - 27.0 + float(col) * 9.0
		w._pcyl(root, "TownHallColumn", Vector3(cx, top + 6.2, -17206.6), 0.5, 11.4, Color(0.88, 0.86, 0.80), 0.05, 0.78, Vector3.ZERO, -1.0, 10)
	w._pbox(root, "TownHallClock", Vector3(town_x, top + 16.2, -17206.2), Vector3(4.2, 4.2, 0.4), Color(0.92, 0.90, 0.82), 0.1, 0.4)
	w._label3d(root, "ALPENSTADT", Vector3(town_x, top + 13.4, -17206.3), 0.085, Color(0.22, 0.18, 0.14), Vector3.ZERO, false, 48)
	w._add_collider(root, Vector3(town_x, top + 8.0, -17220.0), Vector3(64.0, 16.0, 26.0))


static func _church(w, root: Node3D, base: Vector3) -> void:
	var stone := Color(0.80, 0.77, 0.70)
	var roof := Color(0.25, 0.20, 0.18)
	w._pbox(root, "ChurchNave", base + Vector3(0.0, 6.5, 0.0), Vector3(17.0, 13.0, 32.0), stone, 0.05, 0.84)
	w._pprism(root, "ChurchNaveRoof", base + Vector3(0.0, 16.4, 0.0), Vector3(19.0, 7.0, 34.0), roof, 0.06, 0.74)
	w._pbox(root, "ChurchTower", base + Vector3(0.0, 13.0, -21.0), Vector3(8.0, 26.0, 8.0), stone.lightened(0.04), 0.05, 0.82)
	w._pprism(root, "ChurchSpire", base + Vector3(0.0, 33.0, -21.0), Vector3(8.6, 14.0, 8.6), roof.darkened(0.08), 0.08, 0.7)
	w._mesh_box(root, "ChurchClockFace", base + Vector3(0.0, 20.0, -25.08), Vector3(4.4, 4.4, 0.25), w._mat(Color(0.96, 0.90, 0.72), 0.0, 0.4, Color(0.9, 0.74, 0.36), 0.9))
	w._pbox(root, "ChurchDoor", base + Vector3(0.0, 3.0, 16.06), Vector3(3.6, 6.0, 0.3), Color(0.22, 0.14, 0.09), 0.05, 0.82)
	for side in [-1.0, 1.0]:
		for index in 4:
			w._mesh_box(root, "ChurchWindow", base + Vector3(side * 8.56, 7.6, -10.0 + float(index) * 7.0), Vector3(0.16, 4.2, 1.5), w._mat(Color(0.94, 0.74, 0.40), 0.0, 0.3, Color(0.9, 0.56, 0.24), 1.0))
	w._add_collider(root, base + Vector3(0.0, 10.0, -2.0), Vector3(18.0, 20.0, 36.0))
