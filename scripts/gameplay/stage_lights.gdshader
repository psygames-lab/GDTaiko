shader_type canvas_item;
render_mode unshaded, blend_add;

// Light sources are registered to the uncropped 1280 x 720 stage paintings.
uniform int scene;
uniform float elapsed;
uniform float energy;
uniform bool menu;
uniform float pulse;
uniform float roll_heat;
uniform float encore;

float halo(vec2 p, float radius) {
	vec2 d = p / radius;
	return 1.0 / (1.0 + dot(d, d));
}

float spotlight(vec2 p, float tilt) {
	float width = 14.0 + max(0.0, p.y) * 0.33;
	float u = abs(p.x - tilt * p.y) / width;
	float beam = (1.0 - smoothstep(0.73, 1.08, u)) * smoothstep(-6.0, 8.0, p.y);
	return halo(p, 17.0) + beam * (1.0 - smoothstep(12.0, 228.0, p.y)) * 0.5;
}

vec3 rooftop(vec2 p) {
	if (p.y < 230.0) {
		// Reflections running along the overhead train.
		float track = p.y - 211.0 + 0.231 * (p.x - 750.0);
		float glint = halo(vec2(mod(p.x + elapsed * 185.0, 763.0) - 381.0, track * 6.0), 49.0);
		vec3 train = vec3(0.33, 0.26, 0.17) * glint * smoothstep(742.0, 850.0, p.x);
		// Twin roaming beams fan out from the distant skyline after CLEAR.
		vec2 sky = vec2(p.x - 560.0, 183.0 - p.y);
		float sweep = 0.55 * sin(elapsed * 1.56);
		float beams = spotlight(sky, -0.48 + sweep) + spotlight(sky, 0.48 - sweep);
		return train + vec3(0.12, 0.25, 0.42) * beams * encore;
	}
	float sweep = sin(elapsed * 1.68) * (1.0 + pulse * 0.4);
	float pink = spotlight(p - vec2(114, 470), 0.62 + 0.67 * sweep);
	pink += spotlight(p - vec2(410, 525), 0.54 - 0.63 * sweep);
	float blue = spotlight(p - vec2(285, 500), 0.29 + 0.82 * cos(elapsed * 1.32));
	// Let the rim of the drum and the performer's jacket occlude the beams.
	float rim = max(569.0 + 0.0008 * (p.x - 300.0) * (p.x - 300.0), 882.0 - p.x * 2.08);
	float mask = 1.0 - smoothstep(rim - 19.0, rim + 2.0, p.y);
	blue *= mask;
	pink *= mask;
	blue += spotlight(p - vec2(1265, 501), -0.32 + 0.55 * sweep)
		* smoothstep(1162.0, 1225.0, p.x) * (1.0 - smoothstep(610.0, 660.0, p.y));
	return pink * vec3(0.66, 0.13, 0.33) + blue * vec3(0.08, 0.48, 0.66);
}

vec3 parade(vec2 p) {
	vec2 sun = p - vec2(285.0, 542.0);
	float angle = atan(sun.y, sun.x);
	float rays = 0.5 + 0.5 * sin(angle * 16.0 + elapsed * 0.68 + sin(angle * 7.0));
	float light = halo(sun, 111.0) * (0.82 + 0.18 * sin(elapsed * 1.47));
	light += rays * rays * halo(sun, 205.0) * 0.43 * smoothstep(35.0, 93.0, length(sun));
	float shafts = pow(max(0.0, sin(angle * 12.0 - elapsed * 0.8)), 5.0);
	light += (encore * 0.75 + pulse) * shafts * halo(sun, 285.0) * smoothstep(48.0, 140.0, length(sun))
		* (1.0 - smoothstep(480.0, 655.0, p.x));
	return vec3(0.36, 0.21, 0.075) * light * (1.0 - smoothstep(526.0, 611.0, p.y));
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 noir(vec2 p) {
	float light = 0.0;
	if (p.y < 230.0 || menu) {
		float axis = 828.0 + (p.y - 90.0) * (0.24 * sin(elapsed * 0.85) - 0.29);
		float u = abs(p.x - axis) / (60.0 + p.y * 0.5);
		light = (1.0 - smoothstep(0.25, 1.1, u)) * smoothstep(80.0, 104.0, p.y)
			* (0.41 + 0.054 * sin(elapsed * 1.9) - p.y * 0.001);
		light += halo(p - vec2(1181, 73), 24.0) * (0.38 + 0.13 * sin(elapsed * 2.1));
		light *= 1.0 - smoothstep(230.0, 414.0, p.y);
	}
	if (p.y > 230.0) {
		// Backlit stage haze behind the bassist's stool, a nearer wisp along the footlights.
		vec2 q = p * vec2(0.009, 0.018) + vec2(-elapsed * 0.29, elapsed * 0.32);
		float mist = noise2d(q + 1.93 * noise2d(q * 0.81 + elapsed * 0.18));
		mist = smoothstep(0.25, 0.95, mist * 0.82 + noise2d(q * 3.1) * 0.18);
		float pool = halo((p - vec2(389, 491)) * vec2(0.68, 1.0), 126.0);
		light += pool * (0.055 + 0.21 * mist) * (1.0 - smoothstep(539.0, 684.0, p.x))
			* smoothstep(230.0, 347.0, p.y);
		light += 0.21 * mist * smoothstep(611.0, 760.0, p.y);
	}
	float axis = p.x - 870.0 + p.y * (0.94 + sin(elapsed * 0.87) * 0.13);
	float shaft = 1.0 - smoothstep(0.0, 44.0 + p.y * 0.18, abs(axis));
	float brass = shaft * smoothstep(107.0, 170.0, p.y) * (1.0 - smoothstep(487.0, 620.0, p.y));
	return vec3(1.0, 0.86, 0.67) * light + vec3(0.25, 0.16, 0.065) * brass * (encore + pulse);
}

void fragment() {
	vec2 p = UV * vec2(1280.0, 720.0);
	vec3 light = vec3(0.0);
	if (menu || p.y < 230.0 || p.y > 350.0) {
		if (scene == 0) {
			light = rooftop(p);
		} else if (scene == 1) {
			light = parade(p);
		} else {
			light = noir(p);
		}
	}
	// Successive roll taps feed a pair of footlights. Let them cool between hits.
	if (roll_heat > 0.0 && p.y > 350.0) {
		vec2 d = vec2(min(p.x, 1280.0 - p.x), 730.0 - p.y);
		float fan = atan(d.x, d.y) * 11.0 + 0.65 * sin(elapsed * 3.4);
		float rays = pow(max(0.0, cos(fan)), 4.0);
		float falloff = 1.0 - smoothstep(30.0, 195.0 + 172.0 * roll_heat, length(d));
		vec3 tint = scene == 0 ? vec3(0.24, 0.72, 1.0) : vec3(1.0, 0.69, 0.25);
		light += tint * falloff * roll_heat * (0.18 + 0.38 * rays);
	}
	COLOR = vec4(light * (0.84 + 0.36 * energy + 0.31 * pulse), 1.0);
}
