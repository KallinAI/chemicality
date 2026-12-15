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
	// Folded leaves carry UVs from the midrib out to the serrated edge.
	if (COLOR.a < 0.5) {
		float veins = sin((UV.y - 0.32 * UV.x * UV.x) * 42.0 + pore * 1.7);
		float ribs_fade = 1.0 - smoothstep(0.02,0.19,fwidth(UV.y));
		float crest = smoothstep(0.64,1.0,veins) * ribs_fade;
		float edge = smoothstep(0.81,0.99,UV.y + 0.042 * pore);
		float stripe = (1.0 - smoothstep(0.0,0.085,UV.x)) * smoothstep(0.0,0.4,UV.y);
		if (reef) {
			tissue = mix(vec3(0.012,0.036,0.078),mix(vec3(0.022,0.47,0.56), vec3(0.14,0.58,0.34),variation),shell);
			tissue *= 0.6 + 0.8 * pore + 0.35 * variation + crest * 0.26;
			tissue = mix(tissue,vec3(0.87,0.28,0.075),edge);
			tissue += vec3(0.054,0.28,0.25) * stripe;
			tissue = mix(tissue, vec3(0.25,0.082,0.29) + tissue * 0.38, smoothstep(0.68,0.92,variation) * shell);
			light *= edge * 0.92;
		} else {
			tissue = mix(root_color.rgb, shell_color.rgb, shell) * (0.57 + pore * 0.74 + variation * 0.35 + crest * 0.26);
			tissue = mix(tissue,light_color.rgb,edge * 0.84 + 0.13 * stripe);
			light = light * (0.23 + 0.91 * edge) + stripe * 0.084;
		}
		pores = 0.0;
	}
	vec3 spores = vec3(0.0);
	if (COLOR.a > 0.55 && COLOR.a < 0.85) {
		float wave = UV.y + 0.051 * pore + 0.012 * sin(UV.x * 53.0);
		float gills = 0.5 + 0.5 * sin(87.0 * UV.x + 0.64 * patch);
		float tide = sin(wave * 33.0 + variation * 3.1);
		float margin = smoothstep(0.895, 0.995, wave);
		float line = smoothstep(0.84, 1.0, tide) * smoothstep(0.36, 0.83, wave);
		tissue = mix(vec3(0.026,0.018,0.067),vec3(0.43,0.06,0.17),smoothstep(0.13,1.0,wave));
		tissue *= 0.45 + 0.54 * COLOR.b + tide * 0.14 + gills * 0.19;
		spores = vec3(1.0,0.51,0.155) * (margin * 0.83 + line * 0.16);
		spores += vec3(0.096,0.016,0.084) * (0.26 + wave + gills * 0.54);
		light = 0.0;
		pores = 0.0;
	}
	ALBEDO = tissue;
	ROUGHNESS = glass ? 0.15 : 0.66 - shell * 0.28;
	SPECULAR = glass ? 0.78 : 0.34;
	EMISSION = spores + light_color.rgb * (light * 1.21 + pores * (0.20 + response * 0.3) + rim * (glass ? 0.22 : 0.035) * shell);
	if (COLOR.a < 0.5) {
		EMISSION += (reef ? vec3(0.002,0.21,0.24) : shell_color.rgb * 0.26) * (0.81 + 0.12 * cycle + response * 0.86) * shell;
	}
}
