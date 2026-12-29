shader_type canvas_item;

uniform vec2 extent;
uniform float lean;
uniform float stroke;
uniform bool paper;
varying vec2 point;

void vertex() {
	// TextureRect can crop the source UVs. Keep the cut on the card itself.
	point = VERTEX;
}

float roughness(float x) {
	return sin(x * 0.054) * 0.76 + sin(x * 0.22) * 0.36 + sin(x * 0.67) * 0.28;
}

void fragment() {
	vec2 pos = point / extent;
	float rise = min(7.0, extent.y * 0.05) * sign(lean);
	vec2 skew = vec2(lean * (0.5 - pos.y), rise * (0.5 - pos.x));
	vec2 margin = abs(vec2(lean, rise)) * 0.5 + 1.6;
	vec2 a = point - margin - skew;
	vec2 b = extent - point - margin + skew;
	float corner = min(24.0, extent.y * 0.16);
	float diagonal = min(min(a.x + a.y - corner, b.x + b.y - corner * 1.3),
			min(a.x + b.y, b.x + a.y) - corner * 0.38) * 0.707;
	// A torn edge on the trailing side of the paper.
	float tear = pos.y - (lean > 0.0 ? 0.29 : 0.71);
	float nick = max(0.0, corner * 0.53 - abs(tear * extent.y) * 2.8);
	float sides = min(a.x, b.x - nick) + roughness(point.y);
	float edge = min(diagonal, min(sides, min(a.y, b.y) + roughness(point.x)));
	vec3 ink = vec3(0.098, 0.09, 0.133);
	if (paper) {
		// Screen-print dots fade out before the title and controls.
		float fade = 1.0 - smoothstep(0.0, 0.34, 1.0 - pos.x + pos.y * 0.8);
		vec2 dot_uv = fract(vec2(point.x + point.y, point.x - point.y) / 9.0) - 0.5;
		float dots = 1.0 - smoothstep(0.2 * fade, 0.2 * fade + 0.12, length(dot_uv));
		COLOR.rgb *= 1.0 - vec3(0.08, 0.26, 0.42) * fade * dots;
	}
	COLOR.rgb = mix(ink, COLOR.rgb, smoothstep(stroke - 0.6, stroke + 0.6, edge));
	COLOR.a *= smoothstep(-0.6, 0.6, edge);
}
