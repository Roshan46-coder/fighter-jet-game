extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var cx: float = w.path_x(w.sector_center_z(7)) - 260.0
	var cz: float = w.sector_center_z(7)
	var top: float = w._add_platform(root, "CitadelTerrace", cx, cz, 320.0, 320.0, Color(0.39, 0.40, 0.37), 10.0)
	var stone := Color(0.47, 0.48, 0.45)
	var stone_dark := Color(0.34, 0.35, 0.34)
	var steel := Color(0.30, 0.33, 0.35)
	w._mesh_box(root, "CitadelCourtyard", Vector3(cx, top - 0.22, cz), Vector3(240.0, 0.44, 240.0), w._mat(Color(0.34, 0.33, 0.30), 0.04, 0.9))

	# Curved outer curtain wall with a grand eastern gate opening.
	var ring_radius := 150.0
	var wall_height := 13.0
	var wall_thickness := 6.0
	var segments := 24
	var wall_mat: Material = w._mat(stone, 0.06, 0.84)
	for index in segments:
		var angle := TAU * float(index) / float(segments)
		if angle < 0.28 or angle > TAU - 0.28:
			continue
		var next_angle := TAU * float(index + 1) / float(segments)
		var mid_angle := (angle + next_angle) * 0.5
		var px := cx + cos(mid_angle) * ring_radius
		var pz := cz + sin(mid_angle) * ring_radius
		var seg_len := 2.0 * ring_radius * sin(PI / float(segments)) + 1.2
		var yaw := rad_to_deg(-mid_angle - PI * 0.5)
		w._mesh_box(root, "CurtainWall", Vector3(px, top + wall_height * 0.5, pz), Vector3(seg_len, wall_height, wall_thickness), wall_mat, Vector3(0.0, yaw, 0.0))
		w._pbox(root, "CurtainWallWalkway", Vector3(px, top + wall_height + 0.25, pz), Vector3(seg_len, 0.5, wall_thickness + 0.6), stone_dark, 0.06, 0.86, Vector3(0.0, yaw, 0.0))
		for merlon in 4:
			var along := (float(merlon) - 1.5) * (seg_len / 4.0)
			var rad := Vector3(cos(mid_angle), 0.0, sin(mid_angle))
			var tang := Vector3(-sin(mid_angle), 0.0, cos(mid_angle))
			var mpos := Vector3(px, top + wall_height + 1.9, pz) + tang * along + rad * (wall_thickness * 0.5 - 0.65)
			w._pbox(root, "CurtainWallMerlon", mpos, Vector3(3.2, 2.8, 1.5), stone.lightened(0.05), 0.06, 0.82, Vector3(0.0, yaw, 0.0))
		w._add_collider(root, Vector3(px, top + wall_height * 0.5, pz), Vector3(seg_len, wall_height, wall_thickness), yaw)

	# Gatehouse: twin drum towers flanking an arched entrance.
	_gatehouse(w, root, Vector3(cx + ring_radius - 6.0, top, cz), stone, stone_dark)
	w._pbox(root, "CitadelApproachRoad", Vector3(cx + ring_radius + 22.0, top - 1.0, cz), Vector3(50.0, 0.5, 22.0), Color(0.30, 0.29, 0.27), 0.04, 0.9)
	for marker_side in [-1.0, 1.0]:
		w._pcyl(root, "ApproachBollard", Vector3(cx + ring_radius + 30.0, top - 0.3, cz + marker_side * 11.5), 0.55, 1.6, stone_dark, 0.08, 0.8, Vector3.ZERO, -1.0, 8)

	# Central keep.
	_keep(w, root, Vector3(cx, top, cz), stone, stone_dark)

	# Courtyard buildings.
	_building(w, root, Vector3(cx + 30.0, top, cz - 88.0), 0.0, Vector3(30.0, 9.0, 20.0), Color(0.42, 0.44, 0.42), Color(0.26, 0.29, 0.30), "COMMAND", 2)
	_building(w, root, Vector3(cx - 48.0, top, cz - 68.0), 16.0, Vector3(19.0, 7.2, 14.0), Color(0.40, 0.40, 0.36), Color(0.24, 0.30, 0.22), "ARMORY", 1)
	_building(w, root, Vector3(cx - 74.0, top, cz + 18.0), 0.0, Vector3(32.0, 8.2, 12.5), Color(0.52, 0.49, 0.42), Color(0.28, 0.21, 0.18), "BARRACKS A", 4)
	_building(w, root, Vector3(cx - 74.0, top, cz + 44.0), 0.0, Vector3(32.0, 8.2, 12.5), Color(0.50, 0.47, 0.41), Color(0.28, 0.21, 0.18), "BARRACKS B", 4)
	_building(w, root, Vector3(cx + 34.0, top, cz + 96.0), 90.0, Vector3(32.0, 8.2, 12.5), Color(0.51, 0.48, 0.42), Color(0.27, 0.22, 0.19), "BARRACKS C", 4)

	# Command antenna array on the command bunker.
	for ax in [-9.0, 0.0, 9.0]:
		w._pcyl(root, "CommandArrayMast", Vector3(cx + 30.0 + ax, top + 16.5, cz - 88.0), 0.2, 11.0, Color(0.56, 0.58, 0.60), 0.45, 0.45, Vector3.ZERO, -1.0, 8)
	w._pbox(root, "CommandArrayCrossbar", Vector3(cx + 30.0, top + 21.6, cz - 88.0), Vector3(22.0, 0.35, 0.5), Color(0.62, 0.64, 0.66), 0.4, 0.42)
	w._psphere(root, "CommandArrayBeacon", Vector3(cx + 30.0, top + 22.4, cz - 88.0), 0.4, Color(1.0, 0.3, 0.14), 0.0, 0.3, Vector3.ONE, 8)

	# Radio lattice mast, long-range radar and anti-aircraft batteries.
	var mast_base := Vector3(cx - 55.0, top, cz - 95.0)
	var mast: Node3D = Kit.lattice_tower(w, root, "CitadelRadioMast", mast_base, 48.0, 5.2, steel)
	w._psphere(mast, "MastBeacon", Vector3(0.0, 49.2, 0.0), 0.5, Color(1.0, 0.28, 0.12), 0.0, 0.3, Vector3.ONE, 8)
	w._pbox(mast, "MastDish", Vector3(0.0, 43.0, 2.6), Vector3(7.0, 4.2, 0.6), Color(0.72, 0.75, 0.76), 0.3, 0.45, Vector3(-20.0, 0.0, 0.0))
	Kit.radar_dish(w, root, "CitadelTargetingRadar", Vector3(cx + 68.0, top, cz + 70.0), 11.0, 10.5, -48.0, -28.0, Color(0.76, 0.79, 0.80))
	_aaa(w, root, Vector3(cx - 72.0, top, cz - 48.0), 18.0, 24.0)
	_aaa(w, root, Vector3(cx + 78.0, top, cz - 58.0), -34.0, 18.0)
	_aaa(w, root, Vector3(cx - 70.0, top, cz + 72.0), 42.0, 30.0)
	_aaa(w, root, Vector3(cx + 76.0, top, cz + 22.0), -12.0, 26.0)

	# Flagpole on the courtyard plaza.
	var plaza_x := cx + 42.0
	var plaza_z := cz + 10.0
	w._pcyl(root, "PlazaFlagBase", Vector3(plaza_x, top + 0.8, plaza_z), 4.2, 1.6, stone_dark, 0.08, 0.8, Vector3.ZERO, 3.4, 18)
	w._pbeam(root, "PlazaFlagpole", Vector3(plaza_x, top + 1.2, plaza_z), Vector3(plaza_x, top + 26.0, plaza_z), 0.22, w._mat(Color(0.74, 0.76, 0.78), 0.55, 0.32))
	w._psphere(root, "PlazaFlagpoleFinial", Vector3(plaza_x, top + 26.5, plaza_z), 0.5, Color(0.86, 0.68, 0.24), 0.65, 0.28, Vector3.ONE, 10)
	w._mesh_box(root, "PlazaFlag", Vector3(plaza_x + 3.4, top + 23.5, plaza_z), Vector3(6.2, 3.8, 0.12), w._mat(Color(0.66, 0.14, 0.12), 0.05, 0.76, Color(0.30, 0.05, 0.04), 0.25, 1.0, false, true))

	# Watchtowers standing on the curtain wall.
	var tower_angles := [55.0, 115.0, 180.0, 245.0, 305.0]
	for index in tower_angles.size():
		var angle := deg_to_rad(float(tower_angles[index]))
		var tx := cx + cos(angle) * (ring_radius - 1.6)
		var tz := cz + sin(angle) * (ring_radius - 1.6)
		var tb := Vector3(tx, top + wall_height, tz)
		var tower: Node3D = Kit.lattice_tower(w, root, "CitadelWatchTower%d" % (index + 1), tb, 24.0, 4.6, stone_dark)
		w._pbox(tower, "WatchCabin", Vector3(0.0, 25.0, 0.0), Vector3(6.4, 3.2, 6.4), stone, 0.08, 0.8)
		w._pprism(tower, "WatchRoof", Vector3(0.0, 28.7, 0.0), Vector3(8.2, 3.4, 8.2), Color(0.28, 0.24, 0.22), 0.08, 0.74)
		w._mesh_box(tower, "WatchSlit", Vector3(0.0, 25.5, 3.25), Vector3(4.4, 1.1, 0.12), w._mat(Color(1.0, 0.68, 0.30), 0.0, 0.3, Color(1.0, 0.56, 0.20), 1.7))
		w._psphere(tower, "WatchLantern", Vector3(0.0, 31.1, 0.0), 0.42, Color(1.0, 0.34, 0.14), 0.0, 0.3, Vector3.ONE, 8)
		w._add_collider(root, tb + Vector3(0.0, 25.0, 0.0), Vector3(6.6, 3.6, 6.6))
		if index == 0 or index == 4:
			var spot := SpotLight3D.new()
			spot.name = "WatchSearchlight"
			spot.position = tb + Vector3(0.0, 26.0, 0.0)
			spot.rotation_degrees = Vector3(-14.0, -104.0, 0.0)
			spot.light_color = Color(0.80, 0.90, 1.0)
			spot.light_energy = 6.0
			spot.spot_range = 260.0
			spot.spot_angle = 14.0
			spot.spot_attenuation = 0.8
			spot.shadow_enabled = false
			root.add_child(spot)


