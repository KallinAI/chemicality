shader_type spatial;
render_mode cull_disabled;

uniform sampler2D surface_art : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D deposits : filter_linear_mipmap, repeat_enable;
uniform sampler2D parent_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stone : source_color;
uniform vec4 mineral_light : source_color;
uniform bool floor_surface;
uniform bool surveyed_banks;
uniform int facies;
uniform vec3 wreck_at;
uniform vec3 beacon_at;
varying vec3 position_ws;
varying vec3 normal_ws;

void vertex() {
	position_ws = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	normal_ws = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 p = position_ws;
	float dip = sin(dot(p.xz,vec2(0.094,0.068))) * 0.74 + sin(p.z*0.31-p.x*0.19)*0.19;
	float shelf = smoothstep(0.13,0.82,abs(normal_ws.y));
	// Each survey covers a different area. Keep bedding in world units on
	// adjacent faces, with a steeper inclination in the schist provinces.
	float scale = (facies == 0 || facies == 1) ? 0.139 : (facies == 5 ? 0.276 : 0.195);
	float strike = (facies == 3 || facies == 4 || facies == 6) ? dot(p.xz,vec2(0.25,-0.18)) : 0.0;
	vec2 cliff = vec2(p.x+p.z*0.08, -p.y+dip*0.48+strike)*scale;
	vec2 ground = mat2(vec2(0.93,0.37),vec2(-0.37,0.93))*p.xz * 0.239;
	vec2 uv = floor_surface ? ground : cliff;
	vec3 detail = texture(surface_art,uv).rgb;
	vec3 relief = texture(relief_art,uv*(floor_surface ? 2.2 : 1.0)).rgb;
	vec3 large = texture(surface_art,uv*0.427+vec2(0.37,0.14)).rgb;
	vec2 tilt = relief.rg*2.0-1.0;
	vec3 offset = vec3(dot(tilt,vec2(0.93,0.37)),0.0,dot(tilt,vec2(-0.37,0.93)));
	if (!floor_surface) {
		vec2 cross_bed = vec2((p.z-p.x*0.08)*scale+0.34,cliff.y);
		vec2 aspect = pow(abs(normal_ws.xz),vec2(4.0));
		float across = aspect.x / max(0.001,aspect.x+aspect.y);
		// Keep bedding continuous across small bevels. On a deep return the
		// exposed side gets its own projection, preserving the scale of the grain.
		bool cliff_face = surveyed_banks && UV.x >= 0.99;
		if (cliff_face) {
			float axis = UV.x-1.0;
			float alignment = 1.0-smoothstep(0.28,0.82,abs(axis-across));
			across = mix(across,axis,0.82*alignment);
		}
		detail = mix(detail,texture(surface_art,cross_bed).rgb,across);
		vec3 cross_relief = texture(relief_art,cross_bed).rgb;
		vec2 cross_tilt = cross_relief.rg*2.0-1.0;
		offset = mix(vec3(tilt.x,-tilt.y,0.08*tilt.x),
				vec3(-0.08*cross_tilt.x,-cross_tilt.y,cross_tilt.x),across);
		relief.b = mix(relief.b,cross_relief.b,across);
		float cap = smoothstep(0.55,0.95,normal_ws.y);
		if (cliff_face) { cap *= 0.20; }
		detail = mix(detail,texture(surface_art,ground*0.86).rgb,cap);
		offset *= 1.0-cap;
	}
	vec3 surface = normalize(normal_ws);
	offset -= surface * dot(surface,offset);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*offset*(floor_surface ? 0.63 : 0.96));
	float fracture = floor_surface ? max(0.0,1.0-2.0*relief.b) : 1.0-relief.b;
	float filling = floor_surface ? max(0.0,2.0*relief.b-1.0) : 0.0;
	float bed = sin((p.y-dip)*3.7+large.r*2.7);
	float ore = smoothstep(0.89,0.993,bed) * smoothstep(0.18,0.48,large.r) * (1.0-shelf);
	vec3 chalk = mix(stone.rgb, vec3(0.80,0.69,0.58),0.20);
	float weather = smoothstep(-0.77,0.66,sin(p.x*0.14+sin(p.z*0.23))+cos(p.z*0.12));
	vec3 tint = mix(stone.rgb*1.18, chalk, weather*0.72);
	vec3 pigment = mix(vec3(0.46,0.45,0.45),tint,floor_surface ? 0.48 : 0.78);
	vec3 tone = mix(detail,large,0.22)*(0.21+pigment*1.19);
	if (!floor_surface) {
		tone = mix(detail,large,0.075)*(0.75+pigment*0.50);
	} else {
		// The two scales of deposited sediment separate quiet silt from gravel bars.
		float drift = smoothstep(0.18,0.80,weather*0.74+large.r*0.34);
		tone = mix(detail,large,0.21+drift*0.20)*0.80;
		vec3 fragments = texture(parent_rock,ground*1.72+vec2(0.34,0.71)).rgb;
		float lag = smoothstep(0.31,0.73,large.r*0.47+weather*0.44+filling*0.27);
		tone = mix(tone,fragments*0.78,lag*0.56);
	}
	tone *= floor_surface ? 0.72 + large.g * 0.39 : 0.98+bed*0.021;
	tone = mix(tone, mix(chalk,mineral_light.rgb,0.22), ore*(floor_surface ? 0.34 : 0.08));
	// Joint shadows and narrow calcite fillings follow the same relief that bends
	// the light. The deposits weather away in patches instead of circling every wall.
	float joint = fracture * smoothstep(0.15,0.68,detail.r*0.58+weather*0.54) * (floor_surface ? 0.29 : 0.47);
	tone *= 1.0 - joint;
	vec3 deposit = mix(chalk, vec3(0.66,0.49,0.31),weather*0.42);
	float fleck = filling * smoothstep(0.23,0.68,large.g+0.16*weather);
	tone = mix(tone,deposit,fleck*(floor_surface ? 0.34 : 0.58));
	if (floor_surface) {
		float silt = smoothstep(0.26,0.70,0.55*weather+large.r*0.47-filling*0.29);
		tone = mix(tone,tint*(0.40+large.r*0.16),silt*0.34);
	}
	// Mineral-rich runoff leaves an irregular apron below vertical faces.
	float seep = smoothstep(0.37,0.83,large.g*0.65+weather*0.49+sin(p.x*.75+p.z*.48)*0.12);
	float drape = smoothstep(0.17,0.81,detail.r*0.92+large.g*0.33);
	vec3 stain = facies == 2 ? vec3(0.47,0.27,0.14) : vec3(0.29,0.43,0.38);
	tone = mix(tone,tone*(0.52+stain),seep*drape*(1.0-shelf)*0.68);
	float polish = 0.0;
	float water = 0.0;
	if (facies == 2) {
		float iron = smoothstep(0.04,0.82,bed*0.42+weather*0.60+large.r*0.4);
		tone = mix(vec3(dot(tone,vec3(0.31,0.52,0.17))),tone,0.79);
		tone *= mix(vec3(0.93,0.93,0.95),vec3(0.96,0.91,0.86),iron);
	} else if (facies == 0 || facies == 1) {
		float salt = smoothstep(0.34,0.66,large.r+weather*0.22);
		tone = mix(tone*0.89,vec3(0.52,0.52,0.49),salt*(floor_surface ? 0.11 : 0.14));
	} else if (facies == 5 && floor_surface) {
		polish = smoothstep(0.50,0.73,weather*0.68+large.r*0.31-p.y*0.22);
		tone = mix(tone,tone*vec3(0.39,0.66,0.62),polish);
		// Thin pools collect on the low terrace. Silt rims trace their irregular
		// edges while open water reflects the sky at grazing angles.
		float basin = sin(p.x*0.46+p.z*0.23)*0.26 + cos(p.z*0.63+sin(p.x*0.3))*0.22 + large.r*0.55;
		float terrace = 1.0-smoothstep(.03,.24,min(abs(p.y),abs(p.y-1.9)));
		water = smoothstep(0.16,0.25,basin)*terrace;
		float tide = (smoothstep(0.08,0.16,basin)-smoothstep(0.16,0.25,basin))*terrace;
		tone = mix(tone,vec3(0.33,0.33,0.24),tide*0.28);
		float breeze = sin(p.x*1.32-p.z*0.84)+sin(p.z*1.03+p.x*0.67);
		vec3 ripple = normalize(vec3(0.012*cos(p.x*6.4+p.z*2.8+breeze*2.4+TIME*0.72),
				1.0,0.013*sin(p.z*7.2-p.x*3.8+breeze*1.7-TIME*0.85)));
		vec3 wet_normal = normalize(mat3(VIEW_MATRIX)*ripple);
		float fresnel = pow(1.0-clamp(dot(wet_normal,VIEW),0.0,1.0),2.5);
		tone = mix(tone,mix(tone*vec3(0.28,0.53,0.52),vec3(0.27,0.40,0.42),0.09+0.63*fresnel),water);
		NORMAL = normalize(mix(NORMAL,wet_normal,water*0.89));
		polish = max(polish,water);
	} else if (facies == 3 || facies == 4) {
		polish = smoothstep(0.34,0.57,large.r+detail.r*0.27)*0.42;
	}
	vec3 mineral_glow = vec3(0.0);
	if (facies == 7) {
		float ash = dot(tone,vec3(.33,.51,.16));
		vec3 scoria = vec3(.74,.76,.80)*ash;
		tone = mix(scoria,scoria*vec3(1.18,.91,.54),drape*seep*.82);
	}
	if (floor_surface && (facies == 0 || facies == 4 || facies == 6 || facies == 7)) {
		vec3 deposit_map = texture(deposits,p.xz*0.083+large.r*0.009).rgb;
		if (facies == 0) {
			float crust = smoothstep(0.19,0.66,weather*0.49+large.r*0.58);
			tone = mix(tone,vec3(0.73,0.74,0.69)*(0.85+0.21*detail.g),0.47+crust*0.30);
			tone *= 1.0-deposit_map.r*0.29;
			tone += vec3(0.17)*smoothstep(0.08,0.47,deposit_map.r)*(1.0-smoothstep(0.47,0.90,deposit_map.r));
		} else if (facies == 4) {
			float cleavage = smoothstep(.23,.64,detail.g*.75+large.r*.32)*(.36+.64*weather);
			tone *= vec3(0.71,0.80,0.86)*(0.90+cleavage*0.16);
			polish = max(polish,cleavage*0.40);
		} else if (facies == 6) {
			mineral_glow = vec3(0.27,0.73,0.68)*deposit_map.b*seep;
		} else {
			float fissure = deposit_map.g*(0.29+0.71*smoothstep(0.16,0.58,seep+large.r*0.37));
			tone *= vec3(0.58,0.60,0.54);
			mineral_glow = vec3(0.93,0.74,0.23)*fissure;
		}
	}
	float occlusion = mix(0.40,1.11, smoothstep(0.38,1.0,COLOR.r));
	vec3 weathered = tone * occlusion;
	// Dust cools the successive mountain ranges, preserving contrast in the play space.
	float distant_ridge = step(COLOR.b+0.24,COLOR.r);
	float aerial = smoothstep(20.0,96.0,length(VERTEX));
	vec3 far_stone = mix(vec3(0.29,0.34,0.40),vec3(0.47,0.49,0.49),
			clamp(surface.y*0.5+surface.x*0.31+drape*0.12,0.0,1.0));
	weathered = mix(weathered,far_stone,distant_ridge*0.81);
	ALBEDO = mix(weathered,vec3(0.24,0.31,0.36),aerial*0.57);
	ROUGHNESS = 0.86-ore*0.21-polish*0.60-water*0.10;
	SPECULAR = 0.18+ore*0.10+polish*0.44;
	float amber = 1.0-smoothstep(0.3,3.6,distance(p,wreck_at));
	float blue = 1.0-smoothstep(0.2,3.4,distance(p,beacon_at));
	EMISSION = mineral_glow + tone * (vec3(0.86,0.34,0.12)*amber + vec3(0.15,0.82,0.91)*blue) * 0.26;
	if (facies == 7 || facies == 6) { EMISSION += mineral_light.rgb*ore*(facies == 7 ? 0.24 : 0.13); }
}
