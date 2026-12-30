extends Node3D

const JetModel := preload("res://jet_model.gd")
const CockpitModel := preload("res://cockpit_model.gd")
const WorldMap := preload("res://world_map.gd")
const MinimapScript := preload("res://minimap.gd")
const AtmosphereScript := preload("res://atmosphere.gd")

const AIRSPEED_MIN := 80.0
const AIRSPEED_MAX := 420.0
const CARRIER_DECK_TOP := 8.0
const CAMERA_NAMES := ["CHASE", "COCKPIT", "ORBIT", "FREE"]
const POINT_ROLL_STEP := PI * 0.5
const POINT_ROLL_SPEED := 10.0
const GRAVITY_TRADE := 75.0
const AIRSPEED_FLOOR := 40.0
const AIRSPEED_CEILING := 520.0
const OVERSPEED_DRAG := 14.0
const COORDINATED_TURN_G := 150.0
const COORDINATED_TURN_MAX := 1.4

var world
var minimap
var jet: Node3D
var jet_model: Node3D
var cockpit_interior: Node3D
var carrier: Node3D
var landing_gear: Node3D
var chase_camera: Camera3D
var cockpit_camera: Camera3D
var orbit_camera: Camera3D
var free_camera: Camera3D
var world_environment: WorldEnvironment
var atmosphere: Node3D
var afterburners: Array[Node3D] = []
var nozzle_glows: Array[Node3D] = []
var surface_nodes: Dictionary = {}
var exterior_cockpit_nodes: Array[Node3D] = []
var crash_particles: GPUParticles3D
var snow_wash_particles: GPUParticles3D
var snow_wash_material: ParticleProcessMaterial
var crash_light: OmniLight3D
var crash_core: MeshInstance3D
var crash_tween: Tween
var glide_path: MeshInstance3D
var engine_audio: AudioStreamPlayer
var wind_audio: AudioStreamPlayer
var rumble_audio: AudioStreamPlayer

var camera_mode := 0
var throttle := 0.0
var airspeed := 0.0
var vertical_speed := 0.0
var aircraft_state := "parked"
var gear_down := true
var landing_mode := false
var crash_reason := "IMPACT"
var hud_speed: Label
var hud_altitude: Label
var hud_throttle: Label
var hud_camera: Label
var hud_status: Label
var hud_carrier: Label
var hud_sector: Label
var hud_progress: Label
var hud_objective: Label
var hud_toast: Label
var hud_help: Label
var hud_crash: Label
var chase_position := Vector3.ZERO
var chase_target := Vector3.ZERO
var orbit_yaw := 0.0
var orbit_pitch := 0.28
var orbit_distance := 48.0
var free_yaw := 0.0
var free_pitch := 0.0
var toast_timer := 0.0
var surface_angles := {"aileron": 0.0, "flap": 0.0, "elevator": 0.0, "rudder": 0.0, "canopy": 0.0}
var point_roll_current := 0.0
var point_roll_target := 0.0


func _ready() -> void:
	_setup_input()
	_create_lighting()
	_create_sky()
	world = WorldMap.new()
	world.name = "World"
	add_child(world)
	world.build()
	carrier = get_node("Carrier") as Node3D
	carrier.position = WorldMap.CARRIER_POSITION
	_create_jet()
	_create_landing_gear()
	_create_crash_effect()
	_create_snow_wash_effect()
	_create_landing_guide()
	_create_atmosphere()
	_create_cameras()
	_create_hud()
	_create_audio()
	_create_auto_capture()
	_restart_flight()


func _create_auto_capture() -> void:
	var timer := get_tree().create_timer(1.5)
	timer.timeout.connect(_capture_stage)


func _setup_input() -> void:
	_add_key_action("pitch_up", KEY_W)
	_add_key_action("pitch_down", KEY_S)
	_add_key_action("roll_left", KEY_A)
	_add_key_action("roll_right", KEY_D)
	_add_key_action("yaw_left", KEY_Q)
	_add_key_action("yaw_right", KEY_E)
	_add_key_action("throttle_up", KEY_SHIFT)
	_add_key_action("throttle_down", KEY_Z)
	_add_key_action("toggle_camera", KEY_C)
	_add_key_action("capture_stage", KEY_F12)
	_add_key_action("catapult_launch", KEY_SPACE)
	_add_key_action("deck_takeoff", KEY_T)
	_add_key_action("toggle_gear", KEY_G)
	_add_key_action("landing_mode", KEY_L)
	_add_key_action("restart_flight", KEY_R)
	_add_key_action("jump_1", KEY_1)
	_add_key_action("jump_2", KEY_2)
	_add_key_action("jump_3", KEY_3)
	_add_key_action("jump_4", KEY_4)
	_add_key_action("jump_5", KEY_5)
	_add_key_action("jump_6", KEY_6)
	_add_key_action("jump_7", KEY_7)
	_add_key_action("jump_8", KEY_8)
	_add_key_action("jump_9", KEY_9)
	_add_key_action("jump_10", KEY_0)


