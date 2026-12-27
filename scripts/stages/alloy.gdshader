shader_type spatial;
// The mesh packs luminous inlays in the alpha channel. All housings and
// light strips share one opaque pass, including their small bevels.
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float light = COLOR.a;
	vec3 paint = COLOR.rgb;
	vec2 p = vec2(local.x + local.z * 0.86, local.y - local.z * 0.42);
	float chips = texture(wear, p * 0.52).r;
	float polish = smoothstep(0.43, 0.63, chips);
	float drift = 0.5 + 0.5 * sin(TIME * 2.75 - local.y * 3.4);
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	vec3 alloy = mix(paint, vec3(0.48, 0.56, 0.63), 0.29 * polish);
	ALBEDO = mix(alloy * (0.76 + 0.46 * chips), paint * 0.23, light);
	METALLIC = (0.38 + 0.26 * polish) * (1.0 - light);
	ROUGHNESS = 0.52 - 0.19 * polish - 0.16 * light;
	EMISSION = paint * (0.08 + light * (0.94 + 0.28 * drift)) + vec3(0.11, 0.16, 0.18) * rim;
}
