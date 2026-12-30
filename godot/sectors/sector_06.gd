extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6606
	var dirt: Material = w._mat(Color(0.30, 0.23, 0.16), 0.0, 0.96, Color.BLACK, 0.0, 1.0, false, true)
	var timber := Color(0.46, 0.32, 0.21)
	var timber_dark := Color(0.29, 0.20, 0.14)
	var lumber := Color(0.72, 0.56, 0.36)
	var roof_dark := Color(0.19, 0.17, 0.16)
	var metal_dark := Color(0.18, 0.20, 0.21)

	# Winding logging haul road and side tracks.
	var haul_x := func(z: float) -> float: return w.path_x(z) - 235.0 + 18.0 * sin(z * 0.003)
	var haul_y := func(z: float) -> float: return w.get_height(float(haul_x.call(z)), z) + 1.25
	var haul_width := func(_z: float) -> float: return 13.0
	w._add_ribbon(root, "LoggingHaulRoad", -18745.0, -22460.0, 42, haul_x, haul_y, haul_width, dirt)
	var spur_x := func(z: float) -> float: return w.path_x(z) - 265.0 + 26.0 * sin((z + 20500.0) * 0.018)
	var spur_y := func(z: float) -> float: return w.get_height(float(spur_x.call(z)), z) + 1.1
	var spur_width := func(_z: float) -> float: return 8.5
	w._add_ribbon(root, "CampSpurTrack", -20050.0, -21350.0, 18, spur_x, spur_y, spur_width, dirt)

	# Sawmill terrace and machinery.
	var mill_top: float = w._add_platform(root, "SawmillYard", -232.0, -20220.0, 168.0, 116.0, Color(0.42, 0.36, 0.29), 12.0)
	_sawmill(w, root, Vector3(-248.0, mill_top, -20224.0), timber, timber_dark, roof_dark)
	_yard_crane(w, root, Vector3(-160.0, mill_top, -20200.0), 19.0, 24.0, -35.0, Color(0.78, 0.58, 0.16))
	_log_pile(w, root, Vector3(-196.0, mill_top, -20252.0), 8.0, 11.0, rng)
	_log_pile(w, root, Vector3(-292.0, mill_top, -20220.0), 90.0, 10.0, rng)
	_log_pile(w, root, Vector3(-178.0, mill_top, -20180.0), 22.0, 9.0, rng)
	_lumber_stack(w, root, Vector3(-116.0, mill_top, -20242.0), 0.0, 2, 4, lumber)
	_lumber_stack(w, root, Vector3(-112.0, mill_top, -20192.0), 0.0, 2, 3, lumber.darkened(0.06))
	_lumber_stack(w, root, Vector3(-302.0, mill_top, -20258.0), 90.0, 2, 4, lumber.lightened(0.05))

	# Camp cabins, mess hall and store.
	var cabin_data := [
		[Vector3(-314.0, 0.0, -20525.0), 1.55, 0.0, Color(0.48, 0.34, 0.22)],
		[Vector3(-262.0, 0.0, -20605.0), 1.7, 0.0, Color(0.42, 0.30, 0.20)],
		[Vector3(-312.0, 0.0, -20840.0), 1.6, 8.0, Color(0.52, 0.38, 0.25)],
		[Vector3(-258.0, 0.0, -20975.0), 1.75, -4.0, Color(0.45, 0.33, 0.23)],
	]
	for cabin in cabin_data:
		var pos: Vector3 = cabin[0]
		var scale_value: float = float(cabin[1])
		var gy: float = w.get_height(pos.x, pos.z)
		w._pbox(root, "CabinFoundation", Vector3(pos.x, gy - 3.6, pos.z), Vector3(11.5 * scale_value, 8.2, 14.0 * scale_value), Color(0.40, 0.39, 0.36), 0.04, 0.88, Vector3(0.0, float(cabin[2]), 0.0))
		Kit.house(w, root, Vector3(pos.x, gy + 0.45, pos.z), float(cabin[2]), scale_value, cabin[3], roof_dark)

	var mess_x := -178.0
	var mess_z := -20565.0
	var mess_y: float = w.get_height(mess_x, mess_z)
	w._pbox(root, "MessHallPlinth", Vector3(mess_x, mess_y - 4.0, mess_z), Vector3(36.0, 9.0, 24.0), Color(0.38, 0.37, 0.34), 0.05, 0.86)
	w._pbox(root, "MessHall", Vector3(mess_x, mess_y + 4.7, mess_z), Vector3(31.0, 9.4, 19.0), timber, 0.06, 0.82)
	w._pprism(root, "MessHallRoof", Vector3(mess_x, mess_y + 12.0, mess_z), Vector3(22.0, 5.2, 34.0), roof_dark, 0.08, 0.72, Vector3(0.0, 90.0, 0.0))
	w._pbox(root, "MessHallPorch", Vector3(mess_x, mess_y + 3.4, mess_z + 11.2), Vector3(18.0, 0.5, 4.2), timber_dark, 0.06, 0.8)
	for px in [-8.0, -2.7, 2.7, 8.0]:
		w._pcyl(root, "MessHallPorchPost", Vector3(mess_x + px, mess_y + 1.7, mess_z + 13.0), 0.2, 3.4, timber_dark, 0.06, 0.82, Vector3.ZERO, -1.0, 8)
	w._pbox(root, "MessHallChimney", Vector3(mess_x - 10.0, mess_y + 14.5, mess_z - 3.0), Vector3(2.4, 9.0, 2.4), Color(0.36, 0.32, 0.29), 0.04, 0.9)
	var warm_window: Material = w._mat(Color(0.98, 0.74, 0.36), 0.0, 0.3, Color(1.0, 0.62, 0.24), 1.3)
	for wx in [-10.0, -3.4, 3.4, 10.0]:
		w._mesh_box(root, "MessHallWindow", Vector3(mess_x + wx, mess_y + 5.3, mess_z + 9.56), Vector3(3.4, 2.0, 0.18), warm_window)
	w._label3d(root, "LUMBERJACK MESS", Vector3(mess_x, mess_y + 10.0, mess_z + 9.75), 0.06, Color(0.96, 0.88, 0.68), Vector3.ZERO, false, 48)
	w._add_collider(root, Vector3(mess_x, mess_y + 5.4, mess_z), Vector3(31.0, 12.0, 19.0))

	w._pbox(root, "CampStore", Vector3(-228.0, w.get_height(-228.0, -21375.0) + 3.2, -21375.0), Vector3(24.0, 7.0, 15.0), Color(0.44, 0.40, 0.33), 0.06, 0.84)
	w._pprism(root, "CampStoreRoof", Vector3(-228.0, w.get_height(-228.0, -21375.0) + 8.7, -21375.0), Vector3(18.0, 4.0, 27.0), Color(0.24, 0.27, 0.25), 0.08, 0.74, Vector3(0.0, 90.0, 0.0))
	w._add_collider(root, Vector3(-228.0, w.get_height(-228.0, -21375.0) + 4.2, -21375.0), Vector3(24.0, 8.0, 15.0))

	# Fire watch tower overlooking the cut.
	var watch_base := Vector3(-334.0, w.get_height(-334.0, -21140.0), -21140.0)
	var watch: Node3D = Kit.lattice_tower(w, root, "CampFireWatchTower", watch_base, 25.0, 4.8, timber_dark)
	w._pbox(watch, "WatchCabin", Vector3(0.0, 26.0, 0.0), Vector3(6.8, 3.2, 6.8), timber, 0.06, 0.8)
	w._pprism(watch, "WatchRoof", Vector3(0.0, 29.9, 0.0), Vector3(8.8, 3.6, 8.8), roof_dark, 0.08, 0.72)
	w._mesh_box(watch, "WatchWindow", Vector3(0.0, 26.4, 3.46), Vector3(5.0, 1.3, 0.12), warm_window)
	w._psphere(watch, "WatchBeacon", Vector3(0.0, 32.3, 0.0), 0.42, Color(1.0, 0.32, 0.14), 0.0, 0.3, Vector3.ONE, 8)
	w._add_collider(root, watch_base + Vector3(0.0, 26.0, 0.0), Vector3(7.0, 4.0, 7.0))

	# Support trucks on the haul road.
	var truck_zs := [-19920.0, -20460.0, -20880.0, -21650.0]
	var truck_colors := [Color(0.72, 0.24, 0.18), Color(0.32, 0.45, 0.22), Color(0.78, 0.66, 0.28), Color(0.66, 0.24, 0.18)]
	for index in truck_zs.size():
		var tz: float = truck_zs[index]
		var tx: float = float(haul_x.call(tz)) + (2.8 if index % 2 == 0 else -2.8)
		Kit.truck(w, root, Vector3(tx, w.get_height(tx, tz) + 1.3, tz), 0.0 if index % 2 == 0 else 180.0, truck_colors[index], 1.0)

	# Roadside timber company sign.
	var sign_x: float = float(haul_x.call(-19820.0)) - 14.0
	var sign_y: float = w.get_height(sign_x, -19820.0)
	for side in [-1.0, 1.0]:
		w._pcyl(root, "TimberSignPost", Vector3(sign_x + side * 6.5, sign_y + 4.4, -19820.0), 0.36, 9.0, timber_dark, 0.06, 0.86, Vector3.ZERO, -1.0, 8)
	w._pbox(root, "TimberSignBoard", Vector3(sign_x, sign_y + 8.0, -19820.0), Vector3(16.0, 4.2, 0.5), Color(0.20, 0.32, 0.20), 0.06, 0.78)
	w._label3d(root, "TIMBERLINE LOGGING CO.", Vector3(sign_x, sign_y + 8.0, -19819.6), 0.085, Color(0.96, 0.88, 0.68), Vector3.ZERO, true, 48)

	# Glass arboretum conservatory east of the logging camp.
	var glass_x: float = w.path_x(-20750.0) + 230.0
	var glass_z := -20750.0
	var glass_top: float = w._add_platform(root, "ArboretumTerrace", glass_x, glass_z, 96.0, 96.0, Color(0.41, 0.41, 0.37), 8.0)
	_conservatory(w, root, Vector3(glass_x, glass_top, glass_z))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var fx := glass_x + float(corner.x) * 40.0
		var fz := glass_z + float(corner.y) * 40.0
		w._pbox(root, "ArboretumPlanter", Vector3(fx, glass_top + 0.55, fz), Vector3(9.0, 1.1, 9.0), Color(0.34, 0.36, 0.32), 0.04, 0.88)
		w._psphere(root, "ArboretumShrub", Vector3(fx, glass_top + 2.3, fz), 2.2, Color(0.20, 0.38, 0.22), 0.0, 0.88, Vector3(1.0, 0.8, 1.0), 8)


