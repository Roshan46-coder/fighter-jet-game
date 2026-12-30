extends RefCounted

const Kit := preload("res://sectors/sector_kit.gd")


static func build(w, root: Node3D) -> void:
	var dam_z := -13000.0
	var dcx: float = w.path_x(dam_z)
	var crest_y: float = w.path_y(dam_z) - 112.0
	var base_y := crest_y - 180.0
	var half_span := 290.0
	var bulge := 55.0
	var concrete := Color(0.50, 0.51, 0.50)
	var concrete_dark := Color(0.36, 0.37, 0.37)

	# Upstream reservoir and downstream river.
	var reservoir_mat: ShaderMaterial = w._flow_material(Color(0.035, 0.24, 0.40), Color(0.50, 0.72, 0.84), 0.12, 0.05)
	var river_mat: ShaderMaterial = w._flow_material(Color(0.055, 0.26, 0.42), Color(0.76, 0.92, 0.97), 0.60, 0.10)
	var spill_mat: ShaderMaterial = w._flow_material(Color(0.28, 0.58, 0.78), Color(0.92, 0.98, 1.0), 1.55, 0.30)

	var reservoir_x := func(z: float) -> float: return w.path_x(z)
	var reservoir_y := func(_z: float) -> float: return w.RESERVOIR_LEVEL
	var reservoir_width := func(z: float) -> float: return 278.0 - 0.015 * absf(z + 12000.0)
	w._add_ribbon(root, "Reservoir", -11150.0, -12965.0, 22, reservoir_x, reservoir_y, reservoir_width, reservoir_mat)

	var river_x := func(z: float) -> float: return w.path_x(z) + 14.0 * sin(z * 0.007)
	var river_y := func(z: float) -> float: return w.path_y(z) - 153.0
	var river_width := func(z: float) -> float: return 68.0 + 14.0 * sin(z * 0.006 + 1.2)
	w._add_ribbon(root, "DownstreamRiver", -13015.0, -14880.0, 28, river_x, river_y, river_width, river_mat)

	# Curved concrete arch dam.
	_dam_mesh(w, root, dcx, dam_z, half_span, bulge, crest_y, base_y, concrete)
	for index in 8:
		var u0 := lerpf(-1.0, 1.0, float(index) / 8.0)
		var u1 := lerpf(-1.0, 1.0, float(index + 1) / 8.0)
		var x0: float = dcx + u0 * half_span
		var x1: float = dcx + u1 * half_span
		var z0: float = dam_z + bulge * (1.0 - u0 * u0)
		var z1: float = dam_z + bulge * (1.0 - u1 * u1)
		var seg_len := Vector2(x1 - x0, z1 - z0).length()
		var yaw := rad_to_deg(atan2(-(z1 - z0), x1 - x0))
		w._add_collider(root, Vector3((x0 + x1) * 0.5, (crest_y + base_y) * 0.5, (z0 + z1) * 0.5), Vector3(seg_len + 2.0, crest_y - base_y, 24.0), yaw)

	# Crest roadway and guard rails.
	var crest_paved := Color(0.17, 0.18, 0.19)
	var rail_mat: Material = w._mat(Color(0.62, 0.65, 0.66), 0.55, 0.38)
	for index in 16:
		var u0 := lerpf(-1.0, 1.0, float(index) / 16.0)
		var u1 := lerpf(-1.0, 1.0, float(index + 1) / 16.0)
		var x0: float = dcx + u0 * half_span
		var x1: float = dcx + u1 * half_span
		var z0: float = dam_z + bulge * (1.0 - u0 * u0)
		var z1: float = dam_z + bulge * (1.0 - u1 * u1)
		var seg_len := Vector2(x1 - x0, z1 - z0).length()
		var yaw := rad_to_deg(atan2(-(z1 - z0), x1 - x0))
		w._pbox(root, "DamCrestRoad", Vector3((x0 + x1) * 0.5, crest_y + 0.35, (z0 + z1) * 0.5), Vector3(seg_len + 0.6, 0.7, 9.2), crest_paved, 0.05, 0.88, Vector3(0.0, yaw, 0.0))
		w._pbox(root, "DamCrestCurb", Vector3((x0 + x1) * 0.5, crest_y + 0.95, (z0 + z1) * 0.5), Vector3(seg_len + 0.6, 0.5, 0.55), concrete.lightened(0.12), 0.08, 0.72, Vector3(0.0, yaw, 0.0))
	for index in 20:
		var u := lerpf(-1.0, 1.0, float(index) / 20.0)
		var x: float = dcx + u * half_span
		var z: float = dam_z + bulge * (1.0 - u * u)
		for side in [-1.0, 1.0]:
			var zr: float = z + side * 5.0
			w._pcyl(root, "DamRailPost", Vector3(x, crest_y + 1.8, zr), 0.13, 2.4, Color(0.56, 0.59, 0.60), 0.5, 0.4, Vector3.ZERO, -1.0, 6)
		if index > 0:
			var uprev := lerpf(-1.0, 1.0, float(index - 1) / 20.0)
			var xp: float = dcx + uprev * half_span
			var zp: float = dam_z + bulge * (1.0 - uprev * uprev)
			for side in [-1.0, 1.0]:
				w._beam(root, "DamGuardRail", Vector3(xp, crest_y + 2.75, zp + side * 5.0), Vector3(x, crest_y + 2.75, z + side * 5.0), 0.11, rail_mat)
				w._beam(root, "DamGuardRail", Vector3(xp, crest_y + 1.6, zp + side * 5.0), Vector3(x, crest_y + 1.6, z + side * 5.0), 0.09, rail_mat)

	# Spillway chutes and plunge-pool foam.
	var river_bottom_y: float = w.path_y(dam_z - 170.0) - 151.0
	for u in [-0.44, 0.0, 0.44]:
		var uf: float = u
		var chute_x: float = dcx + uf * half_span
		var zc: float = dam_z + bulge * (1.0 - uf * uf)
		var top_y := crest_y - 2.0
		var bottom_y := river_bottom_y + 2.0
		var top_z := zc - 5.8
		var bottom_z := zc - 19.0
		var height := top_y - bottom_y
		var quad := QuadMesh.new()
		quad.size = Vector2(21.0, height)
		var chute := MeshInstance3D.new()
		chute.name = "SpillwayChute"
		chute.mesh = quad
		chute.material_override = spill_mat
		chute.position = Vector3(chute_x, (top_y + bottom_y) * 0.5, (top_z + bottom_z) * 0.5 - 0.4)
		chute.rotation_degrees.x = rad_to_deg(atan2(top_z - bottom_z, height))
		chute.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(chute)
		for side in [-1.0, 1.0]:
			w._pbox(root, "SpillwayWall", Vector3(chute_x + side * 11.2, (top_y + bottom_y) * 0.5, (top_z + bottom_z) * 0.5 - 0.3), Vector3(1.6, height, 3.2), concrete.lightened(0.08), 0.1, 0.7, Vector3(rad_to_deg(atan2(top_z - bottom_z, height)), 0.0, 0.0))
		for puff in 5:
			w._mesh_sphere(
				root,
				"SpillwayFoam",
				Vector3(chute_x + (float(puff) - 2.0) * 4.6, river_bottom_y + 1.5 + (puff % 2) * 1.0, bottom_z - 7.0 - float(puff % 3) * 3.5),
				4.6,
				w._mat(Color(0.86, 0.95, 0.99), 0.0, 0.35, Color(0.32, 0.50, 0.62), 0.25),
				Vector3(1.8, 0.7, 1.5),
				10
			)

	# Crest control house and navigation beacons.
	w._pbox(root, "DamControlHouse", Vector3(dcx - 212.0, crest_y + 3.4, dam_z + 26.0), Vector3(18.0, 7.4, 13.0), Color(0.62, 0.63, 0.62), 0.14, 0.64)
	w._pbox(root, "DamControlRoof", Vector3(dcx - 212.0, crest_y + 7.5, dam_z + 26.0), Vector3(20.0, 0.8, 15.0), Color(0.28, 0.32, 0.34), 0.25, 0.55)
	for beacon_x in [-half_span + 12.0, 0.0, half_span - 12.0]:
		var u: float = beacon_x / half_span
		var bz: float = dam_z + bulge * (1.0 - u * u) - 5.2
		w._mesh_sphere(root, "DamBeacon", Vector3(dcx + beacon_x, crest_y + 4.2, bz), 0.75, w._mat(Color(1.0, 0.66, 0.20), 0.0, 0.3, Color(1.0, 0.55, 0.12), 4.2), Vector3.ONE, 8)

	# Powerhouse below the dam with a glazed atrium.
	var ph_x := dcx - 128.0
	var ph_z := -13195.0
	var ph_top: float = w._add_platform(root, "PowerhousePlatform", ph_x, ph_z, 76.0, 48.0, concrete_dark, 10.0)
	var glass_mat: Material = w._mat(Color(0.16, 0.40, 0.48, 0.55), 0.45, 0.08, Color(0.20, 0.58, 0.66), 1.35, 0.62)
	w._pbox(root, "Powerhouse", Vector3(ph_x, ph_top + 9.0, ph_z), Vector3(54.0, 18.0, 30.0), Color(0.60, 0.61, 0.60), 0.16, 0.64)
	w._mesh_box(root, "PowerhouseAtriumGlass", Vector3(ph_x + 4.0, ph_top + 8.6, ph_z + 15.08), Vector3(28.0, 13.0, 0.3), glass_mat)
	for px in [-10.0, 0.0, 10.0]:
		w._pbox(root, "AtriumMullion", Vector3(ph_x + 4.0 + px, ph_top + 8.6, ph_z + 15.28), Vector3(0.55, 13.4, 0.35), Color(0.20, 0.23, 0.25), 0.5, 0.4)
	for py in [-4.0, 0.0, 4.0]:
		w._pbox(root, "AtriumTransom", Vector3(ph_x + 4.0, ph_top + 8.6 + py, ph_z + 15.28), Vector3(28.0, 0.35, 0.35), Color(0.20, 0.23, 0.25), 0.5, 0.4)
	w._pbox(root, "PowerhouseRoof", Vector3(ph_x, ph_top + 18.5, ph_z), Vector3(58.0, 1.2, 34.0), Color(0.28, 0.31, 0.33), 0.25, 0.54)
	w._pbox(root, "PowerhouseChimney", Vector3(ph_x - 20.0, ph_top + 24.0, ph_z - 8.0), Vector3(3.4, 12.0, 3.4), Color(0.46, 0.46, 0.45), 0.12, 0.76)
	w._add_collider(root, Vector3(ph_x, ph_top + 9.0, ph_z), Vector3(58.0, 19.0, 34.0))
	for pipe_index in 3:
		var pipe_x := ph_x - 14.0 + float(pipe_index) * 14.0
		var pipe_a := Vector3(pipe_x, ph_top + 13.0, ph_z - 15.0)
		var pipe_b := Vector3(dcx + (pipe_x - dcx) * 0.55, base_y + 150.0, dam_z - 16.0)
		w._beam(root, "Penstock", pipe_a, pipe_b, 2.2, w._mat(Color(0.26, 0.30, 0.32), 0.52, 0.42), 10)
	w._label3d(root, "HYDRO PLANT", Vector3(ph_x + 4.0, ph_top + 16.2, ph_z + 15.5), 0.075, Color(0.90, 0.96, 1.0), Vector3.ZERO, true, 48)

	# Arched road bridge downstream.
	_bridge(w, root, -13900.0, concrete)

	# High-voltage transmission line down the canyon.
	var tower_zs := [-13520.0, -13980.0, -14440.0, -14820.0]
	for index in tower_zs.size():
		var z: float = tower_zs[index]
		for side in [-1.0, 1.0]:
			if index == 3 and side > 0.0:
				continue
			var x: float = w.path_x(z) + side * (float(w._sector_blend(w.WIDTHS, z)) * 0.56)
			Kit.pylon(w, root, Vector3(x, w.get_height(x, z), z), 40.0, Color(0.48, 0.51, 0.52))


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)


