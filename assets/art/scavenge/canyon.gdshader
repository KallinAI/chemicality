shader_type spatial;
render_mode cull_disabled;

uniform sampler2D surface_art : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D parent_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stone : source_color;
uniform bool surveyed_banks;
uniform bool crossing = false;
uniform int facies;
varying vec3 position_ws;
varying vec3 normal_ws;

void vertex() {
	position_ws = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_ws = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = position_ws;
	vec3 surface = normalize(normal_ws);
	float scale = 0.30;
	float strike = dot(p.xz, vec2(0.62, -0.44));
	float dip = sin(dot(p.xz, vec2(0.094, 0.068))) * 0.61;
	vec2 face_uv = vec2(p.x + p.z * 0.08, -p.y + dip + strike) * scale;
	vec2 return_uv = vec2(p.z - p.x * 0.08, -p.y + dip + strike) * scale + vec2(0.34, 0.0);
	vec2 weights = pow(abs(surface.xz), vec2(4.0));
	float across = weights.x / max(0.001, weights.x + weights.y);
	bool face = surveyed_banks && UV.x >= 0.99;
	if (face) {
		float axis = UV.x - 1.0;
		float alignment = 1.0 - smoothstep(0.28, 0.82, abs(axis - across));
		across = mix(across, axis, 0.82 * alignment);
	}
	// Keep the projected face crisp at arm's length. Return to the
	// ordinary mip chain as the face recedes to keep thin seams steady.
	float near_face = crossing ? 1.0 - smoothstep(5.0, 32.0, length(VERTEX)) : 0.0;
	float bias = -0.42 * near_face;
	vec3 paint = mix(texture(surface_art, face_uv, bias).rgb, texture(surface_art, return_uv, bias).rgb, across);
	vec3 front = texture(relief_art, face_uv, bias).rgb;
	vec3 side = texture(relief_art, return_uv, bias).rgb;
	vec2 a = front.rg * 2.0 - 1.0;
	vec2 b = side.rg * 2.0 - 1.0;
	vec3 offset = mix(vec3(a.x, -a.y, a.x * 0.08), vec3(-b.x * 0.08, -b.y, b.x), across);
	float cavity = mix(front.b, side.b, across);
	float cap = smoothstep(0.55, 0.95, surface.y) * (face ? 0.20 : 1.0);
	vec3 bedrock = texture(parent_rock, p.xz * 0.67, bias).rgb;
	paint = mix(paint, bedrock * 0.68, cap * 0.64);
	offset *= 1.0 - cap;
	offset -= surface * dot(surface, offset);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * offset * (0.72 + 0.49 * near_face));
	// Fine mineral grain sits beneath the scanned fractures. Its amplitude is
	// small enough that the broad fracture planes remain legible in sunlight.
	vec2 grain_uv = vec2(dot(p.xz, vec2(0.81, 0.66)), p.y - dip * 0.4) * 1.35;
	vec3 grain = texture(parent_rock, grain_uv, bias).rgb;
	float grit = dot(grain, vec3(0.30, 0.56, 0.14));
	float scanned_value = mix(0.21, dot(paint, vec3(0.30, 0.56, 0.14)), 0.57);
	vec3 tint = stone.rgb / max(vec3(0.12), vec3(dot(stone.rgb, vec3(0.30, 0.56, 0.14))));
	vec3 tone = mix(vec3(scanned_value), paint, 0.32) * mix(vec3(1.0), tint, 0.65) * (0.73 + grit * 0.23);
	float recess = (1.0 - cavity) * (1.0 - cap);
	tone *= 1.0 - recess * 0.28;
	// Only cavities retain runoff; avoid broad painted waves across dry faces.
	vec3 deposit = vec3(0.51, 0.48, 0.40);
	tone *= mix(vec3(1.0), deposit, recess * smoothstep(0.23, 0.55, grit) * 0.24);
	float shade = mix(0.49, 1.03, smoothstep(0.38, 1.0, COLOR.r));
	// The exposed beds follow the same dipping planes as the mesh. Break up
	// isolated softer seams with the relief scan rather than banding every face.
	float bedding = p.y - UV.y + 0.34 * grit + 0.15 * recess;
	float line = sin(bedding * 3.1 + 0.76 * sin(strike * 0.63 + dip));
	float exposure = (1.0 - cap) * smoothstep(0.19, 0.80, cavity);
	float layer = smoothstep(0.28, 0.96, line) * exposure;
	float seam = smoothstep(0.89, 0.998, -line) * exposure * smoothstep(0.11, 0.45, grit + recess);
	vec3 glow = vec3(0.0);
	vec3 patina = vec3(0.77, 0.46, 0.34);
	vec3 lip = vec3(0.075, 0.049, 0.028);
	// Surveyed height follows the local bank even where the floor slopes.
	float relief = face ? COLOR.g : 0.55;
	float mineral = 0.32 + 1.42 * scanned_value + 0.55 * grit;
	if (facies == 0) {
		float crust = smoothstep(0.08,0.74,relief + 0.24 * grit + 0.12 * line);
		vec3 salt = mix(vec3(0.054,0.19,0.24),vec3(0.78,0.59,0.42),crust);
		tone = salt * mineral * (0.76 + 0.22 * cavity);
		patina = vec3(0.81,0.65,0.52);
		lip = vec3(0.42,0.42,0.37);
		glow = vec3(0.022,0.092,0.087) * (1.0 - crust);
	} else if (facies == 1) {
		float flutes = sin(strike * 11.0 + 1.8 * grit + dip * 1.7);
		float chalk = smoothstep(0.015,0.63,relief + 0.26 * cavity + 0.10 * flutes - 0.12);
		tone = mix(vec3(0.057,0.119,0.21),vec3(0.54,0.61,0.68),chalk) * mineral;
		tone *= 0.74 + 0.22 * cavity + 0.11 * flutes;
		patina = vec3(0.38,0.69,0.82);
		lip = vec3(0.16,0.25,0.28);
		glow = vec3(0.023,0.064,0.089) * chalk;
	} else if (facies == 2) {
		// Runoff leaves dark iron at the feet of the mesas. High, exposed
		// layers bleach orange where flakes break off the sunward edge.
		float height = face ? COLOR.g : 0.55;
		float runoff = sin(strike * 2.43 + dip + grit * 3.4 + p.y * 0.67);
		float plate = smoothstep(0.12, 0.83, height + 0.41 * grit - 0.23 * recess + 0.12 * line);
		vec3 iron = mix(vec3(0.061,0.056,0.093),vec3(0.39,0.134,0.077),plate);
		float patina_mask = (1.0 - plate) * smoothstep(0.33,0.66,0.28 * runoff + grit + 0.09 * recess);
		iron = mix(iron,vec3(0.05,0.24,0.25),patina_mask);
		float oxide = sin((p.y + 0.67 * dip + 0.24 * grit + 0.12 * runoff) * 14.0);
		iron *= 0.29 + 1.71 * scanned_value + 0.67 * grit + 0.092 * oxide;
		iron += vec3(0.15,0.078,0.028) * smoothstep(0.81,1.0,oxide) * plate;
		tone = mix(iron, tone, 0.22);
		tone *= 0.63 + 0.39 * cavity;
		patina = vec3(0.71,0.49,0.56);
		lip = vec3(0.19,0.10,0.038) * plate;
		glow = vec3(0.014,0.063,0.068) * patina_mask;
	} else if (facies == 3) {
		float polar = dot(surface, vec3(0.67,0.32,-0.58));
		float cleavage = 0.5 + 0.5 * cos(bedding * 8.7 + 1.9 * polar);
		vec3 slate = mix(vec3(0.053,0.047,0.18),vec3(0.052,0.27,0.34),smoothstep(-0.6,0.78,polar));
		tone = mix(slate,vec3(0.58,0.27,0.078),smoothstep(0.66,1.0,relief + cleavage * 0.22)) * mineral;
		patina = vec3(0.26,0.49,0.75);
		lip = vec3(0.51,0.24,0.11);
		glow = vec3(0.016,0.12,0.21) * (0.27 + 0.63 * cleavage) * (0.34 + layer);
	} else if (facies == 4) {
		float heat = 0.5 + 0.5 * sin(p.y * 10.2 - strike * 3.2 + 2.8 * grit + dip);
		float fissure = smoothstep(0.62,0.94, heat * 0.62 + recess * 0.6 + 0.31 * grit);
		float pocket = sin(p.y * 3.7 + 0.52 * dip + strike * 5.3 + 3.2 * grit);
		float burn = fissure * (0.16 + 0.71 * smoothstep(0.21,0.86,pocket)) + seam * 0.19;
		tone = mix(vec3(0.04,0.047,0.084),vec3(0.18,0.16,0.19),cavity) * mineral;
		glow = vec3(1.35,0.18,0.008) * burn + vec3(0.032,0.041,0.078) * cavity;
		lip *= 0.22;
	} else if (facies == 5) {
		float algae = smoothstep(0.41,0.85, 1.0 - relief + 0.17 * line + 0.22 * grit);
		float rind = smoothstep(0.57,0.94,relief + 0.26 * sin(strike * 4.0 + grit));
		tone = mix(vec3(0.076,0.22,0.201),vec3(0.32,0.43,0.13),rind) * mineral;
		tone *= mix(vec3(1.0),vec3(0.26,0.53,0.72),algae);
		glow = vec3(0.01,0.066,0.057) * algae * (1.0 + layer);
		patina = vec3(0.25,0.76,0.72);
		lip = vec3(0.16,0.24,0.042);
	} else if (facies == 6) {
		float iridescence = sin(bedding * 4.3 + 2.0 * surface.y + 2.3 * grit);
		vec3 sheen = mix(vec3(0.026,0.52,0.68),vec3(0.58,0.068,0.70),iridescence * 0.5 + 0.5);
		tone = mix(vec3(0.032,0.043,0.117),vec3(0.13,0.09,0.26),relief) * mineral;
		glow = sheen * (0.058 + layer * 0.064 + seam * 0.49) * (0.68 + 0.31 * cavity);
		lip = sheen * 0.26;
	} else {
		float seep = smoothstep(0.53,0.86, grit + 0.41 * recess + 0.14 * line);
		tone = mix(vec3(0.082,0.025,0.089),vec3(0.34,0.19,0.22),relief) * mineral;
		patina = vec3(0.55,0.28,0.52);
		lip = vec3(0.38,0.53,0.046);
		glow = lip * (seam * 0.71 + seep * 0.4) * (0.71 + 0.11 * sin(TIME * 1.23 + p.y * 3.22));
	}
	tone *= mix(vec3(1.0), patina, layer * 0.49);
	tone += lip * seam;
	float underside = clamp(0.34 - surface.y, 0.0, 1.0);
	vec3 weathered = tone * shade;
	EMISSION = (glow + stone.rgb * (0.052 * underside)) * shade;
	// Recesses see cool skylight between the warmer reflected rims.
	weathered *= mix(vec3(0.65, 0.81, 1.04), vec3(1.0), smoothstep(0.47, 0.98, shade));
	if (crossing) {
		// Reapply the fracture edges after the habitat tint. Comparing with
		// a coarser mip leaves the large light and dark planes intact.
		vec3 broad = mix(texture(surface_art, face_uv, 2.8).rgb, texture(surface_art, return_uv, 2.8).rgb, across);
		broad = mix(broad, bedrock * 0.68, cap * 0.64);
		vec3 luma = vec3(0.30, 0.56, 0.14);
		float edge = dot(paint - broad, luma) / max(0.15, dot(broad, luma));
		float fracture = clamp(1.0 + edge * 1.54 + (grit - 0.38) * 0.38 - recess * 0.24, 0.41, 1.68);
		float detail = mix(1.0, fracture, near_face * (facies == 1 ? 0.76 : 1.0));
		weathered *= detail;
		// Light scattered by the sky still picks up rock structure in shade.
		vec3 fill = mix(paint, stone.rgb, 0.42) * vec3(0.093, 0.12, 0.17);
		if (facies == 2) {
			fill += paint * vec3(0.06, 0.09, 0.14);
		}
		EMISSION = (EMISSION + fill * shade * cavity) * detail;
	}
	ALBEDO = weathered;
	float mica = smoothstep(0.72, 0.87, grit) * smoothstep(0.56, 0.83, cavity);
	ROUGHNESS = clamp(0.89 + recess * 0.09 - grit * 0.14 - mica * 0.23, 0.47, 0.98);
	if (facies == 3 || facies == 6) {
		ROUGHNESS = mix(0.23,0.72,recess);
	}
	SPECULAR = 0.26;
}
