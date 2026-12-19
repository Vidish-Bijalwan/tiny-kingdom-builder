class_name Buildings
extends RefCounted
## Code-built low-poly building meshes. Every building is assembled from
## primitive meshes (boxes, prisms, cylinders, cones, spheres) with flat
## colours — no downloaded assets, tiny memory footprint.
##
## Each building occupies one grid cell (2 x 2 metres), origin at ground centre.

const ROOF_RED := Color(0.78, 0.3, 0.26)
const ROOF_BLUE := Color(0.3, 0.42, 0.78)
const WALL_CREAM := Color(0.94, 0.88, 0.76)
const WOOD := Color(0.5, 0.35, 0.2)
const WOOD_DARK := Color(0.36, 0.24, 0.14)
const STONE := Color(0.72, 0.75, 0.8)
const STONE_DARK := Color(0.52, 0.55, 0.6)


const MODELS := {
	"house": ["res://assets/kaykit/buildings/building_home_A_blue.gltf",
		"res://assets/kaykit/buildings/building_home_B_blue.gltf"],
	"lumber": ["res://assets/kaykit/buildings/building_lumbermill_blue.gltf"],
	"quarry": ["res://assets/kaykit/buildings/building_mine_blue.gltf"],
	"farm": ["res://assets/kaykit/buildings/building_windmill_blue.gltf"],
	"tower": ["res://assets/kaykit/buildings/building_tower_A_blue.gltf"],
	"keep": ["res://assets/kaykit/buildings/building_castle_blue.gltf"],
	"market": ["res://assets/kaykit/buildings/building_market_blue.gltf"],
	"blacksmith": ["res://assets/kaykit/buildings/building_blacksmith_blue.gltf"],
	"tavern": ["res://assets/kaykit/buildings/building_tavern_blue.gltf"],
	"well": ["res://assets/kaykit/buildings/building_well_blue.gltf"],
	"barracks": ["res://assets/kaykit/buildings/building_barracks_blue.gltf"],
	"church": ["res://assets/kaykit/buildings/building_church_blue.gltf"],
	"grain": ["res://assets/kaykit/buildings/building_grain.gltf"],
}

# KayKit models are authored for hex tiles; scale to our 2 m grid cells.
const MODEL_SCALE := {
	"keep": 2.3, "tower": 2.0, "farm": 2.1, "house": 2.2,
	"lumber": 2.0, "quarry": 2.2,
}


static func make(type: String) -> Node3D:
	# Primary: KayKit Medieval Hexagon Pack models (CC0, see ASSETS.md).
	if MODELS.has(type):
		var paths: Array = MODELS[type]
		var scene: PackedScene = load(paths[randi() % paths.size()])
		if scene:
			var root := Node3D.new()
			var model := scene.instantiate()
			model.scale = Vector3.ONE * float(MODEL_SCALE.get(type, 1.0))
			root.add_child(model)
			return root
	# Fallback: original code-built primitives.
	match type:
		"house":
			return _house()
		"lumber":
			return _lumber_camp()
		"quarry":
			return _quarry()
		"farm":
			return _farm()
		"tower":
			return _tower()
		"keep":
			return _keep()
	return Node3D.new()


# ------------------------------------------------------------------ helpers

static func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


static func _box(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color)
	node.position = pos
	parent.add_child(node)
	return node


static func _roof(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	# PrismMesh is a triangular prism — a perfect pitched roof.
	var mesh := PrismMesh.new()
	mesh.size = size
	mesh.left_to_right = 0.5
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color)
	node.position = pos
	parent.add_child(node)
	return node


static func _cylinder(parent: Node, pos: Vector3, radius: float, height: float,
		color: Color, top_radius := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color)
	node.position = pos
	parent.add_child(node)
	return node


static func _sphere(parent: Node, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color)
	node.position = pos
	parent.add_child(node)
	return node


static func _flag(parent: Node, pos: Vector3, color: Color) -> void:
	_cylinder(parent, pos + Vector3(0, 0.45, 0), 0.03, 0.9, WOOD_DARK)
	_box(parent, pos + Vector3(0.26, 0.72, 0), Vector3(0.52, 0.3, 0.04), color)


# ------------------------------------------------------------------ buildings

static func _house() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0, 0.55, 0), Vector3(1.5, 1.1, 1.4), WALL_CREAM)
	_roof(root, Vector3(0, 1.45, 0), Vector3(1.8, 0.75, 1.7), ROOF_RED)
	_box(root, Vector3(0, 0.4, 0.72), Vector3(0.42, 0.8, 0.06), WOOD_DARK)      # door
	_box(root, Vector3(-0.45, 0.68, 0.72), Vector3(0.3, 0.3, 0.06), Color(1, 0.85, 0.4))  # window
	_box(root, Vector3(0.45, 0.68, 0.72), Vector3(0.3, 0.3, 0.06), Color(1, 0.85, 0.4))
	_box(root, Vector3(0.5, 1.75, -0.3), Vector3(0.28, 0.6, 0.28), STONE_DARK)  # chimney
	return root