static func _dam_mesh(w, root: Node3D, dcx: float, dam_z: float, half_span: float, bulge: float, crest_y: float, base_y: float, concrete: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 28
	var top_thickness := 10.0
	var bottom_thickness := 36.0
	for i in segments:
		var u0 := lerpf(-1.0, 1.0, float(i) / float(segments))
		var u1 := lerpf(-1.0, 1.0, float(i + 1) / float(segments))
		var x0: float = dcx + u0 * half_span
		var x1: float = dcx + u1 * half_span
		var z0: float = dam_z + bulge * (1.0 - u0 * u0)
		var z1: float = dam_z + bulge * (1.0 - u1 * u1)
		var t0 := Vector3(x0, crest_y, z0 - top_thickness * 0.5)
		var t1 := Vector3(x1, crest_y, z1 - top_thickness * 0.5)
		var tb0 := Vector3(x0, crest_y, z0 + top_thickness * 0.5)
		var tb1 := Vector3(x1, crest_y, z1 + top_thickness * 0.5)
		var b0 := Vector3(x0, base_y, z0 - bottom_thickness * 0.5)
		var b1 := Vector3(x1, base_y, z1 - bottom_thickness * 0.5)
		var bb0 := Vector3(x0, base_y, z0 + bottom_thickness * 0.5)
		var bb1 := Vector3(x1, base_y, z1 + bottom_thickness * 0.5)
		_quad(st, t0, t1, tb1, tb0)
		_quad(st, t0, t1, b1, b0)
		_quad(st, tb0, bb0, bb1, tb1)
		if i == 0:
			_quad(st, t0, b0, bb0, tb0)
		if i == segments - 1:
			_quad(st, t1, tb1, bb1, b1)
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = "ArchDam"
	instance.mesh = st.commit()
	instance.material_override = w._mat(concrete, 0.08, 0.78, Color.BLACK, 0.0, 1.0, false, true)
	root.add_child(instance)


static func _bridge(w, root: Node3D, z: float, concrete: Color) -> void:
	var cx: float = w.path_x(z)
	var deck_y: float = w.path_y(z) - 138.0
	var half_span := 262.0
	var deck_mat := Color(0.20, 0.21, 0.22)
	var bridge_root := Node3D.new()
	bridge_root.name = "ArchedRoadBridge"
	root.add_child(bridge_root)
	var box_count := 14
	var segment_length := half_span * 2.0 / float(box_count)
	for i in box_count:
		var x := cx - half_span + segment_length * (float(i) + 0.5)
		w._pbox(bridge_root, "BridgeDeck", Vector3(x, deck_y, z), Vector3(segment_length + 0.6, 1.8, 16.0), deck_mat, 0.05, 0.86)
		w._pbox(bridge_root, "BridgeParapetNorth", Vector3(x, deck_y + 1.35, z - 7.7), Vector3(segment_length + 0.6, 1.1, 0.6), concrete.lightened(0.12), 0.1, 0.7)
		w._pbox(bridge_root, "BridgeParapetSouth", Vector3(x, deck_y + 1.35, z + 7.7), Vector3(segment_length + 0.6, 1.1, 0.6), concrete.lightened(0.12), 0.1, 0.7)
	w._add_collider(root, Vector3(cx, deck_y, z), Vector3(half_span * 2.0, 3.0, 16.4))

	for side in [-1.0, 1.0]:
		var pier_x: float = cx + side * 86.0
		var ground_y: float = w.get_height(pier_x, z)
		var pier_height: float = maxf(deck_y - ground_y + 6.0, 8.0)
		w._pbox(bridge_root, "BridgePier", Vector3(pier_x, deck_y - pier_height * 0.5 - 1.0, z), Vector3(10.0, pier_height, 22.0), concrete, 0.08, 0.78)
		w._add_collider(root, Vector3(pier_x, deck_y - pier_height * 0.5, z), Vector3(10.0, pier_height, 22.0))

	var spans := [[-half_span, -86.0], [-86.0, 86.0], [86.0, half_span]]
	var arch_mat: Material = w._mat(concrete.lightened(0.06), 0.08, 0.74)
	for span in spans:
		var x0: float = cx + float(span[0])
		var x1: float = cx + float(span[1])
		var span_half := (x1 - x0) * 0.5
		var center_x := (x0 + x1) * 0.5
		var spring_y := deck_y - 44.0
		var rise := 38.0
		var steps := 8
		for rib_side in [-1.0, 1.0]:
			var rib_z: float = z + rib_side * 6.2
			for step in steps:
				var t0 := float(step) / float(steps)
				var t1 := float(step + 1) / float(steps)
				var a := Vector3(center_x - span_half + t0 * span_half * 2.0, spring_y + rise * sin(t0 * PI), rib_z)
				var b := Vector3(center_x - span_half + t1 * span_half * 2.0, spring_y + rise * sin(t1 * PI), rib_z)
				w._beam(bridge_root, "BridgeArchRib", a, b, 0.95, arch_mat, 7)
			for index in 5:
				var t := (float(index) + 0.5) / 5.0
				var ax := center_x - span_half + t * span_half * 2.0
				var ay := spring_y + rise * sin(t * PI)
				w._beam(bridge_root, "BridgeSpandrel", Vector3(ax, ay, rib_z), Vector3(ax, deck_y - 0.9, rib_z), 0.32, arch_mat, 6)
		for index in 4:
			var t := (float(index) + 0.5) / 4.0
			var ax := center_x - span_half + t * span_half * 2.0
			var ay := spring_y + rise * sin(t * PI)
			w._beam(bridge_root, "BridgeCrossBeam", Vector3(ax, ay, z - 6.2), Vector3(ax, ay, z + 6.2), 0.35, arch_mat, 6)
	for side in [-1.0, 1.0]:
		w._pbox(bridge_root, "BridgeApproach", Vector3(cx + side * (half_span + 22.0), deck_y - 1.2, z), Vector3(44.0, 2.0, 16.0), deck_mat, 0.05, 0.88)
		w._add_collider(root, Vector3(cx + side * (half_span + 22.0), deck_y - 1.0, z), Vector3(44.0, 3.0, 16.0))
