shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform float phase;
uniform float charge;

void fragment() {
	float height = 1.0 - UV.y;
	float core = pow(clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),9.0);
	float rim = pow(clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),1.4);
	float pulse = pow(0.5+0.5*cos(height*25.0-phase*4.4),9.0);
	float reach = (1.0-smoothstep(0.38,1.0,height))*smoothstep(0.0,0.032,height);
	ALBEDO = mix(vec3(0.15,0.76,0.79),vec3(0.72,1.0,0.94),core);
	ALPHA = reach * (0.065*rim + core*(0.19+pulse*0.14+charge*0.26));
}
