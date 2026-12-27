shader_type spatial;

uniform sampler2D surface_art : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D outcrop : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D deposits : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stone : source_color;
uniform vec4 mineral_light : source_color;
uniform int facies;
uniform bool crossing = false;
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
	float proximity = crossing ? 1.0 - smoothstep(5.0, 29.0, length(VERTEX)) : 0.0;
	float bias = -0.39 * proximity;
	patch = mix(patch, smoothstep(0.20, 0.80, patch), proximity);
	vec3 soil = mix(texture(surface_art, uv, bias).rgb, texture(surface_art, counter_uv, bias).rgb, patch);
	vec3 bank_rock = texture(scree, world.xz * 0.67, bias).rgb;
	vec3 normal_a = texture(relief_art, uv, bias).rgb * 2.0 - 1.0;
	vec3 normal_b = texture(relief_art, counter_uv, bias).rgb * 2.0 - 1.0;
	float scanned_roughness = mix(texture(roughness_art, uv).r, texture(roughness_art, counter_uv).r, patch);
	float macro = 0.5 + 0.18 * sin(world.x * 0.19 + sin(world.z * 0.14));
	// Green is the surveyed bank proximity. Fallen fragments collect beside
	// actual walls, leaving quieter fine sediment through the traversable lane.
	float fragments = dot(bank_rock, vec3(0.30, 0.56, 0.14));
	float bank = smoothstep(0.015, 0.55, COLOR.g);
	float lag = smoothstep(0.24, 0.67, COLOR.g + 0.25 * fragments + 0.17 * macro);
	vec3 rock_tint = stone.rgb / max(0.14, dot(stone.rgb, vec3(0.30, 0.56, 0.14)));
	float soil_value = dot(soil, vec3(0.30, 0.56, 0.14));
	vec3 tone = mix(vec3(soil_value), soil, 0.47) * vec3(0.76, 0.81, 0.85);
	// Loose fines take their color from the parent rock, strongest along the banks.
	tone *= mix(vec3(1.0), rock_tint, 0.24 + bank * 0.24 + patch * 0.14);
	float value = dot(tone, vec3(0.30, 0.56, 0.14));
	vec2 slope_a = transpose(bearing) * (normal_a.xy / max(0.25,normal_a.z));
	vec2 slope_b = transpose(counter_bearing) * (normal_b.xy / max(0.25,normal_b.z));
	vec2 slope = mix(slope_a,slope_b,patch);
	vec3 offset = vec3(slope.x, 0.0, slope.y);
	offset -= surface * dot(surface, offset);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * offset * (0.72 + (facies == 0 ? 0.13 : 0.43) * proximity));
	float wet = 0.0;
	vec3 glow = vec3(0.0);
	vec2 basin_uv = world.xz + vec2(patch, macro) * 0.65;
	vec2 seam_uv = basin_uv * 0.117;
	if (crossing) {
		seam_uv = bearing * basin_uv * 0.16 + 0.018 * sin(basin_uv.yx * vec2(2.1, 3.4));
	}
	vec3 veins = texture(deposits, seam_uv, bias).rgb;
	if (crossing) {
		// Bright, narrow mineral cores with a little of the surrounding wash.
		// Soften their transition as they approach a pixel in width.
		vec3 width = vec3(0.17) + 0.65 * fwidth(veins);
		vec3 core = smoothstep(vec3(0.51) - width, vec3(0.51) + width, veins);
		veins = mix(veins, core, 0.82 * proximity);
	}
	float pocket = macro + 0.19 * patch + 0.13 * soil_value;
	if (facies == 0) {
		// A dark undercut to each plate, with a raised white salt lip.
		float lip = smoothstep(0.09, 0.40, veins.r) * (1.0 - smoothstep(0.43, 0.72, veins.r));
		tone = mix(tone, vec3(0.59, 0.72, 0.76) * (0.85 + value * 0.31), 0.81);
		tone += vec3(0.36, 0.34, 0.27) * lip;
		float tide = smoothstep(0.46,0.71,0.42 * veins.r + 0.35 * patch + 0.28 * bank + 0.17 * macro);
		tone = mix(tone,vec3(0.058,0.42,0.52) * (0.48 + 1.83 * value),tide * 0.79);
		tone *= 1.0 - veins.r * 0.53;
		wet = smoothstep(0.52, 0.87, veins.r) * 0.67;
	} else if (facies == 1) {
		tone = mix(tone, vec3(0.74, 0.86, 0.74) * (value + 0.23), 0.78);
		float marl = 0.5 + 0.5 * sin(world.z * 3.4 + world.x * 1.3 + patch * 8.0 + fragments * 4.5);
		tone *= 1.04 - 0.16 * veins.g + 0.13 * marl;
		tone = mix(tone, vec3(0.15,0.37,0.48) * (value * 1.8 + 0.34),bank * 0.65);
		tone += vec3(0.065, 0.20, 0.18) * veins.b * bank;
	} else if (facies == 2) {
		float oxide = smoothstep(0.36, 0.79, pocket + 0.18 * fragments);
		vec3 sand = mix(vec3(0.23, 0.075, 0.059), vec3(0.54, 0.206, 0.081), oxide);
		float varnish = smoothstep(0.46, 0.81, 0.53 * bank + 0.43 * COLOR.r + 0.34 * fragments);
		sand = mix(sand, vec3(0.063, 0.087, 0.117), varnish);
		tone = mix(tone, sand * (0.36 + 1.94 * soil_value), 0.84);
		tone *= 1.0 - veins.g * 0.23;
		tone += vec3(0.20, 0.105, 0.051) * veins.b;
	} else if (facies == 3) {
		float glass = smoothstep(0.32, 0.63, pocket) * (1.0 - veins.r);
		tone = mix(tone * vec3(0.51, 0.72, 0.96), vec3(0.073, 0.29, 0.38), glass * 0.73);
		wet = glass * 0.82;
		glow = vec3(0.085,0.51,0.59) * veins.b + vec3(0.77,0.23,0.022) * veins.g * (0.42 + 0.58 * glass);
	} else if (facies == 4) {
		tone *= vec3(0.59, 0.69, 0.81);
		float ash = smoothstep(0.17, 0.55, bank_rock.g + 0.38 * soil_value);
		float seam = (0.86 * veins.g + 0.20 * veins.b) * smoothstep(0.28, 0.60, pocket + bank * 0.16) * (1.0 - 0.47 * ash);
		float lava = seam * seam * (0.92 + 0.08 * sin(TIME * 1.38 + world.x));
		tone += vec3(0.017, 0.028, 0.054);
		glow = vec3(1.7, 0.36, 0.051) * lava + vec3(0.62, 0.053, 0.007) * seam;
	} else if (facies == 6) {
		tone *= vec3(0.26, 0.29, 0.51);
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
		float wave = sin(world.x * 7.1 + world.z * 3.6 + TIME * 1.37 + patch * 7.8 + sin(world.z * 2.6 + TIME * 0.3));
		float swell = sin(world.z * 12.1 + world.x * 3.4 - TIME * 1.09 + macro * 11.8 + wave * 1.32 + 1.7 * sin(world.x * 2.07));
		vec3 ripple = vec3(wave + swell * 0.54, 0.0, swell - wave * 0.64);
		vec3 water_normal = normalize(mat3(VIEW_MATRIX) * (surface + ripple * 0.021 + offset * 0.12));
		NORMAL = normalize(mix(NORMAL, water_normal, wet * 0.98));
		float sky = pow(clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec3 brine = marsh ? vec3(0.011, 0.19, 0.19) : vec3(0.11, 0.201, 0.047);
		vec3 light = marsh ? vec3(0.24, 0.83, 0.69) : vec3(0.59, 0.91, 0.13);
		tone *= marsh ? vec3(0.62, 0.88, 0.72) : vec3(0.47, 0.49, 0.45);
		tone = mix(tone, brine, wet * 0.91);
		if (marsh) {
			float noise = (veins.r - 0.5) * 0.53 + (fragments - 0.25) * 0.89;
			float caustic = 1.0 - smoothstep(0.03, 0.19, abs(wave + 0.68 * swell + noise));
			float shallows = smoothstep(0.057, 0.43, bank + veins.b * 0.41 + 0.68 * soil_value);
			tone += vec3(0.054,0.134,0.12) * caustic * wet * shallows;
		} else {
			tone = mix(tone,vec3(0.123,0.049,0.118) * (0.65 + 1.74 * soil_value),0.71 * (1.0-wet));
		}
		glow = light * (edge * 0.19 + wet * (0.58 * sky + veins.b * 0.34 + (marsh ? 0.0 : 0.23)));
	}
	if (facies == 3 || facies == 6) {
		NORMAL = normalize(mix(NORMAL, mat3(VIEW_MATRIX) * surface, wet * (0.89 - 0.44 * proximity)));
	}
	// Wind sorts dark grains into meandering seams below the outcrops.
	float channel = world.x * 0.19 + 2.3 * macro + 0.9 * sin(world.z * 0.43 + patch) + 0.54 * soil_value;
	float drift = smoothstep(0.12, 0.88, sin(channel * 4.2));
	float rim = smoothstep(0.93, 0.99, sin(channel * 4.2));
	vec3 iron = mix(vec3(0.42, 0.55, 0.58), rock_tint * vec3(0.80, 0.63, 0.48), bank);
	tone *= mix(vec3(1.0), iron, (drift * 0.34 + bank * 0.21) * (1.0 - wet));
	// Mix in the same broken stone as the faces after local deposits have
	// colored the lane. Dry grains reach further out at the water's edge.
	vec3 rubble = bank_rock * mix(vec3(0.78, 0.85, 0.92), rock_tint, 0.46);
	tone = mix(tone, rubble, lag * (0.74 - 0.33 * wet));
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
	vec2 hull = vec2(dot(delta, vec2(bow.y, -bow.x)), along) / vec2(1.24, 2.04);
	float contact = 1.0 - smoothstep(0.42, 1.06, length(hull));
	// Preserve sky fill in the cast shadow and darken only the wall contact.
	if (facies == 2) {
		float wash = smoothstep(0.29,0.88,fragments * 0.7 + patch * 0.35 + 0.22 * macro);
		tone *= mix(vec3(1.0),vec3(0.41,0.63,0.78),COLOR.r);
		tone = mix(tone,vec3(0.12,0.075,0.085) * (0.5 + 1.68 * soil_value),wash * 0.39);
		float moss = smoothstep(0.19,0.62, COLOR.g + 0.34 * veins.r + 0.11 * fragments);
		tone = mix(tone, vec3(0.021,0.103,0.113) * (0.43 + 1.8 * fragments + 0.78 * soil_value),moss * 0.79);
		glow += vec3(0.007,0.019,0.036) * COLOR.r + vec3(0.008,0.046,0.05) * moss;
	} else {
		tone *= mix(vec3(1.0),vec3(0.58,0.76,0.96),COLOR.r);
	}
	tone *= (1.0 - 0.38 * bank * bank) * (1.0 - 0.57 * contact);
	if (crossing) {
		// Fine grains wash down the middle of the trail. Break up its
		// shoulders with the same gravel scan used on the exposed rock.
		float grit = clamp((soil_value - 0.26) * 1.6 + (fragments - 0.33) * 0.56, -0.55, 0.55);
		float road = smoothstep(0.22, 0.82, COLOR.b + grit * 0.34 + patch * 0.09);
		float bank_light = 1.0 - smoothstep(0.06, 0.48, COLOR.b);
		float bare = (1.0 - bank) * (1.0 - 0.82 * wet);
		tone *= 0.84 + 0.29 * road + 0.23 * grit * bare;
		tone = mix(tone, rubble * 0.68, bank_light * 0.34 * bare);
		if (facies == 6) {
			vec3 slate = mix(vec3(0.084, 0.112, 0.225), vec3(0.28, 0.31, 0.43), road);
			tone = mix(tone, slate * (0.81 + 0.64 * grit + 0.12 * patch), 0.86);
			tone *= 1.0 - 0.43 * bank - 0.48 * contact;
			glow = glow * (0.93 - road * 0.65) + tone * vec3(0.11, 0.14, 0.24);
			wet = 0.44 + 0.27 * (1.0 - road);
		}
		// The same bedrock breaks through the gravel at a larger scale.
		// Keep fine stone visible through the tint without sharpening pools.
		vec3 luma = vec3(0.30, 0.56, 0.14);
		vec2 shelf_uv = counter_bearing * world.xz * 0.206 + 0.12 * vec2(macro, patch);
		vec3 shelf = texture(outcrop, shelf_uv, bias).rgb;
		float shelf_value = dot(shelf, luma);
		float broad = dot(texture(outcrop, shelf_uv, 3.2).rgb, luma);
		float cut = (shelf_value - broad) / max(0.15, broad);
		float grains = (soil_value - 0.34) * 0.85 + 0.25 * (fragments - 0.33);
		float ridge = clamp(1.0 + cut * 1.17 + grains, 0.50, 1.51);
		float dry = (facies == 5 || facies == 7) ? 1.0 - wet : 1.0;
		// Sunlit salt is already close to white. Let the blue joints and
		// larger plates carry the contrast there instead of every grain.
		float contrast = facies == 0 ? 0.36 : (facies == 1 ? 0.71 : 0.93);
		float detail = mix(1.0, ridge, proximity * dry * contrast);
		tone *= detail;
		glow *= mix(1.0, detail, 0.64);
		if (facies == 2) {
			glow += shelf * vec3(0.058, 0.066, 0.088) * detail * (1.0 - 0.46 * bank);
		}
	}
	ALBEDO = tone;
	// Broaden the reflection at grazing angles so the route stays visible
	// when the low sun lines up with the player on a glassy terrace.
	ROUGHNESS = mix(clamp(scanned_roughness, 0.52, 1.0), facies == 6 ? 0.47 : 0.34, wet);
	SPECULAR = mix(0.20, 0.35, wet);
	float amber = 1.0 - smoothstep(0.3, 3.6, distance(world, wreck_at));
	float blue = 1.0 - smoothstep(0.2, 3.4, distance(world, beacon_at));
	EMISSION = glow + tone * (vec3(0.86, 0.34, 0.12) * amber + vec3(0.15, 0.82, 0.91) * blue) * 0.20;
}
