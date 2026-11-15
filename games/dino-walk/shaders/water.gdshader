shader_type spatial;
// Still pond water: dark tinted, glossy, with two scrolling ripple normal layers and a fresnel sheen.

uniform sampler2D ripple_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep_color : source_color = vec3(0.03, 0.08, 0.07);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.20, 0.15);
uniform float ripple_scale = 0.15;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = world_pos.xz * ripple_scale + vec2(TIME * 0.02, TIME * 0.013);
	vec2 uv_b = world_pos.xz * ripple_scale * 1.7 - vec2(TIME * 0.017, TIME * -0.021);
	NORMAL_MAP = normalize(mix(texture(ripple_normal, uv_a).rgb, texture(ripple_normal, uv_b).rgb, 0.5));
	NORMAL_MAP_DEPTH = 0.4;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_color, shallow_color, fresnel);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
