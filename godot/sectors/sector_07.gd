extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7707
	var ground: float = w.AIRBASE_PAD_Y
	var base_y := ground + 0.62
	var asphalt: Material = w._mat(Color(0.15, 0.16, 0.17), 0.04, 0.9)
	var apron_mat: Material = w._mat(Color(0.38, 0.39, 0.39), 0.05, 0.86)
	var white: Material = w._mat(Color(0.88, 0.88, 0.84), 0.0, 0.68)
	var yellow: Material = w._mat(Color(0.90, 0.70, 0.14), 0.0, 0.64)
	var stripe_mat: Material = white

	# Main runway, shoulders and connecting taxiways.
	var runway_z := -24400.0
	var runway_len := 1820.0
	w._mesh_box(root, "AirbaseRunwaySlab", Vector3(0.0, ground + 0.3, runway_z), Vector3(62.0, 0.6, runway_len), asphalt)
	for side in [-1.0, 1.0]:
		w._pbox(root, "AirbaseRunwayShoulder", Vector3(side * 33.5, ground + 0.22, runway_z), Vector3(5.0, 0.44, runway_len + 20.0), Color(0.42, 0.43, 0.42), 0.05, 0.88)
	w._mesh_box(root, "AirbaseApron", Vector3(150.0, ground + 0.3, -24000.0), Vector3(200.0, 0.6, 330.0), apron_mat)
	w._mesh_box(root, "AirbaseTaxiwayNorth", Vector3(40.0, ground + 0.29, -24020.0), Vector3(20.0, 0.58, 19.0), asphalt)
	w._mesh_box(root, "AirbaseTaxiwaySouth", Vector3(40.0, ground + 0.29, -24680.0), Vector3(20.0, 0.58, 19.0), asphalt)
	w._mesh_box(root, "AirbaseTaxiwayService", Vector3(-42.0, ground + 0.27, -24580.0), Vector3(18.0, 0.54, 16.0), asphalt)

	# Painted runway markings.
	var marking_y := ground + 0.66
	for side in [-1.0, 1.0]:
		w._pbox(root, "RunwayEdgeLine", Vector3(side * 28.2, marking_y, runway_z), Vector3(0.55, 0.05, runway_len - 40.0), white, 0.0, 0.7)
	var z := -25240.0
	while z <= -23560.0:
		w._pbox(root, "RunwayCentreDash", Vector3(0.0, marking_y, z), Vector3(1.0, 0.05, 14.0), white, 0.0, 0.7)
		z += 30.0
	for end_sign in [-1.0, 1.0]:
		var base_z: float = runway_z + end_sign * 880.0
		for column in 8:
			var cx := (float(column) - 3.5) * 6.4
			w._pbox(root, "RunwayThresholdStripe", Vector3(cx, marking_y, base_z - end_sign * 32.0), Vector3(2.6, 0.06, 30.0), white, 0.0, 0.7)
		for pair in 2:
			var aim_z: float = base_z - end_sign * (190.0 + float(pair) * 70.0)
			for side in [-1.0, 1.0]:
				w._pbox(root, "RunwayAimBlock", Vector3(side * 9.5, marking_y, aim_z), Vector3(5.4, 0.06, 30.0), white, 0.0, 0.7)
		for pair in 2:
			var touch_z: float = base_z - end_sign * (125.0 + float(pair) * 28.0)
			for side in [-1.0, 1.0]:
				for row in 3:
					w._pbox(root, "RunwayTouchdownBar", Vector3(side * (6.5 + float(row) * 2.8), marking_y, touch_z), Vector3(1.3, 0.06, 14.0), white, 0.0, 0.7)
	w._label3d(root, "36", Vector3(0.0, marking_y + 0.18, -23628.0), 0.26, Color(0.9, 0.9, 0.86), Vector3(-90.0, 0.0, 0.0), false, 64)
	w._label3d(root, "18", Vector3(0.0, marking_y + 0.18, -25172.0), 0.26, Color(0.9, 0.9, 0.86), Vector3(-90.0, 180.0, 0.0), false, 64)
	for ti in 8:
		var tx := 44.0 + float(ti) * 2.2
		w._pbox(root, "TaxiwayCentreline", Vector3(tx, ground + 0.62, -24020.0), Vector3(1.1, 0.05, 10.0), yellow, 0.0, 0.66)
	for tx in [140.0, 200.0]:
		w._pbox(root, "ApronGuidanceLine", Vector3(tx, ground + 0.64, -24000.0), Vector3(0.8, 0.05, 290.0), yellow, 0.0, 0.66)

	# Runway edge lighting.
	var light_blue: Material = w._mat(Color(0.28, 0.62, 1.0), 0.0, 0.25, Color(0.20, 0.52, 1.0), 2.6)
	var light_green: Material = w._mat(Color(0.25, 1.0, 0.45), 0.0, 0.25, Color(0.18, 0.9, 0.36), 2.8)
	var light_red: Material = w._mat(Color(1.0, 0.24, 0.16), 0.0, 0.25, Color(1.0, 0.16, 0.10), 2.8)
	for side in [-1.0, 1.0]:
		for index in 20:
			var lz := runway_z - 870.0 + float(index) * (1740.0 / 19.0)
			w._mesh_sphere(root, "RunwayEdgeLight", Vector3(side * 29.6, ground + 1.0, lz), 0.38, light_blue, Vector3(1.0, 0.8, 1.0), 6)
		for index in 4:
			var offset := 6.0 + float(index) * 5.0
			w._mesh_sphere(root, "RunwayEndLightGreen", Vector3(side * offset, ground + 1.0, -23472.0), 0.42, light_green, Vector3(1.0, 0.8, 1.0), 6)
			w._mesh_sphere(root, "RunwayEndLightRed", Vector3(side * offset, ground + 1.0, -25328.0), 0.42, light_red, Vector3(1.0, 0.8, 1.0), 6)

	# Hardened aircraft shelters and parked fighters on the east apron.
	var hangar_colors := [Color(0.44, 0.47, 0.45), Color(0.50, 0.51, 0.48), Color(0.40, 0.43, 0.44)]
	for index in 3:
		var hz := -24090.0 + float(index) * 90.0
		Kit.hangar(w, root, "AirbaseHardenedShelter%d" % (index + 1), Vector3(190.0, base_y, hz), 90.0, 54.0, 15.0, 46.0, hangar_colors[index], Color(0.26, 0.30, 0.31))
		w._pbox(root, "ShelterApronNumber", Vector3(154.0, ground + 0.65, hz), Vector3(9.0, 0.06, 14.0), Color(0.22, 0.24, 0.25), 0.05, 0.85)
		w._label3d(root, "SHELTER %d" % (index + 1), Vector3(152.0, ground + 0.72, hz), 0.075, Color(0.92, 0.88, 0.72), Vector3(-90.0, 0.0, 0.0), false, 48)
	var aircraft_colors := [Color(0.52, 0.55, 0.56), Color(0.36, 0.42, 0.36), Color(0.40, 0.47, 0.56), Color(0.58, 0.59, 0.57)]
	for index in 4:
		Kit.parked_aircraft(w, root, Vector3(106.0, base_y, -24095.0 + float(index) * 70.0), 90.0, 1.55, aircraft_colors[index])
		w._pbox(root, "AircraftChock", Vector3(106.0, base_y + 0.2, -24095.0 + float(index) * 70.0), Vector3(2.2, 0.25, 12.0), Color(0.9, 0.62, 0.14), 0.1, 0.6)

	# Control tower beside the apron.
	_control_tower(w, root, Vector3(76.0, base_y, -24680.0))

	# West-side fuel farm.
	var fuel_top: float = w._add_platform(root, "FuelFarmContainment", -154.0, -24912.0, 132.0, 146.0, Color(0.52, 0.53, 0.50), 7.0)
	for tank_index in 4:
		var tx := -184.0 + float(tank_index % 2) * 60.0
		var tz := -24952.0 + float(tank_index / 2) * 80.0
		var tank_color := Color(0.86, 0.84, 0.77) if tank_index != 2 else Color(0.78, 0.80, 0.80)
		var band_color := Color(0.72, 0.22, 0.16) if tank_index % 2 == 0 else Color(0.20, 0.42, 0.26)
		_fuel_tank(w, root, Vector3(tx, fuel_top, tz), 11.5, 23.0, tank_color, band_color)
		w._label3d(root, "FUEL %d" % (tank_index + 1), Vector3(tx, fuel_top + 15.0, tz + 11.7), 0.075, Color(0.20, 0.22, 0.24), Vector3.ZERO, false, 48)
	for pz in [-24992.0, -24852.0]:
		w._pbeam(root, "FuelPipeHeader", Vector3(-206.0, fuel_top + 1.4, pz), Vector3(-104.0, fuel_top + 1.4, pz), 0.36, Color(0.62, 0.55, 0.26), 0.5, 0.42)
	for tx in [-198.0, -110.0]:
		w._pbeam(root, "FuelPipeBranch", Vector3(tx, fuel_top + 1.4, -24952.0), Vector3(tx, fuel_top + 1.4, -24872.0), 0.30, Color(0.62, 0.55, 0.26), 0.5, 0.42)

	# Logistics warehouses west of the runway.
	for index in 3:
		_warehouse(w, root, Vector3(-116.0, base_y, -24500.0 + float(index) * 120.0), index)

	# Radar complex and radome.
	var radar_top: float = w._add_platform(root, "RadarComplexPlatform", -178.0, -24120.0, 116.0, 108.0, Color(0.44, 0.45, 0.42), 8.0)
	_radome(w, root, "AirbaseRadome", Vector3(-198.0, radar_top, -24140.0), 11.5)
	Kit.radar_dish(w, root, "AirbaseLongRangeRadar", Vector3(-154.0, radar_top, -24100.0), 11.0, 10.5, -46.0, -24.0, Color(0.76, 0.78, 0.78))
	w._pbox(root, "RadarControlShed", Vector3(-180.0, radar_top + 3.4, -24092.0), Vector3(26.0, 6.8, 16.0), Color(0.48, 0.50, 0.48), 0.14, 0.64)
	w._pbox(root, "RadarShedRoof", Vector3(-180.0, radar_top + 7.1, -24092.0), Vector3(28.0, 0.8, 18.0), Color(0.26, 0.29, 0.30), 0.25, 0.55)
	w._add_collider(root, Vector3(-180.0, radar_top + 3.6, -24092.0), Vector3(26.0, 7.4, 16.0))

	# Earth-covered munitions bunkers.
	for index in 3:
		_bunker(w, root, Vector3(-184.0, base_y, -23810.0 + float(index) * 150.0), rng, index)

	# Perimeter fence.
	var fence_x := 252.0
	var fence_z_near := -23420.0
	var fence_z_far := -25392.0
	var fence_mat: Material = w._mat(Color(0.30, 0.32, 0.33), 0.4, 0.55)
	for side in [-1.0, 1.0]:
		for index in 24:
			var fz := lerpf(fence_z_near, fence_z_far, float(index) / 23.0)
			w._pcyl(root, "AirbaseFencePost", Vector3(side * fence_x, base_y + 1.5, fz), 0.11, 3.0, Color(0.30, 0.32, 0.33), 0.4, 0.55, Vector3.ZERO, -1.0, 6)
		for rail in [1.0, 2.2, 2.85]:
			w._pbeam(root, "AirbaseFenceRail", Vector3(side * fence_x, base_y + rail, fence_z_near), Vector3(side * fence_x, base_y + rail, fence_z_far), 0.075, fence_mat)
	for end_z in [fence_z_near, fence_z_far]:
		for index in 13:
			var fx := lerpf(-fence_x, fence_x, float(index) / 12.0)
			w._pcyl(root, "AirbaseFencePost", Vector3(fx, base_y + 1.5, end_z), 0.11, 3.0, Color(0.30, 0.32, 0.33), 0.4, 0.55, Vector3.ZERO, -1.0, 6)
		for rail in [1.0, 2.2, 2.85]:
			w._pbeam(root, "AirbaseFenceRail", Vector3(-fence_x, base_y + rail, end_z), Vector3(fence_x, base_y + rail, end_z), 0.075, fence_mat)

	# Access road ribbon leaving the east gate.
	var access_x := func(az: float) -> float: return 268.0 + 24.0 * sin((az + 24400.0) * 0.007)
	var access_y := func(az: float) -> float: return w.get_height(float(access_x.call(az)), az) + 1.35
	var access_width := func(_az: float) -> float: return 11.0
	w._add_ribbon(root, "AirbaseAccessRoad", -23520.0, -25280.0, 22, access_x, access_y, access_width, asphalt)

	# Ground support vehicles.
	var truck_data := [
		[Vector3(146.0, base_y, -23875.0), 90.0, Color(0.76, 0.62, 0.20)],
		[Vector3(58.0, base_y, -24120.0), 0.0, Color(0.74, 0.26, 0.20)],
		[Vector3(-56.0, base_y, -24640.0), 90.0, Color(0.30, 0.44, 0.58)],
		[Vector3(-214.0, fuel_top, -24810.0), 0.0, Color(0.84, 0.68, 0.16)],
	]
	for data in truck_data:
		Kit.truck(w, root, data[0], float(data[1]), data[2], 1.0 if data[0].y < fuel_top else 0.85)


