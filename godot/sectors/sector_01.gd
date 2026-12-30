extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var ground: float = w.AIRFIELD_TERRAIN_Y
	var deck_top: float = w.AIRFIELD_DECK_TOP
	var asphalt := Color(0.115, 0.125, 0.135)
	var asphalt_light := Color(0.16, 0.17, 0.18)
	var white := Color(0.90, 0.92, 0.90)
	var yellow := Color(0.90, 0.70, 0.14)
	var concrete := Color(0.42, 0.44, 0.45)
	var steel := Color(0.28, 0.31, 0.33)

	# Main cliff-top runway slab (top surface exactly at deck_top = 1200 m).
	w._pbox(root, "AirfieldRunwayDeck", Vector3(0.0, deck_top - 1.2, -1050.0), Vector3(58.0, 2.4, 2600.0), asphalt, 0.04, 0.88)
	w._pbox(root, "RunwayShoulderLeft", Vector3(-32.0, deck_top - 0.7, -1050.0), Vector3(8.0, 1.4, 2620.0), Color(0.30, 0.32, 0.33), 0.04, 0.86)
	w._pbox(root, "RunwayShoulderRight", Vector3(32.0, deck_top - 0.7, -1050.0), Vector3(8.0, 1.4, 2620.0), Color(0.30, 0.32, 0.33), 0.04, 0.86)

	# Catapult launch rails on the north end of the runway.
	for side in [-1.0, 1.0]:
		w._pbox(root, "CatapultRail", Vector3(side * 2.9, deck_top + 0.045, -300.0), Vector3(0.34, 0.09, 900.0), Color(0.46, 0.49, 0.51), 0.62, 0.34)
		w._pbox(root, "CatapultGuide", Vector3(side * 4.6, deck_top + 0.03, -300.0), Vector3(0.16, 0.06, 900.0), yellow, 0.3, 0.5)
	w._pbox(root, "CatapultShuttle", Vector3(0.0, deck_top + 0.12, 128.0), Vector3(4.6, 0.24, 2.4), Color(0.20, 0.22, 0.24), 0.66, 0.36)
	w._pbox(root, "CatapultBlastDeflector", Vector3(0.0, deck_top + 1.3, 168.0), Vector3(16.0, 2.6, 1.8), steel.darkened(0.1), 0.5, 0.46, Vector3(-28.0, 0.0, 0.0))

	# Markings: edge lines, centre dashes, thresholds and runway numbers.
	for side in [-1.0, 1.0]:
		w._pbox(root, "RunwayEdgeLine", Vector3(side * 26.6, deck_top + 0.035, -1050.0), Vector3(1.0, 0.05, 2530.0), white, 0.05, 0.62)
		w._pbox(root, "RunwaySideStripe", Vector3(side * 22.5, deck_top + 0.035, -1050.0), Vector3(0.5, 0.05, 2460.0), yellow, 0.05, 0.62)
	for index in 34:
		var z := 92.0 - float(index) * 69.0
		w._pbox(root, "CentrelineDash", Vector3(0.0, deck_top + 0.04, z), Vector3(1.3, 0.05, 31.0), white, 0.05, 0.6)
	for threshold_z in [224.0, -2344.0]:
		for key in 10:
			var x := -21.0 + float(key) * 4.7
			if absf(x) < 4.0:
				continue
			w._pbox(root, "ThresholdKey", Vector3(x, deck_top + 0.04, threshold_z), Vector3(2.6, 0.05, 46.0), white, 0.05, 0.6)
	for side in [-1.0, 1.0]:
		for bar in 2:
			w._pbox(root, "AimPointBar", Vector3(side * 10.5, deck_top + 0.04, -820.0 - float(bar) * 14.0), Vector3(13.0, 0.05, 3.2), white, 0.05, 0.6)
	w._label3d(root, "01", Vector3(0.0, deck_top + 0.09, 76.0), 0.28, Color(0.93, 0.95, 0.92), Vector3(-90.0, 0.0, 0.0), false, 64)
	w._label3d(root, "01", Vector3(0.0, deck_top + 0.09, -2215.0), 0.28, Color(0.93, 0.95, 0.92), Vector3(-90.0, 180.0, 0.0), false, 64)

	# Blast fence behind the launch position and snow banks along the strip.
	_pblast_fence(w, root, Vector3(0.0, ground, 262.0))
	for index in 9:
		var bank_z := 200.0 - float(index) * 290.0
		for side in [-1.0, 1.0]:
			w._pbox(root, "SnowBank", Vector3(side * 38.5, deck_top + 0.25, bank_z), Vector3(4.4, 0.9, 180.0), Color(0.86, 0.90, 0.94), 0.0, 0.78)

	# Hardened aircraft shelters on both aprons.
	var shelter_y := ground
	_shelter(w, root, Vector3(88.0, shelter_y, -250.0), 90.0, Color(0.44, 0.46, 0.46), Color(0.16, 0.20, 0.21))
	_shelter(w, root, Vector3(88.0, shelter_y, -700.0), 90.0, Color(0.43, 0.45, 0.45), Color(0.15, 0.19, 0.20))
	_shelter(w, root, Vector3(88.0, shelter_y, -1150.0), 90.0, Color(0.44, 0.46, 0.46), Color(0.16, 0.20, 0.21))
	_shelter(w, root, Vector3(88.0, shelter_y, -1600.0), 90.0, Color(0.43, 0.45, 0.45), Color(0.15, 0.19, 0.20))
	_shelter(w, root, Vector3(-86.0, shelter_y, -470.0), -90.0, Color(0.45, 0.47, 0.47), Color(0.16, 0.20, 0.21))
	_shelter(w, root, Vector3(-86.0, shelter_y, -900.0), -90.0, Color(0.43, 0.45, 0.45), Color(0.15, 0.19, 0.20))
	_shelter(w, root, Vector3(-86.0, shelter_y, -1330.0), -90.0, Color(0.44, 0.46, 0.46), Color(0.16, 0.20, 0.21))

	# Twin search radars on the west apron.
	Kit.radar_dish(w, root, "AirfieldRadarA", Vector3(-78.0, ground, -1915.0), 9.5, 7.2, -58.0, 28.0, Color(0.76, 0.79, 0.81))
	Kit.radar_dish(w, root, "AirfieldRadarB", Vector3(-45.0, ground, -1915.0), 7.2, 6.0, -58.0, 152.0, Color(0.72, 0.75, 0.77))

	# Control tower.
	_control_tower(w, root, Vector3(72.0, ground, -1470.0))

	# Fuel farm on the east apron.
	for index in 3:
		var tank_z := -1905.0 - float(index) * 88.0
		w._pcyl(root, "FuelTank", Vector3(88.0, ground + 7.2, tank_z), 5.2, 12.4, Color(0.82, 0.84, 0.84), 0.22, 0.42, Vector3.ZERO, -1.0, 20)
		w._pcyl(root, "FuelTankBand", Vector3(88.0, ground + 9.8, tank_z), 5.27, 0.9, Color(0.74, 0.22, 0.12), 0.18, 0.46, Vector3.ZERO, -1.0, 20)
		w._psphere(root, "FuelTankDome", Vector3(88.0, ground + 13.55, tank_z), 5.15, Color(0.80, 0.82, 0.82), 0.22, 0.42, Vector3(1.0, 0.28, 1.0), 16)
		w._add_collider(root, Vector3(88.0, ground + 7.0, tank_z), Vector3(10.6, 14.0, 10.6))
	w._pbox(root, "FuelFarmBund", Vector3(88.0, ground + 0.7, -1993.0), Vector3(26.0, 1.4, 286.0), Color(0.40, 0.38, 0.34), 0.05, 0.9)

	# Parked aircraft on the western apron and service vehicles around the runway.
	Kit.parked_aircraft(w, root, Vector3(-49.0, ground, -320.0), 180.0, 0.82, Color(0.42, 0.47, 0.52))
	Kit.parked_aircraft(w, root, Vector3(-49.0, ground, -690.0), 180.0, 0.82, Color(0.49, 0.52, 0.54))
	Kit.parked_aircraft(w, root, Vector3(-49.0, ground, -1530.0), 178.0, 0.82, Color(0.38, 0.44, 0.50))
	Kit.truck(w, root, Vector3(55.0, ground, -385.0), 12.0, Color(0.76, 0.49, 0.10), 1.0)
	Kit.truck(w, root, Vector3(55.0, ground, -470.0), -6.0, Color(0.30, 0.38, 0.30), 1.0)
	Kit.truck(w, root, Vector3(55.0, ground, -838.0), 8.0, Color(0.72, 0.73, 0.70), 1.0)
	Kit.truck(w, root, Vector3(-38.0, ground, -160.0), 80.0, Color(0.74, 0.74, 0.70), 0.9)

	# Runway edge lights and approach beacons.
	for index in 9:
		var pole_z := 160.0 - float(index) * 290.0
		for side in [-1.0, 1.0]:
			_light_pole(w, root, Vector3(side * 34.5, deck_top, pole_z), Color(0.30, 0.82, 1.0))
	for index in 4:
		_light_pole(w, root, Vector3(0.0, deck_top, 300.0 + float(index) * 42.0), Color(1.0, 0.62, 0.20))


