extends RefCounted
## Parts use local dimensions in metres. The baker combines fixed parts by rig joint.

static var _primitives: Dictionary = {}
static var _baked: Dictionary = {}
static var _material: StandardMaterial3D


static func part(shape: StringName, center: Vector3, dimensions: Vector3, tint: String,
		orientation: Vector3 = Vector3.ZERO) -> Array:
	return [shape, Transform3D(Basis.from_euler(orientation) * Basis.from_scale(dimensions), center), Color(tint)]


static func instance(parts: Array, cache_key: String, render_mask: int, shadows: bool = true) -> MeshInstance3D:
	if not _baked.has(cache_key):
		_baked[cache_key] = _combine(parts)
	var model := MeshInstance3D.new()
	model.mesh = _baked[cache_key]
	model.layers = render_mask
	if not shadows:
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model


static func _combine(parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	for piece: Array in parts:
		var source := _source(piece[0])
		var transform: Transform3D = piece[1]
		var tint: Color = piece[2]
		var start := vertices.size()
		var normal_matrix := transform.basis.inverse().transposed()
		var positions: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
		for i in positions.size():
			vertices.append(transform * positions[i])
			normals.append((normal_matrix * directions[i]).normalized())
			colors.append(tint)
		var texture_uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
		uv.append_array(texture_uv)
		for index: int in source[Mesh.ARRAY_INDEX]:
			triangles.append(start + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.84
	mesh.surface_set_material(0, _material)
	return mesh


static func _source(shape: StringName) -> Array:
	if not _primitives.has(shape):
		var mesh: PrimitiveMesh
		match shape:
			&"box":
				var box := BoxMesh.new()
				box.size = Vector3.ONE
				mesh = box
			&"band", &"cone":
				var cylinder := CylinderMesh.new()
				cylinder.radial_segments = 12
				cylinder.rings = 0
				cylinder.top_radius = 0.5 if shape == &"band" else 0.16
				cylinder.bottom_radius = 0.5
				cylinder.height = 1.0
				mesh = cylinder
			_:
				var ball := SphereMesh.new()
				ball.radial_segments = 12
				ball.rings = 7
				ball.radius = 0.5
				ball.height = 1.0
				mesh = ball
		_primitives[shape] = mesh.surface_get_arrays(0)
	return _primitives[shape]
