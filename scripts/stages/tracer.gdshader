shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color;
uniform float age = 0.0;

void fragment() {
	// Ribbons carry global distance along the shot in U. Negative U marks
	// the flash at the barrel, drawn in the same batch and depth tested.
	float cross_section = abs(UV.y);
	float flash = step(UV.x, -0.1);
	float x = UV.x + 2.0;
	float dist = mix(cross_section, length(vec2(x, UV.y)), flash);
	float core = 1.0 - smoothstep(0.05, 0.21, dist);
	float halo = pow(max(0.0, 1.0 - dist), 2.8);
	float pulse = 1.0 - smoothstep(0.0, 0.19, abs(UV.x - age * 1.9));
	float fade = max(0.0, 1.0 - age);
	float energy = mix(0.57 + pulse * 0.58, 1.32 * fade, flash);
	ALBEDO = mix(tint.rgb, vec3(0.94, 1.0, 0.98), core * 0.72);
	ALPHA = (core * 0.85 + halo * 0.75) * energy * fade;
}
