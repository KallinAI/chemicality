shader_type sky;
render_mode use_debanding;
uniform sampler2D stars : source_color, filter_linear, repeat_enable;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec4 atmosphere : source_color;
uniform vec3 sun_direction;
uniform float cloud_cover;
uniform int habitat;
uniform bool crossing = false;
uniform vec4 haze : source_color;
uniform vec4 ground_color : source_color;
uniform vec3 moon_dir = vec3(-0.86,0.34,-0.39);

// Rust Hollow sits close to a giant. Sample the existing cloud atlas on
// its disc as well as in the air so the bands break up at two scales.
vec3 giant(vec2 disc, vec3 background) {
	float r = length(disc);
	vec2 plane = mat2(vec2(0.885, -0.466), vec2(0.466, 0.885)) * disc;
	float orbit = length(plane * vec2(1.0, 5.8));
	float edge = 1.0 - smoothstep(1.0, 1.14, r);
	vec3 sky = background + vec3(0.91, 0.54, 0.25) * edge * 0.29;
	if (r < 1.0) {
		float z = sqrt(max(0.0, 1.0 - r * r));
		vec3 n = vec3(disc, z);
		float day = smoothstep(-0.26, 0.83, dot(n, normalize(vec3(-0.82, 0.52, -0.25))));
		vec2 swirls = vec2(plane.x, plane.y + 0.125 * z);
		float storm = texture(clouds, swirls * vec2(0.53, 1.24) + 0.51).g;
		float lat = swirls.y + 0.030 * storm + 0.013 * sin(plane.x * 12.0 + swirls.y * 7.0);
		float wake = texture(clouds, vec2(plane.x * 0.19, lat * 2.5)).r;
		float stripe = 0.12 * sin(lat * 94.0) + 0.09 * sin(lat * 172.0) + 0.17 * sin(lat * 25.0);
		vec3 lit = mix(vec3(0.63,0.20,0.13), vec3(1.0,0.75,0.47), clamp(wake + stripe, 0.0, 1.0));
		vec3 shadow = vec3(0.027, 0.090, 0.165) * (0.88 + wake * 0.64 + stripe);
		vec3 giant_color = mix(shadow, lit, day);
		giant_color += vec3(0.46,0.71,0.88) * pow(1.0 - z, 4.0);
		sky = mix(giant_color,background,0.14 + 0.29 * smoothstep(-0.15, 0.95, -disc.y));
	}
	if (r >= 1.0 || plane.y < 0.0) {
		float band = smoothstep(1.24,1.38,orbit) * (1.0 - smoothstep(2.23,2.64,orbit));
		float grit = 0.72 + 0.081 * sin(orbit * 78.0) + 0.12 * cos(orbit * 43.0);
		band *= smoothstep(0.023,0.044,abs(orbit-1.92));
		float strand = 1.0 - smoothstep(0.002,0.035,abs(orbit-2.74));
		sky = mix(sky, vec3(1.0,0.75,0.45), band * grit * 0.80 + strand * 0.48);
	}
	return sky;
}

vec3 satellite(vec3 sky, vec2 p, vec3 tint, float phase) {
	float r = dot(p, p);
	if (r < 1.0) {
		float z = sqrt(1.0 - r);
		float pits = texture(clouds, p * 0.41 + z * 0.19).r;
		float sunlit = smoothstep(-0.09, 0.28, -p.x * 0.71 + p.y * 0.34 + z * phase);
		vec3 surface = mix(min(sky, vec3(0.98)) * vec3(0.38,0.52,0.66), tint * (0.68 + pits * 0.52), sunlit);
		surface += tint * pow(1.0-z, 3.0) * 0.52;
		sky = mix(sky, surface, 0.97 * (1.0 - smoothstep(0.963, 1.0, r)));
	}
	return sky;
}

// A fault splits the lensed image of the moon above the glass desert.
vec3 fault_moon(vec3 sky, vec2 p) {
	vec2 fault = mat2(vec2(0.83,0.56),vec2(-0.56,0.83)) * p;
	float joint = fault.x + 0.061 * sin(9.0 * fault.y) + 0.034 * sin(21.0 * fault.y);
	float split = sign(joint) * (0.036 + 0.028 * sin(5.0 * fault.y));
	fault.x -= split;
	fault.y += split * 3.4;
	float r = length(fault);
	if (r < 1.0 && abs(joint) > abs(split)) {
		float z = sqrt(1.0 - r*r);
		float scan = texture(clouds, fault * 0.46 + z * 0.14).g;
		float lit = smoothstep(-0.18, 0.65, fault.y - fault.x * 0.52 - z * 0.4);
		vec3 glass = mix(vec3(0.079,0.042,0.18),vec3(0.21,0.71,0.95), lit);
		glass *= 0.44 + scan * 1.07;
		glass += vec3(0.51,0.81,1.0) * pow(r,15.0);
		glass += vec3(1.6,0.53,0.13) * exp(-27.0 * (abs(joint) - abs(split)));
		sky = mix(sky,glass,0.95);
	}
	return sky;
}

