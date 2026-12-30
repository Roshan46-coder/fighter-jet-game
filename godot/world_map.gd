extends Node3D

const Sector01 := preload("res://sectors/sector_01.gd")
const Sector02 := preload("res://sectors/sector_02.gd")
const Sector03 := preload("res://sectors/sector_03.gd")
const Sector04 := preload("res://sectors/sector_04.gd")
const Sector05 := preload("res://sectors/sector_05.gd")
const Sector06 := preload("res://sectors/sector_06.gd")
const Sector07 := preload("res://sectors/sector_07.gd")
const Sector08 := preload("res://sectors/sector_08.gd")
const Sector09 := preload("res://sectors/sector_09.gd")
const Sector10 := preload("res://sectors/sector_10.gd")

const SECTOR_COUNT := 10
const SECTOR_LENGTH := 3800.0
const Z_START := 300.0
const Z_END := -37700.0
const AIRFIELD_DECK_TOP := 1200.0
const AIRFIELD_TERRAIN_Y := 1196.0
const AIRBASE_PAD_Z := -24400.0
const AIRBASE_PAD_Y := 355.0
const FORTRESS_PAD_Y := 150.0
const CARRIER_POSITION := Vector3(0.0, 0.0, -36200.0)
const GEAR_GROUND_OFFSET := 1.16

const SECTOR_NAMES := [
	"SNOWY MOUNTAIN AIRFIELD",
	"GLACIAL PASS & ICE GORGE",
	"HIGH ALPINE RADAR OUTPOST",
	"RIVER CANYON & HYDROELECTRIC DAM",
	"MOUNTAIN VALLEY & HIGHWAY PASS",
	"HIGHLAND FOREST & LOGGING CAMP",
	"MILITARY AIRBASE & DEPOTS",
	"FORTIFIED DEFENSIVE PERIMETER",
	"COASTAL PORT & URBAN ESTUARY",
	"OPEN OCEAN NAVAL FLEET",
]

