shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 root_color : source_color;
uniform vec4 shell_color : source_color;
uniform vec4 light_color : source_color;
uniform bool pliable;
uniform bool glass;
varying vec3 world;
varying float variation;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	variation = fract(sin(dot(root.xz, vec2(0.11, 0.37))) * 217.9);
	// Different exposures curl the upper limbs away from the prevailing wind.
	float crown = smoothstep(0.23, 0.97, VERTEX.y);
	vec2 gust = vec2(sin(variation * 19.0), cos(variation * 19.0));
	VERTEX.y += (glass ? 0.11 : 0.28) * dot(VERTEX.xz, gust) * crown;
	VERTEX.xz += gust * (variation - 0.5) * crown * 0.31;
	// Bend in local space to keep the crown and suspended seed sacs coupled.
	if (pliable) {
		float wind = sin(TIME * 0.78 + root.x * 0.47 + root.z * 0.51);
		VERTEX.x += wind * max(VERTEX.y, 0.0) * max(VERTEX.y, 0.0) * 0.012;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 st = vec2(world.x + world.z * 0.58, world.y + world.z * 0.24);
	float pore = texture(grain, st * 0.57).g;
	float patch = texture(grain, st * vec2(0.42, 0.099)).r;
	float ribs = sin(st.y * 8.1 + st.x * 2.1 + pore * 5.2);
	float rim = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	rim *= rim;
	float cycle = sin(TIME * 1.8 - world.y * 1.72 + variation * 6.28);
	float shell = smoothstep(0.07, 0.90, COLOR.r + (pore - 0.53) * 0.28);
	vec3 tissue = mix(root_color.rgb, shell_color.rgb, shell);
	tissue *= COLOR.b * (0.45 + pore * 0.45 + variation * 0.33 + patch * 0.32);
	float freckles = smoothstep(0.54, 0.71, pore + patch * 0.33);
	tissue = mix(tissue, root_color.rgb, 0.27 * freckles);
	float lamella = smoothstep(0.73, 0.98, ribs);
	tissue *= 1.0 - lamella * 0.19;
	float light = COLOR.g * (0.79 + 0.19 * cycle);
	tissue += light_color.rgb * (light * 0.26 + rim * 0.061);
	ALBEDO = tissue;
	ROUGHNESS = glass ? 0.15 : 0.66 - shell * 0.28;
	SPECULAR = glass ? 0.78 : 0.34;
	EMISSION = light_color.rgb * (light * 1.23 + rim * (glass ? 0.22 : 0.035) * shell);
}
