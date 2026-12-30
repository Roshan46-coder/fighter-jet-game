extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9909
	var ground := 6.0
	var asphalt: Material = w._mat(Color(0.14, 0.15, 0.17), 0.04, 0.9, Color.BLACK, 0.0, 1.0, false, true)
	var sidewalk := Color(0.50, 0.49, 0.45)
	var stone := Color(0.55, 0.53, 0.47)

	# Harbor water filling the bay beyond the sea wall.
	var sea_mat: ShaderMaterial = w._ocean_material(Color(0.018, 0.10, 0.21), Color(0.06, 0.25, 0.35), Color(0.76, 0.85, 0.89), 0.22, 0.0)
	var sea := PlaneMesh.new()
	sea.size = Vector2(1800.0, 770.0)
	var sea_mesh := MeshInstance3D.new()
	sea_mesh.name = "HarborWater"
	sea_mesh.mesh = sea
	sea_mesh.material_override = sea_mat
	sea_mesh.position = Vector3(0.0, 0.06, -33635.0)
	sea_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sea_mesh)

	# Street grid and stone promenades.
	var street_xs := [-305.0, -196.0, -10.0, 167.0, 300.0]
	var street_ws := [12.0, 12.0, 24.0, 14.0, 12.0]
	var row_zs := [-31100.0, -31270.0, -31440.0, -31610.0, -31780.0, -31950.0, -32120.0, -32290.0, -32460.0, -32630.0, -32800.0, -32970.0]
	var building_rows := [0, 1, 3, 4, 6, 7, 9, 10]
	var cross_row_indices := [2, 5, 8, 11]
	for index in street_xs.size():
		var sx: float = street_xs[index]
		var sw: float = street_ws[index]
		w._mesh_box(root, "CitySidewalk", Vector3(sx, ground + 0.06, -32102.0), Vector3(sw + 6.4, 0.12, 2220.0), w._mat(sidewalk, 0.04, 0.86))
		w._mesh_box(root, "CityStreet", Vector3(sx, ground + 0.11, -32102.0), Vector3(sw, 0.10, 2220.0), asphalt)
	for row_index in cross_row_indices:
		var cz: float = row_zs[row_index]
		w._mesh_box(root, "CityCrossSidewalk", Vector3(0.0, ground + 0.075, cz), Vector3(856.0, 0.15, 22.0), w._mat(sidewalk, 0.04, 0.86))
		w._mesh_box(root, "CityCrossStreet", Vector3(0.0, ground + 0.13, cz), Vector3(856.0, 0.10, 16.0), asphalt)
	w._mesh_box(root, "WestPromenade", Vector3(-76.0, ground + 0.07, -32120.0), Vector3(86.0, 0.14, 2110.0), w._mat(Color(0.45, 0.44, 0.40), 0.04, 0.86))
	w._mesh_box(root, "EastPromenade", Vector3(48.0, ground + 0.07, -32120.0), Vector3(80.0, 0.14, 2110.0), w._mat(Color(0.45, 0.44, 0.40), 0.04, 0.86))
	var lane_mat: Material = w._mat(Color(0.90, 0.72, 0.18), 0.0, 0.62)
	var z := -31090.0
	while z > -33140.0:
		w._mesh_box(root, "BoulevardLaneDash", Vector3(-16.0, ground + 0.185, z), Vector3(0.45, 0.04, 13.0), lane_mat)
		w._mesh_box(root, "BoulevardLaneDash", Vector3(-4.0, ground + 0.185, z), Vector3(0.45, 0.04, 13.0), lane_mat)
		z -= 42.0
	for row_index in cross_row_indices:
		var cz: float = row_zs[row_index]
		var cx := -400.0
		while cx < 405.0:
			if absf(cx - street_xs[0]) > 10.0 and absf(cx - street_xs[1]) > 10.0 and absf(cx + 10.0) > 16.0 and absf(cx - 167.0) > 11.0 and absf(cx - 300.0) > 10.0:
				w._mesh_box(root, "CrossStreetLaneDash", Vector3(cx, ground + 0.205, cz), Vector3(10.0, 0.04, 0.4), w._mat(Color(0.84, 0.84, 0.80), 0.0, 0.66))
			cx += 36.0

	# Facade materials for the downtown towers.
	var facades := {
		"blue": _make_facade(Color(0.22, 0.25, 0.29), Color(0.09, 0.23, 0.35), 7.0, 26.0),
		"teal": _make_facade(Color(0.18, 0.25, 0.25), Color(0.06, 0.27, 0.30), 6.0, 22.0),
		"bronze": _make_facade(Color(0.30, 0.25, 0.20), Color(0.24, 0.16, 0.10), 8.0, 24.0),
		"concrete": _make_facade(Color(0.47, 0.46, 0.42), Color(0.14, 0.21, 0.26), 6.0, 14.0),
		"dark": _make_facade(Color(0.15, 0.17, 0.20), Color(0.07, 0.15, 0.23), 8.0, 30.0),
	}
	var col_x := [-365.0, -250.0, -150.0, 116.0, 228.0, 360.0]
	var col_w := [56.0, 70.0, 40.0, 40.0, 68.0, 56.0]
	var accent_colors := [Color(0.68, 0.72, 0.76), Color(0.42, 0.70, 0.78), Color(0.80, 0.68, 0.46), Color(0.36, 0.55, 0.72), Color(0.56, 0.78, 0.74)]
	var landmarks := {
		"1_3": [64.0, 70.0, 182.0, "blue", "MERIDIAN TOWER"],
		"4_6": [62.0, 70.0, 158.0, "teal", "HARBOR GATE"],
		"0_4": [52.0, 62.0, 142.0, "dark", "COASTAL EXCHANGE"],
		"5_9": [52.0, 62.0, 150.0, "bronze", "SUNSET PLAZA"],
		"1_7": [62.0, 64.0, 134.0, "concrete", "MARITIME CENTRE"],
		"4_1": [60.0, 62.0, 128.0, "blue", "ATLAS HOUSE"],
		"2_6": [36.0, 56.0, 118.0, "bronze", "FOUNDRY TOWER"],
		"3_1": [36.0, 54.0, 112.0, "teal", "EASTGATE TOWER"],
	}
	var facade_keys := ["blue", "teal", "bronze", "concrete", "dark"]
	for row_index in building_rows:
		for col_index in col_x.size():
			var key := "%d_%d" % [col_index, row_index]
			var bx: float = float(col_x[col_index]) + rng.randf_range(-3.5, 3.5)
			var bz: float = float(row_zs[row_index]) + rng.randf_range(-5.0, 5.0)
			if landmarks.has(key):
				var spec: Array = landmarks[key]
				var accent: Color = accent_colors[(col_index + row_index) % accent_colors.size()]
				_tower(w, root, Vector3(bx, ground, bz), float(spec[0]), float(spec[1]), float(spec[2]), facades[spec[3]], accent, rng, String(spec[4]))
			else:
				var bw: float = float(col_w[col_index]) * rng.randf_range(0.80, 0.95)
				var bd := rng.randf_range(46.0, 68.0)
				var bh := rng.randf_range(28.0, 102.0)
				if (row_index + col_index) % 5 == 0:
					bh = rng.randf_range(70.0, 104.0)
				elif bh > 62.0:
					bh = rng.randf_range(40.0, 62.0)
				var random_accent: Color = accent_colors[(col_index + row_index) % accent_colors.size()]
				_tower(w, root, Vector3(bx, ground, bz), bw, bd, bh, facades[facade_keys[rng.randi() % facade_keys.size()]], random_accent, rng)

	# Civic buildings and fountain plaza along the central promenade.
	_city_hall(w, root, Vector3(-76.0, ground, -32700.0))
	for side in [-1.0, 1.0]:
		w._pbeam(root, "CityHallFlagpole", Vector3(-76.0 + side * 30.0, ground + 0.2, -32630.0), Vector3(-76.0 + side * 30.0, ground + 19.0, -32630.0), 0.2, w._mat(Color(0.74, 0.76, 0.78), 0.55, 0.32))
		w._mesh_box(root, "CityHallFlag", Vector3(-76.0 + side * 30.0 + 2.8, ground + 17.0, -32630.0), Vector3(5.4, 3.0, 0.12), w._mat(Color(0.16, 0.34, 0.62), 0.05, 0.76, Color(0.06, 0.14, 0.34), 0.2, 1.0, false, true))
	# Fountain on the east promenade facing the checkpoint.
	var fount_x := 48.0
	var fount_z := -31820.0
	w._pcyl(root, "PlazaFountainBasin", Vector3(fount_x, ground + 0.85, fount_z), 9.0, 1.3, stone, 0.06, 0.8, Vector3.ZERO, 9.0, 24)
	w._pcyl(root, "PlazaFountainWater", Vector3(fount_x, ground + 1.55, fount_z), 7.8, 0.25, w._mat(Color(0.10, 0.34, 0.46), 0.25, 0.08, Color(0.06, 0.22, 0.34), 0.4), 0.08, 0.72, Vector3.ZERO, -1.0, 24)
	w._pcyl(root, "PlazaFountainStem", Vector3(fount_x, ground + 3.4, fount_z), 1.0, 3.6, stone.lightened(0.08), 0.06, 0.78, Vector3.ZERO, 0.8, 14)
	w._psphere(root, "PlazaFountainCrown", Vector3(fount_x, ground + 5.8, fount_z), 1.6, w._mat(Color(0.34, 0.68, 0.82), 0.25, 0.12, Color(0.14, 0.42, 0.56), 0.85), 0.08, 0.5, Vector3(1.0, 0.8, 1.0), 16)

	# Crystal garden groves.
	w._spawn_glass_grove(root, "WestPromenadeGlassGrove", Vector2(-76.0, -31280.0), 17.0, 7, ground + 0.18, 901, 0.42, 0.60)
	w._spawn_glass_grove(root, "EastPromenadeGlassGrove", Vector2(48.0, -32330.0), 15.0, 6, ground + 0.18, 902, 0.38, 0.55)
	for gx in [-76.0, 48.0]:
		for gz in [-31360.0, -32270.0]:
			w._pbox(root, "GlassGrovePlanter", Vector3(gx, ground + 0.45, gz - 24.0), Vector3(26.0, 0.9, 6.0), Color(0.38, 0.39, 0.36), 0.04, 0.86)
			w._psphere(root, "GlassGroveShrub", Vector3(gx - 7.0, ground + 1.8, gz - 24.0), 1.8, Color(0.18, 0.36, 0.22), 0.0, 0.86, Vector3(1.0, 0.8, 1.0), 8)
			w._psphere(root, "GlassGroveShrub", Vector3(gx + 6.0, ground + 1.8, gz - 24.0), 1.9, Color(0.20, 0.40, 0.24), 0.0, 0.86, Vector3(1.0, 0.8, 1.0), 8)

	# Port authority terminal on the eastern promenade.
	_port_terminal(w, root, Vector3(48.0, ground + 0.16, -33055.0), stone)

	# Quay wall, promenade, bollards and lamps.
	w._pbox(root, "HarborQuayWall", Vector3(0.0, ground - 0.4, -33232.0), Vector3(900.0, 9.0, 14.0), Color(0.42, 0.43, 0.42), 0.06, 0.84)
	w._mesh_box(root, "HarborQuayPromenade", Vector3(0.0, ground + 0.16, -33206.0), Vector3(870.0, 0.24, 32.0), w._mat(Color(0.48, 0.47, 0.43), 0.04, 0.86))
	var bollard_mat: Material = w._mat(Color(0.16, 0.17, 0.18), 0.5, 0.45)
	var lamp_glow: Material = w._mat(Color(1.0, 0.76, 0.42), 0.0, 0.3, Color(1.0, 0.62, 0.26), 2.4)
	for index in 28:
		var bx2 := -420.0 + float(index) * 31.0
		w._pcyl(root, "QuayBollard", Vector3(bx2, ground + 0.95, -33218.0), 0.48, 1.35, Color(0.16, 0.17, 0.18), 0.5, 0.45, Vector3.ZERO, 0.38, 10)
	for index in 12:
		var lx := -400.0 + float(index) * 73.0
		w._pbeam(root, "QuayLampPost", Vector3(lx, ground + 0.2, -33200.0), Vector3(lx, ground + 6.6, -33200.0), 0.13, bollard_mat)
		w._pbox(root, "QuayLampArm", Vector3(lx, ground + 6.55, -33204.0), Vector3(0.24, 0.24, 2.8), bollard_mat, 0.45, 0.45)
		w._mesh_sphere(root, "QuayLampGlow", Vector3(lx, ground + 6.32, -33205.4), 0.42, lamp_glow, Vector3(1.0, 0.8, 1.0), 8)

	# Container yard along the quay.
	var yard_stacks := [
		[-345.0, -33105.0, 90.0, 3], [-315.0, -33105.0, 90.0, 4], [-285.0, -33105.0, 90.0, 2],
		[-220.0, -33095.0, 0.0, 3], [-220.0, -33112.0, 0.0, 2],
		[212.0, -33098.0, 90.0, 3], [244.0, -33098.0, 90.0, 4], [276.0, -33098.0, 90.0, 2],
		[335.0, -33092.0, 0.0, 3], [335.0, -33110.0, 0.0, 2],
	]
	for stack in yard_stacks:
		Kit.container_stack(w, root, Vector3(float(stack[0]), ground + 0.22, float(stack[1])), float(stack[2]), int(stack[3]))

	# Piers, gantry cranes, cargo and lighthouse.
	var pier_xs := [-260.0, -30.0, 190.0]
	for pier_index in pier_xs.size():
		var pier_x: float = pier_xs[pier_index]
		_pier(w, root, pier_x, ground, pier_index, rng)
		_gantry_crane(w, root, Vector3(pier_x, ground + 0.85, -33272.0), Color(0.80, 0.42, 0.12) if pier_index != 1 else Color(0.20, 0.42, 0.64))
		for stack_index in 3:
			var sz := -33435.0 - float(stack_index) * 46.0
			if pier_index == 2 and stack_index == 2:
				continue
			Kit.container_stack(w, root, Vector3(pier_x + (-6.0 if stack_index % 2 == 0 else 6.0), ground + 0.85, sz), 0.0, 2 + (stack_index + pier_index) % 3)
	_lighthouse(w, root, Vector3(190.0, ground + 0.9, -33540.0))

	# Moored and patrolling vessels in the bay.
	Kit.make_warship(w, root, "HarborFreighterWest", Vector3(-300.0, 0.0, -33645.0), 0.0, "cargo")
	Kit.make_warship(w, root, "HarborFreighterEast", Vector3(232.0, 0.0, -33640.0), 0.0, "cargo")
	Kit.make_warship(w, root, "HarborEscort", Vector3(-72.0, 0.0, -33580.0), 0.0, "destroyer")
	Kit.make_warship(w, root, "HarborPatrolA", Vector3(92.0, 0.0, -33680.0), 24.0, "patrol", 1.5)
	Kit.make_warship(w, root, "HarborPatrolB", Vector3(108.0, 0.0, -33870.0), -18.0, "patrol", 1.4)

	# Quay trucks.
	Kit.truck(w, root, Vector3(-190.0, ground + 0.3, -33172.0), 90.0, Color(0.74, 0.28, 0.20))
	Kit.truck(w, root, Vector3(130.0, ground + 0.3, -33170.0), -90.0, Color(0.28, 0.42, 0.58))
	Kit.truck(w, root, Vector3(350.0, ground + 0.3, -33168.0), 90.0, Color(0.82, 0.68, 0.24))


