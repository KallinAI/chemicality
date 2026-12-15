shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://assets/art/scavenge/growth-motion.gdshaderinc"

uniform vec4 web_color : source_color;

void fragment() {
	// UV runs from the midrib out to either margin, then up to the tip.
	float side = abs(UV.x);
	float height = UV.y;
	float rib = 1.0 - smoothstep(0.013, 0.085, side);
	float margin = smoothstep(0.80, 0.98, side);
	float branch = height * 3.7 - side * (0.89 - height * 0.67) + 0.13 * sin(4.2 * side + variation * 5.0);
	float bead = smoothstep(0.43, 0.49, fract(branch)) * (1.0 - smoothstep(0.50, 0.56, fract(branch)));
	bead *= smoothstep(0.55, 0.69, side) * (1.0 - smoothstep(0.7, 0.79, side));
	float vein = 1.0 - smoothstep(0.01, 0.055 + fwidth(branch), abs(fract(branch + 0.5) - 0.5));
	vein *= 1.0 - smoothstep(0.04, 0.47, fwidth(branch));
	float lines = max(rib * 0.68, max(margin, vein * 0.48));
	float phase = TIME * 1.44 + variation * 6.28 - world.y * 1.23;
	float pulse = 0.74 + 0.16 * sin(phase) + 0.40 * response;
	float pearl = smoothstep(0.81, 0.94, height) * (1.0 - side) + bead;
	vec3 film = web_color.rgb * (0.34 + height * 0.46 + 0.24 * variation);
	ALBEDO = mix(film, light_color.rgb, lines * 0.32);
	EMISSION = light_color.rgb * (0.14 * lines + 0.72 * pearl + 0.12 * response) * pulse;
	ALPHA = 0.33 + 0.39 * lines + 0.17 * height;
}
