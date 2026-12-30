extends Node3D

const SUN_DIRECTION := Vector3(-0.657, 0.270, -0.704)
const SUN_SCALE := 850.0
const SUN_COLOR := Color(1.0, 0.89, 0.74)
const SUN_ENERGY := 3.1

const SKY_TOP := Color(0.040, 0.145, 0.360)
const SKY_MID := Color(0.150, 0.340, 0.630)
const SKY_HORIZON := Color(0.570, 0.715, 0.860)
const GROUND_HORIZON := Color(0.420, 0.550, 0.690)
const GROUND_BOTTOM := Color(0.050, 0.100, 0.150)
const HAZE_COLOR := Color(0.570, 0.715, 0.860)
const HAZE_DENSITY := 0.000032

const OCEAN_DEEP := Color(0.016, 0.110, 0.145)
const OCEAN_SHALLOW := Color(0.065, 0.340, 0.360)
const OCEAN_FOAM := Color(0.880, 0.930, 0.950)
const OCEAN_SPEED := 0.34
const OCEAN_ZONE_MAX_Z := -34015.0
const OCEAN_INNER_RADIUS := 2.0
const OCEAN_OUTER_RADIUS := 48000.0
const OCEAN_RINGS := 112
const OCEAN_SEGMENTS := 96

const CLOUD_PLANE_SIZE := 90000.0
const LAYER_A := Vector4(1350.0, 2000.0, 4.0, 1.6)
const LAYER_B := Vector4(2900.0, 3450.0, 7.5, 3.2)
const COVER_A := 0.50
const COVER_B := 0.40
const SCALE_A := 0.00060
const SCALE_B := 0.00115
const EXTINCTION_A := 0.012
const EXTINCTION_B := 0.008
const LIT_COLOR := Color(0.98, 0.96, 0.93)
const SHADE_COLOR := Color(0.40, 0.48, 0.62)

const MAX_SHIPS := 16

const QUALITY_NAMES := ["LOW", "MEDIUM", "HIGH"]
const QUALITY_LEVELS := [
	{"water_quality": 0, "steps_a": 5, "steps_b": 3, "octaves": 2, "light_taps": 0},
	{"water_quality": 1, "steps_a": 12, "steps_b": 8, "octaves": 3, "light_taps": 1},
	{"water_quality": 2, "steps_a": 26, "steps_b": 20, "octaves": 4, "light_taps": 2},
]
const CONFIG_PATH := "user://graphics.cfg"

const CLOUD_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, fog_disabled, shadows_disabled;

uniform float cloud_time = 0.0;
uniform int steps_a = 26;
uniform int steps_b = 20;
uniform int octaves = 4;
uniform int light_taps = 2;
uniform float extinction_a = 0.012;
uniform float extinction_b = 0.008;
uniform float cover_a = 0.50;
uniform float cover_b = 0.40;
uniform float scale_a = 0.00060;
uniform float scale_b = 0.00115;
uniform vec4 layer_a = vec4(1350.0, 2000.0, 4.0, 1.6);
uniform vec4 layer_b = vec4(2900.0, 3450.0, 7.5, 3.2);
uniform vec3 sun_direction = vec3(-0.657, 0.270, -0.704);
uniform vec3 sun_color : source_color = vec3(1.0, 0.89, 0.74);
uniform vec3 lit_color : source_color = vec3(0.98, 0.96, 0.93);
uniform vec3 shade_color : source_color = vec3(0.40, 0.48, 0.62);
uniform vec3 haze_color : source_color = vec3(0.57, 0.715, 0.86);
uniform float haze_density = 0.000032;

varying vec3 plane_pos;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p, int oct) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int i = 0; i < 4; i++) {
		if (i >= oct) { break; }
		sum += vnoise(p) * amp;
		norm += amp;
		p = p * 2.03 + vec2(11.7, 5.3);
		amp *= 0.5;
	}
	return sum / max(norm, 0.0001);
}

