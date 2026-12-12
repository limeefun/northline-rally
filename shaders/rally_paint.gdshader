shader_type spatial;

varying vec3 panel_position;

float hash(vec3 value) {
	return fract(sin(dot(value, vec3(12.9898, 78.233, 36.2214))) * 43758.5453);
}

float dirt_pattern(vec3 value) {
	vec3 cell = floor(value);
	vec3 step_size = fract(value);
	step_size = step_size * step_size * (3.0 - 2.0 * step_size);
	float low = mix(
		mix(hash(cell), hash(cell + vec3(1.0, 0.0, 0.0)), step_size.x),
		mix(hash(cell + vec3(0.0, 1.0, 0.0)), hash(cell + vec3(1.0, 1.0, 0.0)), step_size.x),
		step_size.y
	);
	float high = mix(
		mix(hash(cell + vec3(0.0, 0.0, 1.0)), hash(cell + vec3(1.0, 0.0, 1.0)), step_size.x),
		mix(hash(cell + vec3(0.0, 1.0, 1.0)), hash(cell + vec3(1.0, 1.0, 1.0)), step_size.x),
		step_size.y
	);
	return mix(low, high, step_size.z);
}

void vertex() {
	panel_position = VERTEX;
}

void fragment() {
	vec3 p = panel_position;
	vec3 saffron = vec3(0.82, 0.42, 0.055);
	vec3 ivory = vec3(0.72, 0.67, 0.54);
	vec3 graphite = vec3(0.044, 0.062, 0.067);
	float diagonal = p.z + 0.97 * p.y + 0.22 * abs(p.x);
	float chalk_band = smoothstep(0.79, 0.82, diagonal) * (1.0 - smoothstep(1.47, 1.50, diagonal));
	float thin_band = smoothstep(1.55, 1.575, diagonal) * (1.0 - smoothstep(1.62, 1.645, diagonal));
	float rocker = 1.0 - smoothstep(0.47, 0.49, p.y);
	float front_stripe = (1.0 - smoothstep(-0.89, -0.87, p.z))
		* smoothstep(0.43, 0.445, p.x) * (1.0 - smoothstep(0.51, 0.525, p.x));
	vec3 enamel = mix(saffron, ivory, max(chalk_band, smoothstep(2.33, 2.36, diagonal)));
	enamel = mix(enamel, graphite, max(max(rocker, thin_band), front_stripe));
	float tail = smoothstep(1.69, 2.015, p.z);
	float rear_stripe = abs(p.x + 0.43 - 0.56 * (p.y - 0.72));
	float stripe = 1.0 - smoothstep(0.128, 0.134, rear_stripe);
	stripe = max(stripe, smoothstep(0.158, 0.162, rear_stripe) * (1.0 - smoothstep(0.194, 0.20, rear_stripe)));
	float rear_panel = smoothstep(0.765, 0.778, p.y) * (1.0 - smoothstep(0.51, 0.60, abs(p.x)));
	enamel = mix(enamel, vec3(0.63, 0.23, 0.028), stripe * tail);
	enamel = mix(enamel, graphite, rear_panel * tail * 0.77);
	float dirt = dirt_pattern(p * vec3(17.0, 8.0, 14.0));
	float dust = smoothstep(0.42, 0.78, dirt) * (1.0 - smoothstep(0.42, 0.88, p.y)) * 0.46;
	ALBEDO = mix(enamel, vec3(0.31, 0.22, 0.13), dust) * (0.94 + 0.10 * dirt);
	METALLIC = 0.20 * (1.0 - dust);
	ROUGHNESS = 0.32 + 0.48 * dust;
}
