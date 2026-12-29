shader_type canvas_item;
render_mode unshaded;

// Each square cell contains a front-facing skin with four clamps over its edge.
const float HEAD_RADIUS = 0.363;
uniform bool rim_hit = false;
uniform float flash = 0.0;
uniform vec4 head_tint : source_color = vec4(0.0);
uniform vec4 shell_tint : source_color = vec4(0.0);
uniform vec4 don : source_color = vec4(1.0, 0.38, 0.18, 1.0);
uniform vec4 ka : source_color = vec4(0.25, 0.85, 1.0, 1.0);

void fragment() {
	vec2 local_uv = vec2(fract(UV.x * 3.0), UV.y);
	vec2 d = abs(local_uv - vec2(0.5));
	float skin = 1.0 - smoothstep(HEAD_RADIUS - 0.006, HEAD_RADIUS + 0.006, length(d));
	float clamp_tip = (1.0 - smoothstep(0.029, 0.040, min(d.x, d.y))) * smoothstep(0.339, 0.351, max(d.x, d.y));
	skin *= 1.0 - clamp_tip;
	float paper = max(max(COLOR.r, COLOR.g), COLOR.b);
	vec4 tint = mix(shell_tint, head_tint, skin);
	COLOR.rgb = mix(COLOR.rgb, tint.rgb * paper, tint.a * 0.8);
	float coverage = rim_hit ? (1.0 - skin) : skin;
	vec3 ink = rim_hit ? ka.rgb : don.rgb;
	COLOR.rgb = mix(COLOR.rgb, ink * (0.38 + 0.62 * paper), flash * coverage * smoothstep(0.025, 0.48, paper) * 0.79);
}
