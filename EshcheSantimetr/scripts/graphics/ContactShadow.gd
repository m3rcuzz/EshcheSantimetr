extends Node3D

const SHADER := preload("res://scripts/graphics/ContactShadow.gdshader")

var target: Node3D
var _mesh: MeshInstance3D
var _fade: ShaderMaterial
var _update_in := 0.0

static func make(size: Vector2, opacity: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = size
	mesh.mesh = surface
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("opacity", opacity)
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

func _ready() -> void:
	_mesh = make(Vector2(2.94, 1.63), 0.34)
	_mesh.visible = false
	_fade = _mesh.material_override
	add_child(_mesh)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	_update_in -= delta
	if _update_in > 0.0:
		return
	_update_in += 1.0 / 30.0
	var point := target.global_position
	var probe := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.18, point - Vector3.UP * 2.7, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(probe)
	_mesh.visible = not hit.is_empty()
	if hit.is_empty():
		return
	var normal: Vector3 = hit.normal
	var right := target.global_basis.x.slide(normal).normalized()
	if right.length_squared() < 0.05:
		right = Vector3.RIGHT.slide(normal).normalized()
	_mesh.global_transform = Transform3D(Basis(right, normal, right.cross(normal)), hit.position + normal * 0.013)
	var floor_point: Vector3 = hit.position
	_fade.set_shader_parameter("opacity", lerpf(0.36, 0.14, clampf((point.y - floor_point.y - 0.4) / 1.05, 0.0, 1.0)))