static func _sawmill(w, root: Node3D, base: Vector3, timber: Color, timber_dark: Color, roof_dark: Color) -> void:
	var mill := Node3D.new()
	mill.name = "Sawmill"
	mill.position = base
	root.add_child(mill)
	var post_color := timber_dark.lightened(0.05)
	for side_x in [-22.0, 22.0]:
		for side_z in [-11.0, 0.0, 11.0]:
			w._pbox(mill, "SawmillPost", Vector3(side_x, 6.2, side_z), Vector3(1.3, 12.4, 1.3), post_color, 0.08, 0.82)
	for side_z in [-11.0, 11.0]:
		w._pbox(mill, "SawmillRoofBeam", Vector3(0.0, 12.4, side_z), Vector3(46.0, 1.1, 1.1), post_color, 0.08, 0.82)
	w._pprism(mill, "SawmillRoof", Vector3(0.0, 15.6, 0.0), Vector3(29.4, 7.4, 50.0), roof_dark, 0.08, 0.7, Vector3(0.0, 90.0, 0.0))
	w._pbox(mill, "SawmillBackWall", Vector3(0.0, 6.0, -11.3), Vector3(44.0, 11.4, 0.7), timber, 0.06, 0.84)
	w._pbox(mill, "SawmillBackWallPlank", Vector3(0.0, 4.6, -11.75), Vector3(44.0, 0.45, 0.16), timber_dark, 0.06, 0.86)
	w._pbox(mill, "SawmillBackWallPlank", Vector3(0.0, 8.2, -11.75), Vector3(44.0, 0.45, 0.16), timber_dark, 0.06, 0.86)
	w._pbox(mill, "SawmillSideWall", Vector3(-22.2, 5.4, 5.0), Vector3(0.7, 10.2, 12.0), timber, 0.06, 0.84)
	w._pbox(mill, "SawmillSideWall", Vector3(22.2, 5.4, -5.5), Vector3(0.7, 10.2, 11.0), timber, 0.06, 0.84)
	w._pbox(mill, "SawBench", Vector3(-8.0, 1.6, 1.0), Vector3(11.0, 3.2, 5.0), Color(0.18, 0.20, 0.21), 0.45, 0.46)
	w._mesh_cyl(mill, "SawBlade", Vector3(-8.0, 5.3, 1.0), 3.4, 0.22, w._mat(Color(0.72, 0.75, 0.77), 0.85, 0.22), Vector3(90.0, 0.0, 0.0), -1.0, 24)
	w._mesh_cyl(mill, "SawBladeGuard", Vector3(-8.0, 5.3, 0.55), 2.4, 0.7, w._mat(Color(0.86, 0.64, 0.18), 0.35, 0.5), Vector3(90.0, 0.0, 0.0), -1.0, 16)
	w._pbox(mill, "SawMotor", Vector3(-13.5, 3.6, -2.6), Vector3(3.4, 4.2, 4.0), Color(0.24, 0.34, 0.26), 0.4, 0.5)
	for side in [-1.0, 1.0]:
		w._pbeam(mill, "LogCarriageRail", Vector3(-20.0, 0.55, 1.0 + side * 3.2), Vector3(20.0, 0.55, 1.0 + side * 3.2), 0.24, Color(0.36, 0.38, 0.40), 0.55, 0.4)
	w._pcyl(mill, "SawLog", Vector3(4.0, 1.85, 1.0), 1.1, 13.0, timber, 0.03, 0.92, Vector3(0.0, 0.0, 90.0), -1.0, 12)
	w._beam(mill, "SawdustConveyor", Vector3(8.0, 3.8, -8.0), Vector3(11.0, 12.6, -20.0), 0.85, w._mat(Color(0.22, 0.24, 0.25), 0.35, 0.6), 8)
	w._pbox(mill, "SawdustHood", Vector3(11.6, 11.2, -21.0), Vector3(4.2, 4.4, 0.6), Color(0.30, 0.32, 0.32), 0.3, 0.56, Vector3(38.0, 0.0, 0.0))
	w._label3d(mill, "SAWMILL", Vector3(0.0, 10.8, 12.4), 0.075, Color(0.96, 0.88, 0.68), Vector3.ZERO, false, 48)
	w._add_collider(root, base + Vector3(0.0, 6.4, -5.8), Vector3(45.0, 12.6, 11.5))
	w._add_collider(root, base + Vector3(0.0, 15.8, 0.0), Vector3(46.0, 6.0, 28.0))