float layer_density(vec3 pos, vec4 layer, float cover, float scale, int oct) {
	float h = (pos.y - layer.x) / (layer.y - layer.x);
	if (h <= 0.0 || h >= 1.0) { return 0.0; }
	vec2 q = (pos.xz - layer.zw * cloud_time) * scale;
	float n = fbm(q, oct);
	float thresh = (1.0 - cover) + h * 0.20 + h * h * 0.13;
	float d = clamp((n - thresh) * 3.6, 0.0, 1.0);
	return d * smoothstep(0.0, 0.045, h);
}

float light_transmit(vec3 pos, vec3 sdir, vec4 layer, float cover, float scale, int oct, float ext) {
	if (light_taps <= 0) {
		float d = layer_density(pos, layer, cover, scale, oct);
		return exp(-d * 1.4);
	}
	float step_len = 95.0;
	float tau = 0.0;
	for (int k = 0; k < 2; k++) {
		if (k >= light_taps) { break; }
		vec3 lp = pos + sdir * ((float(k) + 0.6) * step_len);
		float d = layer_density(lp, layer, cover, scale, oct);
		tau += d * step_len * ext * 2.4;
	}
	return exp(-tau);
}

int octaves_for_dt(float scale, float dt, int oct) {
	float ratio = 1.0 / (scale * max(dt, 0.001) * 1.6);
	int k = 1 + int(floor(log(max(ratio, 1.0)) / 0.708));
	return clamp(k, 1, oct);
}

vec4 march_slab(vec3 ro, vec3 rd, float t_enter, float t_exit, vec3 sdir, vec4 layer, float cover, float scale, float ext, int steps, int oct, float jitter, float fade_far) {
	const float CLIP_LEN = 15000.0;
	float max_len = min(CLIP_LEN, float(steps) * 1.1 / max(scale, 0.00001));
	float full_len = t_exit - t_enter;
	float reach_fade = (1.0 - smoothstep(max_len * 0.55, max_len, full_len)) * (1.0 - smoothstep(fade_far * 0.5, fade_far, t_enter));
	t_exit = min(t_exit, t_enter + max_len);
	if (t_exit <= t_enter + 0.5 || steps <= 0 || reach_fade <= 0.001) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	float dt = (t_exit - t_enter) / float(steps);
	int oct_eff = octaves_for_dt(scale, dt, oct);
	float t = t_enter + dt * jitter;
	vec3 col = vec3(0.0);
	float trans = 1.0;
	float forward = pow(max(dot(rd, sdir), 0.0), 6.0);
	for (int i = 0; i < 32; i++) {
		if (i >= steps) { break; }
		vec3 pos = ro + rd * t;
		float d = layer_density(pos, layer, cover, scale, oct_eff);
		if (d > 0.002) {
			float h = clamp((pos.y - layer.x) / (layer.y - layer.x), 0.0, 1.0);
			float alpha = 1.0 - exp(-d * dt * ext);
			float lit = clamp(light_transmit(pos, sdir, layer, cover, scale, oct_eff, ext), 0.0, 1.0);
			vec3 shade = shade_color * mix(0.74, 1.0, h);
			vec3 litc = lit_color * mix(0.86, 1.08, h);
			vec3 c = mix(shade, litc, lit);
			c += sun_color * forward * (1.0 - lit) * (0.35 + 0.55 * h);
			c *= mix(0.88, 1.0, smoothstep(0.0, 0.30, h));
			col += trans * c * alpha;
			trans *= 1.0 - alpha;
			if (trans < 0.02) { break; }
		}
		t += dt;
	}
	return vec4(col * reach_fade, 1.0 - (1.0 - trans) * reach_fade);
}

