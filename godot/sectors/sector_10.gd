extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	var sea_mat: ShaderMaterial = w._flow_material(Color(0.015, 0.12, 0.24), Color(0.46, 0.68, 0.78), 0.32, 0.025)

	# Open ocean plane extending past the flight corridor to the horizon.
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(5200.0, 6900.0)
	var ocean_mesh := MeshInstance3D.new()
	ocean_mesh.name = "OpenOcean"
	ocean_mesh.mesh = ocean
	ocean_mesh.material_override = sea_mat
	ocean_mesh.position = Vector3(0.0, 0.03, -37330.0)
	ocean_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ocean_mesh)

	# Carrier wake trailing behind the fleet flagship at the checkpoint.
	var wake_quad := PlaneMesh.new()
	wake_quad.size = Vector2(96.0, 640.0)
	var carrier_wake := MeshInstance3D.new()
	carrier_wake.name = "FleetFlagshipWake"
	carrier_wake.mesh = wake_quad
	carrier_wake.material_override = w._wake_material()
	carrier_wake.position = Vector3(0.0, 0.16, -35740.0)
	carrier_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(carrier_wake)

	# Capital ships and escorts screening the flagship.
	Kit.make_warship(w, root, "FleetCruiserVanguard", Vector3(-400.0, 0.0, -35490.0), -4.0, "cruiser")
	Kit.make_warship(w, root, "FleetCruiserSentinel", Vector3(372.0, 0.0, -36250.0), 6.0, "cruiser")
	Kit.make_warship(w, root, "FleetDestroyerPicket", Vector3(-198.0, 0.0, -36190.0), 0.0, "destroyer")
	Kit.make_warship(w, root, "FleetDestroyerShield", Vector3(156.0, 0.0, -35990.0), 3.0, "destroyer")
	Kit.make_warship(w, root, "FleetDestroyerSpear", Vector3(64.0, 0.0, -36520.0), -2.0, "destroyer")
	Kit.make_warship(w, root, "FleetDestroyerWing", Vector3(292.0, 0.0, -35300.0), 0.0, "destroyer")
	Kit.make_warship(w, root, "FleetDestroyerRear", Vector3(-88.0, 0.0, -36870.0), 1.0, "destroyer")
	Kit.make_warship(w, root, "FleetOiler", Vector3(-342.0, 0.0, -36490.0), 0.0, "cargo")
	Kit.make_warship(w, root, "FleetSupplyShip", Vector3(118.0, 0.0, -37180.0), 0.0, "cargo")
	Kit.make_warship(w, root, "FleetPatrolNorth", Vector3(132.0, 0.0, -34710.0), 20.0, "patrol", 1.25)
	Kit.make_warship(w, root, "FleetPatrolWest", Vector3(-164.0, 0.0, -34360.0), -24.0, "patrol", 1.25)
	Kit.make_warship(w, root, "FleetPatrolEast", Vector3(236.0, 0.0, -35640.0), 12.0, "patrol", 1.2)
	Kit.make_warship(w, root, "FleetPatrolSouth", Vector3(-148.0, 0.0, -37320.0), 4.0, "patrol", 1.25)
	_submarine(w, root, Vector3(-520.0, 0.0, -36080.0), -8.0)

	# Channel buoys marking the approach lane.
	var buoy_zs := [-34150.0, -34550.0, -35000.0]
	var buoy_offsets := [124.0, 98.0, 76.0]
	for index in buoy_zs.size():
		var bz: float = buoy_zs[index]
		var off: float = buoy_offsets[index]
		_buoy(w, root, Vector3(-off, 0.0, bz), true)
		_buoy(w, root, Vector3(off, 0.0, bz), false)

	# Tropical vegetation and rocks on the four islands.
	for island in w.ISLANDS:
		var ix: float = island.x
		var iz: float = island.y
		var ir: float = island.z
		for index in 5:
			var angle := rng.randf_range(0.0, TAU)
			var dist := ir * rng.randf_range(0.12, 0.50)
			var x := ix + cos(angle) * dist
			var z := iz + sin(angle) * dist
			var ground: float = w.get_height(x, z)
			if ground < 3.5:
				continue
			w._pprism(root, "IslandBoulder", Vector3(x, ground + 1.2, z), Vector3(rng.randf_range(8.0, 18.0), rng.randf_range(4.0, 9.0), rng.randf_range(7.0, 15.0)), Color(0.30, 0.30, 0.28), 0.04, 0.92, Vector3(0.0, rng.randf_range(0.0, 180.0), 0.0))
			if index < 4:
				_palm(w, root, Vector3(x + rng.randf_range(-8.0, 8.0), ground, z + rng.randf_range(-8.0, 8.0)), rng.randf_range(11.0, 19.0), rng)
		# A small signal mast on each island summit.
		var peak_angle := rng.randf_range(0.0, TAU)
		var px := ix + cos(peak_angle) * ir * 0.08
		var pz := iz + sin(peak_angle) * ir * 0.08
		var peak_y: float = w.get_height(px, pz)
		w._pcyl(root, "IslandSignalMast", Vector3(px, peak_y + 7.0, pz), 0.28, 14.0, Color(0.62, 0.64, 0.65), 0.4, 0.45, Vector3.ZERO, 0.12, 8)
		w._pbox(root, "IslandSignalHut", Vector3(px + 4.0, peak_y + 1.8, pz), Vector3(5.0, 3.6, 4.2), Color(0.72, 0.70, 0.62), 0.06, 0.82)
		w._mesh_sphere(root, "IslandSignalLamp", Vector3(px, peak_y + 14.4, pz), 0.4, w._mat(Color(1.0, 0.42, 0.16), 0.0, 0.3, Color(1.0, 0.30, 0.10), 3.6), Vector3.ONE, 8)


