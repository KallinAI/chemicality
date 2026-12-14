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
uniform vec2 bow;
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
	vec3 rock_tint = stone.rgb / max(0.14, dot(stone.rgb, vec3(0.30, 0.56, 0.14)));
	float soil_value = dot(soil, vec3(0.30, 0.56, 0.14));
	vec3 tone = mix(vec3(soil_value), soil, 0.47) * vec3(0.76, 0.81, 0.85);
	// Loose fines take their color from the parent rock, strongest along the banks.
	tone *= mix(vec3(1.0), rock_tint, 0.24 + bank * 0.24 + patch * 0.14);
	tone = mix(tone, bank_rock * vec3(0.84, 0.90, 0.94), lag * 0.47);
	float value = dot(tone, vec3(0.30, 0.56, 0.14));
	vec2 slope_a = transpose(bearing) * (normal_a.xy / max(0.25,normal_a.z));
	vec2 slope_b = transpose(counter_bearing) * (normal_b.xy / max(0.25,normal_b.z));
	vec2 slope = mix(slope_a,slope_b,patch);
	vec3 offset = vec3(slope.x, 0.0, slope.y);
	offset -= surface * dot(surface, offset);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * offset * 0.72);
	float wet = 0.0;
	vec3 glow = vec3(0.0);
	vec2 basin_uv = world.xz + vec2(patch, macro) * 0.65;
	vec3 veins = texture(deposits, basin_uv * 0.117).rgb;
	float pocket = macro + 0.19 * patch + 0.13 * soil_value;
	if (facies == 0) {
		// A dark undercut to each plate, with a raised white salt lip.
		float lip = smoothstep(0.09, 0.40, veins.r) * (1.0 - smoothstep(0.43, 0.72, veins.r));
		tone = mix(tone, vec3(0.59, 0.72, 0.76) * (0.85 + value * 0.31), 0.81);
		tone += vec3(0.36, 0.34, 0.27) * lip;
		tone *= 1.0 - veins.r * 0.53;
		wet = smoothstep(0.52, 0.87, veins.r) * 0.67;
	} else if (facies == 1) {
		tone = mix(tone, vec3(0.74, 0.86, 0.74) * (value + 0.23), 0.78);
		tone *= 1.0 - 0.38 * veins.g;
		tone += vec3(0.065, 0.20, 0.18) * veins.b * bank;
	} else if (facies == 2) {
		float oxide = smoothstep(0.43, 0.78, pocket + 0.22 * bank_rock.r);
		tone *= mix(vec3(0.40, 0.79, 0.88), vec3(1.21, 0.54, 0.31), oxide);
		tone *= 1.0 - veins.g * 0.49;
		tone += vec3(0.34, 0.24, 0.10) * veins.b * smoothstep(0.34, 0.66, macro);
	} else if (facies == 3) {
		float glass = smoothstep(0.32, 0.63, pocket) * (1.0 - veins.r);
		tone *= mix(vec3(0.86, 0.69, 0.88), vec3(0.26, 0.42, 0.72), glass);
		wet = glass * 0.82;
		glow = vec3(0.13, 0.44, 0.64) * veins.b + vec3(0.21, 0.18, 0.46) * veins.r * bank;
	} else if (facies == 4) {
		tone *= vec3(0.59, 0.69, 0.81);
		float ash = smoothstep(0.17, 0.55, bank_rock.g + 0.38 * soil_value);
		float seam = veins.g * smoothstep(0.43, 0.68, pocket) * (1.0 - 0.51 * ash);
		float lava = seam * seam * (0.92 + 0.08 * sin(TIME * 1.38 + world.x));
		tone += vec3(0.012, 0.021, 0.031);
		glow = vec3(1.7, 0.36, 0.051) * lava + vec3(0.62, 0.053, 0.007) * seam;
	} else if (facies == 6) {
		tone *= vec3(0.24, 0.24, 0.40);
		float charge = sin(world.x * 1.03 + world.z * 0.45 - TIME * 1.48);
		glow = (vec3(0.037, 0.63, 0.79) * veins.g + vec3(0.52, 0.083, 0.71) * veins.b) * (0.56 + 0.31 * charge);
		wet = 0.66;
	} else {
		// Restrict pools to level terraces. A moving normal and grazing sky
		// reflection suggest depth without a transparent water pass.
		bool marsh = facies == 5;
		float low = 1.0 - smoothstep(0.012, 0.095, min(abs(world.y), abs(world.y - 1.9)));
		float coverage = pocket + 0.036 * veins.g + 0.027 * veins.b - bank * 0.14;
		float threshold = marsh ? 0.48 : 0.63;
		wet = low * smoothstep(threshold - 0.02, threshold + 0.02, coverage);
		float edge = low * (1.0 - smoothstep(0.0, 0.024, abs(coverage - threshold)));
		float wave = sin(world.x * 11.0 + world.z * 6.2 + TIME * 1.37 + patch * 7.8);
		float swell = sin(world.z * 15.0 + world.x * 3.4 - TIME * 1.09 + macro * 11.8);
		vec3 water_normal = normalize(mat3(VIEW_MATRIX) * (surface + vec3(wave, 0.0, swell) * 0.032));
		NORMAL = normalize(mix(NORMAL, water_normal, wet * 0.98));
		float sky = pow(clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec3 brine = marsh ? vec3(0.021, 0.14, 0.155) : vec3(0.12, 0.24, 0.053);
		vec3 light = marsh ? vec3(0.24, 0.83, 0.69) : vec3(0.59, 0.91, 0.13);
		tone *= marsh ? vec3(0.62, 0.88, 0.72) : vec3(0.47, 0.49, 0.45);
		tone = mix(tone, brine, wet * 0.91);
		glow = light * (edge * 0.19 + wet * (0.58 * sky + veins.b * 0.34 + (marsh ? 0.0 : 0.23)));
	}
	if (facies == 3 || facies == 6) {
		NORMAL = normalize(mix(NORMAL, mat3(VIEW_MATRIX) * surface, wet * 0.89));
	}
	// Wind sorts dark grains into meandering seams below the outcrops.
	float channel = world.x * 0.19 + 2.3 * macro + 0.9 * sin(world.z * 0.43 + patch) + 0.54 * soil_value;
	float drift = smoothstep(0.12, 0.88, sin(channel * 4.2));
	float rim = smoothstep(0.93, 0.99, sin(channel * 4.2));
	vec3 iron = mix(vec3(0.42, 0.55, 0.58), rock_tint * vec3(0.80, 0.63, 0.48), bank);
	tone *= mix(vec3(1.0), iron, (drift * 0.39 + bank * 0.43) * (1.0 - wet));
	tone += vec3(0.072, 0.059, 0.043) * rim * (0.5 + patch);
	// The pressure wave scoured the fines off the bedrock. The hot rims break
	// into smaller streaks as the lander bounced, ending at the two bent skids.
	vec2 delta = world.xz - wreck_at.xz;
	float along = -dot(delta, bow);
	if (along > -1.4 && along < 13.0) {
		float runout = smoothstep(-1.4, 0.9, along) * (1.0 - smoothstep(5.5, 12.0, along + macro));
		float cross_track = dot(delta, vec2(bow.y, -bow.x)) - max(0.0, along - 1.0) * max(0.0, along - 1.0) * 0.019;
		float track = abs(abs(cross_track) - 0.77) + (soil_value - 0.22) * 0.17;
		float bounce = 0.88 + 0.12 * sin(along * 3.1 + macro * 4.2);
		float rut = runout * (1.0 - smoothstep(0.07, 0.27, track)) * bounce;
		float lip = 1.0 - smoothstep(0.018, 0.072, abs(track - 0.215));
		float wash = 1.0 - smoothstep(0.65, 2.05, abs(cross_track) + 0.45 * macro);
		tone *= 1.0 - 0.38 * wash * runout;
		tone = mix(tone, bank_rock * vec3(0.26, 0.18, 0.15), rut * 0.88);
		tone += vec3(0.17, 0.071, 0.021) * lip * runout * bounce;
	}
	ALBEDO = tone * mix(0.62, 1.0, smoothstep(0.34, 1.0, COLOR.r));
	ROUGHNESS = mix(clamp(scanned_roughness,0.52,1.0), 0.23, wet);
	SPECULAR = mix(0.20, 0.48, wet);
	float amber = 1.0 - smoothstep(0.3, 3.6, distance(world, wreck_at));
	float blue = 1.0 - smoothstep(0.2, 3.4, distance(world, beacon_at));
	EMISSION = glow + tone * (vec3(0.86, 0.34, 0.12) * amber + vec3(0.15, 0.82, 0.91) * blue) * 0.20;
}
