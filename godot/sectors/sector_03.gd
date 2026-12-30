extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var top: float = w._add_platform(root, "RadarOutpostPlatform", -172.0, -9150.0, 140.0, 200.0, Color(0.38, 0.40, 0.41), 12.0)
	var concrete := Color(0.48, 0.50, 0.51)
	var dark_metal := Color(0.22, 0.25, 0.27)
	var white := Color(0.82, 0.85, 0.86)

	# Command centre and equipment shelters.
	w._pbox(root, "OutpostCommandBunker", Vector3(-168.0, top + 5.5, -9110.0), Vector3(50.0, 11.0, 36.0), concrete, 0.14, 0.66)
	w._pbox(root, "CommandRoof", Vector3(-168.0, top + 11.6, -9110.0), Vector3(54.0, 1.2, 40.0), concrete.darkened(0.12), 0.24, 0.58)
	var window_mat: Material = w._mat(Color(0.12, 0.32, 0.38), 0.35, 0.14, Color(0.16, 0.48, 0.58), 1.25)
	w._mesh_box(root, "CommandWindowBand", Vector3(-168.0, top + 7.2, -9091.8), Vector3(42.0, 1.5, 0.25), window_mat)
	w._mesh_box(root, "CommandWindowSide", Vector3(-142.7, top + 7.2, -9110.0), Vector3(0.25, 1.5, 26.0), window_mat)
	w._pbox(root, "CommandDoor", Vector3(-182.0, top + 2.6, -9091.9), Vector3(4.4, 5.2, 0.3), dark_metal, 0.45, 0.42)
	w._pcyl(root, "CommandAntenna", Vector3(-150.0, top + 17.0, -9115.0), 0.28, 11.0, Color(0.55, 0.58, 0.60), 0.5, 0.4, Vector3.ZERO, -1.0, 8)
	w._psphere(root, "CommandAntennaTip", Vector3(-150.0, top + 22.6, -9115.0), 0.4, Color(1.0, 0.35, 0.14), 0.0, 0.3, Vector3.ONE, 8)
	w._add_collider(root, Vector3(-168.0, top + 5.5, -9110.0), Vector3(54.0, 13.0, 40.0))

	for index in 2:
		var sz := -9230.0 - float(index) * 34.0
		w._pbox(root, "OutpostShelter", Vector3(-116.0, top + 3.5, sz), Vector3(28.0, 7.0, 22.0), Color(0.42, 0.46, 0.45), 0.18, 0.62)
		w._mesh_box(root, "ShelterSkylight", Vector3(-116.0, top + 7.1, sz), Vector3(18.0, 0.25, 8.0), window_mat)
		w._add_collider(root, Vector3(-116.0, top + 3.5, sz), Vector3(28.0, 7.0, 22.0))

	# Radomes.
	_radome(w, root, "OutpostRadomeA", Vector3(-204.0, top, -9195.0), 12.5)
	_radome(w, root, "OutpostRadomeB", Vector3(-146.0, top, -9205.0), 9.5)

	# Steerable tracking dishes.
	Kit.radar_dish(w, root, "OutpostTrackerA", Vector3(-200.0, top, -9020.0), 8.5, 8.0, -36.0, -34.0, Color(0.80, 0.83, 0.85))
	Kit.radar_dish(w, root, "OutpostTrackerB", Vector3(-142.0, top, -9000.0), 9.8, 6.5, -42.0, 144.0, Color(0.74, 0.78, 0.80))

	# Lattice comms/searchlight towers.
	var tower_positions := [
		[Vector3(-224.0, top, -9080.0), 42.0, -14.0, 88.0, true],
		[Vector3(-118.0, top, -9055.0), 36.0, -18.0, 82.0, true],
		[Vector3(-222.0, top, -9228.0), 38.0, -10.0, 100.0, false],
	]
	for index in tower_positions.size():
		var data: Array = tower_positions[index]
		var base: Vector3 = data[0]
		var height: float = float(data[1])
		Kit.lattice_tower(w, root, "OutpostCommsTower%d" % (index + 1), base, height, 6.4, Color(0.52, 0.55, 0.56))
		w._psphere(root, "TowerBeacon", base + Vector3(0.0, height + 1.4, 0.0), 0.55, Color(1.0, 0.30, 0.14), 0.0, 0.3)
		if bool(data[4]):
			w._mesh_sphere(root, "SearchlightLens", base + Vector3(1.2, height - 1.6, 0.0), 1.15, w._mat(Color(0.9, 0.97, 1.0), 0.0, 0.2, Color(0.78, 0.92, 1.0), 4.0), Vector3(1.3, 1.0, 1.0), 10)
			w._pcyl(root, "SearchlightHousing", base + Vector3(0.0, height - 1.6, 0.0), 1.5, 2.6, dark_metal, 0.45, 0.44, Vector3(0.0, 0.0, 90.0), -1.0, 10)
			var light := SpotLight3D.new()
			light.name = "SearchlightBeam"
			light.position = base + Vector3(1.8, height - 1.6, 0.0)
			light.rotation_degrees = Vector3(float(data[2]), float(data[3]), 0.0)
			light.light_color = Color(0.76, 0.90, 1.0)
			light.light_energy = 5.0
			light.spot_range = 220.0
			light.spot_angle = 16.0
			light.spot_attenuation = 0.8
			light.shadow_enabled = false
			root.add_child(light)

	# Perimeter fence around the platform.
	var fence_y := top + 0.1
	for side in [-1.0, 1.0]:
		var fx: float = -172.0 + side * 67.0
		for index in 10:
			var z := -9245.0 + float(index) * 21.0
			w._pcyl(root, "OutpostFencePost", Vector3(fx, fence_y + 1.7, z), 0.10, 3.4, dark_metal, 0.4, 0.5, Vector3.ZERO, -1.0, 6)
		for rail_y in [1.2, 2.5]:
			w._pbeam(root, "OutpostFenceRail", Vector3(fx, fence_y + rail_y, -9245.0), Vector3(fx, fence_y + rail_y, -9056.0), 0.07, w._mat(dark_metal, 0.4, 0.5))
	for end_z in [-9245.0, -9056.0]:
		for index in 7:
			var x := -238.0 + float(index) * 22.0
			w._pcyl(root, "OutpostFencePost", Vector3(x, fence_y + 1.7, end_z), 0.10, 3.4, dark_metal, 0.4, 0.5, Vector3.ZERO, -1.0, 6)
		for rail_y in [1.2, 2.5]:
			w._pbeam(root, "OutpostFenceRail", Vector3(-239.0, fence_y + rail_y, end_z), Vector3(-105.0, fence_y + rail_y, end_z), 0.07, w._mat(dark_metal, 0.4, 0.5))

	# Winding dirt access track from the valley floor up to the outpost.
	var track_x := func(z: float) -> float: return w.path_x(z) - 305.0 + 72.0 * sin((z + 9000.0) * 0.013)
	var track_y := func(z: float) -> float: return w.get_height(float(track_x.call(z)), z) + 1.4
	var track_width := func(_z: float) -> float: return 9.0
	var dirt: Material = w._mat(Color(0.28, 0.23, 0.18), 0.0, 0.96, Color.BLACK, 0.0, 1.0, false, true)
	w._add_ribbon(root, "OutpostAccessTrack", -8680.0, -9410.0, 16, track_x, track_y, track_width, dirt)

	# Glass tree grove on the eastern lookout terrace.
	var lookout_x := 262.0
	var lookout_z := -8860.0
	var lookout_top: float = w._add_platform(root, "CrystalLookoutDeck", lookout_x, lookout_z, 96.0, 96.0, Color(0.31, 0.34, 0.37), 7.0)
	w._add_collider(root, Vector3(lookout_x, lookout_top - 3.5, lookout_z), Vector3(96.0, 7.0, 96.0))
	for side in [-1.0, 1.0]:
		for rail_y in [1.1, 2.2]:
			w._pbeam(root, "LookoutRail", Vector3(lookout_x + side * 46.0, lookout_top + rail_y, lookout_z - 46.0), Vector3(lookout_x + side * 46.0, lookout_top + rail_y, lookout_z + 46.0), 0.10, w._mat(Color(0.60, 0.68, 0.72), 0.55, 0.35))
			w._pbeam(root, "LookoutRail", Vector3(lookout_x - 46.0, lookout_top + rail_y, lookout_z + side * 46.0), Vector3(lookout_x + 46.0, lookout_top + rail_y, lookout_z + side * 46.0), 0.10, w._mat(Color(0.60, 0.68, 0.72), 0.55, 0.35))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		w._pbox(root, "LookoutBench", Vector3(lookout_x + float(corner.x) * 35.0, lookout_top + 0.55, lookout_z + float(corner.y) * 35.0), Vector3(8.0, 0.8, 2.4), Color(0.22, 0.26, 0.29), 0.4, 0.5)
	w._spawn_glass_grove(root, "CrystalLookoutGrove", Vector2(lookout_x, lookout_z), 35.0, 9, lookout_top, 303)
	w._pbox(root, "LookoutPlaque", Vector3(lookout_x, lookout_top + 1.4, lookout_z - 42.0), Vector3(11.0, 1.6, 0.8), Color(0.12, 0.32, 0.42), 0.3, 0.3)
	w._label3d(root, "CRYSTAL LOOKOUT", Vector3(lookout_x, lookout_top + 3.2, lookout_z - 42.0), 0.065, Color(0.72, 0.94, 1.0), Vector3.ZERO, true, 48)