static func _shelter(w, root: Node3D, pos: Vector3, rot_y: float, concrete: Color, door: Color) -> void:
	var node := Node3D.new()
	node.name = "HardenedShelter"
	node.position = pos
	node.rotation_degrees.y = rot_y
	root.add_child(node)
	w._pbox(node, "ShelterPad", Vector3(0.0, 0.7, 0.0), Vector3(18.0, 1.4, 28.0), concrete.darkened(0.12), 0.05, 0.88)
	w._pbox(node, "ShelterBody", Vector3(0.0, 4.4, 0.0), Vector3(13.0, 6.0, 22.0), concrete, 0.12, 0.72)
	w._mesh_cyl(node, "ShelterRoof", Vector3(0.0, 7.4, 0.0), 6.55, 22.2, w._mat(concrete.lightened(0.08), 0.2, 0.62), Vector3(90.0, 0.0, 0.0), -1.0, 20)
	w._pbox(node, "ShelterDoor", Vector3(0.0, 4.0, -11.12), Vector3(8.8, 4.8, 0.28), door, 0.45, 0.42)
	w._pbox(node, "ShelterHeader", Vector3(0.0, 6.95, -11.2), Vector3(10.4, 0.9, 0.5), concrete.lightened(0.14), 0.15, 0.62)
	for side in [-1.0, 1.0]:
		w._pbox(node, "ShelterColumn", Vector3(side * 4.9, 4.0, -11.15), Vector3(1.0, 5.2, 0.7), concrete.lightened(0.05), 0.12, 0.7)
	w._pbox(node, "ShelterLamp", Vector3(0.0, 7.7, -11.35), Vector3(1.4, 0.3, 0.3), Color(1.0, 0.72, 0.30), 0.0, 0.4, Vector3(0.0, 0.0, 0.0))
	w._mesh_box(node, "ShelterLampGlow", Vector3(0.0, 7.7, -11.52), Vector3(1.3, 0.26, 0.08), w._mat(Color(1.0, 0.7, 0.3), 0.0, 0.3, Color(1.0, 0.62, 0.22), 3.0))
	w._add_collider(root, pos + Vector3(0.0, 7.2, 0.0), Vector3(19.0, 13.0, 29.0))


