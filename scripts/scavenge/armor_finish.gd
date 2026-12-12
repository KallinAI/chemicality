extends RefCounted
## One geological finish per shared surface; stress seams remain per-actor emitters.

const SURFACE = preload("res://assets/art/scavenge/armor-surface.gdshader")

static func apply(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		if material == null:
			continue
		if material.emission_enabled:
			material.vertex_color_use_as_albedo = true
			continue
		var finish := ShaderMaterial.new()
		finish.shader = SURFACE
		finish.set_shader_parameter("pigment", material.albedo_color)
		finish.set_shader_parameter("base_roughness", material.roughness)
		finish.set_shader_parameter("quartz", "quartz" in material.resource_name)
		mesh.surface_set_material(i, finish)