static func _control_tower(w, root: Node3D, base: Vector3) -> void:
	var concrete := Color(0.62, 0.63, 0.61)
	var dark := Color(0.20, 0.23, 0.25)
	var glass: Material = w._mat(Color(0.14, 0.34, 0.42), 0.4, 0.08, Color(0.16, 0.44, 0.52), 0.9)
	var node := Node3D.new()
	node.name = "AirbaseControlTower"
	node.position = base
	root.add_child(node)
	w._pbox(node, "TowerAnnex", Vector3(4.0, 4.5, 0.0), Vector3(18.0, 9.0, 20.0), concrete.darkened(0.08), 0.1, 0.7)
	w._pbox(node, "TowerShaft", Vector3(0.0, 13.0, 0.0), Vector3(8.0, 26.0, 8.0), concrete, 0.08, 0.72)
	w._pbox(node, "TowerFlare", Vector3(0.0, 24.5, 0.0), Vector3(11.6, 1.4, 11.6), concrete.lightened(0.08), 0.08, 0.68)
	w._pbox(node, "TowerCab", Vector3(0.0, 28.4, 0.0), Vector3(13.0, 5.4, 13.0), dark, 0.35, 0.46)
	w._mesh_box(node, "TowerCabGlassNorth", Vector3(0.0, 28.8, 6.55), Vector3(11.6, 3.2, 0.18), glass)
	w._mesh_box(node, "TowerCabGlassSouth", Vector3(0.0, 28.8, -6.55), Vector3(11.6, 3.2, 0.18), glass)
	w._mesh_box(node, "TowerCabGlassEast", Vector3(6.55, 28.8, 0.0), Vector3(0.18, 3.2, 11.6), glass)
	w._mesh_box(node, "TowerCabGlassWest", Vector3(-6.55, 28.8, 0.0), Vector3(0.18, 3.2, 11.6), glass)
	w._pbox(node, "TowerRoof", Vector3(0.0, 31.6, 0.0), Vector3(15.0, 1.2, 15.0), Color(0.34, 0.37, 0.39), 0.25, 0.55)
	w._pbeam(node, "TowerMast", Vector3(0.0, 32.0, 0.0), Vector3(0.0, 43.0, 0.0), 0.24, w._mat(Color(0.64, 0.66, 0.66), 0.4, 0.45))
	w._pbox(node, "TowerRadarBar", Vector3(0.0, 38.5, 0.0), Vector3(5.4, 0.4, 1.4), Color(0.76, 0.78, 0.78), 0.35, 0.42)
	w._psphere(node, "TowerBeacon", Vector3(0.0, 43.4, 0.0), 0.45, Color(1.0, 0.30, 0.12), 0.0, 0.3, Vector3.ONE, 8)
	w._label3d(node, "AIRBASE TOWER", Vector3(0.0, 24.5, 5.9), 0.075, Color(0.94, 0.86, 0.62), Vector3.ZERO, false, 48)
	w._add_collider(root, base + Vector3(0.0, 16.0, 0.0), Vector3(13.0, 32.0, 13.0))


