shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D ripple_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 car_contact_pose = vec4(0.0, 0.0, 1.0, 0.0);
uniform float wake_strength = 0.0;

varying vec3 world_position;
varying float water_depth;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Depth comes from the same clipped ground triangles as the water shoreline.
	water_depth = COLOR.r;
}

void fragment() {
	vec2 p = world_position.xz;
	mat2 turn_a = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	mat2 turn_b = mat2(vec2(0.34, -0.94), vec2(0.94, 0.34));
	vec2 swell = texture(ripple_a, turn_a * p * 0.56 + vec2(0.018, 0.009) * TIME).rg * 2.0 - 1.0;
	vec2 chop = texture(ripple_b, turn_b * p * 1.13 + vec2(-0.033, 0.016) * TIME).rg * 2.0 - 1.0;
	vec2 slope = transpose(turn_a) * swell * 0.085 + transpose(turn_b) * chop * 0.055;

	// Small, diverging ripples from the front tires trail the passing car.
	vec2 offset = p - car_contact_pose.xy;
	vec2 right = car_contact_pose.zw;
	vec2 forward = vec2(right.y, -right.x);
	float along = dot(offset, forward);
	float across = dot(offset, right);
	float wake_edge = 0.77 + max(-along, 0.0) * 0.31;
	float wake = (1.0 - smoothstep(0.18, 1.3, abs(abs(across) - wake_edge))) *
		smoothstep(-7.0, -2.0, along) * (1.0 - smoothstep(1.2, 1.9, along)) * wake_strength;
	float wave = sin(abs(across) * 13.0 + along * 4.0 - TIME * 14.0 + chop.x * 2.0);
	slope += right * wave * wake * 0.10;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(slope.x, 0.0, slope.y));

	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float absorption = 1.0 - exp(-water_depth * 3.8);
	vec3 shallow = vec3(0.21, 0.17, 0.12);
	vec3 deep = vec3(0.065, 0.092, 0.081);
	vec3 water = mix(shallow, deep, absorption);
	// A thin, broken line of sediment at the edge, and aerated water in the wake.
	float shore = (1.0 - smoothstep(0.015, 0.10, water_depth)) *
		smoothstep(0.22, 0.66, abs(swell.x + chop.y)) * 0.32;
	float foam = max(shore, wake * smoothstep(0.30, 0.95, wave * 0.5 + chop.y) * 0.26);
	ALBEDO = mix(water, vec3(0.65, 0.69, 0.61), foam);
	ROUGHNESS = mix(0.105 + abs(chop.x) * 0.045, 0.58, foam);
	SPECULAR = 0.58;
	METALLIC = 0.0;
	ALPHA = clamp(0.21 + absorption * 0.70 + grazing * 0.46 + foam * 0.30, 0.21, 1.0);
}