static func _submarine(w, root: Node3D, pos: Vector3, rot_y: float) -> void:
	var sub := Node3D.new()
	sub.name = "FleetAttackSubmarine"
	sub.position = pos
	sub.rotation_degrees.y = rot_y
	root.add_child(sub)
	var hull := Color(0.11, 0.13, 0.15)
	var deck := Color(0.16, 0.18, 0.20)
	w._pcyl(sub, "SubHull", Vector3(0.0, -0.8, 0.0), 5.6, 88.0, hull, 0.32, 0.5, Vector3(90.0, 0.0, 0.0), -1.0, 20)
	w._psphere(sub, "SubBow", Vector3(0.0, -0.8, -44.0), 5.6, hull, 0.32, 0.5, Vector3(1.0, 1.0, 2.0), 20)
	w._mesh_cyl(sub, "SubSternCone", Vector3(0.0, -0.8, 50.0), 5.5, 12.0, w._mat(hull, 0.32, 0.5), Vector3(90.0, 0.0, 0.0), 0.9, 20)
	w._pbox(sub, "SubDeck", Vector3(0.0, 4.35, 0.0), Vector3(5.2, 0.35, 78.0), deck, 0.25, 0.65)
	w._pbox(sub, "SubSail", Vector3(0.0, 8.2, -10.0), Vector3(4.4, 7.8, 14.0), hull, 0.3, 0.5)
	w._pbox(sub, "SubSailBridge", Vector3(0.0, 12.6, -11.0), Vector3(3.2, 1.6, 7.0), deck, 0.3, 0.5)
	w._pbox(sub, "SubSailPlane", Vector3(0.0, 10.2, -10.0), Vector3(9.0, 0.4, 3.2), deck, 0.25, 0.6)
	for mast_z in [-13.5, -10.5, -7.0]:
		w._pbeam(sub, "SubMast", Vector3(0.0, 13.2, mast_z), Vector3(0.0, 20.0 - absf(mast_z + 10.5) * 0.7, mast_z + 0.4), 0.13, w._mat(Color(0.14, 0.16, 0.18), 0.45, 0.45))
	w._pbox(sub, "SubBowPlane", Vector3(0.0, -0.8, -31.0), Vector3(15.0, 0.42, 3.4), deck, 0.25, 0.6)
	w._pbox(sub, "SubSternPlane", Vector3(0.0, -0.8, 41.0), Vector3(12.0, 0.42, 3.0), deck, 0.25, 0.6)
	w._pbox(sub, "SubRudder", Vector3(0.0, 2.4, 45.0), Vector3(0.45, 7.4, 4.2), deck, 0.25, 0.6)
	Kit.add_wake(w, sub, 88.0, 11.0, 52.0)
	w._add_collider(root, pos + Vector3(0.0, 4.0, 0.0), Vector3(12.0, 16.0, 90.0), rot_y)


