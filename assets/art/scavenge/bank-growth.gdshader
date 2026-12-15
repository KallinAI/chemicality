shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 region_tint : source_color = vec4(0.4, 0.44, 0.46, 1.0);
uniform vec4 vein_tint : source_color;
uniform vec4 ridge_color : source_color;
uniform vec4 ridge_light : source_color;
uniform bool suspended;
varying vec3 world;
varying vec3 face_ws;

void vertex() {
	if (suspended && COLOR.b > 0.9) {
		float slow = TIME * 0.69 + dot(VERTEX.xz, vec2(0.053, 0.074));
		VERTEX.y += 0.48 * sin(slow);
		// The last ring of a trailing filament shares the bell's drift.
		if (abs(COLOR.g - 0.82) < 0.04) {
			VERTEX.xz += vec2(sin(slow * 1.7 + UV.y * 5.1), cos(slow * 1.38)) * (1.0 - UV.y) * 1.24;
		}
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face_ws = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Accretion mouths slowly tension against their rigid outer mineral casing.
	// Excursion is under a centimetre, within the surveyed solid-cell margin.
	float breath = sin(TIME * 0.38 + dot(world.xz, vec2(0.23, 0.19)));
	VERTEX += NORMAL * breath * COLOR.a * 0.008;
}

void fragment() {
	vec3 n = normalize(face_ws);
	vec3 weight = pow(abs(n), vec3(4.0));
	weight /= max(0.001, weight.x + weight.y + weight.z);
	vec3 scan = texture(grain, world.zy * 0.87).rgb * weight.x;
	scan += texture(grain, world.xz * 0.87).rgb * weight.y;
	scan += texture(grain, world.xy * 0.87).rgb * weight.z;
	float fine = dot(scan, vec3(0.3, 0.56, 0.14));
	float seams = sin(world.y * 12.0 - dot(world.xz, vec2(6.1, -4.3)) + fine * 4.7);
	float split = smoothstep(0.81, 0.98, seams);
	float oxidized = smoothstep(0.61, 0.83, fine) * smoothstep(0.20, 0.80, sin(world.x * 0.23 + world.z * 0.31));
	vec3 stone = region_tint.rgb * (0.54 + fine * 0.73);
	stone = mix(stone, vec3(0.29, 0.25, 0.21), oxidized * 0.19);
	stone *= 1.0 - split * 0.15;
	float inclusion = COLOR.g * 0.9;
	float vein = smoothstep(0.38, 0.97, seams) * (0.08 + 0.32 * COLOR.a);
	float pulse = 0.84 + 0.16 * sin(TIME * 1.7 - world.y * 3.0 + world.x * 0.71);
	vec3 quartz = mix(vein_tint.rgb, vec3(0.91, 0.96, 0.83), 0.25 + fine * 0.24);
	ALBEDO = mix(stone, quartz, inclusion) * COLOR.r;
	EMISSION = vein_tint.rgb * (inclusion * (0.10 + 0.37 * COLOR.a) + vein * 0.29) * pulse;
	vec2 slope = texture(relief, vec2(world.x + world.z * 0.61, world.y) * 1.18).rg * 2.0 - 1.0;
	vec3 offset = vec3(slope.x, -slope.y, slope.x * 0.61);
	offset -= n * dot(n, offset);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * offset * 0.23);
	float mica = smoothstep(0.74, 0.85, fine) * (1.0 - split);
	ROUGHNESS = mix(0.87 - fine * 0.17, 0.36, max(inclusion * 0.72, mica * 0.47));
	SPECULAR = 0.30 + inclusion * 0.12;
	if (COLOR.b > 0.9) {
		float wash = 0.72 + 0.28 * sin(UV.x * 6.28 + fine * 1.9 - world.y * 0.23);
		float stream = 0.81 + 0.19 * sin(world.y * 2.4 + TIME * 2.8 + UV.x * 1.2);
		if (suspended) { stream *= 0.86 + 0.32 * sin(TIME * 1.47 + world.y * 0.74); }
		ALBEDO = ridge_color.rgb * COLOR.r * (0.56 + 0.84 * fine + 0.28 * wash);
		EMISSION = ridge_color.rgb * 0.089 + ridge_light.rgb * COLOR.g * wash * stream * 1.32;
		ROUGHNESS = 0.89 - COLOR.g * 0.51;
	}
}
