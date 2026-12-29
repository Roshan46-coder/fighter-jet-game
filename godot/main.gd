extends Node3D

const JetModel := preload("res://jet_model.gd")
const AIRSPEED_MIN := 80.0
const AIRSPEED_MAX := 420.0
const CARRIER_DECK_TOP := 8.0
const DECK_START_POSITION := Vector3(0.0, 9.0, 34.0)

var jet: Node3D
var carrier: Node3D
var landing_gear: Node3D
var chase_camera: Camera3D
var cockpit_camera: Camera3D
var world_environment: WorldEnvironment
var ocean: MeshInstance3D
var cloud_group: Node3D
var afterburners: Array[Node3D] = []
var crash_particles: GPUParticles3D
var crash_light: OmniLight3D
var crash_core: MeshInstance3D
var crash_tween: Tween
var glide_path: MeshInstance3D

var camera_mode := 0
var throttle := 0.0
var airspeed := 0.0
var vertical_speed := 0.0
var aircraft_state := "parked"
var gear_down := true
var landing_mode := false
var hud_speed: Label
var hud_altitude: Label
var hud_throttle: Label
var hud_camera: Label
var hud_status: Label
var hud_carrier: Label
var hud_help: Label
var hud_crash: Label
var chase_position := Vector3.ZERO
var chase_target := Vector3.ZERO


func _ready() -> void:
	_setup_input()
	_create_lighting()
	_create_sky()
	_create_ocean()
	carrier = get_node("Carrier") as Node3D
	_create_jet()
	_create_landing_gear()
	_create_crash_effect()
	_create_landing_guide()
	_create_clouds()
	_create_cameras()
	_create_hud()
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
	environment.ambient_light_color = Color(0.50, 0.64, 0.78)
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.92
	environment.glow_enabled = false
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.60, 0.72, 0.80)
	environment.fog_sun_scatter = 0.20
	environment.fog_density = 0.000004
	environment.fog_aerial_perspective = 0.18

	world_environment = WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.position = Vector3(-220.0, 300.0, -280.0)
	sun.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	sun.light_energy = 3.8
	sun.light_color = Color(1.0, 0.88, 0.68)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.035
	add_child(sun)


func _create_sky() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.055, 0.26, 0.55)
	sky_material.sky_horizon_color = Color(0.48, 0.70, 0.86)
	sky_material.ground_bottom_color = Color(0.055, 0.10, 0.14)
	sky_material.ground_horizon_color = Color(0.36, 0.56, 0.68)
	sky_material.sun_angle_max = 3.0
	sky_material.sun_curve = 0.18
	sky_material.energy_multiplier = 1.20

	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.sky_material = sky_material
	world_environment.environment.background_mode = Environment.BG_SKY
	world_environment.environment.sky = sky


func _create_sun_disc() -> void:
	var sun_disc := MeshInstance3D.new()
	sun_disc.name = "SunDisc"
	sun_disc.mesh = SphereMesh.new()
	sun_disc.scale = Vector3(220.0, 220.0, 220.0)
	sun_disc.position = Vector3(-1800.0, 1500.0, -4200.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.82, 0.50)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.72, 0.35)
	material.emission_energy_multiplier = 4.0
	sun_disc.material_override = material
	add_child(sun_disc)


func _create_ocean() -> void:
	var ocean_mesh := PlaneMesh.new()
	ocean_mesh.size = Vector2(30000.0, 30000.0)
	ocean_mesh.subdivide_width = 240
	ocean_mesh.subdivide_depth = 240

	ocean = MeshInstance3D.new()
	ocean.name = "Ocean"
	ocean.mesh = ocean_mesh
	ocean.position.y = 0.0

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, unshaded;

uniform vec3 deep_color : source_color = vec3(0.018, 0.12, 0.24);
uniform vec3 wave_color : source_color = vec3(0.045, 0.30, 0.48);
uniform vec3 horizon_color : source_color = vec3(0.43, 0.64, 0.76);
uniform vec3 sun_direction = vec3(-0.36, 0.30, -0.88);
varying vec3 world_position;
varying vec3 world_normal;
varying float wave_color_mix;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash2(cell);
	float b = hash2(cell + vec2(1.0, 0.0));
	float c = hash2(cell + vec2(0.0, 1.0));
	float d = hash2(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y) * 2.0 - 1.0;
}

