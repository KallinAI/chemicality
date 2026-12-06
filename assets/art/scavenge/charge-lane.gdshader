shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

#include "res://assets/art/scavenge/grade.gdshaderinc"

uniform bool locked = false;
uniform float progress = 0.0;

void fragment() {
	float edge = abs(UV.y - 0.5) * 2.0;
	float rail = smoothstep(0.82, 0.90, edge) * (1.0 - smoothstep(0.94, 1.0, edge));
	float end_fade = smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.90, 1.0, UV.x));
	float sweep = 1.0 - smoothstep(0.03, 0.16, abs(UV.x - progress));
	vec3 ember = vec3(0.94, 0.28, 0.08);
	ALBEDO = mix(ember, vec3(1.0, 0.66, 0.34), rail);
	ALPHA = end_fade * ((locked ? 0.14 : 0.07) + rail * (locked ? 0.68 : 0.32) + sweep * 0.12);
}
