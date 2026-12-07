class_name GraphicsBoost
extends RefCounted


static func apply(root: Node, indoor: bool = true, quality: int = 0, reduced: bool = false) -> void:
	var viewport := root.get_viewport()
	var preset := clampi(quality, 0, 3) if not reduced else 0
	var rendering_method := RenderingServer.get_current_rendering_method()
	var advanced := rendering_method == "forward_plus"
	var msaa := Viewport.MSAA_DISABLED
	if preset == 1:
		msaa = Viewport.MSAA_2X
	elif preset >= 2:
		msaa = Viewport.MSAA_4X
	viewport.msaa_3d = msaa
	if advanced:
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if preset >= 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_occlusion_culling = preset >= 2

	var world := root.get_node_or_null("WorldEnvironmentBoost") as WorldEnvironment
	if world == null:
		world = WorldEnvironment.new()
		world.name = "WorldEnvironmentBoost"
		root.add_child(world)
	world.environment = _make_environment(indoor, preset, advanced)

	var sun := root.get_node_or_null("SunBoost") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "SunBoost"
		root.add_child(sun)
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_color = Color(1.0, 0.88, 0.74)
	sun.light_energy = 0.70 if indoor else 1.15
	sun.shadow_enabled = preset >= 1
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 23.0 if indoor else 40.0


static func _make_environment(indoor: bool, quality: int, advanced: bool) -> Environment:
	var environment := Environment.new()
	if indoor:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color("#283c47")
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("#e0e9fa")
		environment.ambient_light_energy = 0.68
		environment.ambient_light_sky_contribution = 0.0
	else:
		var sky_material := ProceduralSkyMaterial.new()
		sky_material.sky_top_color = Color(0.22, 0.38, 0.65)
		sky_material.sky_horizon_color = Color(0.7, 0.78, 0.85)
		sky_material.ground_horizon_color = Color(0.55, 0.55, 0.5)
		var sky := Sky.new()
		sky.sky_material = sky_material
		environment.background_mode = Environment.BG_SKY
		environment.sky = sky
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	if advanced:
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		environment.tonemap_exposure = 1.0
		environment.ssao_enabled = quality >= 2
		environment.ssao_radius = 1.1
		environment.ssao_intensity = 1.65
		environment.ssil_enabled = quality == 3
		environment.glow_enabled = quality == 3
		environment.glow_intensity = 0.5
		environment.glow_bloom = 0.035
	environment.fog_enabled = quality >= 2
	environment.fog_light_color = Color("#bac8ca")
	environment.fog_density = 0.003
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.02
	environment.adjustment_saturation = 1.04
	return environment


static func pbr_material(albedo_path: String, normal_path: String = "", uv_scale: float = 1.0, roughness: float = 0.8) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(albedo_path) as Texture2D
	if not normal_path.is_empty():
		material.normal_texture = load(normal_path) as Texture2D
		material.normal_enabled = material.normal_texture != null
		material.normal_scale = 0.7
	material.roughness = roughness
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * uv_scale
	return material
