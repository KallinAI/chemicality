extends RefCounted
## Restore vertex-baked contact shadows and keep glancing light on the painted armor.

static func apply(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		material.vertex_color_use_as_albedo = true
		if material.albedo_texture != null:
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			material.roughness = 0.58
			material.metallic_specular = 0.39
