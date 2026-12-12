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
	float chips = smoothstep(0.62,0.79,patina);
	float dust = (1.0-smoothstep(0.04,0.46,local.y))*(0.17+patina*0.24);
	float recess = 1.0-smoothstep(0.16,0.38,plate);
	vec3 paint = enamel*clamp(plate*1.45+0.23,0.40,1.13)*(0.90+patina*0.17);
	paint = mix(paint,vec3(0.39,0.38,0.34),chips*0.30);
	paint *= 1.0-recess*0.19;
	ALBEDO = mix(paint,vec3(0.23,0.19,0.14),dust);
	ROUGHNESS = clamp(0.68+recess*0.18+dust*0.24-chips*0.31,0.32,0.94);
	METALLIC = (0.12+chips*0.60)*(1.0-dust);
	SPECULAR = 0.40;
}
