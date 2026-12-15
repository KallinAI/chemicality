shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 root_color : source_color;
uniform vec4 shell_color : source_color;
#include "res://assets/art/scavenge/growth-motion.gdshaderinc"

void fragment() {
	vec2 st = vec2(world.x + world.z * 0.58, world.y + world.z * 0.24);
	float pore = texture(grain, st * 0.57).g;
	float patch = texture(grain, st * vec2(0.42, 0.099)).r;
	float ribs = sin(st.y * 6.4 + st.x * 2.7 + pore * 5.2 + 3.1 * patch);
	float rim = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	rim *= rim;
	float cycle = sin(TIME * 1.8 - world.y * 1.72 + variation * 6.28);
	float shell = smoothstep(0.07, 0.90, COLOR.r + (pore - 0.53) * 0.28);
	vec3 tissue = mix(root_color.rgb, shell_color.rgb, shell);
	tissue *= COLOR.b * (0.37 + pore * 0.68 + variation * 0.31 + patch * 0.41);
	float freckles = smoothstep(0.39, 0.63, pore + patch * 0.33);
	tissue = mix(tissue, root_color.rgb, 0.27 * freckles);
	float lamella = smoothstep(0.73, 0.98, ribs);
	tissue *= 1.0 - lamella * 0.19;
	float light = COLOR.g * (0.68 + 0.21 * cycle + 0.72 * response);
	tissue += light_color.rgb * (light * 0.22 + rim * 0.056);
	float pores = smoothstep(0.45, 0.71, pore + 0.26 * patch) * lamella * shell;
	ALBEDO = tissue;
	ROUGHNESS = glass ? 0.15 : 0.66 - shell * 0.28;
	SPECULAR = glass ? 0.78 : 0.34;
	EMISSION = light_color.rgb * (light * 1.21 + pores * (0.20 + response * 0.3) + rim * (glass ? 0.22 : 0.035) * shell);
}
