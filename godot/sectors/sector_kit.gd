extends RefCounted


static func lattice_tower(w, root: Node3D, node_name: String, base: Vector3, height: float, base_width: float, color: Color) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = base
	root.add_child(node)
	var material: Material = w._mat(color, 0.42, 0.52)
	var top_width := base_width * 0.30
	var bottom_corners := [
		Vector3(-base_width * 0.5, 0.0, -base_width * 0.5),
		Vector3(base_width * 0.5, 0.0, -base_width * 0.5),
		Vector3(base_width * 0.5, 0.0, base_width * 0.5),
		Vector3(-base_width * 0.5, 0.0, base_width * 0.5),
	]
	var top_corners := [
		Vector3(-top_width * 0.5, height, -top_width * 0.5),
		Vector3(top_width * 0.5, height, -top_width * 0.5),
		Vector3(top_width * 0.5, height, top_width * 0.5),
		Vector3(-top_width * 0.5, height, top_width * 0.5),
	]
	for i in 4:
		w._beam(node, "TowerLeg", bottom_corners[i], top_corners[i], 0.24, material, 6)
	var levels := 4
	for level in range(1, levels + 1):
		var t := float(level) / float(levels)
		var half := lerpf(base_width * 0.5, top_width * 0.5, t)
		var y := height * t
		var frame := [
			Vector3(-half, y, -half), Vector3(half, y, -half), Vector3(half, y, half), Vector3(-half, y, half)
		]
		for i in 4:
			w._beam(node, "TowerFrame", frame[i], frame[(i + 1) % 4], 0.11, material, 5)
		if level > 1:
			var prev_t := float(level - 1) / float(levels)
			var prev_half := lerpf(base_width * 0.5, top_width * 0.5, prev_t)
			var prev_y := height * prev_t
			var prev_frame := [
				Vector3(-prev_half, prev_y, -prev_half), Vector3(prev_half, prev_y, -prev_half),
				Vector3(prev_half, prev_y, prev_half), Vector3(-prev_half, prev_y, prev_half)
			]
			for i in [0, 2]:
				w._beam(node, "TowerBrace", prev_frame[i], frame[(i + 2) % 4], 0.09, material, 5)
				w._beam(node, "TowerBrace", prev_frame[(i + 2) % 4], frame[i], 0.09, material, 5)
	w._add_collider(root, base + Vector3(0.0, height * 0.5, 0.0), Vector3(base_width * 0.62, height, base_width * 0.62))
	return node


static func pylon(w, root: Node3D, base: Vector3, height: float, color: Color) -> Node3D:
	var node := Node3D.new()
	node.name = "TransmissionPylon"
	node.position = base
	root.add_child(node)
	var metal: Material = w._mat(color, 0.46, 0.48)
	w._pbox(node, "PylonShaft", Vector3(0.0, height * 0.5, 0.0), Vector3(1.1, height, 1.1), color, 0.46, 0.48)
	for arm in [[0.76, 0.34], [0.91, 0.26]]:
		var y: float = height * float(arm[0])
		var span: float = height * float(arm[1])
		w._pbox(node, "CrossArm", Vector3(0.0, y, 0.0), Vector3(span, 0.55, 0.7), color, 0.46, 0.48)
		for side in [-1.0, 1.0]:
			w._pcyl(node, "Insulator", Vector3(side * span * 0.42, y - 1.0, 0.0), 0.16, 1.8, Color(0.72, 0.78, 0.82), 0.2, 0.3, Vector3.ZERO, -1.0, 6)
	for i in 2:
		w._pbeam(node, "PylonBrace", Vector3(-1.4, height * 0.45, 0.0), Vector3(1.4, height * 0.62, 0.0), 0.10, metal)
		w._pbeam(node, "PylonBrace", Vector3(1.4, height * 0.62, 0.0), Vector3(-1.4, height * 0.79, 0.0), 0.10, metal)
	return node


