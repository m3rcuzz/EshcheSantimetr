@tool
class_name SofaModel
extends RefCounted

static var _rounded_meshes: Dictionary[Vector4, ArrayMesh] = {}


static func build(root: Node3D, palette: StringName = &"sofa", quality: int = 1) -> void:
	var colors := ["914837", "d57b49", "c86b40", "ec9c68", "a85236", "4f8984"]
	match palette:
		&"sofa_fir":
			colors = ["294f4a", "528878", "467969", "8eb1a0", "376659", "ad714a"]
		&"sofa_berry":
			colors = ["5c343f", "9c5869", "874b5c", "c98e91", "6d3748", "af8160"]
	var frame := finish(Color(colors[0]), 0.88, true)
	var fabric := finish(Color(colors[1]), 0.96, true)
	var back_fabric := finish(Color(colors[2]), 0.96, true)
	var piping := finish(Color(colors[3]), 0.92)
	var dark_welt := finish(Color(colors[4]), 0.95)
	var oak := finish(Color("57382d"), 0.57)
	var felt := finish(Color("262826"), 0.89)
	var label := finish(Color(colors[5]), 0.82)
	var cream_label := finish(Color("e6c691"), 0.79)

	beveled_box(root, Vector3(2.22, 0.30, 0.96), Vector3(0, -0.22, 0), 0.11, frame)
	beveled_box(root, Vector3(2.16, 0.51, 0.19), Vector3(0, 0.16, -0.38), 0.075, frame)
	beveled_box(root, Vector3(2.01, 0.024, 0.026), Vector3(0, -0.22, 0.474), 0.011, dark_welt)
	for side in [-1.0, 1.0]:
		var arm_x: float = side * 0.99
		beveled_box(root, Vector3(0.253, 0.33, 0.90), Vector3(arm_x, -0.014, 0.033), 0.12, fabric)
		beveled_box(root, Vector3(0.190, 0.020, 0.68), Vector3(arm_x, 0.135, 0.033), 0.009, piping)
		beveled_box(root, Vector3(0.034, 0.056, 0.16), Vector3(side * 1.116, -0.036, 0.071), 0.016, label)
		beveled_box(root, Vector3(0.039, 0.020, 0.115), Vector3(side * 1.125, -0.035, 0.071), 0.009, cream_label)
		if quality > 0:
			for edge in [-0.069, 0.069]:
				beveled_box(root, Vector3(0.016, 0.022, 0.021), Vector3(side * 1.130, -0.035, 0.071 + float(edge)), 0.006, dark_welt)
		for front in [-1.0, 1.0]:
			var foot_position := Vector3(side * 0.88, -0.375, front * 0.32)
			var foot := _cylinder(root, 0.058, 0.042, 0.133, foot_position, oak)
			foot.rotation.z = -side * 0.19
			_cylinder(root, 0.045, 0.043, 0.022, foot_position - Vector3(0, 0.061, 0), felt)
	for index in [-1.0, 0.0, 1.0]:
		var x: float = index * 0.566
		beveled_box(root, Vector3(0.559, 0.178, 0.684), Vector3(x, -0.086, 0.113), 0.079, fabric)
		beveled_box(root, Vector3(0.493, 0.021, 0.011), Vector3(x, -0.092, 0.455), 0.005, piping)
		var back := beveled_box(root, Vector3(0.551, 0.429, 0.154), Vector3(x, 0.195, -0.294), 0.070, back_fabric)
		back.rotation.x = -0.15
		if quality > 0:
			for button_x in [-0.125, 0.125]:
				var button := _cylinder(back, 0.016, 0.021, 0.012, Vector3(button_x, 0.014, 0.078), dark_welt)
				button.rotation.x = PI * 0.5


static func finish(color: Color, roughness: float, linen: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if linen and ResourceLoader.exists("res://materials/linen.png"):
		material.albedo_texture = load("res://materials/linen.png") as Texture2D
		material.normal_texture = load("res://materials/linen_normal.png") as Texture2D
		material.normal_enabled = material.normal_texture != null
		material.normal_scale = 0.52
		material.uv1_scale = Vector3(2.3, 2.3, 2.3)
		material.uv1_triplanar = true
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


static func beveled_box(root: Node3D, size: Vector3, center: Vector3, radius: float, material: StandardMaterial3D) -> MeshInstance3D:
	var key := Vector4(size.x, size.y, size.z, radius)
	if not _rounded_meshes.has(key):
		_rounded_meshes[key] = _rounded_box(size, minf(radius, minf(size.x, minf(size.y, size.z)) * 0.49))
	var instance := MeshInstance3D.new()
	instance.position = center
	instance.mesh = _rounded_meshes[key]
	instance.material_override = material
	root.add_child(instance)
	return instance


static func _cylinder(root: Node3D, top_radius: float, base_radius: float, height: float, center: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top_radius
	shape.bottom_radius = base_radius
	shape.height = height
	shape.radial_segments = 10
	shape.rings = 0
	var instance := MeshInstance3D.new()
	instance.position = center
	instance.mesh = shape
	instance.material_override = material
	root.add_child(instance)
	return instance


static func _rounded_box(size: Vector3, radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size * 0.5
	var inner := half - Vector3.ONE * radius
	for normal: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3.RIGHT if absf(normal.y) > 0.5 else normal.cross(Vector3.UP)
		var v := normal.cross(u)
		var u_half := u.abs().dot(half)
		var v_half := v.abs().dot(half)
		var outer_u := _axis_samples(u_half, radius)
		var outer_v := _axis_samples(v_half, radius)
		var face := normal * normal.abs().dot(half)
		for row in outer_v.size() - 1:
			for column in outer_u.size() - 1:
				var a := Vector2(outer_u[column], outer_v[row])
				var b := Vector2(outer_u[column + 1], outer_v[row])
				var c := Vector2(outer_u[column + 1], outer_v[row + 1])
				var d := Vector2(outer_u[column], outer_v[row + 1])
				for point: Vector2 in [a, d, b, b, d, c]:
					var raw := face + u * point.x + v * point.y
					var rounded_center := raw.clamp(-inner, inner)
					var surface_normal := (raw - rounded_center).normalized()
					tool.set_normal(surface_normal)
					tool.set_uv(Vector2(point.x / u_half, point.y / v_half) * 0.5 + Vector2(0.5, 0.5))
					tool.add_vertex(rounded_center + surface_normal * radius)
	tool.index()
	tool.generate_tangents()
	return tool.commit()


static func _axis_samples(half: float, radius: float) -> PackedFloat32Array:
	if radius < 0.020:
		return PackedFloat32Array([-half, -half + radius, half - radius, half])
	return PackedFloat32Array([-half, -half + radius * 0.46, -half + radius, half - radius, half - radius * 0.46, half])
