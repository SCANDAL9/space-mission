shader_type canvas_item;

uniform float danger_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float heat_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.6) = 0.18;
uniform float aberration_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float frost_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float static_intensity : hint_range(0.0, 1.0) = 0.0;

float _hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	if (heat_intensity > 0.05) {
		centered.x += sin(UV.y * 42.0 + TIME * 10.0) * 0.008 * heat_intensity;
	}
	float dist = length(centered) * 1.414;
	float vig = smoothstep(0.52, 1.28, dist) * vignette_strength;
	float pulse = 0.72 + 0.28 * sin(TIME * 7.0);
	float edge = smoothstep(0.42, 1.18, dist);
	vec3 tint = vec3(0.02, 0.04, 0.08);
	float alpha = vig;
	if (frost_intensity > 0.01) {
		float crystal = smoothstep(0.48, 1.12, dist + 0.08 * sin(centered.x * 26.0) * cos(centered.y * 26.0));
		tint = mix(tint, vec3(0.62, 0.88, 1.0), clamp(frost_intensity, 0.0, 1.0));
		alpha = max(alpha, crystal * frost_intensity * 0.45);
	}
	if (heat_intensity > 0.01) {
		tint = mix(tint, vec3(0.98, 0.42, 0.10), clamp(heat_intensity, 0.0, 1.0));
		alpha = max(alpha, edge * heat_intensity * 0.42);
	}
	if (aberration_intensity > 0.01) {
		vec3 chroma = vec3(0.95 * max(0.0, sin(UV.x * 24.0 + TIME * 12.0)), 0.15, 0.95 * max(0.0, cos(UV.x * 24.0 - TIME * 12.0)));
		tint = mix(tint, chroma, clamp(aberration_intensity, 0.0, 1.0) * 0.75);
		alpha = max(alpha, edge * aberration_intensity * 0.44);
	}
	if (static_intensity > 0.01) {
		float grain = _hash21(UV * vec2(320.0, 180.0) + vec2(TIME * 37.0, TIME * 19.0));
		float scan = 0.5 + 0.5 * sin(UV.y * 420.0 + TIME * 24.0);
		vec3 rf = mix(vec3(0.32, 0.36, 0.40), vec3(0.75, 0.82, 0.88), grain * scan);
		tint = mix(tint, rf, clamp(static_intensity, 0.0, 1.0) * 0.68);
		alpha = max(alpha, clamp(static_intensity, 0.0, 1.0) * (0.22 + 0.22 * grain));
	}
	if (danger_intensity > 0.01) {
		tint = mix(tint, vec3(0.94, 0.18, 0.22), clamp(danger_intensity, 0.0, 1.0));
		alpha = max(alpha, edge * danger_intensity * 0.48 * pulse);
	}
	COLOR = vec4(tint, clamp(alpha, 0.0, 0.72));
}