static func _buoy(w, root: Node3D, pos: Vector3, is_red: bool) -> void:
	var body_color := Color(0.68, 0.16, 0.12) if is_red else Color(0.14, 0.46, 0.24)
	var light_material: Material = w._mat(Color(1.0, 0.26, 0.16) if is_red else Color(0.20, 1.0, 0.42), 0.0, 0.25, Color(1.0, 0.16, 0.10) if is_red else Color(0.16, 0.9, 0.34), 4.2)
	w._pcyl(root, "ChannelBuoyFloat", pos + Vector3(0.0, 0.9, 0.0), 1.8, 2.6, body_color, 0.12, 0.6, Vector3.ZERO, 1.1, 14)
	w._pcyl(root, "ChannelBuoyBand", pos + Vector3(0.0, 1.6, 0.0), 1.75, 0.55, Color(0.86, 0.86, 0.82), 0.08, 0.6, Vector3.ZERO, -1.0, 14)
	w._pbeam(root, "ChannelBuoyMast", pos + Vector3(0.0, 2.2, 0.0), pos + Vector3(0.0, 5.4, 0.0), 0.14, w._mat(Color(0.24, 0.26, 0.27), 0.45, 0.45))
	w._mesh_sphere(root, "ChannelBuoyLight", pos + Vector3(0.0, 5.6, 0.0), 0.5, light_material, Vector3.ONE, 10)


static func _palm(w, root: Node3D, base: Vector3, height: float, rng: RandomNumberGenerator) -> void:
	var lean_x := rng.randf_range(-0.18, 0.18)
	var lean_z := rng.randf_range(-0.18, 0.18)
	var p0 := base
	var p1 := base + Vector3(lean_x * height * 0.35, height * 0.5, lean_z * height * 0.35)
	var p2 := base + Vector3(lean_x * height, height, lean_z * height)
	var trunk: Material = w._mat(Color(0.36, 0.27, 0.17), 0.02, 0.92)
	w._beam(root, "PalmTrunkLower", p0, p1, height * 0.055, trunk, 7)
	w._beam(root, "PalmTrunkUpper", p1, p2, height * 0.043, trunk, 7)
	var frond_mat: Material = w._mat(Color(0.18, 0.40, 0.19), 0.0, 0.82, Color(0.08, 0.20, 0.09), 0.12, 1.0, false, true)
	for index in 7:
		var angle := TAU * float(index) / 7.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var tip := p2 + dir * height * rng.randf_range(0.32, 0.42) + Vector3(0.0, -height * rng.randf_range(0.10, 0.22), 0.0)
		var side := Vector3(-dir.z, 0.0, dir.x)
		var mid := p2.lerp(tip, 0.5) + Vector3(0.0, height * 0.09, 0.0)
		var w_half := height * 0.075
		w._beam(root, "PalmFrondSpine", p2, tip, 0.11, frond_mat, 5)
		for edge in [-1.0, 1.0]:
			var leaf_a: Vector3 = mid + side * edge * w_half + Vector3(0.0, 0.3, 0.0)
			var leaf_b: Vector3 = tip + side * edge * w_half * 0.25
			w._beam(root, "PalmFrondEdge", p2.lerp(mid, 0.55), leaf_a, 0.16, frond_mat, 4)
			w._beam(root, "PalmFrondEdge", mid, leaf_b, 0.13, frond_mat, 4)
	w._psphere(root, "PalmCrown", p2, height * 0.055, Color(0.26, 0.22, 0.13), 0.0, 0.9, Vector3.ONE, 8)
