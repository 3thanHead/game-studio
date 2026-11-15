shader_type spatial;
render_mode cull_disabled;
// Grass blades: darker at the root, lighter at the tip, swaying in a travelling wind.
// UV.y is 0 at the root and 1 at the tip; COLOR carries the per-clump tint.

uniform vec3 root_color : source_color = vec3(0.08, 0.14, 0.04);
uniform vec3 tip_color : source_color = vec3(0.42, 0.50, 0.18);
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.4;
uniform vec2 wind_direction = vec2(1.0, 0.4);

varying float tip;

void vertex() {
	tip = UV.y;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * wind_speed + dot(world.xz, wind_direction) * 0.25);
	float flutter = sin(TIME * wind_speed * 3.1 + world.x * 1.7 + world.z * 1.3) * 0.3;
	vec3 push = vec3(wind_direction.x, 0.0, wind_direction.y) * (gust + flutter) * wind_strength * tip * tip;
	// Push in world space, converted back to the instance's local space.
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
}

void fragment() {
	ALBEDO = mix(root_color, tip_color, tip) * COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.15, 0.2, 0.05);
}