void vertex() {
	plane_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(plane_pos - ro);
	vec3 sdir = normalize(sun_direction);
	bool hit_a = false;
	float a0 = 0.0;
	float a1 = 0.0;
	bool hit_b = false;
	float b0 = 0.0;
	float b1 = 0.0;
	if (abs(rd.y) > 0.00002) {
		float ta = (layer_a.x - ro.y) / rd.y;
		float tb = (layer_a.y - ro.y) / rd.y;
		a0 = max(min(ta, tb), 0.0);
		a1 = max(ta, tb);
		hit_a = a1 > a0 + 0.5 && a0 < 43000.0;
		a1 = min(a1, 43000.0);
		ta = (layer_b.x - ro.y) / rd.y;
		tb = (layer_b.y - ro.y) / rd.y;
		b0 = max(min(ta, tb), 0.0);
		b1 = max(ta, tb);
		hit_b = b1 > b0 + 0.5 && b0 < 43000.0;
		b1 = min(b1, 43000.0);
	} else if (ro.y > layer_a.x && ro.y < layer_a.y) {
		a0 = 0.0;
		a1 = 43000.0;
		hit_a = true;
	} else if (ro.y > layer_b.x && ro.y < layer_b.y) {
		b0 = 0.0;
		b1 = 43000.0;
		hit_b = true;
	}
	if (!hit_a && !hit_b) {
		discard;
	}
	float nearest = 43000.0;
	if (hit_a) { nearest = min(nearest, a0); }
	if (hit_b) { nearest = min(nearest, b0); }
	float jitter = hash21(FRAGCOORD.xy + vec2(0.37, 0.71));
	vec3 acc = vec3(0.0);
	float trans = 1.0;
	if (rd.y >= 0.0) {
		if (hit_a) {
			vec4 r = march_slab(ro, rd, a0, a1, sdir, layer_a, cover_a, scale_a, extinction_a, steps_a, octaves, jitter, 26000.0);
			acc += r.rgb;
			trans *= r.a;
		}
		if (hit_b && trans > 0.02) {
			vec4 r = march_slab(ro, rd, b0, b1, sdir, layer_b, cover_b, scale_b, extinction_b, steps_b, octaves, jitter, 20000.0);
			acc += trans * r.rgb;
			trans *= r.a;
		}
	} else {
		if (hit_b) {
			vec4 r = march_slab(ro, rd, b0, b1, sdir, layer_b, cover_b, scale_b, extinction_b, steps_b, octaves, jitter, 20000.0);
			acc += r.rgb;
			trans *= r.a;
		}
		if (hit_a && trans > 0.02) {
			vec4 r = march_slab(ro, rd, a0, a1, sdir, layer_a, cover_a, scale_a, extinction_a, steps_a, octaves, jitter, 26000.0);
			acc += trans * r.rgb;
			trans *= r.a;
		}
	}
	float coverage = 1.0 - trans;
	float alpha = coverage;
	if (alpha < 0.004) {
		discard;
	}
	float haze = 1.0 - exp(-nearest * haze_density);
	float sun_az = pow(max(dot(rd, sdir), 0.0), 6.0);
	vec3 hz = mix(haze_color, mix(haze_color, sun_color, 0.55), sun_az * 0.55);
	vec3 premul = acc * (1.0 - haze) + hz * coverage * haze;
	ALBEDO = premul / max(alpha, 0.0001);
	ALPHA = alpha;
}
"""

const MIST_SHADER := """
shader_type canvas_item;

uniform float mist = 0.0;
uniform float mist_time = 0.0;
uniform vec3 mist_bright : source_color = vec3(0.82, 0.87, 0.93);
uniform vec3 mist_dim : source_color = vec3(0.58, 0.66, 0.75);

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