static func _gatehouse(w, root: Node3D, base: Vector3, stone: Color, stone_dark: Color) -> void:
	var node := Node3D.new()
	node.name = "CitadelGatehouse"
	node.position = base
	root.add_child(node)
	for side in [-1.0, 1.0]:
		w._pcyl(node, "GateTower", Vector3(0.0, 22.0, side * 31.0), 12.0, 44.0, stone, 0.06, 0.82, Vector3.ZERO, 11.2, 24)
		w._pcyl(node, "GateTowerBatter", Vector3(0.0, 42.5, side * 31.0), 13.4, 3.6, stone.lightened(0.05), 0.06, 0.8, Vector3.ZERO, 13.6, 24)
		w._pcyl(node, "GateTowerCornice", Vector3(0.0, 44.8, side * 31.0), 13.0, 1.2, stone_dark, 0.08, 0.8, Vector3.ZERO, -1.0, 24)
		for merlon in 12:
			var mangle := TAU * float(merlon) / 12.0
			w._pbox(node, "GateTowerMerlon", Vector3(cos(mangle) * 12.4, 46.2, side * 31.0 + sin(mangle) * 12.4), Vector3(3.6, 2.8, 2.6), stone.lightened(0.05), 0.06, 0.82, Vector3(0.0, -rad_to_deg(mangle), 0.0))
		for band_y in [14.0, 28.0]:
			w._pcyl(node, "GateTowerBand", Vector3(0.0, band_y, side * 31.0), 12.2, 0.8, stone_dark, 0.08, 0.82, Vector3.ZERO, -1.0, 24)
		w._mesh_box(node, "GateTowerWindow", Vector3(12.05, 24.0, side * 31.0), Vector3(0.3, 3.4, 1.4), w._mat(Color(1.0, 0.66, 0.28), 0.0, 0.3, Color(1.0, 0.52, 0.18), 1.5))
		w._psphere(node, "GateTowerBeacon", Vector3(0.0, 48.0, side * 31.0), 0.5, Color(1.0, 0.32, 0.12), 0.0, 0.3, Vector3.ONE, 8)
		w._add_collider(root, Vector3(base.x, base.y + 23.0, base.z + side * 31.0), Vector3(23.0, 46.0, 23.0))
	w._pbox(node, "GateBridgeLintel", Vector3(0.0, 31.5, 0.0), Vector3(12.0, 9.0, 52.0), stone, 0.06, 0.82)
	w._pbox(node, "GateBridgeWalk", Vector3(0.0, 36.4, 0.0), Vector3(13.0, 0.8, 60.0), stone_dark, 0.08, 0.82)
	for merlon_z in range(-24, 25, 8):
		w._pbox(node, "GateBridgeMerlon", Vector3(5.6, 38.0, float(merlon_z)), Vector3(1.8, 2.4, 3.4), stone.lightened(0.05), 0.06, 0.82)
	w._pbox(node, "GateArchTop", Vector3(0.0, 22.5, 0.0), Vector3(9.0, 5.0, 52.0), stone_dark, 0.06, 0.84)
	for side in [-1.0, 1.0]:
		w._pbox(node, "GatePortcullis", Vector3(-5.2, 12.5, side * 14.0 + side * 0.0), Vector3(0.6, 16.0, 7.0), Color(0.20, 0.22, 0.23), 0.5, 0.45)
	w._pbox(node, "GateBanner", Vector3(6.18, 31.0, 0.0), Vector3(0.18, 6.4, 16.0), Color(0.56, 0.14, 0.12), 0.05, 0.78)
	w._label3d(node, "FORT CITADEL", Vector3(6.3, 31.2, 0.0), 0.105, Color(0.94, 0.86, 0.68), Vector3(0.0, 90.0, 0.0), false, 64)
	w._add_collider(root, base + Vector3(0.0, 32.0, 0.0), Vector3(13.0, 11.0, 52.0))
	for side in [-1.0, 1.0]:
		w._pbox(node, "GateRoadSlab", Vector3(6.0, 0.22, side * 15.5), Vector3(34.0, 0.44, 14.0), Color(0.30, 0.29, 0.27), 0.04, 0.9)


