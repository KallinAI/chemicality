shader_type spatial;
uniform sampler2D plates : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec3 local;
varying vec3 side;

void vertex() {
	local = VERTEX;
	side = abs(NORMAL);
}

void fragment() {
	vec2 coords = side.y > max(side.x,side.z) ? local.xz : (side.x > side.z ? local.zy : local.xy);
	float patina = texture(wear,coords*1.27).r;
	vec3 enamel = COLOR.rgb;
	if (OUTPUT_IS_SRGB) { enamel = 1.055 * pow(max(enamel,vec3(0.0005)),vec3(1.0/2.4)) - 0.055; }
	vec2 pan = side.y > max(side.x,side.z) ? local.zx : (side.x > side.z ? local.zy : local.xy);
	float plate = texture(plates,pan*0.89+vec2(0.15,0.34)).r;
	float chips = smoothstep(0.53,0.72,patina);
	ALBEDO = mix(enamel*clamp(plate*1.82+0.09,0.23,1.27)*(0.71+patina*0.64),vec3(0.62,0.61,0.54),chips*0.44);
	ROUGHNESS = 0.61-patina*0.23;
	METALLIC = 0.22+chips*0.17;
	SPECULAR = 0.46;
}
