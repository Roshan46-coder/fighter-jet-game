extends RefCounted


static func build(w, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2202
	var water_mat: ShaderMaterial = w._flow_material(Color(0.055, 0.28, 0.45), Color(0.72, 0.90, 0.97), 0.62, 0.10)
	var fall_mat: ShaderMaterial = w._flow_material(Color(0.24, 0.55, 0.78), Color(0.88, 0.96, 1.0), 1.15, 0.28)
	var ice_mat: Material = w._mat(Color(0.28, 0.60, 0.82), 0.16, 0.10, Color(0.10, 0.32, 0.52), 0.30, 0.80, false, true)
	var ice_solid: Material = w._mat(Color(0.42, 0.72, 0.90), 0.10, 0.16, Color(0.12, 0.34, 0.52), 0.16, 1.0)
	var foam_mat: Material = w._mat(Color(0.82, 0.93, 0.98), 0.0, 0.35, Color(0.30, 0.48, 0.62), 0.22)

	var z_a := -3560.0
	var z_b := -7240.0
	var level_fn := func(z: float) -> float: return w.path_y(z) - 153.0
	var x_a := func(z: float) -> float: return w.path_x(z) - 58.0 + 24.0 * sin(z * 0.0062)
	var x_b := func(z: float) -> float: return w.path_x(z) + 12.0 + 21.0 * sin(z * 0.0048 + 1.4)
	var x_c := func(z: float) -> float: return w.path_x(z) + 68.0 + 16.0 * sin(z * 0.0055 + 3.1)
	var width_a := func(z: float) -> float: return 34.0 + 9.0 * sin(z * 0.009)
	var width_b := func(z: float) -> float: return 44.0 + 11.0 * sin(z * 0.007 + 0.8)
	var width_c := func(z: float) -> float: return 24.0 + 6.0 * sin(z * 0.011 + 2.0)
	w._add_ribbon(root, "MeltwaterBraidWest", z_a, z_b, 40, x_a, level_fn, width_a, water_mat)
	w._add_ribbon(root, "MeltwaterBraidMain", z_a, z_b, 40, x_b, level_fn, width_b, water_mat)
	w._add_ribbon(root, "MeltwaterBraidEast", z_a, z_b, 40, x_c, level_fn, width_c, water_mat)

	# Towering blue ice slabs and crystalline shards framing the gorge.
	for side in [-1.0, 1.0]:
		for index in 7:
			var z := -3820.0 - float(index) * 500.0 - rng.randf_range(0.0, 90.0)
			var width: float = w._sector_blend(w.WIDTHS, z)
			var offset: float = side * (width * rng.randf_range(0.78, 1.02))
			var x: float = w.path_x(z) + offset
			var base_y: float = w.get_height(x, z) - 6.0
			var shard_height := rng.randf_range(85.0, 180.0)
			var shard_radius := rng.randf_range(14.0, 27.0)
			w._mesh_prism(
				root,
				"IceShard",
				Vector3(x, base_y + shard_height * 0.5, z),
				Vector3(shard_radius * 2.0, shard_height, shard_radius * rng.randf_range(1.2, 2.0)),
				ice_mat,
				Vector3(rng.randf_range(-5.0, 5.0), rng.randf_range(0.0, 180.0), side * rng.randf_range(2.0, 9.0))
			)
		for index in 3:
			var z := -4200.0 - float(index) * 1150.0
			var width: float = w._sector_blend(w.WIDTHS, z)
			var x: float = w.path_x(z) + side * width * 0.86
			var base_y: float = w.get_height(x, z) - 20.0
			w._mesh_box(
				root,
				"GlacierWall",
				Vector3(x, base_y + 100.0, z),
				Vector3(64.0, 180.0, rng.randf_range(120.0, 190.0)),
				ice_mat,
				Vector3(rng.randf_range(-4.0, 4.0), rng.randf_range(-18.0, 18.0), side * rng.randf_range(4.0, 12.0))
			)

	# Frozen waterfalls spilling over the ice walls into misty plunge pools.
	var falls := [
		[-4450.0, -1.0], [-5850.0, 1.0], [-6750.0, -1.0], [-5200.0, 1.0]
	]
	for fall in falls:
		var fz: float = float(fall[0])
		var side: float = float(fall[1])
		var width: float = w._sector_blend(w.WIDTHS, fz)
		var px: float = w.path_x(fz)
		var x: float = px + side * width * 0.68
		var top_y: float = w.path_y(fz) + 138.0
		var ground_y: float = w.get_height(x, fz)
		var water_y: float = w.path_y(fz) - 153.0
		var bottom_y: float = minf(water_y - 6.0, ground_y - 40.0)
		var fall_height: float = top_y - bottom_y
		var quad := QuadMesh.new()
		quad.size = Vector2(17.0, fall_height)
		var fall_mesh := MeshInstance3D.new()
		fall_mesh.name = "FrozenWaterfall"
		fall_mesh.mesh = quad
		fall_mesh.material_override = fall_mat
		fall_mesh.position = Vector3(x, (top_y + bottom_y) * 0.5, fz)
		fall_mesh.rotation_degrees.y = side * 90.0
		fall_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fall_mesh)

		var rim_x: float = w.path_x(fz) + side * width * 0.70
		var rim_y: float = maxf(w.get_height(rim_x, fz), water_y + 4.0)
		for puff in 4:
			w._mesh_sphere(
				root,
				"IcefallPlungeFoam",
				Vector3(rim_x - side * rng.randf_range(0.0, 18.0), rim_y + rng.randf_range(0.0, 4.0), fz + rng.randf_range(-12.0, 12.0)),
				rng.randf_range(5.0, 10.0),
				foam_mat,
				Vector3(1.5, 0.85, 1.4),
				10
			)
		for icicle in 5:
			var iz := fz + rng.randf_range(-8.0, 8.0)
			w._mesh_cyl(
				root,
				"Icicle",
				Vector3(rim_x - side * 3.0 + rng.randf_range(-8.0, 8.0), rim_y + 11.0 + rng.randf_range(0.0, 8.0), iz),
				0.75,
				rng.randf_range(7.0, 14.0),
				ice_solid,
				Vector3(180.0, 0.0, 0.0),
				0.03,
				5
			)

	# A natural ice arch spanning part of the braided stream.
	var arch_z := -6200.0
	var arch_x: float = w.path_x(arch_z)
	var arch_floor: float = w.path_y(arch_z) - 150.0
	for side in [-1.0, 1.0]:
		w._pbeam(
			root,
			"IceArchRib",
			Vector3(arch_x + side * 110.0, arch_floor - 10.0, arch_z),
			Vector3(arch_x + side * 22.0, arch_floor + 88.0, arch_z),
			9.0,
			ice_solid,
			8
		)
	w._pbeam(root, "IceArchKeystone", Vector3(arch_x - 26.0, arch_floor + 84.0, arch_z), Vector3(arch_x + 26.0, arch_floor + 84.0, arch_z), 11.0, ice_solid, 8)
	for side in [-1.0, 1.0]:
		for index in 4:
			var z := -3950.0 - float(index) * 820.0
			var x: float = w.path_x(z) + side * (float(w._sector_blend(w.WIDTHS, z)) * 0.55 + 30.0)
			var ground: float = w.get_height(x, z)
			w._pprism(root, "MoraineBoulder", Vector3(x, ground + 2.5, z), Vector3(rng.randf_range(12.0, 22.0), rng.randf_range(6.0, 12.0), rng.randf_range(10.0, 20.0)), Color(0.24, 0.27, 0.30), 0.05, 0.86, Vector3(0.0, rng.randf_range(0.0, 180.0), 0.0))
