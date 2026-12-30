extends RefCounted

const MODEL_SCALE := 1.22
const GEAR_OFFSET := 1.22
const NOZZLE_X := 0.78 * 1.22
const NOZZLE_Y := -0.10 * 1.22
const NOZZLE_Z := 5.88 * 1.22


static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "TwinEngineFighter"
	var materials := _make_materials()
	_create_fuselage(root, materials)
	_create_nacelles(root, materials)
	_create_intakes(root, materials)
	_create_canopy(root, materials)
	_create_wings(root, materials)
	_create_tail_surfaces(root, materials)
	_create_wing_stores(root, materials)
	_create_details(root, materials)
	root.scale = Vector3.ONE * MODEL_SCALE
	return root


static func _make_materials() -> Dictionary:
	var steel := _make_steel_material()

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.055, 0.06, 0.07)
	dark.metallic = 0.55
	dark.roughness = 0.48
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED

	var panel_dark := StandardMaterial3D.new()
	panel_dark.albedo_color = Color(0.30, 0.33, 0.36)
	panel_dark.metallic = 0.85
	panel_dark.roughness = 0.34
	panel_dark.cull_mode = BaseMaterial3D.CULL_DISABLED

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.13, 0.17, 0.12, 0.80)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.72
	glass.roughness = 0.05
	glass.emission_enabled = true
	glass.emission = Color(0.16, 0.22, 0.10)
	glass.emission_energy_multiplier = 0.35
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	var nozzle_dark := StandardMaterial3D.new()
	nozzle_dark.albedo_color = Color(0.16, 0.15, 0.14)
	nozzle_dark.metallic = 0.88
	nozzle_dark.roughness = 0.34
	nozzle_dark.cull_mode = BaseMaterial3D.CULL_DISABLED

	var nozzle_petal := StandardMaterial3D.new()
	nozzle_petal.albedo_color = Color(0.42, 0.34, 0.23)
	nozzle_petal.metallic = 0.90
	nozzle_petal.roughness = 0.30
	nozzle_petal.cull_mode = BaseMaterial3D.CULL_DISABLED

	var exhaust := StandardMaterial3D.new()
	exhaust.albedo_color = Color(0.015, 0.016, 0.018)
	exhaust.metallic = 0.2
	exhaust.roughness = 0.72

	var missile_body := StandardMaterial3D.new()
	missile_body.albedo_color = Color(0.64, 0.67, 0.69)
	missile_body.metallic = 0.82
	missile_body.roughness = 0.28
	missile_body.cull_mode = BaseMaterial3D.CULL_DISABLED

	var missile_dark := StandardMaterial3D.new()
	missile_dark.albedo_color = Color(0.17, 0.19, 0.22)
	missile_dark.metallic = 0.55
	missile_dark.roughness = 0.4
	missile_dark.cull_mode = BaseMaterial3D.CULL_DISABLED

	var nozzle_glow := StandardMaterial3D.new()
	nozzle_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	nozzle_glow.albedo_color = Color(1.0, 0.52, 0.18)
	nozzle_glow.emission_enabled = true
	nozzle_glow.emission = Color(1.0, 0.36, 0.10)
	nozzle_glow.emission_energy_multiplier = 1.7
	nozzle_glow.cull_mode = BaseMaterial3D.CULL_DISABLED

	return {
		"steel": steel,
		"dark": dark,
		"panel_dark": panel_dark,
		"glass": glass,
		"nozzle_dark": nozzle_dark,
		"nozzle_petal": nozzle_petal,
		"exhaust": exhaust,
		"missile_body": missile_body,
		"missile_dark": missile_dark,
		"nozzle_glow": nozzle_glow,
	}


static func _make_steel_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 base_color : source_color = vec3(0.33, 0.36, 0.39);

