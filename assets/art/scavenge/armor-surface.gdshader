shader_type spatial;
render_mode cull_back;

uniform vec4 pigment : source_color = vec4(1.0);
uniform float base_roughness = 0.86;
uniform bool quartz = false;
varying vec3 rock_position;
varying vec3 rock_normal;

float mineral_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float mineral_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(mineral_hash(cell), mineral_hash(cell + vec3(1,0,0)), f.x),
		mix(mineral_hash(cell + vec3(0,1,0)), mineral_hash(cell + vec3(1,1,0)), f.x), f.y),
		mix(mix(mineral_hash(cell + vec3(0,0,1)), mineral_hash(cell + vec3(1,0,1)), f.x),
		mix(mineral_hash(cell + vec3(0,1,1)), mineral_hash(cell + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	rock_position = VERTEX;
	rock_normal = NORMAL;
}

void fragment() {
	vec3 baked = COLOR.rgb;
	if (OUTPUT_IS_SRGB) { baked = 1.055 * pow(max(baked, vec3(0.0005)), vec3(1.0 / 2.4)) - 0.055; }
	float deposit = mineral_noise(rock_position * 7.0);
	float fracture = mineral_noise(rock_position * vec3(34.0, 72.0, 29.0));
	float grain = mineral_noise(rock_position * 190.0);
	float detail = 1.0 - smoothstep(0.006, 0.025, length(fwidth(rock_position)));
	float bedding = sin((rock_position.y + rock_position.x * 0.22 + rock_position.z * 0.11) * 124.0 + deposit * 8.0);
	float pores = smoothstep(0.65, 0.83, grain) * detail;
	float lamination = smoothstep(0.72, 0.96, bedding) * (0.35 + fracture * 0.65);
	vec3 stone = baked * pigment.rgb * (0.79 + deposit * 0.34);
	stone *= 1.0 - lamination * 0.14 - pores * 0.20;
	float fresh = COLOR.a * smoothstep(0.36, 0.77, fracture);
	stone = mix(stone, stone * 1.17 + vec3(0.012, 0.011, 0.009), fresh * 0.48);
	// Bedding and pits perturb the posed surface, so relief follows the rigid limb bones.
	float relief = (fracture * 0.002 + grain * 0.00065 * detail + lamination * 0.0005);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 cross_y = cross(dpdy, NORMAL);
	vec3 cross_x = cross(NORMAL, dpdx);
	float determinant = dot(dpdx, cross_y);
	vec3 gradient = sign(determinant) * (dFdx(relief) * cross_y + dFdy(relief) * cross_x);
	NORMAL = normalize(abs(determinant) * NORMAL - gradient * (quartz ? 0.25 : 0.75));
	ALBEDO = stone;
	ROUGHNESS = clamp(base_roughness + fracture * 0.08 + pores * 0.10 - fresh * 0.06, 0.43, 0.96);
	METALLIC = 0.0;
	SPECULAR = quartz ? 0.42 : 0.27;
}
