shader_type sky;
render_mode use_debanding;
uniform sampler2D stars : source_color, filter_linear, repeat_enable;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec4 atmosphere : source_color;
uniform vec3 sun_direction;
uniform float cloud_cover;
uniform int habitat;
uniform vec4 haze : source_color;
uniform vec3 moon_dir = vec3(-0.86,0.34,-0.39);

void sky() {
	vec3 ray = EYEDIR;
	float altitude = max(ray.y,0.0);
	float air = exp(-altitude*5.8);
	vec3 night = texture(stars,SKY_COORDS).rgb;
	vec3 sky_color = mix(night * 0.87 + vec3(0.016,0.028,0.045), haze.rgb, air * 0.86);
	vec3 sun = normalize(sun_direction);
	sky_color = mix(sky_color,atmosphere.rgb*(0.55+air*0.51),0.48);
	float daylight = clamp(dot(ray,sun),0.0,1.0);
	float horizon = exp(-abs(ray.y-0.036)*5.4);
	sky_color += horizon*mix(vec3(0.11,0.14,0.16),vec3(0.40,0.25,0.14),daylight*daylight);
	sky_color += vec3(0.55,0.32,0.16)*pow(daylight,36.0);
	sky_color += vec3(1.0,0.85,0.59)*smoothstep(0.99942,0.99983,daylight);
	vec3 moon = normalize(moon_dir);
	vec3 right = normalize(cross(moon,vec3(0.0,1.0,0.0)));
	vec3 up = cross(right,moon);
	vec2 disc = vec2(dot(ray,right),dot(ray,up)) / 0.133;
	float radius = length(disc);
	if (dot(ray,moon) > 0.94) {
		vec2 tilt = mat2(vec2(0.93,0.37),vec2(-0.37,0.93))*disc;
		float rings = length(vec2(tilt.x,tilt.y*4.0));
		float band = smoothstep(1.28,1.39,rings)*(1.0-smoothstep(2.10,2.23,rings));
		band *= 0.69+0.16*sin(rings*24.0)+0.09*cos(rings*42.0);
		band *= 1.0-smoothstep(0.0,0.022,0.033-abs(rings-1.82));
		vec3 dust = mix(vec3(0.56,0.47,0.43),haze.rgb,0.45);
		sky_color = mix(sky_color,dust,band*0.7);
		if (radius < 1.0) {
			vec3 normal = vec3(disc,sqrt(max(0.0,1.0-radius*radius)));
			float phase = smoothstep(-0.13,0.83,dot(normal,normalize(vec3(-0.83,0.49,0.19))));
			float belt = sin(disc.y*24.0+sin(disc.x*2.4+disc.y*7.0)*0.65) + 0.38*sin(disc.y*57.0);
			vec3 planet = mix(vec3(0.055,0.084,0.126),vec3(0.63,0.52,0.44)*(0.91+0.08*belt),phase);
			sky_color = mix(sky_color,mix(planet,haze.rgb,0.23),1.0-smoothstep(0.98,1.0,radius));
			if (tilt.y<0.0) { sky_color = mix(sky_color,dust,band*0.7); }
		}
	}
	// A thin high cloud deck disperses into haze at the horizon and passes
	// in front of the planet. Sampling a baked density field keeps the sky static.
	vec2 plane = ray.xz / (0.25+max(0.0,ray.y)*1.6);
	vec3 vapor = texture(clouds,plane*vec2(0.19,0.32)+moon_dir.xz*0.32).rgb;
	float layer = smoothstep(0.41,0.67,vapor.r*0.86+vapor.b*0.14);
	float wisps = smoothstep(0.53,0.77,vapor.b)*0.16;
	vec3 cloud_light = mix(atmosphere.rgb*0.75,vec3(0.83,0.79,0.73),0.28+vapor.g*0.42+daylight*0.18);
	float cover = cloud_cover*(layer*0.52+wisps)*smoothstep(-0.04,0.16,ray.y);
	if (habitat == 6) {
		// A static, folded emission curtain above the veilcap fields.
		float az = atan(ray.z,ray.x);
		float hem = .29+.088*sin(az*3.0)+.046*sin(az*7.0);
		float rise = ray.y-hem;
		float ribbon = smoothstep(-.018,.018,rise)*exp(-max(0.0,rise)*14.0);
		float rays = .55+.24*sin(az*61.0+ray.y*2.2)+.16*sin(az*95.0);
		sky_color = sky_color*vec3(.61,.67,.86) + vec3(.15,.54,.43)*ribbon*rays;
		cover *= .28;
	} else if (habitat == 7) {
		// Suspended ash concentrates in a low bank, leaving the zenith clear.
		float ash = exp(-abs(ray.y-.055)*7.0)*(.34+.41*vapor.r);
		sky_color = mix(sky_color,vec3(.45,.38,.28),ash);
	} else if (habitat == 0) {
		sky_color += vec3(.23,.22,.18)*horizon;
		cover *= .36;
	}
	COLOR = mix(sky_color,cloud_light,cover);
}