static func _fuel_tank(w, root: Node3D, base: Vector3, radius: float, height: float, color: Color, band: Color) -> void:
	w._pcyl(root, "FuelTankShell", base + Vector3(0.0, height * 0.5, 0.0), radius, height, color, 0.26, 0.52, Vector3.ZERO, -1.0, 24)
	w._mesh_cyl(root, "FuelTankBand", base + Vector3(0.0, height * 0.64, 0.0), radius + 0.16, 2.4, w._mat(band, 0.22, 0.5), Vector3.ZERO, -1.0, 24)
	w._mesh_sphere(root, "FuelTankRoof", base + Vector3(0.0, height, 0.0), radius, w._mat(color, 0.26, 0.52), Vector3(1.0, 0.26, 1.0), 20)
	w._pcyl(root, "FuelTankVent", base + Vector3(0.0, height + radius * 0.30, 0.0), 0.9, 2.6, Color(0.34, 0.36, 0.37), 0.4, 0.5, Vector3.ZERO, 0.7, 8)
	for side in [-1.0, 1.0]:
		w._pbeam(root, "FuelTankLadderRail", base + Vector3(side * 0.55, 0.0, radius + 0.42), base + Vector3(side * 0.55, height + 0.4, radius + 0.42), 0.08, w._mat(Color(0.32, 0.34, 0.35), 0.45, 0.45))
	for rung in 9:
		var ry := 2.0 + float(rung) * 2.5
		w._pbeam(root, "FuelTankLadderRung", base + Vector3(-0.55, ry, radius + 0.42), base + Vector3(0.55, ry, radius + 0.42), 0.06, w._mat(Color(0.32, 0.34, 0.35), 0.45, 0.45))
	w._add_collider(root, base + Vector3(0.0, height * 0.5, 0.0), Vector3(radius * 2.0, height, radius * 2.0))