static func _lumber_camp() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(-0.35, 0.45, -0.3), Vector3(1.1, 0.9, 1.0), WOOD)
	_roof(root, Vector3(-0.35, 1.15, -0.3), Vector3(1.35, 0.55, 1.25), Color(0.35, 0.5, 0.3))
	# Stacked logs.
	for i in 3:
		var log_node := _cylinder(root, Vector3(0.55, 0.22 + (0.4 if i == 2 else 0.0),
			-0.35 + 0.42 * (i % 2)), 0.2, 1.15, Color(0.62, 0.44, 0.27))
		log_node.rotation_degrees.z = 90.0
	# Stump + axe block.
	_cylinder(root, Vector3(0.55, 0.2, 0.6), 0.32, 0.4, Color(0.75, 0.58, 0.38))
	_flag(root, Vector3(-0.85, 1.35, -0.3), Color(0.35, 0.65, 0.35))
	return root


static func _quarry() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0, 0.12, 0), Vector3(1.8, 0.24, 1.8), Color(0.6, 0.58, 0.55))
	# Rock pile.
	_sphere(root, Vector3(-0.45, 0.42, -0.35), 0.52, STONE)
	_sphere(root, Vector3(0.35, 0.36, -0.5), 0.42, STONE_DARK)
	_sphere(root, Vector3(0.05, 0.62, -0.1), 0.4, STONE)
	_sphere(root, Vector3(-0.55, 0.28, 0.45), 0.34, STONE_DARK)
	# Wooden crane.
	_box(root, Vector3(0.7, 0.85, 0.45), Vector3(0.14, 1.7, 0.14), WOOD_DARK)
	var arm := _box(root, Vector3(0.25, 1.62, 0.45), Vector3(1.05, 0.12, 0.12), WOOD)
	arm.rotation_degrees.z = 8.0
	_box(root, Vector3(-0.22, 1.05, 0.45), Vector3(0.36, 0.36, 0.36), STONE)
	return root


static func _farm() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0, 0.1, 0), Vector3(1.85, 0.2, 1.85), Color(0.42, 0.3, 0.18))  # soil
	# Crop rows: little green cones with golden tips.
	for row in 3:
		for col in 4:
			var x := -0.66 + col * 0.44
			var z := -0.55 + row * 0.55
			_cylinder(root, Vector3(x, 0.42, z), 0.16, 0.5, Color(0.35, 0.68, 0.3), 0.02)
			_sphere(root, Vector3(x, 0.72, z), 0.09, Color(0.95, 0.78, 0.3))
	# Fence posts.
	for fx in [-0.9, 0.0, 0.9]:
		_box(root, Vector3(fx, 0.32, 0.92), Vector3(0.09, 0.5, 0.09), WOOD)
		_box(root, Vector3(fx, 0.32, -0.92), Vector3(0.09, 0.5, 0.09), WOOD)
	return root


static func _tower() -> Node3D:
	var root := Node3D.new()
	_cylinder(root, Vector3(0, 1.15, 0), 0.62, 2.3, STONE)
	_cylinder(root, Vector3(0, 2.42, 0), 0.78, 0.28, STONE_DARK)  # battlement ring
	for i in 6:
		var angle := TAU * float(i) / 6.0
		_box(root, Vector3(cos(angle) * 0.68, 2.68, sin(angle) * 0.68),
			Vector3(0.24, 0.3, 0.24), STONE)
	_cylinder(root, Vector3(0, 3.15, 0), 0.72, 0.85, ROOF_BLUE, 0.02)  # cone roof
	_box(root, Vector3(0, 0.45, 0.6), Vector3(0.4, 0.9, 0.08), WOOD_DARK)  # door
	_box(root, Vector3(0, 1.7, 0.6), Vector3(0.22, 0.34, 0.08), Color(1, 0.85, 0.4))
	_flag(root, Vector3(0, 3.55, 0), ROOF_BLUE)
	return root


static func _keep() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0, 0.9, 0), Vector3(1.9, 1.8, 1.9), STONE)
	# Corner turrets.
	for sx in [-0.85, 0.85]:
		for sz in [-0.85, 0.85]:
			_cylinder(root, Vector3(sx, 1.25, sz), 0.34, 2.5, STONE_DARK)
			_cylinder(root, Vector3(sx, 2.85, sz), 0.44, 0.75, ROOF_RED, 0.02)
	_roof(root, Vector3(0, 2.25, 0), Vector3(1.7, 0.95, 1.7), ROOF_RED)
	_box(root, Vector3(0, 0.55, 0.97), Vector3(0.55, 1.1, 0.08), WOOD_DARK)  # gate
	_box(root, Vector3(-0.55, 1.25, 0.97), Vector3(0.26, 0.36, 0.08), Color(1, 0.85, 0.4))
	_box(root, Vector3(0.55, 1.25, 0.97), Vector3(0.26, 0.36, 0.08), Color(1, 0.85, 0.4))
	_flag(root, Vector3(0, 2.75, 0), Color(0.95, 0.78, 0.25))
	return root
