extends Control

const WorldMap := preload("res://world_map.gd")

var world
var carrier: Node3D
var jet: Node3D

const MAP_TOP := 28.0
const MAP_BOTTOM_PAD := 12.0
const MAP_X_MIN := -700.0
const MAP_X_MAX := 700.0
const Z_TOP := 300.0
const Z_SPAN := 38000.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _map_point(wx: float, wz: float) -> Vector2:
	var width := size.x
	var height := size.y
	var u := clampf((wx - MAP_X_MIN) / (MAP_X_MAX - MAP_X_MIN), 0.0, 1.0)
	var v := clampf((Z_TOP - wz) / Z_SPAN, 0.0, 1.0)
	var x := lerpf(16.0, width - 30.0, u)
	var y := lerpf(MAP_TOP, height - MAP_BOTTOM_PAD, v)
	return Vector2(x, y)


func _map_y(wz: float) -> float:
	return lerpf(MAP_TOP, size.y - MAP_BOTTOM_PAD, clampf((Z_TOP - wz) / Z_SPAN, 0.0, 1.0))


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.035, 0.065, 0.78), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.32, 0.52, 0.66, 0.55), false, 1.0)
	draw_string(font, Vector2(10.0, 18.0), "CORRIDOR MAP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.86, 0.95, 1.0))
	draw_string(font, Vector2(size.x - 58.0, 18.0), "38 KM", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.60, 0.78, 0.88))
	if world == null:
		return

	var current_sector := 0
	if jet != null:
		current_sector = clampi(world.sector_index_for_z(jet.global_position.z), 0, WorldMap.SECTOR_COUNT - 1)

	for i in WorldMap.SECTOR_COUNT:
		var top_z := WorldMap.Z_START - WorldMap.SECTOR_LENGTH * float(i)
		var bottom_z := top_z - WorldMap.SECTOR_LENGTH
		var y0 := _map_y(top_z)
		var y1 := _map_y(bottom_z)
		var band_color := Color(0.10, 0.20, 0.30, 0.30) if i % 2 == 0 else Color(0.06, 0.13, 0.22, 0.30)
		if i == current_sector:
			band_color = Color(0.16, 0.42, 0.58, 0.34)
		draw_rect(Rect2(2.0, y0, size.x - 4.0, maxf(y1 - y0, 1.0)), band_color, true)
		draw_line(Vector2(2.0, y0), Vector2(size.x - 2.0, y0), Color(0.28, 0.44, 0.56, 0.35), 1.0)
		draw_string(font, Vector2(size.x - 25.0, (y0 + y1) * 0.5 + 4.0), "%02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.72, 0.86, 0.95, 0.85))

	for island in WorldMap.ISLANDS:
		var island_pos := _map_point(float(island.x), float(island.y))
		var island_radius := maxf(float(island.z) / 55.0, 2.0)
		draw_circle(island_pos, island_radius, Color(0.22, 0.48, 0.32, 0.72))

	var route_points := PackedVector2Array()
	for step in 96:
		var z := Z_TOP - Z_SPAN * float(step) / 96.0
		route_points.append(_map_point(world.path_x(z), z))
	if route_points.size() >= 2:
		draw_polyline(route_points, Color(0.22, 0.68, 0.90, 0.22), 9.0, true)
		draw_polyline(route_points, Color(0.55, 0.88, 1.0, 0.88), 1.7, true)

	var next_index: int = world.next_checkpoint_index()
	for i in WorldMap.SECTOR_COUNT:
		var gate: Vector3 = world.get_checkpoint_position(i)
		var gate_pos := _map_point(gate.x, gate.z)
		var gate_color := Color(0.98, 0.64, 0.20)
		if bool(world.reached[i]):
			gate_color = Color(0.28, 0.95, 0.50)
		elif i == next_index:
			gate_color = Color(0.28, 0.88, 1.0)
		draw_circle(gate_pos, 3.2, gate_color)
		if i == next_index:
			draw_arc(gate_pos, 6.6, 0.0, TAU, 18, gate_color, 1.4, true)

	if carrier != null:
		var cpos := carrier.global_position
		var cp := _map_point(cpos.x, cpos.z)
		var diamond := PackedVector2Array([
			cp + Vector2(0.0, -5.0),
			cp + Vector2(4.5, 0.0),
			cp + Vector2(0.0, 5.0),
			cp + Vector2(-4.5, 0.0),
		])
		draw_colored_polygon(diamond, Color(0.95, 0.72, 0.28))
		draw_string(font, cp + Vector2(8.0, 4.0), "CV", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, Color(0.98, 0.86, 0.58))

	if jet != null:
		var jpos := jet.global_position
		var jp := _map_point(jpos.x, jpos.z)
		var forward := -jet.global_transform.basis.z
		var dir := Vector2(forward.x, -forward.z)
		if dir.length_squared() < 0.0001:
			dir = Vector2(0.0, 1.0)
		dir = dir.normalized()
		var perp := Vector2(-dir.y, dir.x)
		var triangle := PackedVector2Array([
			jp + dir * 9.0,
			jp - dir * 5.0 + perp * 4.2,
			jp - dir * 2.5,
			jp - dir * 5.0 - perp * 4.2,
		])
		draw_colored_polygon(triangle, Color(1.0, 0.96, 0.70))
		draw_arc(jp, 8.0, 0.0, TAU, 14, Color(1.0, 0.90, 0.40, 0.55), 1.0, true)
