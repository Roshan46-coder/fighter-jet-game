extends RefCounted


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "CockpitInterior"

	var matte := _mat(Color(0.035, 0.040, 0.045), 0.08, 0.84)
	var panel := _mat(Color(0.060, 0.070, 0.080), 0.18, 0.68)
	var trim := _mat(Color(0.095, 0.110, 0.120), 0.22, 0.62)
	var rubber := _mat(Color(0.025, 0.028, 0.031), 0.04, 0.9)
	var screen_cyan := _emissive(Color(0.02, 0.15, 0.20), Color(0.08, 0.52, 0.66), 0.68)
	var screen_green := _emissive(Color(0.03, 0.18, 0.09), Color(0.16, 0.68, 0.32), 0.62)
	var screen_amber := _emissive(Color(0.22, 0.12, 0.03), Color(0.74, 0.42, 0.10), 0.58)
	var glass := _glass()
	var button_red := _emissive(Color(0.30, 0.07, 0.05), Color(0.80, 0.20, 0.12), 0.38)
	var button_green := _emissive(Color(0.05, 0.22, 0.10), Color(0.18, 0.62, 0.30), 0.34)
	var button_white := _emissive(Color(0.22, 0.24, 0.27), Color(0.55, 0.62, 0.68), 0.26)

	_box(root, "CockpitFloor", Vector3(1.0, 0.05, 2.0), Vector3(0.0, 0.30, -2.55), matte)
	_box(root, "RearBulkhead", Vector3(0.98, 0.64, 0.055), Vector3(0.0, 0.62, -1.58), matte)
	_box(root, "Headrest", Vector3(0.26, 0.24, 0.10), Vector3(0.0, 0.83, -1.68), panel, Vector3(-8.0, 0.0, 0.0))
	_box(root, "SeatBack", Vector3(0.46, 0.46, 0.09), Vector3(0.0, 0.60, -1.77), rubber, Vector3(-10.0, 0.0, 0.0))
	_box(root, "SeatPan", Vector3(0.44, 0.09, 0.46), Vector3(0.0, 0.40, -2.08), rubber)

	_box(root, "InstrumentPanel", Vector3(0.88, 0.30, 0.12), Vector3(0.0, 0.49, -3.19), panel, Vector3(-6.0, 0.0, 0.0))
	_box(root, "GlareShield", Vector3(0.92, 0.035, 0.30), Vector3(0.0, 0.675, -3.02), matte, Vector3(3.0, 0.0, 0.0))
	_box(root, "PanelLowerLip", Vector3(0.85, 0.07, 0.10), Vector3(0.0, 0.35, -3.10), trim)

	var mfd_data := [
		{"name": "MfdLeft", "x": -0.275, "mat": screen_cyan, "text": "TAC"},
		{"name": "MfdCenter", "x": 0.0, "mat": screen_green, "text": "HSI"},
		{"name": "MfdRight", "x": 0.275, "mat": screen_amber, "text": "ENG"},
	]
	for item in mfd_data:
		var data: Dictionary = item
		var mx := float(data["x"])
		_box(root, String(data["name"]) + "Bezel", Vector3(0.235, 0.175, 0.028), Vector3(mx, 0.525, -3.095), rubber, Vector3(-6.0, 0.0, 0.0))
		_box(root, String(data["name"]) + "Screen", Vector3(0.20, 0.14, 0.012), Vector3(mx, 0.527, -3.074), data["mat"], Vector3(-6.0, 0.0, 0.0))
		var label := Label3D.new()
		label.name = String(data["name"]) + "Text"
		label.text = String(data["text"])
		label.font_size = 34
		label.pixel_size = 0.00095
		label.modulate = Color(0.95, 0.99, 1.0)
		label.shaded = false
		label.outline_size = 0
		label.position = Vector3(mx, 0.548, -3.066)
		label.rotation_degrees.x = -6.0
		root.add_child(label)

	# Transparent HUD combiner with slim supports.
	_box(root, "HudCombinerPostL", Vector3(0.014, 0.16, 0.014), Vector3(-0.132, 0.770, -3.16), trim)
	_box(root, "HudCombinerPostR", Vector3(0.014, 0.16, 0.014), Vector3(0.132, 0.770, -3.16), trim)
	_box(root, "HudCombinerBase", Vector3(0.285, 0.018, 0.018), Vector3(0.0, 0.702, -3.17), trim)
	var combiner := _box(root, "HudCombinerGlass", Vector3(0.25, 0.15, 0.006), Vector3(0.0, 0.768, -3.155), glass, Vector3(-6.0, 0.0, 0.0))
	combiner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Side consoles with switch rows.
	for side in [-1.0, 1.0]:
		var side_x: float = side * 0.41
		_box(root, "SideConsole", Vector3(0.15, 0.095, 1.18), Vector3(side_x, 0.515, -2.77), panel)
		_box(root, "SideConsoleTop", Vector3(0.14, 0.020, 1.14), Vector3(side_x, 0.572, -2.77), trim)
		for row in 8:
			var row_z := -2.55 - float(row) * 0.105
			var button_mat: Material = button_white
			if row % 3 == 0:
				button_mat = button_red
			elif row % 4 == 1:
				button_mat = button_green
			_box(root, "ConsoleSwitch", Vector3(0.026, 0.014, 0.034), Vector3(side_x + side * 0.008, 0.589, row_z), button_mat)
		_box(root, "ConsoleRail", Vector3(0.018, 0.018, 1.18), Vector3(side_x - side * 0.062, 0.586, -2.77), rubber)

	_box(root, "ThrottleBase", Vector3(0.12, 0.10, 0.18), Vector3(-0.40, 0.625, -2.90), rubber)
	_box(root, "ThrottleGrip", Vector3(0.058, 0.14, 0.075), Vector3(-0.40, 0.725, -2.92), matte, Vector3(-18.0, 0.0, 0.0))
	_box(root, "ThrottleRail", Vector3(0.028, 0.016, 0.28), Vector3(-0.40, 0.642, -2.90), trim)

	_cyl(root, "ControlStick", 0.022, 0.24, Vector3(0.0, 0.42, -2.72), rubber, Vector3(9.0, 0.0, 0.0))
	_box(root, "ControlStickGrip", Vector3(0.060, 0.10, 0.070), Vector3(0.0, 0.565, -2.70), matte, Vector3(9.0, 0.0, 0.0))
	_box(root, "ControlStickTrigger", Vector3(0.022, 0.022, 0.020), Vector3(0.0, 0.596, -2.656), button_red)
	_box(root, "StickBoot", Vector3(0.13, 0.06, 0.15), Vector3(0.0, 0.325, -2.73), rubber)

	_box(root, "ThrottleTrimWheel", Vector3(0.085, 0.085, 0.05), Vector3(0.35, 0.55, -2.84), trim)
	_box(root, "RudderPedalL", Vector3(0.085, 0.13, 0.055), Vector3(-0.17, 0.45, -3.30), trim, Vector3(18.0, 0.0, 0.0))
	_box(root, "RudderPedalR", Vector3(0.085, 0.13, 0.055), Vector3(0.17, 0.45, -3.30), trim, Vector3(18.0, 0.0, 0.0))

	# Forward canopy sill and windscreen bow frame.
	for side in [-1.0, 1.0]:
		var rail_x: float = side * 0.385
		_box(root, "CanopyRail", Vector3(0.028, 0.034, 1.30), Vector3(rail_x, 0.795, -2.78), trim)
		_box(root, "CanopyRailInner", Vector3(0.016, 0.020, 1.24), Vector3(rail_x - side * 0.020, 0.772, -2.78), rubber)
		_box(root, "CanopyFrontStrut", Vector3(0.026, 0.19, 0.034), Vector3(side * 0.372, 0.855, -3.38), trim, Vector3(0.0, 0.0, side * 17.0))
	_box(root, "CanopyFrontBow", Vector3(0.78, 0.032, 0.042), Vector3(0.0, 0.895, -3.43), trim)
	_box(root, "WindscreenSill", Vector3(0.84, 0.034, 0.09), Vector3(0.0, 0.745, -3.38), matte)

	var lamp := OmniLight3D.new()
	lamp.name = "CockpitGlow"
	lamp.position = Vector3(0.0, 0.80, -2.85)
	lamp.light_color = Color(0.55, 0.82, 0.92)
	lamp.light_energy = 0.22
	lamp.omni_range = 1.8
	lamp.shadow_enabled = false
	root.add_child(lamp)
	return root


static func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


static func _emissive(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.metallic = 0.1
	material.roughness = 0.3
	material.emission_enabled = true
	material.emission = emission
	material.emission_energy_multiplier = energy
	return material


static func _glass() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.26, 0.92, 0.62, 0.06)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.rotation_degrees = rot_deg
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


static func _cyl(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 2
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.rotation_degrees = rot_deg
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance
