shader_type canvas_item;

uniform float danger_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float heat_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.18;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 1.414;
	float vig = smoothstep(0.52, 1.28, dist) * vignette_strength;
	float pulse = 0.72 + 0.28 * sin(TIME * 7.0);
	float edge = smoothstep(0.42, 1.18, dist);
	vec3 tint = vec3(0.02, 0.04, 0.08);
	float alpha = vig;
	if (heat_intensity > 0.01) {
		tint = mix(tint, vec3(0.98, 0.42, 0.10), clamp(heat_intensity, 0.0, 1.0));
		alpha = max(alpha, edge * heat_intensity * 0.42);
	}
	if (danger_intensity > 0.01) {
		tint = mix(tint, vec3(0.94, 0.18, 0.22), clamp(danger_intensity, 0.0, 1.0));
		alpha = max(alpha, edge * danger_intensity * 0.48 * pulse);
	}
	COLOR = vec4(tint, clamp(alpha, 0.0, 0.68));
}