static func _warehouse(w, root: Node3D, base: Vector3, index: int) -> void:
	var colors := [Color(0.60, 0.58, 0.50), Color(0.48, 0.53, 0.51), Color(0.55, 0.50, 0.44)]
	var wall_color: Color = colors[index % colors.size()]
	var node := Node3D.new()
	node.name = "LogisticsDepot%d" % (index + 1)
	node.position = base
	root.add_child(node)
	var width := 42.0
	var height := 10.5
	var length := 70.0
	w._pbox(node, "DepotBody", Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, length), wall_color, 0.12, 0.74)
	w._pbox(node, "DepotRoof", Vector3(0.0, height + 0.45, 0.0), Vector3(width + 2.0, 0.9, length + 2.0), Color(0.25, 0.28, 0.30), 0.25, 0.55)
	w._pbox(node, "DepotRoofRidge", Vector3(0.0, height + 1.25, 0.0), Vector3(6.0, 0.7, length * 0.82), Color(0.48, 0.52, 0.54), 0.35, 0.46)
	for door_z in [-18.0, 0.0, 18.0]:
		w._mesh_box(node, "DepotRollerDoor", Vector3(width * 0.5 + 0.1, 4.4, door_z), Vector3(0.24, 7.4, 13.0), w._mat(Color(0.24, 0.27, 0.29), 0.35, 0.5))
		for slat in 5:
			w._pbox(node, "DepotDoorSlat", Vector3(width * 0.5 + 0.25, 1.4 + float(slat) * 1.45, door_z), Vector3(0.12, 0.16, 12.6), Color(0.42, 0.45, 0.47), 0.3, 0.5)
		w._pbox(node, "DepotDoorLamp", Vector3(width * 0.5 + 0.4, 8.7, door_z), Vector3(0.35, 0.4, 2.4), Color(1.0, 0.76, 0.36), 0.0, 0.35)
	for sz in [-1.0, 1.0]:
		w._mesh_box(node, "DepotHighWindow", Vector3(0.0, 8.6, sz * (length * 0.5 + 0.08)), Vector3(26.0, 1.1, 0.16), w._mat(Color(0.16, 0.30, 0.36), 0.3, 0.14, Color(0.12, 0.26, 0.32), 0.5))
	w._label3d(node, "DEPOT %02d" % (index + 1), Vector3(width * 0.5 + 0.28, 9.4, 0.0), 0.08, Color(0.95, 0.90, 0.76), Vector3(0.0, 90.0, 0.0), false, 48)
	w._add_collider(root, base + Vector3(0.0, height * 0.5 + 0.4, 0.0), Vector3(width + 2.0, height + 1.2, length + 2.0))


