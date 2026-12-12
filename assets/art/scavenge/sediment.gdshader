shader_type spatial;

uniform sampler2D surface_art : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D deposits : filter_linear_mipmap, repeat_enable;
uniform vec4 stone : source_color;
uniform vec4 mineral_light : source_color;
uniform int facies;
uniform vec3 wreck_at;
uniform vec3 beacon_at;
varying vec3 world;
varying vec3 surface;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// The unmodified Gravelly Sand scan covers 2.5m. Every PBR channel uses
	// the same two rotated projections and blend, including the normal vectors.
	mat2 bearing = mat2(vec2(0.93, 0.37), vec2(-0.37, 0.93));
	vec2 uv = bearing * world.xz * 0.4;
	mat2 counter_bearing = mat2(vec2(0.57, -0.82), vec2(0.82, 0.57));
	vec2 counter_uv = counter_bearing * world.xz * 0.4 + vec2(0.37, 0.71);
	float patch = smoothstep(-0.7, 0.7, sin(world.x * 0.37 + sin(world.z * 0.21)) * cos(world.z * 0.29));
	vec3 soil = mix(texture(surface_art, uv).rgb, texture(surface_art, counter_uv).rgb, patch);
	vec3 bank_rock = texture(scree, world.xz * 0.67).rgb;
	vec3 normal_a = texture(relief_art, uv).rgb * 2.0 - 1.0;
	vec3 normal_b = texture(relief_art, counter_uv).rgb * 2.0 - 1.0;
	float scanned_roughness = mix(texture(roughness_art, uv).r, texture(roughness_art, counter_uv).r, patch);
	float macro = 0.5 + 0.18 * sin(world.x * 0.19 + sin(world.z * 0.14));
	// Green is the surveyed bank proximity. Fallen fragments collect beside
	// actual walls, leaving quieter fine sediment through the traversable lane.
	float bank = smoothstep(0.08, 0.69, COLOR.g);
	float lag = bank * smoothstep(0.30, 0.62, macro);
	vec3 rock_tint = mix(vec3(1.0), stone.rgb / max(vec3(0.22), vec3(dot(stone.rgb, vec3(0.30, 0.56, 0.14)))), 0.10);
	float soil_value = dot(soil, vec3(0.30, 0.56, 0.14));
	vec3 tone = mix(vec3(soil_value), soil, 0.32) * rock_tint * vec3(0.88, 0.94, 0.98);
	vec3 bank_tone = mix(vec3(dot(bank_rock, vec3(0.30, 0.56, 0.14))), bank_rock, 0.21);
	tone = mix(tone, bank_tone * vec3(0.84, 0.90, 0.94), lag * 0.28);
	float value = dot(tone, vec3(0.30, 0.56, 0.14));
	vec2 slope_a = transpose(bearing) * (normal_a.xy / max(0.25,normal_a.z));
	vec2 slope_b = transpose(counter_bearing) * (normal_b.xy / max(0.25,normal_b.z));
	vec2 slope = mix(slope_a,slope_b,patch);
	vec3 offset = vec3(slope.x, 0.0, slope.y);
	offset -= surface * dot(surface, offset);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * offset * 0.72);
	float wet = 0.0;
	vec3 glow = vec3(0.0);
	if (facies == 0) {
		float cracks = texture(deposits, world.xz * 0.19).r;
		tone = mix(tone, vec3(0.56, 0.59, 0.58) * (0.85 + value * 0.31), 0.63);
		tone *= 1.0 - cracks * 0.16;
	} else if (facies == 4) {
		tone *= vec3(0.73, 0.81, 0.87);
	} else if (facies == 5) {
		float low = 1.0 - smoothstep(0.02, 0.22, min(abs(world.y), abs(world.y - 1.9)));
		wet = low * smoothstep(0.28, 0.43, macro);
		tone *= mix(vec3(1.0), vec3(0.42, 0.56, 0.51), wet);
		vec3 water_normal = normalize(mat3(VIEW_MATRIX) * surface);
		NORMAL = normalize(mix(NORMAL, water_normal, wet * 0.94));
	} else if (facies == 6 || facies == 7) {
		vec3 veins = texture(deposits, world.xz * 0.13).rgb;
		if (facies == 6) {
			glow = vec3(0.19, 0.30, 0.26) * veins.b * bank * 0.06;
		} else {
			tone *= vec3(0.55, 0.57, 0.53);
			glow = mineral_light.rgb * veins.g * smoothstep(0.31, 0.48, macro) * 0.025;
		}
	}
	ALBEDO = tone * mix(0.62, 1.0, smoothstep(0.34, 1.0, COLOR.r));
	ROUGHNESS = mix(clamp(scanned_roughness,0.52,1.0), 0.23, wet);
	SPECULAR = mix(0.20, 0.48, wet);
	float amber = 1.0 - smoothstep(0.3, 3.6, distance(world, wreck_at));
	float blue = 1.0 - smoothstep(0.2, 3.4, distance(world, beacon_at));
	EMISSION = glow + tone * (vec3(0.86, 0.34, 0.12) * amber + vec3(0.15, 0.82, 0.91) * blue) * 0.20;
}