static func _radome(w, root: Node3D, node_name: String, base: Vector3, radius: float) -> void:
	var node := Node3D.new()
	node.name = node_name
	node.position = base
	root.add_child(node)
	var white := Color(0.86, 0.88, 0.89)
	w._pcyl(node, "RadomeBase", Vector3(0.0, 2.6, 0.0), radius * 0.52, 5.2, Color(0.50, 0.52, 0.53), 0.25, 0.58, Vector3.ZERO, -1.0, 16)
	w._psphere(node, "RadomeDome", Vector3(0.0, 5.2 + radius, 0.0), radius, white, 0.12, 0.30, Vector3.ONE, 20)
	w._psphere(node, "RadomeBand", Vector3(0.0, 5.2 + radius, 0.0), radius * 1.012, Color(0.56, 0.60, 0.63), 0.25, 0.42, Vector3(1.0, 0.08, 1.0), 20)
	w._psphere(node, "RadomeCap", Vector3(0.0, 5.2 + radius * 2.02, 0.0), radius * 0.16, Color(0.72, 0.32, 0.16), 0.1, 0.5, Vector3.ONE, 8)
	w._pbox(node, "RadomePanel", Vector3(radius * 0.82, 5.2 + radius, 0.0), Vector3(radius * 0.36, radius * 1.25, radius * 0.9), Color(0.78, 0.81, 0.82), 0.16, 0.44)
	w._add_collider(root, base + Vector3(0.0, 5.2 + radius * 1.1, 0.0), Vector3(radius * 1.5, 5.2 + radius * 2.2, radius * 1.5))
