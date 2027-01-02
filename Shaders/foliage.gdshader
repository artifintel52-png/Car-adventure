shader_type spatial;
render_mode cull_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float sway = 1.0;

varying vec3 lpos;
varying float seed;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	lpos = VERTEX;
	float h = max(VERTEX.y, 0.0);
	float w = sin(TIME * 1.3 + origin.x * 0.21 + origin.z * 0.17) * sway * h * h * 0.004;
	VERTEX.x += w;
	VERTEX.z += w * 0.6;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float v = texture(noise_tex, vec2(atan(lpos.x, lpos.z) * 0.32 + seed, lpos.y * 0.35)).r;
	float trunk = step(c.g * 1.05, c.r) * step(c.r, 0.6);
	vec3 needles = c * (0.75 + 0.5 * v) * (0.9 + 0.2 * seed);
	float b = texture(noise_tex, vec2((lpos.x + lpos.z) * 6.0, lpos.y * 0.9)).r;
	vec3 bark = c * (0.6 + 0.8 * b);
	ALBEDO = mix(needles, bark, trunk);
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