static func _keep(w, root: Node3D, base: Vector3, stone: Color, stone_dark: Color) -> void:
	var node := Node3D.new()
	node.name = "CitadelKeep"
	node.position = base
	root.add_child(node)
	w._pbox(node, "KeepLower", Vector3(0.0, 9.0, 0.0), Vector3(42.0, 18.0, 36.0), stone, 0.06, 0.84)
	w._pbox(node, "KeepChamfer", Vector3(0.0, 17.4, 0.0), Vector3(44.4, 1.6, 38.4), stone.lightened(0.05), 0.06, 0.82)
	w._pbox(node, "KeepUpper", Vector3(0.0, 28.5, 0.0), Vector3(30.0, 21.0, 26.0), stone, 0.06, 0.84)
	w._pbox(node, "KeepRoof", Vector3(0.0, 39.4, 0.0), Vector3(32.4, 1.0, 28.4), stone_dark, 0.08, 0.84)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tx: float = float(corner.x) * 17.5
		var tz: float = float(corner.y) * 14.0
		w._pcyl(node, "KeepTower", Vector3(tx, 22.0, tz), 6.4, 44.0, stone.lightened(0.03), 0.06, 0.83, Vector3.ZERO, 6.0, 18)
		w._pcyl(node, "KeepTowerCornice", Vector3(tx, 44.8, tz), 7.4, 1.6, stone_dark, 0.08, 0.82, Vector3.ZERO, -1.0, 18)
		for merlon in 8:
			var ma := TAU * float(merlon) / 8.0
			w._pbox(node, "KeepTowerMerlon", Vector3(tx + cos(ma) * 6.2, 46.4, tz + sin(ma) * 6.2), Vector3(2.2, 2.4, 2.2), stone.lightened(0.05), 0.06, 0.82, Vector3(0.0, -rad_to_deg(ma), 0.0))
	for merlon_x in range(-14, 15, 4):
		w._pbox(node, "KeepRoofMerlon", Vector3(float(merlon_x), 40.6, -13.4), Vector3(2.4, 2.2, 1.4), stone.lightened(0.05), 0.06, 0.82)
		w._pbox(node, "KeepRoofMerlon", Vector3(float(merlon_x), 40.6, 13.4), Vector3(2.4, 2.2, 1.4), stone.lightened(0.05), 0.06, 0.82)
	var glow: Material = w._mat(Color(1.0, 0.68, 0.30), 0.0, 0.3, Color(1.0, 0.54, 0.18), 1.5)
	for wz in [-9.0, -3.0, 3.0, 9.0]:
		w._mesh_box(node, "KeepUpperWindow", Vector3(15.06, 29.0, wz), Vector3(0.16, 3.2, 1.3), glow)
	for wz in [-12.0, 12.0]:
		w._mesh_box(node, "KeepLowerWindow", Vector3(21.06, 10.5, wz), Vector3(0.16, 2.8, 1.2), glow)
	w._pbox(node, "KeepDoor", Vector3(21.12, 4.0, 0.0), Vector3(0.28, 8.0, 5.4), Color(0.22, 0.15, 0.10), 0.1, 0.82)
	for step in 4:
		w._pbox(node, "KeepDoorStep", Vector3(22.0 + float(step) * 1.4, 0.5 + float(3 - step) * 0.55, 0.0), Vector3(1.6, 0.55, 7.0), stone_dark, 0.08, 0.84)
	w._label3d(node, "FORT CITADEL", Vector3(15.15, 35.2, 0.0), 0.085, Color(0.94, 0.86, 0.68), Vector3(0.0, 90.0, 0.0), false, 64)
	w._pbeam(node, "KeepFlagpole", Vector3(-8.0, 39.8, -6.0), Vector3(-8.0, 55.0, -6.0), 0.2, w._mat(Color(0.70, 0.72, 0.74), 0.5, 0.36))
	w._mesh_box(node, "KeepFlag", Vector3(-5.0, 52.6, -6.0), Vector3(5.4, 3.2, 0.12), w._mat(Color(0.68, 0.14, 0.12), 0.05, 0.76, Color(0.3, 0.05, 0.04), 0.2, 1.0, false, true))
	w._add_collider(root, base + Vector3(0.0, 20.0, 0.0), Vector3(44.0, 40.0, 38.0))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		w._add_collider(root, base + Vector3(float(corner.x) * 17.5, 22.0, float(corner.y) * 14.0), Vector3(13.0, 44.0, 13.0))


