shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.36, 0.52, 0.26);
uniform float wet = 0.0;

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 vcol;

float nz(vec2 p) {
	return texture(noise_tex, p).r;
}

vec3 bump(vec3 n, vec3 p, float h, float s) {
	vec3 dpdx = dFdx(p);
	vec3 dpdy = dFdy(p);
	float dhdx = dFdx(h) * s;
	float dhdy = dFdy(h) * s;
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	return normalize(abs(det) * n - grad);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = vcol.a;
	float k_grass = step(0.85, a);
	float k_mud = step(0.65, a) * (1.0 - k_grass);
	float k_rock = step(0.4, a) * (1.0 - step(0.65, a));
	float k_snow = 1.0 - step(0.4, a);
	float n1 = nz(p * 0.05);
	float n2v = nz(p * 0.4);
	float n3 = nz(p * 2.3);
	float n4 = nz(p * 8.0);
	vec3 col = vcol.rgb * mix(vec3(1.0), tint, k_grass);
	col *= mix(0.82, 1.18, n1);
	col *= 1.0 + (n3 - 0.5) * (0.45 * k_grass + 0.25 * k_mud + 0.55 * k_rock + 0.1 * k_snow) + (n4 - 0.5) * 0.3;
	float strata = sin(wpos.y * 1.4 + n2v * 7.0) * 0.5 + 0.5;
	col *= mix(1.0, 0.72 + 0.4 * strata, k_rock);
	float up = clamp(wnorm.y, 0.0, 1.0);
	float rockmix = (1.0 - smoothstep(0.55, 0.85, up)) * (1.0 - k_rock) * (1.0 - k_snow);
	col = mix(col, vec3(0.42, 0.41, 0.39) * (0.75 + 0.5 * n3), rockmix);
	col = mix(col, col * 0.55, wet * k_mud);
	ALBEDO = col;
	ROUGHNESS = clamp(0.95 - wet * (0.55 * k_mud + 0.2 * k_grass), 0.2, 1.0);
	SPECULAR = 0.3 + wet * 0.3 * k_mud;
	float h = n3 * 0.6 + n4 * 0.4;
	NORMAL = bump(NORMAL, VERTEX, h, 0.1 + 0.22 * (k_rock + rockmix));
}
