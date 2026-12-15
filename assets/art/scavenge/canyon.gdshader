shader_type spatial;
render_mode cull_disabled;

uniform sampler2D surface_art : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D parent_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stone : source_color;
uniform bool surveyed_banks;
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
	vec3 paint = mix(texture(surface_art, face_uv).rgb, texture(surface_art, return_uv).rgb, across);
	vec3 front = texture(relief_art, face_uv).rgb;
	vec3 side = texture(relief_art, return_uv).rgb;
	vec2 a = front.rg * 2.0 - 1.0;
	vec2 b = side.rg * 2.0 - 1.0;
	vec3 offset = mix(vec3(a.x, -a.y, a.x * 0.08), vec3(-b.x * 0.08, -b.y, b.x), across);
	float cavity = mix(front.b, side.b, across);
	float cap = smoothstep(0.55, 0.95, surface.y) * (face ? 0.20 : 1.0);
	vec3 bedrock = texture(parent_rock, p.xz * 0.67).rgb;
	paint = mix(paint, bedrock * 0.68, cap * 0.64);
	offset *= 1.0 - cap;
	offset -= surface * dot(surface, offset);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * offset * 0.72);
	// Fine mineral grain sits beneath the scanned fractures. Its amplitude is
	// small enough that the broad fracture planes remain legible in sunlight.
	vec2 grain_uv = vec2(dot(p.xz, vec2(0.81, 0.66)), p.y - dip * 0.4) * 1.35;
	vec3 grain = texture(parent_rock, grain_uv).rgb;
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
	if (facies == 0 || facies == 1) {
		float crust = smoothstep(0.27, 0.60, grit + 0.18 * cavity);
		tone = mix(tone, vec3(0.55, 0.58, 0.51) * (0.4 + scanned_value), crust * 0.63);
		patina = vec3(0.52, 0.77, 0.82);
		lip = vec3(0.14, 0.17, 0.16);
	} else if (facies == 2) {
		float runoff = sin(strike * 2.43 + dip + grit * 3.4 + p.y * 0.67);
		float copper = smoothstep(0.39, 0.73, grit + 0.31 * recess - 0.085 * line + 0.11 * runoff);
		tone = mix(tone, vec3(0.07, 0.26, 0.23) * (0.6 + scanned_value), copper * 0.67);
		patina = vec3(0.81, 0.58, 0.48);
		lip = mix(vec3(0.14, 0.084, 0.05), vec3(0.08, 0.22, 0.18), copper);
	} else if (facies == 3) {
		patina = vec3(0.38, 0.62, 1.0);
		lip = vec3(0.19, 0.23, 0.39);
	} else if (facies == 4) {
		float fissure = smoothstep(0.57, 0.95, recess + grit * 0.31);
		glow = vec3(0.88, 0.11, 0.012) * fissure * smoothstep(0.27, 0.98, line);
		tone *= 0.73;
	} else {
		patina = facies == 6 ? vec3(0.64, 0.52, 1.0) : vec3(0.40, 0.86, 0.67);
		lip = facies == 7 ? vec3(0.38, 0.53, 0.046) : vec3(0.053, 0.33, 0.37);
		float seep = smoothstep(0.45, 0.73, grit + recess * 0.34);
		float crust = smoothstep(0.20, 0.56, grit + 0.45 * recess + 0.28 * scanned_value);
		lip *= 0.22 + 0.78 * crust;
		glow = lip * (seam * 0.69 + seep * 0.46) * (0.68 + 0.14 * sin(TIME * 1.23 + p.y * 3.22));
	}
	tone *= mix(vec3(1.0), patina, layer * 0.49);
	tone += lip * seam;
	float underside = clamp(0.34 - surface.y, 0.0, 1.0);
	vec3 weathered = tone * shade;
	EMISSION = (glow + stone.rgb * (0.052 * underside)) * shade;
	// Recesses see cool skylight between the warmer reflected rims.
	weathered *= mix(vec3(0.65, 0.81, 1.04), vec3(1.0), smoothstep(0.47, 0.98, shade));
	ALBEDO = weathered;
	float mica = smoothstep(0.72, 0.87, grit) * smoothstep(0.56, 0.83, cavity);
	ROUGHNESS = clamp(0.89 + recess * 0.09 - grit * 0.14 - mica * 0.23, 0.47, 0.98);
	SPECULAR = 0.26;
}