static func truck(w, root: Node3D, pos: Vector3, rot_y: float, color: Color, scale_value: float = 1.0) -> Node3D:
	var node := Node3D.new()
	node.name = "SupportTruck"
	node.position = pos
	node.rotation_degrees.y = rot_y
	node.scale = Vector3.ONE * scale_value
	root.add_child(node)
	var dark := Color(0.045, 0.05, 0.055)
	var glass: Material = w._mat(Color(0.12, 0.22, 0.28), 0.3, 0.2, Color(0.1, 0.18, 0.22), 0.2)
	w._pbox(node, "Chassis", Vector3(0.0, 1.0, 0.0), Vector3(2.5, 0.55, 6.4), dark, 0.3, 0.6)
	w._pbox(node, "Cab", Vector3(0.0, 2.05, -2.35), Vector3(2.35, 1.9, 1.9), color, 0.32, 0.48)
	w._mesh_box(node, "CabWindow", Vector3(0.0, 2.3, -3.32), Vector3(1.9, 0.72, 0.08), glass)
	w._pbox(node, "CargoBox", Vector3(0.0, 2.05, 0.85), Vector3(2.45, 1.75, 3.7), color.darkened(0.18), 0.3, 0.55)
	for wheel_x in [-1.14, 1.14]:
		for wheel_z in [-2.2, 1.0, 2.2]:
			w._pcyl(node, "Wheel", Vector3(wheel_x, 0.58, wheel_z), 0.58, 0.34, dark, 0.1, 0.82, Vector3(0.0, 0.0, 90.0), -1.0, 10)
	return node


static func parked_aircraft(w, root: Node3D, pos: Vector3, rot_y: float, scale_value: float, body_color: Color) -> Node3D:
	var node := Node3D.new()
	node.name = "ParkedAircraft"
	node.position = pos
	node.rotation_degrees.y = rot_y
	node.scale = Vector3.ONE * scale_value
	root.add_child(node)
	var glass: Material = w._mat(Color(0.10, 0.16, 0.18), 0.5, 0.12, Color(0.05, 0.08, 0.09), 0.15)
	var dark := Color(0.06, 0.07, 0.08)
	w._pcyl(node, "Fuselage", Vector3(0.0, 2.5, 0.0), 0.68, 9.0, body_color, 0.2, 0.58, Vector3(90.0, 0.0, 0.0), -1.0, 10)
	w._pcyl(node, "NoseCone", Vector3(0.0, 2.5, -5.55), 0.68, 2.2, body_color, 0.2, 0.58, Vector3(-90.0, 0.0, 0.0), 0.06, 10)
	w._pbox(node, "Wings", Vector3(0.0, 2.35, 0.55), Vector3(9.6, 0.22, 2.7), body_color.darkened(0.08), 0.2, 0.58)
	w._pbox(node, "Tailplanes", Vector3(0.0, 2.4, 4.15), Vector3(4.2, 0.16, 1.4), body_color.darkened(0.08), 0.2, 0.58)
	w._pbox(node, "VerticalFin", Vector3(0.0, 3.55, 4.15), Vector3(0.18, 2.2, 1.6), body_color.darkened(0.12), 0.2, 0.58)
	w._mesh_sphere(node, "Canopy", Vector3(0.0, 3.12, -2.25), 0.55, glass, Vector3(0.85, 0.8, 1.7), 10)
	for side in [-1.0, 1.0]:
		w._pcyl(node, "EngineNozzle", Vector3(side * 1.15, 2.25, 4.6), 0.46, 1.5, dark, 0.55, 0.4, Vector3(90.0, 0.0, 0.0), 0.36, 10)
		w._pbox(node, "WingPylon", Vector3(side * 2.6, 2.08, 0.8), Vector3(0.25, 0.42, 1.4), dark, 0.3, 0.5)
	w._pcyl(node, "FrontStrut", Vector3(0.0, 1.3, -3.6), 0.09, 1.4, dark, 0.4, 0.5)
	for side in [-1.0, 1.0]:
		w._pcyl(node, "RearStrut", Vector3(side * 1.6, 1.25, 1.2), 0.1, 1.5, dark, 0.4, 0.5)
		w._pcyl(node, "Wheel", Vector3(side * 1.6, 0.46, 1.2), 0.46, 0.26, dark, 0.1, 0.85, Vector3(0.0, 0.0, 90.0), -1.0, 10)
	w._pcyl(node, "NoseWheel", Vector3(0.0, 0.36, -3.6), 0.36, 0.24, dark, 0.1, 0.85, Vector3(0.0, 0.0, 90.0), -1.0, 10)
	return node