const PATH_X := [0.0, -70.0, 110.0, 90.0, -110.0, 90.0, -50.0, 60.0, -20.0, 0.0, 0.0]
const PATH_Y := [1210.0, 1200.0, 1150.0, 1180.0, 1100.0, 920.0, 720.0, 330.0, 150.0, 80.0, 60.0]
const WIDTHS := [700.0, 340.0, 460.0, 370.0, 620.0, 800.0, 920.0, 680.0, 820.0, 900.0]
const WALLS := [650.0, 950.0, 760.0, 880.0, 640.0, 520.0, 330.0, 500.0, 190.0, 0.0]
const SNOWLINE := [-260.0, -230.0, -190.0, -60.0, 0.0, 80.0, 30.0, 60.0, 180.0, 400.0]
const VEGETATION := [0.45, 0.30, 0.28, 0.36, 0.78, 1.0, 0.32, 0.50, 0.25, 0.0]
const ICE_ZONES := [0.0, 1.0, 0.35, 0.12, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const TREE_COUNTS := [520, 460, 360, 480, 920, 1500, 420, 620, 360, 0]
const RESERVOIR_LEVEL := 987.0

const ISLANDS := [
	Vector4(-980.0, -36600.0, 310.0, 78.0),
	Vector4(1040.0, -36250.0, 360.0, 104.0),
	Vector4(-1420.0, -35300.0, 300.0, 64.0),
	Vector4(1320.0, -37150.0, 260.0, 54.0),
]

const TERRAIN_X_MIN := -1500.0
const TERRAIN_X_MAX := 1500.0
const TERRAIN_COLS := 50
const TERRAIN_ROWS := 40

var sector_nodes: Array[Node3D] = []
var checkpoint_nodes: Array[Node3D] = []
var checkpoint_rings: Array[MeshInstance3D] = []
var checkpoint_materials: Array[StandardMaterial3D] = []
var checkpoint_labels: Array[Label3D] = []
var checkpoint_positions: Array[Vector3] = []
var reached: Array[bool] = []
var colliders: Array[AABB] = []
var radar_spinner: Node3D
var aaa_turrets: Array[Node3D] = []
var aaa_lane_materials: Array[StandardMaterial3D] = []
var _materials: Dictionary = {}
var _ocean_materials: Array[ShaderMaterial] = []
var wake_sources: Array = []
var _terrain_material: ShaderMaterial
var _foliage_material: ShaderMaterial
var _glass_outer_material: ShaderMaterial
var _glass_core_material: ShaderMaterial
var _tree_mesh_cache: Dictionary = {}
var _glass_mesh: ArrayMesh
var _rng := RandomNumberGenerator.new()
var _pulse_time := 0.0


func build() -> void:
	_materials.clear()
	_ocean_materials.clear()
	wake_sources.clear()
	colliders.clear()
	reached.clear()
	for i in SECTOR_COUNT:
		reached.append(false)
		var sector := Node3D.new()
		sector.name = "Sector%02d" % (i + 1)
		add_child(sector)
		sector_nodes.append(sector)
	_terrain_material = _make_terrain_material()
	_foliage_material = _make_foliage_material()
	_glass_outer_material = _make_glass_outer_material()
	_glass_core_material = _make_glass_core_material()
	for i in SECTOR_COUNT:
		_build_sector_terrain(sector_nodes[i], i)
	Sector01.build(self, sector_nodes[0])
	Sector02.build(self, sector_nodes[1])
	Sector03.build(self, sector_nodes[2])
	Sector04.build(self, sector_nodes[3])
	Sector05.build(self, sector_nodes[4])
	Sector06.build(self, sector_nodes[5])
	Sector07.build(self, sector_nodes[6])
	Sector08.build(self, sector_nodes[7])
	Sector09.build(self, sector_nodes[8])
	Sector10.build(self, sector_nodes[9])
	for i in SECTOR_COUNT:
		_build_forest(i)
	_build_checkpoints()
	refresh_checkpoint_styles()


func _process(delta: float) -> void:
	_pulse_time += delta
	if radar_spinner != null:
		radar_spinner.rotate_y(delta * 0.55)
	for i in aaa_turrets.size():
		var turret := aaa_turrets[i]
		if turret != null:
			turret.rotation.y = float(turret.get_meta("base_yaw", 0.0)) + sin(_pulse_time * 0.45 + float(i) * 1.7) * 0.55
	for i in aaa_lane_materials.size():
		var material := aaa_lane_materials[i]
		if material != null:
			var pulse := 0.5 + 0.5 * sin(_pulse_time * 2.6 + float(i) * 1.3)
			material.emission_energy_multiplier = 1.4 + pulse * 3.0
			material.albedo_color.a = 0.16 + pulse * 0.22


func update_streaming(focus_z: float) -> void:
	if sector_nodes.is_empty():
		return
	for i in sector_nodes.size():
		var distance := absf(focus_z - sector_center_z(i))
		sector_nodes[i].visible = distance < 8200.0


func get_checkpoint_position(index: int) -> Vector3:
	if index >= 0 and index < checkpoint_positions.size():
		return checkpoint_positions[index]
	return Vector3(path_x(sector_center_z(index)), path_y(sector_center_z(index)), sector_center_z(index))


func get_jump_position(index: int) -> Vector3:
	var z := sector_center_z(index) + 330.0
	return Vector3(path_x(z), path_y(z) + 8.0, z)


func update_checkpoints(position: Vector3) -> int:
	for i in SECTOR_COUNT:
		if reached[i]:
			continue
		var center := get_checkpoint_position(i)
		if absf(position.z - center.z) < 135.0:
			var lateral := Vector2(position.x - center.x, position.y - center.y).length()
			if lateral < 360.0:
				reached[i] = true
				refresh_checkpoint_styles()
				return i
	return -1


func mark_reached_through(index: int) -> void:
	for i in mini(index, SECTOR_COUNT):
		reached[i] = true
	refresh_checkpoint_styles()


func reset_progress() -> void:
	for i in SECTOR_COUNT:
		reached[i] = false
	refresh_checkpoint_styles()


func reached_count() -> int:
	var count := 0
	for flag in reached:
		if flag:
			count += 1
	return count


func next_checkpoint_index() -> int:
	for i in SECTOR_COUNT:
		if not reached[i]:
			return i
	return -1


func point_collides(point: Vector3, radius: float = 2.4) -> bool:
	for box in colliders:
		if box.grow(radius).has_point(point):
			return true
	return false


# ---------------------------------------------------------------------------
# Route, height and biome functions
# ---------------------------------------------------------------------------

func sector_center_z(index: int) -> float:
	return Z_START - (float(index) + 0.5) * SECTOR_LENGTH


func sector_start_z(index: int) -> float:
	return Z_START - float(index) * SECTOR_LENGTH


func sector_index_for_z(z: float) -> int:
	return clampi(int(floor((Z_START - z) / SECTOR_LENGTH)), 0, SECTOR_COUNT - 1)


func path_x(z: float) -> float:
	return _path_float(PATH_X, z)


func path_y(z: float) -> float:
	return _path_float(PATH_Y, z)


func _path_float(values: Array, z: float) -> float:
	var t := clampf((Z_START - z) / SECTOR_LENGTH, 0.0, float(SECTOR_COUNT) - 0.0001)
	var index := int(floor(t))
	var fraction: float = smoothstep(0.0, 1.0, t - float(index))
	return lerpf(float(values[index]), float(values[index + 1]), fraction)


func _sector_blend(values: Array, z: float) -> float:
	var index := sector_index_for_z(z)
	var t := clampf((Z_START - z - float(index) * SECTOR_LENGTH) / SECTOR_LENGTH, 0.0, 1.0)
	var value: float = float(values[index])
	if t < 0.18 and index > 0:
		value = lerpf(float(values[index - 1]), value, smoothstep(0.0, 0.18, t))
	elif t > 0.82 and index < SECTOR_COUNT - 1:
		value = lerpf(value, float(values[index + 1]), smoothstep(0.82, 1.0, t))
	return value


func _rect_mask(x: float, z: float, min_x: float, max_x: float, min_z: float, max_z: float, feather: float) -> float:
	var mx := smoothstep(min_x - feather, min_x + feather, x) * (1.0 - smoothstep(max_x - feather, max_x + feather, x))
	var mz := smoothstep(min_z - feather, min_z + feather, z) * (1.0 - smoothstep(max_z - feather, max_z + feather, z))
	return mx * mz


func _hash2(ix: int, iz: int, seed_value: int) -> float:
	var h: int = ix * 374761393 + iz * 668265263 + seed_value * 1442695041
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0


func _value_noise(x: float, z: float, seed_value: int) -> float:
	var x0 := int(floor(x))
	var z0 := int(floor(z))
	var tx := x - float(x0)
	var tz := z - float(z0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	tz = tz * tz * (3.0 - 2.0 * tz)
	var a := _hash2(x0, z0, seed_value)
	var b := _hash2(x0 + 1, z0, seed_value)
	var c := _hash2(x0, z0 + 1, seed_value)
	var d := _hash2(x0 + 1, z0 + 1, seed_value)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz) * 2.0 - 1.0


func _fbm(x: float, z: float, seed_value: int) -> float:
	var total := 0.0
	var amplitude := 0.55
	var frequency := 1.0
	for octave in 4:
		total += _value_noise(x * frequency, z * frequency, seed_value + octave * 37) * amplitude
		frequency *= 2.03
		amplitude *= 0.5
	return total


func get_height(x: float, z: float) -> float:
	if z < -34050.0:
		var floor_h := -46.0 + _fbm(x * 0.004, z * 0.004, 11) * 9.0
		for island in ISLANDS:
			var dx: float = x - island.x
			var dz: float = z - island.y
			var radius: float = island.z
			var peak: float = island.w
			var dist := sqrt(dx * dx + dz * dz) / radius
			var bump := exp(-dist * dist * 2.7) + 0.32 * exp(-pow(absf(dx) * 0.7 + absf(dz), 2.0) / (radius * radius) * 3.0)
			floor_h = maxf(floor_h, -46.0 + (peak + 46.0) * bump)
		return floor_h

	var index := sector_index_for_z(z)
	var px := path_x(z)
	var py := path_y(z)
	var width := _sector_blend(WIDTHS, z)
	var wall_height := _sector_blend(WALLS, z)
	var distance := absf(x - px)
	var broad := _fbm(x * 0.0021 + 3.1, z * 0.0021 - 1.7, 17)
	var detail := _fbm(x * 0.0087 - 4.0, z * 0.0087 + 2.0, 29)
	var valley_floor := py - 175.0 + broad * 13.0 + detail * 4.0
	var wall_t := smoothstep(width * 0.40, width + 420.0, distance)
	var wall_boost := wall_t * wall_height + wall_t * detail * 150.0 + pow(wall_t, 2.2) * 280.0
	wall_boost += wall_t * _fbm(x * 0.0052, z * 0.0052, 41) * 210.0
	var height := valley_floor + wall_boost

	if index == 0:
		var mask := _rect_mask(x, z, -125.0, 130.0, -2600.0, 340.0, 45.0)
		height = lerpf(height, AIRFIELD_TERRAIN_Y, mask)
	elif index == 3:
		var reservoir_mask := _rect_mask(x, z, px - 150.0, px + 150.0, -12940.0, -11150.0, 40.0)
		reservoir_mask *= 1.0 - smoothstep(0.30, 0.65, distance / maxf(width, 1.0))
		height = lerpf(height, 978.0, reservoir_mask)
	elif index == 6:
		var pad_mask := _rect_mask(x, z, -265.0, 265.0, -25410.0, -23390.0, 55.0)
		height = lerpf(height, AIRBASE_PAD_Y, pad_mask)
	elif index == 7:
		var citadel_x := path_x(sector_center_z(7)) - 260.0
		var hill_mask := _rect_mask(x, z, citadel_x - 185.0, citadel_x + 185.0, sector_center_z(7) - 225.0, sector_center_z(7) + 225.0, 85.0)
		height = lerpf(height, FORTRESS_PAD_Y, hill_mask)
	elif index == 8:
		var city_mask := _rect_mask(x, z, -435.0, 435.0, -33225.0, -30950.0, 75.0)
		height = lerpf(height, 6.0, city_mask)
	return height


func terrain_color(x: float, z: float, height: float, dhdx: float, dhdz: float) -> Color:
	var slope := sqrt(dhdx * dhdx + dhdz * dhdz)
	var index := sector_index_for_z(z)
	var py := path_y(z)
	var snow_offset := _sector_blend(SNOWLINE, z)
	var snow := clampf((height - (py + snow_offset)) / 110.0, 0.0, 1.0)
	snow = clampf(snow + snow * 0.32 * _fbm(x * 0.011, z * 0.011, 55), 0.0, 1.0)
	var rock_slope := clampf((slope - 0.52) / 0.72, 0.0, 1.0)
	var px := path_x(z)
	var width := _sector_blend(WIDTHS, z)
	var distance := absf(x - px)
	var ice_amount := _sector_blend(ICE_ZONES, z)
	var ice := 0.0
	if ice_amount > 0.001:
		var ice_band := 1.0 - smoothstep(width * 0.18, width * 0.66, distance)
		ice = clampf(ice_amount * ice_band * (1.0 - snow * 0.25) * (0.72 + 0.28 * _fbm(x * 0.02, z * 0.02, 83)), 0.0, 1.0)

	if z < -34050.0:
		var island_veg := clampf((height - 3.0) / 26.0, 0.0, 1.0) * (1.0 - rock_slope * 0.7) * 0.75
		var island_rock := clampf(1.0 - island_veg, 0.05, 1.0)
		return Color(0.0, island_veg, 0.0, island_rock)

	var vegetation_amount := _sector_blend(VEGETATION, z)
	var vegetation_noise := clampf(0.64 + 0.5 * _fbm(x * 0.006 + 8.0, z * 0.006 - 2.0, 71), 0.0, 1.0)
	var veg := clampf(vegetation_amount * vegetation_noise * (1.0 - snow * 1.08) * (1.0 - clampf((slope - 0.48) / 0.55, 0.0, 1.0)), 0.0, 1.0)
	var snow_rock := snow * (1.0 - rock_slope * 0.72)
	var rock := clampf(rock_slope + (1.0 - snow_rock) * (1.0 - veg) * (1.0 - ice) * 0.82, 0.0, 1.0)
	if height > py + snow_offset + 340.0:
		rock = maxf(rock, 0.55)
		snow_rock *= 0.35
	veg *= 1.0 - snow_rock * 0.45
	if index == 8 and height < 12.0:
		return Color(0.0, 0.10 + veg * 0.25, 0.0, 0.90)
	return Color(maxf(snow_rock, 0.0), maxf(veg, 0.0), maxf(ice, 0.0), maxf(rock, 0.001))


func snow_at(x: float, z: float) -> float:
	if z < -34050.0:
		return 0.0
	var height := get_height(x, z)
	if height < -10.0:
		return 0.0
	var eps := 6.0
	var dhdx := (get_height(x + eps, z) - get_height(x - eps, z)) / (2.0 * eps)
	var dhdz := (get_height(x, z + eps) - get_height(x, z - eps)) / (2.0 * eps)
	var mask := terrain_color(x, z, height, dhdx, dhdz)
	var total := maxf(mask.r + mask.g + mask.b + mask.a, 0.001)
	return clampf(mask.r / total, 0.0, 1.0)


# ---------------------------------------------------------------------------
# Shaders
# ---------------------------------------------------------------------------

func _make_terrain_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, local.x), mix(c, d, local.x), local.y) * 2.0 - 1.0;
}