float wave_height(vec2 p) {
	float a = noise2(p * 0.001 + vec2(TIME * 0.08, TIME * 0.05)) * 1.15;
	float b = noise2(p * 0.0028 + vec2(-TIME * 0.12, TIME * 0.09)) * 0.36;
	float c = noise2(p * 0.0045 + vec2(TIME * 0.17, -TIME * 0.14)) * 0.13;
	return a + b + c;
}

void vertex() {
	vec3 world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_position = world_vertex;
	VERTEX.y += wave_height(world_vertex.xz);
	float epsilon = 1.0;
	float center = wave_height(world_vertex.xz);
	float slope_x = (wave_height(world_vertex.xz + vec2(epsilon, 0.0)) - center) / epsilon;
	float slope_z = (wave_height(world_vertex.xz + vec2(0.0, epsilon)) - center) / epsilon;
	world_normal = normalize(vec3(-slope_x, 1.0, -slope_z));
	NORMAL = world_normal;
	float broad_wave = noise2(world_vertex.xz * 0.0012 + vec2(TIME * 0.06, -TIME * 0.04));
	float fine_wave = noise2(world_vertex.xz * 0.004 + vec2(-TIME * 0.16, TIME * 0.12));
	wave_color_mix = clamp(0.48 + broad_wave * 0.26 + fine_wave * 0.11, 0.0, 1.0);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 view_direction = normalize(CAMERA_POSITION_WORLD - world_position);
	vec3 sun_dir = normalize(sun_direction);
	float wave_mix = wave_color_mix;
	float sun_light = 0.76 + 0.24 * max(dot(n, sun_dir), 0.0);
	float horizon_reflection = pow(1.0 - clamp(view_direction.y, 0.0, 1.0), 2.2);
	float reflected_sky = clamp(horizon_reflection * 0.58, 0.0, 0.58);
	vec3 color = mix(deep_color, wave_color, wave_mix) * sun_light;
	color = mix(color, horizon_color, reflected_sky);
	ALBEDO = color;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	ocean.material_override = material
	add_child(ocean)


func _create_jet() -> void:
	jet = Node3D.new()
	jet.name = "FighterJet"
	add_child(jet)

	var model := JetModel.build()
	model.name = "TwinEngineFighterModel"
	jet.add_child(model)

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
	var outer := _make_flame_mesh(Color(1.0, 0.34, 0.035), Color(1.0, 0.16, 0.015), 0.46, 0.20)
	outer.name = "OuterFlame"
	flame.add_child(outer)
	var core := _make_flame_mesh(Color(0.18, 0.64, 1.0), Color(0.08, 0.35, 1.0), 0.25, 0.18)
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
	add_child(glide_path)


func _create_clouds() -> void:
	cloud_group = Node3D.new()
	cloud_group.name = "Clouds"
	add_child(cloud_group)
	var texture := _create_cloud_texture()
	for i in 24:
		var cloud := Node3D.new()
		var angle := i * 137.508 * PI / 180.0
		var radius := 700.0 + (i % 6) * 520.0
		cloud.position = Vector3(cos(angle) * radius, 220.0 + (i % 8) * 105.0, sin(angle) * radius - 850.0)
		for j in 5:
			var puff := Sprite3D.new()
			puff.texture = texture
			puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			puff.modulate = Color(1.0, 1.0, 1.0, 0.78)
			puff.pixel_size = 0.10
			puff.scale = Vector3(8.5 + j * 1.8, 5.2 + j * 0.9, 1.0)
			puff.position = Vector3(j * 58.0 - 116.0, (j % 3) * 20.0, (j % 2 - 1) * 18.0)
			cloud.add_child(puff)
		cloud_group.add_child(cloud)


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
	cockpit_camera.position = Vector3(0.0, 0.95, -2.1)
	cockpit_camera.fov = 72.0
	cockpit_camera.near = 0.05
	cockpit_camera.far = 50000.0
	jet.add_child(cockpit_camera)


func _create_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_speed = _make_label(layer, "SPD --- KT", 24, 24)
	hud_altitude = _make_label(layer, "ALT --- M", 24, 52)
	hud_throttle = _make_label(layer, "THR 0%", 24, 80)
	hud_camera = _make_label(layer, "CHASE C CAMERA", 24, 108)
	hud_status = _make_label(layer, "PARKED | GEAR DOWN | LAND MODE OFF", 24, 136)
	hud_help = _make_label(layer, "SPACE CATAPULT  T TAKEOFF  G GEAR  L LAND MODE  R RESTART\nW/S PITCH  A/D ROLL  Q/E YAW  SHIFT/Z THROTTLE  C CAMERA", 24, 172)
	hud_help.add_theme_font_size_override("font_size", 14)
	hud_carrier = _make_label(layer, "CARRIER ^ 0 M", 940, 24)
	hud_crash = _make_label(layer, "CRASHED - press R to restart", 370, 320)
	hud_crash.add_theme_font_size_override("font_size", 34)
	hud_crash.add_theme_color_override("font_color", Color(1.0, 0.31, 0.18))
	hud_crash.visible = false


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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		camera_mode = 1 - camera_mode
		chase_camera.current = camera_mode == 0
		cockpit_camera.current = camera_mode == 1
		hud_camera.text = "COCKPIT C CAMERA" if camera_mode == 1 else "CHASE C CAMERA"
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


func _restart_flight() -> void:
	if crash_tween != null and crash_tween.is_running():
		crash_tween.kill()
	aircraft_state = "parked"
	throttle = 0.0
	airspeed = 0.0
	vertical_speed = 0.0
	gear_down = true
	landing_mode = false
	jet.position = DECK_START_POSITION
	jet.rotation = Vector3.ZERO
	landing_gear.visible = true
	hud_crash.visible = false
	glide_path.visible = false
	crash_particles.emitting = false
	crash_core.visible = false
	crash_light.visible = false
	chase_position = jet.global_position + Vector3(0.0, 7.5, 23.0)
	chase_target = jet.global_position + Vector3(0.0, 0.4, -6.5)
	_update_status()
	_update_afterburners()


func _update_status() -> void:
	if hud_status == null:
		return
	if aircraft_state == "crashed":
		hud_status.text = "WATER IMPACT"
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


func _capture_stage() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	image.save_png("D:/fleet-range/godot/stage2-check.png")
	print("Carrier flight deck screenshot saved")


func _physics_process(delta: float) -> void:
	if aircraft_state == "parked" or aircraft_state == "landed" or aircraft_state == "crashed":
		airspeed = 0.0
	else:
		throttle = clamp(throttle + (float(Input.is_action_pressed("throttle_up")) - float(Input.is_action_pressed("throttle_down"))) * delta * 0.35, 0.0, 1.0)
		var target_airspeed: float = 65.0 if landing_mode else lerp(AIRSPEED_MIN, AIRSPEED_MAX, throttle)
		if aircraft_state == "takeoff_roll":
			target_airspeed = lerp(0.0, 260.0, throttle)
		airspeed = move_toward(airspeed, target_airspeed, 28.0 * delta)

	var pitch_input: float = float(Input.is_action_pressed("pitch_down")) - float(Input.is_action_pressed("pitch_up"))
	var roll_input: float = float(Input.is_action_pressed("roll_right")) - float(Input.is_action_pressed("roll_left"))
	var yaw_input: float = float(Input.is_action_pressed("yaw_right")) - float(Input.is_action_pressed("yaw_left"))

	if aircraft_state != "parked" and aircraft_state != "landed" and aircraft_state != "crashed":
		jet.rotate_object_local(Vector3.RIGHT, pitch_input * (0.42 + throttle * 0.18) * delta)
		jet.rotate_object_local(Vector3.FORWARD, roll_input * 0.78 * delta)
		jet.rotate_object_local(Vector3.UP, -yaw_input * 0.24 * delta)
		var forward: Vector3 = -jet.global_transform.basis.z
		jet.position += forward * airspeed * delta
		if aircraft_state == "takeoff_roll":
			jet.position.y = CARRIER_DECK_TOP + 1.0
			if airspeed >= 72.0 and jet.position.z <= -78.0:
				aircraft_state = "airborne"
				vertical_speed = 7.0
				gear_down = false
				landing_gear.visible = false
				_update_status()
		else:
			vertical_speed = move_toward(vertical_speed, 0.0, 3.0 * delta)
			jet.position.y += vertical_speed * delta
			if jet.position.y <= 1.5:
				_crash_into_water()
			else:
				_try_carrier_landing()

	ocean.position.x = jet.position.x
	ocean.position.z = jet.position.z
	cloud_group.position.x = jet.position.x
	cloud_group.position.z = jet.position.z

	_update_cameras(delta)
	_update_hud()
	_update_afterburners()


func _try_carrier_landing() -> void:
	if not landing_mode or not gear_down or aircraft_state != "airborne":
		return
	var forward: Vector3 = -jet.global_transform.basis.z
	var deck_local_position: Vector3 = jet.global_position - carrier.global_position
	var within_deck := absf(deck_local_position.x) <= 16.0 and deck_local_position.z >= -82.0 and deck_local_position.z <= 82.0
	var on_wire_zone := deck_local_position.z >= -45.0 and deck_local_position.z <= 15.0
	var height_ok := deck_local_position.y >= CARRIER_DECK_TOP - 1.0 and deck_local_position.y <= CARRIER_DECK_TOP + 14.0
	var approach_ok := forward.z > 0.35
	if within_deck and on_wire_zone and height_ok and approach_ok and airspeed >= 35.0 and airspeed <= 180.0:
		aircraft_state = "landed"
		jet.global_position = carrier.to_global(Vector3(
			deck_local_position.x,
			CARRIER_DECK_TOP + 1.0,
			clampf(deck_local_position.z, -38.0, 8.0)
		))
		jet.rotation = Vector3(0.0, PI, 0.0)
		airspeed = 0.0
		throttle = 0.0
		vertical_speed = 0.0
		glide_path.visible = false
		_update_status()


func _crash_into_water() -> void:
	if aircraft_state == "crashed":
		return
	aircraft_state = "crashed"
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


func _update_cameras(delta: float) -> void:
	if camera_mode == 1:
		return
	var forward: Vector3 = -jet.global_transform.basis.z
	var desired_position := jet.global_position - forward * 23.0 + jet.global_transform.basis.y * 7.5
	var desired_target := jet.global_position + forward * 6.5 + jet.global_transform.basis.y * 0.4
	chase_position = chase_position.lerp(desired_position, 1.0 - exp(-delta * 20.0))
	chase_target = chase_target.lerp(desired_target, 1.0 - exp(-delta * 22.0))
	chase_camera.global_position = chase_position
	chase_camera.look_at(chase_target, jet.global_transform.basis.y)
	chase_camera.fov = lerp(chase_camera.fov, 55.0 + (airspeed - 80.0) / 340.0 * 7.0, 1.0 - exp(-delta * 4.0))


func _update_hud() -> void:
	hud_speed.text = "SPD %d KT" % int(airspeed * 1.94)
	hud_altitude.text = "ALT %d M" % int(max(jet.position.y, 0.0))
	hud_throttle.text = "THR %d%%" % int(throttle * 100.0)
	_update_carrier_marker()
	glide_path.visible = landing_mode and aircraft_state == "airborne"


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
	var length: float = lerp(0.5, 4.2, throttle)
	for flame in afterburners:
		flame.visible = throttle > 0.15
		flame.position.z = JetModel.NOZZLE_Z + length * 0.5
		var outer := flame.get_node("OuterFlame") as MeshInstance3D
		outer.scale = Vector3(lerp(0.72, 1.25, throttle), length, lerp(0.72, 1.25, throttle))
		var core := flame.get_node("BlueCore") as MeshInstance3D
		core.position.z = length * 0.40
		core.scale = Vector3(0.95, length * 0.84, 0.95)
	for child in jet.get_children():
		if child is OmniLight3D and child.name == "AfterburnerLight":
			(child as OmniLight3D).visible = throttle > 0.15
			(child as OmniLight3D).light_energy = lerp(1.0, 14.0, throttle)
