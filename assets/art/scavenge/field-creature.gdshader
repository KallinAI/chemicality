shader_type spatial;

// The field sculpts carry their own pigment. UV.x selects matte, alloy, lens or
// luminous surfaces. UV.y carries local light intensity within those surfaces.
uniform bool companion;
uniform bool equipped_partner;
uniform bool shoulder_view;
uniform bool flame_tail;
uniform float cast_heat = 0.0;
uniform bool swimming_disc;
uniform bool fur;
uniform bool pearl;
uniform bool amphibian;
uniform sampler2D surface_detail : filter_linear_mipmap, repeat_enable;
uniform float hide_roughness = 0.8;
uniform float hide_metallic = 0.0;
uniform sampler2D coat : filter_linear_mipmap, repeat_enable;
varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	if (flame_tail && UV.x > 0.7) {
		float tip = smoothstep(0.39, 0.71, VERTEX.y);
		VERTEX.x += tip * 0.022 * sin(TIME * 4.7 + VERTEX.y * 15.0);
	}
	if (swimming_disc) {
		float fin = smoothstep(0.24, 0.86, abs(VERTEX.x));
		VERTEX.y += fin * 0.12 * sin(TIME * 3.4 - abs(VERTEX.x) * 3.1 - VERTEX.z * 5.0);
		NORMAL.x -= fin * 0.18 * sign(VERTEX.x) * sin(TIME * 3.4 - abs(VERTEX.x) * 3.1 - VERTEX.z * 5.0);
		NORMAL = normalize(NORMAL);
	}
}

void fragment() {
	if (companion && !shoulder_view) {
		float coverage = smoothstep(equipped_partner ? 1.12 : 1.65, equipped_partner ? 1.75 : 2.8, length(VERTEX));
		if (equipped_partner) {
			vec2 center = (SCREEN_UV - vec2(0.5)) * VIEWPORT_SIZE / VIEWPORT_SIZE.y;
			coverage *= smoothstep(0.095, 0.235, length(center));
		}
		float threshold = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (coverage <= threshold) { discard; }
	}
	bool matte = UV.x < 0.3;
	bool alloy = UV.x >= 0.30 && UV.x < 0.43;
	bool luminous = UV.x > 0.7;
	vec3 dyed = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(1.0 / 2.2)) : COLOR.rgb;
	ALBEDO = dyed;
	if (matte) {
		// Ventral folds keep their volume under the canyon's ambient fill;
		// lenses and luminous markings retain the authored signal colors.
		float dorsal = smoothstep(-0.65,0.72,local_normal.y);
		float value = dot(dyed,vec3(0.30,0.56,0.14));
		ALBEDO = max(vec3(0.0), mix(vec3(value), dyed, 1.12)) * mix(vec3(0.64,0.56,0.54), vec3(1.04), dorsal);
	}
	if (fur && matte) {
		vec2 uv = vec2(local.z + abs(local.x) * 0.8, local.y - abs(local.x) * 0.34);
		ALBEDO *= 0.86 + texture(coat, uv * 4.6).r * 0.28;
	}
	ROUGHNESS = matte ? hide_roughness : (luminous ? 0.68 : 0.24);
	METALLIC = alloy ? 0.47 : (matte ? hide_metallic : 0.0);
	if (alloy) { ROUGHNESS = 0.39; }
	SPECULAR = matte ? (amphibian ? 0.38 : 0.22) : 0.48;
	RIM = (fur && matte) ? 0.07 : 0.0;
	if (alloy || (amphibian && matte) || (hide_metallic > 0.0 && !luminous)) {
		vec2 grain_uv = vec2(local.x + local.z * 0.72, local.y - local.z * 0.46);
		float grain = texture(surface_detail, grain_uv * 5.4).r;
		// Slate feathers carry fine scuffs. The toad has darker mottling on
		// exposed upper skin and a smoother, lighter underside.
		float top = smoothstep(-0.4, 0.8, local_normal.y);
		float contrast = amphibian ? 0.36 * top : 0.25;
		ALBEDO *= 1.0 + (grain - 0.47) * contrast;
		ROUGHNESS = clamp(ROUGHNESS + (grain - 0.45) * 0.27 - (amphibian ? top*0.12 : 0.0), 0.24, 0.94);
	}
	if (pearl && matte) {
		float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
		ALBEDO = mix(ALBEDO, vec3(0.91, 0.68, 0.85), 0.19 * edge);
		RIM = 0.17;
		RIM_TINT = 0.56;
	}
	float pulse = 0.07 * sin(TIME * (flame_tail ? 7.0 : 2.4) + local.y * 27.0);
	float light = flame_tail ? 0.14 + 0.45 * UV.y + pulse : UV.y * (0.65 + pulse);
	EMISSION = luminous ? dyed * light : vec3(0.0);
	if (swimming_disc && matte) { EMISSION += dyed * UV.y * 0.36; }
	if (!matte && !alloy && !luminous) {
		vec3 glint = normalize(VIEW + vec3(-0.36, 0.48, 0.12));
		EMISSION += vec3(1.0, 0.95, 0.81) * smoothstep(0.972, 0.996, dot(NORMAL, glint));
	}
	if (companion && luminous) { EMISSION += dyed * (0.15 + pulse + cast_heat * 1.6); }
	if (equipped_partner) {
		float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
		EMISSION += ALBEDO * 0.12 + vec3(0.10, 0.82, 0.69) * edge * 0.36;
	}
}
