shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

#include "res://assets/art/scavenge/grade.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.2, 0.8, 0.9, 0.35);
uniform float ring_strength : hint_range(0.0, 1.0) = 0.0;

uniform bool contact = false;
uniform float fuse_remaining = -1.0;

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float dist = length(d);
	float soft = 1.0 - smoothstep(0.0, 1.0, dist);
	ALBEDO = tint.rgb;
	if (contact) {
		// A dense contact patch at the feet with a wider, softer penumbra.
		float core = 1.0 - smoothstep(0.13, 0.53, dist);
		ALPHA = tint.a * (0.53 * core + 0.57 * soft);
	} else {
		float theta = atan(d.y, d.x);
		float dash = smoothstep(0.15, 0.5, cos(theta * 18.0));
		float rim = (1.0 - smoothstep(0.013, 0.035, abs(dist - 0.90))) * mix(0.35, 1.0, dash);
		ALPHA = tint.a * mix(soft * soft, 0.25 * soft + rim * 0.9, ring_strength);
	}
	if (fuse_remaining >= 0.0) {
		// The outer perimeter always shows the full blast radius.
		float sweep = 1.0 - smoothstep(0.014, 0.047, abs(dist - 0.90*fuse_remaining));
		ALBEDO = mix(tint.rgb, vec3(1.0, 0.91, 0.67), sweep);
		ALPHA = max(ALPHA, 0.88*sweep);
	}
}
