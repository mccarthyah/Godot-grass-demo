extends Node3D
## Main scene: sets up sky, sun, ground, rocks, the grass field, the free
## camera and the wind control UI, then wires the UI to the grass shader.


func _ready() -> void:
	_setup_environment()
	_setup_sun()
	_setup_ground()
	_setup_rocks()

	var grass := GrassField.new()
	grass.name = "GrassField"
	add_child(grass)

	var camera := FreeCamera.new()
	camera.name = "FreeCamera"
	add_child(camera)

	var ui := WindUI.new()
	ui.name = "WindUI"
	add_child(ui)
	ui.wind_changed.connect(grass.set_wind)
	ui.density_changed.connect(grass.set_density)
	ui.emit_initial()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.33, 0.62)
	sky_mat.sky_horizon_color = Color(0.6, 0.69, 0.77)
	sky_mat.ground_bottom_color = Color(0.1, 0.12, 0.09)
	sky_mat.ground_horizon_color = Color(0.5, 0.56, 0.54)

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.fog_enabled = true
	env.fog_light_color = Color(0.64, 0.71, 0.79)
	env.fog_density = 0.011
	env.fog_sky_affect = 0.4

	env.tonemap_mode = Environment.TONE_MAPPER_ACES

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)


func _setup_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Low sun coming from roughly north-east so blades are backlit.
	sun.rotation_degrees = Vector3(-38.0, 150.0, 0.0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.96, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)


func _setup_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)

	var noise_tex := NoiseTexture2D.new()
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	noise_tex.noise = noise
	noise_tex.seamless = true
	noise_tex.width = 512
	noise_tex.height = 512

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = noise_tex
	mat.albedo_color = Color(0.3, 0.36, 0.18)
	mat.roughness = 1.0
	mat.uv1_scale = Vector3(60, 60, 1)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	ground.material_override = mat
	ground.position = Vector3(0, -0.02, 0)
	add_child(ground)


func _setup_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99

	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.5
	rock_mesh.height = 0.75
	rock_mesh.radial_segments = 9
	rock_mesh.rings = 5

	var rocks := Node3D.new()
	rocks.name = "Rocks"
	add_child(rocks)

	for i in 9:
		var mat := StandardMaterial3D.new()
		var g := rng.randf_range(0.32, 0.55)
		mat.albedo_color = Color(g, g * 0.98, g * 0.9)
		mat.roughness = 0.95

		var rock := MeshInstance3D.new()
		rock.mesh = rock_mesh
		rock.material_override = mat
		var s := rng.randf_range(0.5, 1.7)
		rock.scale = Vector3(
			s * rng.randf_range(0.8, 1.3),
			s * rng.randf_range(0.45, 0.8),
			s * rng.randf_range(0.8, 1.3)
		)
		rock.position = Vector3(rng.randf_range(-20, 20), 0.06 * s, rng.randf_range(-20, 20))
		rock.rotation = Vector3(
			rng.randf_range(-0.3, 0.3),
			rng.randf() * TAU,
			rng.randf_range(-0.3, 0.3)
		)
		rocks.add_child(rock)
