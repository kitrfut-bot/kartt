class_name Level
extends Node3D
## Both arenas use the same collision geometry for movement and navigation.

const SHADOW_RANGE := [24.0, 36.0, 58.0, 79.0, 92.0]
const HALF := 24.0                       ## arena is 48 x 48 m
const WALL_H := 5.0
const PLATFORM_H := 1.4
const Foundry := preload("res://scripts/foundry.gd")

## [center, size, pitch_degrees, kind]   kind: floor | wall | cover | platform
var BLOCKS: Array = [
	[Vector3(0, -0.5, 0), Vector3(48, 1, 48), 0.0, &"floor"],
	[Vector3(0, WALL_H * 0.5, -HALF - 0.5), Vector3(50, WALL_H, 1), 0.0, &"wall"],
	[Vector3(0, WALL_H * 0.5, HALF + 0.5), Vector3(50, WALL_H, 1), 0.0, &"wall"],
	[Vector3(-HALF - 0.5, WALL_H * 0.5, 0), Vector3(1, WALL_H, 50), 0.0, &"wall"],
	[Vector3(HALF + 0.5, WALL_H * 0.5, 0), Vector3(1, WALL_H, 50), 0.0, &"wall"],
]
const PORT_BLOCKS := [
	# centre platform with a ramp on each side
	[Vector3(0, PLATFORM_H * 0.5, 0), Vector3(10, PLATFORM_H, 10), 0.0, &"platform"],
	# pillars
	[Vector3(-14, 2.5, -14), Vector3(1.4, 5, 1.4), 0.0, &"wall"],
	[Vector3(14, 2.5, -14), Vector3(1.4, 5, 1.4), 0.0, &"wall"],
	[Vector3(-14, 2.5, 14), Vector3(1.4, 5, 1.4), 0.0, &"wall"],
	[Vector3(14, 2.5, 14), Vector3(1.4, 5, 1.4), 0.0, &"wall"],
	# crates and low walls for cover
	[Vector3(-8, 1.0, 9), Vector3(2, 2, 2), 0.0, &"cover"],
	[Vector3(-10.5, 0.6, 9.8), Vector3(1.2, 1.2, 1.2), 0.0, &"cover"],
	[Vector3(9, 1.0, 8), Vector3(2, 2, 2), 0.0, &"cover"],
	[Vector3(-9, 1.0, -8), Vector3(2, 2, 2), 0.0, &"cover"],
	[Vector3(8.5, 1.0, -9), Vector3(2, 2, 2), 0.0, &"cover"],
	[Vector3(11, 0.6, -6.5), Vector3(1.2, 1.2, 1.2), 0.0, &"cover"],
	[Vector3(-18, 0.6, 0), Vector3(0.6, 1.2, 7), 0.0, &"cover"],
	[Vector3(18, 0.6, 0), Vector3(0.6, 1.2, 7), 0.0, &"cover"],
	[Vector3(0, 0.6, -17), Vector3(8, 1.2, 0.6), 0.0, &"cover"],
	[Vector3(0, 0.6, 18), Vector3(8, 1.2, 0.6), 0.0, &"cover"],
	[Vector3(-20, 1.0, -20), Vector3(3, 2, 3), 0.0, &"cover"],
	[Vector3(20, 1.0, 20), Vector3(3, 2, 3), 0.0, &"cover"],
	[Vector3(-20, 1.0, 20), Vector3(3, 2, 3), 0.0, &"cover"],
	[Vector3(20, 1.0, -20), Vector3(3, 2, 3), 0.0, &"cover"],
]

## Four spawn slots per side. Blue (the player's squad) starts south, red north. Slot 0 is the player.
var blue_spawns: Array[Vector3] = [Vector3(3, 0.1, 21), Vector3(-3, 0.1, 21), Vector3(9, 0.1, 21), Vector3(-9, 0.1, 21)]
var red_spawns: Array[Vector3] = [Vector3(-3, 0.1, -21), Vector3(3, 0.1, -21), Vector3(-9, 0.1, -21), Vector3(9, 0.1, -21)]
var nav_region: NavigationRegion3D

var _port: Node3D
var _sun: DirectionalLight3D
var _env: Environment
var _apron: ShaderMaterial

var map_id := -1
var simulation_only := false

func _ready() -> void:
	var foundry := (Net.active_rules().map_id if map_id < 0 else map_id) == 1
	if foundry:
		blue_spawns = Foundry.spawns(1.0)
		red_spawns = Foundry.spawns(-1.0)
		BLOCKS.append_array(Foundry.blocks())
		for x in [-13.0, 13.0]:
			_add_ramps(x, 5.0, 5.0, 8.0, Foundry.HEIGHT)
	else:
		BLOCKS.append_array(PORT_BLOCKS)
		_add_ramps(0.0, 4.0, 5.0, 7.0, PLATFORM_H)
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	add_child(nav_region)
	for b: Array in BLOCKS:
		_add_block(nav_region, b[0], b[1], b[2], b[3])
	if not simulation_only:
		if foundry:
			Foundry.new().build(self, BLOCKS)
		else:
			_build_harbor()
		_add_environment(foundry)
	_add_markers(foundry)
	_bake_navigation()

func _add_ramps(x: float, width: float, edge: float, run: float, height: float) -> void:
	# Ramp: a tilted slab whose top surface runs from the platform edge down to the floor.
	var ang := atan(height / run)
	var length := sqrt(run * run + height * height)
	var thick := 0.6
	var top_mid_z := edge + run * 0.5
	for sgn in [1.0, -1.0]:
		var normal := Vector3(0, cos(ang), sin(ang) * sgn)
		var center := Vector3(x, height * 0.5, top_mid_z * sgn) - normal * thick * 0.5
		BLOCKS.append([center, Vector3(width, thick, length), rad_to_deg(ang) * sgn, &"platform"])

