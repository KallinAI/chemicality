shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
#include "res://assets/art/scavenge/grade.gdshaderinc"
uniform vec4 tint : source_color;

void fragment() {
	// A dark footprint under the base fades into reflected light on the soil.
	float d = length(UV - vec2(0.5)) * 2.0;
	float foot = 1.0 - smoothstep(0.17, 0.39, d);
	float spill = pow(1.0 - smoothstep(0.18, 1.0, d), 2.0);
	ALBEDO = mix(tint.rgb, vec3(0.01, 0.025, 0.041), foot);
	ALPHA = 0.49 * foot + spill * (0.20 + 0.02 * sin(2.75 * TIME));
}
