shader_type spatial;

varying vec3 pane_position;

void vertex() {
	pane_position = VERTEX;
}

void fragment() {
	float u = pane_position.x / 0.67;
	float v = clamp((pane_position.y - 0.97) / 0.51, 0.0, 1.0);
	float diagonal = min(abs(u - (v - 0.55) * 1.56), abs(u + (v - 0.55) * 1.56));
	float brace = 1.0 - smoothstep(0.045, 0.075, diagonal);
	float joints = smoothstep(0.03, 0.13, v) * (1.0 - smoothstep(0.84, 0.91, v));
	float reflection = smoothstep(0.31, 0.36, v + 0.13 * u)
		* (1.0 - smoothstep(0.48, 0.59, v + 0.13 * u));
	float horizon = smoothstep(0.48, 1.0, v);
	float fresnel = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.0);
	vec3 interior = mix(vec3(0.028, 0.045, 0.053), vec3(0.14, 0.19, 0.18), brace * joints);
	vec3 sky = vec3(0.14, 0.22, 0.27) * (horizon * 0.38 + reflection * 0.21 + fresnel * 0.30);
	float heater = 1.0 - smoothstep(0.026, 0.079, abs(fract(v * 7.0) - 0.5));
	ALBEDO = interior + sky + vec3(0.047, 0.030, 0.018) * heater;
	METALLIC = 0.18;
	ROUGHNESS = 0.29;
}
