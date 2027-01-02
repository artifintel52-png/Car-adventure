shader_type spatial;
render_mode blend_add, depth_draw_never;

uniform float strength = 0.55;
uniform float coat_roughness = 0.05;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(1.0);
	METALLIC = 1.0;
	ROUGHNESS = coat_roughness;
	SPECULAR = 0.6;
	ALPHA = clamp(0.12 + strength * fres * 1.4, 0.0, 0.85);
}