float fbm2(vec2 p) {
	float total = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		total += noise2(p) * amp;
		p *= 2.04;
		amp *= 0.5;
	}
	return total;
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 mask = COLOR;
	float total = max(mask.r + mask.g + mask.b + mask.a, 0.001);
	float macro = fbm2(world_pos.xz * 0.018);
	float fine = noise2(world_pos.xz * 0.13);
	float strata = noise2(vec2(world_pos.x * 0.02 + world_pos.z * 0.02, world_pos.y * 0.16));

	vec3 rock_col = mix(vec3(0.19, 0.18, 0.17), vec3(0.39, 0.36, 0.32), clamp(0.5 + strata * 0.65 + macro * 0.3, 0.0, 1.0));
	vec3 snow_col = mix(vec3(0.76, 0.83, 0.92), vec3(0.96, 0.98, 1.0), clamp(0.55 + fine * 0.25 + macro * 0.2, 0.0, 1.0));
	vec3 veg_col = mix(vec3(0.035, 0.10, 0.035), vec3(0.16, 0.26, 0.09), clamp(0.5 + macro * 0.55 + fine * 0.2, 0.0, 1.0));
	vec3 ice_col = mix(vec3(0.16, 0.42, 0.62), vec3(0.58, 0.84, 0.96), clamp(0.5 + fine * 0.35 + macro * 0.25, 0.0, 1.0));

	vec3 albedo = (snow_col * mask.r + veg_col * mask.g + ice_col * mask.b + rock_col * mask.a) / total;
	ALBEDO = albedo;
	float rough = (0.62 * mask.r + 0.94 * mask.g + 0.12 * mask.b + 0.84 * mask.a) / total;
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.24 + 0.42 * mask.b;

	vec2 p = world_pos.xz * 0.16;
	float bump_x = noise2(p + vec2(0.06, 0.0)) - noise2(p - vec2(0.06, 0.0));
	float bump_z = noise2(p + vec2(0.0, 0.06)) - noise2(p - vec2(0.0, 0.06));
	NORMAL = normalize(NORMAL + vec3(bump_x, bump_z, 0.0) * 0.22);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _make_foliage_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

void vertex() {
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float wind = sin(TIME * 1.55 + world_origin.x * 0.045 + world_origin.z * 0.06) * 0.55
		+ sin(TIME * 2.4 + world_origin.z * 0.11) * 0.25;
	VERTEX.x += wind * COLOR.a * 0.42;
	VERTEX.z += cos(TIME * 1.3 + world_origin.x * 0.05) * COLOR.a * 0.28;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float snowness = smoothstep(0.42, 0.62, (base.r + base.g + base.b) / 3.0 - 0.16);
	ALBEDO = base * (0.90 + 0.10 * sin(TIME * 0.7 + VERTEX.x * 0.5));
	ROUGHNESS = mix(0.9, 0.48, snowness);
	METALLIC = 0.0;
	SPECULAR = mix(0.16, 0.42, snowness);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _make_glass_outer_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always;

uniform vec3 crystal_color : source_color = vec3(0.30, 0.76, 0.95);
uniform vec3 rim_color : source_color = vec3(0.78, 0.95, 1.0);

void fragment() {
	vec3 view = normalize(VIEW);
	float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), view)), 2.4);
	float bands = 0.5 + 0.5 * sin(VERTEX.y * 2.2 + TIME * 0.9);
	ALBEDO = mix(crystal_color, rim_color, fresnel * 0.7);
	METALLIC = 0.28;
	ROUGHNESS = 0.06;
	SPECULAR = 0.85;
	EMISSION = crystal_color * (0.22 + fresnel * 1.05 + bands * 0.10);
	ALPHA = clamp(0.34 + fresnel * 0.42 + bands * 0.05, 0.0, 0.9);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _make_glass_core_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec3 core_color : source_color = vec3(0.62, 0.94, 1.0);