static func _make_facade(wall_color: Color, glass_color: Color, cols: float, rows: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_back;
uniform vec4 wall_color : source_color;
uniform vec4 glass_color : source_color;
uniform vec2 grid_size = vec2(6.0, 18.0);
uniform float emission_strength = 1.15;
void fragment() {
	vec2 g = UV * grid_size;
	vec2 cell = fract(g);
	vec2 id = floor(g);
	float win = step(0.14, cell.x) * step(cell.x, 0.86) * step(0.16, cell.y) * step(cell.y, 0.82);
	float lit = step(0.62, fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453));
	vec3 lit_col = vec3(1.0, 0.72, 0.38);
	vec3 col = mix(wall_color.rgb, mix(glass_color.rgb, lit_col, lit * 0.8), win);
	ALBEDO = col;
	METALLIC = mix(0.06, 0.36, win);
	ROUGHNESS = mix(0.66, 0.15, win);
	EMISSION = lit_col * win * lit * emission_strength;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("wall_color", wall_color)
	material.set_shader_parameter("glass_color", glass_color)
	material.set_shader_parameter("grid_size", Vector2(cols, rows))
	material.set_shader_parameter("emission_strength", 1.0)
	return material


static func _tower(w, root: Node3D, base: Vector3, width: float, depth: float, height: float, facade: Material, accent: Color, rng: RandomNumberGenerator, title: String = "") -> void:
	var tower := Node3D.new()
	tower.name = "CityTower" if title == "" else title.capitalize().replace(" ", "")
	tower.position = base
	root.add_child(tower)
	var podium_color := Color(0.26, 0.28, 0.30) if rng.randf() > 0.45 else Color(0.38, 0.36, 0.32)
	w._pbox(tower, "Podium", Vector3(0.0, 5.5, 0.0), Vector3(width + 10.0, 11.0, depth + 8.0), podium_color, 0.12, 0.72)
	w._pbox(tower, "PodiumCornice", Vector3(0.0, 11.2, 0.0), Vector3(width + 11.4, 0.7, depth + 9.4), podium_color.lightened(0.10), 0.15, 0.68)
	var lobby_glow: Material = w._mat(Color(1.0, 0.76, 0.44), 0.0, 0.3, Color(1.0, 0.62, 0.28), 1.25)
	w._mesh_box(tower, "PodiumLobbyGlass", Vector3(0.0, 4.8, depth * 0.5 + 4.15), Vector3(width * 0.56, 4.4, 0.18), lobby_glow)
	w._mesh_box(tower, "PodiumLobbyGlassBack", Vector3(0.0, 4.8, -depth * 0.5 - 4.15), Vector3(width * 0.56, 4.4, 0.18), lobby_glow)
	w._pbox(tower, "PodiumEntranceCanopy", Vector3(0.0, 8.2, depth * 0.5 + 6.0), Vector3(width * 0.5, 0.35, 4.4), accent.darkened(0.25), 0.4, 0.4)
	for side in [-1.0, 1.0]:
		w._pbeam(tower, "PodiumCanopyPost", Vector3(side * width * 0.22, 0.1, depth * 0.5 + 7.6), Vector3(side * width * 0.22, 8.1, depth * 0.5 + 7.6), 0.16, w._mat(accent.darkened(0.3), 0.45, 0.4))

	w._mesh_box(tower, "TowerShaft", Vector3(0.0, 11.0 + height * 0.5 - 1.0, 0.0), Vector3(width, height - 2.0, depth), facade)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		w._mesh_box(tower, "TowerCornerFin", Vector3(float(corner.x) * (width * 0.5 - 0.35), 11.0 + height * 0.5 - 1.0, float(corner.y) * (depth * 0.5 - 0.35)), Vector3(1.0, height - 1.0, 1.0), w._mat(accent, 0.55, 0.34))
	w._pbox(tower, "TowerCrown", Vector3(0.0, height + 11.4, 0.0), Vector3(width + 2.2, 2.2, depth + 2.2), accent.darkened(0.28), 0.35, 0.48)
	w._pbox(tower, "TowerCrownGlow", Vector3(0.0, height + 10.6, 0.0), Vector3(width + 2.5, 0.55, depth + 2.5), lobby_glow, 0.0, 0.4)
	w._pbox(tower, "MechanicalPenthouse", Vector3(0.0, height + 15.0, 0.0), Vector3(width * 0.46, 5.0, depth * 0.46), Color(0.28, 0.31, 0.33), 0.25, 0.55)
	var beacon_y := height + 18.0
	if height > 112.0:
		w._pbeam(tower, "TowerSpire", Vector3(0.0, height + 17.0, 0.0), Vector3(0.0, height + 36.0 + height * 0.08, 0.0), 0.36, w._mat(accent, 0.55, 0.35))
		w._pbeam(tower, "TowerSpireMid", Vector3(0.0, height + 25.0, 0.0), Vector3(0.0, height + 42.0 + height * 0.08, 0.0), 0.18, w._mat(accent.lightened(0.1), 0.6, 0.3))
		beacon_y = height + 42.0 + height * 0.08
	w._mesh_sphere(tower, "TowerAviationBeacon", Vector3(0.0, beacon_y, 0.0), 0.62, w._mat(Color(1.0, 0.28, 0.14), 0.0, 0.3, Color(1.0, 0.16, 0.08), 4.5), Vector3.ONE, 8)
	if title != "":
		_label_on_tower(w, tower, title, Vector3(0.0, height - 7.0, depth * 0.5 + 0.25), 0.095 if height > 140.0 else 0.075)
	w._add_collider(root, base + Vector3(0.0, (height + 11.0) * 0.5, 0.0), Vector3(width + 8.0, height + 11.0, depth + 8.0))


static func _label_on_tower(w, parent: Node3D, text: String, pos: Vector3, pixel: float) -> void:
	w._label3d(parent, text, pos, pixel, Color(0.94, 0.95, 0.98), Vector3.ZERO, false, 64)


static func _city_hall(w, root: Node3D, pos: Vector3) -> void:
	var node := Node3D.new()
	node.name = "HarborCityHall"
	node.position = pos
	root.add_child(node)
	var stone := Color(0.74, 0.71, 0.63)
	var stone_dark := Color(0.55, 0.53, 0.48)
	w._pbox(node, "CityHallSteps", Vector3(0.0, 0.6, 12.0), Vector3(86.0, 1.2, 86.0), stone_dark, 0.05, 0.86)
	w._pbox(node, "CityHallBody", Vector3(0.0, 13.0, 0.0), Vector3(74.0, 26.0, 50.0), stone, 0.06, 0.82)
	w._pbox(node, "CityHallCornice", Vector3(0.0, 26.2, 0.0), Vector3(78.0, 1.8, 54.0), stone_dark.lightened(0.1), 0.06, 0.8)
	w._pprism(node, "CityHallPediment", Vector3(0.0, 30.6, 0.0), Vector3(28.0, 7.6, 80.0), stone, 0.06, 0.8, Vector3(0.0, 90.0, 0.0))
	for index in 8:
		var cx := -31.5 + float(index) * 9.0
		w._pcyl(node, "CityHallColumn", Vector3(cx, 12.6, 27.0), 1.25, 24.2, stone.lightened(0.06), 0.06, 0.78, Vector3.ZERO, 1.05, 14)
		w._pbox(node, "CityHallColumnBase", Vector3(cx, 1.8, 27.0), Vector3(3.2, 1.6, 3.2), stone_dark, 0.06, 0.82)
		w._pbox(node, "CityHallColumnCap", Vector3(cx, 25.1, 27.0), Vector3(3.2, 1.2, 3.2), stone_dark, 0.06, 0.82)
	w._pbox(node, "CityHallEntablature", Vector3(0.0, 26.8, 27.0), Vector3(78.0, 3.0, 4.6), stone, 0.06, 0.8)
	w._pbox(node, "CityHallDoor", Vector3(0.0, 5.4, 25.25), Vector3(7.4, 9.2, 0.4), Color(0.20, 0.15, 0.11), 0.1, 0.82)
	var warm: Material = w._mat(Color(1.0, 0.72, 0.38), 0.0, 0.3, Color(1.0, 0.6, 0.26), 1.2)
	for wx in [-24.0, -14.0, 14.0, 24.0]:
		w._mesh_box(node, "CityHallWindow", Vector3(wx, 9.5, 25.15), Vector3(4.6, 8.0, 0.18), warm)
	for wz in [-14.0, 0.0, 14.0]:
		w._mesh_box(node, "CityHallSideWindow", Vector3(37.08, 14.0, wz), Vector3(0.18, 9.0, 5.0), warm)
	w._pcyl(node, "CityHallDrum", Vector3(0.0, 41.2, 0.0), 15.5, 9.0, stone.lightened(0.04), 0.06, 0.8, Vector3.ZERO, -1.0, 24)
	w._pcyl(node, "CityHallDrumCornice", Vector3(0.0, 45.8, 0.0), 17.0, 1.2, stone_dark, 0.06, 0.8, Vector3.ZERO, -1.0, 24)
	w._mesh_sphere(node, "CityHallDome", Vector3(0.0, 45.9, 0.0), 15.0, w._mat(Color(0.26, 0.44, 0.48), 0.38, 0.42, Color(0.08, 0.18, 0.20), 0.12), Vector3(1.0, 0.66, 1.0), 24)
	w._pcyl(node, "CityHallLantern", Vector3(0.0, 57.2, 0.0), 3.0, 5.4, stone.lightened(0.08), 0.08, 0.7, Vector3.ZERO, 2.4, 12)
	w._mesh_cyl(node, "CityHallSpire", Vector3(0.0, 63.6, 0.0), 2.5, 7.4, w._mat(Color(0.72, 0.68, 0.42), 0.5, 0.36), Vector3.ZERO, 0.02, 12)
	w._psphere(node, "CityHallSpireOrb", Vector3(0.0, 67.6, 0.0), 0.6, Color(0.86, 0.72, 0.32), 0.65, 0.28, Vector3.ONE, 10)
	w._label3d(node, "CITY HALL", Vector3(0.0, 30.2, 29.6), 0.12, Color(0.30, 0.24, 0.16), Vector3.ZERO, false, 64)
	w._add_collider(root, pos + Vector3(0.0, 20.0, 0.0), Vector3(78.0, 40.0, 54.0))


static func _port_terminal(w, root: Node3D, pos: Vector3, stone: Color) -> void:
	var node := Node3D.new()
	node.name = "PortAuthorityTerminal"
	node.position = pos
	root.add_child(node)
	var glass: Material = w._mat(Color(0.14, 0.38, 0.48), 0.45, 0.08, Color(0.14, 0.44, 0.56), 0.9, 1.0)
	w._pbox(node, "TerminalBody", Vector3(0.0, 7.0, 0.0), Vector3(58.0, 14.0, 32.0), stone.lightened(0.06), 0.08, 0.78)
	w._mesh_box(node, "TerminalGlassFront", Vector3(0.0, 7.2, -16.1), Vector3(50.0, 10.2, 0.22), glass)
	w._mesh_box(node, "TerminalGlassBack", Vector3(0.0, 7.2, 16.1), Vector3(50.0, 10.2, 0.22), glass)
	for mx in [-20.0, -10.0, 0.0, 10.0, 20.0]:
		w._pbox(node, "TerminalMullion", Vector3(mx, 7.2, -16.28), Vector3(0.55, 11.0, 0.3), Color(0.22, 0.25, 0.27), 0.45, 0.42)
	w._pbox(node, "TerminalCanopy", Vector3(0.0, 14.2, 0.0), Vector3(64.0, 0.9, 40.0), Color(0.28, 0.32, 0.35), 0.25, 0.52)
	w._pbox(node, "TerminalRoofDeck", Vector3(0.0, 15.2, 0.0), Vector3(44.0, 1.2, 24.0), Color(0.36, 0.40, 0.42), 0.2, 0.6)
	w._label3d(node, "PORT AUTHORITY", Vector3(0.0, 13.0, -16.5), 0.085, Color(0.92, 0.94, 0.96), Vector3.ZERO, false, 48)
	w._add_collider(root, pos + Vector3(0.0, 8.0, 0.0), Vector3(64.0, 16.0, 40.0))


static func _pier(w, root: Node3D, x: float, ground: float, index: int, _rng: RandomNumberGenerator) -> void:
	var deck_y := ground + 0.9
	var length := 340.0
	w._pbox(root, "HarborPier%d" % (index + 1), Vector3(x, deck_y - 0.45, -33392.0), Vector3(26.0, 0.9, length), Color(0.48, 0.48, 0.45), 0.06, 0.82)
	for side in [-1.0, 1.0]:
		w._pbox(root, "PierEdgeCurb", Vector3(x + side * 12.2, deck_y + 0.18, -33392.0), Vector3(1.4, 0.45, length), Color(0.34, 0.35, 0.35), 0.08, 0.8)
		for pile_index in 8:
			var pz := -33255.0 - float(pile_index) * 44.0
			w._pcyl(root, "PierPile", Vector3(x + side * 10.5, -1.0, pz), 1.25, 15.6, Color(0.32, 0.33, 0.33), 0.08, 0.82, Vector3.ZERO, -1.0, 12)
	for bollard_index in 8:
		for side in [-1.0, 1.0]:
			if bollard_index % 2 == 0:
				continue
			w._pcyl(root, "PierBollard", Vector3(x + side * 11.0, deck_y + 0.75, -33262.0 - float(bollard_index) * 42.0), 0.42, 1.1, Color(0.14, 0.15, 0.16), 0.5, 0.45, Vector3.ZERO, 0.34, 8)
	for lamp_z in [-33280.0, -33440.0, -33545.0]:
		for side in [-1.0, 1.0]:
			w._pbeam(root, "PierLampPost", Vector3(x + side * 11.4, deck_y + 0.2, lamp_z), Vector3(x + side * 11.4, deck_y + 6.4, lamp_z), 0.12, w._mat(Color(0.20, 0.22, 0.24), 0.5, 0.45))
			w._mesh_sphere(root, "PierLamp", Vector3(x + side * 11.4, deck_y + 6.45, lamp_z), 0.42, w._mat(Color(1.0, 0.76, 0.42), 0.0, 0.3, Color(1.0, 0.62, 0.26), 2.4), Vector3(1.0, 0.8, 1.0), 8)


static func _gantry_crane(w, root: Node3D, base: Vector3, color: Color) -> void:
	var node := Node3D.new()
	node.name = "HarborGantryCrane"
	node.position = base
	root.add_child(node)
	var frame: Material = w._mat(color, 0.32, 0.5)
	var dark: Material = w._mat(Color(0.20, 0.22, 0.24), 0.4, 0.5)
	for side_x in [-10.5, 10.5]:
		for side_z in [-5.5, 5.5]:
			w._pbeam(node, "CraneLeg", Vector3(side_x, 0.0, side_z), Vector3(side_x, 30.0, side_z * 0.72), 0.72, frame, 8)
		w._pbox(node, "CraneBogie", Vector3(side_x, 0.55, 0.0), Vector3(2.6, 1.1, 15.0), dark, 0.45, 0.5)
		for wheel_z in [-5.0, 0.0, 5.0]:
			w._pcyl(node, "CraneWheel", Vector3(side_x, 0.55, wheel_z), 0.72, 0.5, dark, 0.5, 0.42, Vector3(0.0, 0.0, 90.0), -1.0, 10)
	for beam_y in [14.0, 29.0]:
		for side_z in [-5.5, 5.5]:
			w._pbeam(node, "CraneCrossBeam", Vector3(-10.5, beam_y, side_z * (0.72 if beam_y > 20.0 else 1.0)), Vector3(10.5, beam_y, side_z * (0.72 if beam_y > 20.0 else 1.0)), 0.42, frame, 8)
		w._pbeam(node, "CraneCrossTie", Vector3(-10.5, 14.0, -5.5), Vector3(10.5, 29.0, -3.96), 0.2, frame, 6)
		w._pbeam(node, "CraneCrossTie", Vector3(-10.5, 14.0, 5.5), Vector3(10.5, 29.0, 3.96), 0.2, frame, 6)
	w._pbeam(node, "CraneBoom", Vector3(0.0, 30.5, 13.0), Vector3(0.0, 30.5, -36.0), 0.85, frame, 8)
	for side in [-1.0, 1.0]:
		w._pbeam(node, "CraneBoomChord", Vector3(side * 1.6, 31.6, 12.0), Vector3(side * 1.6, 31.6, -35.0), 0.28, frame, 6)
		w._pbeam(node, "CraneATie", Vector3(side * 3.3, 29.0, 0.5), Vector3(side * 1.2, 31.6, -30.0), 0.24, frame, 6)
	w._pbeam(node, "CraneApex", Vector3(0.0, 29.0, 1.0), Vector3(0.0, 47.0, 2.0), 0.52, frame, 8)
	w._pbeam(node, "CraneApexTie", Vector3(0.0, 47.0, 2.0), Vector3(0.0, 31.8, -30.0), 0.24, frame, 6)
	w._pbeam(node, "CraneApexTieBack", Vector3(0.0, 47.0, 2.0), Vector3(0.0, 31.8, 11.0), 0.24, frame, 6)
	w._pbox(node, "CraneMachineryHouse", Vector3(0.0, 33.2, 4.0), Vector3(7.5, 4.2, 8.5), Color(0.72, 0.74, 0.74), 0.3, 0.5)
	w._pbox(node, "CraneOperatorCab", Vector3(-9.0, 25.0, 0.0), Vector3(3.8, 3.6, 4.6), Color(0.82, 0.84, 0.84), 0.25, 0.48)
	w._mesh_box(node, "CraneCabGlass", Vector3(-10.95, 25.3, 0.0), Vector3(0.16, 2.0, 3.6), w._mat(Color(0.14, 0.26, 0.32), 0.4, 0.1, Color(0.10, 0.20, 0.26), 0.3))
	w._pbox(node, "CraneTrolley", Vector3(0.0, 29.6, -22.0), Vector3(5.2, 2.2, 4.2), dark, 0.42, 0.5)
	for side in [-1.5, 1.5]:
		w._pbeam(node, "CraneHoistCable", Vector3(side, 28.6, -22.0), Vector3(side, 13.6, -22.0), 0.09, dark, 5)
	var container_colors := [Color(0.62, 0.20, 0.12), Color(0.12, 0.32, 0.50), Color(0.18, 0.42, 0.26), Color(0.72, 0.56, 0.14)]
	w._pbox(node, "CraneSpreader", Vector3(0.0, 13.1, -22.0), Vector3(13.0, 0.5, 4.8), Color(0.88, 0.64, 0.16), 0.3, 0.46)
	w._pbox(node, "CraneContainer", Vector3(0.0, 10.8, -22.0), Vector3(12.4, 2.8, 4.8), container_colors[int(absf(base.x)) % container_colors.size()], 0.22, 0.56)
	w._pbox(node, "CraneHazardTip", Vector3(0.0, 30.5, -33.5), Vector3(1.3, 1.4, 5.0), Color(0.88, 0.18, 0.12), 0.2, 0.5)
	w._add_collider(root, base + Vector3(0.0, 15.0, 0.0), Vector3(24.0, 30.0, 15.0))


static func _lighthouse(w, root: Node3D, base: Vector3) -> void:
	var node := Node3D.new()
	node.name = "HarborLighthouse"
	node.position = base
	root.add_child(node)
	var white := Color(0.88, 0.87, 0.82)
	var red := Color(0.68, 0.16, 0.13)
	w._pcyl(node, "LighthousePlinth", Vector3(0.0, 0.8, 0.0), 5.4, 1.6, Color(0.46, 0.47, 0.45), 0.06, 0.82, Vector3.ZERO, 4.8, 20)
	for band in 4:
		var c: Color = white if band % 2 == 0 else red
		var r0 := 3.6 - float(band) * 0.32
		var r1 := 3.28 - float(band) * 0.32
		w._pcyl(node, "LighthouseTower", Vector3(0.0, 1.6 + 4.0 + float(band) * 4.0, 0.0), r0, 4.0, c, 0.08, 0.68, Vector3.ZERO, r1, 20)
	w._pcyl(node, "LighthouseGallery", Vector3(0.0, 19.0, 0.0), 3.3, 0.7, Color(0.20, 0.22, 0.24), 0.4, 0.46, Vector3.ZERO, -1.0, 20)
	w._pcyl(node, "LighthouseLampRoom", Vector3(0.0, 20.6, 0.0), 2.2, 2.6, w._mat(Color(1.0, 0.86, 0.52), 0.1, 0.15, Color(1.0, 0.78, 0.36), 5.0), 0.1, 0.15, Vector3.ZERO, -1.0, 16)
	for lantern_rib in 6:
		var a := TAU * float(lantern_rib) / 6.0
		w._pbeam(node, "LighthouseLanternFrame", Vector3(cos(a) * 2.25, 19.3, sin(a) * 2.25), Vector3(cos(a) * 2.25, 21.9, sin(a) * 2.25), 0.09, w._mat(Color(0.20, 0.22, 0.24), 0.45, 0.42))
	w._mesh_cyl(node, "LighthouseCupola", Vector3(0.0, 22.6, 0.0), 2.6, 2.2, w._mat(red.darkened(0.15), 0.25, 0.5), Vector3.ZERO, 0.2, 16)
	w._psphere(node, "LighthouseFinial", Vector3(0.0, 24.2, 0.0), 0.36, Color(0.84, 0.68, 0.28), 0.6, 0.3, Vector3.ONE, 8)
	w._add_collider(root, base + Vector3(0.0, 12.0, 0.0), Vector3(8.0, 24.0, 8.0))