static func _control_tower(w, root: Node3D, pos: Vector3) -> void:
	var node := Node3D.new()
	node.name = "AirfieldControlTower"
	node.position = pos
	root.add_child(node)
	w._pbox(node, "TowerPlinth", Vector3(0.0, 1.0, 0.0), Vector3(14.0, 2.0, 14.0), Color(0.38, 0.40, 0.41), 0.08, 0.78)
	w._pbox(node, "TowerShaft", Vector3(0.0, 11.2, 0.0), Vector3(7.4, 18.4, 7.4), Color(0.60, 0.62, 0.63), 0.12, 0.64)
	w._pbox(node, "TowerStripe", Vector3(0.0, 16.5, 0.0), Vector3(7.55, 1.3, 7.55), Color(0.74, 0.30, 0.14), 0.1, 0.6)
	var glass: Material = w._mat(Color(0.10, 0.24, 0.30, 0.62), 0.45, 0.12, Color(0.18, 0.42, 0.48), 0.8, 1.0)
	w._mesh_box(node, "TowerCabGlass", Vector3(0.0, 21.7, 0.0), Vector3(12.8, 4.4, 12.8), glass)
	for corner in [Vector3(-6.2, 21.7, -6.2), Vector3(6.2, 21.7, -6.2), Vector3(6.2, 21.7, 6.2), Vector3(-6.2, 21.7, 6.2)]:
		w._pbox(node, "TowerCabPost", corner, Vector3(0.7, 4.8, 0.7), Color(0.32, 0.34, 0.35), 0.3, 0.5)
	w._pbox(node, "TowerCabFloor", Vector3(0.0, 19.3, 0.0), Vector3(14.0, 0.7, 14.0), Color(0.36, 0.38, 0.39), 0.15, 0.68)
	w._pbox(node, "TowerCabRoof", Vector3(0.0, 24.3, 0.0), Vector3(14.6, 0.9, 14.6), Color(0.30, 0.33, 0.35), 0.2, 0.62)
	w._pbox(node, "TowerRoofCap", Vector3(0.0, 25.3, 0.0), Vector3(9.0, 1.1, 9.0), Color(0.42, 0.44, 0.45), 0.2, 0.6)
	w._pcyl(node, "TowerMast", Vector3(0.0, 30.5, 0.0), 0.28, 9.2, Color(0.52, 0.55, 0.57), 0.5, 0.42, Vector3.ZERO, -1.0, 8)
	w._psphere(node, "TowerBeacon", Vector3(0.0, 35.2, 0.0), 0.55, Color(1.0, 0.28, 0.12), 0.0, 0.3, Vector3.ONE, 8)
	w._mesh_sphere(node, "TowerBeaconGlow", Vector3(0.0, 35.2, 0.0), 0.56, w._mat(Color(1.0, 0.28, 0.12), 0.0, 0.3, Color(1.0, 0.20, 0.08), 4.0), Vector3.ONE, 8)
	w._add_collider(root, pos + Vector3(0.0, 13.0, 0.0), Vector3(14.6, 26.0, 14.6))