static func _bunker(w, root: Node3D, base: Vector3, rng: RandomNumberGenerator, index: int) -> void:
	var node := Node3D.new()
	node.name = "MunitionsBunker%d" % (index + 1)
	node.position = base
	root.add_child(node)
	var earth := Color(0.32, 0.37, 0.30)
	var concrete := Color(0.46, 0.47, 0.44)
	w._pbox(node, "BunkerBody", Vector3(0.0, 3.0, 0.0), Vector3(27.0, 6.0, 17.0), concrete, 0.06, 0.82)
	w._mesh_cyl(node, "BunkerRoof", Vector3(0.0, 6.0, 0.0), 8.5, 27.4, w._mat(earth, 0.04, 0.92), Vector3(0.0, 0.0, 90.0), -1.0, 20)
	w._pbox(node, "BunkerPortal", Vector3(0.0, 3.9, 8.6), Vector3(12.0, 7.8, 1.4), concrete.lightened(0.08), 0.08, 0.74)
	w._mesh_box(node, "BunkerBlastDoor", Vector3(0.0, 3.2, 9.36), Vector3(7.6, 5.8, 0.28), w._mat(Color(0.20, 0.23, 0.25), 0.42, 0.5))
	w._pbox(node, "BunkerHazardStripe", Vector3(0.0, 6.5, 9.38), Vector3(8.8, 0.5, 0.2), Color(0.88, 0.68, 0.14), 0.15, 0.55)
	for side in [-1.0, 1.0]:
		w._pcyl(node, "BunkerVent", Vector3(side * 9.0, 9.4, -2.0), 0.9, 4.0, Color(0.30, 0.32, 0.33), 0.35, 0.5, Vector3.ZERO, 0.65, 10)
	w._psphere(node, "BunkerLamp", Vector3(0.0, 8.7, 9.5), 0.36, Color(1.0, 0.68, 0.26), 0.0, 0.3, Vector3.ONE, 8)
	w._label3d(node, "MUNITIONS %d" % (index + 1), Vector3(0.0, 7.9, 9.45), 0.06, Color(0.92, 0.84, 0.62), Vector3.ZERO, false, 48)
	w._add_collider(root, base + Vector3(0.0, 6.4, 0.0), Vector3(27.4, 12.8, 17.4))