static func _building(w, root: Node3D, base: Vector3, rot_y: float, size: Vector3, wall: Color, roof: Color, title: String, windows: int) -> void:
	var node := Node3D.new()
	node.name = title.capitalize().replace(" ", "")
	node.position = base
	node.rotation_degrees.y = rot_y
	root.add_child(node)
	w._pbox(node, "Walls", Vector3(0.0, size.y * 0.5, 0.0), size, wall, 0.07, 0.82)
	w._pprism(node, "Roof", Vector3(0.0, size.y + size.z * 0.14, 0.0), Vector3(size.z + 1.2, size.z * 0.30, size.x + 1.2), roof, 0.08, 0.74, Vector3(0.0, 90.0, 0.0))
	w._pbox(node, "RoofRidge", Vector3(0.0, size.y + size.z * 0.145 + size.z * 0.15, 0.0), Vector3(size.x + 1.3, 0.35, 0.5), roof.lightened(0.12), 0.1, 0.7)
	var glow: Material = w._mat(Color(1.0, 0.70, 0.34), 0.0, 0.3, Color(1.0, 0.56, 0.20), 1.3)
	for index in windows:
		var wx := lerpf(-size.x * 0.34, size.x * 0.34, float(index) / float(maxi(windows - 1, 1)))
		w._mesh_box(node, "Window", Vector3(wx, size.y * 0.55, -size.z * 0.5 - 0.08), Vector3(2.4, 1.8, 0.14), glow)
		w._mesh_box(node, "WindowBack", Vector3(wx, size.y * 0.55, size.z * 0.5 + 0.08), Vector3(2.4, 1.8, 0.14), glow)
	w._pbox(node, "Door", Vector3(0.0, size.y * 0.38, -size.z * 0.5 - 0.12), Vector3(2.6, size.y * 0.74, 0.22), Color(0.20, 0.16, 0.12), 0.1, 0.82)
	w._label3d(node, title, Vector3(0.0, size.y * 0.68, -size.z * 0.5 - 0.25), 0.06, Color(0.95, 0.88, 0.70), Vector3.ZERO, false, 48)
	w._add_collider(root, base + Vector3(0.0, size.y * 0.5 + 1.0, 0.0), Vector3(size.x + 1.0, size.y + size.z * 0.30, size.z + 1.0), rot_y)