varying vec3 local_pos;
varying vec3 local_normal;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y);
}

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 p = local_pos;
	vec3 n = normalize(local_normal);
	float across = abs(n.y) > abs(n.x) ? p.x : p.y;

	// Brushed grain stretched along the airflow axis.
	float bristle = noise2(vec2(across * 95.0, p.z * 3.2)) * 0.55
		+ noise2(vec2(across * 34.0 + 7.3, p.z * 1.6)) * 0.30
		+ noise2(vec2(across * 210.0, p.z * 7.0)) * 0.15;
	vec3 albedo = base_color * (0.84 + bristle * 0.20);
	float rough = 0.30 + bristle * 0.16;

	// Panel seams: ring frames along the fuselage and longitudinal seams.
	float dz = abs(fract(p.z / 0.95 + 0.5) - 0.5) * 0.95;
	float da = abs(fract(across / 0.72 + 0.5) - 0.5) * 0.72;
	float seam_ring = 1.0 - smoothstep(0.0, 0.028, dz);
	float seam_long = 1.0 - smoothstep(0.0, 0.024, da);
	float seam = max(seam_ring, seam_long * 0.85);
	albedo *= 1.0 - seam * 0.56;
	rough = mix(rough, 0.52, seam);

	// Rivets marching along both sets of panel seams.
	float rivet_ring = 1.0 - smoothstep(0.011, 0.026, length(vec2(
		abs(fract(across / 0.22 + 0.5) - 0.5) * 0.22, dz - 0.048)));
	float rivet_long = 1.0 - smoothstep(0.011, 0.026, length(vec2(
		abs(fract(p.z / 0.22 + 0.5) - 0.5) * 0.22, da - 0.048)));
	float rivet = max(rivet_ring, rivet_long);
	albedo *= 1.0 - rivet * 0.34;
	rough = mix(rough, 0.48, rivet);

	// Heat staining on the aft nacelles near the nozzles.
	float rear = smoothstep(3.55, 5.85, p.z);
	float nozzle_dist = length(vec2(abs(p.x) - 0.95, p.y + 0.10));
	float near_nozzle = 1.0 - smoothstep(0.32, 0.95, nozzle_dist);
	float heat = clamp(rear * (0.40 + 0.60 * near_nozzle) * (0.62 + 0.38 * noise2(vec2(p.x * 8.0, p.y * 8.0))), 0.0, 1.0);
	vec3 straw = vec3(0.64, 0.46, 0.22);
	vec3 temper_blue = vec3(0.24, 0.27, 0.42);
	vec3 heat_col = mix(straw, temper_blue, smoothstep(4.65, 5.80, p.z));
	albedo = mix(albedo, heat_col, heat * 0.58);
	albedo *= 1.0 - heat * near_nozzle * 0.16;
	rough = mix(rough, 0.46, heat * 0.6);

	ALBEDO = albedo;
	METALLIC = 0.90;
	ROUGHNESS = clamp(rough, 0.12, 0.88);
	SPECULAR = 0.62;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("base_color", Color(0.33, 0.36, 0.39))
	return material


static func _create_fuselage(root: Node3D, materials: Dictionary) -> void:
	var sections := [
		[-6.20, 0.030, 0.030, 0.06, 2.0],
		[-6.05, 0.110, 0.100, 0.05, 2.0],
		[-5.45, 0.240, 0.220, 0.04, 2.1],
		[-4.55, 0.380, 0.330, 0.03, 2.2],
		[-3.60, 0.500, 0.420, 0.02, 2.3],
		[-2.60, 0.620, 0.500, 0.02, 2.4],
		[-1.60, 0.780, 0.560, 0.01, 2.6],
		[-0.40, 0.950, 0.610, 0.00, 2.8],
		[1.00, 1.030, 0.630, 0.00, 2.9],
		[2.50, 1.030, 0.620, 0.00, 2.9],
		[4.00, 0.980, 0.580, 0.00, 2.8],
		[5.10, 0.900, 0.520, 0.00, 2.6],
	]
	var rings := []
	for section in sections:
		rings.append(_superellipse_ring(
			float(section[0]),
			0.0,
			float(section[3]),
			float(section[1]),
			float(section[2]),
			float(section[4]),
			24
		))
	_add_mesh(root, "Fuselage", _build_loft(rings, true, true), materials["steel"])

	var tail_rings := []
	for section in [
		[4.30, 0.52, 0.38, 0.02, 2.6],
		[5.05, 0.40, 0.31, 0.02, 2.5],
		[5.62, 0.26, 0.21, 0.02, 2.4],
	]:
		tail_rings.append(_superellipse_ring(
			float(section[0]),
			0.0,
			float(section[3]),
			float(section[1]),
			float(section[2]),
			float(section[4]),
			16
		))
	_add_mesh(root, "AftSpine", _build_loft(tail_rings, true, true), materials["steel"])


