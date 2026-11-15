shader_type spatial;
render_mode unshaded;

uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.56, 0.14, 1.0);
uniform vec4 dark_spot_color : source_color = vec4(0.68, 0.16, 0.03, 1.0);
uniform float time_scale : hint_range(0.05, 2.0) = 0.28;
uniform float emission_boost : hint_range(0.5, 4.0) = 2.15;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise3d(p);
		p = p * 2.07 + vec3(1.7, -2.3, 1.1);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec3 pos = normalize(VERTEX);
	float t = TIME * time_scale;
	float g1 = fbm(pos * 4.5 + vec3(t, -t * 0.6, t * 0.4));
	float g2 = fbm(pos * 9.5 + vec3(-t * 1.1, t * 0.8, 0.5) + g1 * 1.4);
	float plasma = clamp(g1 * 0.55 + g2 * 0.55, 0.0, 1.0);
	float spots = smoothstep(0.24, 0.42, plasma);
	float hot = smoothstep(0.58, 0.88, plasma);
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float limb = mix(0.62, 1.18, pow(ndv, 0.55));
	vec3 col = mix(dark_spot_color.rgb, mid_color.rgb, spots);
	col = mix(col, core_color.rgb, hot);
	ALBEDO = col * limb * emission_boost;
}