vec3 curtain(float az, float height, vec3 base, vec3 crown) {
	float tail = max(0.0, height);
	float billow = sin(az * 13.0 + cos(az * 7.0) * 2.3);
	float threads = sin(az * 153.0 + billow * 4.7 + tail * 7.4);
	float ray = 0.58 + 0.18 * threads + 0.27 * cos(az * 48.0 - billow * 3.0);
	float hem = smoothstep(-0.017, 0.006, height) * exp(-tail * (13.0 + 3.6 * billow));
	return mix(base, crown, smoothstep(0.0,0.126,tail)) * hem * (0.31 + 0.60 * ray);
}

// Falling trails are drawn only into the static sky. The drifting motes
// below them can move without refreshing the environment map every frame.
vec3 shower(vec2 p) {
	float track = (p.x - p.y * 0.62) * 16.0;
	float phase = fract(sin(floor(track) * 57.1) * 341.142);
	float delta = abs(fract(track) - 0.5);
	float height = p.y - (0.14 + 0.26 * phase);
	float tail = smoothstep(-0.004, 0.003, height) * exp(-max(0.0,height) * (11.0 + 27.0 * phase));
	float core = exp(-delta * 53.0) + exp(-delta * 8.0) * 0.18;
	return vec3(1.48,1.62,0.36) * core * tail * (0.30 + phase);
}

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
	if (habitat == 2) {
		vec3 high = mix(vec3(0.018,0.36,0.48), zenith, smoothstep(0.15, 0.71, altitude));
		vec3 low = mix(vec3(1.28,0.74,0.35), vec3(0.97,0.44,0.29), smoothstep(0.0,0.13,altitude));
		sky_color = mix(low, high, smoothstep(0.065,0.36,altitude));
		sky_color += night * smoothstep(0.25,0.46,altitude) * 0.19;
	}
	if (habitat != 2) {
		float height = smoothstep(0.022, habitat == 4 ? 0.37 : 0.46, altitude);
		sky_color = mix(haze.rgb, atmosphere.rgb, height);
		if (habitat == 0) {
			sky_color += vec3(0.29,0.056,0.008) * exp(-abs(altitude - 0.16) * 16.0);
		} else if (habitat == 3) {
			sky_color += vec3(0.36,0.027,0.058) * exp(-abs(altitude - 0.16) * 11.0);
		} else if (habitat == 7) {
			sky_color += vec3(0.44,0.067,0.029) * exp(-abs(altitude-0.21)*15.0);
		}
	}
	float direct = (habitat == 4 || habitat == 6 || habitat == 7) ? 0.0 : 1.0;
	sky_color += direct * vec3(0.18,0.14,0.095)*pow(daylight,8.0);
	sky_color += direct * vec3(0.32,0.26,0.18)*pow(daylight,64.0);
	sky_color += direct * vec3(2.6,2.30,1.95)*smoothstep(0.99989,0.99996,daylight);
	if (ray.y < 0.0) {
		// The lower hemisphere reflects the local rock onto downward-facing surfaces.
		vec3 bounce = mix(vec3(0.12, 0.13, 0.16), ground_color.rgb, 0.32);
		sky_color = mix(haze.rgb * 0.58, bounce, smoothstep(0.0, 0.42, -ray.y));
	}
	vec3 moon = normalize(moon_dir);
	vec3 right = normalize(cross(moon,vec3(0.0,1.0,0.0)));
	vec3 up = cross(right,moon);
	vec2 disc = vec2(dot(ray,right),dot(ray,up)) / 0.121;
	if (dot(ray, moon) > 0.80) {
		if (habitat == 2) {
			sky_color = giant(disc * 0.64, sky_color);
		} else if (habitat == 0) {
			sky_color = satellite(sky_color, disc * 0.93, vec3(1.0,0.90,0.72), 0.01);
			sky_color = satellite(sky_color, (disc - vec2(1.41,-0.13)) * 2.35, vec3(1.1,0.60,0.38), 0.22);
		} else if (habitat == 3) {
			sky_color = fault_moon(sky_color, disc * 0.89);
		} else if (habitat == 4) {
			float r = length(disc);
			float rim = abs(r - 0.88);
			float flare = texture(clouds, disc * 0.78).r;
			vec3 corona = vec3(1.0,0.33,0.048) * exp(-rim * 5.9) * (1.1 + flare);
			sky_color = mix(vec3(0.049,0.023,0.062), sky_color + corona, smoothstep(0.85,0.88,r));
			sky_color += vec3(2.6,1.47,0.62) * exp(-rim * 38.0);
		} else if (habitat == 5) {
			sky_color = satellite(sky_color, disc * 0.65, vec3(0.93,1.0,0.60), -0.63);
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
	if (habitat == 2) {
		float lit = smoothstep(0.18,0.72,vapor.g + wisps * 0.29);
		cloud_light = mix(vec3(0.36,0.23,0.31), vec3(1.14,0.70,0.43), lit);
		cover *= (1.0 - smoothstep(0.14,0.62,ray.y) * 0.73) * 0.84;
	} else if (habitat == 0) {
		cover *= 0.54;
	} else if (habitat == 1) {
		cloud_light *= vec3(1.12,1.12,1.15);
		cover *= 1.10;
	} else if (habitat == 3) {
		cloud_light *= vec3(1.24,0.66,0.46);
		cover *= 0.72;
		sky_color += night * smoothstep(0.23,0.50,altitude) * 0.47;
	} else if (habitat == 4) {
		cloud_light = mix(vec3(0.082,0.045,0.096),vec3(0.74,0.17,0.042),smoothstep(0.36,0.78,vapor.g));
		cover *= mix(0.37,0.94,smoothstep(0.53,1.76,length(disc)));
	} else if (habitat == 5) {
		float fringe = dot(ray,right)*12.0 + ray.y*4.8;
		float shafts = pow(0.5 + 0.5*sin(fringe*3.0+cos(fringe)),4.0);
		sky_color += vec3(0.36,0.44,0.25) * (crossing ? 0.25 : 1.0) * shafts * (0.26 + 0.74*vapor.b) * smoothstep(0.09,0.36,altitude);
		cloud_light *= vec3(0.69,0.92,0.73);
		cover *= 0.78;
	} else if (habitat == 6) {
		if (crossing) {
			// Irregular, folded ribbons above a cooler band of mist.
			float az = atan(dot(ray,right), dot(ray,moon));
			float fold = sin(az * 5.0 + 1.2 * cos(az * 4.0)) + 0.34 * sin(az * 16.0);
			float veil = smoothstep(0.06, 0.32, altitude);
			float high = 0.30 + 0.064 * fold + 0.033 * (wisps - 0.5);
			float rays = 0.47 + 0.45 * vapor.g + 0.21 * cos(az * 59.0 + 1.4 * fold);
			vec3 polar = mix(vec3(0.48,0.34,0.69), vec3(0.028,0.055,0.155), smoothstep(0.0,0.37,altitude));
			polar += night * (0.09 + 0.85 * veil);
			polar += vec3(0.38,0.19,0.29) * exp(-abs(altitude-0.06)*10.0) * (0.42 + vapor.g);
			polar += curtain(az, altitude - high, vec3(0.07,0.89,0.83), vec3(0.13,0.26,0.87)) * rays;
			polar += curtain(az+0.68, altitude - 0.37 + 0.083*cos(5.0*az+0.4*fold), vec3(0.78,0.29,0.68), vec3(0.23,0.12,0.67)) * (0.33 + vapor.r);
			polar += vec3(0.08, 0.12, 0.19) * exp(-dot(disc,disc)*0.44);
			if (dot(ray,moon) > 0.90) {
				polar = satellite(polar,disc*1.39,vec3(0.90,0.92,1.0),-0.48);
			}
			sky_color = mix(sky_color,polar,smoothstep(-0.06,0.0,ray.y));
			cloud_light = vec3(0.60,0.51,0.84) * (0.5 + vapor.g);
			cover = cover * 0.76 + 0.28 * vapor.b * (1.0 - veil);
		} else {
			float az = atan(dot(ray,right), dot(ray,moon));
			float hem = 0.247 + 0.058*sin(5.0*az) + 0.043*cos(11.0*az);
			sky_color *= vec3(0.64,0.57,0.93);
			sky_color += curtain(az, altitude - hem, vec3(0.04,0.98,0.82),vec3(0.30,0.03,0.84));
			sky_color += curtain(az+0.63, altitude - 0.34 + 0.047*cos(7.0*az), vec3(0.88,0.13,0.64),vec3(0.13,0.12,0.67));
			sky_color += night * 0.85*smoothstep(0.11,0.36,altitude);
			cover *= 0.31;
		}
	} else if (habitat == 7) {
		cloud_light = mix(vec3(0.21,0.093,0.19),vec3(0.78,0.71,0.16),vapor.g);
		sky_color += shower(vec2(dot(ray,right),altitude)) * smoothstep(0.0,0.2,altitude);
		cover *= 0.73;
	}
	COLOR = mix(sky_color,cloud_light,cover);
}