static func _create_nacelles(root: Node3D, materials: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		var rings := []
		for section in [
			[0.80, 0.44],
			[1.80, 0.54],
			[3.40, 0.56],
			[4.70, 0.54],
			[5.55, 0.50],
		]:
			rings.append(_superellipse_ring(
				float(section[0]),
				side * NOZZLE_X,
				NOZZLE_Y,
				float(section[1]),
				float(section[1]),
				2.0,
				18
			))
		var nacelle_name := "EngineNacelleRight" if side > 0.0 else "EngineNacelleLeft"
		_add_mesh(root, nacelle_name, _build_loft(rings, true, true), materials["steel"])
		_create_nozzle(root, side, materials)


static func _create_nozzle(root: Node3D, side: float, materials: Dictionary) -> void:
	var nozzle := Node3D.new()
	nozzle.name = "NozzleRight" if side > 0.0 else "NozzleLeft"
	nozzle.position = Vector3(side * NOZZLE_X, NOZZLE_Y, 0.0)
	root.add_child(nozzle)

	var shell := MeshInstance3D.new()
	shell.name = "NozzleShell"
	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.445
	shell_mesh.bottom_radius = 0.51
	shell_mesh.height = 0.44
	shell_mesh.radial_segments = 24
	shell_mesh.rings = 2
	shell_mesh.cap_top = false
	shell_mesh.cap_bottom = true
	shell.mesh = shell_mesh
	shell.rotation_degrees.x = 90.0
	shell.position.z = 5.72
	shell.material_override = materials["nozzle_dark"]
	nozzle.add_child(shell)

	var throat := MeshInstance3D.new()
	throat.name = "ExhaustThroat"
	var throat_mesh := CylinderMesh.new()
	throat_mesh.top_radius = 0.40
	throat_mesh.bottom_radius = 0.40
	throat_mesh.height = 0.05
	throat_mesh.radial_segments = 20
	throat.mesh = throat_mesh
	throat.rotation_degrees.x = 90.0
	throat.position.z = 5.86
	throat.material_override = materials["exhaust"]
	nozzle.add_child(throat)

	var glow := MeshInstance3D.new()
	glow.name = "NozzleGlow"
	var glow_mesh := CylinderMesh.new()
	glow_mesh.top_radius = 0.24
	glow_mesh.bottom_radius = 0.24
	glow_mesh.height = 0.02
	glow_mesh.radial_segments = 18
	glow.mesh = glow_mesh
	glow.rotation_degrees.x = 90.0
	glow.position.z = 5.90
	glow.material_override = materials["nozzle_glow"]
	glow.visible = false
	nozzle.add_child(glow)

	var petal_count := 12
	for index in petal_count:
		var angle := TAU * float(index) / float(petal_count)
		var petal := MeshInstance3D.new()
		petal.name = "NozzlePetal"
		var petal_mesh := BoxMesh.new()
		petal_mesh.size = Vector3(0.035, 0.14, 0.43)
		petal.mesh = petal_mesh
		petal.material_override = materials["nozzle_petal"]
		petal.position = Vector3(cos(angle) * 0.475, sin(angle) * 0.475, 5.71)
		petal.rotation.z = angle
		nozzle.add_child(petal)


static func _create_intakes(root: Node3D, materials: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		var rings := []
		for section in [
			[-2.55, 0.88, 0.36, 0.315, -0.165, 4.0],
			[-1.50, 0.94, 0.40, 0.360, -0.140, 3.8],
			[0.20, 1.00, 0.46, 0.400, -0.080, 3.6],
			[1.40, 1.02, 0.48, 0.380, -0.020, 3.4],
		]:
			rings.append(_superellipse_ring(
				float(section[0]),
				side * float(section[1]),
				float(section[4]),
				float(section[2]),
				float(section[3]),
				float(section[5]),
				16
			))
		var intake_name := "IntakeRight" if side > 0.0 else "IntakeLeft"
		_add_mesh(root, intake_name, _build_loft(rings, true, true), materials["steel"])

		var mouth_points := _superellipse_ring(
			-2.575,
			side * 0.88,
			-0.165,
			0.36 * 0.80,
			0.315 * 0.80,
			4.0,
			16
		)
		var mouth_mesh := _build_cap_mesh(mouth_points, Vector3(0.0, 0.0, -1.0))
		var mouth_name := "IntakeMouthRight" if side > 0.0 else "IntakeMouthLeft"
		_add_mesh(root, mouth_name, mouth_mesh, materials["dark"])


static func _create_canopy(root: Node3D, materials: Dictionary) -> void:
	var tub := MeshInstance3D.new()
	tub.name = "CockpitTub"
	var tub_mesh := BoxMesh.new()
	tub_mesh.size = Vector3(0.50, 0.22, 1.35)
	tub.mesh = tub_mesh
	tub.position = Vector3(0.0, 0.36, -2.20)
	tub.material_override = materials["dark"]
	root.add_child(tub)

	var seat := MeshInstance3D.new()
	seat.name = "EjectionSeat"
	var seat_mesh := BoxMesh.new()
	seat_mesh.size = Vector3(0.26, 0.28, 0.14)
	seat.mesh = seat_mesh
	seat.position = Vector3(0.0, 0.55, -2.50)
	seat.rotation_degrees.x = -8.0
	seat.material_override = materials["panel_dark"]
	root.add_child(seat)

	var hud := MeshInstance3D.new()
	hud.name = "HudFrame"
	var hud_mesh := BoxMesh.new()
	hud_mesh.size = Vector3(0.20, 0.12, 0.03)
	hud.mesh = hud_mesh
	hud.position = Vector3(0.0, 0.59, -2.92)
	hud.rotation_degrees.x = -20.0
	hud.material_override = materials["panel_dark"]
	root.add_child(hud)

	var canopy_hinge := Node3D.new()
	canopy_hinge.name = "CanopyHinge"
	canopy_hinge.position = Vector3(0.0, 0.52, -1.38)
	root.add_child(canopy_hinge)

	var canopy := MeshInstance3D.new()
	canopy.name = "Canopy"
	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 1.0
	canopy_mesh.height = 2.0
	canopy_mesh.radial_segments = 32
	canopy_mesh.rings = 16
	canopy.mesh = canopy_mesh
	canopy.scale = Vector3(0.36, 0.35, 0.98)
	canopy.position = Vector3(0.0, -0.09, -0.87)
	canopy.material_override = materials["glass"]
	canopy_hinge.add_child(canopy)

	var sill := MeshInstance3D.new()
	sill.name = "CanopySill"
	var sill_mesh := BoxMesh.new()
	sill_mesh.size = Vector3(0.68, 0.05, 1.78)
	sill.mesh = sill_mesh
	sill.position = Vector3(0.0, 0.56, -2.25)
	sill.material_override = materials["panel_dark"]
	root.add_child(sill)


static func _wing_sample(rows: Array, span_abs: float) -> Dictionary:
	var prev: Dictionary = rows[0]
	if span_abs <= float(prev["span"]):
		return prev.duplicate()
	for row in rows:
		var cur: Dictionary = row
		var cs := float(cur["span"])
		if span_abs <= cs:
			var ps := float(prev["span"])
			var f := clampf((span_abs - ps) / maxf(cs - ps, 0.0001), 0.0, 1.0)
			return {
				"span": span_abs,
				"le": lerpf(float(prev["le"]), float(cur["le"]), f),
				"te": lerpf(float(prev["te"]), float(cur["te"]), f),
				"y": lerpf(float(prev["y"]), float(cur["y"]), f),
				"th": lerpf(float(prev["th"]), float(cur["th"]), f),
			}
		prev = cur
	return prev.duplicate()


static func _mesh_from_rows(rows: Array, side: float) -> ArrayMesh:
	var mirrored := []
	for row in rows:
		var r: Dictionary = row
		mirrored.append(_sec(
			float(r["span"]) * side,
			float(r["le"]),
			float(r["te"]),
			float(r["y"]),
			float(r["th"])
		))
	return _build_wing_mesh(mirrored)


static func _hinged_surface(parent: Node3D, surface_name: String, pivot_pos: Vector3, mesh: Mesh, material: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = surface_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	var skin := _add_mesh(pivot, "SurfaceSkin", mesh, material)
	skin.position = -pivot_pos
	return pivot


static func _control_rows(rows: Array, spans: Array, hinge_fraction: float, thickness_scale: float) -> Array:
	var out := []
	for span_value in spans:
		var s := float(span_value)
		var sample := _wing_sample(rows, s)
		var le := float(sample["le"])
		var te := float(sample["te"])
		var chord := te - le
		var hinge := le + chord * hinge_fraction
		out.append({
			"span": s,
			"le": hinge,
			"te": te,
			"y": float(sample["y"]),
			"th": maxf(float(sample["th"]) * thickness_scale, 0.02),
		})
	return out


static func _create_wings(root: Node3D, materials: Dictionary) -> void:
	var wing_sections := [
		_sec(0.80, -1.55, 3.55, 0.00, 0.24),
		_sec(1.65, -0.30, 3.68, -0.02, 0.19),
		_sec(2.85, 1.10, 3.82, -0.04, 0.13),
		_sec(3.80, 2.15, 3.88, -0.06, 0.075),
		_sec(4.30, 2.75, 3.80, -0.07, 0.035),
	]
	var main_rows := []
	for row in wing_sections:
		var r: Dictionary = row
		var chord := float(r["te"]) - float(r["le"])
		main_rows.append(_sec(float(r["span"]), float(r["le"]), float(r["te"]) - chord * 0.25, float(r["y"]), float(r["th"])))
	var flap_rows := _control_rows(wing_sections, [1.05, 1.95, 2.85], 0.76, 0.82)
	var aileron_rows := _control_rows(wing_sections, [2.85, 3.55, 4.30], 0.76, 0.82)
	for side in [-1.0, 1.0]:
		var wing_name := "WingRight" if side > 0.0 else "WingLeft"
		_add_mesh(root, wing_name, _mesh_from_rows(main_rows, side), materials["steel"])

		var flap_start := _wing_sample(wing_sections, 1.05)
		var flap_chord := float(flap_start["te"]) - float(flap_start["le"])
		var flap_pivot := Vector3(side * 1.05, float(flap_start["y"]), float(flap_start["te"]) - flap_chord * 0.24)
		var flap_name := "FlapRight" if side > 0.0 else "FlapLeft"
		_hinged_surface(root, flap_name, flap_pivot, _mesh_from_rows(flap_rows, side), materials["steel"])

		var ail_start := _wing_sample(wing_sections, 2.85)
		var ail_chord := float(ail_start["te"]) - float(ail_start["le"])
		var ail_pivot := Vector3(side * 2.85, float(ail_start["y"]), float(ail_start["te"]) - ail_chord * 0.24)
		var ail_name := "AileronRight" if side > 0.0 else "AileronLeft"
		_hinged_surface(root, ail_name, ail_pivot, _mesh_from_rows(aileron_rows, side), materials["steel"])


static func _create_tail_surfaces(root: Node3D, materials: Dictionary) -> void:
	var stabilator_sections := [
		_sec(0.72, 3.70, 5.42, -0.16, 0.11),
		_sec(1.70, 4.35, 5.58, -0.17, 0.075),
		_sec(2.62, 5.05, 5.60, -0.17, 0.040),
	]
	for side in [-1.0, 1.0]:
		var pivot_pos := Vector3(side * 0.72, -0.16, 4.56)
		var pivot := _hinged_surface(root, "TailplaneRight" if side > 0.0 else "TailplaneLeft", pivot_pos, _mesh_from_rows(stabilator_sections, side), materials["steel"])
		pivot.set_meta("is_tailplane", true)

	var fin_sections := [
		_sec(0.0, 2.35, 5.30, 0.0, 0.100),
		_sec(0.9, 3.35, 5.42, 0.0, 0.075),
		_sec(1.8, 4.35, 5.50, 0.0, 0.050),
		_sec(2.55, 4.95, 5.52, 0.0, 0.025),
	]
	var fin_main_rows := []
	for row in fin_sections:
		var r: Dictionary = row
		var chord := float(r["te"]) - float(r["le"])
		fin_main_rows.append(_sec(float(r["span"]), float(r["le"]), float(r["te"]) - chord * 0.20, float(r["y"]), float(r["th"])))
	var rudder_rows := _control_rows(fin_sections, [0.0, 0.9, 1.8, 2.55], 0.80, 0.86)
	for side in [-1.0, 1.0]:
		var fin := Node3D.new()
		fin.name = "VerticalFinRight" if side > 0.0 else "VerticalFinLeft"
		fin.position = Vector3(side * 0.86, 0.28, 0.0)
		fin.rotation_degrees.z = 90.0 - side * 22.0
		root.add_child(fin)
		_add_mesh(fin, "FinSkin", _build_wing_mesh(fin_main_rows), materials["steel"])
		_add_tail_number(fin, 0.082, Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
		_add_tail_number(fin, -0.082, Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, -1.0))
		var base := _wing_sample(fin_sections, 0.0)
		var base_chord := float(base["te"]) - float(base["le"])
		var hinge_z := float(base["le"]) + base_chord * 0.80
		var rudder_pivot := Vector3(0.0, 0.0, hinge_z)
		var rudder_name := "RudderRight" if side > 0.0 else "RudderLeft"
		_hinged_surface(fin, rudder_name, rudder_pivot, _build_wing_mesh(rudder_rows), materials["steel"])


static func _add_tail_number(fin: Node3D, surface_offset: float, z_axis: Vector3, x_axis: Vector3) -> void:
	var label := Label3D.new()
	label.name = "TailNumber"
	label.text = "704"
	label.font_size = 128
	label.pixel_size = 0.0027
	label.shaded = false
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	label.modulate = Color(0.12, 0.16, 0.20)
	label.outline_size = 0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var y_axis := Vector3(1.0, 0.0, 0.0)
	var basis := Basis(x_axis, y_axis, z_axis)
	var origin := Vector3(1.42, surface_offset, 4.60)
	label.transform = Transform3D(basis, origin)
	fin.add_child(label)


static func _create_wing_stores(root: Node3D, materials: Dictionary) -> void:
	var stores := [
		{"x": 1.85, "y": -0.56, "z": 0.56, "length": 2.15, "radius": 0.075, "wing_under": -0.203, "pylon_z": 0.88},
		{"x": 2.95, "y": -0.48, "z": 1.79, "length": 2.05, "radius": 0.075, "wing_under": -0.166, "pylon_z": 2.08},
		{"x": 4.12, "y": -0.30, "z": 2.96, "length": 1.75, "radius": 0.062, "wing_under": -0.116, "pylon_z": 3.16},
	]
	for side in [-1.0, 1.0]:
		for store in stores:
			var store_x: float = side * float(store["x"])
			var store_y: float = float(store["y"])
			var store_z: float = float(store["z"])
			var radius: float = float(store["radius"])
			var missile := _create_missile(
				float(store["length"]),
				radius,
				materials["missile_body"],
				materials["missile_dark"]
			)
			missile.position = Vector3(store_x, store_y, store_z)
			root.add_child(missile)

			var pylon_top: float = float(store["wing_under"]) + 0.06
			var pylon_bottom: float = store_y + radius - 0.015
			var pylon_height: float = maxf(pylon_top - pylon_bottom, 0.05)
			var pylon := MeshInstance3D.new()
			pylon.name = "MissilePylon"
			var pylon_mesh := BoxMesh.new()
			pylon_mesh.size = Vector3(0.085, pylon_height, 0.72)
			pylon.mesh = pylon_mesh
			pylon.position = Vector3(store_x, (pylon_top + pylon_bottom) * 0.5, float(store["pylon_z"]))
			pylon.material_override = materials["steel"]
			root.add_child(pylon)

			if float(store["x"]) > 4.0:
				var rail := MeshInstance3D.new()
				rail.name = "WingtipRail"
				var rail_mesh := BoxMesh.new()
				rail_mesh.size = Vector3(0.075, 0.05, 0.95)
				rail.mesh = rail_mesh
				rail.position = Vector3(store_x, float(store["wing_under"]) - 0.01, float(store["pylon_z"]))
				rail.material_override = materials["panel_dark"]
				root.add_child(rail)


static func _create_missile(
	length: float,
	radius: float,
	body_material: Material,
	dark_material: Material
) -> Node3D:
	var missile := Node3D.new()
	missile.name = "AirToAirMissile"

	var nose_length := length * 0.20
	var tail_length := length * 0.05
	var body_length := length - nose_length - tail_length

	var nose := MeshInstance3D.new()
	nose.name = "SeekerNose"
	var nose_mesh := CylinderMesh.new()
	nose_mesh.top_radius = 0.0
	nose_mesh.bottom_radius = radius
	nose_mesh.height = nose_length
	nose_mesh.radial_segments = 12
	nose_mesh.rings = 1
	nose.mesh = nose_mesh
	nose.rotation_degrees.x = -90.0
	nose.position.z = -length * 0.5 + nose_length * 0.5
	nose.material_override = dark_material
	missile.add_child(nose)

	var body := MeshInstance3D.new()
	body.name = "MissileBody"
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = radius
	body_mesh.bottom_radius = radius
	body_mesh.height = body_length
	body_mesh.radial_segments = 12
	body_mesh.rings = 2
	body.mesh = body_mesh
	body.rotation_degrees.x = 90.0
	body.position.z = -length * 0.5 + nose_length + body_length * 0.5
	body.material_override = body_material
	missile.add_child(body)

	var tail := MeshInstance3D.new()
	tail.name = "MotorNozzle"
	var tail_mesh := CylinderMesh.new()
	tail_mesh.top_radius = radius * 0.80
	tail_mesh.bottom_radius = radius * 0.96
	tail_mesh.height = tail_length
	tail_mesh.radial_segments = 12
	tail_mesh.rings = 1
	tail.mesh = tail_mesh
	tail.rotation_degrees.x = 90.0
	tail.position.z = length * 0.5 - tail_length * 0.5
	tail.material_override = dark_material
	missile.add_child(tail)

	_add_missile_fins(
		missile,
		radius,
		radius * 2.6,
		length * 0.20,
		length * 0.5 - tail_length - length * 0.10 - 0.02,
		dark_material
	)
	_add_missile_fins(
		missile,
		radius,
		radius * 1.55,
		length * 0.12,
		-length * 0.10,
		dark_material
	)
	return missile


static func _add_missile_fins(
	missile: Node3D,
	radius: float,
	fin_span: float,
	fin_length: float,
	fin_z: float,
	material: Material
) -> void:
	for index in 4:
		var angle := TAU * float(index) / 4.0
		var fin := MeshInstance3D.new()
		fin.name = "MissileFin"
		var fin_mesh := BoxMesh.new()
		fin_mesh.size = Vector3(fin_span, 0.016, fin_length)
		fin.mesh = fin_mesh
		fin.material_override = material
		var radial := radius + fin_span * 0.5 - 0.012
		fin.position = Vector3(cos(angle) * radial, sin(angle) * radial, fin_z)
		fin.rotation.z = angle
		missile.add_child(fin)


static func _create_details(root: Node3D, materials: Dictionary) -> void:
	var antenna := MeshInstance3D.new()
	antenna.name = "DorsalAntenna"
	var antenna_mesh := BoxMesh.new()
	antenna_mesh.size = Vector3(0.028, 0.20, 0.30)
	antenna.mesh = antenna_mesh
	antenna.position = Vector3(0.0, 0.685, -0.75)
	antenna.material_override = materials["panel_dark"]
	root.add_child(antenna)

	var aft_antenna := MeshInstance3D.new()
	aft_antenna.name = "AftAntenna"
	var aft_mesh := BoxMesh.new()
	aft_mesh.size = Vector3(0.026, 0.14, 0.22)
	aft_antenna.mesh = aft_mesh
	aft_antenna.position = Vector3(0.0, 0.665, 1.70)
	aft_antenna.material_override = materials["panel_dark"]
	root.add_child(aft_antenna)

	var probe := MeshInstance3D.new()
	probe.name = "NoseProbe"
	var probe_mesh := CylinderMesh.new()
	probe_mesh.top_radius = 0.008
	probe_mesh.bottom_radius = 0.016
	probe_mesh.height = 0.42
	probe_mesh.radial_segments = 6
	probe_mesh.rings = 1
	probe.mesh = probe_mesh
	probe.rotation_degrees.x = 90.0
	probe.position = Vector3(0.0, 0.06, -6.38)
	probe.material_override = materials["panel_dark"]
	root.add_child(probe)


static func _sec(span: float, le: float, te: float, y: float, thickness: float) -> Dictionary:
	return {"span": span, "le": le, "te": te, "y": y, "th": thickness}


static func _build_wing_mesh(sections: Array) -> ArrayMesh:
	var rings := []
	for section in sections:
		rings.append(_airfoil_ring(
			float(section["span"]),
			float(section["le"]),
			float(section["te"]),
			float(section["y"]),
			float(section["th"])
		))
	return _build_loft(rings, true, true)


static func _airfoil_ring(
	span_x: float,
	le_z: float,
	te_z: float,
	y_center: float,
	half_thickness: float
) -> PackedVector3Array:
	var fractions := [0.04, 0.11, 0.22, 0.36, 0.52, 0.68, 0.83, 0.95]
	var ring := PackedVector3Array()
	ring.append(Vector3(span_x, y_center, le_z))
	for fraction in fractions:
		var f: float = fraction
		var z: float = le_z + (te_z - le_z) * f
		ring.append(Vector3(span_x, y_center + half_thickness * _airfoil_factor(f), z))
	ring.append(Vector3(span_x, y_center, te_z))
	for index in range(fractions.size() - 1, -1, -1):
		var f: float = fractions[index]
		var z: float = le_z + (te_z - le_z) * f
		ring.append(Vector3(span_x, y_center - half_thickness * _airfoil_factor(f), z))
	return ring


static func _airfoil_factor(fraction: float) -> float:
	return sqrt(fraction) * (1.0 - fraction) / 0.3849


static func _superellipse_ring(
	z: float,
	center_x: float,
	center_y: float,
	half_width: float,
	half_height: float,
	exponent: float,
	count: int
) -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in count:
		var angle := TAU * float(index) / float(count)
		var cx := cos(angle)
		var sy := sin(angle)
		var px := (1.0 if cx >= 0.0 else -1.0) * pow(absf(cx), 2.0 / exponent)
		var py := (1.0 if sy >= 0.0 else -1.0) * pow(absf(sy), 2.0 / exponent)
		points.append(Vector3(center_x + px * half_width, center_y + py * half_height, z))
	return points


static func _build_loft(rings: Array, cap_start: bool = true, cap_end: bool = true) -> ArrayMesh:
	var ring_count := rings.size()
	var first_ring: PackedVector3Array = rings[0]
	var point_count := first_ring.size()

	var centers: Array[Vector3] = []
	for ring in rings:
		var center := Vector3.ZERO
		var typed_ring: PackedVector3Array = ring
		for point in typed_ring:
			center += point
		centers.append(center / float(point_count))

	var normals: Array[PackedVector3Array] = []
	for ring_index in ring_count:
		var ring: PackedVector3Array = rings[ring_index]
		var previous_ring: PackedVector3Array = rings[max(ring_index - 1, 0)]
		var next_ring: PackedVector3Array = rings[min(ring_index + 1, ring_count - 1)]
		var ring_normals := PackedVector3Array()
		for point_index in point_count:
			var point: Vector3 = ring[point_index]
			var tangent_ring: Vector3 = ring[(point_index + 1) % point_count] - ring[(point_index - 1 + point_count) % point_count]
			var tangent_axis: Vector3 = next_ring[point_index] - previous_ring[point_index]
			var normal := tangent_ring.cross(tangent_axis)
			if normal.length_squared() < 0.0000001:
				normal = point - centers[ring_index]
			if normal.dot(point - centers[ring_index]) < 0.0:
				normal = -normal
			ring_normals.append(normal.normalized())
		normals.append(ring_normals)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring_index in ring_count - 1:
		var lower: PackedVector3Array = rings[ring_index]
		var upper: PackedVector3Array = rings[ring_index + 1]
		for point_index in point_count:
			var next_index := (point_index + 1) % point_count
			var a: Vector3 = lower[point_index]
			var b: Vector3 = lower[next_index]
			var c: Vector3 = upper[point_index]
			var d: Vector3 = upper[next_index]
			_add_smooth_triangle(st, a, b, c, normals[ring_index][point_index], normals[ring_index][next_index], normals[ring_index + 1][point_index])
			_add_smooth_triangle(st, b, d, c, normals[ring_index][next_index], normals[ring_index + 1][next_index], normals[ring_index + 1][point_index])
	if cap_start:
		var start_normal := (centers[0] - centers[1]).normalized()
		var start_ring: PackedVector3Array = rings[0]
		_add_cap(st, start_ring, centers[0], start_normal)
	if cap_end:
		var end_normal := (centers[ring_count - 1] - centers[ring_count - 2]).normalized()
		var end_ring: PackedVector3Array = rings[ring_count - 1]
		_add_cap(st, end_ring, centers[ring_count - 1], end_normal)
	return st.commit()


static func _build_cap_mesh(ring: PackedVector3Array, normal: Vector3) -> ArrayMesh:
	var center := Vector3.ZERO
	for point in ring:
		center += point
	center /= float(ring.size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cap(st, ring, center, normal)
	return st.commit()


static func _add_cap(st: SurfaceTool, ring: PackedVector3Array, center: Vector3, normal: Vector3) -> void:
	var count := ring.size()
	for index in count:
		_add_flat_triangle(st, center, ring[index], ring[(index + 1) % count], normal)


static func _add_smooth_triangle(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	n0: Vector3,
	n1: Vector3,
	n2: Vector3
) -> void:
	var face_normal := (p2 - p0).cross(p1 - p0)
	if face_normal.dot(n0 + n1 + n2) < 0.0:
		var swap_point := p1
		p1 = p2
		p2 = swap_point
		var swap_normal := n1
		n1 = n2
		n2 = swap_normal
	st.set_normal(n0)
	st.add_vertex(p0)
	st.set_normal(n1)
	st.add_vertex(p1)
	st.set_normal(n2)
	st.add_vertex(p2)


static func _add_flat_triangle(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	normal: Vector3
) -> void:
	var face_normal := (p2 - p0).cross(p1 - p0)
	if face_normal.dot(normal) < 0.0:
		var swap_point := p1
		p1 = p2
		p2 = swap_point
	st.set_normal(normal)
	st.add_vertex(p0)
	st.set_normal(normal)
	st.add_vertex(p1)
	st.set_normal(normal)
	st.add_vertex(p2)


static func _add_mesh(
	parent: Node3D,
	mesh_name: String,
	mesh: Mesh,
	material: Material
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = mesh_name
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


static func _make_camo_texture() -> ImageTexture:
	var size := 256
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	var light := Color(0.47, 0.51, 0.55)
	var mid := Color(0.33, 0.38, 0.44)
	var dark := Color(0.22, 0.27, 0.34)
	for y in size:
		for x in size:
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var noise_value := (
				0.55 * _periodic_noise(u, v, 3, 101)
				+ 0.30 * _periodic_noise(u, v, 7, 211)
				+ 0.15 * _periodic_noise(u, v, 15, 307)
			)
			var color := light.lerp(mid, smoothstep(0.44, 0.52, noise_value))
			color = color.lerp(dark, smoothstep(0.55, 0.63, noise_value))
			if (x % 64) < 2 or (y % 64) < 2:
				color = color.darkened(0.10)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _periodic_noise(u: float, v: float, frequency: int, seed_value: int) -> float:
	var x := u * float(frequency)
	var y := v * float(frequency)
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var tx := x - float(x0)
	var ty := y - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var xa := posmod(x0, frequency)
	var xb := posmod(x0 + 1, frequency)
	var ya := posmod(y0, frequency)
	var yb := posmod(y0 + 1, frequency)
	var n00 := _hash2(xa, ya, seed_value)
	var n10 := _hash2(xb, ya, seed_value)
	var n01 := _hash2(xa, yb, seed_value)
	var n11 := _hash2(xb, yb, seed_value)
	return lerp(lerp(n00, n10, tx), lerp(n01, n11, tx), ty)


static func _hash2(ix: int, iy: int, seed_value: int) -> float:
	var h: int = ix * 374761393 + iy * 668265263 + seed_value * 1442695041
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0
