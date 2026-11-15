shader_type spatial;
// Meadow ground: large patches of two greens with dry dirt patches, in world space so it never tiles visibly.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 grass_dark : source_color = vec3(0.13, 0.20, 0.07);
uniform vec3 grass_light : source_color = vec3(0.30, 0.36, 0.13);
uniform vec3 dirt : source_color = vec3(0.33, 0.27, 0.18);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float large = texture(noise_tex, world_pos.xz * 0.008).r;
	float medium = texture(noise_tex, world_pos.xz * 0.04 + vec2(0.37, 0.11)).r;
	float fine = texture(noise_tex, world_pos.xz * 0.35).r;
	vec3 col = mix(grass_dark, grass_light, smoothstep(0.3, 0.75, large));
	col = mix(col, dirt, smoothstep(0.62, 0.8, medium) * 0.85);
	col *= 0.85 + 0.3 * fine;
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
