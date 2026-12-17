extends RefCounted

static func install(parent: Node3D, lobby := false) -> void:
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("288fdf")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("bfdfff")
	sky.ambient_light_energy = 0.74
	if not lobby:
		var dome := PanoramaSkyMaterial.new()
		dome.panorama = load("res://assets/textures/world/summer.png")
		sky.sky = Sky.new()
		sky.sky.radiance_size = Sky.RADIANCE_SIZE_64
		sky.sky.sky_material = dome
		sky.background_mode = Environment.BG_SKY
		sky.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var env := WorldEnvironment.new()
	env.environment = sky
	parent.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-40, -44, 0)
	sun.light_color = Color("ffebce")
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 9.0 if lobby else 35.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if lobby else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 0.95
	parent.add_child(sun)

	if lobby:
		var rim := DirectionalLight3D.new()
		rim.name = "SkyBounce"
		rim.rotation_degrees = Vector3(-15, 148, 0)
		rim.light_color = Color("94eaff")
		rim.light_energy = 1.2
		parent.add_child(rim)