func _add_key_action(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	if not InputMap.action_has_event(action_name, event):
		InputMap.action_add_event(action_name, event)


func _create_lighting() -> void:
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color(0.44, 0.58, 0.76)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.glow_enabled = false
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.07
	environment.adjustment_saturation = 1.06
	environment.fog_enabled = true
	environment.fog_light_color = AtmosphereScript.HAZE_COLOR
	environment.fog_sun_scatter = 0.30
	environment.fog_density = AtmosphereScript.HAZE_DENSITY
	environment.fog_aerial_perspective = 0.0
	environment.fog_sky_affect = 0.0

	world_environment = WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	# One low sun: long soft shadows, a warm glitter path on the sea and lit cloud tops.
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.position = AtmosphereScript.SUN_DIRECTION * AtmosphereScript.SUN_SCALE
	sun.light_energy = AtmosphereScript.SUN_ENERGY
	sun.light_color = AtmosphereScript.SUN_COLOR
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.light_angular_distance = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.18
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 420.0
	add_child(sun)
	sun.look_at(Vector3.ZERO, Vector3.UP)


func _create_sky() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type sky;

uniform vec3 sun_direction = vec3(-0.657, 0.270, -0.704);
uniform vec3 sun_color : source_color = vec3(1.0, 0.89, 0.74);
uniform vec3 sky_top : source_color = vec3(0.04, 0.145, 0.36);
uniform vec3 sky_mid : source_color = vec3(0.15, 0.34, 0.63);
uniform vec3 sky_horizon : source_color = vec3(0.57, 0.715, 0.86);
uniform vec3 ground_horizon : source_color = vec3(0.42, 0.55, 0.69);
uniform vec3 ground_bottom : source_color = vec3(0.05, 0.10, 0.15);

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sdir = normalize(sun_direction);
	float y = dir.y;
	vec3 col;
	if (y >= 0.0) {
		col = mix(sky_horizon, sky_mid, smoothstep(0.0, 0.24, y));
		col = mix(col, sky_top, smoothstep(0.16, 0.82, y));
		float sd = max(dot(dir, sdir), 0.0);
		col += sun_color * (pow(sd, 42.0) * 0.22 + pow(sd, 320.0) * 0.75);
		vec2 dh = normalize(dir.xz + vec2(0.00001, 0.0));
		vec2 sh = normalize(sdir.xz);
		float az = max(dot(dh, sh), 0.0);
		col += sun_color * pow(az, 5.0) * pow(1.0 - clamp(y, 0.0, 1.0), 9.0) * 0.32;
		float ang = acos(clamp(dot(dir, sdir), -1.0, 1.0));
		float disc = 1.0 - smoothstep(0.0072, 0.0098, ang);
		col += sun_color * disc * 24.0;
	} else {
		col = mix(ground_horizon, ground_bottom, smoothstep(0.0, 0.35, -y));
		float sd = max(dot(dir, sdir), 0.0);
		col += sun_color * pow(sd, 24.0) * 0.08;
	}
	COLOR = col;
}
"""
	var sky_material := ShaderMaterial.new()
	sky_material.shader = shader
	sky_material.set_shader_parameter("sun_direction", AtmosphereScript.SUN_DIRECTION.normalized())
	sky_material.set_shader_parameter("sun_color", AtmosphereScript.SUN_COLOR)
	sky_material.set_shader_parameter("sky_top", AtmosphereScript.SKY_TOP)
	sky_material.set_shader_parameter("sky_mid", AtmosphereScript.SKY_MID)
	sky_material.set_shader_parameter("sky_horizon", AtmosphereScript.SKY_HORIZON)
	sky_material.set_shader_parameter("ground_horizon", AtmosphereScript.GROUND_HORIZON)
	sky_material.set_shader_parameter("ground_bottom", AtmosphereScript.GROUND_BOTTOM)

	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.sky_material = sky_material
	world_environment.environment.background_mode = Environment.BG_SKY
	world_environment.environment.sky = sky


func _create_jet() -> void:
	jet = Node3D.new()
	jet.name = "FighterJet"
	add_child(jet)

	jet_model = JetModel.build()
	jet_model.name = "TwinEngineFighterModel"
	jet.add_child(jet_model)

	cockpit_interior = CockpitModel.build()
	cockpit_interior.visible = false
	jet.add_child(cockpit_interior)

	for node_name in ["Fuselage", "AftSpine", "Canopy", "CanopyHinge", "CanopySill", "CockpitTub", "EjectionSeat", "HudFrame"]:
		var found := jet_model.find_child(node_name, true, false) as Node3D
		if found != null:
			exterior_cockpit_nodes.append(found)
	for node_name in ["AileronLeft", "AileronRight", "FlapLeft", "FlapRight", "TailplaneLeft", "TailplaneRight", "RudderLeft", "RudderRight", "CanopyHinge"]:
		var pivot := jet_model.find_child(node_name, true, false) as Node3D
		if pivot != null:
			surface_nodes[node_name] = pivot
	for glow in jet_model.find_children("NozzleGlow", "MeshInstance3D", true, false):
		nozzle_glows.append(glow)

	var nozzle_left := Vector3(-JetModel.NOZZLE_X, JetModel.NOZZLE_Y, JetModel.NOZZLE_Z)
	var nozzle_right := Vector3(JetModel.NOZZLE_X, JetModel.NOZZLE_Y, JetModel.NOZZLE_Z)
	_add_engine_glow(nozzle_left)
	_add_engine_glow(nozzle_right)
	_add_engine_light(nozzle_left)
	_add_engine_light(nozzle_right)


func _add_engine_glow(position: Vector3) -> void:
	var flame := Node3D.new()
	flame.name = "Afterburner"
	flame.position = position
	flame.visible = false
	var outer := _make_flame_mesh(Color(1.0, 0.34, 0.035), Color(1.0, 0.16, 0.015), 0.56, 0.24)
	outer.name = "OuterFlame"
	flame.add_child(outer)
	var core := _make_flame_mesh(Color(0.18, 0.64, 1.0), Color(0.08, 0.35, 1.0), 0.30, 0.22)
	core.name = "BlueCore"
	flame.add_child(core)
	jet.add_child(flame)
	afterburners.append(flame)


func _make_flame_mesh(color: Color, emission: Color, base_radius: float, tip_radius: float) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = tip_radius
	flame_mesh.bottom_radius = base_radius
	flame_mesh.height = 1.0
	mesh_instance.mesh = flame_mesh
	mesh_instance.rotation_degrees.x = 90.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = emission
	material.emission_energy_multiplier = 5.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_instance.material_override = material
	return mesh_instance


func _add_engine_light(position: Vector3) -> void:
	var light := OmniLight3D.new()
	light.name = "AfterburnerLight"
	light.position = position
	light.visible = false
	light.light_color = Color(1.0, 0.42, 0.12)
	light.light_energy = 8.0
	light.omni_range = 18.0
	jet.add_child(light)


func _create_landing_gear() -> void:
	landing_gear = Node3D.new()
	landing_gear.name = "LandingGear"
	landing_gear.scale = Vector3.ONE * JetModel.MODEL_SCALE
	jet.add_child(landing_gear)
	var wheel_material := StandardMaterial3D.new()
	wheel_material.albedo_color = Color(0.045, 0.055, 0.065)
	wheel_material.metallic = 0.18
	wheel_material.roughness = 0.76
	var hub_material := StandardMaterial3D.new()
	hub_material.albedo_color = Color(0.46, 0.50, 0.53)
	hub_material.metallic = 0.72
	hub_material.roughness = 0.34
	var strut_material := StandardMaterial3D.new()
	strut_material.albedo_color = Color(0.60, 0.64, 0.67)
	strut_material.metallic = 0.68
	strut_material.roughness = 0.36

	for gear in [
		{"position": Vector3(-1.35, -0.70, 1.15), "radius": 0.30, "hub": 0.13, "length": 0.42, "wheel_width": 0.20},
		{"position": Vector3(1.35, -0.70, 1.15), "radius": 0.30, "hub": 0.13, "length": 0.42, "wheel_width": 0.20},
		{"position": Vector3(0.0, -0.76, -3.20), "radius": 0.24, "hub": 0.10, "length": 0.38, "wheel_width": 0.16},
	]:
		var wheel_position: Vector3 = gear["position"]
		var wheel_radius: float = gear["radius"]
		var wheel := MeshInstance3D.new()
		wheel.name = "GearWheel"
		var wheel_mesh := CylinderMesh.new()
		wheel_mesh.top_radius = wheel_radius
		wheel_mesh.bottom_radius = wheel_radius
		wheel_mesh.height = float(gear["wheel_width"])
		wheel_mesh.radial_segments = 20
		wheel.mesh = wheel_mesh
		wheel.rotation_degrees.z = 90.0
		wheel.position = wheel_position
		wheel.material_override = wheel_material
		landing_gear.add_child(wheel)

		var hub := MeshInstance3D.new()
		hub.name = "GearHub"
		var hub_mesh := CylinderMesh.new()
		hub_mesh.top_radius = float(gear["hub"])
		hub_mesh.bottom_radius = float(gear["hub"])
		hub_mesh.height = float(gear["wheel_width"]) + 0.02
		hub_mesh.radial_segments = 16
		hub.mesh = hub_mesh
		hub.rotation_degrees.z = 90.0
		hub.position = wheel_position
		hub.material_override = hub_material
		landing_gear.add_child(hub)

		var strut := MeshInstance3D.new()
		strut.name = "GearStrut"
		var strut_mesh := CylinderMesh.new()
		strut_mesh.top_radius = 0.055
		strut_mesh.bottom_radius = 0.055
		strut_mesh.height = float(gear["length"])
		strut_mesh.radial_segments = 10
		strut.mesh = strut_mesh
		strut.position = wheel_position + Vector3(0.0, float(gear["length"]) * 0.5 - 0.02, 0.0)
		strut.material_override = strut_material
		landing_gear.add_child(strut)

	for door in [
		{"name": "GearDoorLeft", "size": Vector3(0.62, 0.055, 1.02), "pos": Vector3(-1.37, -0.63, 1.96), "rot": Vector3(-24.0, 0.0, 0.0)},
		{"name": "GearDoorRight", "size": Vector3(0.62, 0.055, 1.02), "pos": Vector3(1.37, -0.63, 1.96), "rot": Vector3(-24.0, 0.0, 0.0)},
		{"name": "NoseGearDoorLeft", "size": Vector3(0.34, 0.05, 0.82), "pos": Vector3(-0.29, -0.72, -2.46), "rot": Vector3(0.0, 0.0, 22.0)},
		{"name": "NoseGearDoorRight", "size": Vector3(0.34, 0.05, 0.82), "pos": Vector3(0.29, -0.72, -2.46), "rot": Vector3(0.0, 0.0, -22.0)},
	]:
		var door_mesh := MeshInstance3D.new()
		door_mesh.name = String(door["name"])
		var box := BoxMesh.new()
		box.size = door["size"]
		door_mesh.mesh = box
		door_mesh.position = door["pos"]
		door_mesh.rotation_degrees = door["rot"]
		door_mesh.material_override = strut_material
		landing_gear.add_child(door_mesh)


func _create_crash_effect() -> void:
	crash_particles = GPUParticles3D.new()
	crash_particles.name = "WaterCrashParticles"
	crash_particles.amount = 72
	crash_particles.lifetime = 1.4
	crash_particles.one_shot = true
	crash_particles.explosiveness = 1.0
	crash_particles.emitting = false
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.18
	particle_mesh.height = 0.36
	crash_particles.draw_pass_1 = particle_mesh
	var particle_material := ParticleProcessMaterial.new()
	particle_material.direction = Vector3.UP
	particle_material.spread = 180.0
	particle_material.initial_velocity_min = 8.0
	particle_material.initial_velocity_max = 28.0
	particle_material.gravity = Vector3(0.0, -7.0, 0.0)
	particle_material.scale_min = 0.5
	particle_material.scale_max = 1.5
	particle_material.color = Color(1.0, 0.30, 0.035)
	crash_particles.process_material = particle_material
	add_child(crash_particles)

	crash_core = MeshInstance3D.new()
	crash_core.name = "CrashFlash"
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 1.0
	core_mesh.height = 2.0
	crash_core.mesh = core_mesh
	var core_material := StandardMaterial3D.new()
	core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_material.albedo_color = Color(1.0, 0.36, 0.055, 0.82)
	core_material.emission_enabled = true
	core_material.emission = Color(1.0, 0.20, 0.025)
	core_material.emission_energy_multiplier = 2.0
	crash_core.material_override = core_material
	crash_core.visible = false
	add_child(crash_core)

	crash_light = OmniLight3D.new()
	crash_light.name = "CrashFlashLight"
	crash_light.light_color = Color(1.0, 0.30, 0.06)
	crash_light.light_energy = 16.0
	crash_light.omni_range = 24.0
	crash_light.visible = false
	add_child(crash_light)


func _create_snow_wash_effect() -> void:
	snow_wash_particles = GPUParticles3D.new()
	snow_wash_particles.name = "SnowJetWash"
	snow_wash_particles.amount = 180
	snow_wash_particles.lifetime = 1.15
	snow_wash_particles.local_coords = false
	snow_wash_particles.emitting = false
	snow_wash_particles.visibility_aabb = AABB(Vector3(-140.0, -40.0, -140.0), Vector3(280.0, 120.0, 280.0))
	var puff := QuadMesh.new()
	puff.size = Vector2(2.2, 2.2)
	var puff_material := StandardMaterial3D.new()
	puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	puff_material.billboard_keep_scale = true
	puff_material.albedo_texture = _create_cloud_texture()
	puff_material.albedo_color = Color(0.93, 0.96, 1.0, 0.92)
	puff_material.vertex_color_use_as_albedo = true
	puff.material = puff_material
	snow_wash_particles.draw_pass_1 = puff
	snow_wash_material = ParticleProcessMaterial.new()
	snow_wash_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	snow_wash_material.emission_box_extents = Vector3(8.0, 0.35, 16.0)
	snow_wash_material.direction = Vector3(0.0, 0.62, 0.78)
	snow_wash_material.spread = 34.0
	snow_wash_material.initial_velocity_min = 18.0
	snow_wash_material.initial_velocity_max = 46.0
	snow_wash_material.gravity = Vector3(0.0, -3.5, 0.0)
	snow_wash_material.damping_min = 4.0
	snow_wash_material.damping_max = 9.0
	snow_wash_material.scale_min = 1.0
	snow_wash_material.scale_max = 2.6
	snow_wash_material.angle_min = -180.0
	snow_wash_material.angle_max = 180.0
	snow_wash_material.color = Color(0.94, 0.97, 1.0, 0.92)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	ramp.add_point(0.12, Color(1.0, 1.0, 1.0, 0.92))
	ramp.add_point(0.55, Color(1.0, 1.0, 1.0, 0.6))
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	snow_wash_material.color_ramp = ramp_texture
	snow_wash_particles.process_material = snow_wash_material
	add_child(snow_wash_particles)


func _update_snow_wash() -> void:
	if snow_wash_particles == null:
		return
	var wash := 0.0
	var ground := 0.0
	if aircraft_state == "airborne" and camera_mode != 3:
		ground = world.get_height(jet.position.x, jet.position.z)
		var agl: float = jet.position.y - ground
		if agl > 2.0 and agl < 32.0 and jet.position.z >= -34050.0:
			var snow: float = world.snow_at(jet.position.x, jet.position.z)
			var speed_factor := clampf(airspeed / 150.0, 0.0, 1.0)
			var altitude_factor := clampf(1.0 - (agl - 2.0) / 30.0, 0.0, 1.0)
			wash = altitude_factor * snow * speed_factor * (0.45 + throttle * 0.55)
	if wash > 0.04:
		var forward: Vector3 = -jet.global_transform.basis.z
		var heading := Vector3(forward.x, 0.0, forward.z)
		if heading.length_squared() < 0.001:
			heading = Vector3(0.0, 0.0, -1.0)
		heading = heading.normalized()
		snow_wash_particles.global_position = Vector3(jet.position.x, ground + 0.35, jet.position.z) - heading * 6.0
		snow_wash_particles.rotation.y = atan2(-heading.x, -heading.z)
		snow_wash_particles.amount_ratio = clampf(0.2 + wash * 0.9, 0.15, 1.0)
		snow_wash_material.emission_box_extents = Vector3(6.0 + wash * 8.0, 0.35, 11.0 + wash * 16.0)
		snow_wash_material.initial_velocity_min = 12.0 + wash * 26.0
		snow_wash_material.initial_velocity_max = 28.0 + wash * 62.0
		snow_wash_material.scale_max = 1.6 + wash * 2.6
		snow_wash_particles.emitting = true
	else:
		snow_wash_particles.emitting = false


func _create_landing_guide() -> void:
	glide_path = MeshInstance3D.new()
	glide_path.name = "CarrierGlidePath"
	var path_mesh := ImmediateMesh.new()
	path_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for side in [-1.0, 1.0]:
		path_mesh.surface_add_vertex(Vector3(side * 56.0, CARRIER_DECK_TOP + 58.0, -420.0))
		path_mesh.surface_add_vertex(Vector3(side * 12.0, CARRIER_DECK_TOP + 2.5, -62.0))
	for segment in 7:
		var start_z := -385.0 + segment * 46.0
		var end_z := start_z + 20.0
		var start_y := CARRIER_DECK_TOP + 52.0 - segment * 7.0
		var end_y := start_y - 3.1
		path_mesh.surface_add_vertex(Vector3(0.0, start_y, start_z))
		path_mesh.surface_add_vertex(Vector3(0.0, end_y, end_z))
	path_mesh.surface_end()
	glide_path.mesh = path_mesh
	var path_material := StandardMaterial3D.new()
	path_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	path_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	path_material.albedo_color = Color(0.28, 1.0, 0.56, 0.82)
	path_material.no_depth_test = true
	path_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	glide_path.material_override = path_material
	glide_path.visible = false
	carrier.add_child(glide_path)


func _create_atmosphere() -> void:
	atmosphere = AtmosphereScript.new()
	atmosphere.name = "Atmosphere"
	add_child(atmosphere)
	atmosphere.setup(self)


func _create_cloud_texture() -> ImageTexture:
	var size: int = 128
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	for y in size:
		for x in size:
			var alpha: float = 0.0
			for puff in 5:
				var cx: float = [0.27, 0.42, 0.58, 0.72, 0.50][puff]
				var cy: float = [0.50, 0.42, 0.48, 0.55, 0.62][puff]
				var dx: float = (float(x) / float(size) - cx) / 0.16
				var dy: float = (float(y) / float(size) - cy) / 0.22
				var d: float = dx * dx + dy * dy
				alpha = max(alpha, exp(-d * 1.7))
			alpha = smoothstep(0.06, 0.72, alpha)
			alpha *= 0.88
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


func _create_cameras() -> void:
	chase_camera = Camera3D.new()
	chase_camera.name = "ChaseCamera"
	chase_camera.current = true
	chase_camera.fov = 55.0
	chase_camera.near = 0.1
	chase_camera.far = 50000.0
	add_child(chase_camera)

	cockpit_camera = Camera3D.new()
	cockpit_camera.name = "CockpitCamera"
	cockpit_camera.position = Vector3(0.0, 0.86, -2.22)
	cockpit_camera.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	cockpit_camera.fov = 75.0
	cockpit_camera.near = 0.03
	cockpit_camera.far = 50000.0
	jet.add_child(cockpit_camera)

	orbit_camera = Camera3D.new()
	orbit_camera.name = "OrbitCamera"
	orbit_camera.fov = 58.0
	orbit_camera.near = 0.1
	orbit_camera.far = 50000.0
	add_child(orbit_camera)

	free_camera = Camera3D.new()
	free_camera.name = "FreeCamera"
	free_camera.fov = 62.0
	free_camera.near = 0.1
	free_camera.far = 50000.0
	add_child(free_camera)


func _create_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HudLayer"
	add_child(layer)
	hud_speed = _make_label(layer, "SPD --- KT", 24, 24)
	hud_speed.add_theme_font_size_override("font_size", 20)
	hud_altitude = _make_label(layer, "ALT --- M", 24, 52)
	hud_altitude.add_theme_font_size_override("font_size", 20)
	hud_throttle = _make_label(layer, "THR 0%", 24, 80)
	hud_throttle.add_theme_font_size_override("font_size", 20)
	hud_camera = _make_label(layer, "CHASE  C CAMERA", 24, 108)
	hud_camera.add_theme_font_size_override("font_size", 18)
	hud_status = _make_label(layer, "PARKED | GEAR DOWN | LAND MODE OFF", 24, 136)
	hud_status.add_theme_font_size_override("font_size", 15)
	hud_sector = _make_label(layer, "#01 / 10  SNOWY MOUNTAIN AIRFIELD", 836, 626)
	hud_sector.add_theme_font_size_override("font_size", 17)
	hud_sector.size = Vector2(420, 24)
	hud_sector.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_progress = _make_label(layer, "CHECKPOINTS 0 / 10", 836, 650)
	hud_progress.add_theme_font_size_override("font_size", 12)
	hud_progress.add_theme_color_override("font_color", Color(0.72, 0.88, 0.98))
	hud_progress.size = Vector2(420, 18)
	hud_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_objective = _make_label(layer, "", 836, 667)
	hud_objective.add_theme_font_size_override("font_size", 12)
	hud_objective.add_theme_color_override("font_color", Color(0.90, 0.82, 0.56))
	hud_objective.size = Vector2(420, 18)
	hud_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_toast = _make_label(layer, "", 0, 146)
	hud_toast.add_theme_font_size_override("font_size", 24)
	hud_toast.add_theme_color_override("font_color", Color(1.0, 0.90, 0.58))
	hud_toast.size = Vector2(1280, 72)
	hud_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_toast.visible = false
	hud_help = _make_label(layer, "SPACE CATAPULT  T TAKEOFF ROLL  G GEAR  L LAND MODE  R RESTART\nW/S PITCH  A/D POINT ROLL (90 DEG STEPS)  Q/E RUDDER  SHIFT/Z THROTTLE  C CAMERA  F12 SCREENSHOT\n1-9 / 0 FAST JUMP TO SECTOR  |  ORBIT/FREE CAMERA: DRAG MOUSE, WHEEL ZOOM, WASD+Q/E MOVE, SHIFT BOOST", 24, 648)
	hud_help.add_theme_font_size_override("font_size", 13)
	hud_carrier = _make_label(layer, "CARRIER ^ 0 M", 932, 24)
	hud_carrier.add_theme_font_size_override("font_size", 18)
	hud_crash = _make_label(layer, "CRASHED - press R to restart", 370, 320)
	hud_crash.add_theme_font_size_override("font_size", 34)
	hud_crash.add_theme_color_override("font_color", Color(1.0, 0.31, 0.18))
	hud_crash.visible = false

	minimap = MinimapScript.new()
	minimap.name = "Minimap"
	minimap.world = world
	minimap.carrier = carrier
	minimap.jet = jet
	minimap.position = Vector2(1024, 56)
	minimap.size = Vector2(232, 462)
	minimap.custom_minimum_size = Vector2(232, 462)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(minimap)


func _make_label(layer: CanvasLayer, text: String, x: float, y: float) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x, y)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.07))
	layer.add_child(label)
	return label


func _create_audio() -> void:
	engine_audio = _make_audio_player("EngineAudio", _make_loop_stream([62.0, 93.0, 124.0, 186.0, 248.0], [310.0, 470.0, 730.0, 1110.0], 0.16, 11), -26.0)
	wind_audio = _make_audio_player("WindAudio", _make_loop_stream([], [340.0, 415.0, 520.0, 610.0, 745.0, 880.0, 1020.0, 1190.0, 1370.0, 1560.0, 1810.0, 2090.0, 2410.0, 2770.0], 0.82, 23), -60.0)
	rumble_audio = _make_audio_player("AfterburnerAudio", _make_loop_stream([38.0, 57.0, 76.0, 114.0], [128.0, 192.0, 256.0, 384.0], 0.45, 37), -60.0)


func _make_audio_player(node_name: String, stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	player.play()
	return player


func _make_loop_stream(freqs: Array, noise_freqs: Array, noise_gain: float, seed_value: int) -> AudioStreamWAV:
	var mix_rate := 16000
	var frames := mix_rate
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tone_count := freqs.size()
	var noise_count := noise_freqs.size()
	var tone_phases := PackedFloat32Array()
	tone_phases.resize(tone_count)
	for index in tone_count:
		tone_phases[index] = rng.randf_range(0.0, TAU)
	var noise_phases := PackedFloat32Array()
	noise_phases.resize(noise_count)
	for index in noise_count:
		noise_phases[index] = rng.randf_range(0.0, TAU)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for sample in frames:
		var t := float(sample) / float(mix_rate)
		var value := 0.0
		if tone_count > 0:
			var tone_sum := 0.0
			for k in tone_count:
				tone_sum += sin(TAU * float(freqs[k]) * t + tone_phases[k])
			value += (tone_sum / float(tone_count)) * 0.72
		if noise_count > 0:
			var noise_sum := 0.0
			for k in noise_count:
				noise_sum += sin(TAU * float(noise_freqs[k]) * t + noise_phases[k])
			value += (noise_sum / float(noise_count)) * noise_gain
		data.encode_s16(sample * 2, int(clampf(value, -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	return stream


func _set_camera_mode(mode: int) -> void:
	camera_mode = posmod(mode, 4)
	chase_camera.current = camera_mode == 0
	cockpit_camera.current = camera_mode == 1
	orbit_camera.current = camera_mode == 2
	free_camera.current = camera_mode == 3
	var in_cockpit: bool = camera_mode == 1
	cockpit_interior.visible = in_cockpit
	for node in exterior_cockpit_nodes:
		if is_instance_valid(node):
			node.visible = not in_cockpit
	if camera_mode == 2:
		orbit_yaw = 0.0
		orbit_pitch = 0.28
		orbit_distance = 48.0
	elif camera_mode == 3:
		free_camera.global_position = jet.global_position - jet.global_transform.basis.z * 34.0 + jet.global_transform.basis.y * 12.0 + jet.global_transform.basis.x * 10.0
		var direction := (jet.global_position - free_camera.global_position).normalized()
		free_yaw = atan2(-direction.x, -direction.z)
		free_pitch = asin(clampf(direction.y, -1.0, 1.0))
		free_camera.rotation = Vector3(free_pitch, free_yaw, 0.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if (camera_mode == 2 or camera_mode == 3) else Input.MOUSE_MODE_VISIBLE
	if hud_camera != null:
		hud_camera.text = "%s  C CAMERA" % CAMERA_NAMES[camera_mode]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if camera_mode == 2:
			orbit_yaw -= motion.relative.x * 0.006
			orbit_pitch = clampf(orbit_pitch - motion.relative.y * 0.005, -0.28, 1.38)
		elif camera_mode == 3:
			free_yaw -= motion.relative.x * 0.0028
			free_pitch = clampf(free_pitch - motion.relative.y * 0.0028, -1.45, 1.45)
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and camera_mode == 2:
			if button.button_index == MOUSE_BUTTON_WHEEL_UP:
				orbit_distance = clampf(orbit_distance * 0.88, 10.0, 320.0)
			elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				orbit_distance = clampf(orbit_distance * 1.14, 10.0, 320.0)
		return
	if event.is_action_pressed("toggle_camera"):
		_set_camera_mode(camera_mode + 1)
	elif event.is_action_pressed("capture_stage"):
		_capture_stage()
	elif event.is_action_pressed("catapult_launch"):
		_begin_catapult_launch()
	elif event.is_action_pressed("deck_takeoff"):
		_begin_deck_takeoff()
	elif event.is_action_pressed("toggle_gear"):
		_toggle_landing_gear()
	elif event.is_action_pressed("landing_mode"):
		_toggle_landing_mode()
	elif event.is_action_pressed("restart_flight"):
		_restart_flight()
	else:
		for index in WorldMap.SECTOR_COUNT:
			if event.is_action_pressed("jump_%d" % (index + 1)):
				_jump_to_sector(index)
				break


func _begin_catapult_launch() -> void:
	if aircraft_state != "parked":
		return
	aircraft_state = "airborne"
	throttle = 0.65
	airspeed = 105.0
	vertical_speed = 8.0
	gear_down = false
	landing_mode = false
	landing_gear.visible = false
	_update_status()


func _begin_deck_takeoff() -> void:
	if aircraft_state != "parked":
		return
	aircraft_state = "takeoff_roll"
	throttle = 0.55
	airspeed = 0.0
	vertical_speed = 0.0
	gear_down = true
	landing_mode = false
	_update_status()


func _toggle_landing_gear() -> void:
	if aircraft_state == "parked" or aircraft_state == "landed":
		gear_down = true
	else:
		gear_down = not gear_down
		if not gear_down:
			landing_mode = false
	landing_gear.visible = gear_down
	_update_status()


func _toggle_landing_mode() -> void:
	if aircraft_state != "airborne":
		return
	landing_mode = not landing_mode
	if landing_mode:
		gear_down = true
		throttle = 0.12
	landing_gear.visible = gear_down
	_update_status()


func _jump_to_sector(index: int) -> void:
	if index < 0 or index >= WorldMap.SECTOR_COUNT:
		return
	if crash_tween != null and crash_tween.is_running():
		crash_tween.kill()
	crash_particles.emitting = false
	crash_core.visible = false
	crash_light.visible = false
	hud_crash.visible = false
	glide_path.visible = false
	aircraft_state = "airborne"
	throttle = 0.62
	airspeed = 210.0
	vertical_speed = 0.0
	gear_down = false
	landing_mode = false
	landing_gear.visible = false
	var target: Vector3 = world.get_jump_position(index)
	var attempts := 0
	while world.point_collides(target, 8.0) and attempts < 10:
		target.y += 24.0
		attempts += 1
	jet.global_position = target
	jet.rotation = Vector3.ZERO
	point_roll_current = 0.0
	point_roll_target = 0.0
	world.mark_reached_through(index)
	world.update_streaming(target.z)
	chase_position = jet.global_position + Vector3(0.0, 9.0, 30.0)
	chase_target = jet.global_position + Vector3(0.0, 0.6, -8.0)
	if camera_mode == 2:
		orbit_yaw = 0.0
		orbit_pitch = 0.28
	elif camera_mode == 3:
		_set_camera_mode(0)
	_show_toast("FAST JUMP  #%02d  %s" % [index + 1, WorldMap.SECTOR_NAMES[index]], 3.6)
	_update_status()


func _restart_flight() -> void:
	if crash_tween != null and crash_tween.is_running():
		crash_tween.kill()
	if world != null:
		world.reset_progress()
	aircraft_state = "parked"
	throttle = 0.0
	airspeed = 0.0
	vertical_speed = 0.0
	gear_down = true
	landing_mode = false
	jet.global_position = carrier.global_position + Vector3(0.0, CARRIER_DECK_TOP + JetModel.GEAR_OFFSET, 34.0)
	jet.rotation = Vector3.ZERO
	point_roll_current = 0.0
	point_roll_target = 0.0
	landing_gear.visible = true
	hud_crash.visible = false
	glide_path.visible = false
	crash_particles.emitting = false
	crash_core.visible = false
	crash_light.visible = false
	chase_position = jet.global_position + Vector3(0.0, 8.5, 28.0)
	chase_target = jet.global_position + Vector3(0.0, 0.6, -8.0)
	surface_angles["aileron"] = 0.0
	surface_angles["flap"] = 0.0
	surface_angles["elevator"] = 0.0
	surface_angles["rudder"] = 0.0
	if world != null:
		world.update_streaming(jet.global_position.z)
	_show_toast("FLEET CARRIER  |  SECTOR 10  OPEN OCEAN\nSPACE CATAPULT / T TAKEOFF  |  C CAMERA", 6.0)
	_update_status()
	_update_afterburners()


func _update_status() -> void:
	if hud_status == null:
		return
	if aircraft_state == "crashed":
		hud_status.text = "CRASHED | %s" % crash_reason
		return
	if aircraft_state == "landed":
		hud_status.text = "LANDED | ARRESTING WIRE CAUGHT"
		return
	var landing_text := "ON" if landing_mode else "OFF"
	hud_status.text = "%s | GEAR %s | LAND MODE %s" % [
		aircraft_state.to_upper(),
		"DOWN" if gear_down else "UP",
		landing_text
	]


func _show_toast(text: String, duration: float = 3.2) -> void:
	if hud_toast == null:
		return
	hud_toast.text = text
	hud_toast.visible = true
	toast_timer = duration


func _capture_stage() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	image.save_png("D:/fleet-range/godot/stage2-check.png")
	print("Carrier flight deck screenshot saved")


func _physics_process(delta: float) -> void:
	var flying := aircraft_state == "airborne" or aircraft_state == "takeoff_roll"
	var controlling: bool = camera_mode != 3
	var pitch_input := 0.0
	var roll_input := 0.0
	var yaw_input := 0.0

	if controlling:
		if aircraft_state == "parked" or aircraft_state == "landed" or aircraft_state == "crashed":
			airspeed = 0.0
		else:
			throttle = clamp(throttle + (float(Input.is_action_pressed("throttle_up")) - float(Input.is_action_pressed("throttle_down"))) * delta * 0.35, 0.0, 1.0)
			var target_airspeed: float = 65.0 if landing_mode else lerp(AIRSPEED_MIN, AIRSPEED_MAX, throttle)
			if aircraft_state == "takeoff_roll":
				target_airspeed = lerp(0.0, 260.0, throttle)
			var airspeed_rate := OVERSPEED_DRAG if airspeed > target_airspeed else 28.0
			airspeed = move_toward(airspeed, target_airspeed, airspeed_rate * delta)

		pitch_input = float(Input.is_action_pressed("pitch_down")) - float(Input.is_action_pressed("pitch_up"))
		yaw_input = float(Input.is_action_pressed("yaw_right")) - float(Input.is_action_pressed("yaw_left"))
		var roll_press := float(Input.is_action_just_pressed("roll_right")) - float(Input.is_action_just_pressed("roll_left"))

		if aircraft_state != "parked" and aircraft_state != "landed" and aircraft_state != "crashed":
			if roll_press != 0.0:
				point_roll_target += roll_press * POINT_ROLL_STEP
			var roll_remaining: float = point_roll_target - point_roll_current
			roll_input = signf(roll_remaining)
			jet.rotate_object_local(Vector3.RIGHT, pitch_input * (0.42 + throttle * 0.18) * delta)
			if roll_remaining != 0.0:
				var roll_step: float = clampf(roll_remaining, -POINT_ROLL_SPEED * delta, POINT_ROLL_SPEED * delta)
				jet.rotate_object_local(Vector3.FORWARD, roll_step)
				point_roll_current += roll_step
				if absf(point_roll_target - point_roll_current) < 0.0001:
					point_roll_current = point_roll_target
					roll_input = 0.0
			jet.rotate_object_local(Vector3.UP, -yaw_input * 0.24 * delta)
			if aircraft_state == "airborne" and airspeed > 1.0:
				var sin_bank: float = clampf(-jet.global_transform.basis.x.y, -1.0, 1.0)
				if absf(sin_bank) > 0.01:
					var turn_rate: float = clampf(COORDINATED_TURN_G * sin_bank / maxf(airspeed, 60.0), -COORDINATED_TURN_MAX, COORDINATED_TURN_MAX)
					jet.rotate_y(-turn_rate * delta)
			var forward: Vector3 = -jet.global_transform.basis.z
			airspeed = clampf(airspeed - forward.y * GRAVITY_TRADE * delta, AIRSPEED_FLOOR, AIRSPEED_CEILING)
			jet.position += forward * airspeed * delta
			if aircraft_state == "takeoff_roll":
				jet.position.y = carrier.global_position.y + CARRIER_DECK_TOP + JetModel.GEAR_OFFSET
				if airspeed >= 72.0 and jet.position.z <= carrier.global_position.z - 78.0:
					aircraft_state = "airborne"
					vertical_speed = 7.0
					gear_down = false
					landing_gear.visible = false
					_update_status()
			else:
				vertical_speed = move_toward(vertical_speed, 0.0, 3.0 * delta)
				jet.position.y += vertical_speed * delta
				_check_world_collisions()
				if aircraft_state == "airborne":
					_try_carrier_landing()

	if world != null:
		world.update_streaming(jet.position.z)
		if aircraft_state == "airborne":
			var cleared: int = world.update_checkpoints(jet.position)
			if cleared >= 0:
				_show_toast("CHECKPOINT #%02d CLEARED  %s" % [cleared + 1, WorldMap.SECTOR_NAMES[cleared]], 3.4)
				_update_status()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and hud_toast != null:
			hud_toast.visible = false

	_update_controls(delta, pitch_input, roll_input, yaw_input)
	_update_cameras(delta)
	_update_snow_wash()
	_update_hud()
	_update_afterburners()
	_update_audio()


func _check_world_collisions() -> void:
	if aircraft_state == "parked" or aircraft_state == "crashed" or aircraft_state == "landed":
		return
	var point := jet.global_position
	if world.point_collides(point, 2.0):
		_crash_aircraft("STRUCTURE IMPACT")
		return
	var ground: float = world.get_height(point.x, point.z)
	if point.z < -33220.0:
		ground = maxf(ground, 0.6)
	if point.y <= ground + 1.45:
		if point.z < -33220.0 and ground <= 1.0:
			_crash_aircraft("WATER IMPACT")
		else:
			_crash_aircraft("TERRAIN IMPACT")


func _try_carrier_landing() -> void:
	if not landing_mode or not gear_down or aircraft_state != "airborne":
		return
	var forward: Vector3 = -jet.global_transform.basis.z
	var deck_local_position: Vector3 = jet.global_position - carrier.global_position
	var within_deck := absf(deck_local_position.x) <= 16.0 and deck_local_position.z >= -82.0 and deck_local_position.z <= 82.0
	var on_wire_zone := deck_local_position.z >= -45.0 and deck_local_position.z <= 15.0
	var height_ok := deck_local_position.y >= CARRIER_DECK_TOP - 1.0 and deck_local_position.y <= CARRIER_DECK_TOP + 16.0
	var approach_ok := forward.z > 0.35
	if within_deck and on_wire_zone and height_ok and approach_ok and airspeed >= 35.0 and airspeed <= 180.0:
		aircraft_state = "landed"
		jet.global_position = carrier.to_global(Vector3(
			deck_local_position.x,
			CARRIER_DECK_TOP + JetModel.GEAR_OFFSET,
			clampf(deck_local_position.z, -38.0, 8.0)
		))
		jet.rotation = Vector3(0.0, PI, 0.0)
		point_roll_current = 0.0
		point_roll_target = 0.0
		airspeed = 0.0
		throttle = 0.0
		vertical_speed = 0.0
		glide_path.visible = false
		_update_status()


func _crash_aircraft(reason: String) -> void:
	if aircraft_state == "crashed":
		return
	aircraft_state = "crashed"
	crash_reason = reason
	airspeed = 0.0
	throttle = 0.0
	vertical_speed = 0.0
	landing_mode = false
	landing_gear.visible = false
	glide_path.visible = false
	hud_crash.visible = true
	crash_particles.global_position = jet.global_position
	crash_particles.restart()
	crash_particles.emitting = true
	crash_core.global_position = jet.global_position
	crash_core.scale = Vector3.ONE * 0.2
	crash_core.visible = true
	crash_light.global_position = jet.global_position
	crash_light.light_energy = 16.0
	crash_light.visible = true
	if crash_tween != null and crash_tween.is_running():
		crash_tween.kill()
	crash_tween = create_tween()
	crash_tween.tween_property(crash_core, "scale", Vector3.ONE * 4.5, 0.22)
	crash_tween.tween_property(crash_core, "scale", Vector3.ONE * 0.15, 0.65)
	crash_tween.parallel().tween_property(crash_light, "light_energy", 0.0, 0.87)
	crash_tween.tween_callback(func() -> void:
		crash_core.visible = false
		crash_light.visible = false
	)
	_update_status()


func _update_controls(delta: float, pitch_input: float, roll_input: float, yaw_input: float) -> void:
	var target_flap := 0.0
	if aircraft_state == "airborne":
		if landing_mode:
			target_flap = 0.48
		elif gear_down and airspeed < 190.0:
			target_flap = 0.20
	elif aircraft_state == "takeoff_roll":
		target_flap = 0.30
	var target_canopy := 0.82 if (aircraft_state == "parked" or aircraft_state == "landed") and camera_mode != 1 else 0.0
	var blend := 1.0 - exp(-delta * 9.0)
	surface_angles["aileron"] = lerpf(float(surface_angles["aileron"]), roll_input, blend)
	surface_angles["elevator"] = lerpf(float(surface_angles["elevator"]), pitch_input, blend)
	surface_angles["rudder"] = lerpf(float(surface_angles["rudder"]), yaw_input, blend)
	surface_angles["flap"] = lerpf(float(surface_angles["flap"]), target_flap, blend)
	surface_angles["canopy"] = lerpf(float(surface_angles["canopy"]), target_canopy, blend * 0.45)
	var ail := float(surface_angles["aileron"])
	var elev := float(surface_angles["elevator"])
	var rud := float(surface_angles["rudder"])
	var flap := float(surface_angles["flap"])
	var canopy := float(surface_angles["canopy"])
	_set_surface("AileronRight", -ail * 0.36)
	_set_surface("AileronLeft", ail * 0.36)
	_set_surface("FlapRight", flap * 0.52)
	_set_surface("FlapLeft", flap * 0.52)
	_set_surface("TailplaneRight", -elev * 0.24)
	_set_surface("TailplaneLeft", -elev * 0.24)
	_set_surface("RudderRight", rud * 0.32)
	_set_surface("RudderLeft", rud * 0.32)
	_set_surface("CanopyHinge", canopy * 0.82)


func _set_surface(node_name: String, angle: float) -> void:
	if surface_nodes.has(node_name):
		var node: Node3D = surface_nodes[node_name]
		if is_instance_valid(node):
			node.rotation.x = angle


func _update_cameras(delta: float) -> void:
	if camera_mode == 0:
		var forward: Vector3 = -jet.global_transform.basis.z
		var desired_position := jet.global_position - forward * 28.0 + jet.global_transform.basis.y * 8.6
		var desired_target := jet.global_position + forward * 7.5 + jet.global_transform.basis.y * 0.5
		chase_position = chase_position.lerp(desired_position, 1.0 - exp(-delta * 20.0))
		chase_target = chase_target.lerp(desired_target, 1.0 - exp(-delta * 22.0))
		chase_camera.global_position = chase_position
		chase_camera.look_at(chase_target, jet.global_transform.basis.y)
		chase_camera.fov = lerp(chase_camera.fov, 55.0 + (airspeed - 80.0) / 340.0 * 7.0, 1.0 - exp(-delta * 4.0))
	elif camera_mode == 2:
		var target := jet.global_position + Vector3(0.0, 1.8, 0.0)
		var offset := Vector3(
			sin(orbit_yaw) * cos(orbit_pitch),
			sin(orbit_pitch),
			cos(orbit_yaw) * cos(orbit_pitch)
		) * orbit_distance
		orbit_camera.global_position = target + offset
		orbit_camera.look_at(target, Vector3.UP)
	elif camera_mode == 3:
		var move := Vector3.ZERO
		var basis := free_camera.global_transform.basis
		if Input.is_action_pressed("pitch_up"):
			move -= basis.z
		if Input.is_action_pressed("pitch_down"):
			move += basis.z
		if Input.is_action_pressed("roll_left"):
			move -= basis.x
		if Input.is_action_pressed("roll_right"):
			move += basis.x
		if Input.is_action_pressed("yaw_right"):
			move += Vector3.UP
		if Input.is_action_pressed("yaw_left"):
			move -= Vector3.UP
		if move.length_squared() > 0.0:
			var speed := 85.0 if Input.is_action_pressed("throttle_up") else 30.0
			free_camera.global_position += move.normalized() * speed * delta
		free_camera.rotation = Vector3(free_pitch, free_yaw, 0.0)


func _update_hud() -> void:
	hud_speed.text = "SPD %d KT" % int(airspeed * 1.94)
	hud_altitude.text = "ALT %d M" % int(max(jet.position.y, 0.0))
	hud_throttle.text = "THR %d%%" % int(throttle * 100.0)
	_update_carrier_marker()
	glide_path.visible = landing_mode and aircraft_state == "airborne"
	if world != null:
		var sector: int = clampi(world.sector_index_for_z(jet.position.z), 0, WorldMap.SECTOR_COUNT - 1)
		hud_sector.text = "#%02d / 10  %s" % [sector + 1, WorldMap.SECTOR_NAMES[sector]]
		var ground: float = world.get_height(jet.position.x, jet.position.z)
		if jet.position.z < -33220.0:
			ground = maxf(ground, 0.0)
		hud_progress.text = "CHECKPOINTS %d / %d     AGL %d M" % [world.reached_count(), WorldMap.SECTOR_COUNT, int(maxf(jet.position.y - ground, 0.0))]
		if aircraft_state == "parked":
			hud_objective.text = "SPACE CATAPULT LAUNCH  |  T DECK TAKEOFF ROLL  |  1-0 FAST JUMP"
		elif aircraft_state == "landed":
			hud_objective.text = "CARRIER RECOVERED  |  R RESTART"
		elif aircraft_state == "crashed":
			hud_objective.text = "R RESTART"
		else:
			var next_index: int = world.next_checkpoint_index()
			if next_index >= 0:
				var gate: Vector3 = world.get_checkpoint_position(next_index)
				var dist: float = jet.global_position.distance_to(gate)
				hud_objective.text = "NEXT GATE  #%02d  %s   %.1f KM" % [next_index + 1, WorldMap.SECTOR_NAMES[next_index], dist / 1000.0]
			else:
				hud_objective.text = "ALL CHECKPOINTS CLEARED  |  RETURN TO CARRIER  |  L LAND MODE"


func _update_carrier_marker() -> void:
	var to_carrier := carrier.global_position - jet.global_position
	to_carrier.y = 0.0
	var distance := to_carrier.length()
	var forward := -jet.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := jet.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var bearing := rad_to_deg(atan2(to_carrier.dot(right), to_carrier.dot(forward)))
	var direction := "^"
	if bearing > 150.0 or bearing < -150.0:
		direction = "v"
	elif bearing > 110.0:
		direction = "v>"
	elif bearing > 35.0:
		direction = ">"
	elif bearing > 18.0:
		direction = "^>"
	elif bearing < -110.0:
		direction = "v<"
	elif bearing < -35.0:
		direction = "<"
	elif bearing < -18.0:
		direction = "^<"
	var distance_text := "%d M" % int(distance) if distance < 1000.0 else "%.1f KM" % (distance / 1000.0)
	hud_carrier.text = "CARRIER %s %s" % [direction, distance_text]


func _update_afterburners() -> void:
	var length: float = lerp(0.55, 5.0, throttle)
	for flame in afterburners:
		flame.visible = throttle > 0.15
		flame.position.z = JetModel.NOZZLE_Z + length * 0.5
		var outer := flame.get_node("OuterFlame") as MeshInstance3D
		outer.scale = Vector3(lerp(0.80, 1.40, throttle), length, lerp(0.80, 1.40, throttle))
		var core := flame.get_node("BlueCore") as MeshInstance3D
		core.position.z = length * 0.40
		core.scale = Vector3(0.95, length * 0.84, 0.95)
	for child in jet.get_children():
		if child is OmniLight3D and child.name == "AfterburnerLight":
			var light := child as OmniLight3D
			light.visible = throttle > 0.15
			light.light_energy = lerp(1.0, 14.0, throttle)
	for glow_node in nozzle_glows:
		if is_instance_valid(glow_node):
			glow_node.visible = throttle > 0.12


func _update_audio() -> void:
	if engine_audio == null:
		return
	var engine_volume := -60.0
	var engine_pitch := 0.55
	if aircraft_state == "parked" or aircraft_state == "landed":
		engine_volume = -27.0
		engine_pitch = 0.55
	elif aircraft_state != "crashed":
		engine_volume = lerpf(-25.0, -15.0, throttle)
		engine_pitch = lerpf(0.62, 1.28, throttle) + clampf(airspeed / AIRSPEED_MAX, 0.0, 1.0) * 0.12
	engine_audio.volume_db = engine_volume
	engine_audio.pitch_scale = engine_pitch

	var wind_norm := clampf((airspeed - AIRSPEED_MIN) / (AIRSPEED_MAX - AIRSPEED_MIN), 0.0, 1.0)
	if aircraft_state == "airborne":
		wind_audio.volume_db = lerpf(-48.0, -15.0, wind_norm)
	else:
		wind_audio.volume_db = -60.0
	wind_audio.pitch_scale = lerpf(0.78, 1.32, wind_norm)

	var rumble := clampf((throttle - 0.62) / 0.38, 0.0, 1.0) if aircraft_state == "airborne" else 0.0
	rumble_audio.volume_db = lerpf(-60.0, -13.0, rumble)
	rumble_audio.pitch_scale = lerpf(0.72, 1.28, throttle)