static func _yard_crane(w, root: Node3D, base: Vector3, height: float, boom: float, rot_y: float, color: Color) -> void:
	var crane := Node3D.new()
	crane.name = "LogYardCrane"
	crane.position = base
	crane.rotation_degrees.y = rot_y
	root.add_child(crane)
	var metal: Material = w._mat(color, 0.32, 0.5)
	w._pbeam(crane, "CraneColumn", Vector3(0.0, 0.0, 0.0), Vector3(0.0, height, 0.0), 0.62, metal, 8)
	w._pbox(crane, "CraneCab", Vector3(0.0, 3.2, 0.0), Vector3(3.3, 3.2, 3.3), Color(0.20, 0.24, 0.26), 0.35, 0.48)
	w._pbox(crane, "CraneCabWindow", Vector3(0.0, 3.6, -1.70), Vector3(2.4, 1.3, 0.12), w._mat(Color(0.16, 0.28, 0.34), 0.4, 0.1, Color(0.10, 0.20, 0.24), 0.3))
	w._pbox(crane, "CraneCounterweight", Vector3(0.0, height - 0.9, 2.5), Vector3(3.2, 2.0, 2.6), Color(0.28, 0.30, 0.32), 0.4, 0.55)
	w._pbeam(crane, "CraneMast", Vector3(0.0, height - 1.0, 0.0), Vector3(0.0, height + 7.5, 0.0), 0.34, metal, 6)
	var tip := Vector3(0.0, height + 2.2, -boom)
	w._pbeam(crane, "CraneBoom", Vector3(0.0, height - 0.6, 0.0), tip, 0.46, metal, 6)
	w._pbeam(crane, "CraneBoomTie", Vector3(0.0, height + 7.2, 0.0), tip, 0.16, metal, 5)
	w._pbeam(crane, "CraneCable", tip, Vector3(0.0, height * 0.42, -boom), 0.09, w._mat(Color(0.12, 0.13, 0.14), 0.4, 0.5), 5)
	w._pbox(crane, "CraneHookBlock", Vector3(0.0, height * 0.42 - 0.8, -boom), Vector3(1.5, 1.8, 1.5), Color(0.82, 0.62, 0.16), 0.35, 0.45)
	w._add_collider(root, base + Vector3(0.0, height * 0.5, 0.0), Vector3(3.0, height, 3.0))