static func _light_pole(w, root: Node3D, pos: Vector3, color: Color) -> void:
	w._pcyl(root, "ApproachPole", pos + Vector3(0.0, 4.0, 0.0), 0.13, 8.0, Color(0.34, 0.37, 0.39), 0.35, 0.55, Vector3.ZERO, -1.0, 6)
	w._mesh_sphere(root, "ApproachLight", pos + Vector3(0.0, 8.1, 0.0), 0.42, w._mat(color, 0.0, 0.3, color, 4.0), Vector3.ONE, 8)


static func _pblast_fence(w, root: Node3D, pos: Vector3) -> void:
	var node := Node3D.new()
	node.name = "BlastFence"
	node.position = pos
	root.add_child(node)
	var steel: Material = w._mat(Color(0.40, 0.42, 0.43), 0.55, 0.42)
	for side in range(-3, 4):
		var x := float(side) * 3.2
		w._pbeam(node, "FencePost", Vector3(x, 0.0, 0.0), Vector3(x, 9.0, 2.4), 0.18, steel)
	for row in 4:
		var t := float(row) / 3.0
		w._pbeam(node, "FenceRail", Vector3(-9.6, 1.0 + t * 7.8, t * 2.4), Vector3(9.6, 1.0 + t * 7.8, t * 2.4), 0.11, steel)
	w._pbox(node, "FenceFooting", Vector3(0.0, 0.35, 0.2), Vector3(21.0, 0.7, 2.2), Color(0.38, 0.40, 0.41), 0.05, 0.86)
