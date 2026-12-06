shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D vapor : filter_linear_mipmap, repeat_enable;
varying float phase;
varying float near_weight;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float height = length(MODEL_MATRIX[1].xyz);
	phase = dot(foot.xz,vec2(.37,.19));
	float rise = 1.0-UV.y;
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 p = foot + vec3(.54,.0,.15)*rise*rise*height + vec3(0.0,rise*height,0.0);
	p += right * ((UV.x-.5)*height*(.20+.52*rise) + .09*height*rise*sin(phase+TIME*.63+rise*5.0));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.0);
	near_weight = 1.0-smoothstep(22.0,40.0,distance(foot,CAMERA_POSITION_WORLD));
}

void fragment() {
	float rise = 1.0-UV.y;
	vec2 drift = vec2(UV.x*.49+phase,rise*.81-TIME*.12);
	float puff = texture(vapor,drift).r;
	float edge = abs(UV.x-.5)*2.0;
	float body = smoothstep(.22,.67,puff-edge*.32);
	float fade = smoothstep(0.0,.09,rise)*(1.0-smoothstep(.36,1.0,rise));
	ALBEDO = mix(vec3(.62,.58,.44),vec3(.84,.82,.67),puff);
	ALPHA = body*(1.0-smoothstep(.32,1.0,edge))*fade*near_weight*.46;
}