static func _log_pile(w, root: Node3D, pos: Vector3, rot_y: float, length: float, rng: RandomNumberGenerator) -> void:
	var pile := Node3D.new()
	pile.name = "LogPile"
	pile.position = pos
	pile.rotation_degrees.y = rot_y
	root.add_child(pile)
	var bark_colors := [Color(0.34, 0.22, 0.14), Color(0.40, 0.27, 0.17), Color(0.29, 0.20, 0.13)]
	var counts := [4, 3, 2]
	for tier in counts.size():
		var count: int = counts[tier]
		for index in count:
			var z: float = (float(index) - float(count - 1) * 0.5) * 1.28
			var x: float = rng.randf_range(-0.45, 0.45)
			var y := 0.68 + float(tier) * 1.14
			var bark: Color = bark_colors[rng.randi() % bark_colors.size()]
			w._pcyl(pile, "Log", Vector3(x, y, z), 0.62, length, bark, 0.02, 0.93, Vector3(0.0, 0.0, 90.0), -1.0, 10)
			for end_side in [-1.0, 1.0]:
				w._pcyl(pile, "LogEndGrain", Vector3(x + end_side * (length * 0.5 + 0.02), y, z), 0.52, 0.08, Color(0.76, 0.62, 0.42), 0.0, 0.86, Vector3(0.0, 0.0, 90.0), -1.0, 10)
	w._add_collider(root, pos + Vector3(0.0, 1.7, 0.0), Vector3(length, 3.4, 5.4), rot_y)


