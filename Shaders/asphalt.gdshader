shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 base_color : source_color = vec3(0.16, 0.16, 0.17);
uniform float grain = 0.6;
uniform float wear_amount = 1.0;
uniform float crack_amount = 0.6;
uniform float lane_width = 3.6;
uniform float wet = 0.0;

varying vec3 wpos;
varying float road_angle;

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
	road_angle = COLOR.r * 3.14159265;
}

void fragment() {
	vec2 p = wpos.xz;
	float g1 = nz(p * 0.9);
	float g2 = nz(p * 3.7 + 0.31);
	float g3 = nz(p * 11.3 + 0.77);
	float gr = (g1 - 0.5) * 0.10 + (g2 - 0.5) * 0.12 + (g3 - 0.5) * 0.16;
	vec2 dir = vec2(cos(road_angle), sin(road_angle));
	vec2 perp = vec2(-dir.y, dir.x);
	float across = dot(p, perp);
	float along = dot(p, dir);
	float lane = fract(across / lane_width);
	float tracks = smoothstep(0.16, 0.0, abs(lane - 0.3)) + smoothstep(0.16, 0.0, abs(lane - 0.7));
	tracks *= wear_amount * (0.6 + 0.4 * nz(vec2(along * 0.02, across * 0.4)));
	float cracks = smoothstep(0.012, 0.0, abs(nz(p * 0.35) - 0.5)) * crack_amount;
	float puddle = smoothstep(0.58, 0.72, nz(p * 0.11 + 0.37)) * wet;
	vec3 col = base_color * (1.0 + gr * grain * 2.0);
	col *= 1.0 - tracks * 0.22;
	col *= 1.0 - cracks * 0.6;
	col *= 1.0 - wet * 0.3;
	float rough = 0.82 - tracks * 0.35 + gr * 0.4;
	rough = mix(rough, 0.16, clamp(wet * 0.7 + puddle, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = mix(0.55, 0.95, clamp(wet + tracks * 0.4, 0.0, 1.0));
	METALLIC = 0.0;
	float h = g2 * 0.6 + g3 * 0.4;
	NORMAL = bump(NORMAL, VERTEX, h, 0.05);
}