static func radar_dish(
	w,
	root: Node3D,
	node_name: String,
	base: Vector3,
	height: float,
	radius: float,
	tilt_deg: float = -52.0,
	yaw_deg: float = 0.0,
	color: Color = Color(0.74, 0.78, 0.80)
) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = base
	node.rotation_degrees.y = yaw_deg
	root.add_child(node)
	w._pbox(node, "RadarPedestal", Vector3(0.0, height * 0.5, 0.0), Vector3(radius * 0.5, height, radius * 0.5), Color(0.42, 0.46, 0.48), 0.35, 0.55)
	w._psphere(node, "RadarHub", Vector3(0.0, height, 0.0), radius * 0.24, Color(0.22, 0.25, 0.27), 0.55, 0.38, Vector3.ONE, 10)
	var dish_pivot := Node3D.new()
	dish_pivot.name = "DishPivot"
	dish_pivot.position = Vector3(0.0, height + radius * 0.15, 0.0)
	dish_pivot.rotation_degrees.x = tilt_deg
	node.add_child(dish_pivot)
	w._mesh_cyl(dish_pivot, "Dish", Vector3.ZERO, radius, radius * 0.42, w._mat(color, 0.45, 0.34, Color(0.0, 0.0, 0.0), 0.0, 1.0, false, true), Vector3.ZERO, radius * 0.22, 20)
	w._pcyl(dish_pivot, "FeedHorn", Vector3(0.0, radius * 0.66, 0.0), 0.12, radius * 1.15, Color(0.18, 0.20, 0.22), 0.5, 0.4, Vector3.ZERO, -1.0, 6)
	w._psphere(dish_pivot, "FeedTip", Vector3(0.0, radius * 1.24, 0.0), radius * 0.14, Color(0.74, 0.38, 0.16), 0.2, 0.4, Vector3.ONE, 8)
	w._add_collider(root, base + Vector3(0.0, height * 0.5, 0.0), Vector3(radius * 0.55, height, radius * 0.55))
	return node


static func hangar(
	w,
	root: Node3D,
	node_name: String,
	pos: Vector3,
	rot_y: float,
	width: float,
	height: float,
	depth: float,
	color: Color,
	accent: Color = Color(0.24, 0.30, 0.32)
) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	node.rotation_degrees.y = rot_y
	root.add_child(node)
	w._pbox(node, "HangarBody", Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), color, 0.26, 0.54)
	w._mesh_cyl(node, "HangarArch", Vector3(0.0, height, 0.0), width * 0.52, depth, w._mat(accent, 0.42, 0.4), Vector3(90.0, 0.0, 0.0), -1.0, 20)
	w._pbox(node, "HangarDoor", Vector3(0.0, height * 0.38, -depth * 0.5 - 0.15), Vector3(width * 0.66, height * 0.74, 0.28), Color(0.045, 0.055, 0.065), 0.3, 0.55)
	w._pbox(node, "DoorHeader", Vector3(0.0, height * 0.08, -depth * 0.5 - 0.2), Vector3(width * 0.78, height * 0.16, 0.38), accent.lightened(0.12), 0.3, 0.5)
	for side in [-1.0, 1.0]:
		w._pbox(node, "DoorFrame", Vector3(side * width * 0.385, height * 0.5, -depth * 0.5 - 0.2), Vector3(width * 0.06, height, 0.4), accent.lightened(0.08), 0.3, 0.5)
	w._add_collider(root, pos + Vector3(0.0, (height + width * 0.35) * 0.5, 0.0), Vector3(width, height + width * 0.5, depth), rot_y)
	return node