static func _lumber_stack(w, root: Node3D, pos: Vector3, rot_y: float, columns: int, tiers: int, color: Color) -> void:
	var node := Node3D.new()
	node.name = "LumberStack"
	node.position = pos
	node.rotation_degrees.y = rot_y
	root.add_child(node)
	for col in columns:
		var z := (float(col) - float(columns - 1) * 0.5) * 3.7
		for tier in tiers:
			var shade := color.lightened(0.03 * float((col + tier) % 3))
			w._pbox(node, "LumberBundle", Vector3(0.0, 0.55 + float(tier) * 0.95, z), Vector3(16.0, 0.86, 3.1), shade, 0.0, 0.86)
		for spacer_x in [-5.5, 0.0, 5.5]:
			w._pbox(node, "LumberSticker", Vector3(spacer_x, 0.55 + float(tiers) * 0.95 - 0.42, z), Vector3(0.38, 0.16, 3.2), Color(0.40, 0.30, 0.20), 0.0, 0.9)
	w._add_collider(root, pos + Vector3(0.0, 1.6, 0.0), Vector3(16.4, 3.4, float(columns) * 3.7 + 0.6), rot_y)


static func _conservatory(w, root: Node3D, base: Vector3) -> void:
	var node := Node3D.new()
	node.name = "GlassArboretum"
	node.position = base
	root.add_child(node)
	var glass: Material = w._mat(Color(0.62, 0.86, 0.93, 0.22), 0.12, 0.06, Color(0.18, 0.42, 0.50), 0.24, 0.24, false, true)
	var rib: Material = w._mat(Color(0.74, 0.78, 0.78), 0.62, 0.32)
	var stone := Color(0.66, 0.64, 0.59)
	var radius := 18.0
	var wall_height := 10.4
	var dome_squash := 0.58
	w._pcyl(node, "ArboretumPlinth", Vector3(0.0, 0.8, 0.0), radius + 3.2, 1.6, stone, 0.06, 0.8, Vector3.ZERO, -1.0, 40)
	w._pcyl(node, "ArboretumFloor", Vector3(0.0, 1.53, 0.0), radius + 0.2, 0.2, Color(0.46, 0.43, 0.37), 0.04, 0.88, Vector3.ZERO, -1.0, 36)
	w._mesh_cyl(node, "ArboretumGlassWall", Vector3(0.0, 1.6 + wall_height * 0.5, 0.0), radius, wall_height, glass, Vector3.ZERO, -1.0, 36)
	w._mesh_sphere(node, "ArboretumGlassDome", Vector3(0.0, 1.6 + wall_height, 0.0), radius, glass, Vector3(1.0, dome_squash, 1.0), 36)

	var segments := 14
	for index in segments:
		var angle := TAU * float(index) / float(segments)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		w._beam(node, "ArboretumRib", dir * (radius + 0.06) + Vector3(0.0, 1.6, 0.0), dir * (radius + 0.06) + Vector3(0.0, 1.6 + wall_height, 0.0), 0.16, rib, 6)
		for ring_y in [4.6, 1.6 + wall_height]:
			var next_angle := TAU * float(index + 1) / float(segments)
			var dir_next := Vector3(cos(next_angle), 0.0, sin(next_angle))
			w._beam(node, "ArboretumRing", dir * (radius + 0.06) + Vector3(0.0, ring_y, 0.0), dir_next * (radius + 0.06) + Vector3(0.0, ring_y, 0.0), 0.14, rib, 6)
		for step in 6:
			var phi0 := (float(step) / 6.0) * (PI * 0.5)
			var phi1 := (float(step + 1) / 6.0) * (PI * 0.5)
			var p0 := Vector3(dir.x * (radius + 0.06) * cos(phi0), 1.6 + wall_height + (radius + 0.06) * dome_squash * sin(phi0), dir.z * (radius + 0.06) * cos(phi0))
			var p1 := Vector3(dir.x * (radius + 0.06) * cos(phi1), 1.6 + wall_height + (radius + 0.06) * dome_squash * sin(phi1), dir.z * (radius + 0.06) * cos(phi1))
			w._beam(node, "ArboretumDomeRib", p0, p1, 0.13, rib, 6)
	var finial_y := 1.6 + wall_height + (radius + 0.06) * dome_squash
	w._pcyl(node, "ArboretumFinial", Vector3(0.0, finial_y + 1.0, 0.0), 0.5, 2.2, Color(0.82, 0.68, 0.30), 0.55, 0.32, Vector3.ZERO, 0.22, 10)
	w._mesh_sphere(node, "ArboretumFinialJewel", Vector3(0.0, finial_y + 2.4, 0.0), 0.42, w._mat(Color(0.42, 0.86, 1.0), 0.1, 0.15, Color(0.25, 0.68, 0.92), 2.8), Vector3.ONE, 10)
	var entry_dir := Vector3(0.0, 0.0, 1.0)
	for side in [-1.0, 1.0]:
		w._beam(node, "ArboretumDoorFrame", Vector3(side * 3.2, 1.6, radius + 0.2), Vector3(side * 3.2, 1.6 + 7.4, radius + 0.2), 0.28, rib, 8)
	w._beam(node, "ArboretumDoorLintel", Vector3(-3.4, 1.6 + 7.5, radius + 0.2), Vector3(3.4, 1.6 + 7.5, radius + 0.2), 0.28, rib, 8)
	w._label3d(node, "GLASS ARBORETUM", Vector3(0.0, 1.6 + wall_height + 1.7, radius + 0.5), 0.075, Color(0.76, 0.95, 1.0), Vector3.ZERO, true, 48)
	w._spawn_glass_grove(node, "ArboretumCrystalGrove", Vector2.ZERO, 11.5, 8, 1.62, 606, 0.50, 0.70)
	w._add_collider(root, base + Vector3(0.0, 10.5, 0.0), Vector3(36.0, 21.0, 36.0))