void fragment() {
	vec2 uv = FRAGCOORD.xy * 0.004;
	vec2 flow = vec2(mist_time * 0.035, mist_time * 0.012);
	float warp = noise2(uv * 1.3 + flow * 1.5) - 0.5;
	float n = noise2(uv * vec2(1.7, 2.6) + flow + warp * 0.9) * 0.60
		+ noise2(uv * vec2(3.4, 5.2) - flow * 1.3 + vec2(7.0, 2.0)) * 0.28
		+ noise2(uv * vec2(6.9, 10.4) + flow * 1.8 + vec2(3.0, 9.0)) * 0.12;
	float wisp = smoothstep(0.28, 0.78, n);
	float a = clamp(mist * (0.80 + 0.20 * wisp), 0.0, 0.96);
	COLOR = vec4(mix(mist_dim, mist_bright, 0.30 + 0.70 * wisp), a);
}
"""

var world
var game
var _ocean_mesh: MeshInstance3D
var _ocean_material: ShaderMaterial
var _cloud_material: ShaderMaterial
var _cloud_base_mesh: MeshInstance3D
var _cloud_ceiling_mesh: MeshInstance3D
var _mist_layer: CanvasLayer
var _mist_material: ShaderMaterial
var _quality := 2
var _cloud_time := 0.0
var _mist := 0.0


func setup(game_node) -> void:
	game = game_node
	world = game.world
	_quality = _load_initial_quality()
	_build_ocean()
	_push_ocean_common()
	_register_carrier_wake()
	_push_wake_uniforms()
	_build_clouds()
	_build_mist()
	_apply_quality()
	print("Graphics quality: %s  (F1 LOW / F2 MEDIUM / F3 HIGH or --quality=low|medium|high)" % QUALITY_NAMES[_quality])


func set_quality(level: int, persist: bool = true) -> void:
	_quality = clampi(level, 0, 2)
	_apply_quality()
	if persist:
		_save_quality()
	print("Graphics quality: %s" % QUALITY_NAMES[_quality])


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var level := -1
	if key.keycode == KEY_F1 or key.physical_keycode == KEY_F1:
		level = 0
	elif key.keycode == KEY_F2 or key.physical_keycode == KEY_F2:
		level = 1
	elif key.keycode == KEY_F3 or key.physical_keycode == KEY_F3:
		level = 2
	if level >= 0:
		get_viewport().set_input_as_handled()
		set_quality(level)


func _process(delta: float) -> void:
	_cloud_time += delta
	if _cloud_material != null:
		_cloud_material.set_shader_parameter("cloud_time", _cloud_time)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var cam_pos := camera.global_position
	if _ocean_mesh != null:
		_ocean_mesh.position = Vector3(cam_pos.x, 0.0, cam_pos.z)
	if _cloud_base_mesh != null:
		_cloud_base_mesh.position = Vector3(cam_pos.x, LAYER_A.x, cam_pos.z)
	if _cloud_ceiling_mesh != null:
		_cloud_ceiling_mesh.position = Vector3(cam_pos.x, LAYER_B.y, cam_pos.z)
		_cloud_ceiling_mesh.visible = cam_pos.y >= LAYER_A.x and cam_pos.y < LAYER_B.y
	var density := mist_density_at(cam_pos)
	var target := smoothstep(0.22, 0.78, density)
	_mist = lerpf(_mist, target, 1.0 - exp(-delta * 2.5))
	if _mist < 0.004:
		_mist = 0.0
	if _mist_layer != null:
		_mist_layer.visible = _mist > 0.0
		_mist_material.set_shader_parameter("mist", _mist)
		_mist_material.set_shader_parameter("mist_time", _cloud_time)


func mist_density_at(pos: Vector3) -> float:
	var a := _layer_density(pos, LAYER_A, COVER_A, SCALE_A, 3)
	var b := _layer_density(pos, LAYER_B, COVER_B, SCALE_B, 3)
	return maxf(a, b)


func _layer_density(pos: Vector3, layer: Vector4, cover: float, scale: float, octaves: int) -> float:
	var h := (pos.y - layer.x) / (layer.y - layer.x)
	if h <= 0.0 or h >= 1.0:
		return 0.0
	var q := (Vector2(pos.x, pos.z) - Vector2(layer.z, layer.w) * _cloud_time) * scale
	var n := _fbm(q, octaves)
	var thresh := (1.0 - cover) + h * 0.20 + h * h * 0.13
	var d := clampf((n - thresh) * 3.6, 0.0, 1.0)
	return d * smoothstep(0.0, 0.045, h)


static func _fract(x: float) -> float:
	return x - floorf(x)


static func _hash21(p: Vector2) -> float:
	var px := _fract(p.x * 0.1031)
	var py := _fract(p.y * 0.1031)
	var p3 := Vector3(px, py, px)
	var d := p3.dot(Vector3(p3.y + 33.33, p3.z + 33.33, p3.x + 33.33))
	p3 = Vector3(p3.x + d, p3.y + d, p3.z + d)
	return _fract((p3.x + p3.y) * p3.z)


static func _vnoise(p: Vector2) -> float:
	var ix: float = floorf(p.x)
	var iy: float = floorf(p.y)
	var fx: float = p.x - ix
	var fy: float = p.y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := _hash21(Vector2(ix, iy))
	var b := _hash21(Vector2(ix + 1.0, iy))
	var c := _hash21(Vector2(ix, iy + 1.0))
	var d := _hash21(Vector2(ix + 1.0, iy + 1.0))
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _fbm(p: Vector2, octaves: int) -> float:
	var total := 0.0
	var amp := 0.5
	var norm := 0.0
	var q := p
	for i in 4:
		if i >= octaves:
			break
		total += _vnoise(q) * amp
		norm += amp
		q = q * 2.03 + Vector2(11.7, 5.3)
		amp *= 0.5
	return total / maxf(norm, 0.0001)


func _load_initial_quality() -> int:
	var forced := _quality_from_args()
	if forced >= 0:
		return forced
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		return clampi(int(config.get_value("graphics", "quality", 2)), 0, 2)
	return 2


func _quality_from_args() -> int:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		var text := String(arg).to_lower()
		if text.begins_with("--quality="):
			var value := text.substr(10)
			if value == "low":
				return 0
			if value == "medium" or value == "med":
				return 1
			if value == "high":
				return 2
	return -1


func _save_quality() -> void:
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", _quality)
	config.save(CONFIG_PATH)


func _apply_quality() -> void:
	var q: Dictionary = QUALITY_LEVELS[_quality]
	if _cloud_material != null:
		_cloud_material.set_shader_parameter("steps_a", int(q["steps_a"]))
		_cloud_material.set_shader_parameter("steps_b", int(q["steps_b"]))
		_cloud_material.set_shader_parameter("octaves", int(q["octaves"]))
		_cloud_material.set_shader_parameter("light_taps", int(q["light_taps"]))
	if world != null:
		for material in world._ocean_materials:
			if material != null:
				material.set_shader_parameter("water_quality", int(q["water_quality"]))


func _build_ocean() -> void:
	_ocean_material = world._ocean_material(OCEAN_DEEP, OCEAN_SHALLOW, OCEAN_FOAM, OCEAN_SPEED, 0.0)
	_ocean_material.set_shader_parameter("zone_max_z", OCEAN_ZONE_MAX_Z)
	_ocean_material.set_shader_parameter("wave_displacement", 1.0)
	_ocean_mesh = MeshInstance3D.new()
	_ocean_mesh.name = "OceanSurface"
	_ocean_mesh.mesh = _build_ocean_mesh()
	_ocean_mesh.material_override = _ocean_material
	_ocean_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ocean_mesh)


func _build_ocean_mesh() -> ArrayMesh:
	var rings := OCEAN_RINGS
	var segs := OCEAN_SEGMENTS
	var growth := pow(OCEAN_OUTER_RADIUS / OCEAN_INNER_RADIUS, 1.0 / float(rings - 1))
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	verts.append(Vector3.ZERO)
	for r in rings:
		var radius := OCEAN_INNER_RADIUS * pow(growth, float(r))
		for s in segs:
			var angle := TAU * float(s) / float(segs)
			verts.append(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))
	for s in segs:
		var s1 := (s + 1) % segs
		indices.append(0)
		indices.append(1 + s1)
		indices.append(1 + s)
	for r in rings - 1:
		var row0 := 1 + r * segs
		var row1 := 1 + (r + 1) * segs
		for s in segs:
			var s1 := (s + 1) % segs
			indices.append(row0 + s)
			indices.append(row0 + s1)
			indices.append(row1 + s)
			indices.append(row0 + s1)
			indices.append(row1 + s1)
			indices.append(row1 + s)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _push_ocean_common() -> void:
	if world == null:
		return
	for material in world._ocean_materials:
		if material == null:
			continue
		material.set_shader_parameter("horizon_color", SKY_HORIZON)
		material.set_shader_parameter("zenith_color", SKY_TOP)
		material.set_shader_parameter("sun_color", SUN_COLOR)
		material.set_shader_parameter("sun_direction", SUN_DIRECTION.normalized())
		material.set_shader_parameter("haze_color", HAZE_COLOR)
		material.set_shader_parameter("haze_density", HAZE_DENSITY)


func _register_carrier_wake() -> void:
	world.wake_sources.append({
		"center": Vector2(world.CARRIER_POSITION.x, world.CARRIER_POSITION.z),
		"forward": Vector2(0.0, -1.0),
		"half_len": 88.0,
		"half_beam": 18.0,
		"strength": 1.35,
	})


func _push_wake_uniforms() -> void:
	var count: int = mini(world.wake_sources.size(), MAX_SHIPS)
	var ship_a := PackedVector4Array()
	var ship_b := PackedVector4Array()
	ship_a.resize(MAX_SHIPS)
	ship_b.resize(MAX_SHIPS)
	for i in count:
		var source: Dictionary = world.wake_sources[i]
		var center: Vector2 = source["center"]
		var forward: Vector2 = source["forward"]
		ship_a[i] = Vector4(center.x, center.y, forward.x, forward.y)
		ship_b[i] = Vector4(float(source["half_len"]), float(source["half_beam"]), float(source["strength"]), 0.0)
	_ocean_material.set_shader_parameter("ship_a", ship_a)
	_ocean_material.set_shader_parameter("ship_b", ship_b)
	_ocean_material.set_shader_parameter("ship_count", count)


func _build_clouds() -> void:
	var shader := Shader.new()
	shader.code = CLOUD_SHADER
	_cloud_material = ShaderMaterial.new()
	_cloud_material.shader = shader
	_cloud_material.set_shader_parameter("layer_a", LAYER_A)
	_cloud_material.set_shader_parameter("layer_b", LAYER_B)
	_cloud_material.set_shader_parameter("cover_a", COVER_A)
	_cloud_material.set_shader_parameter("cover_b", COVER_B)
	_cloud_material.set_shader_parameter("scale_a", SCALE_A)
	_cloud_material.set_shader_parameter("scale_b", SCALE_B)
	_cloud_material.set_shader_parameter("extinction_a", EXTINCTION_A)
	_cloud_material.set_shader_parameter("extinction_b", EXTINCTION_B)
	_cloud_material.set_shader_parameter("sun_direction", SUN_DIRECTION.normalized())
	_cloud_material.set_shader_parameter("sun_color", SUN_COLOR)
	_cloud_material.set_shader_parameter("lit_color", LIT_COLOR)
	_cloud_material.set_shader_parameter("shade_color", SHADE_COLOR)
	_cloud_material.set_shader_parameter("haze_color", HAZE_COLOR)
	_cloud_material.set_shader_parameter("haze_density", HAZE_DENSITY)
	var plane := PlaneMesh.new()
	plane.size = Vector2(CLOUD_PLANE_SIZE, CLOUD_PLANE_SIZE)
	_cloud_base_mesh = MeshInstance3D.new()
	_cloud_base_mesh.name = "CloudLayerBase"
	_cloud_base_mesh.mesh = plane
	_cloud_base_mesh.material_override = _cloud_material
	_cloud_base_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud_base_mesh.position = Vector3(0.0, LAYER_A.x, 0.0)
	add_child(_cloud_base_mesh)
	_cloud_ceiling_mesh = MeshInstance3D.new()
	_cloud_ceiling_mesh.name = "CloudLayerCeiling"
	_cloud_ceiling_mesh.mesh = plane
	_cloud_ceiling_mesh.material_override = _cloud_material
	_cloud_ceiling_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cloud_ceiling_mesh.position = Vector3(0.0, LAYER_B.y, 0.0)
	_cloud_ceiling_mesh.visible = false
	add_child(_cloud_ceiling_mesh)


func _build_mist() -> void:
	_mist_layer = CanvasLayer.new()
	_mist_layer.name = "CloudMist"
	_mist_layer.layer = 0
	_mist_layer.visible = false
	add_child(_mist_layer)
	var rect := ColorRect.new()
	rect.name = "MistOverlay"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = MIST_SHADER
	_mist_material = ShaderMaterial.new()
	_mist_material.shader = shader
	rect.material = _mist_material
	_mist_layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