static func _radome(w, root: Node3D, node_name: String, base: Vector3, radius: float) -> void:
	var node := Node3D.new()
	node.name = node_name
	node.position = base
	root.add_child(node)
	var white := Color(0.86, 0.88, 0.88)
	w._pcyl(node, "RadomePlinth", Vector3(0.0, 1.6, 0.0), radius * 0.58, 3.2, Color(0.48, 0.50, 0.50), 0.2, 0.62, Vector3.ZERO, -1.0, 20)
	w._psphere(node, "RadomeDome", Vector3(0.0, 3.2 + radius, 0.0), radius, white, 0.12, 0.32, Vector3.ONE, 24)
	w._psphere(node, "RadomeSeamBand", Vector3(0.0, 3.2 + radius, 0.0), radius * 1.012, Color(0.60, 0.64, 0.66), 0.25, 0.44, Vector3(1.0, 0.065, 1.0), 24)
	w._psphere(node, "RadomeSeamBandVertical", Vector3(0.0, 3.2 + radius, 0.0), radius * 1.012, Color(0.60, 0.64, 0.66), 0.25, 0.44, Vector3(0.065, 1.0, 1.0), 24)
	w._psphere(node, "RadomeCrown", Vector3(0.0, 3.2 + radius * 2.02, 0.0), radius * 0.13, Color(0.72, 0.34, 0.18), 0.1, 0.5, Vector3.ONE, 8)
	w._pbox(node, "RadomeEquipmentCabinet", Vector3(radius * 0.88, 2.4, 0.0), Vector3(radius * 0.4, 4.8, radius * 0.7), Color(0.42, 0.45, 0.45), 0.2, 0.58)
	w._add_collider(root, base + Vector3(0.0, 3.2 + radius * 1.05, 0.0), Vector3(radius * 1.6, 6.4 + radius * 2.1, radius * 1.6))