static func house(
	w,
	root: Node3D,
	pos: Vector3,
	rot_y: float,
	scale_value: float,
	wall_color: Color,
	roof_color: Color
) -> Node3D:
	var node := Node3D.new()
	node.name = "AlpineHouse"
	node.position = pos
	node.rotation_degrees.y = rot_y
	node.scale = Vector3.ONE * scale_value
	root.add_child(node)
	w._pbox(node, "HouseBody", Vector3(0.0, 2.6, 0.0), Vector3(8.0, 5.2, 10.0), wall_color, 0.06, 0.82)
	w._pprism(node, "HouseRoof", Vector3(0.0, 6.6, 0.0), Vector3(9.6, 3.0, 11.4), roof_color, 0.08, 0.72)
	w._pbox(node, "Chimney", Vector3(2.3, 7.4, 2.4), Vector3(0.9, 2.6, 0.9), Color(0.30, 0.26, 0.24), 0.05, 0.88)
	var window_mat: Material = w._mat(Color(0.98, 0.72, 0.32), 0.0, 0.3, Color(1.0, 0.62, 0.22), 1.2)
	for x in [-2.2, 2.2]:
		w._mesh_box(node, "WindowFront", Vector3(x, 3.2, -5.04), Vector3(1.35, 1.5, 0.08), window_mat)
		w._mesh_box(node, "WindowSide", Vector3(4.04, 3.2, x * 1.3), Vector3(0.08, 1.5, 1.35), window_mat)
	w._pbox(node, "Door", Vector3(0.0, 2.0, -5.05), Vector3(1.3, 3.0, 0.12), Color(0.20, 0.13, 0.08), 0.05, 0.8)
	w._add_collider(root, pos + Vector3(0.0, 4.2 * scale_value, 0.0), Vector3(8.6 * scale_value, 8.4 * scale_value, 10.6 * scale_value), rot_y)
	return node


static func add_wake(w, ship: Node3D, length: float, beam: float, z_stern: float) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(beam * 3.4, length * 2.6)
	var wake := MeshInstance3D.new()
	wake.name = "Wake"
	wake.mesh = plane
	wake.material_override = w._wake_material()
	wake.position = Vector3(0.0, 0.14, z_stern + length * 1.3)
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ship.add_child(wake)


