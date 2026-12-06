shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform bool gravel;
uniform bool foliage = true;
uniform vec4 region_tint : source_color = vec4(1.0);
varying vec3 local;
varying vec3 world;

void vertex() {
	local = VERTEX;
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	// Shrink very distant patches into their roots before their batch is culled.
	float retreat = smoothstep(25.0,38.0,distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD));
	VERTEX *= 1.0-retreat;
	if (foliage) {
		float gust = sin(world.x*0.41+world.z*0.29+TIME*1.32)*(1.0-retreat);
		VERTEX.x += gust*max(0.0,local.y)*max(0.0,local.y)*0.034;
	}
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (OUTPUT_IS_SRGB) { paint = 1.055*pow(max(paint,vec3(0.0005)),vec3(1.0/2.4))-0.055; }
	vec2 uv = vec2(world.x+world.z*0.63,world.y*0.83+world.z*0.44);
	float mottling = texture(grain,uv*1.34).r;
	float contact = smoothstep(-0.025,foliage ? 0.38 : 0.085,local.y);
	if (gravel) {
		paint = mix(paint,region_tint.rgb*(0.53+dot(paint,vec3(0.30,0.54,0.16))*0.77),0.78);
	}
	ALBEDO = paint*mix(vec3(1.0),region_tint.rgb,0.23)*(0.59+contact*0.34+mottling*0.28);
	ROUGHNESS = foliage ? 0.54+mottling*0.19 : 0.80;
	SPECULAR = foliage ? 0.33 : 0.23;
	BACKLIGHT = foliage ? paint*0.12 : vec3(0.0);
}
