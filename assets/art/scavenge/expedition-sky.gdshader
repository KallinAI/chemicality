shader_type sky;
render_mode use_debanding;
uniform sampler2D stars : source_color, filter_linear, repeat_enable;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec4 atmosphere : source_color;
uniform vec3 sun_direction;
uniform float cloud_cover;
uniform int habitat;
uniform vec4 haze : source_color;
uniform vec4 ground_color : source_color;
uniform vec3 moon_dir = vec3(-0.86,0.34,-0.39);

void sky() {
	vec3 ray = EYEDIR;
	float altitude = max(ray.y,0.0);
	float air = exp(-altitude*4.5);
	vec3 night = texture(stars,SKY_COORDS).rgb;
	vec3 sun = normalize(sun_direction);
	float daylight = clamp(dot(ray,sun),0.0,1.0);
	float horizon = exp(-abs(ray.y)*7.0);
	vec3 zenith = atmosphere.rgb * vec3(0.64,0.75,0.88);
	vec3 sky_color = mix(zenith, haze.rgb, air*0.88);
	// A broad aerosol lobe surrounds the sun; the rest of the sky stays cool.
	sky_color += vec3(0.18,0.14,0.095)*pow(daylight,8.0);
	sky_color += vec3(0.32,0.26,0.18)*pow(daylight,64.0);
	sky_color += vec3(2.6,2.30,1.95)*smoothstep(0.99989,0.99996,daylight);
	if (ray.y < 0.0) {
		// The lower hemisphere reflects the local rock onto downward-facing surfaces.
		vec3 bounce = mix(vec3(0.12, 0.13, 0.16), ground_color.rgb, 0.32);
		sky_color = mix(haze.rgb * 0.58, bounce, smoothstep(0.0, 0.42, -ray.y));
	}
	vec3 moon = normalize(moon_dir);
	vec3 right = normalize(cross(moon,vec3(0.0,1.0,0.0)));
	vec3 up = cross(right,moon);
	vec2 disc = vec2(dot(ray,right),dot(ray,up)) / 0.121;
	float radius = length(disc);
	bool foreground_ring = false;
	if (dot(ray,moon) > 0.94) {
		vec2 tilt = mat2(vec2(0.93,0.37),vec2(-0.37,0.93))*disc;
		float rings = length(vec2(tilt.x,tilt.y*4.0));
		float band = smoothstep(1.28,1.39,rings)*(1.0-smoothstep(2.10,2.23,rings));
		band *= 0.69+0.16*sin(rings*24.0)+0.09*cos(rings*42.0);
		band *= 1.0-smoothstep(0.0,0.022,0.033-abs(rings-1.82));
		vec3 dust = mix(vec3(0.56,0.47,0.43),haze.rgb,0.45);
		if (radius < 1.0) {
			vec3 normal = vec3(disc,sqrt(max(0.0,1.0-radius*radius)));
			float phase = smoothstep(-0.13,0.83,dot(normal,normalize(vec3(-0.83,0.49,0.19))));
			float belt = sin(disc.y*24.0+sin(disc.x*2.4+disc.y*7.0)*0.65) + 0.38*sin(disc.y*57.0);
			vec3 planet = mix(vec3(0.055,0.084,0.126),vec3(0.63,0.52,0.44)*(0.91+0.08*belt),phase);
			sky_color = mix(sky_color,mix(planet,haze.rgb,0.23),1.0-smoothstep(0.98,1.0,radius));
			foreground_ring = tilt.y < 0.0;
		}
		if (radius >= 1.0 || foreground_ring) {
			sky_color = mix(sky_color, dust, band * 0.82);
		}
	}
	// A thin high cloud deck disperses into haze at the horizon and passes
	// in front of the planet. Sampling a baked density field keeps the sky static.
	vec2 plane = ray.xz / (0.13+max(0.0,ray.y)*1.7);
	vec3 vapor = texture(clouds,plane*vec2(0.17,0.25)+moon_dir.xz*0.32).rgb;
	float wisps = texture(clouds,plane*vec2(0.39,0.14)+vec2(0.31,0.73)).b;
	float layer = smoothstep(0.49-cloud_cover*0.12,0.78,vapor.r*0.78+wisps*0.22);
	float optical_depth = 1.0-exp(-layer*3.0);
	vec3 cloud_base = mix(atmosphere.rgb*0.72,haze.rgb*0.85,0.55);
	vec3 cloud_top = habitat == 4 ? vec3(0.53,0.30,0.25) : vec3(0.91,0.90,0.86);
	if (habitat == 7) { cloud_top = vec3(0.49,0.63,0.40); }
	vec3 cloud_light = mix(cloud_base,cloud_top,smoothstep(0.26,0.78,vapor.g));
	cloud_light += vec3(0.22,0.19,0.14)*pow(daylight,18.0)*(1.0-layer);
	float cover = optical_depth*min(cloud_cover*1.45,0.93)*smoothstep(-0.015,0.12,ray.y);
	if (habitat == 6) {
		// A static, folded emission curtain above the veilcap fields.
		float az = atan(ray.z,ray.x);
		float hem = .29+.088*sin(az*3.0)+.046*sin(az*7.0);
		float rise = ray.y-hem;
		float ribbon = smoothstep(-.018,.018,rise)*exp(-max(0.0,rise)*14.0);
		float rays = .55+.24*sin(az*61.0+ray.y*2.2)+.16*sin(az*95.0);
		sky_color = sky_color*vec3(.69,.73,.87) + vec3(.07,.23,.18)*ribbon*rays;
		sky_color += night*0.16*smoothstep(0.18,0.65,altitude);
		cover *= .28;
	} else if (habitat == 7) {
		// Suspended ash concentrates in a low bank, leaving the zenith clear.
		float ash = exp(-abs(ray.y-.055)*7.0)*(.34+.41*vapor.r);
		sky_color = mix(sky_color,vec3(.31,.40,.21),ash);
	} else if (habitat == 0) {
		sky_color = mix(sky_color,haze.rgb,horizon*0.12);
		cover *= .65;
	}
	COLOR = mix(sky_color,cloud_light,cover);
}