static func _aaa(w, root: Node3D, base: Vector3, yaw_deg: float, elevation_deg: float) -> void:
	var node := Node3D.new()
	node.name = "CitadelAAABattery"
	node.position = base
	node.rotation_degrees.y = yaw_deg
	root.add_child(node)
	var metal := Color(0.34, 0.38, 0.31)
	w._pcyl(node, "AAASandbagRing", Vector3(0.0, 1.2, 0.0), 8.2, 2.4, Color(0.50, 0.46, 0.35), 0.02, 0.92, Vector3.ZERO, 7.2, 16)
	w._pcyl(node, "AAATurretRing", Vector3(0.0, 2.6, 0.0), 4.2, 1.6, Color(0.30, 0.33, 0.28), 0.25, 0.7, Vector3.ZERO, -1.0, 16)
	w._pbox(node, "AAATurret", Vector3(0.0, 4.2, 0.0), Vector3(6.8, 3.4, 6.2), metal, 0.25, 0.62)
	w._pbox(node, "AAATurretShield", Vector3(0.0, 4.5, -3.4), Vector3(6.0, 2.8, 0.6), metal.darkened(0.14), 0.25, 0.62, Vector3(-18.0, 0.0, 0.0))
	var el := deg_to_rad(elevation_deg)
	for side in [-1.0, 1.0]:
		var start := Vector3(side * 1.25, 4.6, -2.4)
		var barrel_dir := Vector3(0.0, sin(el), -cos(el))
		w._pbeam(node, "AAABarrel", start, start + barrel_dir * 15.0, 0.24, w._mat(Color(0.18, 0.20, 0.21), 0.55, 0.4))
		w._pcyl(node, "AAAMuzzleBrake", start + barrel_dir * 15.0, 0.36, 1.2, Color(0.14, 0.15, 0.16), 0.55, 0.4, Vector3(-rad_to_deg(elevation_deg) - 90.0, 0.0, 0.0), -1.0, 8)
	w._psphere(node, "AAARadarDome", Vector3(1.8, 6.3, 0.8), 0.75, Color(0.66, 0.72, 0.68), 0.2, 0.42, Vector3.ONE, 10)
	w._add_collider(root, base + Vector3(0.0, 4.4, 0.0), Vector3(13.0, 8.8, 13.0))