void fragment() {
	float pulse = 0.78 + 0.22 * sin(TIME * 2.1 + VERTEX.y * 0.9);
	ALBEDO = core_color * 1.6 * pulse;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _flow_material(deep: Color, foam: Color, speed: float = 0.35, emission: float = 0.06) -> ShaderMaterial:
	var key := "flow:%s:%s:%.2f:%.2f" % [deep.to_html(), foam.to_html(), speed, emission]
	if _materials.has(key):
		return _materials[key]
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

uniform vec3 deep_color : source_color;
uniform vec3 foam_color : source_color;
uniform float flow_speed = 0.35;
uniform float emission_energy = 0.06;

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

void fragment() {
	vec2 uv = UV;
	vec2 flow = vec2(0.0, -TIME * flow_speed);
	float n1 = noise2(uv * vec2(9.0, 24.0) + flow * 3.0);
	float n2 = noise2(uv * vec2(22.0, 46.0) + flow * 5.2 + vec2(3.7, 1.4));
	float streak = smoothstep(0.58, 0.9, n1 * 0.62 + n2 * 0.48);
	float edge = 1.0 - smoothstep(0.30, 0.5, abs(uv.x - 0.5));
	float foam = clamp(streak * 0.65 + edge * 0.34, 0.0, 1.0);
	vec3 color = mix(deep_color, foam_color, foam);
	ALBEDO = color;
	ROUGHNESS = mix(0.10, 0.42, foam);
	METALLIC = 0.05;
	SPECULAR = 0.55;
	EMISSION = color * emission_energy;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("deep_color", deep)
	material.set_shader_parameter("foam_color", foam)
	material.set_shader_parameter("flow_speed", speed)
	material.set_shader_parameter("emission_energy", emission)
	_materials[key] = material
	return material


func _ocean_material(deep: Color, shallow: Color, foam: Color, speed: float = 0.35, emission: float = 0.0) -> ShaderMaterial:
	var key := "ocean:%s:%s:%s:%.2f:%.3f" % [deep.to_html(), shallow.to_html(), foam.to_html(), speed, emission]
	if _materials.has(key):
		return _materials[key]
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;

uniform vec3 deep_color : source_color = vec3(0.012, 0.095, 0.128);
uniform vec3 shallow_color : source_color = vec3(0.065, 0.34, 0.36);
uniform vec3 foam_color : source_color = vec3(0.88, 0.93, 0.95);
uniform vec3 horizon_color : source_color = vec3(0.57, 0.715, 0.86);
uniform vec3 zenith_color : source_color = vec3(0.04, 0.145, 0.36);
uniform vec3 sun_color : source_color = vec3(1.0, 0.89, 0.74);
uniform vec3 sun_direction = vec3(-0.657, 0.270, -0.704);
uniform vec3 haze_color : source_color = vec3(0.57, 0.715, 0.86);
uniform float haze_density = 0.000032;
uniform float wave_speed = 0.35;
uniform float emission_energy = 0.0;
uniform float wave_displacement = 0.0;
uniform float zone_max_z = 1000000.0;
uniform int water_quality = 2;
uniform int ship_count = 0;
uniform vec4 ship_a[16];
uniform vec4 ship_b[16];

varying vec3 world_pos;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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

vec2 warp(vec2 p, float t) {
	return p + vec2(sin(p.y * 0.011 + t * 0.60), cos(p.x * 0.013 - t * 0.48)) * 14.0
		+ vec2(sin(p.y * 0.045 - t * 0.90), cos(p.x * 0.052 + t * 0.80)) * 3.5;
}

float patch_amp(vec2 p) {
	float a = 0.55 + 0.50 * noise2(p * 0.011 + vec2(3.1, 7.7)) + 0.35 * noise2(p * 0.037 + vec2(11.0, 2.0));
	return clamp(a, 0.35, 1.25);
}

float swell_h(vec2 p, vec2 dir, float k, float amp, float w, float t) {
	return amp * sin(dot(p, dir) * k + t * w);
}

vec2 swell_s(vec2 p, vec2 dir, float k, float amp, float w, float t) {
	return dir * (amp * k * cos(dot(p, dir) * k + t * w));
}

float swell_height(vec2 p, float t) {
	vec2 wp = warp(p, t);
	float patch = patch_amp(p);
	float h = 0.0;
	h += swell_h(wp, normalize(vec2(0.86, 0.51)), 0.040, 0.90, 0.63, t);
	h += swell_h(wp, normalize(vec2(-0.42, 0.90)), 0.029, 1.00, 0.53, t + 1.7) * (0.62 + 0.38 * patch);
	h += swell_h(wp, normalize(vec2(0.25, -0.97)), 0.056, 0.58, 0.74, t + 4.1);
	h += swell_h(wp, normalize(vec2(-0.93, -0.37)), 0.078, 0.42, 0.87, t + 2.3) * patch;
	h += swell_h(wp, normalize(vec2(0.68, 0.73)), 0.165, 0.22, 1.27, t + 0.6) * patch;
	return h;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wave_displacement > 0.001) {
		float cam_dist = length(wp.xz - (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz);
		float env = 1.0 / (1.0 + cam_dist * 0.0018);
		float t = TIME * wave_speed * 3.0;
		VERTEX.y += swell_height(wp.xz, t) * env * wave_displacement;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (world_pos.z > zone_max_z) {
		discard;
	}
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 to_cam = cam - world_pos;
	float dist = length(to_cam);
	vec3 view_dir = to_cam / max(dist, 0.001);
	vec2 p = world_pos.xz;
	float t = TIME * wave_speed * 3.0;
	vec2 wp = warp(p, t);
	float patch = patch_amp(p);

	float f_s = 1.0 / (1.0 + dist * 0.00016);
	float f_h = 1.0 / (1.0 + dist * 0.00008);

	vec2 slope = vec2(0.0);
	float height = 0.0;
	vec2 d1 = normalize(vec2(0.86, 0.51));
	slope += swell_s(wp, d1, 0.040, 0.90, 0.63, t) * f_s;
	height += swell_h(wp, d1, 0.040, 0.90, 0.63, t) * f_h;
	vec2 d2 = normalize(vec2(-0.42, 0.90));
	float p2 = 0.62 + 0.38 * patch;
	slope += swell_s(wp, d2, 0.029, 1.00, 0.53, t + 1.7) * f_s * p2;
	height += swell_h(wp, d2, 0.029, 1.00, 0.53, t + 1.7) * f_h * p2;
	vec2 d3 = normalize(vec2(0.25, -0.97));
	slope += swell_s(wp, d3, 0.056, 0.58, 0.74, t + 4.1) * f_s;
	height += swell_h(wp, d3, 0.056, 0.58, 0.74, t + 4.1) * f_h;
	vec2 d4 = normalize(vec2(-0.93, -0.37));
	slope += swell_s(wp, d4, 0.078, 0.42, 0.87, t + 2.3) * f_s * patch;
	height += swell_h(wp, d4, 0.078, 0.42, 0.87, t + 2.3) * f_h * patch;

	vec2 d5 = normalize(vec2(0.68, 0.73));
	slope += swell_s(wp, d5, 0.165, 0.22, 1.27, t + 0.6) * f_s * patch;
	height += swell_h(wp, d5, 0.165, 0.22, 1.27, t + 0.6) * f_h * patch;

	vec2 d6 = normalize(vec2(-0.80, 0.60));
	vec2 d7 = normalize(vec2(0.94, -0.34));
	float f_m = 1.0 / (1.0 + dist * 0.00065);
	slope += swell_s(wp, d6, 0.245, 0.16, 1.55, t + 3.3) * f_m * patch;
	slope += swell_s(wp, d7, 0.360, 0.10, 1.88, t + 5.2) * f_m * patch;
	height += swell_h(wp, d6, 0.245, 0.16, 1.55, t + 3.3) * f_h * patch;

	// Fine wind ripples with a slow drift and a high-frequency warp.
	float f_f = 1.0 / (1.0 + dist * 0.0045);
	vec2 cp = p + vec2(sin(p.y * 0.13 + t * 1.1), cos(p.x * 0.11 - t * 0.9)) * 1.6;
	slope += swell_s(cp, normalize(vec2(0.68, 0.73)), 0.78, 0.032, 2.77, t + 1.1) * f_f * patch;
	slope += swell_s(cp, normalize(vec2(-0.80, 0.60)), 1.25, 0.019, 3.50, t + 2.7) * f_f * patch;
	slope += swell_s(cp, normalize(vec2(0.94, -0.34)), 1.90, 0.010, 4.32, t + 0.3) * f_f * patch;
	if (water_quality >= 2) {
		slope += swell_s(cp, normalize(vec2(0.33, 0.94)), 2.90, 0.006, 5.33, t + 4.4) * f_f * patch;
		slope += swell_s(cp, normalize(vec2(-0.60, -0.80)), 4.10, 0.004, 6.34, t + 2.9) * f_f * patch;
		vec2 q = p * 0.48 + vec2(t * 0.85, -t * 0.60);
		float e = 0.35;
		float n0 = noise2(q);
		vec2 ng = vec2(noise2(q + vec2(e, 0.0)) - n0, noise2(q + vec2(0.0, e)) - n0) / e;
		slope += ng * 0.055 * f_f * patch;
	}
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	float ndv = clamp(dot(n, view_dir), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	vec3 sun_dir = normalize(sun_direction);
	float ndl = max(dot(n, sun_dir), 0.0);
	float wave_energy = clamp(length(slope) * 1.25, 0.0, 1.0);

	// Deep water body with translucent teal lift on crests facing the sun.
	float crest = smoothstep(0.22, 0.95, wave_energy);
	float hlift = smoothstep(-0.8, 1.9, height);
	vec3 body = mix(deep_color, shallow_color, clamp(0.10 + crest * 0.62 + hlift * 0.28, 0.0, 1.0));
	body *= 0.68 + 0.46 * ndl;
	body += shallow_color * (0.07 + crest * 0.24) * (0.35 + 0.65 * ndl);

	// Sky reflection: pale at grazing angles, deeper blue overhead.
	vec3 refl = reflect(-view_dir, n);
	float up = clamp(refl.y, 0.0, 1.0);
	vec3 sky_ref = mix(horizon_color, zenith_color, pow(up, 0.42));
	float sdot = max(dot(refl, sun_dir), 0.0);
	sky_ref += sun_color * (pow(sdot, 180.0) * 0.75 + pow(sdot, 22.0) * 0.10);
	vec3 col = mix(body, sky_ref, fresnel);

	// Sun glitter: a broad warm sheen plus tight sparkling facets.
	vec3 half_dir = normalize(view_dir + sun_dir);
	float ndh = max(dot(n, half_dir), 0.0);
	float spark = 0.50 + 0.95 * noise2(p * 1.7 + vec2(t * 2.1, -t * 1.4));
	float glint = pow(ndh, 320.0) * 2.6 * spark + pow(ndh, 72.0) * 0.40 + pow(ndh, 16.0) * 0.055;
	float glint_fade = 1.0 / (1.0 + dist * 0.0011);
	col += sun_color * glint * (0.35 + 0.65 * fresnel) * (0.35 + 0.65 * glint_fade);

	// Sparse whitecaps on steep crests.
	float cap_noise = noise2(p * 0.37 + vec2(t * 0.35, -t * 0.22)) * 0.65 + noise2(p * 1.13 + vec2(-t * 0.5, t * 0.4)) * 0.35;
	float cap_crest = smoothstep(0.42, 0.80, height / 1.6) * smoothstep(0.45, 0.72, wave_energy);
	float cap = smoothstep(0.30, 0.72, cap_crest * (0.35 + 0.95 * cap_noise));
	cap *= 1.0 - smoothstep(2200.0, 6500.0, dist);
	float foam = cap * 0.62;

	// Hull waterline foam and trailing wakes for the fleet.
	for (int i = 0; i < 16; i++) {
		if (i >= ship_count) { break; }
		vec4 a = ship_a[i];
		vec4 b = ship_b[i];
		vec2 rel = p - a.xy;
		vec2 fwd = a.zw;
		float reach = b.x * 6.5 + 150.0;
		float max_r = reach + b.x + 6.0;
		if (dot(rel, rel) > max_r * max_r) { continue; }
		float along = dot(rel, fwd);
		float side = dot(rel, vec2(-fwd.y, fwd.x));
		float strength = b.z;
		float e = length(vec2(along / (b.x * 1.04 + 3.0), side / (b.y * 1.08 + 1.2)));
		float lap = noise2(p * 0.55 + vec2(t * 0.6, -t * 0.4));
		float collar = (1.0 - smoothstep(1.03, 1.32, e)) * (0.35 + 0.65 * lap);
		float age = -b.x - along;
		float wake_foam = 0.0;
		if (age > -2.0 && age < reach) {
			float age_c = max(age, 0.0);
			float spread = b.y * 0.55 + age_c * 0.105;
			float arm_w = 1.6 + age_c * 0.020;
			float arm = exp(-pow((abs(side) - spread) / arm_w, 2.0));
			float core_w = b.y * 0.62 + age_c * 0.045;
			float core = (1.0 - smoothstep(0.0, core_w, abs(side))) * exp(-age_c / (b.x * 1.1 + 45.0));
			vec2 nq = vec2(side * 0.09, age_c * 0.035 - t * 0.85);
			float wn = noise2(nq) * 0.58 + noise2(nq * 2.7 + vec2(5.3, 1.9 - t * 0.55)) * 0.42;
			float fine = noise2(nq * 6.5 + vec2(1.7, 3.1 - t * 1.3));
			float patchy = smoothstep(0.30, 0.72, wn) * (0.45 + 0.55 * smoothstep(0.25, 0.75, fine));
			float fade = smoothstep(-2.0, 6.0, age) * (1.0 - smoothstep(reach * 0.35, reach * 0.95, age_c));
			wake_foam = clamp((arm * (0.20 + 0.42 * patchy) + core * (0.30 + 0.42 * wn)) * strength, 0.0, 0.80) * fade;
		}
		foam = max(foam, max(collar * strength, wake_foam));
	}
	foam = clamp(foam, 0.0, 1.0);
	vec3 foam_col = foam_color * (0.62 + 0.32 * ndl);
	col = mix(col, foam_col, foam);

	// Distance haze matching the environment fog and sky horizon.
	vec3 rd = -view_dir;
	float haze = 1.0 - exp(-dist * haze_density);
	float sun_az = pow(max(dot(rd, sun_dir), 0.0), 6.0);
	vec3 hz = mix(haze_color, mix(haze_color, sun_color, 0.55), sun_az * 0.6);
	col = mix(col, hz, haze);

	ALBEDO = col * (1.0 + emission_energy);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("deep_color", deep)
	material.set_shader_parameter("shallow_color", shallow)
	material.set_shader_parameter("foam_color", foam)
	material.set_shader_parameter("wave_speed", speed)
	material.set_shader_parameter("emission_energy", emission)
	_ocean_materials.append(material)
	_materials[key] = material
	return material


func _ship_material(paint: Color, rust_strength: float = 1.0) -> ShaderMaterial:
	var key := "ship:%s:%.2f" % [paint.to_html(), rust_strength]
	if _materials.has(key):
		return _materials[key]
	var shader := Shader.new()
	shader.code = """
shader_type spatial;

uniform vec3 paint_color : source_color = vec3(0.42, 0.46, 0.48);
uniform float rust_strength = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;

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
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = world_pos;
	vec3 n = normalize(world_normal);
	float horizontal = smoothstep(0.55, 0.8, abs(n.y));
	float along = abs(n.x) > abs(n.z) ? p.z : p.x;
	float height = p.y;

	// Uneven sun-bleached paint.
	float patina = noise2(vec2(along * 0.33, height * 0.85)) * 0.6
		+ noise2(vec2(along * 1.05 + 5.0, height * 2.4)) * 0.4;
	vec3 albedo = paint_color * (0.82 + patina * 0.32);

	// Welded plate seams and rivet rows.
	float seam_v = 1.0 - smoothstep(0.0, 0.05, abs(fract(along / 4.6 + 0.5) - 0.5) * 4.6);
	float seam_h = 1.0 - smoothstep(0.0, 0.045, abs(fract(height / 2.3 + 0.5) - 0.5) * 2.3);
	float vertical_mask = 1.0 - horizontal * 0.80;
	float seams = max(seam_v * 0.85, seam_h * 0.65) * vertical_mask;
	float rivet_x = abs(fract(along / 0.42 + 0.5) - 0.5) * 0.42;
	float rivet_y = abs(fract(height / 2.3 + 0.5) - 0.5) * 2.3 - 0.11;
	float rivet = (1.0 - smoothstep(0.032, 0.065, length(vec2(rivet_x, rivet_y)))) * vertical_mask;
	albedo *= 1.0 - seams * 0.30 - rivet * 0.22;

	// Salt crust streaks running down from the upper decks.
	float salt_n = noise2(vec2(along * 1.7 + 11.0, height * 0.11));
	float salt = smoothstep(0.58, 0.85, salt_n) * (1.0 - horizontal * 0.7)
		* smoothstep(3.0, 9.0, height) * (1.0 - smoothstep(17.0, 26.0, height));
	albedo = mix(albedo, vec3(0.64, 0.68, 0.69), salt * 0.24 * rust_strength);

	// Muted rust band along the waterline with irregular streaks bleeding upward.
	float wet_band = 1.0 - smoothstep(0.55, 2.3, height);
	float streak = noise2(vec2(along * 1.9, height * 0.24)) * 0.6
		+ noise2(vec2(along * 5.2 + 2.0, height * 0.5)) * 0.4;
	float patch_mask = smoothstep(0.34, 0.68, noise2(vec2(along * 0.42, 4.0)));
	float streak_up = smoothstep(0.60, 0.86, streak) * (1.0 - smoothstep(0.8, 5.8, height)) * patch_mask;
	float rust = clamp(wet_band * (0.25 + 0.75 * streak) * 0.70 + streak_up * 0.55, 0.0, 1.0);
	rust = clamp(rust * rust_strength * 0.72, 0.0, 1.0) * (1.0 - horizontal * 0.6);
	vec3 rust_col = mix(vec3(0.165, 0.075, 0.038), vec3(0.27, 0.125, 0.06),
		noise2(vec2(along * 5.5, height * 1.9)));
	albedo = mix(albedo, rust_col, rust);

	// Dark boot-topping stripe at the waterline.
	float boot = (1.0 - smoothstep(0.72, 0.95, height)) * (1.0 - horizontal);
	albedo = mix(albedo, vec3(0.028, 0.032, 0.038), boot * 0.88);

	ALBEDO = albedo;
	METALLIC = 0.12 * (1.0 - rust);
	ROUGHNESS = clamp(0.72 + patina * 0.16 + rust * 0.14 - salt * 0.05, 0.46, 0.96);
	SPECULAR = 0.32;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("paint_color", paint)
	material.set_shader_parameter("rust_strength", rust_strength)
	_materials[key] = material
	return material


# ---------------------------------------------------------------------------
# Terrain mesh
# ---------------------------------------------------------------------------

func _build_sector_terrain(sector: Node3D, index: int) -> void:
	var cols := TERRAIN_COLS + 1
	var rows := TERRAIN_ROWS + 1
	var step_x := (TERRAIN_X_MAX - TERRAIN_X_MIN) / float(TERRAIN_COLS)
	var step_z := SECTOR_LENGTH / float(TERRAIN_ROWS)
	var z_top := sector_start_z(index)
	var heights := PackedFloat32Array()
	heights.resize(cols * rows)
	for r in rows:
		var z := z_top - float(r) * step_z
		for c in cols:
			var x := lerpf(TERRAIN_X_MIN, TERRAIN_X_MAX, float(c) / float(TERRAIN_COLS))
			heights[r * cols + c] = get_height(x, z)

	var normals: Array[Vector3] = []
	var colors: Array[Color] = []
	normals.resize(cols * rows)
	colors.resize(cols * rows)
	for r in rows:
		var z := z_top - float(r) * step_z
		for c in cols:
			var x := lerpf(TERRAIN_X_MIN, TERRAIN_X_MAX, float(c) / float(TERRAIN_COLS))
			var h: float = heights[r * cols + c]
			var c_left := maxi(c - 1, 0)
			var c_right := mini(c + 1, cols - 1)
			var r_up := maxi(r - 1, 0)
			var r_down := mini(r + 1, rows - 1)
			var dhdx: float = (heights[r * cols + c_right] - heights[r * cols + c_left]) / (float(c_right - c_left) * step_x)
			var dhdz: float = (heights[r_up * cols + c] - heights[r_down * cols + c]) / (float(r_down - r_up) * step_z)
			var idx := r * cols + c
			normals[idx] = Vector3(-dhdx, 1.0, -dhdz).normalized()
			colors[idx] = terrain_color(x, z, h, dhdx, dhdz)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rows - 1:
		var z_a := z_top - float(r) * step_z
		var z_b := z_a - step_z
		for c in cols - 1:
			var x_a := lerpf(TERRAIN_X_MIN, TERRAIN_X_MAX, float(c) / float(TERRAIN_COLS))
			var x_b := x_a + step_x
			var ia := r * cols + c
			var ib := ia + 1
			var ic := (r + 1) * cols + c
			var id := ic + 1
			_add_terrain_vertex(st, Vector3(x_a, heights[ia], z_a), normals[ia], colors[ia])
			_add_terrain_vertex(st, Vector3(x_a, heights[ic], z_b), normals[ic], colors[ic])
			_add_terrain_vertex(st, Vector3(x_b, heights[ib], z_a), normals[ib], colors[ib])
			_add_terrain_vertex(st, Vector3(x_b, heights[ib], z_a), normals[ib], colors[ib])
			_add_terrain_vertex(st, Vector3(x_a, heights[ic], z_b), normals[ic], colors[ic])
			_add_terrain_vertex(st, Vector3(x_b, heights[id], z_b), normals[id], colors[id])
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Terrain"
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = _terrain_material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sector.add_child(mesh_instance)


func _add_terrain_vertex(st: SurfaceTool, position: Vector3, normal: Vector3, color: Color) -> void:
	st.set_normal(normal)
	st.set_color(color)
	st.add_vertex(position)


# ---------------------------------------------------------------------------
# Geometry and material helpers
# ---------------------------------------------------------------------------

func _mat(
	color: Color,
	metallic: float = 0.08,
	roughness: float = 0.72,
	emission: Color = Color(0.0, 0.0, 0.0, 1.0),
	emission_energy: float = 0.0,
	alpha: float = 1.0,
	unshaded: bool = false,
	double_sided: bool = false
) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f|%.2f|%s|%s" % [
		color.to_html(), metallic, roughness, emission.to_html(), emission_energy, alpha, str(unshaded), str(double_sided)
	]
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.metallic = metallic
	material.roughness = roughness
	if alpha < 0.999:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.001:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = emission_energy
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if double_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material


func _mesh_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.material_override = material
	instance.position = pos
	instance.rotation_degrees = rot_deg
	parent.add_child(instance)
	return instance


func _to_material(color_or_material: Variant, metallic: float = 0.08, roughness: float = 0.72) -> Material:
	if color_or_material is Material:
		return color_or_material
	return _mat(color_or_material as Color, metallic, roughness)


func _pbox(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	color: Variant,
	metallic: float = 0.08,
	roughness: float = 0.72,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	return _mesh_box(parent, node_name, pos, size, _to_material(color, metallic, roughness), rot_deg)


func _mesh_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	material: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	top_radius: float = -1.0,
	radial: int = 12
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = radius
	cyl.top_radius = radius if top_radius < 0.0 else top_radius
	cyl.height = height
	cyl.radial_segments = radial
	cyl.rings = 1
	instance.mesh = cyl
	instance.material_override = material
	instance.position = pos
	instance.rotation_degrees = rot_deg
	parent.add_child(instance)
	return instance


func _pcyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	color: Variant,
	metallic: float = 0.1,
	roughness: float = 0.62,
	rot_deg: Vector3 = Vector3.ZERO,
	top_radius: float = -1.0,
	radial: int = 12
) -> MeshInstance3D:
	return _mesh_cyl(parent, node_name, pos, radius, height, _to_material(color, metallic, roughness), rot_deg, top_radius, radial)


func _mesh_sphere(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	material: Material,
	scale: Vector3 = Vector3.ONE,
	radial: int = 16
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = radial
	sphere.rings = maxi(4, radial / 2)
	instance.mesh = sphere
	instance.material_override = material
	instance.position = pos
	instance.scale = scale
	parent.add_child(instance)
	return instance


func _psphere(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	color: Variant,
	metallic: float = 0.08,
	roughness: float = 0.5,
	scale: Vector3 = Vector3.ONE,
	radial: int = 16
) -> MeshInstance3D:
	return _mesh_sphere(parent, node_name, pos, radius, _to_material(color, metallic, roughness), scale, radial)


func _mesh_prism(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var prism := PrismMesh.new()
	prism.size = size
	instance.mesh = prism
	instance.material_override = material
	instance.position = pos
	instance.rotation_degrees = rot_deg
	parent.add_child(instance)
	return instance


func _pprism(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	color: Variant,
	metallic: float = 0.05,
	roughness: float = 0.75,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	return _mesh_prism(parent, node_name, pos, size, _to_material(color, metallic, roughness), rot_deg)


func _beam(parent: Node3D, node_name: String, a: Vector3, b: Vector3, radius: float, material: Material, radial: int = 6) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = radius
	cyl.top_radius = radius
	cyl.height = maxf(a.distance_to(b), 0.01)
	cyl.radial_segments = radial
	cyl.rings = 1
	instance.mesh = cyl
	instance.material_override = material
	var direction := (b - a).normalized()
	instance.transform = Transform3D(Basis(Quaternion(Vector3.UP, direction)), (a + b) * 0.5)
	parent.add_child(instance)
	return instance


func _pbeam(parent: Node3D, node_name: String, a: Vector3, b: Vector3, radius: float, color: Variant, metallic: float = 0.25, roughness: float = 0.55) -> MeshInstance3D:
	return _beam(parent, node_name, a, b, radius, _to_material(color, metallic, roughness), 6)


func _label3d(
	parent: Node3D,
	text: String,
	pos: Vector3,
	pixel_size: float,
	color: Color,
	rot_deg: Vector3 = Vector3.ZERO,
	billboard: bool = false,
	font_size: int = 64
) -> Label3D:
	var label := Label3D.new()
	label.name = "Label"
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.shaded = false
	label.double_sided = true
	label.no_depth_test = not billboard
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	label.outline_size = 10
	label.outline_modulate = Color(0.02, 0.03, 0.05, 0.9)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = pos
	label.rotation_degrees = rot_deg
	if billboard:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	return label


func _add_collider(parent: Node3D, pos: Vector3, size: Vector3, rot_y_deg: float = 0.0) -> void:
	colliders.append(AABB(pos - size * 0.5, size))
	var body := StaticBody3D.new()
	body.name = "Collider"
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)


func _add_ribbon(
	parent: Node3D,
	node_name: String,
	z_start: float,
	z_end: float,
	segments: int,
	x_fn: Callable,
	y_fn: Callable,
	width_fn: Callable,
	material: Material
) -> MeshInstance3D:
	var count := segments + 1
	var left_points: Array[Vector3] = []
	var right_points: Array[Vector3] = []
	for i in count:
		var t := float(i) / float(segments)
		var z := lerpf(z_start, z_end, t)
		var cx := float(x_fn.call(z))
		var y := float(y_fn.call(z))
		var width := float(width_fn.call(z))
		left_points.append(Vector3(cx - width * 0.5, y, z))
		right_points.append(Vector3(cx + width * 0.5, y, z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var v0 := float(i) / float(segments)
		var v1 := float(i + 1) / float(segments)
		var l0 := left_points[i]
		var r0 := right_points[i]
		var l1 := left_points[i + 1]
		var r1 := right_points[i + 1]
		_add_uv_vertex(st, l0, 0.0, v0)
		_add_uv_vertex(st, l1, 0.0, v1)
		_add_uv_vertex(st, r0, 1.0, v0)
		_add_uv_vertex(st, r0, 1.0, v0)
		_add_uv_vertex(st, l1, 0.0, v1)
		_add_uv_vertex(st, r1, 1.0, v1)
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = st.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _add_uv_vertex(st: SurfaceTool, position: Vector3, u: float, v: float) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(u, v))
	st.add_vertex(position)


func _platform_top(cx: float, cz: float, sx: float, sz: float) -> float:
	var top := get_height(cx, cz)
	top = maxf(top, get_height(cx - sx * 0.5, cz - sz * 0.5))
	top = maxf(top, get_height(cx + sx * 0.5, cz - sz * 0.5))
	top = maxf(top, get_height(cx - sx * 0.5, cz + sz * 0.5))
	top = maxf(top, get_height(cx + sx * 0.5, cz + sz * 0.5))
	return top + 1.2


func _add_platform(parent: Node3D, node_name: String, cx: float, cz: float, sx: float, sz: float, color: Color, thickness: float = 8.0) -> float:
	var top := _platform_top(cx, cz, sx, sz)
	_pbox(parent, node_name, Vector3(cx, top - thickness * 0.5, cz), Vector3(sx, thickness, sz), color, 0.05, 0.86)
	return top


var _trunk_material: StandardMaterial3D


func _get_trunk_material() -> StandardMaterial3D:
	if _trunk_material == null:
		_trunk_material = _mat(Color(0.20, 0.13, 0.08), 0.0, 0.95)
	return _trunk_material


# ---------------------------------------------------------------------------
# Instanced vegetation and crystalline groves
# ---------------------------------------------------------------------------

func _cone_into(st: SurfaceTool, center_y: float, radius: float, height: float, sides: int, bottom_color: Color, top_color: Color) -> void:
	var apex := Vector3(0.0, center_y + height * 0.5, 0.0)
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var b0 := Vector3(cos(a0) * radius, center_y - height * 0.5, sin(a0) * radius)
		var b1 := Vector3(cos(a1) * radius, center_y - height * 0.5, sin(a1) * radius)
		st.set_color(bottom_color)
		st.add_vertex(b0)
		st.set_color(top_color)
		st.add_vertex(apex)
		st.set_color(bottom_color)
		st.add_vertex(b1)


func _blob_into(st: SurfaceTool, center: Vector3, radius: float, color: Color) -> void:
	var sides := 6
	var latitudes := [-1.05, -0.55, 0.05, 0.62, 1.05]
	var alphas := [0.35, 0.55, 0.72, 0.88, 1.0]
	var rings: Array = []
	for li in latitudes.size():
		var lat: float = latitudes[li]
		var ring_radius := cos(lat) * radius
		var ring_y := sin(lat) * radius
		if li == 0 or li == latitudes.size() - 1:
			ring_radius = 0.02
		var ring: Array[Vector3] = []
		for s in sides:
			var ang := TAU * float(s) / float(sides)
			ring.append(Vector3(center.x + cos(ang) * ring_radius, center.y + ring_y, center.z + sin(ang) * ring_radius))
		rings.append(ring)
	for li in latitudes.size() - 1:
		var lower: Array = rings[li]
		var upper: Array = rings[li + 1]
		var c_low := Color(color.r, color.g, color.b, alphas[li])
		var c_up := Color(color.r, color.g, color.b, alphas[li + 1])
		for s in sides:
			var next_s := (s + 1) % sides
			st.set_color(c_low)
			st.add_vertex(lower[s])
			st.set_color(c_up)
			st.add_vertex(upper[s])
			st.set_color(c_low)
			st.add_vertex(lower[next_s])
			st.set_color(c_low)
			st.add_vertex(lower[next_s])
			st.set_color(c_up)
			st.add_vertex(upper[s])
			st.set_color(c_up)
			st.add_vertex(upper[next_s])


func _tree_mesh(kind: String, near: bool) -> ArrayMesh:
	var key := "%s:%s" % [kind, str(near)]
	if _tree_mesh_cache.has(key):
		return _tree_mesh_cache[key]
	var mesh := ArrayMesh.new()
	if near:
		var trunk_st := SurfaceTool.new()
		trunk_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.12
		trunk.bottom_radius = 0.26
		trunk.height = 3.4 if kind == "deciduous" else 2.9
		trunk.radial_segments = 5
		trunk.rings = 1
		trunk.cap_top = false
		trunk.cap_bottom = false
		trunk_st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0.0, trunk.height * 0.5, 0.0)))
		mesh = trunk_st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _get_trunk_material())

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "deciduous":
		var green_a := Color(0.075, 0.16, 0.055, 1.0)
		var green_b := Color(0.12, 0.22, 0.06, 1.0)
		var olive := Color(0.20, 0.24, 0.055, 1.0)
		var gold := Color(0.31, 0.27, 0.06, 1.0)
		if near:
			_blob_into(st, Vector3(0.0, 4.7, 0.0), 2.45, green_a)
			_blob_into(st, Vector3(1.45, 4.1, 0.45), 1.75, green_b)
			_blob_into(st, Vector3(-1.25, 4.25, -0.35), 1.85, green_b)
			_blob_into(st, Vector3(0.25, 5.9, 0.15), 1.65, olive)
			_blob_into(st, Vector3(-0.55, 5.1, 1.0), 1.25, gold)
		else:
			_blob_into(st, Vector3(0.0, 4.6, 0.0), 2.75, green_a)
			_blob_into(st, Vector3(0.9, 5.9, 0.25), 1.9, olive)
	else:
		var snowy := kind == "conifer_snow"
		var dark_green := Color(0.045, 0.125, 0.065, 1.0)
		var mid_toned := Color(0.065, 0.16, 0.075, 1.0)
		var light_toned := Color(0.09, 0.20, 0.085, 1.0)
		var snow_white := Color(0.82, 0.88, 0.93, 1.0)
		var frosted := Color(0.20, 0.31, 0.25, 1.0)
		if near:
			_cone_into(st, 3.0, 2.75, 4.4, 8, Color(dark_green.r, dark_green.g, dark_green.b, 0.55), Color(dark_green.r, dark_green.g, dark_green.b, 0.86))
			if snowy:
				_cone_into(st, 5.25, 2.15, 4.0, 8, Color(frosted.r, frosted.g, frosted.b, 0.88), Color(frosted.r, frosted.g, frosted.b, 1.0))
				_cone_into(st, 7.35, 1.55, 3.7, 8, Color(snow_white.r, snow_white.g, snow_white.b, 0.95), Color(snow_white.r, snow_white.g, snow_white.b, 1.0))
			else:
				_cone_into(st, 5.2, 2.1, 3.8, 8, Color(mid_toned.r, mid_toned.g, mid_toned.b, 0.86), Color(mid_toned.r, mid_toned.g, mid_toned.b, 1.0))
				_cone_into(st, 7.2, 1.45, 3.4, 8, Color(light_toned.r, light_toned.g, light_toned.b, 0.95), Color(light_toned.r, light_toned.g, light_toned.b, 1.0))
		else:
			_cone_into(st, 3.8, 3.1, 5.6, 6, Color(dark_green.r, dark_green.g, dark_green.b, 0.6), Color(dark_green.r, dark_green.g, dark_green.b, 0.95))
			var top_color := snow_white if snowy else light_toned
			_cone_into(st, 7.0, 2.0, 4.6, 6, Color(top_color.r, top_color.g, top_color.b, 0.95), Color(top_color.r, top_color.g, top_color.b, 1.0))
	st.generate_normals()
	mesh = st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, _foliage_material)
	_tree_mesh_cache[key] = mesh
	return mesh


func _tree_allowed(index: int, x: float, z: float, height: float) -> bool:
	var px := path_x(z)
	var py := path_y(z)
	if height < 2.2:
		return false
	if height > py + 235.0:
		return false
	if index == 0:
		if x > -155.0 and x < 165.0 and z > -2720.0 and z < 360.0:
			return false
	elif index == 2:
		if Vector2(x + 190.0, z + 9150.0).length() < 140.0:
			return false
		if Vector2(x - 255.0, z + 8860.0).length() < 105.0:
			return false
	elif index == 3:
		if absf(x - path_x(-13000.0)) < 320.0 and z < -12500.0 and z > -14150.0:
			return false
	elif index == 4:
		var road_x := path_x(z) + 235.0
		if absf(x - road_x) < 26.0:
			return false
		if z > -18100.0 and z < -17200.0 and x > px - 290.0 and x < px - 70.0:
			return false
	elif index == 5:
		if z > -21400.0 and z < -20000.0 and x > px - 350.0 and x < px - 90.0:
			return false
		if Vector2(x - (path_x(-20750.0) + 230.0), z + 20750.0).length() < 95.0:
			return false
	elif index == 6:
		if x > -300.0 and x < 300.0 and z > -25550.0 and z < -23250.0:
			return false
	elif index == 7:
		if Vector2(x - (path_x(-28200.0) - 260.0), z + 28200.0).length() < 225.0:
			return false
	elif index == 8:
		if x > -470.0 and x < 470.0 and z > -33400.0 and z < -30800.0:
			return false
	return true


func _build_forest(index: int) -> void:
	var count: int = TREE_COUNTS[index]
	if count <= 0:
		return
	_rng.seed = 7717 + index * 131
	var sector := sector_nodes[index]
	var grouped := {"conifer_snow": [], "conifer_green": [], "deciduous": []}
	var z_top := sector_start_z(index) - 60.0
	var z_bottom := z_top - SECTOR_LENGTH + 120.0
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 7:
		attempts += 1
		var z := _rng.randf_range(z_bottom, z_top)
		var px := path_x(z)
		var py := path_y(z)
		var width := _sector_blend(WIDTHS, z)
		var x := px + _rng.randf_range(-width * 1.22, width * 1.22)
		var height := get_height(x, z)
		if not _tree_allowed(index, x, z, height):
			continue
		var cluster_threshold := -0.20 if index == 5 else -0.06
		if _fbm(x * 0.009, z * 0.009, 131 + index) < cluster_threshold:
			continue
		var hx := get_height(x + 6.0, z)
		var hz := get_height(x, z + 6.0)
		var slope := Vector2((hx - height) / 6.0, (hz - height) / 6.0).length()
		if slope > 1.08:
			continue
		var kind := "conifer_green"
		var roll := _rng.randf()
		if index <= 2:
			if index == 2 and height < py + 20.0 and roll < 0.3:
				kind = "conifer_green"
			else:
				kind = "conifer_snow"
		elif index <= 4:
			if height > py + 15.0:
				kind = "conifer_snow"
			elif roll < 0.56:
				kind = "conifer_green"
			elif roll < 0.84:
				kind = "conifer_snow"
			else:
				kind = "deciduous"
		else:
			if roll < 0.44:
				kind = "deciduous"
			elif roll < 0.76:
				kind = "conifer_green"
			else:
				kind = "conifer_snow"
		var uniform_scale := _rng.randf_range(1.15, 2.45)
		if index == 5:
			uniform_scale = _rng.randf_range(1.25, 2.75)
		elif index == 8:
			uniform_scale = _rng.randf_range(1.0, 1.9)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(uniform_scale, uniform_scale * _rng.randf_range(0.92, 1.24), uniform_scale))
		var transform := Transform3D(basis, Vector3(x, height - 0.18, z))
		grouped[kind].append(transform)
		placed += 1
	for kind in grouped.keys():
		var transforms: Array = grouped[kind]
		if transforms.is_empty():
			continue
		_spawn_tree_set(sector, kind, transforms)


func _spawn_tree_set(sector: Node3D, kind: String, transforms: Array) -> void:
	for near in [true, false]:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = _tree_mesh(kind, near)
		multi.instance_count = transforms.size()
		for i in transforms.size():
			multi.set_instance_transform(i, transforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.name = "Forest_%s_%s" % [kind, "Near" if near else "Far"]
		instance.multimesh = multi
		instance.visibility_range_end = 820.0 if near else 5400.0
		if not near:
			instance.visibility_range_begin = 760.0
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sector.add_child(instance)


func _glass_tree_mesh() -> ArrayMesh:
	if _glass_mesh != null:
		return _glass_mesh
	var mesh := ArrayMesh.new()
	var outer := SurfaceTool.new()
	outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cone_raw(outer, 6.4, 2.2, 12.8, 6)
	_cone_raw(outer, 11.8, 1.5, 10.0, 6)
	_cone_raw(outer, 4.2, 1.1, 5.0, 5, Vector3(1.35, 0.0, 0.35))
	_cone_raw(outer, 4.0, 1.0, 4.4, 5, Vector3(-1.25, 0.0, -0.45))
	outer.generate_normals()
	mesh = outer.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, _glass_outer_material)

	var core := SurfaceTool.new()
	core.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cone_raw(core, 7.8, 0.62, 13.5, 5)
	_cone_raw(core, 5.2, 1.15, 2.2, 5)
	core.generate_normals()
	mesh = core.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, _glass_core_material)
	_glass_mesh = mesh
	return mesh


func _cone_raw(st: SurfaceTool, center_y: float, radius: float, height: float, sides: int, offset: Vector3 = Vector3.ZERO) -> void:
	var apex := offset + Vector3(0.0, center_y + height * 0.5, 0.0)
	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var b0 := offset + Vector3(cos(a0) * radius, center_y - height * 0.5, sin(a0) * radius)
		var b1 := offset + Vector3(cos(a1) * radius, center_y - height * 0.5, sin(a1) * radius)
		st.add_vertex(apex)
		st.add_vertex(b0)
		st.add_vertex(b1)


func _spawn_glass_grove(parent: Node3D, node_name: String, center: Vector2, radius: float, count: int, fixed_y: float = -99999.0, seed_value: int = 1, scale_min: float = 0.85, scale_max: float = 1.65) -> void:
	_rng.seed = seed_value
	var transforms: Array[Transform3D] = []
	for i in count:
		var angle := _rng.randf_range(0.0, TAU)
		var distance := sqrt(_rng.randf()) * radius
		var x := center.x + cos(angle) * distance
		var z := center.y + sin(angle) * distance
		var y := fixed_y if fixed_y > -9000.0 else get_height(x, z)
		var scale_value := _rng.randf_range(scale_min, scale_max)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * scale_value)
		transforms.append(Transform3D(basis, Vector3(x, y - 0.1, z)))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _glass_tree_mesh()
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.visibility_range_end = 4200.0
	parent.add_child(instance)

	var light := OmniLight3D.new()
	light.name = "CrystalGlow"
	light.position = Vector3(center.x, (fixed_y if fixed_y > -9000.0 else get_height(center.x, center.y)) + 10.0, center.y)
	light.light_color = Color(0.36, 0.82, 1.0)
	light.light_energy = 2.8
	light.omni_range = 58.0
	light.shadow_enabled = false
	parent.add_child(light)


# ---------------------------------------------------------------------------
# Checkpoints
# ---------------------------------------------------------------------------

func _build_checkpoints() -> void:
	for i in SECTOR_COUNT:
		var zc := sector_center_z(i)
		var center := Vector3(path_x(zc), path_y(zc), zc)
		checkpoint_positions.append(center)
		var node := Node3D.new()
		node.name = "Checkpoint%02d" % (i + 1)
		node.position = center
		sector_nodes[i].add_child(node)
		checkpoint_nodes.append(node)

		var torus := TorusMesh.new()
		torus.inner_radius = 42.0
		torus.outer_radius = 48.0
		torus.rings = 40
		torus.ring_segments = 8
		var ring := MeshInstance3D.new()
		ring.name = "GateRing"
		ring.mesh = torus
		ring.rotation_degrees.x = 90.0
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.3, 0.85, 1.0, 0.82)
		material.emission_enabled = true
		material.emission = Color(0.3, 0.85, 1.0)
		material.emission_energy_multiplier = 4.0
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring.material_override = material
		node.add_child(ring)
		checkpoint_rings.append(ring)
		checkpoint_materials.append(material)

		var label := _label3d(node, "#%02d  %s" % [i + 1, SECTOR_NAMES[i]], Vector3(0.0, 62.0, 0.0), 0.14, Color(0.85, 0.95, 1.0), Vector3.ZERO, true, 44)
		label.no_depth_test = true
		checkpoint_labels.append(label)


var _next_gate_index := -1


func refresh_checkpoint_styles() -> void:
	_next_gate_index = next_checkpoint_index()
	for i in checkpoint_materials.size():
		var material := checkpoint_materials[i]
		var label := checkpoint_labels[i]
		var is_reached := reached[i]
		var is_next := i == _next_gate_index
		var color := Color(1.0, 0.66, 0.18)
		if is_reached:
			color = Color(0.25, 0.95, 0.48)
		elif is_next:
			color = Color(0.25, 0.86, 1.0)
		material.albedo_color = Color(color.r, color.g, color.b, 0.80)
		material.emission = color
		material.emission_energy_multiplier = 1.7 if is_reached else (4.6 if is_next else 2.4)
		label.modulate = color.lightened(0.35)
		var text := "#%02d  %s" % [i + 1, SECTOR_NAMES[i]]
		if is_reached:
			text += "\nCLEARED"
		elif is_next:
			text += "\nNEXT CHECKPOINT"
		label.text = text
