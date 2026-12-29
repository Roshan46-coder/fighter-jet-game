extends Node3D

const DECK_TOP := 8.0


func _ready() -> void:
	_add_box("Hull", Vector3(26.0, 7.0, 148.0), Vector3(0.0, 3.5, 0.0), Color(0.095, 0.14, 0.18), 0.62, 0.42)
	_add_box("FlightDeck", Vector3(36.0, 1.2, 176.0), Vector3(0.0, 7.4, 0.0), Color(0.19, 0.23, 0.25), 0.42, 0.64)
	_add_box("HullWaterline", Vector3(24.0, 0.55, 142.0), Vector3(0.0, 1.2, 0.0), Color(0.045, 0.085, 0.11), 0.35, 0.52)

	_add_box("PortDeckEdge", Vector3(0.28, 0.07, 166.0), Vector3(-17.25, DECK_TOP + 0.04, 0.0), Color(0.88, 0.84, 0.65))
	_add_box("StarboardDeckEdge", Vector3(0.28, 0.07, 166.0), Vector3(17.25, DECK_TOP + 0.04, 0.0), Color(0.88, 0.84, 0.65))
	_add_box("PortCatapult", Vector3(0.22, 0.07, 92.0), Vector3(-2.2, DECK_TOP + 0.045, -31.0), Color(0.88, 0.90, 0.82))
	_add_box("StarboardCatapult", Vector3(0.22, 0.07, 92.0), Vector3(2.2, DECK_TOP + 0.045, -31.0), Color(0.88, 0.90, 0.82))

	for index in 12:
		var dash_z := -73.0 + index * 7.2
		_add_box("RunwayDash", Vector3(0.38, 0.08, 3.8), Vector3(0.0, DECK_TOP + 0.055, dash_z), Color(0.92, 0.93, 0.86))

	for index in 5:
		var bar_z := -63.0 + index * 5.0
		_add_box("LandingAimBar", Vector3(7.5, 0.08, 0.65), Vector3(0.0, DECK_TOP + 0.06, bar_z), Color(0.94, 0.93, 0.82))

	for index in 5:
		var wire_z := -32.0 + index * 9.0
		_add_box("ArrestingWire", Vector3(29.0, 0.12, 0.10), Vector3(0.0, DECK_TOP + 0.10, wire_z), Color(0.78, 0.68, 0.38), 0.62, 0.38)

	_add_box("IslandLower", Vector3(11.0, 5.0, 31.0), Vector3(13.5, 10.9, 29.0), Color(0.25, 0.30, 0.32), 0.48, 0.5)
	_add_box("IslandBridge", Vector3(9.0, 4.0, 18.0), Vector3(13.5, 15.4, 24.0), Color(0.31, 0.37, 0.39), 0.4, 0.44)
	_add_box("BridgeWindows", Vector3(9.1, 1.0, 18.1), Vector3(13.5, 15.6, 24.0), Color(0.055, 0.15, 0.20), 0.2, 0.26)
	_add_box("IslandRoof", Vector3(10.0, 0.7, 19.0), Vector3(13.5, 17.8, 24.0), Color(0.23, 0.28, 0.30), 0.42, 0.48)
	_add_box("Mast", Vector3(0.55, 7.0, 0.55), Vector3(13.5, 21.3, 25.0), Color(0.17, 0.22, 0.25), 0.5, 0.5)
	_add_box("RadarAntenna", Vector3(7.0, 0.24, 0.28), Vector3(13.5, 23.7, 25.0), Color(0.58, 0.62, 0.60), 0.48, 0.42)


func _add_box(
	node_name: String,
	box_size: Vector3,
	box_position: Vector3,
	color: Color,
	metallic: float = 0.0,
	roughness: float = 0.72
) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = box_size
	mesh_instance.mesh = box
	mesh_instance.position = box_position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	mesh_instance.material_override = material
	add_child(mesh_instance)