static func make_warship(w, root: Node3D, node_name: String, pos: Vector3, rot_y: float, kind: String, scale_value: float = 1.0) -> Node3D:
	var length := 112.0
	var beam := 15.0
	var hull_color := Color(0.24, 0.28, 0.31)
	var deck_color := Color(0.16, 0.19, 0.21)
	var super_color := Color(0.36, 0.40, 0.42)
	if kind == "cruiser":
		length = 174.0
		beam = 19.0
	elif kind == "cargo":
		length = 148.0
		beam = 24.0
		hull_color = Color(0.22, 0.14, 0.12)
		super_color = Color(0.74, 0.74, 0.70)
	elif kind == "patrol":
		length = 42.0
		beam = 8.0

	var ship := Node3D.new()
	ship.name = node_name
	ship.position = pos
	ship.rotation_degrees.y = rot_y
	ship.scale = Vector3.ONE * scale_value
	root.add_child(ship)

	if kind == "cargo":
		w._pbox(ship, "Hull", Vector3(0.0, 3.5, 0.0), Vector3(beam, 7.0, length * 0.78), hull_color, 0.25, 0.55)
		w._pprism(ship, "Bow", Vector3(0.0, 3.5, -length * 0.53), Vector3(beam, 7.2, length * 0.16), hull_color, 0.25, 0.55, Vector3(0.0, 90.0, 0.0))
		w._pbox(ship, "SternHull", Vector3(0.0, 3.4, length * 0.43), Vector3(beam * 0.86, 6.8, length * 0.1), hull_color.darkened(0.08), 0.25, 0.55)
		w._pbox(ship, "MainDeck", Vector3(0.0, 7.15, 0.0), Vector3(beam * 0.94, 0.35, length * 0.8), deck_color, 0.2, 0.6)
		w._pbox(ship, "Bridge", Vector3(0.0, 13.5, length * 0.33), Vector3(beam * 0.74, 12.0, length * 0.13), super_color, 0.2, 0.45)
		w._pbox(ship, "BridgeWindows", Vector3(0.0, 16.0, length * 0.33 - length * 0.065 - 0.05), Vector3(beam * 0.62, 1.2, 0.12), Color(0.05, 0.12, 0.17), 0.35, 0.15)
		w._pbox(ship, "Funnel", Vector3(0.0, 20.0, length * 0.38), Vector3(beam * 0.28, 7.0, length * 0.05), Color(0.18, 0.20, 0.22), 0.3, 0.45)
		w._pbox(ship, "FunnelBand", Vector3(0.0, 22.8, length * 0.38), Vector3(beam * 0.30, 1.0, length * 0.052), Color(0.80, 0.34, 0.12), 0.2, 0.5)
		var palette := [Color(0.62, 0.20, 0.12), Color(0.12, 0.32, 0.50), Color(0.18, 0.42, 0.26), Color(0.72, 0.56, 0.14), Color(0.48, 0.50, 0.52)]
		for row in 3:
			for col in 2:
				for tier in 2:
					var c: Color = palette[(row * 3 + col * 2 + tier + int(absf(pos.z))) % palette.size()]
					w._pbox(ship, "Container", Vector3(-beam * 0.22 + col * beam * 0.44, 8.6 + tier * 2.6, -length * 0.30 + row * length * 0.095), Vector3(beam * 0.38, 2.45, length * 0.082), c, 0.18, 0.6)
		for crane_z in [-length * 0.22, 0.0, length * 0.20]:
			w._pbeam(ship, "CranePost", Vector3(beam * 0.38, 7.4, crane_z), Vector3(beam * 0.38, 19.0, crane_z), 0.45, w._mat(Color(0.72, 0.54, 0.14), 0.3, 0.5))
			w._pbeam(ship, "CraneBoom", Vector3(beam * 0.38, 18.8, crane_z), Vector3(-beam * 0.38, 17.0, crane_z), 0.38, w._mat(Color(0.72, 0.54, 0.14), 0.3, 0.5))
		w._pbeam(ship, "Mast", Vector3(0.0, 19.5, length * 0.31), Vector3(0.0, 27.0, length * 0.31), 0.22, w._mat(Color(0.62, 0.64, 0.64), 0.4, 0.45))
		add_wake(w, ship, length, beam, length * 0.49)
	else:
		w._pbox(ship, "Hull", Vector3(0.0, 2.5, 0.0), Vector3(beam, 5.0, length * 0.72), hull_color, 0.36, 0.46)
		w._pprism(ship, "Bow", Vector3(0.0, 2.5, -length * 0.48), Vector3(beam * 0.94, 5.2, length * 0.20), hull_color, 0.36, 0.46, Vector3(0.0, 90.0, 0.0))
		w._pbox(ship, "SternHull", Vector3(0.0, 2.45, length * 0.42), Vector3(beam * 0.86, 4.9, length * 0.10), hull_color.darkened(0.08), 0.36, 0.46)
		w._pbox(ship, "MainDeck", Vector3(0.0, 5.08, 0.0), Vector3(beam * 0.94, 0.22, length * 0.70), deck_color, 0.2, 0.58)
		w._pbox(ship, "Superstructure", Vector3(0.0, 7.9, length * 0.01), Vector3(beam * 0.64, 5.6, length * 0.19), super_color, 0.32, 0.45)
		w._pbox(ship, "Bridge", Vector3(0.0, 11.7, -length * 0.015), Vector3(beam * 0.48, 3.8, length * 0.085), super_color.lightened(0.08), 0.32, 0.42)
		w._pbox(ship, "BridgeWindows", Vector3(0.0, 12.3, -length * 0.015 - length * 0.0425 - 0.05), Vector3(beam * 0.40, 0.85, 0.12), Color(0.04, 0.10, 0.14), 0.4, 0.12)
		w._pbox(ship, "Funnel", Vector3(0.0, 12.6, length * 0.07), Vector3(beam * 0.30, 6.2, length * 0.055), super_color.darkened(0.22), 0.3, 0.48)
		w._pbox(ship, "FunnelCap", Vector3(0.0, 15.8, length * 0.07), Vector3(beam * 0.32, 0.6, length * 0.06), Color(0.06, 0.07, 0.08), 0.3, 0.5)
		w._pbeam(ship, "Mast", Vector3(0.0, 13.5, -length * 0.01), Vector3(0.0, 23.5, length * 0.005), 0.26, w._mat(Color(0.56, 0.60, 0.62), 0.45, 0.42))
		w._pbeam(ship, "YardArm", Vector3(-beam * 0.22, 20.0, 0.0), Vector3(beam * 0.22, 20.0, 0.0), 0.13, w._mat(Color(0.56, 0.60, 0.62), 0.45, 0.42))
		w._pbox(ship, "RadarArray", Vector3(0.0, 24.0, 0.0), Vector3(4.2, 0.45, 7.4), Color(0.65, 0.68, 0.68), 0.35, 0.45)
		w._pbox(ship, "VLS", Vector3(0.0, 5.45, -length * 0.27), Vector3(beam * 0.46, 0.55, length * 0.13), Color(0.14, 0.16, 0.17), 0.4, 0.5)
		w._pcyl(ship, "GunTurret", Vector3(0.0, 6.2, -length * 0.36), 2.3, 2.2, super_color, 0.35, 0.42, Vector3.ZERO, -1.0, 10)
		w._pbeam(ship, "GunBarrel", Vector3(0.0, 7.0, -length * 0.36 - 1.8), Vector3(0.0, 7.8, -length * 0.36 - 14.0), 0.20, w._mat(Color(0.20, 0.22, 0.23), 0.55, 0.38))
		w._pcyl(ship, "AftCIWS", Vector3(0.0, 6.2, length * 0.22), 1.5, 2.4, Color(0.68, 0.70, 0.70), 0.4, 0.4, Vector3.ZERO, -1.0, 8)
		w._psphere(ship, "HelipadLight", Vector3(0.0, 5.3, length * 0.32), 0.35, Color(0.2, 0.95, 0.45), 0.0, 0.3, Vector3.ONE, 6)
		add_wake(w, ship, length, beam, length * 0.49)
	w._add_collider(root, pos + Vector3(0.0, 6.0, 0.0), Vector3(beam + 10.0, 22.0, length + 4.0), rot_y)
	return ship


static func container_stack(w, root: Node3D, pos: Vector3, rot_y: float, count: int = 3) -> Node3D:
	var node := Node3D.new()
	node.name = "ContainerStack"
	node.position = pos
	node.rotation_degrees.y = rot_y
	root.add_child(node)
	var palette := [Color(0.62, 0.20, 0.12), Color(0.12, 0.32, 0.50), Color(0.18, 0.42, 0.26), Color(0.72, 0.56, 0.14), Color(0.48, 0.50, 0.52)]
	for tier in count:
		var c: Color = palette[(tier + int(absf(pos.x + pos.z))) % palette.size()]
		w._pbox(node, "Container", Vector3(0.0, 1.55 + tier * 2.9, 0.0), Vector3(12.0, 2.8, 5.2), c, 0.24, 0.58)
	w._add_collider(root, pos + Vector3(0.0, 4.5, 0.0), Vector3(12.6, 9.0, 5.8), rot_y)
	return node