func _add_block(parent: Node, center: Vector3, size: Vector3, pitch_deg: float, kind: StringName) -> void:
	var body := StaticBody3D.new()
	if kind == &"platform":
		body.set_meta(&"surface", &"metal")
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	body.rotation.x = deg_to_rad(pitch_deg)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)

func _build_harbor() -> void:
	# The model stores contact shading and weathering in vertex colors; batches share one atlas.
	_port = preload("res://art/harbor/port.glb").instantiate()
	add_child(_port)
	var surfaces := StandardMaterial3D.new()
	surfaces.albedo_texture = preload("res://art/harbor/steel.webp")
	surfaces.vertex_color_use_as_albedo = true
	surfaces.roughness = 0.94
	var stencil := surfaces.duplicate() as StandardMaterial3D
	stencil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	stencil.alpha_scissor_threshold = 0.45
	var foliage := stencil.duplicate() as StandardMaterial3D
	foliage.cull_mode = BaseMaterial3D.CULL_DISABLED
	foliage.alpha_scissor_threshold = 0.47
	foliage.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lines := surfaces.duplicate() as StandardMaterial3D
	lines.cull_mode = BaseMaterial3D.CULL_DISABLED
	for batch: MeshInstance3D in _port.get_children():
		match batch.name:
			&"Markings":
				batch.material_override = stencil
			&"Grass", &"Brush", &"Crown", &"Leaves":
				batch.material_override = foliage
			&"Lines":
				batch.material_override = lines
			_:
				batch.material_override = surfaces
		if batch.name in [&"Markings", &"Grass", &"Brush", &"Fittings", &"Lines", &"Offshore", &"Leaves"]:
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_apron = ShaderMaterial.new()
	_apron.shader = preload("res://art/harbor/apron.gdshader")
	_apron.set_shader_parameter("markings", preload("res://art/harbor/apron.webp"))
	_apron.set_shader_parameter("aggregate", preload("res://art/harbor/aggregate.webp"))
	_add_plane(HALF * 2.0, 0.0, _apron)
	var ocean := ShaderMaterial.new()
	ocean.shader = preload("res://art/harbor/tide.gdshader")
	ocean.set_shader_parameter("ripples", preload("res://art/harbor/current.webp"))
	_add_plane(960.0, -2.2, ocean)

func _add_plane(width: float, height: float, material: Material) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * width
	plane.material = material
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.position.y = height
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

func _add_environment(foundry: bool) -> void:
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://art/harbor/headlands.webp")
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = panorama
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("c2d2df")
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 14.0
	_env.fog_depth_end = 126.0
	_env.fog_depth_curve = 1.22
	_env.fog_light_color = Color("dfcdb4")
	_env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-34, -51, 0)
	_sun.light_color = Color("ffe2b7")
	_sun.light_energy = 0.99
	_sun.shadow_bias = 0.046
	_sun.shadow_normal_bias = 0.79
	if foundry:
		_sun.rotation_degrees = Vector3(-39, 47, 0)
		_sun.light_color = Color("ffcf94")
		_sun.light_energy = 1.14
		_env.ambient_light_color = Color("b5cee4")
		_env.fog_light_color = Color("ffca98")
		_env.fog_depth_end = 85.0
	add_child(_sun)
	Settings.quality_changed.connect(_apply_quality)
	_apply_quality()

func _apply_quality() -> void:
	var quality := Settings.quality
	var hdr := quality >= 3  # Tone curve for SDR output on Compatibility.
	_sun.shadow_enabled = quality > 0
	match quality:
		0, 1:
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		4:
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		_:
			_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = SHADOW_RANGE[quality]
	_sun.directional_shadow_blend_splits = hdr
	_env.ambient_light_energy = 0.79 if hdr else 0.7
	_env.fog_enabled = quality > 0
	_env.fog_density = 0.49 if hdr else 0.43
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES if hdr else Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 2.0
	_env.tonemap_exposure = 0.99 if hdr else 0.95
	_env.adjustment_enabled = hdr
	_env.adjustment_contrast = 0.99
	_env.adjustment_saturation = 0.94
	if not _port:
		return
	_apron.set_shader_parameter("relief", quality >= 2)
	for detail in ["Fittings", "Brush", "Awnings", "Lines"]:
		_port.get_node(detail).visible = quality >= 1
	_port.get_node("Offshore").visible = quality >= 2
	_port.get_node("Leaves").visible = quality >= 2

func _add_markers(foundry: bool) -> void:
	# Keep Port’s approach markers on the flat floor beyond each baked ramp transition.
	var points := Foundry.waypoints() if foundry else [Vector3(-16, 0, -4), Vector3(16, 0, 4), Vector3(-4, 0, -20), Vector3(4, 0, 21),
			Vector3(-20, 0, 8), Vector3(20, 0, -8), Vector3(-6, 0, 6), Vector3(7, 0, -5), Vector3(0, 0, 14), Vector3(0, 0, -14)]
	for p in points:
		var m := Marker3D.new()
		m.position = p
		m.add_to_group("waypoints")
		add_child(m)

func _bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.agent_radius = 0.5
	nm.agent_height = 1.75      # whole multiples of the 0.25 voxel avoid precision warnings
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh(false)       # synchronous: the arena is small
