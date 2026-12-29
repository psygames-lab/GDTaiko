shader_type canvas_item;
render_mode unshaded;

uniform bool border;
uniform float height;
uniform vec4 accent : source_color;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

// Stationary brush grain, so a moving note always has a stable background.
float brush(float x) {
	return 1.4 * sin(x * 0.031) + 0.7 * sin(x * 0.14) + 0.45 * sin(x * 0.57)
		+ (fract(sin(floor(x * 0.6)) * 313.7) - 0.5) * 0.83;
}

void fragment() {
	float x = point.x + step(0.5, UV.y) * 371.0;
	float d = min(UV.y, 1.0 - UV.y) * height;
	vec3 ink = vec3(0.055, 0.045, 0.085);
	if (border) {
		float edge = d - 4.0 + brush(x);
		float scratch = fract(x * 0.005 - d * 0.055 + 0.25 * sin(x * 0.012));
		vec3 print_color = mix(COLOR.rgb, vec3(1.0, 0.93, 0.76), 0.53);
		print_color = mix(print_color, COLOR.rgb, smoothstep(0.56, 0.60, scratch));
		COLOR.rgb = mix(ink, print_color, smoothstep(1.9, 3.1, edge));
		COLOR.a *= smoothstep(0.0, 1.2, edge);
	} else {
		float edge = d + brush(x + 50.0) * 0.72;
		float band = 1.0 - smoothstep(1.0, 29.0, edge);
		vec2 cell = fract(vec2(point.x + point.y, point.x - point.y) / 9.0) - 0.5;
		float dots = 1.0 - smoothstep(0.16, 0.28, length(cell));
		float streak = smoothstep(0.58, 0.86, sin(x * 0.017 + d) * sin(d * 2.7 + 0.65 * sin(0.009 * x)));
		float ends = smoothstep(0.26, 0.5, abs(UV.x - 0.5));
		COLOR.rgb = mix(COLOR.rgb, ink, 0.18 + 0.44 * band);
		COLOR.rgb += (0.14 * dots + streak * 0.25) * band;
		COLOR.rgb += accent.rgb * ends * (0.05 + band * (0.20 * dots + 0.33 * streak));
		COLOR.a *= smoothstep(2.0, 3.3, edge);
	}
}

